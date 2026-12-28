import 'dart:js_interop';

import 'consent_types.dart';

@JS('marthaConsent')
external _Script? get _script;

extension type _Script._(JSObject _) implements JSObject {
  external void onChange(JSFunction changed);
  external void onBox(JSFunction changed);
  external void use(String measurementId);
  external void speak(String tag);
  external void place(double px);
  external void open();
}

/// The script in this page; null when the page has none. [measurementId]:
/// the GA4 stream it switches off when consent is taken back.
CookieConsent? pageConsent({required String? measurementId}) {
  final script = _script;
  if (script == null) return null;
  if (measurementId != null && measurementId.isNotEmpty) script.use(measurementId);
  return _PageConsent(script);
}

class _PageConsent implements CookieConsent {
  _PageConsent(this._script);

  final _Script _script;

  @override
  void listen(void Function(ConsentState state, bool europe, bool pressed) changed) => _script.onChange(
    ((String state, bool europe, bool pressed) => changed(ConsentState.values.byName(state), europe, pressed)).toJS,
  );

  @override
  void onBox(void Function(double height) changed) => _script.onBox(((double height) => changed(height)).toJS);

  @override
  void speak(String tag) => _script.speak(tag);

  @override
  void place(double px) => _script.place(px);

  @override
  void open() => _script.open();
}
