import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/state/app_update.dart';

import '../state/app_update_test.dart' show Updates;
import '../support/harness.dart';
import '../support/seed.dart';

/// 設定, then 關於馬大別忙 near its foot.
Future<void> openAbout(WidgetTester tester) async {
  await tester.tap(find.text('設定').last);
  await settle(tester);
  await tester.scrollUntilVisible(find.text('關於馬大別忙'), 180, scrollable: find.byType(Scrollable).last);
  await tester.ensureVisible(find.text('關於馬大別忙'));
  await settle(tester);
  await tester.tap(find.text('關於馬大別忙'));
  await settle(tester);
}

void main() {
  testWidgets('running release stays readable without overflow at enlarged text size', (tester) async {
    final updates = Updates()..runningVersion = '0123456789abcdefabcd';
    await pumpApp(
      tester,
      seededChurch(),
      textScale: 2,
      overrides: [appUpdateGatewayProvider.overrideWithValue(updates)],
    );
    await openAbout(tester);
    expect(find.text('0123456789abcdefabcd'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('關於 shows the running release and update checks do not refresh the page', (tester) async {
    final updates = Updates();
    await pumpApp(tester, seededChurch(), overrides: [appUpdateGatewayProvider.overrideWithValue(updates)]);
    await openAbout(tester);
    expect(find.text('running-release'), findsOneWidget);
    await tester.tap(find.text('檢查更新'));
    await settle(tester);
    expect(find.text('running-release'), findsOneWidget);
    expect(find.text('重新整理'), findsOneWidget);
    expect(updates.reloads, 0);
  });

  Future<StreamController<void>> pumpWeb(WidgetTester tester, Updates updates) async {
    final triggers = StreamController<void>.broadcast();
    addTearDown(triggers.close);
    await pumpApp(
      tester,
      seededChurch(as: staffMei),
      overrides: [
        appUpdateGatewayProvider.overrideWithValue(updates),
        updateCheckTriggersProvider.overrideWithValue(triggers.stream),
      ],
    );
    return triggers;
  }

  testWidgets('back in this tab with a new version: 「有新版本 · 重新整理」 at the foot, and it reloads where it was', (
    tester,
  ) async {
    final updates = Updates();
    final triggers = await pumpWeb(tester, updates);
    await tester.tap(find.text('服事表').last);
    await settle(tester);
    triggers.add(null);
    await settle(tester);
    expect(find.text('有新版本'), findsOneWidget);
    expect(updates.reloads, 0, reason: 'found, downloaded, not applied');
    await tester.tap(find.text('重新整理'));
    await settle(tester);
    expect(updates.activations, 1);
    expect(updates.reloads, 1);
  });

  testWidgets('offered once: let go, it does not come back for the same version', (tester) async {
    final updates = Updates();
    final triggers = await pumpWeb(tester, updates);
    triggers.add(null);
    await settle(tester);
    expect(find.text('有新版本'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await settle(tester);
    expect(find.text('有新版本'), findsNothing);
    triggers.add(null);
    await settle(tester);
    expect(find.text('有新版本'), findsNothing);
  });

  testWidgets('while editing it waits; once done it is offered', (tester) async {
    final updates = Updates();
    final triggers = await pumpWeb(tester, updates);
    await tester.tap(find.text('設定').last);
    await settle(tester);
    await tester.tap(find.text(staffMei.name).first);
    await settle(tester);
    await tester.tap(find.text('名字'));
    await settle(tester);
    triggers.add(null);
    await settle(tester);
    expect(find.text('有新版本'), findsNothing);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text('有新版本'), findsOneWidget);
    expect(updates.reloads, 0);
  });
}
