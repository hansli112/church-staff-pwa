import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/data/backend.dart' show CloudErrorCode, CloudException, WarmUp;
import 'package:martha/domain/day.dart';
import 'package:martha/domain/event_roster.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/features/calendar/month_grid.dart';
import 'package:martha/state/calendar.dart';
import 'package:martha/state/session.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../support/calendar.dart';
import '../support/harness.dart';
import '../support/seed.dart';
import '../support/telemetry.dart';

Future<void> go(WidgetTester tester, String location) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
  await settle(tester);
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(shownText(text).last);
  await settle(tester);
}

const calendarEditor = Member(uid: 'cal', name: '行事曆同工', groups: {Group.calendarEditors});

/// The day [n] on the month grid.
Finder gridDay(int n) => find.descendant(of: find.byType(MonthGrid), matching: find.text('$n'));

/// [text] in the agenda below the month grid.
Finder inAgenda(String text) => find.descendant(of: find.byType(ListSection), matching: shownText(text));

void main() {
  testWidgets("the month's events are one list, each day's date beside its first", (tester) async {
    final b = seededChurch()..connectCalendar('grace', calendarName: '教會行事曆');
    b.calendarEvents['grace'] = [
      CalendarEvent(id: 'a', title: '禱告會', start: DateTime(2026, 10, 9, 19), end: DateTime(2026, 10, 9, 21)),
      CalendarEvent(id: 'b', title: '同工會', start: DateTime(2026, 10, 9, 21), end: DateTime(2026, 10, 9, 22)),
      CalendarEvent(id: 'c', title: '洗禮班', start: DateTime(2026, 10, 17, 10), end: DateTime(2026, 10, 17, 12)),
    ];
    // Not Taiwan's 國定假日 too (holidays_test.dart).
    await pumpApp(tester, b, savedPrefs: const {'calendar_national_holidays': false});
    await go(tester, '/calendar');
    expect(find.byType(ListSection), findsOneWidget, reason: 'no heading and card a day');
    expect(find.byType(DateBlock), findsNWidgets(2), reason: "the 9th's once, the 17th's");
    expect(inAgenda('同工會'), findsOneWidget);
  });

  testWidgets("every event's time is under its name, its place after it; nothing on the right", (tester) async {
    final b = seededChurch()..connectCalendar('grace', calendarName: '教會行事曆');
    b.calendarEvents['grace'] = [
      CalendarEvent(
        id: 'a',
        title: '同工會',
        start: DateTime(2026, 10, 9, 19, 30),
        end: DateTime(2026, 10, 9, 21),
        location: '副堂',
      ),
      CalendarEvent(id: 'b', title: '秋季郊遊', start: DateTime(2026, 10, 17), end: DateTime(2026, 10, 18), allDay: true),
    ];
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    expect(inAgenda('19:30 – 21:00 · 副堂'), findsOneWidget);
    expect(inAgenda('全天'), findsOneWidget);
    expect(find.text('19:30'), findsNothing, reason: 'no time on the right');
  });

  testWidgets('before connecting, the admin is told only the calendar picked is read and written', (tester) async {
    await pumpApp(tester, seededChurch());
    await go(tester, '/calendar');
    await tapText(tester, '連接 Google 日曆');
    expect(findShownContaining('只會讀寫你選的那個日曆'), findsOneWidget);
    expect(findShownContaining('未經驗證'), findsNothing, reason: 'Google verified the app (2026-11-11)');
  });

  // Android's Custom Tab cannot be closed by the app; its page says to close it.
  testWidgets('in the iPhone app, Google opens in a sheet over the app, which closes once connected', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      final launches = captureLaunches();
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/me/calendar');
      await tapText(tester, '連接 Google 日曆');
      await tapText(tester, '前往 Google 登入');
      expect(launches.opened.single, startsWith('https://accounts.google.com/'));
      expect(launches.modes.single, PreferredLaunchMode.inAppBrowserView);
      expect(launches.closed, 0);
      b.connectCalendar('grace');
      await settle(tester);
      expect(launches.closed, 1);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('settings not read yet: no 連接 as if not connected; failing, 再試一次', (tester) async {
    final settings = StreamController<CalendarSettings>();
    addTearDown(settings.close);
    final b = seededChurch()..connectCalendar('grace', calendarName: '教會行事曆');
    await pumpApp(tester, b, overrides: [calendarSettingsProvider.overrideWith((ref) => settings.stream)]);
    await go(tester, '/me/calendar');
    expect(find.text('連接 Google 日曆'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    settings.addError(const CloudException(CloudErrorCode.unavailable));
    await settle(tester);
    expect(find.text('連接 Google 日曆'), findsNothing);
    expect(find.text('再試一次'), findsOneWidget);
    settings.add(b.calendars['grace']!);
    await settle(tester);
    expect(find.text('中斷連接'), findsOneWidget);
  });

  testWidgets('opening the page of a connected church closes nothing', (tester) async {
    final launches = captureLaunches();
    final b = seededChurch()..connectCalendar('grace', calendarName: '教會行事曆');
    await pumpApp(tester, b);
    await go(tester, '/me/calendar');
    expect(launches.closed, 0);
  });

  testWidgets('after connecting, the admin picks a calendar and everyone sees events', (tester) async {
    final b = seededChurch();
    b.connectCalendar('grace');
    b.calendarEvents['grace'] = [
      CalendarEvent(id: 'e1', title: '同工會', start: DateTime(2026, 10, 10, 19, 30), end: DateTime(2026, 10, 10, 21)),
    ];
    final telemetry = RecordingTelemetry();
    await pumpApp(tester, b, overrides: [telemetryProvider.overrideWithValue(telemetry)]);
    await go(tester, '/me/calendar');
    await tapText(tester, '教會行事曆');
    expect(b.calendars['grace']!.calendarName, '教會行事曆');
    expect(telemetry.named('calendar_connect'), [null]);
    await go(tester, '/calendar');
    expect(inAgenda('同工會'), findsOneWidget);
    expect(find.text('19:30 – 21:00'), findsOneWidget);
  });

  testWidgets('the Google account connected shows above 中斷連接, so it is plain what to disconnect to switch', (
    tester,
  ) async {
    final b = seededChurch()..connectCalendar('grace', calendarName: '教會行事曆');
    b.calendarChoices = const [
      (id: 'grace.church@gmail.com', name: 'grace.church@gmail.com', timeZone: 'Asia/Taipei', primary: true),
      (id: 'cal-1', name: '教會行事曆', timeZone: 'Asia/Taipei', primary: false),
    ];
    await pumpApp(tester, b);
    await go(tester, '/me/calendar');
    final account = find.widgetWithText(ListRow, 'grace.church@gmail.com');
    final disconnect = find.widgetWithText(ListRow, '中斷連接');
    expect(account, findsNWidgets(2), reason: 'the account above, its own calendar among those to pick');
    expect(
      tester.getRect(disconnect).top - tester.getRect(account.first).bottom,
      lessThan(1),
      reason: 'right above it',
    );
    expect(
      tester.getRect(disconnect).bottom,
      lessThan(tester.getRect(find.widgetWithText(ListRow, '教會行事曆')).top),
      reason: 'both above the calendars to pick',
    );
  });

  testWidgets('the calendar picked shows as picked at once, while the backend wakes up', (tester) async {
    final b = seededChurch();
    b.connectCalendar('grace');
    await pumpApp(tester, b);
    await go(tester, '/me/calendar');
    expect(
      b.warmedUp,
      contains(WarmUp.calendarSettings),
      reason: 'connecting, the list and picking are each a cold start',
    );
    final held = b.calendarSelectHeld = Completer<void>();
    await tester.tap(findShown('教會行事曆').last);
    await tester.pump();
    bool picked() => tester.widget<ListRow>(find.widgetWithText(ListRow, '教會行事曆')).selected == true;
    expect(picked(), isTrue, reason: 'before the backend answers');
    held.complete();
    await settle(tester);
    expect(picked(), isTrue);
    expect(b.calendars['grace']!.calendarName, '教會行事曆');
  });

  testWidgets('a calendar not saved is unmarked again, and says so', (tester) async {
    final b = seededChurch();
    b.connectCalendar('grace', calendarName: '教會行事曆', calendarId: 'cal-1');
    await pumpApp(tester, b);
    await go(tester, '/me/calendar');
    bool picked(String name) => tester.widget<ListRow>(find.widgetWithText(ListRow, name)).selected == true;
    final held = b.calendarSelectHeld = Completer<void>();
    await tester.tap(findShown('青年行事曆').last);
    await tester.pump();
    expect(picked('青年行事曆'), isTrue);
    held.completeError(const CloudException(CloudErrorCode.unavailable));
    await tester.pump();
    await tester.pump();
    expect(find.text('連不上網路，請檢查後再試一次'), findsOneWidget);
    expect(picked('青年行事曆'), isFalse);
    expect(picked('教會行事曆'), isTrue, reason: 'the one still saved');
    expect(b.calendars['grace']!.calendarName, '教會行事曆');
  });

  testWidgets('staff have no edit entry; calendar editors add and delete with undo', (tester) async {
    final b = seededChurch(as: calendarEditor, extra: const [calendarEditor]);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    b.calendarEvents['grace'] = [
      CalendarEvent(id: 'e1', title: '同工會', start: DateTime(2026, 10, 10), end: DateTime(2026, 10, 11), allDay: true),
    ];
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await openNewEvent(tester);
    await tester.enterText(find.byType(TextField).first, '禱告會');
    await tester.pump();
    await tapText(tester, '儲存');
    expect(b.calendarEvents['grace']!.map((e) => e.title), containsAll(['同工會', '禱告會']));

    await tapText(tester, '同工會');
    await tester.ensureVisible(find.text('刪除活動').last);
    await tester.pump();
    await tapText(tester, '刪除活動');
    expect(b.calendarEvents['grace']!.map((e) => e.title), ['禱告會']);
    await tapText(tester, '復原');
    expect(b.calendarEvents['grace']!.map((e) => e.title), containsAll(['同工會', '禱告會']));
  });

  testWidgets('a new event is counted once saved as event_create from the app; an edit or a failed save is not', (
    tester,
  ) async {
    final b = seededChurch(as: calendarEditor, extra: const [calendarEditor]);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    b.calendarEvents['grace'] = [
      CalendarEvent(id: 'e1', title: '同工會', start: DateTime(2026, 10, 10), end: DateTime(2026, 10, 11), allDay: true),
    ];
    final telemetry = RecordingTelemetry();
    await pumpApp(tester, b, overrides: [telemetryProvider.overrideWithValue(telemetry)]);
    await go(tester, '/calendar');
    await openNewEvent(tester);
    await tester.enterText(find.byType(TextField).first, '失敗的');
    await tester.pump();
    b.failNextWrite = const CloudException(CloudErrorCode.unavailable);
    await tapText(tester, '儲存');
    expect(telemetry.named('event_create'), isEmpty, reason: 'not saved');

    await openNewEvent(tester);
    await tester.enterText(find.byType(TextField).first, '禱告會');
    await tester.pump();
    await tapText(tester, '儲存');
    expect(telemetry.named('event_create'), [
      {'via': 'app'},
    ]);

    await tapText(tester, '同工會');
    await tester.enterText(find.byType(TextField).first, '同工會改');
    await tester.pump();
    await tapText(tester, '儲存');
    expect(telemetry.named('event_create'), hasLength(1), reason: 'an edit is no new event');
  });

  testWidgets('a birthday only reads, and says to change it in Google Calendar', (tester) async {
    final b = seededChurch(as: calendarEditor, extra: const [calendarEditor]);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    final birthday = CalendarEvent(
      id: 'b1',
      title: '王小明生日',
      start: DateTime(2026, 10, 10),
      end: DateTime(2026, 10, 11),
      allDay: true,
      googleOnly: true,
    );
    b.calendarEvents['grace'] = [birthday];
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await tapText(tester, '王小明生日');
    expect(find.text('這個活動要到 Google 日曆修改'), findsOneWidget);
    expect(find.text('刪除活動'), findsNothing, reason: 'no editor');
  });

  testWidgets("an event's roster follows a rename, is cancelled with a delete, and comes back with undo", (
    tester,
  ) async {
    final b = seededChurch(as: calendarEditor, extra: const [calendarEditor]);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    final camp = CalendarEvent(
      id: 'camp',
      title: '夏令營',
      start: DateTime(2026, 10, 9),
      end: DateTime(2026, 10, 12),
      allDay: true,
    );
    b.calendarEvents['grace'] = [camp];
    b.rosters['grace']![Roster.idForEvent('camp')] = eventRoster(
      camp,
      duties: const [
        Duty(role: '報到', people: ['李美玉']),
      ],
    ).copyWith(saved: true);
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await tapText(tester, '夏令營');
    await tester.enterText(find.byType(TextField).first, '秋令營');
    await tester.pump();
    await tapText(tester, '儲存');
    final renamed = b.rosters['grace']![Roster.idForEvent('camp')]!;
    expect((renamed.forEvent!.title, renamed.day, renamed.lastDay), ('秋令營', Day(2026, 10, 9), Day(2026, 10, 11)));

    await tapText(tester, '秋令營');
    await tester.ensureVisible(find.text('刪除活動').last);
    await tester.pump();
    await tapText(tester, '刪除活動');
    expect(b.rosters['grace']![Roster.idForEvent('camp')]!.forEvent!.cancelled, isTrue);
    await tapText(tester, '復原');
    final again = b.calendarEvents['grace']!.single;
    expect(b.rosters['grace']!.containsKey(Roster.idForEvent('camp')), isFalse);
    final back = b.rosters['grace']![Roster.idForEvent(again.id!)]!;
    expect(back.forEvent!.cancelled, isFalse);
    expect(back.duties.single.people, ['李美玉']);
  });

  testWidgets("an event has no color of its own to pick; its 事工's color is its color", (tester) async {
    final b = seededChurch(as: calendarEditor, extra: const [calendarEditor]);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    b.calendarEvents['grace'] = [
      CalendarEvent(id: 'a', title: '同工會', start: DateTime(2026, 10, 9, 19), end: DateTime(2026, 10, 9, 21)),
    ];
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await tapText(tester, '同工會');
    for (final name in ['灰', '紅', '橘', '黃', '綠', '藍', '紫']) {
      expect(find.bySemanticsLabel(name), findsNothing, reason: name);
    }
  });

  testWidgets('renaming a three-day event keeps its three days', (tester) async {
    final b = seededChurch(as: calendarEditor, extra: const [calendarEditor]);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    b.calendarEvents['grace'] = [
      CalendarEvent(id: 'camp', title: '夏令營', start: DateTime(2026, 10, 9), end: DateTime(2026, 10, 12), allDay: true),
    ];
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await tapText(tester, '夏令營');
    await tester.enterText(find.byType(TextField).first, '秋令營');
    await tester.pump();
    await tapText(tester, '儲存');
    final camp = b.calendarEvents['grace']!.single;
    expect(camp.title, '秋令營');
    expect(camp.end, DateTime.utc(2026, 10, 12));
  });

  testWidgets('an event over the end of a month changes, and goes, in the month on screen too', (tester) async {
    final b = seededChurch(as: calendarEditor, extra: const [calendarEditor]);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    b.calendarEvents['grace'] = [
      CalendarEvent(id: 'r', title: '退修會', start: DateTime(2026, 9, 30), end: DateTime(2026, 10, 3), allDay: true),
    ];
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    expect(calendarMonth('10月 2026'), findsOneWidget);
    await tapText(tester, '退修會');
    await tester.enterText(find.byType(TextField).first, '秋季退修會');
    await tester.pump();
    await tapText(tester, '儲存');
    expect(inAgenda('秋季退修會'), findsWidgets, reason: 'October, though the event began in September');

    await tapText(tester, '秋季退修會');
    await tester.ensureVisible(find.text('刪除活動').last);
    await tester.pump();
    await tapText(tester, '刪除活動');
    expect(inAgenda('秋季退修會'), findsNothing);
    await tapText(tester, '復原');
    expect(inAgenda('秋季退修會'), findsWidgets);
  });

  /// Taps a day chip and a day in the month that opens under it.
  Future<void> pickDay(WidgetTester tester, String chip, int day, {bool end = false}) async {
    final f = find.text(chip);
    await tester.tap(end ? f.last : f.first);
    await settle(tester);
    await tester.tap(find.descendant(of: find.byType(CalendarDatePicker), matching: find.text('$day')));
    await settle(tester);
  }

  /// Turns the wheel showing [shown] by [steps] items (up is later).
  Future<void> turn(WidgetTester tester, String shown, int steps) async {
    final wheel = find.ancestor(of: find.text(shown), matching: find.byType(CupertinoPicker)).first;
    await tester.drag(wheel, Offset(0, -32.0 * steps), warnIfMissed: false);
    await settle(tester);
  }

  testWidgets('an all-day event over several days is made with its first and last day', (tester) async {
    final b = seededChurch(as: calendarEditor, extra: const [calendarEditor]);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await openNewEvent(tester);
    await tester.enterText(find.byType(TextField).first, '秋季退修會');
    await tester.pump();
    await tapText(tester, '全天');
    await pickDay(tester, '10月1日 週四', 3, end: true);
    await tapText(tester, '儲存');
    final e = b.calendarEvents['grace']!.single;
    expect((e.allDay, e.start, e.end), (true, DateTime.utc(2026, 10, 1), DateTime.utc(2026, 10, 4)));
  });

  testWidgets('a day opens in place, with the keyboard put away, and the end moves with the start', (tester) async {
    final b = seededChurch(as: calendarEditor, extra: const [calendarEditor]);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await openNewEvent(tester);
    await tester.enterText(find.byType(TextField).first, '同工會');
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.tap(find.text('10月1日 週四').first);
    await settle(tester);
    expect(tester.testTextInput.isVisible, isFalse, reason: 'the keyboard went');
    expect(find.byType(CalendarDatePicker), findsOneWidget, reason: 'in the sheet, not a dialog');
    expect(find.byType(Dialog), findsNothing);
    expect(
      tester.getRect(find.byType(CalendarDatePicker)).bottom,
      lessThanOrEqualTo(tester.view.physicalSize.height / tester.view.devicePixelRatio),
      reason: 'scrolled into sight',
    );
    await tester.tap(find.descendant(of: find.byType(CalendarDatePicker), matching: find.text('5')));
    await settle(tester);
    expect(find.byType(CalendarDatePicker), findsNothing, reason: 'one tap picks it and closes');
    expect(find.text('10月5日 週一'), findsNWidgets(2), reason: 'the end moved with the start');

    await pickDay(tester, '10月5日 週一', 3, end: true);
    expect(find.text('10月5日 週一'), findsNWidgets(2), reason: 'days before the start cannot be picked');
    await tester.tap(find.text('10月5日 週一').last);
    await settle(tester);
    expect(find.byType(CalendarDatePicker), findsNothing, reason: 'tapping its day again closes it');
  });

  testWidgets('a new event scrolled down and back keeps the keyboard away', (tester) async {
    final b = seededChurch(as: calendarEditor, extra: const [calendarEditor]);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    await pumpApp(tester, b);
    // A short screen, so the name can go far enough off the list.
    tester.view.physicalSize = const Size(390, 600) * tester.view.devicePixelRatio;
    await go(tester, '/calendar');
    await openNewEvent(tester);
    await tester.enterText(find.byType(TextField).first, '同工會');
    await tester.pump();
    await tester.tap(find.text('10月1日 週四').first);
    await settle(tester);
    // To the end, where the name is off the list, then back up to it.
    final list = tester.state<ScrollableState>(
      find.ancestor(of: find.byType(CalendarDatePicker), matching: find.byType(Scrollable)).first,
    );
    list.position.jumpTo(list.position.maxScrollExtent);
    await settle(tester);
    expect(find.text('同工會', skipOffstage: false), findsNothing);
    list.position.jumpTo(0);
    await settle(tester);
    expect(find.text('同工會'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse, reason: 'the name is asked for once, as the sheet opens');
  });

  testWidgets("picking a year turns the start's month to it; only a day picks", (tester) async {
    final b = seededChurch(as: calendarEditor, extra: const [calendarEditor]);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await openNewEvent(tester);
    await tester.enterText(find.byType(TextField).first, '跨年禱告會');
    await tester.pump();
    await tester.tap(find.text('10月1日 週四').first);
    await settle(tester);
    await tapText(tester, '2026年10月');
    await tapText(tester, '2027年');
    expect(find.byType(CalendarDatePicker), findsOneWidget, reason: 'still open');
    await tester.tap(find.descendant(of: find.byType(CalendarDatePicker), matching: find.text('5')));
    await settle(tester);
    await tapText(tester, '儲存');
    expect(b.calendarEvents['grace']!.single.start, DateTime.utc(2027, 10, 5, 19, 30));
  });

  testWidgets('開始 and 結束 are rows 52 tall, their titles centered, with no length', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 852 * 3);
    final b = seededChurch(as: calendarEditor, extra: const [calendarEditor]);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await openNewEvent(tester);
    await tester.enterText(find.byType(TextField).first, '禱告會');
    await tester.pump();
    for (final title in ['開始', '結束']) {
      final row = find.ancestor(
        of: find.text(title),
        matching: find.byWidgetPredicate((w) => w.runtimeType.toString() == '_WhenRow'),
      );
      expect(tester.getSize(row).height, greaterThanOrEqualTo(52), reason: '$title has room');
      expect(
        tester.getCenter(find.text(title)).dy,
        moreOrLessEquals(tester.getCenter(row).dy, epsilon: 0.5),
        reason: '$title centered in its row',
      );
    }
    expect(find.textContaining('小時', findRichText: true), findsNothing, reason: 'no length under 結束');
    expect(find.textContaining('分鐘', findRichText: true), findsNothing);
  });

  testWidgets('a new event: name, times, place, description, group and colors, then 安排服事; the keyboard leaves '
      'the name and 開始 and 結束 in sight', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 852 * 3);
    final b = seededChurch();
    b.connectCalendar('grace', calendarName: '教會行事曆');
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await openNewEvent(tester);
    // The phone's keyboard, as it opens over the name.
    tester.view.viewInsets = const FakeViewPadding(bottom: 336 * 3);
    addTearDown(tester.view.resetViewInsets);
    await settle(tester);

    double top(String text) => tester.getRect(find.text(text)).top;
    final name = tester.getRect(find.byType(TextField).first);
    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(3), reason: 'name, place, description');
    final order = [name.top, top('全天'), top('開始'), top('結束'), tester.getRect(fields.at(1)).top];
    expect(order, orderedEquals([...order]..sort()), reason: 'name, then the times, then the place');
    expect(tester.getRect(fields.at(1)).top, lessThan(tester.getRect(fields.at(2)).top), reason: 'place, description');
    expect(tester.getRect(fields.at(2)).top, lessThan(top('屬於')), reason: 'description, then 屬於 and colors');
    expect(top('屬於'), lessThan(top('安排服事')), reason: '安排服事 last');

    final aboveKeyboard = (852 - 336).toDouble();
    for (final text in ['開始', '結束']) {
      expect(tester.getRect(find.text(text)).bottom, lessThan(aboveKeyboard), reason: '$text above the keyboard');
    }
    expect(name.bottom, lessThan(aboveKeyboard));
  });

  testWidgets('time wheels open in place; an end before the start ends the next day', (tester) async {
    final b = seededChurch(as: calendarEditor, extra: const [calendarEditor]);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await openNewEvent(tester);
    await tester.enterText(find.byType(TextField).first, '禱告會');
    await tester.pump();

    // 7:30 to 9:00 in the evening. The start's wheels first, then the
    // end's, which start from the end.
    await tester.tap(find.textContaining('7:30'));
    await settle(tester);
    expect(find.byType(CupertinoDatePicker), findsOneWidget);
    await tester.ensureVisible(find.textContaining('9:00'));
    await tester.pump();
    await tester.tap(find.textContaining('9:00'));
    await settle(tester);
    expect(tester.testTextInput.isVisible, isFalse);
    expect(find.byType(CupertinoDatePicker), findsOneWidget);
    await turn(tester, '00', 6);
    expect(find.textContaining('9:30'), findsOneWidget);

    // Back to 6 o'clock, before the start: the next day.
    await turn(tester, '09', -3);
    expect(find.text('10月2日 週五'), findsOneWidget, reason: 'the end moved to the next day');
    // And 8, after it again: the start day.
    await turn(tester, '06', 2);
    expect(find.text('10月1日 週四'), findsNWidgets(2), reason: 'back on the start day');

    // Typing in a field closes the wheels.
    await tester.ensureVisible(find.byType(TextField).first);
    await tester.pump();
    await tester.tap(find.byType(TextField).first);
    await settle(tester);
    expect(find.byType(CupertinoDatePicker), findsNothing);
    await tapText(tester, '儲存');
    final e = b.calendarEvents['grace']!.single;
    expect((e.start, e.end), (DateTime.utc(2026, 10, 1, 19, 30), DateTime.utc(2026, 10, 1, 20, 30)));
  });

  testWidgets("a two-day event's end time turns on its own day", (tester) async {
    final b = seededChurch(as: calendarEditor, extra: const [calendarEditor]);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    b.calendarEvents['grace'] = [
      CalendarEvent(id: 'c', title: '青年營', start: DateTime.utc(2026, 10, 3, 10), end: DateTime.utc(2026, 10, 4, 15)),
    ];
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await tapText(tester, '青年營');
    await tester.ensureVisible(find.textContaining('3:00'));
    await tester.pump();
    await tester.tap(find.textContaining('3:00'));
    await settle(tester);
    await turn(tester, '00', 1);
    expect(find.text('10月4日 週日'), findsOneWidget, reason: 'Sunday still, not 5 minutes after 10 on Saturday');
    // Down past the start's 10 o'clock and up again: Sunday all along.
    await turn(tester, '03', -6);
    await turn(tester, '09', 2);
    expect(find.text('10月4日 週日'), findsOneWidget);
    await tapText(tester, '儲存');
    expect(b.calendarEvents['grace']!.single.end, DateTime.utc(2026, 10, 4, 11, 5));
  });

  testWidgets('a time between fives turns a minute at a time, past a five too', (tester) async {
    final b = seededChurch(as: calendarEditor, extra: const [calendarEditor]);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    b.calendarEvents['grace'] = [
      CalendarEvent(
        id: 'p',
        title: '禱告會',
        start: DateTime.utc(2026, 10, 3, 19, 33),
        end: DateTime.utc(2026, 10, 3, 21),
      ),
    ];
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await tapText(tester, '禱告會');
    await tester.tap(find.textContaining('7:33'));
    await settle(tester);
    // To 7:35, a five, and on: the wheel stays in minutes.
    await turn(tester, '33', 2);
    await turn(tester, '35', 1);
    await tapText(tester, '儲存');
    expect(b.calendarEvents['grace']!.single.start, DateTime.utc(2026, 10, 3, 19, 36));
  });

  testWidgets('an event begun the month before is listed under the 1st, with its whole span', (tester) async {
    final b = seededChurch(as: staffMei);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    b.calendarEvents['grace'] = [
      CalendarEvent(title: '退修會', start: DateTime(2026, 9, 29), end: DateTime(2026, 10, 3), allDay: true),
      CalendarEvent(title: '守夜禱告', start: DateTime(2026, 10, 9, 22), end: DateTime(2026, 10, 10, 6)),
    ];
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    // Under the title, one line each, nothing beside it.
    expect(find.textContaining('9/29 – 10/2'), findsOneWidget);
    expect(find.textContaining('10/9 22:00 – 10/10 06:00'), findsOneWidget);
    final row = find.ancestor(of: shownText('退修會').last, matching: find.byType(ListRow));
    final listed = tester.widget<DateBlock>(find.descendant(of: row, matching: find.byType(DateBlock)));
    expect(listed.day, 1, reason: 'listed under the 1st');
  });

  testWidgets('staff cannot edit even when connected', (tester) async {
    final b = seededChurch(as: staffMei);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    expect(find.byTooltip('新增活動'), findsNothing);
    expect(find.text('這個月沒有活動'), findsOneWidget);
  });

  testWidgets("a link in an event's description or place opens out of the app", (tester) async {
    final b = seededChurch(as: staffMei);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    b.calendarEvents['grace'] = [
      CalendarEvent(
        id: 'a',
        title: '同工會',
        start: DateTime(2026, 10, 9, 19),
        end: DateTime(2026, 10, 9, 21),
        location: '線上 https://meet.google.com/abc-defg-hij',
        description: '議程：https://docs.google.com/d/1。',
      ),
    ];
    final launched = captureLaunches();
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await tapText(tester, '同工會');
    expect(find.byType(SelectionArea), findsNWidgets(2), reason: 'both can be selected and copied');
    final sheet = find.byType(SelectionArea);
    // Held on 議程, it is selected, with 複製; nothing opens.
    await tester.longPressAt(tester.getTopLeft(sheet.last) + const Offset(8, 8));
    await settle(tester);
    expect(launched.opened, isEmpty);
    expect(find.text('複製'), findsOneWidget);
    await tester.tapOnText(find.textRange.ofSubstring('docs.google.com/d/1', descendentOf: sheet));
    await settle(tester);
    await tester.tapOnText(find.textRange.ofSubstring('meet.google.com/abc-defg-hij', descendentOf: sheet));
    await settle(tester);
    expect(launched.opened, ['https://docs.google.com/d/1', 'https://meet.google.com/abc-defg-hij']);
    expect(launched.modes, everyElement(PreferredLaunchMode.externalApplication));
  }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));

  testWidgets("a description written on Google's web page shows as text, its links as their addresses", (
    tester,
  ) async {
    final b = seededChurch(as: staffMei);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    b.calendarEvents['grace'] = [
      CalendarEvent(
        id: 'a',
        title: '同工會',
        start: DateTime(2026, 10, 9, 19),
        end: DateTime(2026, 10, 9, 21),
        description: '<b>報名</b>：<a href="https://forms.gle/x?a=1&amp;b=2">按這裡</a><br>帶聖經 &amp; 筆',
      ),
    ];
    final launched = captureLaunches();
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await tapText(tester, '同工會');
    // Read with each link's semantics label: its whole address.
    expect(shownText('報名：https://forms.gle/x?a=1&b=2\n帶聖經 & 筆'), findsOneWidget);
    expect(find.textContaining('<b>'), findsNothing);
    expect(find.textContaining('按這裡'), findsNothing);
    await tester.tapOnText(find.textRange.ofSubstring('forms.gle/x'));
    await settle(tester);
    expect(launched.opened, ['https://forms.gle/x?a=1&b=2']);
  });

  testWidgets('an address the app cannot read stays plain text', (tester) async {
    final b = seededChurch(as: staffMei);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    b.calendarEvents['grace'] = [
      CalendarEvent(
        id: 'a',
        title: '同工會',
        start: DateTime(2026, 10, 9, 19),
        end: DateTime(2026, 10, 9, 21),
        description: '看 https://[x/a',
      ),
    ];
    final launched = captureLaunches();
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await tapText(tester, '同工會');
    expect(shownText('看 https://[x/a'), findsOneWidget);
    await tester.tapOnText(find.textRange.ofSubstring('[x/a'));
    await settle(tester);
    expect(launched.opened, isEmpty);
  });

  testWidgets("the editor opens a description written on Google's web page as text", (tester) async {
    final b = seededChurch(as: calendarEditor, extra: const [calendarEditor]);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    b.calendarEvents['grace'] = [
      CalendarEvent(
        id: 'a',
        title: '同工會',
        start: DateTime(2026, 10, 9, 19),
        end: DateTime(2026, 10, 9, 21),
        description: '一<br>二',
      ),
    ];
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await tapText(tester, '同工會');
    expect(find.widgetWithText(TextField, '一\n二'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await settle(tester);
    expect(find.text('放棄變更？'), findsNothing, reason: 'nothing changed');
  });

  testWidgets('a permission ticked off on Google\'s screen: the admin is told to leave them all ticked', (
    tester,
  ) async {
    await pumpApp(tester, seededChurch());
    await go(tester, '/me/calendar?result=scopes');
    expect(findShown('Google 日曆還沒連接好'), findsOneWidget);
    expect(findShown('Google 授權畫面的每一項都要勾選'), findsOneWidget);
  });

  testWidgets('the month grid marks every day an event covers, and tapping a day shows its events', (tester) async {
    final semantics = tester.ensureSemantics();
    final b = seededChurch(as: staffMei);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    b.calendarEvents['grace'] = [
      CalendarEvent(
        id: 'retreat',
        title: '退修會',
        start: DateTime(2026, 9, 29),
        end: DateTime(2026, 10, 3),
        allDay: true,
      ),
      CalendarEvent(id: 'camp', title: '夏令營', start: DateTime(2026, 10, 9), end: DateTime(2026, 10, 12), allDay: true),
      for (var d = 13; d <= 28; d++)
        CalendarEvent(id: 'e$d', title: '活動$d', start: DateTime(2026, 10, d, 19), end: DateTime(2026, 10, d, 20)),
      CalendarEvent(id: 'end', title: '月底聚會', start: DateTime(2026, 10, 30, 23), end: DateTime(2026, 10, 31)),
    ];
    // The events' days alone, not the 國定假日's (holidays_test.dart).
    await pumpApp(tester, b, savedPrefs: const {'calendar_national_holidays': false});
    await go(tester, '/calendar');

    bool marked(int n) => find
        .bySemanticsLabel(
          RegExp(
            '(^| )10月$n日'
            r'[^\d，]*，(退修會|夏令營|活動\d+|月底聚會)$',
          ),
        )
        .evaluate()
        .isNotEmpty;
    expect(
      [
        for (var n = 1; n <= 31; n++)
          if (marked(n)) n,
      ],
      [
        1, 2, // the retreat that began in September
        9, 10, 11, // the camp, not the 12th its end falls on
        for (var d = 13; d <= 28; d++) d,
        30, // ends at midnight, so not the 31st
      ],
    );

    expect(inAgenda('月底聚會').hitTestable(), findsNothing);
    await tester.tap(gridDay(30));
    await settle(tester);
    expect(inAgenda('月底聚會').hitTestable(), findsOneWidget);

    await tester.tap(gridDay(10));
    await settle(tester);
    expect(inAgenda('夏令營').hitTestable(), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a new event starts on the day picked on the month grid', (tester) async {
    final b = seededChurch(as: calendarEditor, extra: const [calendarEditor]);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await tester.tap(gridDay(15));
    await settle(tester);
    await openNewEvent(tester);
    await tester.enterText(find.byType(TextField).first, '禱告會');
    await tester.pump();
    await tapText(tester, '儲存');
    expect(b.calendarEvents['grace']!.single.day.key, '2026-10-15');
  });

  testWidgets('a new event shows as soon as it is saved, and opens once the server has it', (tester) async {
    final b = seededChurch(as: calendarEditor, extra: const [calendarEditor]);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await tester.tap(gridDay(15));
    await settle(tester);
    await openNewEvent(tester);
    await tester.enterText(find.byType(TextField).first, '禱告會');
    await tester.pump();
    b.calendarSaveHeld = Completer();
    await tapText(tester, '儲存');
    expect(inAgenda('禱告會'), findsOneWidget, reason: 'before the server answers');
    await tester.tap(inAgenda('禱告會'));
    await settle(tester);
    expect(find.text('儲存'), findsNothing, reason: 'no id yet: editing it now would make a second one');

    b.calendarSaveHeld!.complete();
    await settle(tester);
    expect(inAgenda('禱告會'), findsOneWidget);
    await tester.tap(inAgenda('禱告會'));
    await settle(tester);
    expect(find.text('儲存'), findsOneWidget);
  });

  testWidgets('swiping the month grid changes the month, and a new month has nothing picked', (tester) async {
    final semantics = tester.ensureSemantics();
    final b = seededChurch(as: staffMei);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await tester.tap(gridDay(15));
    await settle(tester);
    expect(tester.getSemantics(gridDay(15)).flagsCollection.isSelected, Tristate.isTrue);
    await tester.fling(find.byType(MonthGrid), const Offset(-300, 0), 1000);
    await settle(tester);
    expect(calendarMonth('11月 2026'), findsOneWidget);
    expect(tester.getSemantics(gridDay(15)).flagsCollection.isSelected, isNot(Tristate.isTrue));
    await tester.fling(find.byType(MonthGrid), const Offset(300, 0), 1000);
    await settle(tester);
    expect(calendarMonth('10月 2026'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the month grid folds away and stays folded on this device', (tester) async {
    final b = seededChurch(as: staffMei);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    expect(find.byType(MonthGrid), findsOneWidget);
    await pickInCalendarMenu(tester, '只看列表');
    await settle(tester);
    expect(find.byType(MonthGrid), findsNothing);
    expect((await SharedPreferences.getInstance()).getBool('calendar_month_grid'), isFalse);
  });

  testWidgets('folding the month grid away lets go of the picked day', (tester) async {
    final b = seededChurch(as: calendarEditor, extra: const [calendarEditor]);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await tester.tap(gridDay(15));
    await settle(tester);
    await pickInCalendarMenu(tester, '只看列表');
    await settle(tester);
    await openNewEvent(tester);
    await tester.enterText(find.byType(TextField).first, '禱告會');
    await tester.pump();
    await tapText(tester, '儲存');
    expect(b.calendarEvents['grace']!.single.day.key, '2026-10-01'); // today, as before the month grid
  });

  testWidgets('on a short screen the month grid scrolls with the agenda, and stays while a month loads or fails', (
    tester,
  ) async {
    final b = seededChurch(as: staffMei);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    await pumpApp(tester, b);
    tester.view.physicalSize = const Size(852 * 3, 393 * 3); // a phone on its side
    await go(tester, '/calendar');
    final inScroll = find.descendant(of: find.byType(CustomScrollView), matching: find.byType(MonthGrid));
    expect(inScroll, findsOneWidget);

    // 首頁 has already read next month for its activities. Hold the one
    // after, which is read ahead while next month shows.
    b.calendarEventsHeld = Completer();
    await tester.fling(find.byType(MonthGrid), const Offset(-300, 0), 1000);
    await settle(tester);
    await tester.fling(find.byType(MonthGrid), const Offset(-300, 0), 1000);
    // Turned, the month still read.
    await settle(tester);
    expect(calendarMonth('12月 2026'), findsOneWidget);
    expect(find.byType(MonthGrid), findsOneWidget);

    b.calendarEventsHeld!.completeError(StateError('offline'));
    await settle(tester);
    await tester.scrollUntilVisible(find.text('再試一次'), 200, scrollable: find.byType(Scrollable).last);
    expect(find.text('再試一次'), findsOneWidget);
    expect(find.byType(MonthGrid), findsOneWidget);
    b.calendarEventsHeld = null;
  });

  testWidgets('with very large text the month grid scrolls with the agenda instead of filling the screen', (
    tester,
  ) async {
    final b = seededChurch(as: staffMei);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    final inScroll = find.descendant(of: find.byType(CustomScrollView), matching: find.byType(MonthGrid));

    await pumpApp(tester, b);
    await go(tester, '/calendar');
    expect(inScroll, findsNothing, reason: 'stays put at the usual size');

    await pumpApp(tester, b, textScale: 3);
    await go(tester, '/calendar');
    expect(inScroll, findsOneWidget);
  });

  testWidgets(
    'the month grid names each day\'s events, one bar for a multi-day event, and counts the rest on a full day',
    (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final b = seededChurch(as: staffMei);
      b.connectCalendar('grace', calendarName: '教會行事曆');
      b.calendarEvents['grace'] = [
        CalendarEvent(
          id: 'camp',
          title: '夏令營',
          start: DateTime(2026, 10, 13),
          end: DateTime(2026, 10, 16),
          allDay: true,
        ),
        CalendarEvent(id: 'a', title: '早禱', start: DateTime(2026, 10, 14, 6), end: DateTime(2026, 10, 14, 7)),
        CalendarEvent(id: 'b', title: '同工會', start: DateTime(2026, 10, 14, 19), end: DateTime(2026, 10, 14, 21)),
      ];
      await pumpApp(tester, b);
      await go(tester, '/calendar');
      Finder inGrid(String text) => find.descendant(of: find.byType(MonthGrid), matching: find.text(text));
      expect(inGrid('夏令營'), findsOneWidget);
      expect(inGrid('早禱'), findsNothing);
      expect(inGrid('同工會'), findsNothing);
      expect(inGrid('+2'), findsOneWidget);
      // A screen reader hears every event of the day, shown or not.
      expect(find.bySemanticsLabel(RegExp(r'10月14日.*，夏令營、早禱、同工會$')), findsOneWidget);
      semantics.dispose();
    },
  );

  testWidgets('names show up to 1.3× text; beyond it the month grid marks days with a dot', (tester) async {
    final b = seededChurch(as: staffMei);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    b.calendarEvents['grace'] = [
      CalendarEvent(id: 'e', title: '同工會', start: DateTime(2026, 10, 10, 19), end: DateTime(2026, 10, 10, 21)),
    ];
    final inGrid = find.descendant(of: find.byType(MonthGrid), matching: find.text('同工會'));

    await pumpApp(tester, b, textScale: 1.3);
    await go(tester, '/calendar');
    expect(inGrid, findsOneWidget);

    await pumpApp(tester, b, textScale: 1.35);
    await go(tester, '/calendar');
    expect(inGrid, findsNothing);
    expect(inAgenda('同工會'), findsOneWidget);
  });

  testWidgets('the month grid is as tall before its events arrive as after', (tester) async {
    final b = seededChurch(as: staffMei);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    b.calendarEvents['grace'] = [
      for (final title in ['早禱', '同工會', '詩班'])
        CalendarEvent(id: title, title: title, start: DateTime(2026, 11, 14, 19), end: DateTime(2026, 11, 14, 20)),
    ];
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    b.calendarEventsHeld = Completer();
    await swipeMonth(tester, 1);
    await settle(tester);
    final loading = tester.getSize(find.byType(MonthGrid)).height;
    b.calendarEventsHeld!.complete();
    b.calendarEventsHeld = null;
    await settle(tester);
    expect(find.descendant(of: find.byType(MonthGrid), matching: find.text('+2')), findsOneWidget);
    expect(tester.getSize(find.byType(MonthGrid)).height, loading);
  });

  testWidgets('the next month shows at once: it was read while this one showed', (tester) async {
    final b = seededChurch()..connectCalendar('grace', calendarName: '教會行事曆');
    b.calendarEvents['grace'] = [
      CalendarEvent(id: 'd1', title: '聖誕晚會', start: DateTime(2026, 12, 24), end: DateTime(2026, 12, 25), allDay: true),
    ];
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await swipeMonth(tester, 1);
    await settle(tester);
    b.calendarEventsHeld = Completer();
    await swipeMonth(tester, 1);
    await tester.pump();
    expect(inAgenda('聖誕晚會'), findsOneWidget, reason: 'no read to wait for');
    b.calendarEventsHeld!.complete();
    await settle(tester);
  });
}
