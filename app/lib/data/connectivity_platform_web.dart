import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

bool get online => web.window.navigator.onLine;

Stream<bool> get changes {
  late final StreamController<bool> out;
  final on = ((web.Event _) => out.add(true)).toJS;
  final off = ((web.Event _) => out.add(false)).toJS;
  // Safari fails every request while it asks about a download, and tells of
  // neither: back in front, the browser is asked again.
  final front = ((web.Event _) => out.add(web.window.navigator.onLine)).toJS;
  out = StreamController<bool>(
    onListen: () {
      web.window.addEventListener('online', on);
      web.window.addEventListener('offline', off);
      web.window.addEventListener('focus', front);
    },
    onCancel: () {
      web.window.removeEventListener('online', on);
      web.window.removeEventListener('offline', off);
      web.window.removeEventListener('focus', front);
    },
  );
  return out.stream;
}
