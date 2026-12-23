import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/state/providers.dart';

import '../support/harness.dart';
import '../support/seed.dart';
import 'plan_weeks_test.dart' show go;

// 刪服事項目時，未來的服事表一起移除 (#126). The tests start on Thursday
// 1 October 2026: 10/4 and 10/11 are saved, 招待 on both.

const _duties = '/me/groups/service/sunday/duties';

final _sheet = find.byType(BottomSheet);

Finder _inSheet(String text) => find.descendant(of: _sheet, matching: find.textContaining(text));

List<String> _set(MemoryBackend b) => b.services['grace']!.byId('sunday')!.duties;

List<String> _onDay(MemoryBackend b, int day) => [for (final d in savedDay(b, day).duties) d.role];

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await settle(tester);
}

/// Swiped all the way: deleted, or asked about.
Future<void> _swipe(WidgetTester tester, String duty) async {
  await tester.drag(find.text(duty).first, const Offset(-500, 0));
  await settle(tester);
}

final _confirm = find.descendant(of: _sheet, matching: find.widgetWithText(FilledButton, '刪除'));

void main() {
  group('deleting a duty in 設定', () {
    testWidgets('one on days ahead asks, listing them and who is on; off them too, and 復原 puts both back', (
      tester,
    ) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, _duties);
      await _swipe(tester, '招待');

      expect(_inSheet('刪除「招待」'), findsOneWidget);
      expect(tester.widget<Switch>(find.descendant(of: _sheet, matching: find.byType(Switch))).value, isTrue);
      expect(_inSheet('今天和以前的不變，排到的同工會收到通知'), findsOneWidget);
      expect(_inSheet('明天起有 2 天'), findsOneWidget);
      expect(_inSheet('10月4日'), findsOneWidget);
      expect(_inSheet('陳志豪、李美玉'), findsOneWidget);
      expect(_inSheet('10月11日'), findsOneWidget);
      expect(_set(b), contains('招待'), reason: 'nothing yet');

      await _tap(tester, _confirm);
      expect(_set(b), ['司會', '司琴']);
      expect(_onDay(b, 4), ['司會', '司琴']);
      expect(_onDay(b, 11), ['司會', '司琴']);
      expect(findShown('已刪除「招待」，也從 2 天的服事表移除'), findsOneWidget);

      await _tap(tester, find.text('復原'));
      expect(_set(b), ['司會', '司琴', '招待']);
      expect(_onDay(b, 4), ['司會', '司琴', '招待']);
      expect(peopleOn(b, 4, '招待'), ['陳志豪', '李美玉']);
      expect(peopleOn(b, 11, '招待'), ['李美玉']);
    });

    testWidgets('with the switch off, only the setting goes', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, _duties);
      await _swipe(tester, '招待');
      await _tap(tester, find.descendant(of: _sheet, matching: find.byType(Switch)));
      expect(_inSheet('已經排好的服事表會留著「招待」'), findsOneWidget);
      expect(_inSheet('10月4日'), findsNothing);

      await _tap(tester, _confirm);
      expect(_set(b), ['司會', '司琴']);
      expect(_onDay(b, 4), ['司會', '司琴', '招待']);
      expect(find.text('已刪除「招待」'), findsOneWidget);
    });

    testWidgets('one on no day ahead goes at once, as before', (tester) async {
      final b = seededChurch()
        ..setServices('grace', [
          sundayService.copyWith(duties: ['司會', '司琴', '招待', '投影']),
          youthService,
        ]);
      await pumpApp(tester, b);
      await go(tester, _duties);
      await _swipe(tester, '投影');
      expect(_sheet, findsNothing);
      expect(_set(b), ['司會', '司琴', '招待']);
      expect(find.text('已刪除「投影」'), findsOneWidget);
    });

    testWidgets('a day changed by someone else since: 復原 puts nothing back, and says why', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, _duties);
      await _swipe(tester, '招待');
      await _tap(tester, _confirm);
      final id = Roster.idFor('sunday', Day(2026, 10, 4));
      b.rosters['grace']![id] = savedDay(b, 4).copyWith(events: const []);
      b.notify();
      await settle(tester);

      await _tap(tester, find.text('復原'));
      expect(find.text('服事表後來改過，沒有復原'), findsOneWidget);
      expect(_set(b), ['司會', '司琴']);
      expect(_onDay(b, 11), ['司會', '司琴']);
    });

    testWidgets('refused by the backend, neither the setting nor a day changes', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, _duties);
      await _swipe(tester, '招待');
      b.failNextWrite = const CloudException(CloudErrorCode.conflict);
      await _tap(tester, _confirm);
      expect(_set(b), ['司會', '司琴', '招待']);
      expect(_onDay(b, 4), ['司會', '司琴', '招待']);
      expect(_onDay(b, 11), ['司會', '司琴', '招待']);
    });

    testWidgets('from the duty’s page: 取消 keeps it and the page; 刪除 goes back', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/me/groups/duty?service=sunday&name=${Uri.encodeQueryComponent('招待')}');
      final delete = find.widgetWithText(InkWell, '刪除');
      await tester.scrollUntilVisible(delete, 200, scrollable: find.byType(Scrollable).last);
      await _tap(tester, delete);
      await _tap(tester, find.descendant(of: _sheet, matching: find.text('取消')));
      expect(_set(b), contains('招待'));
      expect(find.widgetWithText(AppBar, '招待'), findsOneWidget);

      await _tap(tester, delete);
      await _tap(tester, _confirm);
      expect(_set(b), ['司會', '司琴']);
      expect(find.widgetWithText(AppBar, '招待'), findsNothing);
      expect(findShown('已刪除「招待」，也從 2 天的服事表移除'), findsOneWidget);
    });

    testWidgets('swiped again while the days ahead are still being read: asked once', (tester) async {
      final b = seededChurch();
      final read = Completer<void>();
      await pumpApp(
        tester,
        b,
        overrides: [
          savedRostersProvider.overrideWith((ref) async* {
            await read.future;
            yield b.rosters['grace']!.values.toList();
          }),
        ],
      );
      await go(tester, _duties);
      await _swipe(tester, '招待');
      await _swipe(tester, '招待');
      expect(_sheet, findsNothing, reason: 'still reading');

      read.complete();
      await settle(tester);
      expect(_sheet, findsOneWidget);
      // Closed, it can be asked again.
      await _tap(tester, find.descendant(of: _sheet, matching: find.text('取消')));
      await _swipe(tester, '招待');
      expect(_sheet, findsOneWidget);
      await _tap(tester, find.descendant(of: _sheet, matching: find.text('取消')));
    });

    testWidgets('large text and many days: nothing overflows and 刪除 stays in reach', (tester) async {
      final b = seededChurch();
      for (var i = 0; i < 12; i++) {
        final day = Day(2026, 10, 18).addDays(7 * i);
        b.rosters['grace']![Roster.idFor('sunday', day)] = Roster(
          type: 'sunday',
          day: day,
          duties: const [
            Duty(role: '招待', people: ['陳志豪', '李美玉', '王小明']),
          ],
        );
      }
      await pumpApp(tester, b, textScale: 2);
      await go(tester, _duties);
      await _swipe(tester, '招待');
      expect(_inSheet('明天起有 14 天'), findsOneWidget);
      expect(_confirm.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('安排服事’s 移除服事項目', () {
    Future<void> open(WidgetTester tester, MemoryBackend b, {double textScale = 1}) async {
      await pumpApp(tester, b, textScale: textScale);
      await go(tester, '/rosters/plan/sunday');
      await _tap(tester, find.byIcon(Symbols.more_horiz_rounded));
      await _tap(tester, find.text('移除服事項目'));
    }

    final remove = find.descendant(of: _sheet, matching: find.byType(FilledButton));

    testWidgets('a duty, then its days, all ticked; off the ticked ones once 完成 saves', (tester) async {
      final b = seededChurch();
      await open(tester, b);
      expect(_inSheet('主日崇拜的服事項目'), findsOneWidget);
      expect(_inSheet('設定裡沒有'), findsNothing);
      await _tap(tester, _inSheet('招待'));
      expect(_inSheet('移除「招待」'), findsOneWidget);
      expect(_inSheet('明天起排好的服事表'), findsOneWidget);
      expect(_inSheet('陳志豪、李美玉'), findsOneWidget);
      expect(_inSheet('今天和以前的服事表不會變'), findsOneWidget);
      expect(find.descendant(of: remove, matching: find.text('從 2 天移除')), findsOneWidget);

      await _tap(tester, _inSheet('全不選'));
      expect(tester.widget<FilledButton>(remove).onPressed, isNull);
      expect(find.descendant(of: remove, matching: find.text('移除')), findsOneWidget);
      await _tap(tester, _inSheet('全選'));
      await _tap(tester, _inSheet('10月4日'));
      expect(_inSheet('全選'), findsOneWidget);
      await _tap(tester, find.descendant(of: remove, matching: find.text('從 1 天移除')));

      expect(findShown('已從 1 天移除「招待」'), findsOneWidget);
      expect(_onDay(b, 11), ['司會', '司琴', '招待'], reason: 'waits for 完成');
      await _tap(tester, find.text('完成'));
      expect(_onDay(b, 11), ['司會', '司琴']);
      expect(_onDay(b, 4), ['司會', '司琴', '招待']);
      expect(_set(b), contains('招待'), reason: 'the setting is not this');
    });

    testWidgets('復原 before 完成: nothing to save', (tester) async {
      final b = seededChurch();
      await open(tester, b);
      await _tap(tester, _inSheet('招待'));
      await _tap(tester, remove);
      await _tap(tester, find.widgetWithText(SnackBarAction, '復原'));
      await _tap(tester, find.text('完成'));
      expect(_onDay(b, 4), ['司會', '司琴', '招待']);
      expect(_onDay(b, 11), ['司會', '司琴', '招待']);
    });

    testWidgets('those not in 設定 come first; back returns to the duties', (tester) async {
      final b = seededChurch()
        ..setServices('grace', [
          sundayService.copyWith(duties: ['司會', '招待']),
          youthService,
        ]);
      await open(tester, b);
      expect(
        tester.getTopLeft(_inSheet('設定裡沒有，服事表上還有')).dy,
        lessThan(tester.getTopLeft(_inSheet('主日崇拜的服事項目')).dy),
      );
      await _tap(tester, _inSheet('司琴'));
      await _tap(tester, find.descendant(of: _sheet, matching: find.byIcon(Symbols.chevron_left_rounded)));
      expect(_inSheet('主日崇拜的服事項目'), findsOneWidget);
    });

    testWidgets('a duty’s 負責人 is offered only theirs, and takes it off', (tester) async {
      final lead = staffMei.withIdentities(const [DutyLead('sunday', '招待')]);
      final b = seededChurch(extra: [lead], as: lead);
      await open(tester, b);
      expect(_inSheet('招待'), findsOneWidget);
      expect(_inSheet('司會'), findsNothing);
      expect(_inSheet('司琴'), findsNothing);
      await _tap(tester, _inSheet('招待'));
      await _tap(tester, remove);
      await _tap(tester, find.text('完成'));
      expect(_onDay(b, 4), ['司會', '司琴']);
      expect(_onDay(b, 11), ['司會', '司琴']);
      expect(peopleOn(b, 4, '司琴'), ['李美玉']);
    });

    testWidgets('no day saved after today: says so', (tester) async {
      final b = seededChurch()..rosters['grace']!.clear();
      await open(tester, b);
      expect(_inSheet('明天起還沒有排好的服事表'), findsOneWidget);
    });

    testWidgets('large text: the days and the button fit', (tester) async {
      final b = seededChurch();
      await open(tester, b, textScale: 2);
      await _tap(tester, _inSheet('招待'));
      expect(remove.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
