import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/launch_screen.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/state/start_link.dart';

import '../support/harness.dart';
import '../support/seed.dart';
import 'shared_import_test.dart' show at, jump, openUrl;

/// A day's row on the home-screen widget.
String row(String day) => 'https://marthasit.com/c/grace?to=%2Frosters%2Fsunday%2F$day';

/// The app starting on [b], as main does, asked for [urls] before it is
/// drawn: how Android brings back a task whose process it had ended.
Future<void> startAskedFor(WidgetTester tester, MemoryBackend b, List<String> urls) async {
  final link = StartLink()..listen();
  for (final url in urls) {
    await openUrl(tester, url, settled: false);
  }
  await pumpApp(tester, b, overrides: [startLinkProvider.overrideWithValue(link)]);
}

void main() {
  testWidgets("a widget's day tapped with the app's process gone opens that day", (tester) async {
    await startAskedFor(tester, seededChurch(), [row('2026-10-04')]);
    expect(at(tester), '/rosters/sunday/2026-10-04');
  });

  testWidgets('so it does with the app first started on another day', (tester) async {
    tester.platformDispatcher.defaultRouteNameTestValue = row('2026-10-11');
    await startAskedFor(tester, seededChurch(), [row('2026-10-04')]);
    expect(at(tester), '/rosters/sunday/2026-10-04');
  });

  testWidgets("the iPhone's share extension opening the app is no page to go to", (tester) async {
    await startAskedFor(tester, seededChurch(), [row('2026-10-04'), jump]);
    expect(at(tester), '/rosters/sunday/2026-10-04');
  });

  testWidgets('once started, the next day tapped opens too', (tester) async {
    await startAskedFor(tester, seededChurch(), [row('2026-10-04')]);
    await openUrl(tester, row('2026-10-11'));
    expect(at(tester), '/rosters/sunday/2026-10-11');
  });

  testWidgets('the day tapped while the iPhone app is starting opens that day', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final link = StartLink()..listen();
    showLaunchScreenWhileStarting();
    await tester.pump();
    // Sent once that frame is drawn, the app not yet ready.
    await openUrl(tester, row('2026-10-04'), settled: false);
    await pumpApp(tester, seededChurch(), overrides: [startLinkProvider.overrideWithValue(link)]);
    expect(at(tester), '/rosters/sunday/2026-10-04');
    debugDefaultTargetPlatformOverride = null;
  });
}
