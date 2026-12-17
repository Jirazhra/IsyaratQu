import 'package:flutter/foundation.dart';
import 'package:mediapipe_vision/mediapipe_vision.dart';

import 'practice_camera.dart';

/// Satu titik koordinat tangan yang dihasilkan MediaPipe.
class HandLandmarkPoint {
  const HandLandmarkPoint({
    required this.x,
    required this.y,
    required this.z,
    this.visibility,
    this.presence,
  });

  final double x;
  final double y;
  final double z;
  final double? visibility;
  final double? presence;
}

/// Hasil pembacaan landmark satu tangan.
class HandLandmarkAssessment {
  const HandLandmarkAssessment({
    required this.handDetected,
    required this.landmarks,
    this.handedness,
  });

  final bool handDetected;
  final String? handedness;
  final List<HandLandmarkPoint> landmarks;

  bool get hasCompleteLandmarks => handDetected && landmarks.length == 21;
}

/// Membaca 21 titik tangan menggunakan MediaPipe Hand Landmarker.
///
/// Tahap ini hanya mendeteksi koordinat tangan. Belum menentukan
/// apakah gerakan sesuai dengan huruf Kitabah.
class HandLandmarkAssessor {
  HandLandmarkAssessor._(this._landmarker);

  final HandLandmarker _landmarker;

  bool _disposed = false;

  static Future<HandLandmarkAssessor> create() async {
    if (kIsWeb) {
      MediaPipeWebRuntime.baseUrl = 'mediapipe/';
    }

    final landmarker = await HandLandmarker.create(
      HandLandmarkerOptions(
        model: VisionModels.handLandmarker,
        numHands: 1,
        runningMode: RunningMode.image,
        minHandDetectionConfidence: 0.5,
        minHandPresenceConfidence: 0.5,
        minTrackingConfidence: 0.50,
      ),
    );

    return HandLandmarkAssessor._(landmarker);
  }

  Future<HandLandmarkAssessment> detect(PracticeCameraFrame frame) async {
    if (_disposed) {
      throw StateError('HandLandmarkAssessor sudah dihentikan.');
    }

    if (frame.width <= 0 ||
        frame.height <= 0 ||
        frame.pixels.length != frame.width * frame.height * 4) {
      throw ArgumentError('Data frame kamera tidak valid.');
    }

    final result = await _landmarker.detect(
      VisionImage.fromPixels(
        pixels: frame.pixels,
        width: frame.width,
        height: frame.height,
        format: VisionPixelFormat.rgba,
      ),
    );

    if (result.handLandmarks.isEmpty) {
      return const HandLandmarkAssessment(handDetected: false, landmarks: []);
    }

    final rawLandmarks = result.handLandmarks.first;

    if (rawLandmarks.length != 21) {
      return const HandLandmarkAssessment(handDetected: false, landmarks: []);
    }

    final points = rawLandmarks
        .map(
          (point) => HandLandmarkPoint(
            x: point.x,
            y: point.y,
            z: point.z,
            visibility: point.visibility,
            presence: point.presence,
          ),
        )
        .toList(growable: false);

    final handedness =
        result.handedness.isNotEmpty && result.handedness.first.isNotEmpty
        ? result.handedness.first.first.categoryName
        : null;

    return HandLandmarkAssessment(
      handDetected: true,
      handedness: handedness,
      landmarks: points,
    );
  }

  Future<void> dispose() async {
    if (_disposed) return;

    _disposed = true;
    await _landmarker.dispose();
  }
}
