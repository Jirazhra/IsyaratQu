import 'dart:async';
import 'dart:js_interop';

@JS('document')
external JSObject get _documentObject;

@JS('URL.createObjectURL')
external JSString _createObjectUrl(JSObject blob);

@JS('URL.revokeObjectURL')
external void _revokeObjectUrl(JSString url);

@JS()
extension type _Document._(JSObject _) implements JSObject {
  external JSObject createElement(String localName);
  external JSObject? get body;
}

@JS()
extension type _Body._(JSObject _) implements JSObject {
  external JSAny? appendChild(JSObject child);
}

@JS()
extension type _Anchor._(JSObject _) implements JSObject {
  external set href(String value);
  external set download(String value);
  external void click();
  external void remove();
}

@JS()
extension type _Blob._(JSObject _) implements JSObject {
  external factory _Blob(JSArray<JSAny?> parts, _BlobOptions options);
}

@JS()
extension type _BlobOptions._(JSObject _) implements JSObject {
  external factory _BlobOptions({String type});
}

void downloadKitabahDatasetJson(String json) {
  final blob = _Blob(
    [json.toJS].toJS,
    _BlobOptions(type: 'application/json;charset=utf-8'),
  );
  final url = _createObjectUrl(blob).toDart;
  final anchor = _Anchor._(_Document._(_documentObject).createElement('a'))
    ..href = url
    ..download = 'isyaratqu-landmark-pilot.json';
  final body = _Document._(_documentObject).body;
  if (body == null) {
    _revokeObjectUrl(url.toJS);
    throw StateError('Dokumen browser belum siap untuk ekspor JSON.');
  }
  _Body._(body).appendChild(anchor);
  anchor.click();
  anchor.remove();
  Timer(const Duration(seconds: 1), () => _revokeObjectUrl(url.toJS));
}
