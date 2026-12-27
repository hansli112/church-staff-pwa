import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/data/backend.dart' show CloudErrorCode, CloudException;
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/models.dart';

import '../support/harness.dart';
import '../support/seed.dart';

Future<void> go(WidgetTester tester, String location) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
  await settle(tester);
}

/// As a row opens it: over the page it is on.
Future<void> open(WidgetTester tester, String location) async {
  unawaited(GoRouter.of(tester.element(find.byType(Scaffold).last)).push<void>(location));
  await settle(tester);
}

String at(WidgetTester tester) => GoRouter.of(
  tester.element(find.byType(Scaffold).last),
).routerDelegate.currentConfiguration.last.matchedLocation;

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

Finder row(String title) => find.ancestor(of: findShown(title), matching: find.byType(ListRow));

/// Another admin, with a long name, who may have connected the calendar.
const hao = Member(uid: 'linhao', name: '歐陽林豪佳', role: Role.admin);

/// Connected it as an admin, and is 行政 now.
const wasAdmin = Member(
  uid: 'linhao',
  name: '歐陽林豪佳',
  identities: [OfficeIdentity()],
  groups: {Group.rosterEditors, Group.calendarEditors},
);

const removeBody = 'Google 日曆是歐陽林豪佳連接的，移除後會中斷連接。要繼續同步，請先改由你連接。';
const account = 'grace.church@example.com';

MemoryBackend connected({String by = 'linhao', Member as = pastor, Member other = hao}) =>
    seededChurch(
        as: as,
        extra: [other],
      )
      ..calendarChoices = const [
        (id: 'cal-1', name: '教會行事曆', timeZone: null, primary: false),
        (id: account, name: account, timeZone: null, primary: true),
      ]
      ..connectCalendar('grace', calendarName: '教會行事曆', calendarId: 'cal-1', by: by);

void main() {
  group('removing who connected it', () {
    testWidgets('asked: 移除並中斷連接 removes them, with 復原, and the calendar goes with them', (tester) async {
      final b = connected();
      await pumpApp(tester, b);
      iPhone(tester);
      await settle(tester);
      await go(tester, '/me/members');
      await tapText(tester, '歐陽林豪佳');
      await tapText(tester, '移除同工');
      expect(findShown('移除「歐陽林豪佳」？'), findsOneWidget);
      expect(findShown(removeBody), findsOneWidget);
      await tapText(tester, '取消');
      expect(b.members['grace'], contains('linhao'));
      expect(at(tester), '/me/members/linhao');

      await tapText(tester, '移除同工');
      await tapText(tester, '移除並中斷連接');
      expect(find.text('已移除「歐陽林豪佳」'), findsOneWidget);
      await tapText(tester, '復原');
      expect(findShown('歐陽林豪佳'), findsOneWidget);
      expect(b.calendars['grace']!.usable, isTrue);

      await tapText(tester, '歐陽林豪佳');
      await tapText(tester, '移除同工');
      await tapText(tester, '移除並中斷連接');
      await tester.pump(const Duration(seconds: 6));
      await settle(tester);
      expect(b.members['grace'], isNot(contains('linhao')));
      expect(b.calendars['grace']!.connectorGone, ConnectorGone.left);
    });

    testWidgets('a name in Latin letters has spaces around it in the Chinese sentence', (tester) async {
      const hans = Member(uid: 'linhao', name: 'Hans Lee (Hans)', role: Role.admin);
      await pumpApp(tester, connected(other: hans));
      iPhone(tester);
      await settle(tester);
      await go(tester, '/me/members');
      await tapText(tester, 'Hans Lee (Hans)');
      await tapText(tester, '移除同工');
      expect(findShown('Google 日曆是 Hans Lee (Hans) 連接的，移除後會中斷連接。要繼續同步，請先改由你連接。'), findsOneWidget);
    });

    testWidgets('改由我連接: back on their page once done, where removing them no longer asks', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        final launches = captureLaunches();
        final b = connected();
        await pumpApp(tester, b);
        iPhone(tester);
        await settle(tester);
        await go(tester, '/me/members');
        await tapText(tester, '歐陽林豪佳');
        await tapText(tester, '移除同工');
        await tapText(tester, '改由我連接');
        for (final text in [
          '改由你連接 Google 日曆',
          '用教會的 Google 帳號登入',
          '用其他帳號的話，先在 Google 日曆把「教會行事曆」共用給那個帳號，權限選「變更活動及查看活動詳細資料」',
          '權限每一項都勾選',
          '只會讀寫「教會行事曆」',
        ]) {
          expect(findShown(text), findsOneWidget, reason: text);
        }
        await tapText(tester, '前往 Google 登入');
        expect(launches.opened.single, startsWith('https://accounts.google.com/'));
        expect(b.calendarConsents.single, (takeOver: true, removing: 'linhao'));

        b.takeOverCalendar('grace', 'pastor');
        await settle(tester);
        expect(launches.closed, 1);
        expect(at(tester), '/me/members/linhao');
        expect(find.text('Google 日曆已改由你連接'), findsOneWidget);
        // The toast leaves the last row in reach.
        await tester.drag(find.byType(ListView).last, const Offset(0, -2000));
        await settle(tester);
        expect(
          tester.getRect(row('移除同工')).bottom,
          lessThanOrEqualTo(tester.getRect(find.byType(SnackBar)).top),
        );
        await tapText(tester, '移除同工');
        expect(findShown(removeBody), findsNothing);
        expect(find.text('已移除「歐陽林豪佳」'), findsOneWidget);
        await tester.pump(const Duration(seconds: 6));
        await settle(tester);
        expect(b.members['grace'], isNot(contains('linhao')));
        expect(b.calendars['grace']!.usable, isTrue, reason: 'it is mine now');
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('back from Google on the web: said on their page, and removing them works there', (tester) async {
      final b = connected(by: 'pastor');
      await pumpApp(tester, b);
      await go(tester, '/me/members/linhao?result=takenOver');
      expect(find.text('Google 日曆已改由你連接'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
      await settle(tester);
      await tapText(tester, '移除同工');
      expect(at(tester), '/me/members');
      expect(find.text('已移除「歐陽林豪佳」'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
      await settle(tester);
      expect(b.members['grace'], isNot(contains('linhao')));
    });

    for (final (what, by) in [('someone else', 'pastor'), ('no one known', null)]) {
      testWidgets('connected by $what: removed as before', (tester) async {
        final b = connected();
        b.connectCalendar('grace', calendarName: '教會行事曆', calendarId: 'cal-1', by: by);
        await pumpApp(tester, b);
        await go(tester, '/me/members');
        await tapText(tester, '歐陽林豪佳');
        await tapText(tester, '移除同工');
        expect(find.text('已移除「歐陽林豪佳」'), findsOneWidget);
      });
    }
  });

  group('taking it over', () {
    testWidgets('from 設定: who connected it, then me', (tester) async {
      captureLaunches();
      final b = connected();
      await pumpApp(tester, b);
      iPhone(tester);
      await settle(tester);
      await go(tester, '/me/calendar');
      expect(findShown('由「歐陽林豪佳」連接'), findsOneWidget);
      await tapText(tester, '改由我連接');
      await tapText(tester, '前往 Google 登入');
      expect(b.calendarConsents.single, (takeOver: true, removing: null));
      b.takeOverCalendar('grace', 'pastor');
      await settle(tester);
      expect(at(tester), '/me/calendar');
      expect(find.text('Google 日曆已改由你連接'), findsOneWidget);
      expect(findShown('由你連接'), findsOneWidget);
      expect(findShown('改由我連接'), findsNothing);
      expect(b.calendars['grace']!.calendarId, 'cal-1');
    });

    testWidgets('an account that cannot edit it: said, the calendar still syncing, another account to try', (
      tester,
    ) async {
      captureLaunches();
      final b = connected();
      await pumpApp(tester, b);
      iPhone(tester);
      await settle(tester);
      // One of before says nothing.
      b.takeOverCalendar('grace', 'pastor', refused: true);
      await go(tester, '/me/calendar');
      await tapText(tester, '改由我連接');
      expect(findShown('這個帳號不能編輯「教會行事曆」'), findsNothing);
      await tapText(tester, '前往 Google 登入');
      b.takeOverCalendar('grace', 'pastor', refused: true);
      await settle(tester);
      expect(findShown('這個帳號不能編輯「教會行事曆」'), findsOneWidget);
      expect(findShown('日曆仍照常同步'), findsOneWidget);
      await tapText(tester, '使用其他帳號');
      expect(b.calendarConsents, hasLength(2));
      await tapText(tester, '取消');
      expect(at(tester), '/me/calendar');
      expect(findShown('由「歐陽林豪佳」連接'), findsOneWidget);
    });

    testWidgets("another admin's refusal is not mine", (tester) async {
      captureLaunches();
      final b = connected();
      await pumpApp(tester, b);
      await open(tester, '/me/calendar/take-over');
      await tapText(tester, '前往 Google 登入');
      b.takeOverCalendar('grace', 'someone', refused: true);
      await settle(tester);
      expect(findShown('這個帳號不能編輯「教會行事曆」'), findsNothing);
      expect(findShown('Google 日曆還沒連接好'), findsOneWidget, reason: "back from Google's page, nothing done");
    });

    for (final (result, title, note) in [
      ('readonly', '這個帳號不能編輯「教會行事曆」', '日曆仍照常同步'),
      ('denied', 'Google 日曆還沒連接好', '日曆仍照常同步'),
      ('expired', 'Google 日曆還沒連接好', '日曆仍照常同步'),
    ]) {
      testWidgets('back on the web with $result: said, 取消 to the page it began on', (tester) async {
        final b = connected();
        await pumpApp(tester, b);
        await go(tester, '/me/calendar/take-over?result=$result&removing=linhao');
        expect(findShown(title), findsOneWidget);
        expect(findShown(note), findsOneWidget);
        await tapText(tester, '取消');
        expect(at(tester), '/me/members/linhao');
        await go(tester, '/me/calendar/take-over?result=$result');
        await tapText(tester, '取消');
        expect(at(tester), '/me/calendar');
      });
    }

    testWidgets('back on the web, done: said on 設定', (tester) async {
      await pumpApp(tester, connected(by: 'pastor'));
      await go(tester, '/me/calendar?result=takenOver');
      expect(find.text('Google 日曆已改由你連接'), findsOneWidget);
      expect(findShown('由你連接'), findsOneWidget);
      expect(findShown('Google 日曆還沒連接好'), findsNothing);
    });

    testWidgets('connected before that was kept: no name, nothing to take over', (tester) async {
      final b = connected()..connectCalendar('grace', calendarName: '教會行事曆', calendarId: 'cal-1');
      await pumpApp(tester, b);
      await go(tester, '/me/calendar');
      expect(findShown(account), findsWidgets);
      expect(findShownContaining('由「'), findsNothing);
      expect(findShown('改由我連接'), findsNothing);
    });
  });

  group('who connected it, no longer an admin', () {
    testWidgets('帳號 has it, with the way off it', (tester) async {
      final b = connected(as: wasAdmin, other: wasAdmin);
      await pumpApp(tester, b);
      iPhone(tester);
      await settle(tester);
      await go(tester, '/me/profile');
      expect(tester.getRect(row('Google 日曆')).bottom, lessThan(tester.getRect(row('登入方式')).top));
      await tapText(tester, 'Google 日曆');
      expect(findShown(account), findsOneWidget);
      expect(findShown('由你連接'), findsOneWidget);
      expect(findShown('你已經不是管理員，教會的日曆仍用這個帳號同步'), findsOneWidget);
      expect(findShown('教會行事曆'), findsNothing, reason: "the account's other calendars are not theirs to see");

      final held = b.calendarDisconnectHeld = Completer<void>();
      await tapText(tester, '中斷連接');
      expect(findShown('中斷 Google 日曆連接？'), findsOneWidget);
      await tapText(tester, '中斷連接');
      expect(at(tester), '/me/profile', reason: 'not waiting on the backend');
      expect(row('Google 日曆'), findsNothing);
      held.complete();
      await settle(tester);
      expect(b.calendars['grace']!.connectorGone, ConnectorGone.withdrew);
    });

    testWidgets('disconnecting that fails: there again, and said', (tester) async {
      final b = connected(as: wasAdmin, other: wasAdmin);
      await pumpApp(tester, b);
      await go(tester, '/me/profile');
      await tapText(tester, 'Google 日曆');
      final held = b.calendarDisconnectHeld = Completer<void>();
      await tapText(tester, '中斷連接');
      await tapText(tester, '中斷連接');
      held.completeError(const CloudException(CloudErrorCode.unavailable));
      await settle(tester);
      expect(row('Google 日曆'), findsOneWidget);
      expect(find.text('再試一次'), findsOneWidget);
    });

    testWidgets('no one else has that row', (tester) async {
      for (final (who, by) in [(hao, 'linhao'), (staffMei, 'linhao')]) {
        await pumpApp(tester, connected(as: who, by: by));
        await go(tester, '/me/profile');
        expect(row('登入方式'), findsOneWidget);
        expect(row('Google 日曆'), findsNothing, reason: who.name);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('going with who connected it', () {
    testWidgets('leaving the church says so first', (tester) async {
      final b = connected(as: wasAdmin, other: wasAdmin);
      await pumpApp(tester, b);
      await go(tester, '/me/church');
      await tester.scrollUntilVisible(find.text('退出教會'), 300);
      await tapText(tester, '退出教會');
      expect(findShownContaining('教會的 Google 日曆是你連接的，退出後會中斷連接'), findsOneWidget);
      expect(findShownContaining('需要重新邀請才能回來'), findsOneWidget);
    });

    testWidgets('deleting the account says so, church by church', (tester) async {
      final b = connected(as: hao);
      seededChurch(as: hao, id: 'north', into: b, extra: [hao]);
      await pumpApp(tester, b);
      await go(tester, '/account');
      const said = '〈恩典堂〉的 Google 日曆是你連接的，刪除帳號後會中斷連接';
      expect(findShown(said), findsOneWidget, reason: 'not of the church with none');
      b.connectCalendar('north', calendarName: '北門', calendarId: 'cal-2', by: 'linhao');
      await go(tester, '/home');
      await go(tester, '/account');
      expect(findShown(said), findsNWidgets(2));
    });

    for (final (gone, said) in [
      (ConnectorGone.left, '原本連接的人已離開教會'),
      (ConnectorGone.withdrew, '原本連接的人自己中斷了'),
      (null, '原本連接的人已經不是管理員'),
    ]) {
      testWidgets('the admins see why: ${gone?.name ?? 'of before'}', (tester) async {
        final b = connected()..loseCalendarConnector('grace', gone: gone);
        await pumpApp(tester, b);
        await go(tester, '/calendar');
        expect(findShown(said), findsOneWidget);
        await go(tester, '/me/calendar');
        expect(findShown(said), findsOneWidget);
        await tapText(tester, '連接 Google 日曆');
        expect(findShown(said), findsOneWidget);
        b.connectCalendar('grace', calendarName: '教會行事曆', by: 'pastor');
        await settle(tester);
        expect(findShown(said), findsNothing);
      });
    }
  });
}
