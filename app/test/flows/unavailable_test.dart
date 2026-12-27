import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/core/design/tokens.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/staff_order.dart';
import 'package:martha/domain/swap.dart';
import 'package:martha/state/attendance.dart';
import 'package:martha/state/providers.dart';
import 'package:martha/state/session.dart';

import '../support/harness.dart';
import '../support/seed.dart';
import '../support/telemetry.dart';

// 不能服事的日子 (#91). The tests start on Thursday 1 October 2026: 李美玉
// ushers on 10/4 and 10/11.

Future<void> go(WidgetTester tester, String path) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
  await settle(tester);
}

/// October [day] on the page of days, scrolled to.
Future<Finder> october(WidgetTester tester, int day) async {
  final f = find.byWidgetPredicate(
    (w) => w is Semantics && (w.properties.label?.startsWith('2026年10月$day日') ?? false),
  );
  await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first);
  await settle(tester);
  return f;
}

/// Back to the top of the page.
Future<void> top(WidgetTester tester) async {
  await tester.drag(find.byType(Scrollable).first, const Offset(0, 5000));
  await settle(tester);
}

UnavailableDays? meisDays(MemoryBackend b) => b.unavailable['grace']?['mei'];

Day _oct(int d) => Day(2026, 10, d);

/// The cell of [role] on October [date] in 安排服事.
Finder cell(String role, int date) => find.byWidgetPredicate(
  (w) => w is Semantics && w.properties.label == '$role, 10月$date日 週日',
);

/// A finger put down on October [from] and lifted on [to], straight away:
/// no holding first.
Future<void> dragAcross(WidgetTester tester, int from, int to) async {
  final start = tester.getCenter(await october(tester, from));
  final end = tester.getCenter(await october(tester, to));
  final gesture = await tester.startGesture(start);
  await gesture.moveTo(Offset.lerp(start, end, 0.5)!);
  await tester.pump();
  await gesture.moveTo(end);
  await tester.pump();
  await gesture.up();
  await settle(tester);
}

/// The color October [day] is shown in.
Future<Color?> dayColor(WidgetTester tester, int day) async =>
    tester.widget<Text>(find.descendant(of: await october(tester, day), matching: find.byType(Text))).style?.color;

/// The color of [weekday]'s letter atop the month.
Color? weekdayColor(WidgetTester tester, String weekday) => tester
    .widget<Text>(find.descendant(of: find.byType(ExcludeSemantics), matching: find.text(weekday)).first)
    .style
    ?.color;

bool shownMarked(WidgetTester tester, int day) {
  final f = find.byWidgetPredicate(
    (w) => w is Semantics && (w.properties.label?.startsWith('2026年10月$day日') ?? false),
  );
  return tester.widget<Semantics>(f).properties.selected ?? false;
}

void main() {
  testWidgets('a tap marks a day, again clears it', (tester) async {
    final b = seededChurch(as: staffMei);
    final telemetry = RecordingTelemetry();
    await pumpApp(tester, b, overrides: [telemetryProvider.overrideWithValue(telemetry)]);
    await go(tester, '/me');
    await tester.tap(find.text('不能服事的日子'));
    await settle(tester);

    await tester.tap(await october(tester, 13));
    await settle(tester);
    expect(meisDays(b), const UnavailableDays().add(_oct(13), _oct(13)));

    await tester.tap(await october(tester, 13));
    await settle(tester);
    expect(meisDays(b)!.isEmpty, isTrue);
    expect(telemetry.named('unavailable_set'), [null, null], reason: 'each change kept');
  });

  testWidgets('a day already served on is not marked: it asks to find a cover or swap first', (tester) async {
    final b = seededChurch(as: staffMei);
    await pumpApp(tester, b);
    await go(tester, '/me/unavailable');
    expect(
      tester.getSemantics(await october(tester, 11)).label,
      '2026年10月11日 星期日，你排了主日崇拜 招待',
      reason: 'read out as served on',
    );

    await tester.tap(await october(tester, 11));
    await settle(tester);
    expect(find.text('10月11日你排了\n主日崇拜 招待'), findsOneWidget);
    expect(find.text('這天不行的話，先找人代或交換。'), findsOneWidget);
    expect(meisDays(b), isNull, reason: 'not marked');
    expect(shownMarked(tester, 11), isFalse);
    await tester.tap(find.text('取消'));
    await settle(tester);
    expect(meisDays(b), isNull);
    expect(find.text('請有空的人代'), findsNothing);

    await tester.tap(await october(tester, 11));
    await settle(tester);
    await tester.tap(find.text('找人代／交換'));
    await settle(tester);
    expect(find.text('10月11日 週日 · 主日崇拜 招待'), findsOneWidget, reason: "the roster's own menu");
    expect(find.text('找一位同工代'), findsOneWidget);
    expect(find.text('和別週交換'), findsOneWidget);
    await tester.tap(find.text('請有空的人代'));
    await settle(tester);
    final r = b.swapRequests['grace']!.values.single;
    expect((r.kind, r.from, r.duty, r.rosterId), (SwapKind.cover, 'mei', '招待', Roster.idFor('sunday', _oct(11))));
    expect(meisDays(b), isNull, reason: 'still not marked');
    expect(find.text('這幾天你已經被排到'), findsNothing);
  });

  testWidgets('several served on one day are all said, a service a line', (tester) async {
    final b = seededChurch(as: staffMei);
    final id = Roster.idFor('sunday', _oct(11));
    final day = b.rosters['grace']![id]!;
    b.rosters['grace']![id] = Roster(
      type: 'sunday',
      day: _oct(11),
      duties: [
        for (final d in day.duties)
          if (d.role != '司琴') d,
        const Duty(role: '司琴', people: ['李美玉'], uids: {'李美玉': 'mei'}),
      ],
    );
    await pumpApp(tester, b);
    await go(tester, '/me/unavailable');
    await tester.tap(await october(tester, 11));
    await settle(tester);
    expect(find.textContaining(RegExp('^10月11日你排了\n主日崇拜 (招待、司琴|司琴、招待)\$')), findsOneWidget);

    await tester.tap(find.text('找人代／交換'));
    await settle(tester);
    expect(find.text('主日崇拜 招待'), findsOneWidget, reason: 'which one first');
    await tester.tap(find.text('主日崇拜 司琴'));
    await settle(tester);
    expect(find.text('10月11日 週日 · 主日崇拜 司琴'), findsOneWidget);
    expect(find.text('請有空的人代'), findsOneWidget);
  });

  testWidgets('dragged across a day served on, the others are marked and that one asks', (tester) async {
    final b = seededChurch(as: staffMei);
    await pumpApp(tester, b);
    await go(tester, '/me/unavailable');

    await dragAcross(tester, 9, 13);
    expect(meisDays(b)!.spans, [UnavailableSpan(_oct(9), _oct(10)), UnavailableSpan(_oct(12), _oct(13))]);
    expect(find.text('10月11日你排了\n主日崇拜 招待'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await settle(tester);

    // Cleared by a drag from a marked day: nothing to ask.
    await dragAcross(tester, 10, 12);
    expect(meisDays(b)!.spans, [UnavailableSpan(_oct(9), _oct(9)), UnavailableSpan(_oct(13), _oct(13))]);
    expect(find.textContaining('你排了'), findsNothing);
  });

  testWidgets('a day marked before it was served on is still said, with 找人代／交換 beside it', (tester) async {
    final b = seededChurch(as: staffMei);
    b.unavailable['grace'] = {'mei': const UnavailableDays().add(_oct(11), _oct(11))};
    await pumpApp(tester, b);
    await go(tester, '/me/unavailable');
    await top(tester);
    expect(find.text('這幾天你已經被排到'), findsOneWidget);
    expect(find.text('主日崇拜 招待'), findsOneWidget);
    expect(find.widgetWithText(RowButton, '找人代／交換'), findsOneWidget);

    await dragAcross(tester, 12, 13);
    await dragAcross(tester, 9, 13);
    expect(meisDays(b)!.spans, [UnavailableSpan(_oct(9), _oct(13))], reason: 'already marked: kept, nothing asked');
    expect(find.textContaining('你排了'), findsNothing);

    await tester.tap(await october(tester, 11));
    await settle(tester);
    expect(meisDays(b)!.spans, [UnavailableSpan(_oct(9), _oct(10)), UnavailableSpan(_oct(12), _oct(13))]);
    expect(find.textContaining('你排了'), findsNothing, reason: 'cleared with a tap, nothing asked');
    expect(find.textContaining('你排了'), findsNothing);
  });

  group('services still loading', () {
    Finder january(int day) => find.byWidgetPredicate(
      (w) => w is Semantics && w.properties.button == true && (w.properties.label?.startsWith('2027年1月$day日') ?? false),
    );

    Future<StreamController<List<Roster>>> openJanuary(WidgetTester tester, MemoryBackend b) async {
      final rosters = StreamController<List<Roster>>();
      addTearDown(rosters.close);
      await pumpApp(tester, b, overrides: [savedRostersProvider.overrideWith((ref) => rosters.stream)]);
      await go(tester, '/me/unavailable');
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byIcon(Symbols.chevron_right_rounded));
        await settle(tester);
      }
      expect(find.text('2027年1月'), findsOneWidget);
      return rosters;
    }

    bool marked(WidgetTester tester, int day) => tester.widget<Semantics>(january(day)).properties.selected ?? false;

    testWidgets('a tap before they arrive shows marked, and is kept once they have', (tester) async {
      final b = seededChurch(as: staffMei);
      final rosters = await openJanuary(tester, b);

      await tester.tap(january(12));
      await settle(tester);
      expect(marked(tester, 12), isTrue, reason: 'shown at once');
      expect(meisDays(b), isNull, reason: 'not kept while it might be a day served on');

      rosters.add([...b.rosters['grace']!.values]);
      await settle(tester);
      expect(marked(tester, 12), isTrue);
      expect(meisDays(b), const UnavailableDays().add(Day(2027, 1, 12), Day(2027, 1, 12)));
      expect(find.textContaining('你排了'), findsNothing);
    });

    testWidgets('a day served on asks once they arrive, and is not kept', (tester) async {
      final b = seededChurch(as: staffMei);
      final served = Roster(
        type: 'sunday',
        day: Day(2027, 1, 10),
        duties: const [
          Duty(role: '招待', people: ['李美玉'], uids: {'李美玉': 'mei'}),
        ],
      );
      final rosters = await openJanuary(tester, b);

      await tester.tap(january(10));
      await settle(tester);
      await tester.tap(january(12));
      await settle(tester);
      expect(marked(tester, 10), isTrue);
      expect(find.textContaining('你排了'), findsNothing, reason: 'not known yet');

      rosters.add([...b.rosters['grace']!.values, served]);
      await settle(tester);
      expect(find.text('2027年1月10日你排了\n主日崇拜 招待'), findsOneWidget);
      expect(marked(tester, 10), isFalse);
      expect(meisDays(b), const UnavailableDays().add(Day(2027, 1, 12), Day(2027, 1, 12)), reason: 'only the free day');
    });

    testWidgets('the same day tapped twice before they arrive is not marked, nothing kept', (tester) async {
      final b = seededChurch(as: staffMei);
      final rosters = await openJanuary(tester, b);

      await tester.tap(january(12));
      await settle(tester);
      await tester.tap(january(12));
      await settle(tester);
      expect(marked(tester, 12), isFalse);

      rosters.add([...b.rosters['grace']!.values]);
      await settle(tester);
      expect(meisDays(b), isNull);
    });

    testWidgets('送出 waits for them: the days tapped meanwhile are kept before it sends', (tester) async {
      final b = seededChurch(as: staffMei);
      b.unavailableAsked['grace'] = {'mei': (at: testNow, from: Day(2027, 1, 1), to: Day(2027, 1, 1))};
      final rosters = StreamController<List<Roster>>();
      addTearDown(rosters.close);
      await pumpApp(tester, b, overrides: [savedRostersProvider.overrideWith((ref) => rosters.stream)]);
      await go(tester, '/me/unavailable');
      expect(find.text('2027年1月'), findsOneWidget);

      await tester.tap(january(12));
      await settle(tester);
      await tester.tap(find.text('送出 1月'));
      await settle(tester);
      expect(b.unavailableSent['grace']?['mei'], isNull, reason: 'held while the days are not kept');

      rosters.add([...b.rosters['grace']!.values]);
      await settle(tester);
      expect(meisDays(b), const UnavailableDays().add(Day(2027, 1, 12), Day(2027, 1, 12)));
      await tester.tap(find.text('送出 1月'));
      await settle(tester);
      expect(b.unavailableSent['grace']?['mei'], SentMonths([(from: Day(2027, 1, 1), to: Day(2027, 1, 1))]));
    });

    testWidgets('they cannot be read: the days are kept as if none were served on', (tester) async {
      final b = seededChurch(as: staffMei);
      final rosters = await openJanuary(tester, b);

      await tester.tap(january(12));
      await settle(tester);
      rosters.addError(const CloudException(CloudErrorCode.unavailable));
      await settle(tester);
      expect(meisDays(b), const UnavailableDays().add(Day(2027, 1, 12), Day(2027, 1, 12)));
    });
  });

  testWidgets('the weekdays one does not serve on are dimmed, and still marked with a tap', (tester) async {
    const c = AppColors.light;
    final b = seededChurch(as: staffMei);
    await pumpApp(tester, b);
    await go(tester, '/me/unavailable');

    expect(weekdayColor(tester, '日'), c.label, reason: '李美玉 serves on Sundays');
    expect(weekdayColor(tester, '一'), c.secondaryLabel);
    expect(await dayColor(tester, 4), c.label);
    expect(await dayColor(tester, 5), c.secondaryLabel);
    expect(await dayColor(tester, 5), isNot(c.tertiaryLabel), reason: 'not to be taken for a day gone by');

    await tester.tap(await october(tester, 5));
    await settle(tester);
    expect(meisDays(b), const UnavailableDays().add(_oct(5), _oct(5)));
    expect(await dayColor(tester, 5), c.accent);
  });

  testWidgets('one in no service has none dimmed', (tester) async {
    const c = AppColors.light;
    await pumpApp(tester, seededChurch(as: john));
    await go(tester, '/me/unavailable');

    expect(await dayColor(tester, 4), c.label);
    expect(await dayColor(tester, 5), c.label);
    await top(tester);
    expect(weekdayColor(tester, '日'), c.secondaryLabel, reason: 'the weekdays as they were, none standing out');
  });

  testWidgets('the months go on through next December, so all of next year can be marked', (tester) async {
    await pumpApp(tester, seededChurch(as: staffMei));
    await go(tester, '/me/unavailable');
    for (var i = 0; i < 20; i++) {
      final next = find.ancestor(of: find.byTooltip('下個月'), matching: find.byType(IconButton));
      if (tester.widget<IconButton>(next).onPressed == null) break;
      await tester.tap(next);
      await settle(tester);
    }
    expect(find.text('2027年12月'), findsOneWidget);
  });

  testWidgets('dragged across days, a stretch; its row says 寫原因 till it takes one, and it is removed with 復原', (
    tester,
  ) async {
    final b = seededChurch(as: staffMei);
    await pumpApp(tester, b);
    await go(tester, '/me/unavailable');
    expect(find.text('加一段期間'), findsNothing, reason: 'dragging does it');

    await dragAcross(tester, 20, 23);
    expect(meisDays(b)!.spans, [UnavailableSpan(_oct(20), _oct(23))]);

    await top(tester);
    expect(find.text('寫原因、還可以做的服事'), findsOneWidget, reason: 'on the row, not only in the small words under the list');
    await tester.tap(find.text('寫原因、還可以做的服事'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), '出國');
    await tester.tap(find.text('完成'));
    await settle(tester);
    expect(meisDays(b)!.spans.single.note, '出國');
    expect(find.text('出國'), findsOneWidget);
    expect(find.text('寫原因、還可以做的服事'), findsNothing);

    await tester.tap(find.text('刪除'));
    await settle(tester);
    expect(meisDays(b)!.isEmpty, isTrue);
    expect(findShown('已刪除「10月20日 – 10月23日」'), findsOneWidget);
    await tester.tap(find.text('復原'));
    await settle(tester);
    expect(meisDays(b)!.spans, [UnavailableSpan(_oct(20), _oct(23), note: '出國')]);
  });

  testWidgets('dragged from a day already marked, the days are cleared instead', (tester) async {
    final b = seededChurch(as: staffMei);
    b.unavailable['grace'] = {'mei': const UnavailableDays().add(_oct(19), _oct(24), note: '出國')};
    await pumpApp(tester, b);
    await go(tester, '/me/unavailable');

    await dragAcross(tester, 22, 26);
    expect(meisDays(b)!.spans, [UnavailableSpan(_oct(19), _oct(21), note: '出國')]);
  });

  testWidgets('days tapped while a slow save is on its way stay marked, until the saved ones come back too', (
    tester,
  ) async {
    final b = seededChurch(as: staffMei);
    await pumpApp(tester, b);
    await go(tester, '/me/unavailable');
    b.writeDelay = const Duration(seconds: 1);
    final echo = b.unavailableEchoHeld = Completer<void>();

    await tester.tap(await october(tester, 20));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(await october(tester, 21));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 300));
      expect([shownMarked(tester, 20), shownMarked(tester, 21)], [true, true], reason: 'after ${i * 300} ms');
    }
    expect(meisDays(b)!.spans, [UnavailableSpan(_oct(20), _oct(21))], reason: 'saved one after the other');
    b.unavailableEchoHeld = null;
    echo.complete();
    await settle(tester);
    expect([shownMarked(tester, 20), shownMarked(tester, 21)], [true, true]);
  });

  testWidgets('whoever arranges sees it: last in the picker with its reason, greyed in the table', (tester) async {
    final b = seededChurch(as: editor);
    b.unavailable['grace'] = {'mei': const UnavailableDays().add(_oct(11), _oct(18), note: '出國')};
    // 李美玉 first on 招待's list: put last on a day she cannot.
    b.staffOrders['grace']!['sunday'] = StaffOrder({
      '招待': ['李美玉', '陳志豪'],
    });
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');

    final usher = tester.getSemantics(cell('招待', 11));
    expect(usher.value, '李美玉, 這天不行');

    Finder picker(String name) => find.descendant(of: find.byType(BottomSheet), matching: find.text(name));
    await tester.tap(cell('招待', 18));
    await settle(tester);
    expect(
      tester.getTopLeft(picker('陳志豪')).dy,
      lessThan(tester.getTopLeft(picker('李美玉')).dy),
      reason: 'who can serve first',
    );
    await tester.tap(find.text('取消'));
    await settle(tester);

    await tester.tap(cell('司琴', 11));
    await settle(tester);
    expect(findShownContaining('這天不行：出國'), findsOneWidget);
    await tester.tap(picker('李美玉'));
    await settle(tester);
    expect(
      find.descendant(of: cell('司琴', 11), matching: find.text('李美玉')),
      findsOneWidget,
      reason: 'still to be picked',
    );
    expect(find.text('已更新司琴 · 李美玉這天不行'), findsOneWidget);
  });

  testWidgets("a day's own picker says so too, opened first thing", (tester) async {
    final b = seededChurch(as: editor);
    b.unavailable['grace'] = {'mei': const UnavailableDays().add(_oct(11), _oct(11))};
    await pumpApp(tester, b);
    await go(tester, '/rosters/sunday/2026-10-11');
    await tester.tap(find.text('司琴'));
    await settle(tester);
    expect(findShownContaining('這天不行'), findsOneWidget);
  });

  testWidgets('通知同工填 asks those on the lists about the months picked from a grid by year, once confirmed', (
    tester,
  ) async {
    final b = seededChurch(as: editor);
    final telemetry = RecordingTelemetry();
    await pumpApp(tester, b, overrides: [telemetryProvider.overrideWithValue(telemetry)]);
    await go(tester, '/rosters/plan/sunday');

    await openAskMonths(tester);
    expect(find.text('要問哪幾個月？'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^2027年12月')), findsOneWidget, reason: 'all of next year');
    expect(find.bySemanticsLabel(RegExp('^2028年1月')), findsNothing);
    expect(find.text('2026年'), findsOneWidget);
    expect(find.text('2027年'), findsOneWidget);
    expect(find.text('12月'), findsNWidgets(2), reason: 'each year its own months');
    expect(
      tester.getTopLeft(find.text('2027年')).dy,
      greaterThan(tester.getTopLeft(find.bySemanticsLabel(RegExp('^2026年12月')).last).dy),
      reason: 'next year below this one',
    );
    expect(findShownContaining('通知過'), findsNothing, reason: 'not when it last asked');
    expect(find.bySemanticsLabel('2026年10月, 開始'), findsOneWidget, reason: 'the first month not arranged');
    expect(find.text('通知 10月'), findsOneWidget, reason: 'one month, till an end is picked');
    await tester.tap(find.bySemanticsLabel(RegExp('^2026年12月')).last);
    await settle(tester);
    expect(find.bySemanticsLabel('2026年12月, 結束'), findsOneWidget);
    await tester.tap(find.text('通知 10月到12月'));
    await settle(tester);
    expect(find.text('要通知 2 位同工填 10月到12月不能服事的日子嗎？'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await settle(tester);
    expect(b.unavailableAsked['grace'], isNull, reason: 'nothing until confirmed');

    await openAskMonths(tester);
    await tester.tap(find.bySemanticsLabel(RegExp('^2026年12月')).last);
    await settle(tester);
    await tester.tap(find.bySemanticsLabel(RegExp('^2026年11月')).last);
    await settle(tester);
    expect(find.text('通知 11月'), findsOneWidget, reason: 'with an end picked, a tap starts anew');
    await tester.tap(find.bySemanticsLabel(RegExp('^2027年1月')).last);
    await settle(tester);
    await tester.tap(find.text('通知 11月到1月'));
    await settle(tester);
    await tester.tap(find.text('通知'));
    await settle(tester);
    expect(find.text('已通知 2 位同工'), findsOneWidget);
    final asked = b.unavailableAsked['grace']!;
    expect(asked.keys.toList()..sort(), ['hao', 'mei']);
    expect((asked['mei']!.from, asked['mei']!.to), (Day(2026, 11, 1), Day(2027, 1, 1)));
    expect(telemetry.named('unavailable_ask'), [
      {'people': 2},
    ], reason: 'once confirmed, not the time 取消 was tapped');
  });

  testWidgets('a month whose every day has someone on each duty is 已排好, and the months start after it', (tester) async {
    final b = seededChurch(as: editor);
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    final sundays = [for (var d = _oct(4); d.month == 10; d = d.addDays(7)) d];
    for (final d in sundays) {
      final r = b.rosters['grace']![Roster.idFor('sunday', d)];
      final duties = r?.duties ?? [for (final role in b.services['grace']!.byId('sunday')!.duties) Duty(role: role)];
      b.rosters['grace']![Roster.idFor('sunday', d)] = Roster(
        type: 'sunday',
        day: d,
        duties: [
          for (final x in duties) x.people.isEmpty ? x.copyWith(people: const ['李美玉']) : x,
        ],
        saved: true,
      );
    }
    b.notify();
    await settle(tester);
    await openAskMonths(tester);
    expect(find.bySemanticsLabel('2026年10月, 已排好'), findsOneWidget);
    expect(find.bySemanticsLabel('2026年11月, 開始'), findsOneWidget);
  });

  testWidgets('asked, home says the months until sent; the page opens on the first, with 都可以服事 or 送出', (tester) async {
    final b = seededChurch(as: staffMei);
    final telemetry = RecordingTelemetry();
    b.unavailableAsked['grace'] = {'mei': (at: testNow, from: Day(2026, 12, 1), to: Day(2027, 1, 1))};
    await pumpApp(tester, b, overrides: [telemetryProvider.overrideWithValue(telemetry)]);
    await go(tester, '/home');
    expect(find.text('12月到1月'), findsOneWidget);
    await tester.tap(find.text('填不能服事的日子'));
    await settle(tester);

    expect(find.text('2026年12月'), findsOneWidget, reason: 'the first month asked');
    expect(find.text('請填這兩個月'), findsOneWidget, reason: 'the months asked, above them');
    expect(find.text('填知道的就好，送出後還能改。'), findsOneWidget);
    await tester.tap(find.text('1月'));
    await settle(tester);
    expect(find.text('2027年1月'), findsOneWidget, reason: 'a month asked, a tap away');
    await tester.tap(find.text('12月'));
    await settle(tester);
    expect(find.text('2026年12月'), findsOneWidget);
    expect(find.text('12月都可以服事'), findsOneWidget, reason: 'none of those days marked');
    final dec13 = find.byWidgetPredicate(
      (w) => w is Semantics && (w.properties.label?.startsWith('2026年12月13日') ?? false),
    );
    await tester.tap(dec13);
    await settle(tester);
    expect(find.text('12月都可以服事'), findsNothing);
    await tester.tap(find.text('送出 12月'));
    await settle(tester);
    expect(
      b.unavailableSent['grace']?['mei'],
      SentMonths([(from: Day(2026, 12, 1), to: Day(2026, 12, 1))]),
      reason: 'only the month showing',
    );
    expect(meisDays(b), const UnavailableDays().add(Day(2026, 12, 13), Day(2026, 12, 13)), reason: 'kept first');
    expect(find.text('12月已送出'), findsOneWidget);
    expect(find.text('還有 1月 還沒送'), findsOneWidget, reason: 'the month still to send');
    expect(find.text('請填這兩個月'), findsOneWidget, reason: 'one month is not all');
    expect(find.byIcon(Symbols.check_rounded), findsOneWidget, reason: 'December ticked');
    expect(find.text('送出 12月'), findsNothing);

    await tester.tap(dec13);
    await settle(tester);
    expect(meisDays(b)!.isEmpty, isTrue, reason: 'a month sent is still kept as it changes');
    expect(find.text('12月已送出'), findsOneWidget);

    await go(tester, '/home');
    expect(find.text('還有 1 個月沒送'), findsOneWidget, reason: 'home counts what is left');
    await tester.tap(findShown('填不能服事的日子'));
    await settle(tester);
    expect(find.text('2027年1月'), findsOneWidget, reason: 'opens on the month not sent');
    await tester.tap(find.text('1月都可以服事'));
    await settle(tester);
    expect(
      b.unavailableSent['grace']?['mei'],
      SentMonths([(from: Day(2026, 12, 1), to: Day(2027, 1, 1))]),
      reason: 'the stretches run on',
    );
    expect(find.text('已送出'), findsOneWidget);
    expect(find.text('請填這兩個月'), findsNothing, reason: 'all sent');
    expect(find.textContaining('還沒送'), findsNothing);
    expect(telemetry.named('unavailable_send'), [
      {'free': false},
      {'free': true},
    ]);

    await go(tester, '/home');
    expect(find.text('填不能服事的日子'), findsNothing, reason: 'sent');
  });

  testWidgets('home waits for what was asked of me, then shows it with my days, not after them', (tester) async {
    final b = seededChurch(as: staffMei);
    final asked = StreamController<UnavailableAsked?>();
    addTearDown(asked.close);
    await pumpApp(tester, b, overrides: [unavailableAskedProvider.overrideWith((ref) => asked.stream)]);
    await go(tester, '/home');
    expect(find.text('我接下來的服事'), findsNothing, reason: 'waiting for the server');
    expect(find.text('填不能服事的日子'), findsNothing);

    asked.add(UnavailableAsked(at: testNow, from: Day(2026, 12, 1), to: Day(2026, 12, 1)));
    await settle(tester);
    expect(find.text('我接下來的服事'), findsOneWidget);
    expect(find.text('填不能服事的日子'), findsOneWidget, reason: 'in the same frame as my days');
  });

  testWidgets('home waits for 人數 still to fill in too, then shows it with my days', (tester) async {
    final b = seededChurch(as: staffMei);
    final fills = StreamController<Set<String>>();
    addTearDown(fills.close);
    b.churches['grace'] = b.churches['grace']!.copyWith(attendanceSince: () => Day(2026, 9, 1));
    await pumpApp(tester, b, overrides: [myFillsProvider.overrideWith((ref) => fills.stream)]);
    await go(tester, '/home');
    expect(find.text('我接下來的服事'), findsNothing, reason: 'waiting for what I fill in');
    fills.add(const {});
    await settle(tester);
    expect(find.text('我接下來的服事'), findsOneWidget);
  });

  testWidgets('home shows my days when what was asked of me cannot be read', (tester) async {
    final b = seededChurch(as: staffMei);
    await pumpApp(
      tester,
      b,
      overrides: [unavailableAskedProvider.overrideWith((ref) => Stream.error(Exception('offline')))],
    );
    await go(tester, '/home');
    expect(find.text('我接下來的服事'), findsOneWidget);
    expect(find.text('填不能服事的日子'), findsNothing);
  });

  testWidgets('都可以服事 sends with no days marked, and home stops asking', (tester) async {
    final b = seededChurch(as: staffMei);
    final telemetry = RecordingTelemetry();
    b.unavailableAsked['grace'] = {'mei': (at: testNow, from: Day(2026, 12, 1), to: Day(2026, 12, 1))};
    await pumpApp(tester, b, overrides: [telemetryProvider.overrideWithValue(telemetry)]);
    await go(tester, '/me/unavailable');
    await tester.tap(find.text('12月都可以服事'));
    await settle(tester);
    expect(b.unavailableSent['grace']?['mei'], SentMonths([(from: Day(2026, 12, 1), to: Day(2026, 12, 1))]));
    expect(find.text('已送出'), findsOneWidget);
    expect(telemetry.named('unavailable_send'), [
      {'free': true},
    ]);
    await go(tester, '/home');
    expect(find.text('填不能服事的日子'), findsNothing);
  });

  testWidgets('送出 while a day is being kept, and the keeping fails: nothing is sent', (tester) async {
    final b = seededChurch(as: staffMei);
    b.unavailableAsked['grace'] = {'mei': (at: testNow, from: Day(2026, 12, 1), to: Day(2026, 12, 1))};
    await pumpApp(tester, b);
    await go(tester, '/me/unavailable');
    b.writeDelay = const Duration(seconds: 1);
    b.failNextWrite = const CloudException(CloudErrorCode.unknown);

    await tester.tap(
      find.byWidgetPredicate((w) => w is Semantics && (w.properties.label?.startsWith('2026年12月13日') ?? false)),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('送出 12月'));
    await tester.pump(const Duration(seconds: 3));
    await settle(tester);
    expect(meisDays(b), isNull);
    expect(b.unavailableSent['grace']?['mei'], isNull, reason: 'the days asked for are not those kept');
    expect(find.text('已送出'), findsNothing);
    expect(find.text('12月都可以服事'), findsOneWidget, reason: 'still to send');
  });

  testWidgets('the ask known only after the page opens: it goes to the month asked, unless moved by hand', (
    tester,
  ) async {
    final b = seededChurch(as: staffMei);
    await pumpApp(tester, b);
    await go(tester, '/me/unavailable');
    expect(find.text('2026年10月'), findsOneWidget, reason: 'nothing asked, as far as it knows');

    b.unavailableAsked['grace'] = {'mei': (at: testNow, from: Day(2026, 12, 1), to: Day(2026, 12, 1))};
    b.notify();
    await settle(tester);
    expect(find.text('2026年12月'), findsOneWidget, reason: 'the month asked');

    await tester.tap(find.byTooltip('下個月'));
    await settle(tester);
    b.unavailableAsked['grace'] = {
      'mei': (at: testNow.add(const Duration(hours: 1)), from: Day(2026, 11, 1), to: Day(2026, 11, 1)),
    };
    b.notify();
    await settle(tester);
    expect(find.text('2027年1月'), findsOneWidget, reason: 'left where it was moved to');
  });

  testWidgets('sent through January, asked February to March: home and the page say those, till sent', (tester) async {
    final b = seededChurch(as: staffMei);
    b.unavailableAsked['grace'] = {'mei': (at: testNow, from: Day(2027, 2, 1), to: Day(2027, 3, 1))};
    b.unavailableSent['grace'] = {'mei': SentMonths.through(Day(2027, 1, 1))};
    await pumpApp(tester, b);
    await go(tester, '/home');
    expect(find.text('2月到3月'), findsOneWidget);
    await tester.tap(find.text('填不能服事的日子'));
    await settle(tester);
    expect(find.text('2027年2月'), findsOneWidget, reason: 'the first month not sent');
    expect(find.text('請填這兩個月'), findsOneWidget);
    expect(find.text('已送出'), findsNothing, reason: 'sent only through January');
    await tester.tap(find.text('2月都可以服事'));
    await settle(tester);
    expect(b.unavailableSent['grace']?['mei'], SentMonths.through(Day(2027, 2, 1)));
    expect(find.text('2月已送出'), findsOneWidget);
    expect(find.text('還有 3月 還沒送'), findsOneWidget);
    await tester.tap(find.text('3月'));
    await settle(tester);
    await tester.tap(find.text('3月都可以服事'));
    await settle(tester);
    expect(b.unavailableSent['grace']?['mei'], SentMonths.through(Day(2027, 3, 1)));
    expect(find.text('已送出'), findsOneWidget);
  });

  testWidgets('not asked, nothing to send', (tester) async {
    await pumpApp(tester, seededChurch(as: staffMei));
    await go(tester, '/me/unavailable');
    expect(find.textContaining('送出'), findsNothing);
    expect(find.textContaining('都可以服事'), findsNothing);
    expect(find.textContaining('請填'), findsNothing);
    expect(find.text('2026年10月'), findsOneWidget);
  });

  testWidgets(
    "the months' sheet says, for the months picked, who has not sent them and who has, by name; 再通知 tells only those yet to",
    (tester) async {
      final b = seededChurch(as: editor);
      final telemetry = RecordingTelemetry();
      await pumpApp(tester, b, overrides: [telemetryProvider.overrideWithValue(telemetry)]);
      await go(tester, '/rosters/plan/sunday');
      Future<void> openMonths() async {
        await openAskMonths(tester);
      }

      Future<void> pickTo(String month) async {
        await tester.tap(find.bySemanticsLabel(RegExp('^$month')).last);
        await settle(tester);
      }

      await openMonths();
      expect(find.text('10月・2 位還沒填'), findsOneWidget, reason: 'never asked, nobody has sent');
      await pickTo('2026年12月');
      expect(find.text('10月到12月・2 位還沒填'), findsOneWidget, reason: 'as the months picked change');
      await tester.tap(find.text('10月到12月・2 位還沒填'));
      await settle(tester);
      expect(find.text('10月到12月不能服事的日子'), findsOneWidget);
      expect(find.text('還沒填・2 位'), findsOneWidget);

      b.unavailableSent['grace'] = {'mei': SentMonths.through(Day(2026, 12, 1))};
      b.notify();
      await settle(tester);
      expect(find.text('還沒填・1 位'), findsOneWidget);
      expect(find.text('填好了・1 位'), findsOneWidget);
      expect(
        find.descendant(of: find.widgetWithText(ListSection, '填好了・1 位'), matching: find.text('李美玉')),
        findsOneWidget,
        reason: 'who has filled theirs, by name',
      );
      await tester.tap(find.text('再通知這 1 位'));
      await settle(tester);
      expect(find.text('已通知 1 位同工'), findsOneWidget);
      expect(telemetry.named('unavailable_remind'), [
        {'people': 1},
      ]);
      expect(b.unavailableAsked['grace']!.keys, ['hao'], reason: 'only who is yet to');

      await openMonths();
      await pickTo('2027年2月');
      await tester.tap(find.text('10月到2月・2 位還沒填'));
      await settle(tester);
      expect(
        find.descendant(of: find.widgetWithText(ListSection, '還沒填・2 位'), matching: findShown('只填到 12月')),
        findsOneWidget,
        reason: 'longer than she sent',
      );
      await tester.tap(find.text('再通知這 2 位'));
      await settle(tester);
      final mei = b.unavailableAsked['grace']!['mei']!;
      expect((mei.from, mei.to), (Day(2027, 1, 1), Day(2027, 2, 1)), reason: 'the months she has not sent');
    },
  );

  testWidgets(
    'the sheet says under each name every day of the months asked they cannot serve, this service’s in bold red; '
    'changing them is not sending them',
    (tester) async {
      final b = seededChurch(as: editor);
      b.unavailableSent['grace'] = {'hao': SentMonths.through(Day(2026, 11, 1))};
      b.unavailable['grace'] = {
        // 10/14 is a Wednesday: said, not marked; 12/6 is not a month asked.
        'mei': const UnavailableDays()
            .add(_oct(11), _oct(11), note: '出國')
            .add(_oct(14), _oct(14))
            .add(Day(2026, 11, 22), Day(2026, 11, 22))
            .add(Day(2026, 12, 6), Day(2026, 12, 6)),
      };
      await pumpApp(tester, b);
      await go(tester, '/rosters/plan/sunday');
      await openAskMonths(tester);
      await tester.tap(find.bySemanticsLabel(RegExp('^2026年11月')).last);
      await settle(tester);
      await tester.tap(find.text('10月到11月・1 位還沒填'));
      await settle(tester);
      expect(
        find.descendant(
          of: find.widgetWithText(ListSection, '還沒填・1 位'),
          matching: findShown('10/11（日）、10/14（三）、11/22（日） 不行'),
        ),
        findsOneWidget,
        reason: 'not sent, and still what they have marked',
      );
      expect(findShownContaining('出國'), findsNothing, reason: 'the dates only: the reason is where people are picked');
      expect(strong(tester, '10/11（日）、10/14（三）、11/22（日） 不行'), ['10/11（日）', '11/22（日）'], reason: 'the Sundays');
      expect(
        find.descendant(of: find.widgetWithText(ListSection, '填好了・1 位'), matching: find.text('都可以')),
        findsOneWidget,
      );

      // 李美玉 changes her days on her own page: still not sent.
      b.unavailable['grace']!['mei'] = b.unavailable['grace']!['mei']!.add(Day(2026, 11, 8), Day(2026, 11, 8));
      b.notify();
      await settle(tester);
      expect(find.text('還沒填・1 位'), findsOneWidget);
      expect(findShown('10/11（日）、10/14（三）、11/8（日）、11/22（日） 不行'), findsOneWidget);
      expect(find.text('再通知這 1 位'), findsOneWidget);
    },
  );

  testWidgets('都可以 only for one who marked no day of the months at all: a day of another service is not free', (
    tester,
  ) async {
    final b = seededChurch(as: editor);
    b.unavailableSent['grace'] = {
      'mei': SentMonths.through(Day(2026, 10, 1)),
      'hao': SentMonths.through(Day(2026, 10, 1)),
    };
    // 10/17 is a Saturday, 10/20–10/22 a Tuesday to Thursday: no 主日崇拜.
    b.unavailable['grace'] = {
      'mei': const UnavailableDays().add(_oct(17), _oct(17), note: '青年崇拜').add(_oct(20), _oct(22)),
    };
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await openAskMonths(tester);
    await tester.tap(find.text('10月・都填好了'));
    await settle(tester);
    final filled = find.widgetWithText(ListSection, '填好了・2 位');
    expect(find.descendant(of: filled, matching: findShown('10/17（六）、10/20（二）–10/22（四） 不行')), findsOneWidget);
    expect(strong(tester, '10/17（六）、10/20（二）–10/22（四） 不行'), isEmpty, reason: 'none on a Sunday: grey');
    expect(
      find.descendant(of: filled, matching: find.text('都可以')),
      findsOneWidget,
      reason: '陳志豪 only',
    );
  });

  testWidgets('通知 asks only who has not sent the months picked, counted so; with nobody, it is greyed', (tester) async {
    final b = seededChurch(as: editor);
    b.unavailableSent['grace'] = {
      'mei': SentMonths.through(Day(2026, 11, 1)),
      'hao': SentMonths.through(Day(2026, 10, 1)),
    };
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await openAskMonths(tester);
    expect(find.text('10月・都填好了'), findsOneWidget);
    expect(tester.widget<PrimaryButton>(find.widgetWithText(PrimaryButton, '通知 10月')).onPressed, isNull);
    await tester.tap(find.bySemanticsLabel(RegExp('^2026年12月')).last);
    await settle(tester);
    await tester.tap(find.text('通知 10月到12月'));
    await settle(tester);
    expect(find.text('要通知 2 位同工填 10月到12月不能服事的日子嗎？'), findsOneWidget);
    await tester.tap(find.text('通知'));
    await settle(tester);
    final asked = b.unavailableAsked['grace']!;
    expect((asked['mei']!.from, asked['mei']!.to), (Day(2026, 12, 1), Day(2026, 12, 1)));
    expect((asked['hao']!.from, asked['hao']!.to), (Day(2026, 11, 1), Day(2026, 12, 1)));
  });

  testWidgets('通知同工填 on its way: asked once; the sheet greys it till it is done', (tester) async {
    final b = seededChurch(as: editor);
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    Future<PrimaryButton> askButton() async {
      await openOverview(tester);
      return tester.widget<PrimaryButton>(find.widgetWithText(PrimaryButton, '請同工填不能服事日'));
    }

    expect((await askButton()).onPressed, isNotNull);
    await tester.tap(find.text('請同工填不能服事日'));
    await settle(tester);
    await tester.tap(find.text('通知 10月'));
    await settle(tester);
    b.writeHeld = Completer<void>();
    await tester.tap(find.text('通知'));
    await settle(tester);
    expect((await askButton()).onPressed, isNull, reason: 'one on its way');
    await tester.tap(find.text('完成').last);
    await settle(tester);

    b.writeHeld!.complete();
    b.writeHeld = null;
    await settle(tester);
    expect(find.text('已通知 2 位同工'), findsOneWidget);
    expect((await askButton()).onPressed, isNotNull);
  });

  testWidgets('with nobody on the lists to ask, 不能服事的日子 still opens; 請同工填 is greyed', (tester) async {
    final b = seededChurch(as: editor);
    final people = b.members['grace']!;
    for (final uid in [...people.keys]) {
      if (uid != editor.uid) people[uid] = people[uid]!.copyWith(zones: const []);
    }
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');

    await tester.tap(find.byIcon(Symbols.more_horiz_rounded));
    await settle(tester);
    expect(
      tester.widget<PopupMenuItem<String>>(find.widgetWithText(PopupMenuItem<String>, '不能服事的日子')).enabled,
      isTrue,
    );
    await tester.tap(find.text('不能服事的日子'));
    await settle(tester);
    expect(
      find.descendant(of: find.widgetWithText(ListSection, '還沒填・1 位'), matching: find.text('林同工')),
      findsOneWidget,
      reason: 'who arranges can pick themself',
    );
    expect(tester.widget<PrimaryButton>(find.widgetWithText(PrimaryButton, '請同工填不能服事日')).onPressed, isNull);
    await tester.tap(find.text('請同工填不能服事日'));
    await settle(tester);
    expect(find.text('要問哪幾個月？'), findsNothing, reason: 'greyed: nothing opens');
  });

  testWidgets('⋯ opens 不能服事的日子 first, before what arranging does', (tester) async {
    await pumpApp(tester, seededChurch(as: editor));
    await go(tester, '/rosters/plan/sunday');
    await tester.tap(find.byIcon(Symbols.more_horiz_rounded));
    await settle(tester);
    double at(String text) => tester.getTopLeft(find.text(text)).dy;
    final ys = [at('不能服事的日子'), at('匯入服事表'), at('分享服事表')];
    expect(ys, orderedEquals([...ys]..sort()));
    expect(find.text('請同工填不能服事日'), findsNothing, reason: 'in the sheet now');
  });

  testWidgets(
    '不能服事的日子: everyone who can be picked, by who cannot serve from today on, with the days and why, '
    'who has not sent this month, who is free; no months to pick',
    (tester) async {
      final b = seededChurch(as: editor);
      b.unavailableSent['grace'] = {
        'hao': SentMonths.through(Day(2026, 10, 1)),
        // Sent through a month gone by: not this one.
        'editor': SentMonths.through(Day(2026, 9, 1)),
      };
      b.unavailable['grace'] = {
        // 10/14 to 10/16 has no Sunday: grey. 2028 is past the months
        // arranged: still said. 9/20 is gone by.
        'mei': const UnavailableDays()
            .add(Day(2026, 9, 20), Day(2026, 9, 20))
            .add(_oct(11), _oct(11), note: '出國')
            .add(_oct(14), _oct(16))
            .add(_oct(24), _oct(25), note: '出國')
            .add(Day(2028, 3, 1), Day(2028, 3, 1)),
        'hao': const UnavailableDays().add(Day(2026, 9, 27), Day(2026, 9, 27)),
      };
      await pumpApp(tester, b);
      await go(tester, '/rosters/plan/sunday');
      await openOverview(tester);

      expect(find.text('要問哪幾個月？'), findsNothing);
      expect(
        find.descendant(of: find.byType(BottomSheet), matching: findShownContaining('10月')),
        findsNothing,
        reason: 'no months: from today on',
      );
      final off = find.widgetWithText(ListSection, '有不行的日子・1 位');
      const said = '10/11（日）、10/14（三）–10/16（五）、10/24（六）–10/25（日）、3/1（三） 不行：出國';
      expect(find.descendant(of: off, matching: find.text('李美玉')), findsOneWidget);
      expect(
        find.descendant(of: off, matching: findShown(said)),
        findsOneWidget,
        reason: 'not sent, still said',
      );
      expect(strong(tester, said), ['10/11（日）', '10/24（六）–10/25（日）'], reason: 'the Sundays, the dash too');
      expect(strongColor(tester, said), AppColors.light.destructive);
      String joined(String text) => text.characters.join('\u2060');
      expect(
        spans(tester, said).reversed.take(4).toList().reversed,
        [joined('10/24（六）–10/25（日）'), '、', joined('3/1（三）'), ' ${joined('不行：出國')}'],
        reason: 'lines break between stretches, after 、, never inside one nor inside 不行：出國',
      );
      expect(
        find.descendant(of: find.widgetWithText(ListSection, '還沒填・1 位'), matching: find.text('林同工')),
        findsOneWidget,
        reason: 'sent only a month gone by',
      );
      final free = find.widgetWithText(ListSection, '都可以・1 位');
      expect(
        find.descendant(of: free, matching: find.text('陳志豪')),
        findsOneWidget,
        reason: 'his day is gone by',
      );
      expect(find.descendant(of: free, matching: find.text('都可以')), findsOneWidget);
      Finder inSheet(String name) => find.descendant(of: find.byType(BottomSheet), matching: find.text(name));
      expect(inSheet('John Chen'), findsNothing, reason: 'on no list of 主日崇拜');
      expect(inSheet('王牧師'), findsNothing, reason: 'on the table, on no list');

      await tester.tap(find.text('完成').last);
      await settle(tester);
      expect(find.text('有不行的日子・1 位'), findsNothing);
    },
  );

  testWidgets('sent only months after this one: this month is not filled, so 還沒填 (#122)', (tester) async {
    final b = seededChurch(as: editor);
    b.unavailableSent['grace'] = {
      // Asked December to January, sent; this month (October) never asked.
      'mei': SentMonths([(from: Day(2026, 12, 1), to: Day(2027, 1, 1))]),
      'hao': SentMonths.through(Day(2026, 10, 1)),
      'editor': SentMonths.through(Day(2026, 10, 1)),
    };
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await openOverview(tester);
    expect(find.text('還沒填・1 位'), findsOneWidget);
    expect(
      find.descendant(of: find.widgetWithText(ListSection, '還沒填・1 位'), matching: find.text('李美玉')),
      findsOneWidget,
    );
    expect(find.text('都可以・2 位'), findsOneWidget);
  });

  testWidgets('a section with nobody in it is left out', (tester) async {
    final b = seededChurch(as: editor);
    b.unavailableSent['grace'] = {
      'hao': SentMonths.through(Day(2026, 10, 1)),
      'mei': SentMonths.through(Day(2026, 12, 1)),
      'editor': SentMonths.through(Day(2026, 10, 1)),
    };
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await openOverview(tester);
    expect(find.text('都可以・3 位'), findsOneWidget);
    expect(findShownContaining('有不行的日子'), findsNothing);
    expect(findShownContaining('還沒填'), findsNothing);
  });

  testWidgets('請同工填不能服事日 under it opens the months to ask, and 誰填了 from there as before', (tester) async {
    final b = seededChurch(as: editor);
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await openOverview(tester);
    expect(find.text('還沒填・3 位'), findsOneWidget);
    await tester.tap(find.text('請同工填不能服事日'));
    await settle(tester);
    expect(find.text('還沒填・3 位'), findsNothing, reason: 'the sheet gives way');
    expect(find.text('要問哪幾個月？'), findsOneWidget);
    await tester.tap(find.text('10月・2 位還沒填'));
    await settle(tester);
    expect(find.text('10月不能服事的日子'), findsOneWidget);
  });

  group('替人填', () {
    const kid = PendingMember(
      id: 'kid',
      name: '林小恩',
      zones: [
        Zone(serviceType: 'sunday', duties: ['招待']),
      ],
    );

    Finder inSheet(String text) => find.descendant(of: find.byType(BottomSheet).last, matching: find.text(text));

    /// October [day] in the sheet of someone's days.
    Future<void> tapOctober(WidgetTester tester, int day) async {
      final f = find.byWidgetPredicate(
        (w) => w is Semantics && (w.properties.label?.startsWith('2026年10月$day日') ?? false),
      );
      await tester.ensureVisible(f);
      await tester.tap(f);
      await settle(tester);
    }

    testWidgets("an admin opens anyone's from 不能服事的日子 and marks them there, as written by her", (tester) async {
      final b = seededChurch();
      b.addPending('grace', kid);
      await pumpApp(tester, b);
      await go(tester, '/rosters/plan/sunday');
      await openOverview(tester);
      expect(find.text('沒有帳號・1 位'), findsOneWidget);
      await tester.tap(find.descendant(of: find.widgetWithText(ListSection, '還沒填・3 位'), matching: find.text('李美玉')));
      await settle(tester);

      expect(find.descendant(of: find.byType(SheetBar), matching: find.text('李美玉')), findsOneWidget);
      await tapOctober(tester, 18);
      final mine = meisDays(b)!;
      expect(mine, const UnavailableDays().add(_oct(18), _oct(18)));
      expect((mine.spans.single.by, mine.spans.single.byName), ('pastor', '王牧師'));
      expect(b.unavailableSent['grace']?['mei'], isNull, reason: 'kept for her is not sent');
      await tester.tap(find.text('寫原因、還可以做的服事'));
      await settle(tester);
      await tester.enterText(find.byType(TextField), '出國');
      await tester.tap(find.descendant(of: find.byType(SheetBar).last, matching: find.text('完成')));
      await settle(tester);
      expect(meisDays(b)!.spans.single.note, '出國');

      await tester.tap(find.descendant(of: find.byType(BottomSheet).last, matching: find.byTooltip('返回')));
      await settle(tester);
      final waiting = find.widgetWithText(ListSection, '還沒填・3 位');
      expect(
        find.descendant(of: waiting, matching: find.text('李美玉')),
        findsOneWidget,
        reason: 'back on the overview: kept for her is not hers sent, so 還沒填 still',
      );
      expect(
        find.descendant(of: waiting, matching: findShown('10/18（日） 不行：出國')),
        findsOneWidget,
        reason: 'with her day',
      );
      await tester.tap(inSheet('林小恩'));
      await settle(tester);
      await tapOctober(tester, 25);
      expect(b.unavailable['grace']!['kid']!.spans.single.by, 'pastor');
      await tester.tap(find.text('完成').last);
      await settle(tester);
      expect(find.byType(BottomSheet), findsNothing, reason: '完成 closes both');
    });

    testWidgets("a 負責人 keeps only theirs without an account; then they show 這天不行 like anyone's", (tester) async {
      final b = seededChurch(as: editor);
      b.addPending('grace', kid);
      await pumpApp(tester, b);
      await go(tester, '/rosters/plan/sunday');
      await openOverview(tester);
      await tester.tap(inSheet('李美玉'));
      await settle(tester);
      expect(find.byType(SheetBar), findsOneWidget, reason: 'hers are hers to keep: nothing opens');
      await tester.tap(inSheet('林小恩'));
      await settle(tester);
      await tapOctober(tester, 11);
      expect(b.unavailable['grace']!['kid'], const UnavailableDays().add(_oct(11), _oct(11)));
      await tester.tap(find.descendant(of: find.byType(BottomSheet).last, matching: find.byTooltip('返回')));
      await settle(tester);
      final none = find.widgetWithText(ListSection, '沒有帳號・1 位');
      expect(find.descendant(of: none, matching: findShown('10/11（日） 不行')), findsOneWidget);
    });

    testWidgets(
      'on her own page, a day someone kept for her reads as any: the reason, not who; she changes it as her own',
      (tester) async {
        final b = seededChurch(as: staffMei);
        b.unavailable['grace'] = {
          'mei': UnavailableDays([
            UnavailableSpan(_oct(18), _oct(18), note: '出國', by: 'pastor', byName: '王牧師'),
          ], DateTime(2026, 9, 30)),
        };
        await pumpApp(tester, b);
        await go(tester, '/me');
        await tester.tap(find.text('不能服事的日子'));
        await settle(tester);
        expect(find.text('出國'), findsOneWidget);
        expect(find.textContaining('王牧師填的'), findsNothing, reason: 'who kept it is not said');
        await tester.tap(find.text('出國'));
        await settle(tester);
        await tester.enterText(find.byType(TextField), '回南部');
        await tester.tap(find.text('完成'));
        await settle(tester);
        expect(meisDays(b)!.spans.single.by, isNull, reason: 'changed by her: hers');
        expect(find.text('回南部'), findsOneWidget);
      },
    );

    testWidgets('kept by someone else meanwhile: not written over; theirs show, to change again', (tester) async {
      final b = seededChurch(as: staffMei);
      b.unavailable['grace'] = {'mei': UnavailableDays(const [], DateTime(2026, 9, 30))};
      await pumpApp(tester, b);
      await go(tester, '/me');
      await tester.tap(find.text('不能服事的日子'));
      await settle(tester);
      // The pastor keeps hers, and the page has not heard yet.
      final theirs = UnavailableDays([
        UnavailableSpan(_oct(25), _oct(25), by: 'pastor', byName: '王牧師'),
      ], DateTime(2026, 10, 1));
      b.unavailable['grace']!['mei'] = theirs;
      await tester.tap(await october(tester, 13));
      await settle(tester);
      expect(meisDays(b), theirs, reason: 'not written over');
      expect(find.text('剛有人改過，已經換成最新的'), findsOneWidget);
      b.notify();
      await settle(tester);
      expect(shownMarked(tester, 13), isFalse);
      expect(shownMarked(tester, 25), isTrue);
    });
  });

  testWidgets('who arranges nothing has no 不能服事的日子 on 表格', (tester) async {
    await pumpApp(tester, seededChurch(as: staffMei));
    await go(tester, '/rosters/table/sunday');
    expect(find.byIcon(Symbols.more_horiz_rounded), findsNothing);
    expect(find.text('不能服事的日子'), findsNothing);
  });

  group('the months asked, as wide as the page', () {
    final tabs = find.byType(SegmentedButton<Day>);

    /// What a finger takes hold of to scroll them.
    final strip = find.ancestor(of: tabs, matching: find.byType(SingleChildScrollView));
    Finder month(String name) => find.descendant(of: tabs, matching: find.text(name));

    Future<void> open(WidgetTester tester, {required Day from, required Day to, Day? sent, double width = 390}) async {
      final b = seededChurch(as: staffMei);
      b.unavailableAsked['grace'] = {'mei': (at: testNow, from: from, to: to)};
      if (sent != null) b.unavailableSent['grace'] = {'mei': SentMonths.through(sent)};
      await pumpApp(tester, b);
      tester.view.physicalSize = Size(width * 3, 852 * 3);
      await go(tester, '/me/unavailable');
    }

    /// From the page's margin to the other, as the tabs elsewhere; the page
    /// no wider than its own limit on a tablet.
    void expectFilled(WidgetTester tester, double width) {
      final page = tester.getRect(find.ancestor(of: tabs, matching: find.byType(ListView)));
      expect(tester.getRect(tabs).left, moreOrLessEquals(page.left + Space.m), reason: 'at $width');
      expect(tester.getRect(tabs).right, moreOrLessEquals(page.right - Space.m), reason: 'at $width');
    }

    /// Wholly on the screen, not cut.
    void expectSeen(WidgetTester tester, String name, double width) {
      final label = month(name);
      expect(tester.getRect(label).left, greaterThanOrEqualTo(Space.m), reason: name);
      expect(tester.getRect(label).right, lessThanOrEqualTo(width - Space.m), reason: name);
      final text = tester.renderObject<RenderParagraph>(find.descendant(of: label, matching: find.byType(RichText)));
      expect(text.didExceedMaxLines, isFalse, reason: name);
    }

    for (final width in [320.0, 390.0, 1024.0]) {
      testWidgets('two, at $width', (tester) async {
        await open(tester, from: Day(2026, 12, 1), to: Day(2027, 1, 1), width: width);
        expectFilled(tester, width);
      });

      testWidgets('one, at $width', (tester) async {
        await open(tester, from: Day(2026, 12, 1), to: Day(2026, 12, 1), width: width);
        expectFilled(tester, width);
      });
    }

    testWidgets('too many for the width: 88 each, scrolled', (tester) async {
      await open(tester, from: Day(2026, 10, 1), to: Day(2027, 3, 1));
      expect(tester.getSize(tabs).width, moreOrLessEquals(6 * 88));
      expect(tester.getRect(tabs).left, moreOrLessEquals(Space.m), reason: 'from the margin, at the first');
      await tester.drag(strip, const Offset(-2000, 0));
      await settle(tester);
      expect(tester.getRect(tabs).right, moreOrLessEquals(390 - Space.m));
    });

    testWidgets('scrolled to the one showing', (tester) async {
      await open(tester, from: Day(2026, 11, 1), to: Day(2027, 10, 1), sent: Day(2027, 8, 1));
      expect(tester.getSize(tabs).width, greaterThanOrEqualTo(12 * 88), reason: 'wider with the ticks');
      expect(find.text('2027年9月'), findsOneWidget);
      expectSeen(tester, '9月', 390);

      // Turned by the arrows, the tabs follow.
      await tester.tap(find.byTooltip('下個月'));
      await settle(tester);
      expectSeen(tester, '10月', 390);

      // Dragged by hand, they stay while the month does.
      await tester.drag(strip, const Offset(2000, 0));
      await settle(tester);
      await tester.tap(
        find.byWidgetPredicate((w) => w is Semantics && (w.properties.label?.startsWith('2027年10月15日') ?? false)),
      );
      await settle(tester);
      expect(tester.getRect(tabs).left, moreOrLessEquals(Space.m));

      await tester.tap(find.byTooltip('上個月'));
      await settle(tester);
      expectSeen(tester, '9月', 390);
    });

    testWidgets('a later month sent first: still seen, the parts wider for its tick', (tester) async {
      await open(tester, from: Day(2027, 1, 1), to: Day(2027, 12, 1));
      for (var i = 0; i < 11; i++) {
        await tester.tap(find.byTooltip('下個月'));
        await settle(tester);
      }
      expectSeen(tester, '12月', 390);
      await tester.tap(find.text('12月都可以服事'));
      await settle(tester);
      expect(find.descendant(of: tabs, matching: find.byIcon(Symbols.check_rounded)), findsOneWidget);
      expectSeen(tester, '12月', 390);
    });

    testWidgets('a part wider than the window: opened without an error', (tester) async {
      final b = seededChurch(as: staffMei);
      b.unavailableAsked['grace'] = {'mei': (at: testNow, from: Day(2026, 10, 1), to: Day(2026, 12, 1))};
      await pumpApp(tester, b, textScale: 3);
      // Narrower than any phone, and tall, so nothing else runs out of room.
      tester.view.physicalSize = const Size(170 * 3, 3000 * 3);
      // Some of the page's rows do run out at this width: only what the
      // scrolling throws is of interest.
      final thrown = <Object>[];
      final report = FlutterError.onError;
      FlutterError.onError = (details) => thrown.add(details.exception);
      await go(tester, '/me/unavailable');
      FlutterError.onError = report;
      expect(tester.getSize(strip).width, lessThan(tester.getSize(tabs).width / 3), reason: 'a part does not fit');
      expect(thrown.whereType<ArgumentError>(), isEmpty);
    });

    testWidgets('text three times as large on a narrow phone: none cut', (tester) async {
      final b = seededChurch(as: staffMei);
      b.unavailableAsked['grace'] = {'mei': (at: testNow, from: Day(2026, 10, 1), to: Day(2026, 12, 1))};
      await pumpApp(tester, b, textScale: 3);
      tester.view.physicalSize = const Size(320 * 3, 852 * 3);
      await go(tester, '/me/unavailable');
      expectSeen(tester, '10月', 320);
      await tester.drag(strip, const Offset(-2000, 0));
      await settle(tester);
      expectSeen(tester, '12月', 320);
      expect(tester.takeException(), isNull);
    });
  });
}

/// 安排服事's ⋯ → 不能服事的日子.
Future<void> openOverview(WidgetTester tester) async {
  await tester.tap(find.byIcon(Symbols.more_horiz_rounded));
  await settle(tester);
  await tester.tap(find.text('不能服事的日子'));
  await settle(tester);
}

/// 安排服事's ⋯ → 不能服事的日子 → 請同工填不能服事日: the months to ask.
Future<void> openAskMonths(WidgetTester tester) async {
  await openOverview(tester);
  await tester.tap(find.text('請同工填不能服事日'));
  await settle(tester);
}

/// The color of the bold parts of the rich text shown as [whole].
Color? strongColor(WidgetTester tester, String whole) => {
  for (final span in _children(tester, whole))
    if (span is TextSpan && span.style?.fontWeight == FontWeight.w600) span.style?.color,
}.single;

/// The parts of the rich text shown as [whole] set in bold.
List<String> strong(WidgetTester tester, String whole) => [
  for (final span in _children(tester, whole))
    if (span is TextSpan && span.style?.fontWeight == FontWeight.w600) span.text!.replaceAll('\u2060', ''),
];

/// The parts of the rich text shown as [whole], as set, joiners and all.
List<String> spans(WidgetTester tester, String whole) => [
  for (final span in _children(tester, whole))
    if (span is TextSpan) span.text!,
];

/// The rich text shown as [whole], however its lines may be joined.
List<InlineSpan> _children(WidgetTester tester, String whole) {
  final text = tester.widget<Text>(
    find.byWidgetPredicate((w) => w is Text && w.textSpan?.toPlainText().replaceAll('\u2060', '') == whole),
  );
  return (text.textSpan! as TextSpan).children!;
}
