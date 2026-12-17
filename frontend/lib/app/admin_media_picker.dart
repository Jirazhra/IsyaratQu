import 'dart:typed_data';

class AdminPickedFile {
  const AdminPickedFile({
    required this.name,
    required this.mimeType,
    required this.bytes,
  });

  final String name;
  final String mimeType;
  final Uint8List bytes;

  int get sizeBytes => bytes.lengthInBytes;

  static String validate({
    required String name,
    required String mimeType,
    required int sizeBytes,
  }) {
    if (sizeBytes <= 0) {
      throw const FormatException('File kosong atau tidak dapat dibaca.');
    }

    final lowerName = name.toLowerCase();
    final extensionIndex = lowerName.lastIndexOf('.');
    final extension = extensionIndex < 0
        ? ''
        : lowerName.substring(extensionIndex);
    final expectedMime = switch (extension) {
      '.jpg' || '.jpeg' => 'image/jpeg',
      '.png' => 'image/png',
      '.mp4' => 'video/mp4',
      _ => null,
    };
    if (expectedMime == null) {
      throw const FormatException(
        'Format file tidak didukung. Gunakan JPG, PNG, atau MP4.',
      );
    }

    final suppliedMime = mimeType.trim().toLowerCase();
    if (suppliedMime.isNotEmpty &&
        suppliedMime != 'application/octet-stream' &&
        suppliedMime != expectedMime) {
      throw const FormatException(
        'Jenis file tidak sesuai dengan ekstensi file.',
      );
    }

    final maxBytes = expectedMime == 'video/mp4'
        ? 50 * 1024 * 1024
        : 5 * 1024 * 1024;
    if (sizeBytes > maxBytes) {
      throw FormatException(
        expectedMime == 'video/mp4'
            ? 'Ukuran video maksimal 50 MB.'
            : 'Ukuran gambar maksimal 5 MB.',
      );
    }

    return expectedMime;
  }
}
