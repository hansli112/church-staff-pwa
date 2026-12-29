import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import '../../state/push.dart';

/// Notifications tapped while a tab of the app is open.
///
/// The Firebase service worker then only focuses that tab and posts it a
/// `notification-clicked` message, which neither the JS SDK nor FlutterFire
/// acts on (onMessageOpenedApp never fires on the web). With no tab open it
/// opens the notification's link instead, and the URL does the routing.
Stream<OpenedPush> webNotificationClicks() {
  final out = StreamController<OpenedPush>();
  void onMessage(web.MessageEvent e) {
    final m = e.data.dartify();
    if (m is! Map || m['isFirebaseMessaging'] != true || m['messageType'] != 'notification-clicked') return;
    final data = m['data'];
    final link = data is Map ? data['link'] : null;
    final kind = data is Map ? data['kind'] : null;
    if (link is String) out.add((link: link, kind: kind is String ? kind : null));
  }

  final listener = onMessage.toJS;
  out.onListen = () => web.window.navigator.serviceWorker.addEventListener('message', listener);
  out.onCancel = () => web.window.navigator.serviceWorker.removeEventListener('message', listener);
  return out.stream;
}

/// The number on the installed web app's icon (the Badging API: an iPhone's
/// home-screen app, an installed Chrome app). Elsewhere nothing shows it.
Future<void> setWebAppBadge(int count) async {
  final navigator = web.window.navigator;
  if (!navigator.has('setAppBadge')) return;
  try {
    await (count > 0 ? navigator.setAppBadge(count) : navigator.clearAppBadge()).toDart;
  } catch (_) {
    // Refused (no notification permission on an iPhone): nothing to show.
  }
}
