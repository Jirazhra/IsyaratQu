import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';

import 'admin_media_picker.dart';
import 'auth/api_transport.dart';

/// Membuka pemilih file dan membaca foto atau video dari browser.
Future<AdminPickedFile?> pickAdminMedia() async {
  final input = html.FileUploadInputElement()
    ..accept = 'image/jpeg,image/png,video/mp4,.jpg,.jpeg,.png,.mp4'
    ..multiple = false;

  input.click();
  await input.onChange.first;

  final files = input.files;
  if (files == null || files.isEmpty) return null;

  final file = files.first;

  final mimeType = AdminPickedFile.validate(
    name: file.name,
    mimeType: file.type,
    sizeBytes: file.size.toInt(),
  );

  // Membaca file sebagai ArrayBuffer, bukan Base64.
  final reader = html.FileReader();
  final completer = Completer<Uint8List>();

  reader.onLoad.listen((_) {
    if (completer.isCompleted) return;

    final result = reader.result;

    if (result is ByteBuffer) {
      completer.complete(Uint8List.view(result));
    } else if (result is Uint8List) {
      completer.complete(result);
    } else {
      completer.completeError(
        const FormatException(
          'Browser mengembalikan data file dengan format yang tidak dikenali.',
        ),
      );
    }
  });

  reader.onError.listen((_) {
    if (!completer.isCompleted) {
      completer.completeError(
        FormatException(
          'Browser gagal membaca file "${file.name}". Silakan pilih ulang.',
        ),
      );
    }
  });

  reader.onAbort.listen((_) {
    if (!completer.isCompleted) {
      completer.completeError(
        const FormatException('Pembacaan file dibatalkan.'),
      );
    }
  });

  reader.readAsArrayBuffer(file);

  final bytes = await completer.future;
  if (bytes.lengthInBytes != file.size.toInt()) {
    throw const FormatException(
      'Ukuran data yang dibaca browser tidak sesuai dengan file asli.',
    );
  }

  return AdminPickedFile(name: file.name, mimeType: mimeType, bytes: bytes);
}

/// Mengirim foto atau video ke backend menggunakan multipart/form-data.
Future<ApiTransportResponse> uploadAdminMedia({
  required Uri uri,
  required String bearerToken,
  required int materialId,
  required AdminPickedFile file,
  String? caption,
  String? altText,
  required int displayOrder,
  required bool isPrimary,
}) async {
  final form = html.FormData();

  form.append('material_id', '$materialId');
  form.append('display_order', '$displayOrder');
  form.append('is_primary', isPrimary ? '1' : '0');

  if (caption != null && caption.trim().isNotEmpty) {
    form.append('caption', caption.trim());
  }

  if (altText != null && altText.trim().isNotEmpty) {
    form.append('alt_text', altText.trim());
  }

  // Mengirim data asli sebagai Blob.
  final blob = html.Blob([file.bytes], file.mimeType);
  form.appendBlob('media_file', blob, file.name);

  late final html.HttpRequest request;
  try {
    request = await html.HttpRequest.request(
      uri.toString(),
      method: 'POST',
      sendData: form,
      requestHeaders: {'Authorization': 'Bearer $bearerToken'},
      responseType: 'text',
    );
  } on html.ProgressEvent {
    throw const ApiNetworkException();
  }

  return ApiTransportResponse(
    statusCode: request.status ?? 0,
    body: request.responseText ?? '',
  );
}
