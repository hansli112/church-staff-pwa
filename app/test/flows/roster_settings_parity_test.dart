import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/core/design/tokens.dart';

import '../support/harness.dart';
import '../support/seed.dart';

Future<void> go(WidgetTester tester, String route) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(route);
  await settle(tester);
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(findShown(text).last);
  await settle(tester);
}

TextSpan shownName(WidgetTester tester, String name) {
  final text = tester.widget<RichText>(
    find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText().replaceAll('\u2060', '').contains(name)),
  );
  TextSpan? found;
  text.text.visitChildren((span) {
    if (span is TextSpan && span.text?.replaceAll('\u2060', '') == name) found = span;
    return true;
  });
  return found!;
}

/// [name], arranged this once on [duty], swiped in its picker: 之後都不排.
Future<void> swipeGuest(WidgetTester tester, String name, {String duty = '司琴'}) async {
  await tapText(tester, duty);
  final row = find.byKey(ValueKey('guest/$name'));
  await tester.ensureVisible(row);
  // Near its top: with large text the row runs past the screen.
  final rect = tester.getRect(row);
  await tester.dragFrom(Offset(rect.center.dx, rect.top + 20), const Offset(-600, 0));
  await settle(tester);
}

void main() {
  testWidgets('a guest future-removal menu opens a cancellable preview before changing any day', (tester) async {
    final b = seededChurch(as: editor);
    final first = savedDay(b, 4).copyWith(
      duties: const [
        Duty(role: '司琴', people: ['外請老師']),
      ],
    );
    final next = savedDay(b, 11).copyWith(
      duties: const [
        Duty(role: '司琴', people: ['外請老師']),
      ],
    );
    b.rosters['grace']![first.id] = first;
    b.rosters['grace']![next.id] = next;
    await pumpApp(tester, b);
    await go(tester, '/rosters/sunday/2026-10-04');
    await swipeGuest(tester, '外請老師');

    expect(find.text('之後的服事表都不排「外請老師」'), findsOneWidget);
    expect(find.textContaining('10月11日'), findsOneWidget);
    expect(savedDay(b, 4), first);
    expect(savedDay(b, 11), next);
    await tapText(tester, '取消');
    expect(savedDay(b, 4), first);

    await swipeGuest(tester, '外請老師');
    await tapText(tester, '套用變更');
    expect(savedDay(b, 4).duties.single.people, isEmpty);
    expect(savedDay(b, 11).duties.single.people, isEmpty);
    await tapText(tester, '復原');
    expect(savedDay(b, 4), first);
    expect(savedDay(b, 11), next);
  });

  testWidgets('an admin edits an existing common-event color without altering assignments', (tester) async {
    final b = seededChurch();
    final arranged = savedDay(b, 4);
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday/events');
    await tapText(tester, '聖餐');
    expect(find.text('顏色'), findsNothing, reason: 'its colors are on the menu, no row to open them');
    await tester.tap(find.bySemanticsLabel('藍'));
    await settle(tester);

    expect(find.text('移除'), findsNothing, reason: 'the menu shuts once picked');
    expect(b.services['grace']!.byId('sunday')!.events.single.color, 4);
    expect(savedDay(b, 4), arranged);
    await tapText(tester, '復原');
    expect(b.services['grace']!.byId('sunday')!.events.single.color, 0);
  });

  testWidgets('services are put in order by dragging', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/me/groups');
    expect(find.byTooltip('下移'), findsNothing);
    await dragRow(tester, '主日崇拜', 1);

    expect(b.services['grace']!.services.map((s) => s.id), ['youth', 'sunday']);
    expect(find.text('主日崇拜'), findsOneWidget);
    await dragRow(tester, '主日崇拜', -1);
    expect(b.services['grace']!.services.map((s) => s.id), ['sunday', 'youth']);
  });

  testWidgets('duties and common events are put in order by dragging, without reordering existing tags', (
    tester,
  ) async {
    final b = seededChurch();
    b.setServices('grace', [
      sundayService.copyWith(
        events: const [
          EventTag(name: '聖餐', color: 0),
          EventTag(name: '浸禮', color: 4),
        ],
      ),
      youthService,
    ]);
    final arranged = savedDay(b, 4);
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday/duties');
    await dragRow(tester, '司會', 2);
    expect(b.services['grace']!.byId('sunday')!.duties, ['司琴', '招待', '司會']);

    await go(tester, '/me/groups/service/sunday/events');
    await dragRow(tester, '浸禮', -1);
    expect(b.services['grace']!.byId('sunday')!.events.map((e) => e.name), ['浸禮', '聖餐']);
    expect(savedDay(b, 4), arranged);
  });

  testWidgets('renaming a duty offers a separate future preview, applies only on request and undoes the bulk change', (
    tester,
  ) async {
    final b = seededChurch();
    final historic = savedDay(b, 4).copyWith(day: Day(2026, 9, 27));
    b.rosters['grace']![historic.id] = historic;
    final arranged = savedDay(b, 4);
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday/duties');
    await tapText(tester, '司琴');
    await tapText(tester, '服事項目名稱');
    await tester.enterText(find.byType(TextField), '鋼琴');
    await tapText(tester, '儲存');

    expect(find.text('同步「司琴」為「鋼琴」'), findsOneWidget);
    expect(b.services['grace']!.byId('sunday')!.duties, ['司會', '鋼琴', '招待']);
    expect(savedDay(b, 4), arranged, reason: 'renaming settings never silently rewrites assignments');
    await tapText(tester, '套用變更');
    expect(savedDay(b, 4).duties[1].role, '鋼琴');
    expect(savedDay(b, 4).duties[1].uids, {'李美玉': 'mei'});
    expect(b.rosters['grace']![historic.id], historic);
    await tapText(tester, '復原');
    expect(savedDay(b, 4), arranged);
    expect(
      b.services['grace']!.byId('sunday')!.duties,
      contains('鋼琴'),
      reason: 'the explicit bulk change has its own undo',
    );
  });

  testWidgets('cancelled future synchronization can be previewed again from the renamed option', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday/duties');
    await tapText(tester, '司琴');
    await tapText(tester, '服事項目名稱');
    await tester.enterText(find.byType(TextField), '鋼琴');
    await tapText(tester, '儲存');
    await tapText(tester, '取消');
    expect(savedDay(b, 4).duties[1].role, '司琴');

    expect(find.text('鋼琴'), findsWidgets, reason: 'its page, by its new name');
    // Past the 負責人 above, clear of the tab bar and the toast.
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -400));
    await settle(tester);
    await tapText(tester, '同步未來服事表');
    await tapText(tester, '司琴');
    expect(find.text('同步「司琴」為「鋼琴」'), findsOneWidget);
    await tapText(tester, '套用變更');
    expect(savedDay(b, 4).duties[1].role, '鋼琴');
  });

  testWidgets('common-event renaming no longer silently rewrites arranged days', (tester) async {
    final b = seededChurch();
    final arranged = savedDay(b, 4);
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday/events');
    await tapText(tester, '聖餐');
    expect(find.text('重新命名'), findsNothing, reason: 'its name, atop the menu, is tapped instead');
    await tester.tap(find.bySemanticsLabel(RegExp('^聖餐')).last);
    await settle(tester);
    await tester.enterText(find.byType(TextField), '聖餐主日');
    await tapText(tester, '儲存');

    expect(find.text('同步「聖餐」為「聖餐主日」'), findsOneWidget);
    expect(savedDay(b, 4), arranged);
    await tapText(tester, '取消');
    expect(b.services['grace']!.byId('sunday')!.events.single.name, '聖餐主日');
    expect(savedDay(b, 4), arranged);
    await tapText(tester, '復原');
    expect(b.services['grace']!.byId('sunday')!.events.single.name, '聖餐');
    expect(savedDay(b, 4), arranged);
  });

  testWidgets("a service's 負責人 reads its settings, and changes none of them but its duties (#94, #181)", (
    tester,
  ) async {
    await pumpApp(tester, seededChurch(as: editor));
    await go(tester, '/me/groups/service/sunday');
    expect(find.text('聚會名稱'), findsOneWidget);
    expect(find.text('啟用'), findsNothing);
    await tapText(tester, '聚會名稱');
    expect(find.byType(TextField), findsNothing);
    // Its duties they do change (#181, groups_test).
    await go(tester, '/me/groups/service/sunday/events');
    expect(find.text('聖餐'), findsOneWidget);
    expect(find.text('新增特別活動'), findsNothing);
  });

  testWidgets('swiping a duty or a common event away says 刪除 on the red', (tester) async {
    await pumpApp(tester, seededChurch());
    for (final (row, part) in [('司琴', 'duties'), ('聖餐', 'events')]) {
      await go(tester, '/me/groups/service/sunday/$part');
      final swipe = await tester.startGesture(tester.getCenter(find.text(row).last));
      await swipe.moveBy(const Offset(-40, 0));
      await swipe.moveBy(const Offset(-80, 0));
      await tester.pump();
      final swiped = find.ancestor(of: find.text(row).last, matching: find.byType(SwipeAction));
      expect(
        find.descendant(of: swiped, matching: find.text('刪除')),
        findsOneWidget,
        reason: row,
      );
      // The whole word on one line, not 刪 with 除 cut off below it.
      final word = tester.renderObject<RenderParagraph>(find.descendant(of: swiped, matching: find.text('刪除')));
      expect(word.didExceedMaxLines, isFalse, reason: row);
      await swipe.cancel();
      await settle(tester);
    }
  });

  testWidgets('a refused swipe removal leaves the configured option visible and reports failure', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday/duties');
    b.failNextWrite = const CloudException(CloudErrorCode.unavailable, reason: CloudReason.offlineReadOnly);
    await tester.drag(find.text('司琴'), const Offset(-500, 0));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, '刪除'));
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('司琴'), findsOneWidget);
    expect(find.text('離線中，連線後才能儲存'), findsOneWidget);
    expect(find.text('復原'), findsNothing);
    expect(b.services['grace']!.byId('sunday')!.duties, contains('司琴'));
  });

  testWidgets('deleting configured duty and common-event options keeps existing assignments', (tester) async {
    final b = seededChurch();
    final arranged = savedDay(b, 4);
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday/duties');
    await tapText(tester, '司琴');
    await tapText(tester, '刪除');
    // The days ahead keep it: the switch off.
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.byType(Switch)));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, '刪除'));
    await settle(tester);
    expect(b.services['grace']!.byId('sunday')!.duties, isNot(contains('司琴')));
    expect(savedDay(b, 4), arranged);
    expect(b.members['grace']!['mei']!.serves('sunday', '司琴'), isTrue);
    await tapText(tester, '復原');
    expect(b.services['grace']!.byId('sunday')!.duties, contains('司琴'));

    await go(tester, '/me/groups/service/sunday/events');
    await tapText(tester, '聖餐');
    await tapText(tester, '移除');
    expect(b.services['grace']!.byId('sunday')!.events, isEmpty);
    expect(savedDay(b, 4), arranged);
    await tapText(tester, '復原');
    expect(b.services['grace']!.byId('sunday')!.events, const [EventTag(name: '聖餐', color: 0)]);
  });

  testWidgets('a rejected settings undo is reported rather than silently ignored', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday/duties');
    await tapText(tester, '司琴');
    await tapText(tester, '刪除');
    await tester.tap(find.widgetWithText(FilledButton, '刪除'));
    await settle(tester);
    b.failNextWrite = const CloudException(CloudErrorCode.unavailable);
    await tapText(tester, '復原');

    expect(find.text('復原失敗，請再試一次'), findsOneWidget);
    expect(b.services['grace']!.byId('sunday')!.duties, isNot(contains('司琴')));
    expect(tester.takeException(), isNull);
  });

  testWidgets('changing people and explicit staff order in one picker keeps both choices', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/sunday/2026-10-04');
    await tapText(tester, '招待');
    await tester.enterText(find.byType(TextField), '新外請');
    await settle(tester);
    await tapText(tester, '臨時排「新外請」');
    // Searching, nothing drags: the order is the whole list's.
    expect(find.byIcon(Symbols.drag_handle_rounded), findsNothing);
    await tester.enterText(find.byType(TextField), '');
    await settle(tester);
    final handle = find.byIcon(Symbols.drag_handle_rounded).first;
    // Well past the next row, however tall rows are.
    final row = tester.getSize(find.ancestor(of: handle, matching: find.byType(ListRow)).first).height;
    final gesture = await tester.startGesture(tester.getCenter(handle));
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.moveBy(Offset(0, row * 3));
    await tester.pump(const Duration(milliseconds: 500));
    await gesture.up();
    await settle(tester);
    await tapText(tester, '完成');

    expect(peopleOn(b, 4, '招待'), containsAll(['李美玉', '陳志豪', '新外請']));
    expect(peopleOn(b, 4, '招待').take(2), ['李美玉', '陳志豪']);
    expect(find.textContaining('資料已被其他同工修改'), findsNothing);
  });

  testWidgets('future guest preview remains scrollable and cancellable with large text in dark mode', (tester) async {
    const name = '姓名很長的外請老師姓名很長的外請老師姓名很長的外請老師姓名很長的外請老師';
    final b = seededChurch(as: editor);
    final before = savedDay(b, 4).copyWith(
      duties: const [
        Duty(role: '司琴', people: [name]),
      ],
    );
    b.rosters['grace']![before.id] = before;
    await pumpApp(tester, b, textScale: 3, brightness: Brightness.dark);
    await go(tester, '/rosters/sunday/2026-10-04');
    await swipeGuest(tester, name, duty: '司琴');

    expect(tester.takeException(), isNull);
    expect(findShown('取消'), findsOneWidget);
    expect(find.text('套用變更'), findsOneWidget);
    await tapText(tester, '取消');
    expect(savedDay(b, 4), before);
  });

  testWidgets('show more adds the next thirteen weeks of drafts in the roster tab', (tester) async {
    final b = seededChurch(as: editor);
    await pumpApp(tester, b);
    await go(tester, '/rosters');
    await tester.scrollUntilVisible(find.text('顯示更多'), 500);
    await tapText(tester, '顯示更多');

    expect(findDay('1月3日'), findsWidgets);
    expect(b.rosters['grace']!.length, 2, reason: 'extending the view never persists drafts');
    await tester.scrollUntilVisible(find.text('顯示更多'), 500);
    expect(findDay('3月28日'), findsWidgets);
  });

  testWidgets('arranged guest suggestions are reused without guessing a same-name member uid', (tester) async {
    final b = seededChurch();
    final prior = savedDay(b, 4).copyWith(
      duties: const [
        Duty(role: '司琴', people: ['John Chen']),
      ],
    );
    b.rosters['grace']![prior.id] = prior;
    await pumpApp(tester, b);
    await go(tester, '/rosters/sunday/2026-10-11');
    await tapText(tester, '司琴');
    expect(find.text('臨時排過的人'), findsOneWidget);
    await tapText(tester, 'John Chen');

    final duty = savedDay(b, 11).duties.firstWhere((d) => d.role == '司琴');
    expect(duty.people, ['John Chen']);
    expect(duty.uids, isEmpty);
  });

  testWidgets('readonly service names highlight my bound uid, never a same-text guest', (tester) async {
    final b = seededChurch(as: john);
    final roster = savedDay(b, 4).copyWith(
      duties: const [
        Duty(role: '講道', people: ['John Chen']),
        Duty(role: '招待', people: ['不同顯示姓名'], uids: {'不同顯示姓名': 'john'}),
      ],
    );
    b.rosters['grace']![roster.id] = roster;
    await pumpApp(tester, b);
    await go(tester, '/rosters/sunday/2026-10-04');

    expect(shownName(tester, 'John Chen').style?.fontWeight, isNot(FontWeight.w700));
    expect(shownName(tester, '不同顯示姓名').style?.fontWeight, FontWeight.w700);
    expect(
      shownName(tester, '不同顯示姓名').style?.color,
      AppColors.light.accent,
      reason: 'bold and in the accent, as in 表格',
    );
    expect(shownName(tester, 'John Chen').style?.color, isNull);
  });

  testWidgets('readonly event names also highlight only the assigned uid, not a same-text guest', (tester) async {
    final b = seededChurch(as: john);
    final roster = Roster(
      type: '',
      day: Day(2026, 10, 4),
      duties: const [
        Duty(role: '講道', people: ['John Chen']),
        Duty(role: '招待', people: ['不同顯示姓名'], uids: {'不同顯示姓名': 'john'}),
      ],
      forEvent: RosterEvent(eventId: 'identity-event', title: '身分測試活動', lastDay: Day(2026, 10, 4)),
    );
    b.rosters['grace']![roster.id] = roster;
    await pumpApp(tester, b);
    await go(tester, '/rosters/event/identity-event');

    expect(shownName(tester, 'John Chen').style?.fontWeight, isNot(FontWeight.w700));
    expect(shownName(tester, '不同顯示姓名').style?.fontWeight, FontWeight.w700);
    expect(
      shownName(tester, '不同顯示姓名').style?.color,
      AppColors.light.accent,
      reason: 'bold and in the accent, as in 表格',
    );
    expect(shownName(tester, 'John Chen').style?.color, isNull);
  });

  for (final dark in [false, true]) {
    testWidgets(
      'on a 390 wide phone${dark ? ' in dark mode' : ''}, five Sundays of three-character names, mine in bold, none is cut',
      (tester) async {
        final accent = (dark ? AppColors.dark : AppColors.light).accent;
        final b = seededChurch(as: john, extra: const [johnOnSunday]);
        const names = ['王小明', '李美玉', '陳大文', '張志豪', '林怡君'];
        for (final (i, date) in [4, 11, 18, 25].indexed) {
          b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, date))] = Roster(
            type: 'sunday',
            day: Day(2026, 10, date),
            duties: [
              Duty(role: '講道', people: [names[i], names[(i + 1) % 5], names[(i + 2) % 5]]),
              Duty(role: '招待', people: [names[(i + 3) % 5], '張約翰'], uids: {'張約翰': 'john'}),
            ],
          );
        }
        b.rosters['grace']![Roster.idFor('sunday', Day(2026, 11, 1))] = Roster(
          type: 'sunday',
          day: Day(2026, 11, 1),
          duties: [
            Duty(role: '講道', people: ['張約翰', ...names.take(2)], uids: {'張約翰': 'john'}),
          ],
        );
        await pumpApp(tester, b, brightness: dark ? Brightness.dark : Brightness.light);
        tester.view.physicalSize = const Size(390 * 3, 852 * 3);
        addTearDown(tester.view.reset);
        await settle(tester);
        for (final day in ['month', '2026-10-04', '2026-10-11', '2026-10-18', '2026-10-25', '2026-11-01']) {
          await go(tester, day == 'month' ? '/rosters' : '/rosters/sunday/$day');
          expect(tester.takeException(), isNull);
          final mine = find.byWidgetPredicate(
            (w) => w is RichText && w.text.toPlainText().replaceAll('\u2060', '').contains('張約翰'),
          );
          expect(mine, findsWidgets, reason: '$day shows my name');
          for (final line in tester.widgetList<RichText>(mine)) {
            TextSpan? span;
            line.text.visitChildren((s) {
              if (s is TextSpan && s.text?.replaceAll('\u2060', '') == '張約翰') span = s;
              return true;
            });
            expect(span?.style?.fontWeight, FontWeight.w700);
            expect(span?.style?.color, accent);
          }
          // Every name, mine or not, is on one line: no box of it sits lower than
          // another box of the same name.
          for (final name in [...names, '張約翰']) {
            for (final element
                in find
                    .byWidgetPredicate(
                      (w) => w is RichText && w.text.toPlainText().replaceAll('\u2060', '').contains(name),
                    )
                    .evaluate()) {
              final paragraph = element.renderObject! as RenderParagraph;
              final plain = paragraph.text.toPlainText();
              final start = plain.replaceAll('\u2060', '').indexOf(name);
              // Map the name's start back through the joiners.
              var seen = 0, at = 0;
              while (seen < start) {
                if (plain[at] != '\u2060') seen++;
                at++;
              }
              final end = at + name.length * 2 - 1;
              final boxes = paragraph.getBoxesForSelection(TextSelection(baseOffset: at, extentOffset: end));
              expect(boxes, isNotEmpty);
              expect(boxes.map((x) => x.top.round()).toSet(), hasLength(1), reason: '$name stays on one line');
            }
          }
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
}
