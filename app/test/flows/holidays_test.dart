import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/core/design/components.dart' show ListRow, ListSection;
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/features/calendar/calendar_screen.dart';
import 'package:martha/features/calendar/month_grid.dart';

import '../support/calendar.dart';
import '../support/harness.dart';
import '../support/seed.dart';

// 行事曆的節日 (#197): the church country's 國定假日 (on at first) and the
// feasts of Leviticus 23 (off at first), each person's own, in the grid and
// the list; the country set in 教會資訊 by an admin.

Future<void> go(WidgetTester tester, String location) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
  await settle(tester);
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(findShown(text).last);
  await settle(tester);
}

/// Grace's calendar, connected, with [events].
MemoryBackend calendarChurch({List<CalendarEvent> events = const [], ChurchTimeZone? timeZone}) {
  final b = seededChurch(as: staffMei);
  if (timeZone != null) b.churches['grace'] = b.churches['grace']!.copyWith(timeZone: timeZone);
  b.connectCalendar('grace', calendarName: '教會行事曆');
  b.calendarEvents['grace'] = [...events];
  return b;
}

/// A row of the calendar's list titled [title].
Finder listRow(String title) => find.widgetWithText(ListRow, title);

/// [text]'s paragraph, to see whether it was cut.
RenderParagraph paragraphOf(WidgetTester tester, Finder text) => tester.renderObject<RenderParagraph>(
  find.descendant(of: text, matching: find.byType(RichText), matchRoot: true).first,
);

/// Taps [label]'s row in the calendar's open menu.
Future<void> tapMenuRow(WidgetTester tester, String label) async {
  await tester.tap(find.ancestor(of: find.text(label).last, matching: find.byType(CheckedPopupMenuItem<Object>)));
  await settle(tester);
}

Future<void> showMonth(WidgetTester tester, DateTime month) async {
  ProviderScope.containerOf(
    tester.element(find.byType(CalendarScreen)),
  ).read(calendarMonthProvider.notifier).show(month);
  await settle(tester);
}

void main() {
  group('a new church', () {
    Future<MemoryBackend> make(
      WidgetTester tester,
      List<Locale> locales, {
      ChurchTimeZone zone = ChurchTimeZone.taipei,
      String? zoneId,
    }) async {
      final b = MemoryBackend(clock: testClock)..auth.googleAccount = 'alice@gmail.com';
      await pumpApp(tester, b, deviceLocales: locales, phoneTimeZone: zone, phoneZoneId: zoneId);
      await tapText(tester, '使用 Google 登入');
      await tapText(tester, '建立新教會');
      await tester.enterText(find.byType(TextField).first, '恩典堂');
      await tester.pump();
      await tapText(tester, '建立');
      return b;
    }

    testWidgets("is in its maker's phone's region", (tester) async {
      final b = await make(tester, const [Locale('zh', 'HK')]);
      expect(b.churches.values.single.country, 'HK');
    });

    // No region (`zh`, `en` as on the web): the phone's own time zone's country.
    // Macau's phone is saved in Taipei's time zone, Adelaide's in Taipei's
    // too (none near), Edmonton's in Denver's.
    testWidgets("no region: Macau's time zone, Macau", (tester) async {
      final b = await make(tester, const [Locale('zh')], zoneId: 'Asia/Macau');
      expect(b.churches.values.single.country, 'MO');
    });

    testWidgets("no region: Adelaide's time zone, Australia", (tester) async {
      final b = await make(tester, const [Locale('zh')], zoneId: 'Australia/Adelaide');
      expect(b.churches.values.single.country, 'AU');
    });

    testWidgets("no region: Edmonton's time zone, Canada", (tester) async {
      final b = await make(tester, const [Locale('zh')], zone: ChurchTimeZone.denver, zoneId: 'America/Edmonton');
      expect(b.churches.values.single.country, 'CA');
    });

    testWidgets('a region and a time zone the app has no holidays of: none, the time zone says', (tester) async {
      final b = await make(tester, const [Locale('zh', 'TH')], zone: ChurchTimeZone.bangkok);
      expect(b.churches.values.single.country, isNull);
    });
  });

  testWidgets("the church's 國定假日 show at first, in the grid and the list", (tester) async {
    await pumpApp(tester, calendarChurch());
    await go(tester, '/calendar');
    // Taipei's church: Taiwan's. 10/10 is a Saturday in 2026.
    expect(find.text('國慶日'), findsNWidgets(2), reason: 'a bar on the 10th and a row in the list');
    expect(find.descendant(of: listRow('國慶日'), matching: find.text('國定假日')), findsOneWidget);
    // No events: holidays are none, so the month still says it.
    expect(find.text('這個月沒有活動'), findsOneWidget);
    // Only read: no chevron, nothing opens.
    await tester.tap(listRow('國慶日'));
    await settle(tester);
    expect(find.byType(CalendarScreen), findsOneWidget);
    expect(find.text('國慶日'), findsNWidgets(2));

    // Off, and remembered.
    await openCalendarMenu(tester);
    expect(find.text('台灣'), findsOneWidget, reason: 'the country under 國定假日');
    await tapMenuRow(tester, '國定假日');
    expect(find.text('國慶日'), findsNothing);
    expect(find.text('以色列節期'), findsNothing);
  });

  testWidgets('國定假日 in red, the feasts stay grey: in the grid and the list', (tester) async {
    await pumpApp(
      tester,
      calendarChurch(),
      savedPrefs: const {'calendar_feasts': true, 'calendar_national_holidays': true},
    );
    await go(tester, '/calendar');
    Iterable<Color?> colors(String name) => tester.widgetList<Text>(find.text(name)).map((t) => t.style?.color);
    expect(colors('國慶日').toList(), [const Color(0xFFC81E1E), const Color(0xFFC81E1E)]);
    expect(colors('住棚節'), hasLength(2));
    expect(colors('住棚節'), isNot(contains(const Color(0xFFC81E1E))));
    expect(colors('住棚節').first, const Color(0xFF5C5C62));
  });

  testWidgets('in the list the line above a holiday starts where the one above an event does', (tester) async {
    CalendarEvent event(String id, String title, int day) => CalendarEvent(
      id: id,
      title: title,
      start: DateTime(2026, 10, day, 19),
      end: DateTime(2026, 10, day, 21),
      allDay: false,
    );
    await pumpApp(tester, calendarChurch(events: [event('a', '禱告會', 5), event('b', '同工會', 20)]));
    await go(tester, '/calendar');
    double lineAbove(String title) {
      final row = tester.getTopLeft(listRow(title));
      final lines = find.descendant(
        of: find.ancestor(of: listRow(title), matching: find.byType(ListSection)),
        matching: find.byType(Divider),
      );
      final line = lines.evaluate().map((e) => tester.getRect(find.byWidget(e.widget)));
      return line.singleWhere((r) => (r.bottom - row.dy).abs() < 1).left;
    }

    expect(lineAbove('國慶日'), lineAbove('同工會'));
  });

  testWidgets('the feasts only once ticked, sunset to sunset', (tester) async {
    await pumpApp(tester, calendarChurch());
    await go(tester, '/calendar');
    // 住棚節 2026: 9/26 to 10/2, so listed on 10/1.
    expect(find.text('住棚節'), findsNothing);
    await openCalendarMenu(tester);
    await tapMenuRow(tester, '以色列節期');
    expect(find.text('住棚節'), findsNWidgets(2));
    expect(
      find.descendant(of: listRow('住棚節'), matching: findShown('9/25 日落 – 10/2 日落 · 以色列節期')),
      findsOneWidget,
    );
    // A day picked: its holidays first.
    await tester.tap(find.descendant(of: find.byType(MonthGrid), matching: find.text('10')));
    await settle(tester);
    expect(find.text('國慶日'), findsNWidgets(2));
    expect(find.text('住棚節'), findsOneWidget, reason: 'only in the grid: not on the 10th');
  });

  testWidgets('the feasts are kept off or on on this phone', (tester) async {
    await pumpApp(
      tester,
      calendarChurch(),
      savedPrefs: const {'calendar_feasts': true, 'calendar_national_holidays': false},
    );
    await go(tester, '/calendar');
    expect(find.text('住棚節'), findsNWidgets(2));
    expect(find.text('國慶日'), findsNothing);
  });

  testWidgets('a church with no country, nor one its time zone tells: no 國定假日 to show', (tester) async {
    await pumpApp(tester, calendarChurch(timeZone: ChurchTimeZone.bangkok));
    await go(tester, '/calendar');
    await openCalendarMenu(tester);
    expect(find.text('國定假日'), findsNothing);
    expect(find.text('以色列節期'), findsOneWidget);
  });

  testWidgets('a church set to 其他 shows none either', (tester) async {
    final b = calendarChurch();
    b.churches['grace'] = b.churches['grace']!.copyWith(country: 'other');
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    expect(find.text('國慶日'), findsNothing);
    await openCalendarMenu(tester);
    expect(find.text('國定假日'), findsNothing);
  });

  group('國家或地區 in 教會資訊', () {
    testWidgets('an admin picks it: ticked at once, saved behind', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/me/church');
      expect(find.descendant(of: listRow('國家或地區'), matching: find.text('台灣')), findsOneWidget);
      await tapText(tester, '國家或地區');
      expect(listRow('其他'), findsOneWidget);
      expect(tester.widget<ListRow>(listRow('台灣')).selected, isTrue, reason: 'from the time zone');

      b.writeHeld = Completer();
      await tester.ensureVisible(listRow('日本'));
      await settle(tester);
      await tester.tap(listRow('日本'));
      await tester.pump();
      await savingShows(tester);
      expect(tester.widget<ListRow>(listRow('日本')).selected, isTrue);
      expect(tester.widget<ListRow>(listRow('台灣')).selected, isFalse);
      expect(find.text('儲存中…'), findsOneWidget);
      b.writeHeld!.complete();
      await settle(tester);
      expect(b.churches['grace']!.country, 'JP');

      await go(tester, '/me/church');
      expect(find.descendant(of: listRow('國家或地區'), matching: find.text('日本')), findsOneWidget);
    });

    testWidgets('refused: back as it was, and said', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/me/country');
      b.failNextWrite = const CloudException(CloudErrorCode.unknown);
      await tapText(tester, '美國');
      expect(tester.widget<ListRow>(listRow('台灣')).selected, isTrue);
      expect(b.churches['grace']!.country, isNull);
    });

    testWidgets('everyone sees it; only admins change it', (tester) async {
      await pumpApp(tester, seededChurch(as: staffMei));
      await go(tester, '/me/church');
      expect(tester.widget<ListRow>(listRow('國家或地區')).onTap, isNull);
      expect(find.descendant(of: listRow('國家或地區'), matching: find.text('台灣')), findsOneWidget);
    });
  });

  testWidgets('390 wide, the most a month holds: nothing cut or overflowing', (tester) async {
    // October 2027: five Sundays, 國慶日 and its 補假 beside 贖罪日, 住棚節
    // over a week's end, and two events of three-character names a Sunday.
    final events = [
      for (final d in [3, 10, 17, 24, 31]) ...[
        CalendarEvent(id: 'a$d', title: '主日會', start: DateTime(2027, 10, d, 10), end: DateTime(2027, 10, d, 12)),
        CalendarEvent(id: 'b$d', title: '青年會', start: DateTime(2027, 10, d, 14), end: DateTime(2027, 10, d, 16)),
        CalendarEvent(id: 'c$d', title: '禱告會', start: DateTime(2027, 10, d, 19), end: DateTime(2027, 10, d, 21)),
      ],
    ];
    await pumpApp(tester, calendarChurch(events: events), savedPrefs: const {'calendar_feasts': true});
    tester.view.physicalSize = const Size(390 * 3, 852 * 3);
    await settle(tester);
    await go(tester, '/calendar');
    await showMonth(tester, DateTime(2027, 10));
    expect(tester.takeException(), isNull);
    // A holiday is a lane of its own on its days: the Sundays of 國慶日 and
    // 住棚節 keep no event, only 「+3」; the other three, one event and 「+2」.
    expect(find.descendant(of: find.byType(MonthGrid), matching: find.text('+3')), findsNWidgets(2));
    expect(find.descendant(of: find.byType(MonthGrid), matching: find.text('+2')), findsNWidgets(3));
    for (final name in ['國慶日', '補假', '贖罪日', '住棚節', '吹角節', '主日會']) {
      final inGrid = find.descendant(of: find.byType(MonthGrid), matching: find.text(name));
      expect(inGrid, findsWidgets, reason: name);
      final paragraph = paragraphOf(tester, inGrid.first);
      expect(paragraph.didExceedMaxLines, isFalse, reason: name);
    }
    // The list: the feasts' days, whole (they wrap if they must).
    for (final subtitle in ['10/1 日落 – 10/2 日落 · 以色列節期', '10/10 日落 – 10/11 日落 · 以色列節期']) {
      await tester.scrollUntilVisible(findShown(subtitle), 200, scrollable: find.byType(Scrollable).last);
      final paragraph = paragraphOf(tester, findShown(subtitle));
      expect(paragraph.didExceedMaxLines, isFalse, reason: subtitle);
    }

    await openCalendarMenu(tester);
    expect(tester.takeException(), isNull, reason: 'no overflow in the menu');
    for (final label in ['國定假日', '台灣', '以色列節期']) {
      expect(paragraphOf(tester, find.text(label).last).didExceedMaxLines, isFalse, reason: label);
    }
  });
}
