import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:martha/core/design/tokens.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/features/calendar/calendar_screen.dart';
import 'package:martha/features/calendar/month_grid.dart';

import '../support/calendar.dart';
import '../support/harness.dart';
import '../support/seed.dart';

/// 顯示與篩選: the dot at the start of a row is its color and its tick;
/// whoever may change the color has a palette at the end (2026-12-13, #141f).
MemoryBackend church({Member as = staffMei, List<Member> extra = const []}) {
  final b = seededChurch(as: as, extra: extra);
  b.services['grace'] = ServiceSettings(
    services: [
      sundayService.copyWith(color: 1),
      youthService.copyWith(color: 2),
    ],
    ids: const ['sunday', 'youth'],
  );
  b.ministries['grace'] = const MinistrySettings(
    ministries: [Ministry(id: 'worship', name: '敬拜團', color: 0)],
    ids: ['worship'],
  );
  b.connectCalendar('grace', calendarName: '教會行事曆');
  b.calendarEvents['grace'] = [
    CalendarEvent(
      id: 'practice',
      title: '敬拜團練習',
      start: DateTime(2026, 10, 17, 19),
      end: DateTime(2026, 10, 17, 21),
      group: 'ministry:worship',
    ),
    CalendarEvent(
      id: 'prayer',
      title: '全教會禱告',
      start: DateTime(2026, 10, 18, 19),
      end: DateTime(2026, 10, 18, 20),
    ),
  ];
  return b;
}

Finder inRow(String name, Finder what) => find.descendant(
  of: find.byElementPredicate(
    (e) => e == find.ancestor(of: find.text(name).last, matching: find.byType(Row)).evaluate().first,
  ),
  matching: what,
);

Finder paletteIn(String name) => inRow(name, find.byIcon(Symbols.palette_rounded));

Finder tickIn(String name) => inRow(name, find.byType(CalendarFilterTick));

Future<void> openCalendar(WidgetTester tester) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/calendar');
  await settle(tester);
}

Future<void> openMenu(WidgetTester tester, MemoryBackend b) async {
  await pumpApp(tester, b);
  await openCalendar(tester);
  await openCalendarMenu(tester);
}

void narrow(WidgetTester tester) {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets(
    'a plain 同工 has no palette on any row; the dot is at the start, 24 wide, 12 before the name',
    (tester) async {
      await openMenu(tester, church());
      expect(find.byIcon(Symbols.palette_rounded), findsNothing);
      expect(tester.widget<CalendarFilterTick>(tickIn('敬拜團')).index, 0);
      final dot = tester.getRect(tickIn('敬拜團'));
      final name = tester.getRect(find.text('敬拜團').last);
      expect(name.left - dot.right, 12, reason: 'dot to name');
      expect(dot.size, const Size(24, 24));
    },
  );

  testWidgets("a 事工's 負責人 has a palette on that 事工 only", (tester) async {
    final lead = staffHao.withIdentities(const [MinistryLead('worship')]);
    await openMenu(tester, church(as: lead, extra: [lead]));
    expect(find.byIcon(Symbols.palette_rounded), findsOneWidget);
    expect(paletteIn('敬拜團'), findsOneWidget);
  });

  testWidgets("a service's 負責人 has a palette on that service only", (
    tester,
  ) async {
    await openMenu(tester, church(as: editor, extra: [editor]));
    expect(find.byIcon(Symbols.palette_rounded), findsOneWidget);
    expect(paletteIn('主日崇拜'), findsOneWidget);
  });

  testWidgets('an admin has one on every 聚會 and 事工, in one line at 390 wide', (
    tester,
  ) async {
    narrow(tester);
    await openMenu(tester, church(as: pastor));
    expect(find.byIcon(Symbols.palette_rounded), findsNWidgets(3));
    final xs = {
      for (final n in ['主日崇拜', '青年崇拜', '敬拜團']) tester.getCenter(paletteIn(n)).dx,
    };
    expect(xs, hasLength(1), reason: 'one line');
    final button = find.ancestor(of: paletteIn('敬拜團'), matching: find.byType(IconButton)).first;
    expect(tester.getSize(button), const Size(44, 44));
  });

  testWidgets(
    'a row is 52 high; a three-character name is not cut at 390 wide',
    (tester) async {
      narrow(tester);
      await openMenu(tester, church(as: pastor));
      expect(tester.takeException(), isNull);
      final row = find.ancestor(
        of: find.text('敬拜團').last,
        matching: find.byType(ConstrainedBox),
      );
      expect(tester.getSize(row.first).height, greaterThanOrEqualTo(52));
      final paragraph = tester.renderObject<RenderParagraph>(
        find.text('敬拜團').last,
      );
      expect(paragraph.didExceedMaxLines, isFalse);
      expect(
        tester.getSize(find.text('敬拜團').last).width,
        greaterThanOrEqualTo(3 * 14),
        reason: 'whole',
      );
    },
  );

  testWidgets(
    'the palette opens the ten colors; a tap recolors the calendar at once, 復原 gives it back',
    (tester) async {
      final lead = staffHao.withIdentities(const [MinistryLead('worship')]);
      final b = church(as: lead, extra: [lead]);
      await pumpApp(tester, b);
      await openCalendar(tester);
      // The event's bar on the month grid, in its group's color.
      List<Color> strip() => [
        for (final box in tester.widgetList<Container>(
          find.descendant(
            of: find.byType(MonthGrid),
            matching: find.byType(Container),
          ),
        ))
          if (box.decoration case BoxDecoration(:final color?)) color,
      ];
      Color bg(int i) => EventColors.of(tester.element(find.byType(MonthGrid)), i).bg;
      expect(strip(), contains(bg(0)), reason: '敬拜團 starts red');
      await openCalendarMenu(tester);
      await tester.tap(paletteIn('敬拜團'));
      await settle(tester);
      await tester.tap(find.bySemanticsLabel('綠'));
      await settle(tester);
      expect(b.ministries['grace']!.ministries.single.color, 3);
      expect(strip(), contains(bg(3)), reason: 'the calendar is green now');
      expect(find.text('敬拜團改成綠'), findsOneWidget);
      await tester.tap(find.text('復原'));
      await settle(tester);
      expect(b.ministries['grace']!.ministries.single.color, 0);
      expect(strip(), contains(bg(0)));
    },
  );

  testWidgets('an admin recolors a 聚會 from the menu; its dot follows', (
    tester,
  ) async {
    final b = church(as: pastor);
    await openMenu(tester, b);
    await tester.tap(paletteIn('青年崇拜'));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('藍'));
    await settle(tester);
    expect(b.services['grace']!.services.last.color, 4);
    await openCalendarMenu(tester);
    expect(tester.widget<CalendarFilterTick>(tickIn('青年崇拜')).index, 4);
  });

  testWidgets('全部 shows every row ticked; a tap unticks that one and the rest stay', (
    tester,
  ) async {
    await openMenu(tester, church(as: pastor));
    for (final n in ['全部', '主日崇拜', '青年崇拜', '敬拜團']) {
      expect(tester.widget<CalendarFilterTick>(tickIn(n)).on, isTrue, reason: n);
    }
    expect(tester.widget<CalendarFilterTick>(tickIn('跟我有關的')).on, isFalse);
    await tester.tap(find.text('敬拜團').last);
    await tester.pump();
    expect(tester.widget<CalendarFilterTick>(tickIn('敬拜團')).on, isFalse);
    expect(tester.widget<CalendarFilterTick>(tickIn('全部')).on, isFalse);
    expect(tester.widget<CalendarFilterTick>(tickIn('主日崇拜')).on, isTrue);
    expect(tester.widget<CalendarFilterTick>(tickIn('青年崇拜')).on, isTrue);
    expect(await calendarFiltersShown(tester), ['主日崇拜', '青年崇拜']);
    // Only that row is hidden: the church's own events stay.
    expect(find.text('敬拜團練習'), findsNothing);
    expect(find.text('全教會禱告'), findsWidgets);
    // Ticked again, it is 全部 again.
    await openCalendarMenu(tester);
    await tester.tap(find.text('敬拜團').last);
    await settle(tester);
    expect(await calendarFiltersShown(tester), ['全部']);
    expect(find.text('敬拜團練習'), findsWidgets);
  });

  testWidgets("a whole church's 牧者 has a palette on every 聚會, none on a 事工", (
    tester,
  ) async {
    const lin = Member(uid: 'lin', name: '林牧師', identities: [PastorIdentity(null)], groups: {Group.pastors});
    await openMenu(tester, church(as: lin, extra: [lin]));
    expect(paletteIn('主日崇拜'), findsOneWidget);
    expect(paletteIn('青年崇拜'), findsOneWidget);
    expect(paletteIn('敬拜團'), findsNothing);
  });

  testWidgets('「含 N 個小組」 has a 44-high target that opens them; the rest of the row still ticks', (
    tester,
  ) async {
    final b = church(as: pastor);
    b.smallGroups['grace'] = {'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'youth')};
    await openMenu(tester, b);
    final line = find.ancestor(of: find.text('含 1 個小組'), matching: find.byType(InkWell)).first;
    expect(tester.getSize(line).height, greaterThanOrEqualTo(44));
    await tester.tap(line);
    await tester.pump();
    expect(find.text('喜樂小組'), findsOneWidget, reason: 'opened');
    expect(tester.widget<CalendarFilterTick>(tickIn('青年崇拜')).on, isTrue, reason: 'not toggled');
    await tester.tap(find.text('青年崇拜').last);
    await tester.pump();
    expect(tester.widget<CalendarFilterTick>(tickIn('青年崇拜')).on, isFalse);
  });
}
