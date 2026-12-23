import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/limits.dart';
import 'package:martha/domain/models.dart';

import '../support/harness.dart';
import '../support/seed.dart';

// 「這天還可以做」(#250d). The tests start on Thursday 1 October 2026.

Day _oct(int d) => Day(2026, 10, d);

const _make = '投影檔案製作';

/// 何志誠 makes the slides, runs them, and ushers.
const ho = Member(
  uid: 'ho',
  name: '何志誠',
  zones: [
    Zone(serviceType: 'sunday', duties: ['司琴', '招待']),
  ],
);

Future<void> go(WidgetTester tester, String path) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
  await settle(tester);
}

UnavailableSpan meis(MemoryBackend b) => b.unavailable['grace']!['mei']!.spans.single;

void kept(MemoryBackend b, List<UnavailableSpan> spans, {String uid = 'mei'}) =>
    (b.unavailable['grace'] ??= {})[uid] = UnavailableDays(spans);

/// A phone 390 wide.
void phone(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.reset);
}

Finder inSheet(String text) => find.descendant(of: find.byType(BottomSheet), matching: find.text(text));

void main() {
  testWidgets('a marked day ticks what I can still do, and its row says so', (tester) async {
    final b = seededChurch(as: staffMei);
    kept(b, [UnavailableSpan(_oct(18), _oct(18))]);
    await pumpApp(tester, b);
    await go(tester, '/me/unavailable');

    await tester.tap(find.text('寫原因、還可以做的服事'));
    await settle(tester);
    expect(inSheet('這天還可以做'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '回南部');
    await tester.tap(inSheet('司琴'));
    await settle(tester);
    await tester.tap(inSheet('完成'));
    await settle(tester);

    expect(meis(b), UnavailableSpan(_oct(18), _oct(18), note: '回南部', can: const ['sunday/司琴']));
    expect(find.text('回南部・還可以做：司琴'), findsOneWidget);
  });

  testWidgets('several days say 這幾天; closed with changes, it asks before dropping them', (tester) async {
    final b = seededChurch(as: staffMei);
    kept(b, [
      UnavailableSpan(_oct(18), _oct(20), can: const ['sunday/招待']),
    ]);
    await pumpApp(tester, b);
    await go(tester, '/me/unavailable');

    await tester.tap(find.text('還可以做：招待'));
    await settle(tester);
    expect(inSheet('這幾天還可以做'), findsOneWidget);
    await tester.tap(inSheet('司琴'));
    await settle(tester);
    await tester.tap(inSheet('取消'));
    await settle(tester);
    await tester.tap(find.text('放棄變更'));
    await settle(tester);
    expect(find.byType(BottomSheet), findsNothing);
    expect(meis(b).can, ['sunday/招待']);
  });

  testWidgets('days of next year say the year once, and the reason lines up with its header', (tester) async {
    phone(tester);
    final b = seededChurch(as: staffMei);
    kept(b, [
      UnavailableSpan(Day(2026, 12, 30), Day(2027, 1, 2)),
      UnavailableSpan(Day(2027, 1, 12), Day(2027, 1, 14)),
    ]);
    await pumpApp(tester, b);
    await go(tester, '/me/unavailable');

    expect(find.text('2026年12月30日 – 2027年1月2日'), findsOneWidget);
    final row = find.text('2027年1月12日 – 1月14日');
    await tester.ensureVisible(row);
    await settle(tester);
    await tester.tap(row);
    await settle(tester);
    expect(inSheet('2027年1月12日 – 1月14日'), findsOneWidget);
    expect(tester.getTopLeft(inSheet('選填，例如出國')).dx, tester.getTopLeft(inSheet('原因')).dx);
  });

  testWidgets('one on no list is asked the reason only, as before', (tester) async {
    final b = seededChurch(as: johnOnSunday, extra: [johnOnSunday.copyWith()]);
    kept(b, [UnavailableSpan(_oct(18), _oct(18))], uid: 'john');
    await pumpApp(tester, b);
    await go(tester, '/me/unavailable');

    await tester.tap(find.text('寫原因'));
    await settle(tester);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('a ticked duty is not among the days I am already on', (tester) async {
    final b = seededChurch(as: staffMei);
    kept(b, [
      UnavailableSpan(_oct(4), _oct(4), can: const ['sunday/司琴']),
    ]);
    await pumpApp(tester, b);
    await go(tester, '/me/unavailable');

    expect(find.text('主日崇拜 招待'), findsOneWidget);
    expect(find.text('主日崇拜 司琴'), findsNothing);
  });

  testWidgets('the picker says 這項可以做 on the ticked duty, 這天不行 on another', (tester) async {
    phone(tester);
    final b = seededChurch(as: editor);
    kept(b, [
      UnavailableSpan(_oct(18), _oct(18), note: '回南部', can: const ['sunday/司琴']),
    ]);
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');

    Finder cell(String role) =>
        find.byWidgetPredicate((w) => w is Semantics && w.properties.label == '$role, 10月18日 週日');
    await tester.tap(cell('司琴'));
    await settle(tester);
    expect(findShownContaining('回南部・這項可以做'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await settle(tester);
    await tester.tap(cell('招待'));
    await settle(tester);
    expect(findShownContaining('這天不行：回南部'), findsOneWidget);
  });

  testWidgets('the overview says it after the day, dated when there are several', (tester) async {
    phone(tester);
    final b = seededChurch(as: editor, extra: [ho]);
    kept(b, [
      UnavailableSpan(_oct(18), _oct(18), note: '回南部', can: const ['sunday/司琴']),
    ]);
    kept(b, [
      UnavailableSpan(_oct(11), _oct(11)),
      UnavailableSpan(_oct(18), _oct(18), can: const ['sunday/司琴', 'sunday/招待']),
    ], uid: 'ho');
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await tester.tap(find.byTooltip('更多'));
    await settle(tester);
    await tester.tap(find.text('不能服事的日子').last);
    await settle(tester);

    expect(findShownContaining('10/18（日） 不行：回南部（還可以做司琴）'), findsOneWidget);
    expect(findShownContaining('（10/18 還可以做司琴、招待）'), findsOneWidget);
  });

  testWidgets('the overview parts one stretch from the next with ；', (tester) async {
    phone(tester);
    final b = seededChurch(as: editor, extra: [ho]);
    kept(b, [
      UnavailableSpan(_oct(11), _oct(11), can: const ['sunday/司琴']),
      UnavailableSpan(_oct(18), _oct(18), can: const ['sunday/司琴', 'sunday/招待']),
    ], uid: 'ho');
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await tester.tap(find.byTooltip('更多'));
    await settle(tester);
    await tester.tap(find.text('不能服事的日子').last);
    await settle(tester);

    expect(findShownContaining('（10/11 還可以做司琴；10/18 還可以做司琴、招待）'), findsOneWidget);
  });

  testWidgets('ticks stop at the most a stretch keeps', (tester) async {
    phone(tester);
    final duties = [for (var i = 0; i <= Limits.unavailableCan; i++) '服事$i'];
    final many = staffMei.copyWith(
      zones: [Zone(serviceType: 'sunday', duties: duties)],
    );
    final b = seededChurch(as: many);
    b.setServices('grace', [sundayService.copyWith(duties: duties), youthService]);
    b.addMember('grace', many);
    kept(b, [
      UnavailableSpan(
        _oct(18),
        _oct(18),
        can: [for (final d in duties.take(Limits.unavailableCan)) 'sunday/$d']..sort(),
      ),
    ]);
    await pumpApp(tester, b);
    await go(tester, '/me/unavailable');
    await tester.scrollUntilVisible(findShownContaining('還可以做：'), 200, scrollable: find.byType(Scrollable).first);
    await settle(tester);
    await tester.tap(findShownContaining('還可以做：'));
    await settle(tester);

    Future<ListRow> row(String duty) async {
      await tester.ensureVisible(inSheet(duty));
      await settle(tester);
      return tester.widget<ListRow>(find.ancestor(of: inSheet(duty), matching: find.byType(ListRow)));
    }

    expect((await row(duties.last)).onTap, isNull);
    await tester.tap(inSheet(duties.last));
    await settle(tester);
    // One taken off makes room for it.
    await row(duties[29]);
    await tester.tap(inSheet(duties[29]));
    await settle(tester);
    expect((await row(duties.last)).onTap, isNotNull);
    await tester.tap(inSheet(duties.last));
    await settle(tester);
    await tester.tap(inSheet('完成'));
    await settle(tester);

    expect(meis(b).can, hasLength(Limits.unavailableCan));
    expect(meis(b).can, contains('sunday/${duties.last}'));
  });

  testWidgets('filled for someone, the sheet stays as tall on the day', (tester) async {
    phone(tester);
    final b = seededChurch();
    kept(b, [UnavailableSpan(_oct(18), _oct(18))]);
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await tester.tap(find.byTooltip('更多'));
    await settle(tester);
    await tester.tap(find.text('不能服事的日子').last);
    await settle(tester);
    await tester.tap(inSheet('李美玉'));
    await settle(tester);
    Rect sheet() => tester.getRect(find.byType(BottomSheet).last);
    final onMonth = sheet();

    await tester.scrollUntilVisible(
      find.text('寫原因、還可以做的服事'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await settle(tester);
    await tester.tap(find.text('寫原因、還可以做的服事'));
    await settle(tester);
    expect(sheet(), onMonth);

    // The keyboard up, what is written on stays above it.
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await settle(tester);
    expect(tester.getRect(find.byType(TextField)).bottom, lessThan(844 - 300));
    expect(find.descendant(of: find.byType(SheetBar).last, matching: find.text('完成')).hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('filled for someone, the same sheet turns to the day and back', (tester) async {
    final b = seededChurch();
    kept(b, [UnavailableSpan(_oct(18), _oct(18))]);
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await tester.tap(find.byTooltip('更多'));
    await settle(tester);
    await tester.tap(find.text('不能服事的日子').last);
    await settle(tester);
    await tester.tap(inSheet('李美玉'));
    await settle(tester);
    final sheets = find.byType(BottomSheet).evaluate().length;

    await tester.tap(find.text('寫原因、還可以做的服事'));
    await settle(tester);
    expect(find.byType(BottomSheet).evaluate().length, sheets, reason: 'no sheet on a sheet');
    final bar = find.byType(SheetBar).last;
    expect(find.descendant(of: bar, matching: find.text('李美玉')), findsOneWidget);
    await tester.tap(find.text('招待').last);
    await settle(tester);
    await tester.tap(find.descendant(of: bar, matching: find.text('完成')));
    await settle(tester);

    expect(meis(b).can, ['sunday/招待']);
    expect((meis(b).by, find.text('還可以做：招待').evaluate().length), ('pastor', 1));
    expect(find.byType(BottomSheet).evaluate().length, sheets);
  });

  testWidgets('390 wide, long duty names: nothing overflows', (tester) async {
    phone(tester);
    const long = '$_make與主日週報排版印刷';
    final b = seededChurch(
      as: ho.copyWith(
        zones: const [
          Zone(serviceType: 'sunday', duties: [long, '操作投影']),
        ],
      ),
      extra: [ho],
    );
    b.setServices('grace', [
      sundayService.copyWith(duties: const [long, '操作投影']),
      youthService,
    ]);
    b.addMember(
      'grace',
      ho.copyWith(
        zones: const [
          Zone(serviceType: 'sunday', duties: [long, '操作投影']),
        ],
      ),
    );
    kept(b, [
      UnavailableSpan(_oct(18), _oct(18), note: '回南部探望家人', can: const ['sunday/$long']),
    ], uid: 'ho');
    await pumpApp(tester, b);
    await go(tester, '/me/unavailable');
    final row = findShownContaining('還可以做：');
    await tester.scrollUntilVisible(row, 200, scrollable: find.byType(Scrollable).first);
    await settle(tester);
    expect(row, findsOneWidget);
    await tester.tap(row);
    await settle(tester);
    expect(inSheet(long), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
