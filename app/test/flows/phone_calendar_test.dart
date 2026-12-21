import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/data/memory/memory_backend.dart';

import '../support/harness.dart';
import '../support/seed.dart';

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(findShown(text).last);
  await tester.pump();
  await tester.tap(findShown(text).last);
  await settle(tester);
}

/// 設定 → 服事加到手機日曆, as Mei.
Future<MemoryBackend> open(WidgetTester tester, {double textScale = 1}) async {
  final b = seededChurch(as: staffMei);
  await pumpApp(tester, b, textScale: textScale);
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me');
  await settle(tester);
  await tapText(tester, '服事加到手機日曆');
  return b;
}

String meisUrl(MemoryBackend b) => b.phoneCalendars[('grace', 'mei')]!;

final iPhone = TargetPlatformVariant.only(TargetPlatform.iOS);
final android = TargetPlatformVariant.only(TargetPlatform.android);
final mac = TargetPlatformVariant.only(TargetPlatform.macOS);

/// The links shown on the page.
List<String> shownLinks(WidgetTester tester) => [
  for (final t in tester.widgetList<Text>(find.byType(Text)))
    if (t.data case final data? when data.contains('/ical/')) data,
];

void main() {
  testWidgets('the row is under 不能服事的日子 and opens a page of the same name', (tester) async {
    await pumpApp(tester, seededChurch(as: staffMei));
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me');
    await settle(tester);
    final rows = [for (final r in tester.widgetList<ListRow>(find.byType(ListRow))) r.title];
    expect(rows[rows.indexOf('不能服事的日子') + 1], '服事加到手機日曆');
    await tapText(tester, '服事加到手機日曆');
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('服事加到手機日曆')), findsOneWidget);
  });

  group('on an iPhone', () {
    testWidgets('加到 iPhone 日曆 opens the link as a calendar to subscribe to', (tester) async {
      final launches = captureLaunches();
      final b = await open(tester);
      expect(findShown('服事表有改會跟著更新，但不會馬上看到'), findsOneWidget);
      expect(findShown('拿到連結的人都看得到你的服事，不要傳給別人'), findsOneWidget);
      await tapText(tester, '加到 iPhone 日曆');
      expect(launches.opened, [meisUrl(b).replaceFirst('https://', 'webcal://')]);
      // On the web, this page's window: a new tab would stay behind, empty.
      expect(launches.windows, ['_self']);
    }, variant: iPhone);

    testWidgets('複製連結 copies it', (tester) async {
      final out = captureOutbox(tester);
      final b = await open(tester);
      await tapText(tester, '複製連結');
      expect(out.copied, [meisUrl(b)]);
      expect(find.text('已複製連結'), findsOneWidget);
    }, variant: iPhone);

    testWidgets('用 Google 日曆 shows the steps for a computer', (tester) async {
      await open(tester);
      await tapText(tester, '用 Google 日曆');
      expect(findShown('把連結傳到電腦'), findsOneWidget);
      expect(findShown('貼上連結，按「新增日曆」'), findsOneWidget);
    }, variant: iPhone);

    testWidgets('重設連結 asks first; 取消 leaves the link as it is', (tester) async {
      final b = await open(tester);
      final before = meisUrl(b);
      await tapText(tester, '重設連結');
      expect(find.text('重設連結？'), findsOneWidget);
      expect(findShown('舊連結會失效，日曆要重新加一次'), findsOneWidget);
      await tapText(tester, '取消');
      expect(meisUrl(b), before);
    }, variant: iPhone);

    testWidgets('重設連結: 複製連結 meanwhile waits for the new link, never the old one', (tester) async {
      final out = captureOutbox(tester);
      final b = await open(tester);
      final before = meisUrl(b);
      final held = b.phoneCalendarHeld = Completer<void>();
      await tapText(tester, '重設連結');
      await tapText(tester, '重設');
      expect(find.text('重設連結？'), findsNothing, reason: 'the page is there to use meanwhile');
      await tapText(tester, '複製連結');
      expect(out.copied, isEmpty);
      held.complete();
      await settle(tester);
      expect(meisUrl(b), isNot(before));
      expect(out.copied, [meisUrl(b)]);
    }, variant: iPhone);

    testWidgets('重設連結 says so when done', (tester) async {
      await open(tester);
      await tapText(tester, '重設連結');
      await tapText(tester, '重設');
      expect(find.text('已重設連結'), findsOneWidget);
    }, variant: iPhone);

    testWidgets('offline, resetting says why it did not and the link stays', (tester) async {
      final b = await open(tester);
      final before = meisUrl(b);
      b.setOnline(false);
      await settle(tester);
      await tapText(tester, '重設連結');
      await tapText(tester, '重設');
      expect(find.text('已重設連結'), findsNothing);
      expect(find.text('離線中，連線後才能儲存'), findsOneWidget);
      expect(meisUrl(b), before);
    }, variant: iPhone);

    testWidgets('opened offline, copying says why; online again, it works', (tester) async {
      final out = captureOutbox(tester);
      final b = seededChurch(as: staffMei);
      await pumpApp(tester, b);
      b.setOnline(false);
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me/phone-calendar');
      await settle(tester);
      await tapText(tester, '複製連結');
      expect(out.copied, isEmpty);
      expect(findShown('連不上網路，請檢查後再試一次'), findsOneWidget);
      b.setOnline(true);
      await settle(tester);
      await tapText(tester, '複製連結');
      expect(out.copied, [meisUrl(b)]);
    }, variant: iPhone);

    testWidgets('重設連結, left and opened again meanwhile: the new link, never the old one', (tester) async {
      final out = captureOutbox(tester);
      final b = await open(tester);
      final before = meisUrl(b);
      final held = b.phoneCalendarHeld = Completer<void>();
      await tapText(tester, '重設連結');
      await tapText(tester, '重設');
      await tester.binding.handlePopRoute();
      await settle(tester);
      await tapText(tester, '服事加到手機日曆');
      await tapText(tester, '複製連結');
      expect(out.copied, isEmpty, reason: 'not the old link');
      held.complete();
      await settle(tester);
      expect(meisUrl(b), isNot(before));
      expect(out.copied, [meisUrl(b)]);
      await tapText(tester, '複製連結');
      expect(out.copied, [meisUrl(b), meisUrl(b)]);
    }, variant: iPhone);
  });

  testWidgets('on a Mac, 加到 Mac 日曆', (tester) async {
    final launches = captureLaunches();
    final b = await open(tester);
    expect(find.text('加到 iPhone 日曆'), findsNothing);
    await tapText(tester, '加到 Mac 日曆');
    expect(launches.opened, [meisUrl(b).replaceFirst('https://', 'webcal://')]);
  }, variant: mac);

  group('on Android', () {
    testWidgets('the steps at once: the link to copy or share, then Google Calendar on a computer', (tester) async {
      final out = captureOutbox(tester);
      final b = await open(tester);
      expect(find.text('加到 iPhone 日曆'), findsNothing);
      for (final step in const [
        '把連結傳到電腦',
        '在電腦上開啟 Google 日曆',
        '點左側「其他日曆」旁的 +，選「加入日曆網址」',
        '貼上連結，按「新增日曆」',
        '手機的 Google 日曆 App 不能加，要用電腦。加好後手機上也看得到，服事表有改會跟著更新，但不會馬上看到。',
        '拿到連結的人都看得到你的服事，不要傳給別人',
      ]) {
        expect(findShown(step), findsOneWidget, reason: step);
      }
      expect(find.text(meisUrl(b)), findsOneWidget);
      await tapText(tester, '複製連結');
      expect(out.copied, [meisUrl(b)]);
      await tapText(tester, '分享');
      expect(out.sharedTexts, [meisUrl(b)]);
    }, variant: android);

    testWidgets('重設連結 shows the new link', (tester) async {
      final b = await open(tester);
      final before = meisUrl(b);
      await tapText(tester, '重設連結');
      await tapText(tester, '重設');
      expect(find.text(before), findsNothing);
      expect(find.text(meisUrl(b)), findsOneWidget);
    }, variant: android);

    testWidgets('重設連結 before the link was read: the new link, not the old one read late', (tester) async {
      final out = captureOutbox(tester);
      final b = seededChurch(as: staffMei);
      final read = b.phoneCalendarReadHeld = Completer<void>();
      await pumpApp(tester, b);
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me/phone-calendar');
      await settle(tester);
      final before = meisUrl(b);
      await tapText(tester, '重設連結');
      await tapText(tester, '重設');
      b.phoneCalendarReadHeld = null;
      read.complete();
      await settle(tester);
      expect(meisUrl(b), isNot(before));
      expect(shownLinks(tester), [meisUrl(b)]);
      await tapText(tester, '複製連結');
      expect(out.copied, [meisUrl(b)]);
    }, variant: android);

    testWidgets('重設連結, left and opened again meanwhile: the new link shown', (tester) async {
      final b = await open(tester);
      final held = b.phoneCalendarHeld = Completer<void>();
      await tapText(tester, '重設連結');
      await tapText(tester, '重設');
      await tester.binding.handlePopRoute();
      await settle(tester);
      await tapText(tester, '服事加到手機日曆');
      held.complete();
      await settle(tester);
      expect(shownLinks(tester), [meisUrl(b)]);
    }, variant: android);

    testWidgets('offline, resetting fails and the link shown stays', (tester) async {
      final b = await open(tester);
      final before = meisUrl(b);
      b.setOnline(false);
      await settle(tester);
      await tapText(tester, '重設連結');
      await tapText(tester, '重設');
      expect(meisUrl(b), before);
      expect(shownLinks(tester), [before]);
      expect(find.text('連不上網路，請檢查後再試一次'), findsNothing);
    }, variant: android);

    testWidgets('the link slow to come: nothing for a second, then a spinner', (tester) async {
      final b = seededChurch(as: staffMei);
      final read = b.phoneCalendarReadHeld = Completer<void>();
      await pumpApp(tester, b);
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me/phone-calendar');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      read.complete();
      await settle(tester);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(shownLinks(tester), [meisUrl(b)]);
    }, variant: android);

    testWidgets('large text fits', (tester) async {
      await open(tester, textScale: 2);
      expect(tester.takeException(), isNull);
    }, variant: android);
  });
}
