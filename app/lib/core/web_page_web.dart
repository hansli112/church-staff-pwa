import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

/// Takes down the page's loading screen (web/index.html, filled in by
/// functions/src/churchPage.ts), which covers the app until then.
void hideSplash() => web.document.getElementById('splash')?.remove();

/// The browser's user agent, which tells an app's built-in browser apart.
String userAgent() => web.window.navigator.userAgent;

/// The release that booted this page (`0123456789abcdef0123`, put in by
/// scripts/release-web.mjs), the one 關於 shows; null outside a deployed
/// page. Read here, not from the update script, which says `development`
/// where it cannot update (no service worker: Firefox's private windows).
String? bootRelease() {
  try {
    final boot = globalContext['marthaBootRelease'] as JSObject?;
    final id = (boot?['id'] as JSString?)?.toDart;
    return id != null && RegExp(r'^[0-9a-f]{20}$').hasMatch(id) ? id : null;
  } catch (_) {
    return null;
  }
}

/// How much memory the page uses, for an error report: the wasm renderer's
/// (skwasm; Chrome, on computers and Android) and the JavaScript heap
/// (Chrome's performance.memory, which has the app's own objects too):
/// `skwasm 64 MB, heap 120 MB`. Null when the browser tells neither.
String? pageMemory() {
  final parts = <String>[];
  try {
    final skwasm = globalContext['_flutter_skwasmInstance'] as JSObject?;
    final memory = skwasm?['wasmMemory'] as JSObject?;
    final buffer = memory?['buffer'] as JSObject?;
    final bytes = buffer?['byteLength'] as JSNumber?;
    if (bytes != null) parts.add('skwasm ${_megabytes(bytes)} MB');
  } catch (_) {}
  try {
    final memory = (web.window.performance as JSObject)['memory'] as JSObject?;
    final used = memory?['usedJSHeapSize'] as JSNumber?;
    if (used != null) parts.add('heap ${_megabytes(used)} MB');
  } catch (_) {}
  return parts.isEmpty ? null : parts.join(', ');
}

int _megabytes(JSNumber bytes) => (bytes.toDartDouble / (1024 * 1024)).round();

/// Opened from the home screen: Android's display mode, or iOS's own flag.
bool isStandalone() =>
    web.window.matchMedia('(display-mode: standalone)').matches ||
    (web.window.navigator as _Navigator).standalone == true;

/// How many fingers the screen takes: an iPad says it is a Mac, but a Mac
/// has no touch screen.
int touchPoints() => web.window.navigator.maxTouchPoints;

/// The church whose page this is (functions/src/churchPage.ts): its
/// manifest is what adding to the home screen takes, name, icon and start
/// URL. Null for the plain app page. Set when the page loads, so moving
/// within the app does not change it.
String? pageChurchId() {
  final href = web.document.querySelector('link[rel=manifest]')?.getAttribute('href');
  return RegExp(r'^/c/([^/]+)/manifest\.json$').firstMatch(href ?? '')?.group(1);
}

/// Loads [location] as a new page, from the server.
void loadPage(String location) => web.window.location.assign(location);

/// Calls [restored] each time the browser's back or forward button brings
/// this page back as it was left, not loaded anew (the back/forward cache).
/// Returns what stops watching.
void Function() watchPageRestored(void Function() restored) {
  final listener = ((web.PageTransitionEvent event) {
    if (event.persisted) restored();
  }).toJS;
  web.window.addEventListener('pageshow', listener);
  return () => web.window.removeEventListener('pageshow', listener);
}

/// Chrome's offer to install the page (`beforeinstallprompt`), kept by
/// web/index.html until used: it fires before the app starts.
@JS('marthaInstallPrompt')
external JSObject? _installPrompt;

/// Whether Chrome has offered to install the page.
bool installOffered() => _installPrompt != null;

/// Shows Chrome's install dialog; true when it was installed. An offer
/// works once.
Future<bool> showInstall() async {
  final offer = _installPrompt as _InstallPrompt?;
  if (offer == null) return false;
  _installPrompt = null;
  await offer.prompt().toDart;
  return (await offer.userChoice.toDart).outcome == 'accepted';
}

/// Calls [changed] whenever Chrome's install offer comes or goes
/// (web/index.html says so); the returned function stops it.
void Function() watchInstallOffer(void Function() changed) {
  final listener = ((web.Event _) => changed()).toJS;
  web.window.addEventListener(_installOfferChanged, listener);
  return () => web.window.removeEventListener(_installOfferChanged, listener);
}

const _installOfferChanged = 'martha-install-offer';

extension type _Navigator._(JSObject _) implements JSObject {
  external bool? get standalone;
}

extension type _InstallPrompt._(JSObject _) implements JSObject {
  external JSPromise<JSAny?> prompt();
  external JSPromise<_Choice> get userChoice;
}

extension type _Choice._(JSObject _) implements JSObject {
  external String get outcome;
}
