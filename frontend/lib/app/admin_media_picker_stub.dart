import 'admin_media_picker.dart';
import 'auth/api_transport.dart';

Future<AdminPickedFile?> pickAdminMedia() async => null;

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
  throw const ApiNetworkException();
}
