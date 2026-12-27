import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/core/design/tokens.dart';
import 'package:martha/data/backend.dart' show CloudErrorCode, CloudException;
import 'package:martha/domain/event_roster.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/features/calendar/calendar_prompt.dart';
import 'package:martha/features/calendar/month_grid.dart';
import 'package:martha/state/current_church.dart';
import 'package:martha/state/providers.dart' show meProvider, uidProvider;

import '../support/calendar.dart';
import '../support/harness.dart';
import '../support/seed.dart';

Future<void> go(WidgetTester tester, String location) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
  await settle(tester);
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(shownText(text).last);
  await tester.pump();
  await tester.tap(shownText(text).last);
  await settle(tester);
}

/// An iPhone 390 wide; after [pumpApp], which sets its own.
void iPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

CalendarEvent event(String id, String title, int day, {List<String> groups = const []}) => CalendarEvent(
  id: id,
  title: title,
  start: DateTime.utc(2026, 10, day, 19),
  end: DateTime.utc(2026, 10, day, 21),
  groups: groups,
);

Finder row(String title) => find.ancestor(of: findShown(title), matching: find.byType(ListRow));

/// [text] is on screen whole: neither cut off nor past the edge.
void expectWhole(WidgetTester tester, String text, {Finder? within}) {
  final shown = within == null ? findShownContaining(text) : find.descendant(of: within, matching: findShown(text));
  expect(shown, findsWidgets, reason: text);
  for (final e in find.descendant(of: shown, matching: find.byType(RichText), matchRoot: true).evaluate()) {
    final paint = e.renderObject! as dynamic;
    expect(paint.didExceedMaxLines, isFalse, reason: '$text is cut off');
  }
  final box = tester.getRect(shown.first);
  final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;
  expect(box.left, greaterThanOrEqualTo(0), reason: text);
  expect(box.right, lessThanOrEqualTo(width), reason: text);
}

const connect = '連接 Google 日曆';
const later = '教會已經在用的話，可以接過來';

void main() {
  group('no Google calendar', () {
    testWidgets('the calendar works all the same; the admin may connect one, or put that away', (tester) async {
      final b = seededChurch()..calendarEvents['grace'] = [event('a', '聖誕晚會', 24)];
      await pumpApp(tester, b);
      iPhone(tester);
      await settle(tester);
      await go(tester, '/calendar');
      expect(find.byType(MonthGrid), findsOneWidget);
      expect(row('聖誕晚會'), findsOneWidget);
      expect(find.byTooltip('新增活動'), findsOneWidget);
      expect(findShown(later), findsOneWidget);
      expect(
        tester.getRect(row(connect)).top,
        greaterThan(tester.getRect(find.byType(MonthGrid)).bottom),
        reason: 'under the month',
      );
      expect(tester.getRect(row(connect)).bottom, lessThan(tester.getRect(row('聖誕晚會')).top));

      await tester.tap(find.byTooltip('關閉'));
      await settle(tester);
      expect(findShown(connect), findsNothing);
      await go(tester, '/home');
      await go(tester, '/calendar');
      expect(findShown(connect), findsNothing, reason: 'put away for good');
      await go(tester, '/me/calendar');
      expect(row(connect), findsOneWidget, reason: 'still in 設定');
    });

    testWidgets('staff see the events, nothing to connect and no +', (tester) async {
      final b = seededChurch(as: staffMei)..calendarEvents['grace'] = [event('a', '聖誕晚會', 24)];
      await pumpApp(tester, b);
      await go(tester, '/calendar');
      expect(row('聖誕晚會'), findsOneWidget);
      expect(findShown(connect), findsNothing);
      expect(find.byTooltip('新增活動'), findsNothing);
    });

    testWidgets('an event is added, given a roster, and deleted with 復原', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b, savedPrefs: const {'calendar_national_holidays': false});
      await go(tester, '/calendar');
      await openNewEvent(tester);
      await tester.enterText(find.byType(TextField).first, '禱告會');
      await tester.pump();
      expect(findShownContaining('重複'), findsNothing);
      await tapText(tester, '儲存');
      expect(find.text('已儲存活動'), findsOneWidget);
      final added = b.calendarEvents['grace']!.single;
      expect(added.title, '禱告會');
      b.rosters['grace']![Roster.idForEvent(added.id!)] = eventRoster(
        added,
        duties: const [Duty(role: '主持')],
      ).copyWith(saved: true);
      await tapText(tester, '禱告會');
      await tapText(tester, '刪除活動');
      expect(b.calendarEvents['grace'], isEmpty);
      await tapText(tester, '復原');
      expect(b.calendarEvents['grace']!.single.title, '禱告會');
    });

    testWidgets('a save that fails is gone from the calendar, and 再試一次 sends the same event', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/calendar');
      await openNewEvent(tester);
      await tester.enterText(find.byType(TextField).first, '禱告會');
      await tester.pump();
      b.failNextWrite = const CloudException(CloudErrorCode.unavailable);
      await tapText(tester, '儲存');
      expect(row('禱告會'), findsNothing);
      await tapText(tester, '再試一次');
      expect(row('禱告會'), findsOneWidget);
      expect(b.calendarEvents['grace']!.single.title, '禱告會');
      expect(find.text('已儲存活動'), findsOneWidget);
    });

    testWidgets('a save whose answer got lost, sent again with 再試一次, is there once', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b, savedPrefs: const {'calendar_national_holidays': false});
      await go(tester, '/calendar');
      await openNewEvent(tester);
      await tester.enterText(find.byType(TextField).first, '禱告會');
      await tester.pump();
      b.calendarAnswerLost = true;
      await tapText(tester, '儲存');
      await tapText(tester, '再試一次');
      expect(row('禱告會'), findsOneWidget);
      expect([for (final e in b.calendarEvents['grace']!) e.title], ['禱告會']);
    });

    testWidgets('one deleted on another phone meanwhile is just gone', (tester) async {
      final b = seededChurch()..calendarEvents['grace'] = [event('a', '聖誕晚會', 24)];
      await pumpApp(tester, b);
      await go(tester, '/calendar');
      await tapText(tester, '聖誕晚會');
      b.calendarEvents['grace'] = [];
      await tapText(tester, '刪除活動');
      expect(row('聖誕晚會'), findsNothing);
      expect(findShownContaining('沒有儲存成功'), findsNothing);
    });

    testWidgets('首頁 has the events that are mine', (tester) async {
      final b = seededChurch()..calendarEvents['grace'] = [event('a', '聖誕晚會', 24)];
      await pumpApp(tester, b);
      expect(row('聖誕晚會'), findsOneWidget);
    });
  });

  group('connecting', () {
    testWidgets("from 設定: a row, then the steps, then Google's page", (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        final launches = captureLaunches();
        final b = seededChurch();
        await pumpApp(tester, b);
        iPhone(tester);
        await settle(tester);
        await go(tester, '/me/calendar');
        expect(find.text('前往 Google 登入'), findsNothing);
        await tapText(tester, connect);
        for (final text in [
          '用教會的 Google 帳號登入',
          '權限每一項都勾選',
          '選教會用的日曆',
          '不要選個人的日曆，活動同工都看得到',
          '前往 Google 登入',
          '只會讀寫你選的那個日曆',
        ]) {
          expectWhole(tester, text);
        }
        expect(find.text('稍後再說'), findsNothing);
        await tapText(tester, '前往 Google 登入');
        expect(launches.opened.single, startsWith('https://accounts.google.com/'));

        // Closed without finishing: the page underneath says so.
        expectWhole(tester, 'Google 日曆還沒連接好');
        await tapText(tester, '再試一次');
        expect(launches.opened, hasLength(2));

        b.connectCalendar('grace');
        await settle(tester);
        expect(launches.closed, 1);
        expect(findShown('選擇要用的日曆'), findsOneWidget);
        expect(find.text('再試一次'), findsNothing);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets("Google's page not opened: said, its button right there to try again", (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/me/calendar');
      await tapText(tester, connect);
      b.setOnline(false);
      await tapText(tester, '前往 Google 登入');
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.byType(SnackBarAction), findsNothing);
      expect(findShown('前往 Google 登入'), findsOneWidget);
    });

    testWidgets('稍後再說 goes back to the calendar it was opened from', (tester) async {
      captureLaunches();
      await pumpApp(tester, seededChurch());
      await go(tester, '/calendar');
      await tapText(tester, connect);
      await tapText(tester, '前往 Google 登入');
      await tapText(tester, '稍後再說');
      expect(find.byType(MonthGrid), findsOneWidget);
    });

    testWidgets('back on the web without finishing: said, with the way on', (tester) async {
      await pumpApp(tester, seededChurch());
      await go(tester, '/me/calendar?result=denied');
      expect(findShown('Google 日曆還沒連接好'), findsOneWidget);
      expect(find.text('再試一次'), findsOneWidget);
      await tapText(tester, '稍後再說');
      expect(find.byType(MonthGrid), findsOneWidget);
    });

    testWidgets('none picked yet: only the admin is asked to, on the calendar and first on 首頁', (tester) async {
      final b = seededChurch()
        ..calendarEvents['grace'] = [event('a', '聖誕晚會', 24)]
        ..connectCalendar('grace');
      await pumpApp(tester, b);
      iPhone(tester);
      await settle(tester);
      expectWhole(tester, '選好後，活動會和 Google 日曆同步');
      expect(
        tester.getRect(row('選擇要用的日曆')).top,
        lessThan(tester.getRect(find.byType(ListRow).at(1)).top),
        reason: 'first on the page',
      );
      await go(tester, '/calendar');
      expect(row('聖誕晚會'), findsOneWidget);
      expect(find.byTooltip('關閉'), findsNothing);
      await tapText(tester, '選擇要用的日曆');
      expect(find.text('中斷連接'), findsOneWidget);
    });

    testWidgets('none picked yet: staff are not told', (tester) async {
      await pumpApp(tester, seededChurch(as: staffMei)..connectCalendar('grace'));
      expect(findShown('選擇要用的日曆'), findsNothing);
      await go(tester, '/calendar');
      expect(findShown('選擇要用的日曆'), findsNothing);
      expect(find.byType(MonthGrid), findsOneWidget);
    });

    testWidgets("the account's own calendar is asked about first", (tester) async {
      const email = 'grace.church.calendar.office.team11@example.com';
      final b = seededChurch()..connectCalendar('grace');
      b.calendarChoices = const [
        (id: 'cal-1', name: '教會行事曆', timeZone: 'Asia/Taipei', primary: false),
        (id: email, name: email, timeZone: 'Asia/Taipei', primary: true),
      ];
      await pumpApp(tester, b);
      iPhone(tester);
      await settle(tester);
      await go(tester, '/me/calendar');
      expectWhole(tester, email);
      expectWhole(tester, '同工看得到這個日曆的所有活動');
      await tapText(tester, '帳號的主要日曆');
      expect(findShown('要用帳號的主要日曆嗎？'), findsOneWidget);
      expect(findShown('同工看得到裡面的所有活動，包括私人行程'), findsOneWidget);
      await tapText(tester, '取消');
      expect(b.calendars['grace']!.calendarName, isNull);
      await tapText(tester, '帳號的主要日曆');
      await tapText(tester, '使用');
      expect(b.calendars['grace']!.calendarId, email);
    });

    testWidgets('picked, both sides show together with nothing more to do', (tester) async {
      final b = seededChurch()
        ..calendarEvents['grace'] = [event('a', '聖誕晚會', 24)]
        ..calendarContents['cal-1'] = [event('g', '牧者外出', 28)]
        ..connectCalendar('grace');
      await pumpApp(tester, b);
      await go(tester, '/me/calendar');
      await tapText(tester, '教會行事曆');
      await go(tester, '/calendar');
      expect(row('聖誕晚會'), findsOneWidget);
      expect(row('牧者外出'), findsOneWidget);
      expect(findShownContaining('Google 日曆'), findsNothing);
    });

    testWidgets('a pick goes on after the page is left, and is said when it fails', (tester) async {
      final b = seededChurch()..connectCalendar('grace');
      await pumpApp(tester, b);
      await go(tester, '/calendar');
      await tapText(tester, '選擇要用的日曆');
      final held = b.calendarSelectHeld = Completer<void>();
      await tester.tap(findShown('教會行事曆').last);
      await tester.pump();
      await tester.tap(find.byType(BackButton));
      await settle(tester);
      expect(findShown('選擇要用的日曆'), findsNothing, reason: 'picked, as far as I am concerned');
      held.completeError(const CloudException(CloudErrorCode.unavailable));
      await settle(tester);
      expect(row('選擇要用的日曆'), findsOneWidget);
      b.calendarSelectHeld = null;
      await tapText(tester, '再試一次');
      expect(b.calendars['grace']!.calendarName, '教會行事曆');
    });
  });

  group('the calendar going', () {
    testWidgets('disconnected: at once; what the church added or serves at stays', (tester) async {
      final b = seededChurch()
        ..connectCalendar('grace', calendarName: '教會行事曆', calendarId: 'cal-1')
        ..calendarEvents['grace'] = [
          event('served', '聖誕晚會', 24),
          event('team', '青年退修會', 25, groups: const ['service:youth']),
          event('google', '牧者外出', 28),
        ];
      final served = b.calendarEvents['grace']!.first;
      b.rosters['grace']![Roster.idForEvent('served')] = eventRoster(
        served,
        duties: const [
          Duty(role: '主持', people: ['李美玉']),
        ],
        calendarId: 'cal-1',
      ).copyWith(saved: true);
      await pumpApp(tester, b);
      iPhone(tester);
      await settle(tester);
      await go(tester, '/me/calendar');
      await tapText(tester, '中斷連接');
      expect(findShown('中斷 Google 日曆連接？'), findsOneWidget);
      expect(findShown('在 App 新增的和排了服事的活動會留著，其他 Google 日曆的活動不再顯示'), findsOneWidget);
      final held = b.calendarDisconnectHeld = Completer<void>();
      await tester.tap(find.text('中斷連接').last);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(row(connect), findsOneWidget, reason: 'before the backend answers');
      held.complete();
      await settle(tester);
      await go(tester, '/calendar');
      expect(row('聖誕晚會'), findsOneWidget);
      expect(row('青年退修會'), findsOneWidget);
      expect(row('牧者外出'), findsNothing);
      expect(row(connect), findsOneWidget);
    });

    testWidgets('the calendar opened again before the backend answers: only what stays', (tester) async {
      final b = seededChurch()
        ..connectCalendar('grace', calendarName: '教會行事曆', calendarId: 'cal-1')
        ..calendarEvents['grace'] = [
          event('team', '青年退修會', 25, groups: const ['service:youth']),
          event('google', '牧者外出', 28),
        ];
      await pumpApp(tester, b);
      await go(tester, '/calendar');
      expect(row('牧者外出'), findsOneWidget);
      await go(tester, '/me/calendar');
      final held = b.calendarDisconnectHeld = Completer<void>();
      await tapText(tester, '中斷連接');
      await tester.tap(find.text('中斷連接').last);
      await tester.pump(const Duration(milliseconds: 400));
      await go(tester, '/calendar');
      expect(tester.takeException(), isNull);
      expect(row('青年退修會'), findsOneWidget);
      expect(row('牧者外出'), findsNothing);
      held.complete();
      await settle(tester);
    });

    testWidgets('disconnecting that fails puts it back, with 再試一次', (tester) async {
      final b = seededChurch()..connectCalendar('grace', calendarName: '教會行事曆');
      await pumpApp(tester, b);
      await go(tester, '/me/calendar');
      final held = b.calendarDisconnectHeld = Completer<void>();
      await tapText(tester, '中斷連接');
      await tester.tap(find.text('中斷連接').last);
      await tester.pump(const Duration(milliseconds: 400));
      held.completeError(const CloudException(CloudErrorCode.unavailable));
      await settle(tester);
      expect(row('中斷連接'), findsOneWidget);
      b.calendarDisconnectHeld = null;
      await tapText(tester, '再試一次');
      expect(b.calendars['grace'], isNull);
    });

    testWidgets('the grant refused: the events stay, and the admin is asked to reconnect', (tester) async {
      final launches = captureLaunches();
      final b = seededChurch()
        ..calendarEvents['grace'] = [
          event('a', '聖誕晚會', 24, groups: const ['service:youth']),
        ]
        ..connectCalendar('grace', calendarName: '教會行事曆')
        ..breakCalendar('grace');
      await pumpApp(tester, b);
      iPhone(tester);
      await settle(tester);
      await go(tester, '/calendar');
      expect(row('聖誕晚會'), findsOneWidget);
      expect(find.byTooltip('關閉'), findsNothing);
      expectWhole(tester, '授權失效了，連接後會自動同步');
      await tapText(tester, '重新連接 Google 日曆');
      expect(row('中斷連接'), findsOneWidget);
      expectWhole(tester, '授權失效了，連接後會自動同步');
      await tapText(tester, '重新連接');
      expect(launches.opened, hasLength(1));
    });

    testWidgets('the grant refused: staff are not told, and see the events', (tester) async {
      final b = seededChurch(as: staffMei)
        ..calendarEvents['grace'] = [
          event('a', '聖誕晚會', 24, groups: const ['service:sunday']),
        ]
        ..connectCalendar('grace', calendarName: '教會行事曆')
        ..breakCalendar('grace');
      await pumpApp(tester, b);
      await go(tester, '/calendar');
      expect(row('聖誕晚會'), findsOneWidget);
      expect(findShownContaining('重新連接'), findsNothing);
    });

    testWidgets('who connected it is no longer an admin: said once, and can be put away', (tester) async {
      final b = seededChurch()
        ..connectCalendar('grace', calendarName: '教會行事曆')
        ..loseCalendarConnector('grace');
      await pumpApp(tester, b);
      iPhone(tester);
      await settle(tester);
      await go(tester, '/calendar');
      expectWhole(tester, '原本連接的人已經不是管理員');
      expect(row('重新連接 Google 日曆'), findsOneWidget);
      await tester.tap(find.byTooltip('關閉'));
      await settle(tester);
      expect(row('重新連接 Google 日曆'), findsNothing);
      expect(findShown(connect), findsNothing);
      // Another time it happens is said again.
      b
        ..connectCalendar('grace', calendarName: '教會行事曆')
        ..loseCalendarConnector('grace');
      await settle(tester);
      expect(row('重新連接 Google 日曆'), findsOneWidget);
    });
  });

  group('two churches', () {
    MemoryBackend two() {
      final b = seededChurch();
      return seededChurch(id: 'north', into: b);
    }

    Future<void> to(WidgetTester tester, String church) async {
      ProviderScope.containerOf(
        tester.element(find.byType(Scaffold).first),
        listen: false,
      ).read(selectedChurchProvider.notifier).select(church);
      await settle(tester);
    }

    const failure = CloudException(CloudErrorCode.unavailable);

    testWidgets('disconnecting that fails once I am in another church is not offered again', (tester) async {
      final b = two()
        ..connectCalendar('grace', calendarName: '教會行事曆')
        ..connectCalendar('north', calendarName: '北門行事曆');
      await pumpApp(tester, b);
      await go(tester, '/me/calendar');
      final held = b.calendarDisconnectHeld = Completer<void>();
      await tapText(tester, '中斷連接');
      await tester.tap(find.text('中斷連接').last);
      await tester.pump(const Duration(milliseconds: 400));
      await to(tester, 'north');
      held.completeError(failure);
      await settle(tester);
      expect(find.text('再試一次'), findsNothing);
      expect(b.calendars['north']!.calendarName, '北門行事曆');
    });

    for (final pick in [false, true]) {
      testWidgets('${pick ? 'a pick' : 'disconnecting'} that fails once I am back from another church is said', (
        tester,
      ) async {
        final b = two()
          ..connectCalendar('grace', calendarName: pick ? '' : '教會行事曆', calendarId: pick ? null : 'cal-1')
          ..connectCalendar('north', calendarName: '北門行事曆');
        await pumpApp(tester, b);
        await go(tester, '/me/calendar');
        final held = Completer<void>();
        if (pick) {
          b.calendarSelectHeld = held;
          await tester.tap(findShown('教會行事曆').last);
        } else {
          b.calendarDisconnectHeld = held;
          await tapText(tester, '中斷連接');
          await tester.tap(find.text('中斷連接').last);
        }
        await tester.pump(const Duration(milliseconds: 400));
        await to(tester, 'north');
        await to(tester, 'grace');
        held.completeError(failure);
        await settle(tester);
        expect(find.byType(SnackBar), findsOneWidget);
        expect(find.text('再試一次'), findsOneWidget);
        expect(b.calendars['north']!.calendarName, '北門行事曆');
      });
    }

    testWidgets('再試一次 on an event, once signed out, does nothing', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/calendar');
      await openNewEvent(tester);
      await tester.enterText(find.byType(TextField).first, '禱告會');
      await tester.pump();
      b.failNextWrite = failure;
      await tester.tap(shownText('儲存').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      final again = tester.widget<SnackBarAction>(find.byType(SnackBarAction)).onPressed;
      await b.auth.signOut();
      await settle(tester);
      again();
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(b.calendarEvents['grace'] ?? const [], isEmpty);
    });

    for (final failsAgain in [false, true]) {
      testWidgets(
        '再試一次 on an event, once its 事工 page was left, adds it once${failsAgain ? ', failing again first' : ''}',
        (
          tester,
        ) async {
          final b = seededChurch();
          b.ministries['grace'] = const MinistrySettings(
            ministries: [Ministry(id: 'media', name: '多媒體')],
            ids: ['media'],
          );
          await pumpApp(tester, b);
          await go(tester, '/me/groups/ministry/media');
          await tapText(tester, '新增活動');
          await tester.enterText(find.byType(TextField).first, '禱告會');
          await tester.pump();
          b.failNextWrite = failure;
          await tester.tap(shownText('儲存').last);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));
          await tester.tap(find.byType(BackButton));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));
          expect(shownText('新增活動'), findsNothing, reason: 'the page is gone');
          if (failsAgain) {
            b.failNextWrite = failure;
            await tapText(tester, '再試一次');
            expect(b.calendarEvents['grace'] ?? const [], isEmpty);
          }
          await tapText(tester, '再試一次');
          expect([for (final e in b.calendarEvents['grace']!) e.title], ['禱告會']);
          expect(find.text('已儲存活動'), findsOneWidget);
        },
      );
    }

    for (final pick in [false, true]) {
      final what = pick ? 'a pick' : 'disconnecting';
      Future<VoidCallback> failed(WidgetTester tester, MemoryBackend b) async {
        await pumpApp(tester, b);
        await go(tester, '/me/calendar');
        final held = Completer<void>();
        if (pick) {
          b.calendarSelectHeld = held;
          await tester.tap(findShown('教會行事曆').last);
        } else {
          b.calendarDisconnectHeld = held;
          await tapText(tester, '中斷連接');
          await tester.tap(find.text('中斷連接').last);
        }
        await tester.pump(const Duration(milliseconds: 400));
        held.completeError(failure);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        b.calendarSelectHeld = b.calendarDisconnectHeld = null;
        return tester.widget<SnackBarAction>(find.byType(SnackBarAction)).onPressed;
      }

      MemoryBackend one() =>
          seededChurch()
            ..connectCalendar('grace', calendarName: pick ? '' : '教會行事曆', calendarId: pick ? null : 'cal-1');

      testWidgets('再試一次 on $what, once signed out, does nothing', (tester) async {
        final b = one();
        final again = await failed(tester, b);
        final before = b.calendars['grace'];
        await b.auth.signOut();
        await settle(tester);
        again();
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(b.calendars['grace'], before);
      });

      testWidgets('再試一次 on $what, once 設定 was left, still does it', (tester) async {
        final b = one();
        await failed(tester, b);
        await go(tester, '/home');
        await tapText(tester, '再試一次');
        expect(b.calendars['grace']?.calendarName, pick ? '教會行事曆' : null);
      });
    }

    testWidgets('a pick that another replaced says nothing when it fails, in another church too', (tester) async {
      final b = two()..connectCalendar('grace');
      b.calendarChoices = const [
        (id: 'a', name: '甲行事曆', timeZone: 'Asia/Taipei', primary: false),
        (id: 'b', name: '乙行事曆', timeZone: 'Asia/Taipei', primary: false),
      ];
      await pumpApp(tester, b);
      await go(tester, '/me/calendar');
      final held = b.calendarSelectHeld = Completer<void>();
      await tester.tap(findShown('甲行事曆').last);
      await tester.pump();
      b.calendarSelectHeld = null;
      await tapText(tester, '乙行事曆');
      await to(tester, 'north');
      held.completeError(failure);
      await settle(tester);
      expect(find.byType(SnackBar), findsNothing);
      expect(b.calendars['grace']!.calendarId, 'b');
    });

    testWidgets('再試一次 on an event is taken away once I am in another church', (tester) async {
      final b = two();
      await pumpApp(tester, b);
      await go(tester, '/calendar');
      await openNewEvent(tester);
      await tester.enterText(find.byType(TextField).first, '禱告會');
      await tester.pump();
      b.failNextWrite = failure;
      await tapText(tester, '儲存');
      expect(find.text('再試一次'), findsOneWidget);
      await to(tester, 'north');
      expect(find.text('再試一次'), findsNothing);
    });

    testWidgets('再試一次 on a pick is taken away once I am in another church', (tester) async {
      final b = two()..connectCalendar('grace');
      await pumpApp(tester, b);
      await go(tester, '/me/calendar');
      final held = b.calendarSelectHeld = Completer<void>();
      await tester.tap(findShown('教會行事曆').last);
      await tester.pump();
      held.completeError(failure);
      await settle(tester);
      expect(find.text('再試一次'), findsOneWidget);
      await to(tester, 'north');
      expect(find.text('再試一次'), findsNothing);
    });

    testWidgets('復原 of a deleted event is taken away once I am in another church', (tester) async {
      final b = two()..calendarEvents['grace'] = [event('a', '聖誕晚會', 24)];
      await pumpApp(tester, b);
      await go(tester, '/calendar');
      await tapText(tester, '聖誕晚會');
      await tapText(tester, '刪除活動');
      expect(find.text('復原'), findsOneWidget);
      await to(tester, 'north');
      expect(find.text('復原'), findsNothing);
      expect(b.calendarEvents['north'] ?? const [], isEmpty);
    });

    testWidgets('再試一次 on a pick, once I am in another church, changes neither', (tester) async {
      final b = two()
        ..connectCalendar('grace')
        ..connectCalendar('north', calendarName: '北門行事曆', calendarId: 'north-cal');
      await pumpApp(tester, b);
      await go(tester, '/me/calendar');
      final held = b.calendarSelectHeld = Completer<void>();
      await tester.tap(findShown('教會行事曆').last);
      await tester.pump();
      held.completeError(failure);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      b.calendarSelectHeld = null;
      final again = tester.widget<SnackBarAction>(find.byType(SnackBarAction)).onPressed;
      await to(tester, 'north');
      again();
      await settle(tester);
      expect(b.calendars['north']!.calendarId, 'north-cal');
      expect(b.calendars['grace']!.calendarId, isNull);
    });

    for (final after in [false, true]) {
      testWidgets('an event failing ${after ? 'after' : 'before'} I go to another church is not added there', (
        tester,
      ) async {
        final b = two();
        await pumpApp(tester, b);
        await go(tester, '/calendar');
        await openNewEvent(tester);
        await tester.enterText(find.byType(TextField).first, '禱告會');
        await tester.pump();
        final held = b.calendarSaveHeld = Completer<void>();
        await tester.tap(shownText('儲存').last);
        await tester.pump(const Duration(milliseconds: 600));
        VoidCallback? again;
        if (after) {
          await to(tester, 'north');
          held.completeError(failure);
          await settle(tester);
          expect(find.text('再試一次'), findsNothing);
        } else {
          held.completeError(failure);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));
          again = tester.widget<SnackBarAction>(find.byType(SnackBarAction)).onPressed;
          await to(tester, 'north');
        }
        b.calendarSaveHeld = null;
        again?.call();
        await settle(tester);
        expect(b.calendarEvents['north'] ?? const [], isEmpty);
        expect(b.calendarEvents['grace'] ?? const [], isEmpty);
      });
    }

    testWidgets('an event written in one church is not saved in the one opened under its editor', (tester) async {
      final b = two();
      await pumpApp(tester, b);
      await go(tester, '/calendar');
      await openNewEvent(tester);
      await tester.enterText(find.byType(TextField).first, '禱告會');
      await tester.pump();
      await to(tester, 'north');
      if (shownText('儲存').evaluate().isNotEmpty) await tapText(tester, '儲存');
      expect(b.calendarEvents['north'] ?? const [], isEmpty);
    });

    testWidgets('only staff in the next one: not asked to pick a calendar while that is read', (tester) async {
      final b = seededChurch()..connectCalendar('grace', calendarName: '教會行事曆');
      b
        ..addChurch('北門堂', id: 'north')
        ..addMember('north', pastor.copyWith(role: Role.staff))
        ..connectCalendar('north');
      final gate = Completer<void>();
      await pumpApp(
        tester,
        b,
        overrides: [
          meProvider.overrideWith((ref) {
            final church = openChurch(ref);
            final uid = ref.watch(uidProvider)!;
            final me = church.member(uid);
            return church.churchId == 'north' ? gate.future.asStream().asyncExpand((_) => me) : me;
          }),
        ],
      );
      await go(tester, '/calendar');
      ProviderScope.containerOf(
        tester.element(find.byType(Scaffold).first),
        listen: false,
      ).read(selectedChurchProvider.notifier).select('north');
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(findShown('選擇要用的日曆'), findsNothing);
      }
      gate.complete();
      await settle(tester);
      expect(findShown('選擇要用的日曆'), findsNothing);
    });
  });

  testWidgets('a pick that fails after another was made is not offered again', (tester) async {
    final b = seededChurch()..connectCalendar('grace');
    b.calendarChoices = const [
      (id: 'a', name: '甲行事曆', timeZone: 'Asia/Taipei', primary: false),
      (id: 'b', name: '乙行事曆', timeZone: 'Asia/Taipei', primary: false),
    ];
    await pumpApp(tester, b);
    await go(tester, '/me/calendar');
    final held = b.calendarSelectHeld = Completer<void>();
    await tester.tap(findShown('甲行事曆').last);
    await tester.pump();
    b.calendarSelectHeld = null;
    await tapText(tester, '乙行事曆');
    held.completeError(const CloudException(CloudErrorCode.unavailable));
    await settle(tester);
    expect(find.text('再試一次'), findsNothing);
    expect(b.calendars['grace']!.calendarId, 'b');
  });

  testWidgets('the grant gone: one only in Google is not said to be deleted', (tester) async {
    final b = seededChurch()
      ..calendarEvents['grace'] = [event('g', '牧者外出', 28)]
      ..connectCalendar('grace', calendarName: '教會行事曆');
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await tapText(tester, '牧者外出');
    final held = b.calendarEventsHeld = Completer<void>();
    b.breakCalendar('grace');
    await tester.pump();
    await tapText(tester, '刪除活動');
    expect(findShownContaining('已刪除'), findsNothing);
    expect(find.text('復原'), findsNothing);
    expect(find.text('再試一次'), findsNothing, reason: 'it would fail the same');
    expect(findShownContaining('行事曆剛有變動'), findsOneWidget);
    expect(findShownContaining('請檢查網路'), findsNothing, reason: 'it would fail the same');
    held.complete();
    b.calendarEventsHeld = null;
    await settle(tester);
    expect(row('牧者外出'), findsNothing, reason: 'read again: not one of ours');
  });

  testWidgets('who connected it is no longer an admin: 設定 says why, until connected again', (tester) async {
    const why = '原本連接的人已經不是管理員';
    final b = seededChurch()
      ..connectCalendar('grace', calendarName: '教會行事曆')
      ..loseCalendarConnector('grace');
    await pumpApp(tester, b, textScale: 1.3);
    iPhone(tester);
    await settle(tester);
    await go(tester, '/me/calendar');
    expectWhole(tester, why);
    // The steps, where the calendar's prompt leads too.
    await tapText(tester, connect);
    expectWhole(tester, why);
    expect(tester.takeException(), isNull);
    b.connectCalendar('grace');
    await settle(tester);
    expect(findShown(why), findsNothing);
  });

  testWidgets('never connected: 設定 gives no reason', (tester) async {
    await pumpApp(tester, seededChurch());
    await go(tester, '/me/calendar');
    expect(findShownContaining('不是管理員'), findsNothing);
    await tapText(tester, connect);
    expect(findShownContaining('不是管理員'), findsNothing);
  });

  testWidgets('every calendar prompt has its icon in the accent color, light and dark', (tester) async {
    for (final (brightness, colors) in [(Brightness.light, AppColors.light), (Brightness.dark, AppColors.dark)]) {
      for (final prompt in CalendarPrompt.values) {
        await pumpWidgetInApp(tester, CalendarPromptCard(prompt), brightness: brightness);
        await settle(tester);
        final icon = tester.widget<RichText>(
          find.descendant(of: find.byIcon(Symbols.calendar_month_rounded), matching: find.byType(RichText)),
        );
        expect(icon.text.style!.color, colors.accent, reason: '$prompt, $brightness');
      }
    }
  });

  testWidgets('the grant given again with its calendar picked by itself: done, and another may be picked', (
    tester,
  ) async {
    captureLaunches();
    final b = seededChurch()
      ..calendarChoices = const [
        (id: 'cal-1', name: '教會行事曆', timeZone: null, primary: false),
        (id: 'cal-2', name: '青年行事曆', timeZone: null, primary: false),
      ]
      ..connectCalendar('grace', calendarName: '教會行事曆', calendarId: 'cal-1')
      ..breakCalendar('grace');
    await pumpApp(tester, b);
    await go(tester, '/me/calendar');
    await tapText(tester, '重新連接');
    b.connectCalendar('grace');
    await settle(tester);
    expect(findShownContaining('授權失效了'), findsNothing);
    expect(row('教會行事曆'), findsOneWidget);
    await tapText(tester, '青年行事曆');
    expect(b.calendars['grace']!.calendarId, 'cal-2');
    await go(tester, '/calendar');
    expect(findShownContaining('Google 日曆'), findsNothing);
  });

  testWidgets('back from Google with the calendar as it was: nothing left to do', (tester) async {
    captureLaunches();
    final b = seededChurch()
      ..connectCalendar('grace', calendarName: '教會行事曆', calendarId: 'cal-1')
      ..loseCalendarConnector('grace');
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await tapText(tester, '重新連接 Google 日曆');
    await tapText(tester, '前往 Google 登入');
    b.connectCalendar('grace', calendarName: '教會行事曆', calendarId: 'cal-1');
    await settle(tester);
    expect(find.byType(MonthGrid), findsOneWidget);
    expect(findShownContaining('Google 日曆'), findsNothing);
  });

  testWidgets('390 wide, long names and larger text: nothing cut', (tester) async {
    const title = '二〇二六年聖誕節聯合崇拜暨社區關懷感恩晚會與愛宴';
    final b = seededChurch()..calendarEvents['grace'] = [event('a', title, 2)];
    b.rosters['grace']![Roster.idForEvent('a')] = eventRoster(
      b.calendarEvents['grace']!.single,
      duties: const [
        Duty(role: '主持', people: ['李美玉', '陳志豪', '王大明']),
      ],
    ).copyWith(saved: true);
    await pumpApp(tester, b, textScale: 1.3);
    iPhone(tester);
    await settle(tester);
    await go(tester, '/calendar');
    expectWhole(tester, connect);
    expectWhole(tester, later);
    await tester.scrollUntilVisible(row(title), 100, scrollable: find.byType(Scrollable).last);
    await tester.ensureVisible(row(title));
    await tester.pump();
    // The bar on the month is cut short, as any long one's.
    expectWhole(tester, title, within: row(title));
    await tester.tap(row(title));
    await settle(tester);
    await tapText(tester, '安排服事');
    for (final name in ['李美玉', '陳志豪', '王大明']) {
      expectWhole(tester, name);
    }
    expect(tester.takeException(), isNull);
  });
}
