import 'dart:async';
import 'dart:ui' show Display, FlutterView;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Below this shortest side (logical pixels) a screen is a phone's, as
/// Material's compact/medium breakpoint has it.
const _tabletShortestSide = 600.0;

/// Whether a device whose whole screen is [screen] (logical pixels) keeps
/// to portrait: a phone does, a tablet turns. An unmeasured screen is left
/// alone.
bool locksPortrait(Size screen) => !screen.isEmpty && screen.shortestSide < _tabletShortestSide;

/// Keeps phones upright; tablets and the web turn as they like. In Dart, so
/// a patch brings it before a store build's Info.plist does. Measured on the
/// screen rather than the window, so an iPad opened in Slide Over is still
/// an iPad, and measured again whenever the metrics change, so a foldable
/// turns once unfolded and keeps upright once folded.
void lockPortraitOnPhones() {
  if (kIsWeb) return;
  WidgetsBinding.instance.addObserver(_PortraitLock()..apply());
}

class _PortraitLock with WidgetsBindingObserver {
  bool? _locked;

  void apply() {
    final views = WidgetsBinding.instance.platformDispatcher.views;
    if (views.isEmpty) return;
    final screen = _screenOf(views.first);
    // Not measured yet: didChangeMetrics comes once it is.
    if (screen.isEmpty) return;
    final lock = locksPortrait(screen);
    if (lock == _locked) return;
    _locked = lock;
    unawaited(SystemChrome.setPreferredOrientations(lock ? const [DeviceOrientation.portraitUp] : const []));
  }

  @override
  void didChangeMetrics() => apply();
}

Size _screenOf(FlutterView view) {
  // A view asks the engine for its display, which may not be known yet.
  Display? display;
  try {
    display = view.display;
  } on Object {
    display = null;
  }
  if (display != null && !display.size.isEmpty) return display.size / display.devicePixelRatio;
  return view.physicalSize / view.devicePixelRatio;
}
