import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import 'practice_camera_stub.dart'
    if (dart.library.html) 'practice_camera_web.dart'
    as platform;

enum PracticeCameraFailure { denied, unavailable, busy, unknown }

class PracticeCameraException implements Exception {
  const PracticeCameraException(this.failure);

  final PracticeCameraFailure failure;
}

/// Satu frame RGBA yang hanya digunakan sementara untuk inferensi lokal.
class PracticeCameraFrame {
  const PracticeCameraFrame({
    required this.pixels,
    required this.width,
    required this.height,
  });

  final Uint8List pixels;
  final int width;
  final int height;
}

abstract interface class PracticeCamera {
  Widget get preview;

  /// True jika implementasi kamera dapat menyediakan frame untuk pemeriksaan.
  bool get supportsFrameCapture;

  Future<void> start();

  /// Mengambil satu frame ke memori. Frame tidak disimpan ke file atau server.
  Future<PracticeCameraFrame?> captureFrame();

  Future<void> stop();
}

PracticeCamera createPracticeCamera() => platform.createPracticeCamera();
