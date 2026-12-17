import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui_web' as ui;

import 'package:flutter/widgets.dart';

import 'practice_camera.dart';

PracticeCamera createPracticeCamera() => _WebPracticeCamera();

@JS('document.createElement')
external JSObject _createElement(JSString name);

@JS('navigator.mediaDevices')
external _MediaDevices? get _mediaDevices;

@JS('JSON.parse')
external JSAny? _parseJson(JSString source);

@JS()
extension type _MediaDevices._(JSObject _) implements JSObject {
  external JSPromise<JSObject> getUserMedia(JSAny constraints);
}

@JS()
extension type _VideoElement._(JSObject _) implements JSObject {
  external set autoplay(bool value);
  external set muted(bool value);
  external set srcObject(JSAny? value);
  external _VideoStyle get style;
  external int get readyState;
  external int get videoWidth;
  external int get videoHeight;
  external void setAttribute(JSString name, JSString value);
  external JSPromise<JSAny?> play();
}

@JS()
extension type _VideoStyle._(JSObject _) implements JSObject {
  external set width(JSString value);
  external set height(JSString value);
  external set objectFit(JSString value);
  external void setProperty(
    JSString property,
    JSString value,
    JSString priority,
  );
}

@JS()
extension type _CanvasElement._(JSObject _) implements JSObject {
  external set width(int value);
  external set height(int value);
  external JSAny? getContext(JSString contextId);
}

@JS()
extension type _CanvasContext2D._(JSObject _) implements JSObject {
  external void drawImage(
    _VideoElement source,
    num dx,
    num dy,
    num width,
    num height,
  );
  external _ImageData getImageData(int sx, int sy, int width, int height);
}

@JS()
extension type _ImageData._(JSObject _) implements JSObject {
  external JSUint8ClampedArray get data;
}

@JS()
extension type _MediaStream._(JSObject _) implements JSObject {
  external JSArray<_MediaTrack> getTracks();
}

@JS()
extension type _MediaTrack._(JSObject _) implements JSObject {
  external void stop();
}

@JS()
extension type _DomError._(JSObject _) implements JSObject {
  external String? get name;
}

class _WebPracticeCamera implements PracticeCamera {
  static int _nextViewId = 0;

  _WebPracticeCamera()
      : _viewType = 'isyaratqu-practice-camera-${_nextViewId++}' {
    ui.platformViewRegistry.registerViewFactory(_viewType, (_) => _video);
  }

  final String _viewType;
  final _VideoElement _video = _VideoElement._(_createElement('video'.toJS))
    ..autoplay = true
    ..muted = true
    ..setAttribute('playsinline'.toJS, 'true'.toJS)
    ..style.width = '100%'.toJS
    ..style.height = '100%'.toJS
    ..style.objectFit = 'cover'.toJS;

  final _CanvasElement _canvas =
      _CanvasElement._(_createElement('canvas'.toJS));

  _MediaStream? _stream;

  @override
  Widget get preview => HtmlElementView(viewType: _viewType);

  @override
  bool get supportsFrameCapture => true;

  @override
  Future<void> start() async {
    try {
      final devices = _mediaDevices;
      if (devices == null) {
        throw const PracticeCameraException(PracticeCameraFailure.unavailable);
      }

      final constraints = _parseJson(
        '''
        {
          "video": {
            "facingMode": "user",
            "width": { "ideal": 1280 },
            "height": { "ideal": 720 }
          },
          "audio": false
        }
        '''.toJS,
      );

      final stream = await devices.getUserMedia(constraints!).toDart;
      _stream = _MediaStream._(stream);

      // Preview dibuat mirror agar mudah ditiru anak. Frame untuk model tetap
      // diambil dari sumber asli, sehingga koordinat pengenalan tidak dibalik.
      _applyMirroredPreviewStyle();

      _video.srcObject = stream;
      await _video.play().toDart;
    } on PracticeCameraException {
      rethrow;
    } on Object catch (error) {
      final name = _domErrorName(error);
      final failure = switch (name) {
        'NotAllowedError' || 'PermissionDeniedError' =>
          PracticeCameraFailure.denied,
        'NotFoundError' ||
        'DevicesNotFoundError' ||
        'NotSupportedError' =>
          PracticeCameraFailure.unavailable,
        'NotReadableError' || 'TrackStartError' =>
          PracticeCameraFailure.busy,
        _ => PracticeCameraFailure.unknown,
      };
      throw PracticeCameraException(failure);
    }
  }

  void _applyMirroredPreviewStyle() {
    _video.style
      ..setProperty('transform'.toJS, 'scaleX(-1)'.toJS, 'important'.toJS)
      ..setProperty(
        '-webkit-transform'.toJS,
        'scaleX(-1)'.toJS,
        'important'.toJS,
      )
      ..setProperty(
        'transform-origin'.toJS,
        'center center'.toJS,
        'important'.toJS,
      );
  }

  @override
  Future<PracticeCameraFrame?> captureFrame() async {
    if (_stream == null || _video.readyState < 2) return null;

    final sourceWidth = _video.videoWidth;
    final sourceHeight = _video.videoHeight;
    if (sourceWidth <= 0 || sourceHeight <= 0) return null;

    // Resolusi kecil sudah cukup untuk mengenali bentuk tangan dan lebih
    // ringan untuk laptop saat pameran.
    const maxDimension = 320;
    final scale = math.min(
      1.0,
      maxDimension / math.max(sourceWidth, sourceHeight),
    );
    final width = (sourceWidth * scale).round().clamp(1, maxDimension).toInt();
    final height = (sourceHeight * scale).round().clamp(1, maxDimension).toInt();

    _canvas
      ..width = width
      ..height = height;

    final rawContext = _canvas.getContext('2d'.toJS);
    if (rawContext == null) return null;

    final context = _CanvasContext2D._(rawContext as JSObject);
    context.drawImage(_video, 0, 0, width, height);

    final rgba = context.getImageData(0, 0, width, height).data.toDart;
    return PracticeCameraFrame(
      pixels: Uint8List.fromList(rgba),
      width: width,
      height: height,
    );
  }

  String? _domErrorName(Object error) {
    try {
      return _DomError._(error as JSObject).name;
    } on Object {
      return null;
    }
  }

  @override
  Future<void> stop() async {
    final stream = _stream;
    _stream = null;
    _video.srcObject = null;

    if (stream != null) {
      for (final track in stream.getTracks().toDart) {
        track.stop();
      }
    }
  }
}
