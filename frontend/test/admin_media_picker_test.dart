import 'package:flutter_test/flutter_test.dart';
import 'package:isyaratqu_frontend/app/admin_media_picker.dart';

void main() {
  group('AdminPickedFile validation', () {
    test('accepts JPEG, PNG, and MP4 within their limits', () {
      expect(
        AdminPickedFile.validate(
          name: 'contoh.JPG',
          mimeType: 'image/jpeg',
          sizeBytes: 5 * 1024 * 1024,
        ),
        'image/jpeg',
      );
      expect(
        AdminPickedFile.validate(
          name: 'contoh.png',
          mimeType: 'image/png',
          sizeBytes: 1024,
        ),
        'image/png',
      );
      expect(
        AdminPickedFile.validate(
          name: 'contoh.mp4',
          mimeType: 'application/octet-stream',
          sizeBytes: 50 * 1024 * 1024,
        ),
        'video/mp4',
      );
    });

    test('rejects unsupported extensions and MIME mismatches', () {
      for (final file in [
        ('contoh.webp', 'image/webp'),
        ('contoh.pdf', 'application/pdf'),
        ('contoh.jpg', 'image/png'),
        ('contoh.mp4', 'video/quicktime'),
        ('tanpa-ekstensi', 'image/jpeg'),
      ]) {
        expect(
          () => AdminPickedFile.validate(
            name: file.$1,
            mimeType: file.$2,
            sizeBytes: 1024,
          ),
          throwsFormatException,
          reason: file.$1,
        );
      }
    });

    test('rejects empty and over-limit files with actionable messages', () {
      expect(
        () => AdminPickedFile.validate(
          name: 'kosong.png',
          mimeType: 'image/png',
          sizeBytes: 0,
        ),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('kosong'),
          ),
        ),
      );
      expect(
        () => AdminPickedFile.validate(
          name: 'besar.jpg',
          mimeType: 'image/jpeg',
          sizeBytes: 5 * 1024 * 1024 + 1,
        ),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('5 MB'),
          ),
        ),
      );
      expect(
        () => AdminPickedFile.validate(
          name: 'besar.mp4',
          mimeType: 'video/mp4',
          sizeBytes: 50 * 1024 * 1024 + 1,
        ),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('50 MB'),
          ),
        ),
      );
    });
  });
}
