import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';

import '../support/harness.dart';
import '../support/seed.dart';
import 'plan_weeks_test.dart' show cell, date, drag, go, pick, shownOn, withDuties;

// 復原 in 安排服事 (#210): a step back at a time, to when the page opened or
// last saved. The tests start on Thursday 1 October 2026: 10/4 has
// everyone, 10/11 nobody on 司琴 yet.

final _more = find.byIcon(Symbols.more_horiz_rounded);
final _undoButton = find.widgetWithIcon(IconButton, Symbols.undo_rounded);

bool _canUndo(WidgetTester tester) => tester.widget<IconButton>(_undoButton).onPressed != null;

Future<void> _undo(WidgetTester tester) async {
  await tester.tap(_undoButton);
  await settle(tester);
}

/// Ctrl+Z, as a keyboard sends it.
Future<void> _ctrlZ(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await settle(tester);
}

/// 先空著 for [role] on October [day].
Future<void> _empty(WidgetTester tester, String role, int day) async {
  await tester.tap(cell(role, day));
  await settle(tester);
  await tester.tap(find.text('先空著'));
  await settle(tester);
}

Finder _nov(String role, int date) =>
    find.byWidgetPredicate((w) => w is Semantics && w.properties.label == '$role, 11月$date日 週日');

void main() {
  testWidgets('grey, not hidden, with nothing to take back; read out as 復原, with the shortcut as its tip', (
    tester,
  ) async {
    await pumpApp(tester, seededChurch());
    await go(tester, '/rosters/plan/sunday');
    expect(_undoButton, findsOneWidget);
    expect(_canUndo(tester), isFalse);
    expect(find.bySemanticsLabel('復原'), findsOneWidget);
    expect(find.byTooltip('復原（Ctrl+Z）'), findsOneWidget);
    expect(
      tester.getTopLeft(_undoButton).dx,
      lessThan(tester.getTopLeft(_more).dx),
      reason: 'left of ⋯',
    );
  });

  testWidgets('on Apple’s, the tip says ⌘Z, and ⌘Z takes a step back', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await pumpApp(tester, seededChurch());
    await go(tester, '/rosters/plan/sunday');
    expect(find.byTooltip('復原（⌘Z）'), findsOneWidget);
    await pick(tester, '司琴', 11, '李美玉');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await settle(tester);
    expect(shownOn('司琴', 11, '李美玉'), findsNothing);
    expect(_canUndo(tester), isFalse);
  });

  testWidgets('three picked in a row, taken back one at a time; the button greys at the bottom', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await pick(tester, '司琴', 11, '李美玉');
    await pick(tester, '司會', 11, '林同工');
    await _empty(tester, '司會', 4);
    expect(_canUndo(tester), isTrue);

    await _undo(tester);
    expect(shownOn('司會', 4, '林同工'), findsOneWidget);
    expect(shownOn('司會', 11, '林同工'), findsOneWidget, reason: 'one step back only');
    expect(findShown('已復原'), findsOneWidget);
    await _undo(tester);
    expect(shownOn('司會', 11, '王牧師'), findsOneWidget);
    expect(shownOn('司琴', 11, '李美玉'), findsOneWidget, reason: 'two steps back: the first stays');
    expect(_canUndo(tester), isTrue);
    await _undo(tester);
    expect(shownOn('司琴', 11, '李美玉'), findsNothing);
    expect(_canUndo(tester), isFalse, reason: 'back to when the page opened');
    expect(peopleOn(b, 11, '司琴'), isEmpty);
  });

  testWidgets('a trade by dragging is taken back by the button, both cells at once', (tester) async {
    await pumpApp(tester, seededChurch());
    await go(tester, '/rosters/plan/sunday');
    await drag(tester, cell('司會', 4), cell('司會', 11));
    expect(findShown('已交換「林同工」和「王牧師」'), findsOneWidget);
    expect(shownOn('司會', 4, '王牧師'), findsOneWidget);
    await _undo(tester);
    expect(shownOn('司會', 4, '林同工'), findsOneWidget);
    expect(shownOn('司會', 11, '王牧師'), findsOneWidget);
    expect(_canUndo(tester), isFalse);
  });

  testWidgets('taken back in another month, the table turns to it first', (tester) async {
    await pumpApp(tester, seededChurch());
    await go(tester, '/rosters/plan/sunday');
    await pick(tester, '司琴', 11, '李美玉');
    await tester.tap(find.byTooltip('下個月'));
    await settle(tester);
    expect(cell('司琴', 11), findsNothing, reason: 'now on November');
    await tester.tap(_nov('司琴', 1));
    await settle(tester);
    await tester.tap(find.text('李美玉').last);
    await settle(tester);

    await _undo(tester);
    expect(_nov('司琴', 1), findsOneWidget, reason: 'November’s own step: stays on November');
    await _undo(tester);
    expect(cell('司琴', 11), findsOneWidget, reason: 'October’s: the table turned back');
    expect(shownOn('司琴', 11, '李美玉'), findsNothing);
    expect(_canUndo(tester), isFalse);
  });

  testWidgets('back from a date, what was saved on the way is not taken back: the button is grey', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await pick(tester, '司琴', 11, '李美玉');
    expect(_canUndo(tester), isTrue);
    await tester.tap(date(11));
    await settle(tester);
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(peopleOn(b, 11, '司琴'), ['李美玉'], reason: 'saved on the way');
    expect(_canUndo(tester), isFalse);
  });

  testWidgets('Ctrl+Z takes one step back; not under a sheet, nor with nothing to take back', (tester) async {
    await pumpApp(tester, seededChurch());
    await go(tester, '/rosters/plan/sunday');
    await _ctrlZ(tester);
    expect(findShown('已復原'), findsNothing, reason: 'nothing to take back');
    await pick(tester, '司琴', 11, '李美玉');
    await pick(tester, '司會', 11, '林同工');

    // The picker open over it: Ctrl+Z is not for the page behind.
    await tester.tap(cell('司會', 4));
    await settle(tester);
    await _ctrlZ(tester);
    await tester.tap(find.text('取消').last);
    await settle(tester);
    expect(shownOn('司會', 11, '林同工'), findsOneWidget);

    await _ctrlZ(tester);
    expect(shownOn('司會', 11, '王牧師'), findsOneWidget);
    expect(shownOn('司琴', 11, '李美玉'), findsOneWidget);
    expect(findShown('已復原'), findsOneWidget);
  });

  testWidgets('the toast’s 復原 and the button share the steps: a step is never taken back twice', (tester) async {
    await pumpApp(tester, seededChurch());
    await go(tester, '/rosters/plan/sunday');
    await pick(tester, '司琴', 11, '李美玉');
    await pick(tester, '司會', 11, '林同工');
    await _undo(tester);
    expect(shownOn('司會', 11, '王牧師'), findsOneWidget);

    await _empty(tester, '司會', 4);
    // The toast’s 復原 for that step, then the button for the one before.
    await tester.tap(find.text('復原'));
    await settle(tester);
    expect(shownOn('司會', 4, '林同工'), findsOneWidget);
    expect(shownOn('司琴', 11, '李美玉'), findsOneWidget, reason: 'the toast took back one step only');
    await _undo(tester);
    expect(shownOn('司琴', 11, '李美玉'), findsNothing);
    expect(_canUndo(tester), isFalse);
  });

  for (final one in [false, true]) {
    testWidgets(
      '390 wide, five Sundays, names of three, text at 1.5: ${one ? '安排司琴' : '安排服事'} holds 復原, ⋯ and 完成 apart',
      (tester) async {
        final duties = one ? ['司琴'] : ['司會', '司琴', '招待', '音控', '投影', '燈光'];
        final b = one
            ? seededChurch(
                extra: [
                  staffMei.withIdentities(const [DutyLead('sunday', '司琴')]),
                ],
                as: staffMei,
              )
            : withDuties(duties);
        for (final d in [1, 8, 15, 22, 29]) {
          final day = Day(2026, 11, d);
          b.rosters['grace']![Roster.idFor('sunday', day)] = Roster(
            type: 'sunday',
            day: day,
            duties: [
              for (final role in duties) Duty(role: role, people: const ['陳志豪'], uids: const {'陳志豪': 'hao'}),
            ],
          );
        }
        await pumpApp(tester, b, textScale: 1.5);
        tester.view.physicalSize = const Size(390 * 3, 844 * 3);
        await settle(tester);
        await go(tester, '/rosters/plan/sunday');

        final title = find.text(one ? '安排司琴' : '安排服事');
        expect(title, findsOneWidget);
        expect(tester.renderObject<RenderParagraph>(title).didExceedMaxLines, isFalse, reason: 'whole, not cut short');
        final rects = [
          tester.getRect(title),
          tester.getRect(_undoButton),
          tester.getRect(_more),
          tester.getRect(find.text('完成')),
        ];
        for (var i = 0; i < rects.length; i++) {
          expect(rects[i].right, lessThanOrEqualTo(390 + 0.5), reason: 'inside the screen');
          for (var j = i + 1; j < rects.length; j++) {
            expect(rects[i].overlaps(rects[j]), isFalse, reason: 'title, 復原, ⋯, 完成: $i and $j apart');
          }
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
}
