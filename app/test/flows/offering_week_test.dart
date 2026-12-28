import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/offering.dart';
import 'package:martha/state/offering.dart';
import 'package:martha/state/providers.dart';

import '../support/harness.dart';
import '../support/seed.dart';
import 'offering_test.dart' show go, inRow, tapText, thanks, tithe, withOffering;

// 奉獻統計 a week at a time, as 人數統計 is (2026-12-25). It is Sunday
// 12/20, 21:30: 主日崇拜 meets on Sundays, 青年崇拜 on Saturdays, both on
// since 9/1. 李美玉 and 陳志豪 fill in 主日崇拜's, nobody 青年崇拜's.

DateTime _evening() => ChurchTimeZone.taipei.instantOf(DateTime.utc(2026, 12, 20, 21, 30));

const _sunday = 'service:sunday';
const _youth = 'service:youth';

MemoryBackend _church({Member as = pastor, bool officeSees = false}) {
  final b = withOffering(
    seededChurch(as: as, clock: _evening, extra: const [office]),
    officeSees: officeSees,
  );
  b.churches['grace'] = b.churches['grace']!.copyWith(offeringSince: () => Day(2026, 9, 1));
  b.offeringSettings['grace'] = b.offeringSettings['grace']!.copyWith(categories: const [tithe, thanks]);
  b.offeringFillers['grace'] = {
    _sunday: ['mei', 'hao'],
  };
  for (var d = Day(2026, 9, 5); !d.isAfter(Day(2026, 12, 20)); d = d.addDays(7)) {
    for (final (type, day) in [('youth', d), ('sunday', d.addDays(1))]) {
      if (!day.isAfter(Day(2026, 12, 20))) {
        b.rosters['grace']![Roster.idFor(type, day)] = Roster(type: type, day: day, duties: const []);
      }
    }
  }
  b.offeringDays['grace'] = {
    _sunday: {
      Day(2026, 12, 13): (const OfferingDay(amounts: {'tithe': 7000000, 'thanks': 617500}), 'mei'),
      Day(2026, 12, 6): (const OfferingDay.none(), 'mei'),
      Day(2026, 11, 22): (const OfferingDay(amounts: {'tithe': 7866500}), 'hao'),
      Day(2026, 8, 30): (const OfferingDay(amounts: {'tithe': 123400}), 'hao'),
    },
    _youth: {
      Day(2026, 12, 5): (const OfferingDay(amounts: {'tithe': 88800}), 'hao'),
    },
  };
  return b;
}

/// The titles of the rows of the card [text] is in, top to bottom.
List<String> _cardOf(WidgetTester tester, String text) {
  final card = find.ancestor(of: find.text(text).first, matching: find.byType(ListSection)).first;
  return [
    for (final e in find.descendant(of: card, matching: find.byType(ListRow)).evaluate()) (e.widget as ListRow).title,
  ];
}

void main() {
  testWidgets('an admin sees one week: what is 未填 first, then the amounts; ‹ › turn it', (tester) async {
    await pumpApp(tester, _church());
    await go(tester, '/me/offering');
    expect(find.text('12月13日 – 12月19日'), findsOneWidget, reason: 'last week is still 未填');
    expect(find.text('還有 1 個未填'), findsOneWidget);
    expect(_cardOf(tester, '青年崇拜'), ['青年崇拜', '主日崇拜']);
    expect(inRow('青年崇拜', '12月19日 週六'), findsOneWidget);
    expect(inRow('青年崇拜', '填寫'), findsOneWidget);
    expect(inRow('主日崇拜', '12月13日 週日'), findsOneWidget);
    expect(inRow('主日崇拜', 'NT\$76,175'), findsOneWidget);
    expect(
      tester.widget<ListRow>(find.widgetWithText(ListRow, '主日崇拜')).chevron,
      isFalse,
      reason: 'ⓘ has the page, as on 人數統計',
    );

    await tester.tap(find.byTooltip('上一週'));
    await settle(tester);
    expect(find.text('12月6日 – 12月12日'), findsOneWidget);
    final none = tester.widget<ListRow>(find.widgetWithText(ListRow, '主日崇拜'));
    expect((none.value, none.dimmed), ('沒收奉獻', true));

    await tester.tap(find.byTooltip('下一週'));
    await settle(tester);
    await tester.tap(find.byTooltip('下一週'));
    await settle(tester);
    expect(inRow('主日崇拜', '今天 · 12月20日 週日'), findsOneWidget);
    expect(find.textContaining('個未填'), findsNothing, reason: "today's is not 未填 yet");
  });

  testWidgets('統計 and 奉獻設定 are one card, plain rows, with 匯出 at the top right', (tester) async {
    await pumpApp(tester, _church());
    await go(tester, '/me/offering');
    expect(_cardOf(tester, '奉獻設定'), ['統計', '奉獻設定']);
    expect(find.byType(IconTile), findsNothing);
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('匯出')), findsOneWidget);
    await tester.scrollUntilVisible(find.byType(SwitchRow), 100, scrollable: find.byType(Scrollable).first);
    expect(find.text('記錄每場聚會的奉獻總額，不記個人'), findsOneWidget);
  });

  testWidgets('提醒 asks who fills it in; with nobody named, 設定負責回報 opens its page instead', (tester) async {
    final b = _church();
    await pumpApp(tester, b);
    await go(tester, '/me/offering');
    expect(find.text('提醒'), findsNothing);
    await tapText(tester, '設定負責回報');
    expect(find.text('青年崇拜的奉獻'), findsOneWidget);

    b.offeringFillers['grace']![_youth] = ['hao'];
    b.notify();
    await go(tester, '/me/offering');
    await tapText(tester, '提醒');
    expect(find.text('已提醒'), findsOneWidget);
    expect(b.offeringReminders['grace']![_youth]!.day, Day(2026, 12, 19));
  });

  testWidgets('提醒 is not there once who fills in may no longer: 7 days back, but for one who sees the amounts', (
    tester,
  ) async {
    final b = _church();
    b.offeringDays['grace']![_sunday]!.remove(Day(2026, 12, 13));
    b.offeringDays['grace']![_youth]![Day(2026, 12, 19)] = (const OfferingDay.none(), 'hao');
    await pumpApp(tester, b);
    await go(tester, '/me/offering');
    expect(find.text('12月13日 – 12月19日'), findsOneWidget);
    expect(find.text('還有 1 個未填'), findsOneWidget);
    expect(find.text('提醒'), findsNothing);

    b.offeringSettings['grace'] = b.offeringSettings['grace']!.copyWith(access: const OfferingAccess(finance: ['hao']));
    b.notify();
    await settle(tester);
    await tapText(tester, '提醒');
    expect(find.text('已提醒'), findsOneWidget);
    expect(b.offeringReminders['grace']![_sunday]!.told, ['hao']);
  });

  testWidgets('提醒 says which it could not ask for, being too far back', (
    tester,
  ) async {
    final b = _church();
    b.offeringDays['grace']![_sunday]!.remove(Day(2026, 12, 13));
    b.offeringFillers['grace']![_youth] = ['hao'];
    await pumpApp(tester, b);
    await go(tester, '/me/offering');
    await tapText(tester, '提醒');
    expect(findShown('已提醒\n主日崇拜沒有提醒，負責回報的人只能填最近 7 天'), findsOneWidget);
    expect(find.widgetWithText(SnackBarAction, '設定'), findsNothing);
  });

  testWidgets('nobody named for one too far back: said, with no 設定, whoever is named not being able to', (
    tester,
  ) async {
    final b = _church();
    b.offeringDays['grace']![_sunday]!.remove(Day(2026, 12, 13));
    b.offeringFillers['grace'] = {
      _youth: ['hao'],
    };
    await pumpApp(tester, b);
    await go(tester, '/me/offering');
    await tapText(tester, '提醒');
    expect(findShown('已提醒\n主日崇拜沒有人能收到提醒'), findsOneWidget);
    expect(find.widgetWithText(SnackBarAction, '設定'), findsNothing);
  });

  testWidgets('行政 not let to see the amounts: 已填 and 未填 only, 提醒, no 統計, no 匯出, no ⓘ', (tester) async {
    final b = _church(as: office);
    await pumpApp(tester, b);
    await go(tester, '/me/offering');
    expect(inRow('主日崇拜', '已填'), findsOneWidget);
    expect(find.textContaining('76,175'), findsNothing);
    for (final text in ['統計', '奉獻設定', '匯出']) {
      expect(find.text(text), findsNothing, reason: text);
    }
    expect(find.byTooltip('主日崇拜回報設定'), findsNothing);
    b.offeringFillers['grace']![_youth] = ['hao'];
    b.notify();
    await settle(tester);
    await tapText(tester, '提醒');
    expect(find.text('已提醒'), findsOneWidget);

    // What another filled is not hers to open, nor what is over a week ago.
    ListRow row(String title) => tester.widget<ListRow>(find.widgetWithText(ListRow, title));
    expect((row('主日崇拜').onTap, row('主日崇拜').chevron), (null, false));
    expect(row('青年崇拜').onTap, isNotNull);
  });

  testWidgets('who only fills in sees her own meetings of the last 7 days, and nothing more', (tester) async {
    final b = _church(as: staffHao);
    await pumpApp(tester, b);
    await go(tester, '/me/offering');
    expect(find.text('12月20日 – 12月26日'), findsOneWidget);
    expect(find.text('青年崇拜'), findsNothing);
    expect(inRow('主日崇拜', '填寫'), findsOneWidget);
    expect(find.text('提醒'), findsNothing);
    expect(find.text('匯出'), findsNothing);
    await tester.tap(find.byTooltip('上一週'), warnIfMissed: false);
    await settle(tester);
    expect(find.text('12月20日 – 12月26日'), findsOneWidget, reason: "last week's was 李美玉's: no week to turn to");
  });

  testWidgets("turned on on a Monday, that week's Sunday meeting is listed, 未填 (#316)", (tester) async {
    final b = seededChurch(clock: () => ChurchTimeZone.taipei.instantOf(DateTime.utc(2026, 10, 5, 21)));
    await pumpApp(tester, b);
    await go(tester, '/me/offering');
    await tester.tap(find.byType(Switch));
    await settle(tester);
    expect(b.churches['grace']!.offeringSince, Day(2026, 10, 4));
    expect(find.text('10月4日 週日'), findsOneWidget);
  });

  testWidgets('turned off and on again, ‹ still turns back to what was filled in, and asks nothing from before', (
    tester,
  ) async {
    final b = _church();
    await pumpApp(tester, b);
    await go(tester, '/me/offering');
    final sw = find.descendant(of: find.widgetWithText(SwitchRow, '奉獻統計'), matching: find.byType(Switch));
    for (var i = 0; i < 2; i++) {
      await tester.scrollUntilVisible(sw, 100, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(sw);
      await settle(tester);
      await tester.tap(sw);
      await settle(tester);
    }
    expect(b.churches['grace']!.offeringSince, Day(2026, 12, 20));
    await go(tester, '/me');
    await go(tester, '/me/offering');

    Future<void> back() async {
      await tester.tap(find.byTooltip('上一週'), warnIfMissed: false);
      await settle(tester);
    }

    expect(find.text('12月20日 – 12月26日'), findsOneWidget);
    await back();
    expect(find.text('12月13日 – 12月19日'), findsOneWidget);
    expect(_cardOf(tester, '主日崇拜'), ['主日崇拜'], reason: "青年崇拜's 12/19 was never filled in");
    expect(inRow('主日崇拜', 'NT\$76,175'), findsOneWidget);
    expect(find.textContaining('個未填'), findsNothing);
    expect(find.text('提醒'), findsNothing);
    for (var i = 0; i < 3; i++) {
      await back();
    }
    expect(find.text('11月22日 – 11月28日'), findsOneWidget);
    expect(inRow('主日崇拜', 'NT\$78,665'), findsOneWidget);
    await back();
    expect(find.text('11月22日 – 11月28日'), findsOneWidget, reason: 'the earliest filled in');
  });

  testWidgets("a service's own page: who reports, its last 12 weeks, and a day further back", (tester) async {
    final b = _church();
    await pumpApp(tester, b);
    await go(tester, '/me/offering');
    await tester.tap(find.byTooltip('主日崇拜回報設定'));
    await settle(tester);
    expect(find.text('主日崇拜的奉獻'), findsOneWidget);
    expect(inRow('負責回報', '李美玉、陳志豪'), findsOneWidget);
    expect(inRow('今天 · 12月20日 週日', '未填'), findsOneWidget);
    expect(inRow('12月13日 週日', 'NT\$76,175'), findsOneWidget);
    final none = tester.widget<ListRow>(find.widgetWithText(ListRow, '12月6日 週日'));
    expect((none.value, none.dimmed), ('沒收奉獻', true));
    final list = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(find.text('填寫其他日期'), 100, scrollable: list);
    expect(find.text('10月4日 週日'), findsOneWidget);
    // Clear of the tab bar, to be tapped.
    await tester.ensureVisible(find.text('填寫其他日期'));
    await settle(tester);
    expect(find.text('9月27日 週日'), findsNothing, reason: '12 weeks');

    // 8/30 has 1,234 told, before what the page reads: there to change, not blank.
    await tapText(tester, '填寫其他日期');
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byTooltip('上個月'));
      await settle(tester);
    }
    await tapText(tester, '30');
    if (find.text('完成').evaluate().isNotEmpty) await tapText(tester, '完成');
    expect(find.text('主日崇拜 · 8月30日 週日'), findsOneWidget);
    final field = find.widgetWithText(TextField, '十一奉獻');
    expect(tester.widget<TextField>(field).controller!.text, '1,234');
    await tester.enterText(field, '2000');
    await tester.pump();
    await tapText(tester, '儲存');
    expect(find.text('已儲存'), findsOneWidget);
    expect(b.offeringDays['grace']![_sunday]![Day(2026, 8, 30)]!.$1.amounts, {'tithe': 200000});
  });

  testWidgets('負責回報: 取消 and 完成, a search, the service\'s 同工 apart, and no 服事項目', (tester) async {
    final b = _church();
    await pumpApp(tester, b);
    await go(tester, '/me/offering/service/sunday');
    await tapText(tester, '負責回報');
    expect(find.text('服事項目'), findsNothing, reason: 'the amounts are no matter of who is on the roster');
    expect(inRow('林同工', '負責人'), findsOneWidget);
    ListRow row(String name) => tester.widget<ListRow>(find.widgetWithText(ListRow, name).last);
    expect((row('李美玉').selected, row('林同工').selected), (true, false), reason: 'a 負責人 is not asked by himself');
    await tapText(tester, '林同工');
    await tapText(tester, '陳志豪');
    expect(b.offeringFillers['grace']![_sunday], ['mei', 'hao'], reason: 'not before 完成');
    await tapText(tester, '完成');
    expect(b.offeringFillers['grace']![_sunday], ['mei', 'editor']);
    expect(inRow('負責回報', '李美玉、林同工'), findsOneWidget);
  });

  testWidgets('負責回報 does not open until who it is and who the 同工 are is read, not to save over it', (tester) async {
    ListRow row() => tester.widget<ListRow>(find.widgetWithText(ListRow, '負責回報'));
    for (final (why, held) in [
      ('who fills in, held', offeringFillersProvider.overrideWith((ref, key) => const Stream.empty())),
      ('who fills in, refused', offeringFillersProvider.overrideWith((ref, key) => Stream.error(StateError('no')))),
      ('the 同工, held', membersProvider.overrideWith((ref) => const Stream.empty())),
      ('the 同工, refused', membersProvider.overrideWith((ref) => Stream.error(StateError('no')))),
    ]) {
      await pumpApp(tester, _church(), overrides: [held]);
      await go(tester, '/me/offering/service/sunday');
      expect((row().onTap, row().chevron, row().value), (null, false, null), reason: why);
      expect(find.text('再試一次'), why.contains('refused') ? findsOneWidget : findsNothing, reason: why);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('負責回報 saved keeps one whose name is not found', (tester) async {
    final b = _church();
    b.offeringFillers['grace']![_sunday] = ['mei', 'gone', 'hao'];
    await pumpApp(tester, b);
    await go(tester, '/me/offering/service/sunday');
    expect(inRow('負責回報', '李美玉、陳志豪'), findsOneWidget);
    await tapText(tester, '負責回報');
    await tapText(tester, '林同工');
    await tapText(tester, '陳志豪');
    await tapText(tester, '完成');
    expect(b.offeringFillers['grace']![_sunday], ['mei', 'gone', 'editor']);
  });

  testWidgets('負責回報 failing once read says so, and 再試一次 reads it again', (
    tester,
  ) async {
    ListRow row() => tester.widget<ListRow>(find.widgetWithText(ListRow, '負責回報'));
    for (final (why, failing) in [
      (
        'who fills in',
        (Stream<Object> Function(Object) read) => offeringFillersProvider.overrideWith(
          (ref, key) => read(const ['mei', 'hao']).cast<List<String>>(),
        ),
      ),
      (
        'the 同工',
        (Stream<Object> Function(Object) read) => membersProvider.overrideWith(
          (ref) => read(const [pastor, staffMei, staffHao]).cast<List<Member>>(),
        ),
      ),
    ]) {
      var reads = 0;
      final first = StreamController<Object>();
      await pumpApp(
        tester,
        _church(),
        overrides: [
          failing((value) {
            if (reads++ > 0) return Stream.value(value);
            first.add(value);
            return first.stream;
          }),
        ],
      );
      await go(tester, '/me/offering/service/sunday');
      expect((row().value, row().onTap != null), ('李美玉、陳志豪', true), reason: why);
      expect(find.text('再試一次'), findsNothing, reason: why);

      first.addError(StateError('no'));
      await settle(tester);
      expect(row().onTap, isNull, reason: why);
      await tapText(tester, '再試一次');
      expect((row().value, row().onTap != null), ('李美玉、陳志豪', true), reason: why);
      expect(find.text('再試一次'), findsNothing, reason: why);
      await tester.pumpWidget(const SizedBox.shrink());
      unawaited(first.close());
    }
  });

  testWidgets('who sees the amounts but not the 同工 (財務) is told how many report, and does not set them', (
    tester,
  ) async {
    final b = _church(as: staffHao);
    b.offeringSettings['grace'] = b.offeringSettings['grace']!.copyWith(access: const OfferingAccess(finance: ['hao']));
    await pumpApp(tester, b);
    await go(tester, '/me/offering/service/sunday');
    final row = tester.widget<ListRow>(find.widgetWithText(ListRow, '負責回報'));
    expect((row.value, row.onTap, row.chevron), ('2 人', null, false));
  });

  testWidgets('who may not see the amounts has no page of a service, nor 統計', (
    tester,
  ) async {
    for (final me in [office, staffMei, editor]) {
      await pumpApp(tester, _church(as: me));
      for (final path in ['/me/offering/service/sunday', '/me/offering/stats']) {
        await go(tester, path);
        expect(find.text('負責回報'), findsNothing, reason: '${me.uid} $path');
        expect(find.textContaining('NT\$'), findsNothing, reason: '${me.uid} $path');
        expect(find.textContaining('76,175'), findsNothing, reason: '${me.uid} $path');
      }
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  group('填寫奉獻', () {
    Future<MemoryBackend> open(WidgetTester tester, {Member as = pastor}) async {
      final b = _church(as: as);
      await pumpApp(tester, b);
      await go(tester, '/me/offering');
      if (as == pastor) {
        await tester.tap(find.byTooltip('下一週'));
        await settle(tester);
      }
      await tapText(tester, '主日崇拜');
      return b;
    }

    final field = find.widgetWithText(TextField, '十一奉獻');

    testWidgets('says what and when, opens the keyboard on the first type, and totals from NT\$0', (tester) async {
      await open(tester);
      expect(find.text('填寫奉獻'), findsOneWidget);
      expect(find.text('主日崇拜 · 今天 · 12月20日 週日'), findsOneWidget);
      expect(
        tester.widget<EditableText>(find.descendant(of: field, matching: find.byType(EditableText))).focusNode.hasFocus,
        isTrue,
      );
      expect(find.text('NT\$0'), findsOneWidget);
      await tester.enterText(field, '60500x');
      await tester.pump();
      expect(tester.widget<TextField>(field).controller!.text, '60,500');
      expect(find.text('NT\$60,500'), findsOneWidget);
    });

    testWidgets('這次沒收奉獻 is saved as it is tapped', (tester) async {
      final b = await open(tester);
      await tapText(tester, '這次沒收奉獻');
      expect(field, findsNothing);
      expect(b.offeringDays['grace']![_sunday]![Day(2026, 12, 20)]!.$1, const OfferingDay.none());
      expect(find.text('已儲存'), findsOneWidget);
      expect(inRow('主日崇拜', '沒收奉獻'), findsOneWidget);
    });

    testWidgets('it shows at once, the backend not yet answered, and goes back when refused', (tester) async {
      final b = await open(tester, as: staffHao);
      b.writeHeld = Completer();
      await tester.enterText(field, '100');
      await tester.pump();
      await tapText(tester, '儲存');
      expect(inRow('主日崇拜', '已填'), findsOneWidget);
      b.writeHeld!.completeError(StateError('refused'));
      await settle(tester);
      expect(inRow('主日崇拜', '填寫'), findsOneWidget);
      expect(find.text('已儲存'), findsNothing);
    });

    testWidgets('a comma typed for the point (a German keyboard) is the point; a comma deleted takes its digit', (
      tester,
    ) async {
      await open(tester);
      final text = tester.widget<TextField>(field).controller!;
      void type(String value, int at) => tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: value,
          selection: TextSelection.collapsed(offset: at),
        ),
      );
      type('1234', 4);
      await tester.pump();
      expect((text.text, text.selection.baseOffset), ('1,234', 5));
      type('1,234,', 6);
      await tester.pump();
      expect(text.text, '1,234.');
      type('1,234.5', 7);
      await tester.pump();
      expect(text.text, '1,234.5');
      expect(find.text('NT\$1,234.50'), findsOneWidget);
      type('1234.5', 1);
      await tester.pump();
      expect((text.text, text.selection.baseOffset), ('234.5', 0));
    });
  });

  testWidgets('what is filled in cannot be read: said, with 再試一次, and nothing taken for 未填', (tester) async {
    var refuse = true;
    await pumpApp(
      tester,
      _church(),
      overrides: [
        offeringFilledProvider.overrideWith(
          (ref, a) => refuse ? Stream.error(StateError('refused')) : openChurch(ref).offering.filled(a.$1, from: a.$2),
        ),
      ],
    );
    await go(tester, '/me/offering');
    expect(find.text('未填'), findsNothing);
    refuse = false;
    await tapText(tester, '再試一次');
    expect(find.text('還有 1 個未填'), findsOneWidget);
  });

  group('首頁 and 設定', () {
    testWidgets('an admin and 行政 have 奉獻統計 with how many are 未填; who fills in has only hers', (tester) async {
      for (final me in [pastor, office]) {
        await pumpApp(tester, _church(as: me));
        await go(tester, '/home');
        expect(inRow('奉獻統計', '還有 1 個未填'), findsOneWidget, reason: me.uid);
        await tapText(tester, '奉獻統計');
        expect(find.text('12月13日 – 12月19日'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
      }
      await pumpApp(tester, _church(as: staffMei));
      await go(tester, '/home');
      expect(find.text('奉獻統計'), findsNothing);
    });

    testWidgets("行政's 奉獻統計 is in 管理教會; who only fills in has it on its own", (
      tester,
    ) async {
      await pumpApp(tester, _church(as: office));
      await go(tester, '/me');
      await tester.scrollUntilVisible(find.text('奉獻統計'), 100, scrollable: find.byType(Scrollable).last);
      expect(_cardOf(tester, '奉獻統計'), containsAll(['奉獻統計', '聚會與事工']));
      expect(find.text('奉獻統計'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpApp(tester, _church(as: staffMei));
      await go(tester, '/me');
      await tester.scrollUntilVisible(find.text('奉獻統計'), 100, scrollable: find.byType(Scrollable).last);
      expect(_cardOf(tester, '奉獻統計'), ['奉獻統計']);
    });
  });
}
