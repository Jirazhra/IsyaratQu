import 'package:flutter/widgets.dart';

import 'practice_camera.dart';

PracticeCamera createPracticeCamera() => _UnavailablePracticeCamera();

class _UnavailablePracticeCamera implements PracticeCamera {
  @override
  Widget get preview => const SizedBox.shrink();

  @override
  bool get supportsFrameCapture => false;

  @override
  Future<void> start() async {
    throw const PracticeCameraException(PracticeCameraFailure.unavailable);
  }

  @override
  Future<PracticeCameraFrame?> captureFrame() async => null;

  @override
  Future<void> stop() async {}
}
