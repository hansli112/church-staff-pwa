import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The white of ios/Runner's LaunchScreen.storyboard, whose LaunchImage is
/// one clear pixel.
const _launchScreenColor = Color(0xFFFFFFFF);

/// The iPhone app draws its launch screen again while it starts, until
/// main's own runApp takes its place (#339d).
///
/// iOS hands the link that opened a closed app (the home-screen widget, a
/// church URL) to Flutter, which waits three seconds for a first frame and
/// then drops it. Drawn early, the link arrives and StartLink keeps it.
///
/// No app widget here: one would take the link for itself.
void showLaunchScreenWhileStarting() {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return;
  runApp(const ColoredBox(color: _launchScreenColor));
}
