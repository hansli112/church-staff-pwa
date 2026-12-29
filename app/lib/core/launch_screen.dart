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
/// frame: without this, dark mode goes from white to black at once.
Widget fadingFromLaunchScreen(Widget app) {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return app;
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
    // Not from the first frame: runApp's own carries the time of the last one
    // drawn, seconds ago, and the next is slow while the app opens the link's
    // page. A fade that started in either would be over before it was seen.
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
