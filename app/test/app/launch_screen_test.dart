import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:martha/core/launch_screen.dart';

/// The Android launch screen is the icon's paper, which tool/generate_icons.dart
/// keeps in its `paper`; a launch screen of another beige shows an edge.
void main() {
  test("the launch screen's beige is the icon's paper", () {
    final paper = RegExp(
      r'const paper = \((\d+), (\d+), (\d+)\);',
    ).firstMatch(File('tool/generate_icons.dart').readAsStringSync())!;
    final hex = [
      for (var i = 1; i <= 3; i++) int.parse(paper[i]!).toRadixString(16).padLeft(2, '0'),
    ].join().toUpperCase();
    final colors = File('android/app/src/main/res/values/colors.xml').readAsStringSync();
    expect(colors, contains('<color name="splash">#$hex</color>'));
  });

  test('every Android version and both themes start on it, with the splash icon', () {
    for (final theme in ['values-v31', 'values-night-v31']) {
      final styles = File('android/app/src/main/res/$theme/styles.xml').readAsStringSync();
      expect(styles, contains('<item name="android:windowSplashScreenBackground">@color/splash</item>'), reason: theme);
      expect(
        styles,
        contains('<item name="android:windowSplashScreenAnimatedIcon">@drawable/splash_icon</item>'),
        reason: theme,
      );
    }
    final older = File('android/app/src/main/res/drawable/launch_background.xml').readAsStringSync();
    expect(older, contains('@color/splash'));
    expect(older, contains('@drawable/splash_icon'));
  });

  // iOS drops the link that opened the app when nothing is drawn within
  // three seconds of it (#339d), so there the launch screen is drawn again
  // while the app starts.
  testWidgets('only the iPhone app draws a screen before it is ready', (tester) async {
    for (final platform in TargetPlatform.values) {
      debugDefaultTargetPlatformOverride = platform;
      await tester.pumpWidget(const SizedBox());
      showLaunchScreenWhileStarting();
      await tester.pump();
      expect(
        find.byType(ColoredBox),
        platform == TargetPlatform.iOS ? findsOneWidget : findsNothing,
        reason: '$platform',
      );
    }
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('it looks like the launch screen it follows', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    showLaunchScreenWhileStarting();
    await tester.pump();
    expect(tester.widget<ColoredBox>(find.byType(ColoredBox)).color, const Color(0xFFFFFFFF));
    debugDefaultTargetPlatformOverride = null;

    // What it copies: white, with a picture that shows nothing.
    final storyboard = File('ios/Runner/Base.lproj/LaunchScreen.storyboard').readAsStringSync();
    expect(storyboard, contains('<color key="backgroundColor" red="1" green="1" blue="1" alpha="1"'));
    for (final scale in ['', '@2x', '@3x']) {
      final path = 'ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage$scale.png';
      final picture = img.decodePng(File(path).readAsBytesSync())!;
      expect(picture.every((pixel) => pixel.a == 0), isTrue, reason: path);
    }
  });
}
