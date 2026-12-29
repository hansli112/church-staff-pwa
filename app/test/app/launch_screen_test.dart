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

  // The system fades its launch screen into the app; the one drawn again
  // must not turn into it at once, white to black in dark mode.
  testWidgets('it fades into the app, which can be tapped at once', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    var taps = 0;
    final app = GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => taps++);
    await tester.pumpWidget(fadingFromLaunchScreen(app));
    double cover() => tester.widget<FadeTransition>(find.byType(FadeTransition)).opacity.value;
    expect(tester.widget<ColoredBox>(find.byType(ColoredBox)).color, const Color(0xFFFFFFFF));
    expect(cover(), 1);
    await tester.tapAt(const Offset(10, 10));
    expect(taps, 1);
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(cover(), inExclusiveRange(0, 1));
    await tester.pump(const Duration(milliseconds: 150));
    expect(cover(), 0);
    debugDefaultTargetPlatformOverride = null;
  });

  // The app's second frame, where it opens the link's page, is slow: a fade
  // already under way would be over by the frame after it.
  testWidgets('a slow page does not use up the fade', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await tester.pumpWidget(fadingFromLaunchScreen(const SizedBox()));
    double cover() => tester.widget<FadeTransition>(find.byType(FadeTransition)).opacity.value;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(cover(), 1);
    await tester.pump(const Duration(milliseconds: 100));
    expect(cover(), inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    debugDefaultTargetPlatformOverride = null;
  });

  // docs/design.md: with Reduce Motion on, it is replaced at once. The fade
  // is outside MarthaApp, so StillForReducedMotion does not reach it.
  testWidgets('with Reduce Motion on, the app is there with no fade', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    const app = SizedBox();
    for (final features in const [
      FakeAccessibilityFeatures(reduceMotion: true),
      FakeAccessibilityFeatures(disableAnimations: true),
    ]) {
      tester.platformDispatcher.accessibilityFeaturesTestValue = features;
      expect(fadingFromLaunchScreen(app), same(app), reason: '$features');
    }
    debugDefaultTargetPlatformOverride = null;
  });

  test('other platforms get the app as it is', () {
    const app = SizedBox();
    for (final platform in TargetPlatform.values.where((p) => p != TargetPlatform.iOS)) {
      debugDefaultTargetPlatformOverride = platform;
      expect(fadingFromLaunchScreen(app), same(app), reason: '$platform');
    }
    debugDefaultTargetPlatformOverride = null;
  });

  // main() itself runs on no test's platform, so its two calls are read.
  test('main draws it before it waits, and the app fades in from it', () {
    final source = File('lib/main.dart').readAsStringSync().replaceAll(RegExp(r'//.*'), '');
    final main = source.substring(source.indexOf('Future<void> main()'));
    final listening = main.indexOf('StartLink()..listen()');
    final drawing = main.indexOf('showLaunchScreenWhileStarting();');
    expect(listening, isNonNegative);
    expect(drawing, greaterThan(listening));
    expect(drawing, lessThan(main.indexOf(RegExp(r'\bawait\b'))));
    final last = main.substring(main.lastIndexOf(RegExp(r'\brunApp\(')));
    expect(last, matches(RegExp(r'^runApp\(\s*fadingFromLaunchScreen\(')));
  });
}
