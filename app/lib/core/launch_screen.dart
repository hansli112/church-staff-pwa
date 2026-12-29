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

/// [app] fading in from that screen, as iOS fades its own into the first
/// frame: without this, dark mode goes from white to black at once. With
/// Reduce Motion on, it is at once: docs/design.md. This is outside
/// MarthaApp, so StillForReducedMotion does not reach here.
Widget fadingFromLaunchScreen(Widget app) {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return app;
  final features = WidgetsBinding.instance.platformDispatcher.accessibilityFeatures;
  if (features.reduceMotion || features.disableAnimations) return app;
  return Stack(
    textDirection: TextDirection.ltr,
    fit: StackFit.expand,
    children: [
      app,
      const IgnorePointer(child: _FadingLaunchScreen()),
    ],
  );
}

class _FadingLaunchScreen extends StatefulWidget {
  const _FadingLaunchScreen();

  @override
  State<_FadingLaunchScreen> createState() => _FadingLaunchScreenState();
}

class _FadingLaunchScreenState extends State<_FadingLaunchScreen> {
  var _opacity = 1.0;

  @override
  void initState() {
    super.initState();
    // Two frames first: in the app's second it opens the link's page, which is
    // slow enough to use up the 200 ms of a fade already under way.
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) {
      binding
        ..addPostFrameCallback((_) {
          if (mounted) setState(() => _opacity = 0);
        })
        ..scheduleFrame();
    });
  }

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    opacity: _opacity,
    duration: const Duration(milliseconds: 200),
    child: const ColoredBox(color: _launchScreenColor),
  );
}
