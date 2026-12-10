part of '../../ar_engine_web.dart';

Object? getProperty(Object? object, String property) {
  if (object is Map) return object[property];
  return _readJsValue(_asJsObject(object).getProperty<JSAny?>(property.toJS));
}

void setProperty(Object? object, String property, Object? value) {
  _asJsObject(object).setProperty(property.toJS, _toJsValue(value));
}

Object? callMethod(Object? object, String method, List<Object?> arguments) =>
    _readJsValue(
      _asJsObject(object).callMethodVarArgs<JSAny?>(
        method.toJS,
        _toJsArguments(arguments),
      ),
    );

Object? callConstructor(Object? constructor, List<Object?> arguments) =>
    (constructor as JSFunction).callAsConstructorVarArgs<JSObject>(
      _toJsArguments(arguments),
    );

Future<T> promiseToFuture<T>(Object? promise) async {
  final value = await (promise as JSPromise<JSAny?>).toDart;
  return _readJsValue(value) as T;
}

JSExportedDartFunction _allowInteropFrame(
  void Function(JSAny?, JSAny?) function,
) =>
    function.toJS;

JSExportedDartFunction _allowInteropForEach(
  void Function(JSAny?, JSAny?, JSAny?) function,
) =>
    function.toJS;

JSExportedDartFunction _allowInteropValue(
  void Function(JSAny?) function,
) =>
    function.toJS;

JSAny? jsify(Object? object) => _toJsValue(object);

JSAny? _toJsValue(Object? object) => object.jsify();

List<JSAny?> _toJsArguments(List<Object?> arguments) =>
    arguments.map<JSAny?>(_toJsValue).toList();

JSObject _asJsObject(Object? object) {
  if (object != null) return JSObject.fromInteropObject(object);
  throw ArgumentError.value(object, 'object', 'Expected a JavaScript object');
}

Object? _readJsValue(JSAny? value) {
  if (value == null) return null;
  if (value.isA<JSArray<JSAny?>>()) {
    return (value as JSArray<JSAny?>).toDart.map(_readJsValue).toList();
  }
  if (value.isA<JSString>() ||
      value.isA<JSNumber>() ||
      value.isA<JSBoolean>() ||
      value.isA<JSArrayBuffer>() ||
      value.isA<JSTypedArray>()) {
    return value.dartify();
  }
  return value;
}

web.HTMLCanvasElement _ensureCanvas() =>
    _sharedCanvas ??= web.HTMLCanvasElement()
      ..id = 'ar-engine-canvas'
      ..style.cssText =
          'position:absolute;top:0;left:0;width:100%;height:100%;';

Uint8List _decodeDataUrl(String dataUrl) {
  final comma = dataUrl.indexOf(',');
  if (comma == -1) return Uint8List(0);

  final metadata = dataUrl.substring(0, comma).toLowerCase();
  final payload = dataUrl.substring(comma + 1);
  if (metadata.contains(';base64')) {
    return base64Decode(payload);
  }
  return Uint8List.fromList(utf8.encode(Uri.decodeComponent(payload)));
}
