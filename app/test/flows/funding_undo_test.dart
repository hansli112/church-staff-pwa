import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/data/backend.dart';

import '../support/harness.dart';
import '../support/seed.dart';

void main() {
  testWidgets('a deletion that fails says why, not 已刪除, and keeps the cost', (tester) async {
    const cloud = CostItem(name: '雲端', amount: 300, currency: Currency.twd, per: CostPeriod.month);
    const domain = CostItem(name: '網域', amount: 600, currency: Currency.twd, per: CostPeriod.year);
    final b = seededChurch();
    b.auth.operators.add('pastor');
    b.fundingCosts = const [cloud, domain];
    await pumpApp(tester, b);
    // The cost sheet has a name field per language; a tall screen keeps it on one page.
    tester.view.physicalSize = const Size(393 * 3, 1800 * 3);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/admin/funding');
    await settle(tester);

    await tester.tap(find.text('網域'));
    await settle(tester);
    b.setOnline(false);
    await tester.tap(find.text('刪除').last);
    await settle(tester);
    expect(find.text('已刪除'), findsNothing);
    expect(find.text('網域'), findsOneWidget);
    expect(b.fundingCosts, const [cloud, domain]);
  });

  testWidgets('undo shows the cost back at once, while the target updates', (tester) async {
    const cloud = CostItem(name: '雲端', amount: 300, currency: Currency.twd, per: CostPeriod.month);
    const domain = CostItem(name: '網域', amount: 600, currency: Currency.twd, per: CostPeriod.year);
    final b = seededChurch();
    b.auth.operators.add('pastor');
    b.fundingCosts = const [cloud, domain];
    await pumpApp(tester, b);
    // The cost sheet has a name field per language; a tall screen keeps it on one page.
    tester.view.physicalSize = const Size(393 * 3, 1800 * 3);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/admin/funding');
    await settle(tester);

    await tester.tap(find.text('網域'));
    await settle(tester);
    await tester.tap(find.text('刪除').last);
    await settle(tester);
    expect(find.text('已刪除'), findsOneWidget);

    b.writeDelay = const Duration(seconds: 3);
    await tester.tap(find.text('復原'));
    await settle(tester);
    expect(find.text('網域'), findsOneWidget);
    expect(find.text('每月目標更新中…'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await settle(tester);
    expect(b.fundingCosts, const [cloud, domain]);
    expect(find.text('每月目標更新中…'), findsNothing);
  });

  testWidgets('a cost deletion whose undo fails says so, not 已復原', (tester) async {
    const cloud = CostItem(name: '雲端', amount: 300, currency: Currency.twd, per: CostPeriod.month);
    const domain = CostItem(name: '網域', amount: 600, currency: Currency.twd, per: CostPeriod.year);
    final b = seededChurch();
    b.auth.operators.add('pastor');
    b.fundingCosts = const [cloud, domain];
    await pumpApp(tester, b);
    // The cost sheet has a name field per language; a tall screen keeps it on one page.
    tester.view.physicalSize = const Size(393 * 3, 1800 * 3);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/admin/funding');
    await settle(tester);

    await tester.tap(find.text('網域'));
    await settle(tester);
    await tester.tap(find.text('刪除').last);
    await settle(tester);
    expect(b.fundingCosts, const [cloud]);

    b.setOnline(false);
    await tester.tap(find.text('復原'));
    await settle(tester);
    expect(find.text('復原失敗，請再試一次'), findsOneWidget);
    expect(find.text('已復原'), findsNothing);
    expect(b.fundingCosts, const [cloud]);
  });

  testWidgets('an online payment refunded in ECPay comes off by its order number; undo puts it back', (tester) async {
    final b = seededChurch();
    b.auth.operators.add('pastor');
    b.onlinePayments['M20261006A'] = (amount: 97, month: '2026-09');
    await pumpApp(tester, b);
    // The cost sheet has a name field per language; a tall screen keeps it on one page.
    tester.view.physicalSize = const Size(393 * 3, 1800 * 3);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/admin/funding');
    await settle(tester);

    await tester.scrollUntilVisible(find.text('扣回一筆退款'), 200);
    await tester.tap(find.text('扣回一筆退款'));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('refundOrderNo')), 'NOSUCH');
    await tester.pump();
    await tester.tap(find.text('從進度扣回'));
    await settle(tester);
    expect(find.text('找不到這筆線上支持，請確認特店訂單編號'), findsOneWidget);
    expect(b.refundedOnline, isEmpty);

    await tester.tap(find.text('扣回一筆退款'));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('refundOrderNo')), ' M20261006A ');
    await tester.pump();
    await tester.tap(find.text('從進度扣回'));
    await settle(tester);
    expect(find.text('已從 2026-09 扣回 NT\$97'), findsOneWidget);
    expect(b.refundedOnline, {'M20261006A'});

    await tester.tap(find.text('復原'));
    await settle(tester);
    expect(b.refundedOnline, isEmpty);
  });

  testWidgets('an online payment taken off before says so, with no undo to count a real refund again', (tester) async {
    final b = seededChurch();
    b.auth.operators.add('pastor');
    b.onlinePayments['M20261006A'] = (amount: 97, month: '2026-09');
    b.refundedOnline.add('M20261006A');
    await pumpApp(tester, b);
    // The cost sheet has a name field per language; a tall screen keeps it on one page.
    tester.view.physicalSize = const Size(393 * 3, 1800 * 3);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/admin/funding');
    await settle(tester);

    await tester.scrollUntilVisible(find.text('扣回一筆退款'), 200);
    await tester.tap(find.text('扣回一筆退款'));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('refundOrderNo')), 'M20261006A');
    await tester.pump();
    await tester.tap(find.text('從進度扣回'));
    await settle(tester);
    expect(find.text('這筆已經從 2026-09 扣回過了'), findsOneWidget);
    expect(find.text('復原'), findsNothing);
    expect(b.refundedOnline, {'M20261006A'});
  });

  testWidgets('扣回 on its way: the row waits with a spinner, and taps do nothing', (tester) async {
    final b = seededChurch();
    b.auth.operators.add('pastor');
    b.onlinePayments['M20261006A'] = (amount: 97, month: '2026-09');
    await pumpApp(tester, b);
    // The cost sheet has a name field per language; a tall screen keeps it on one page.
    tester.view.physicalSize = const Size(393 * 3, 1800 * 3);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/admin/funding');
    await settle(tester);

    await tester.scrollUntilVisible(find.text('扣回一筆退款'), 200);
    await tester.tap(find.text('扣回一筆退款'));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('refundOrderNo')), 'M20261006A');
    await tester.pump();
    final held = b.writeHeld = Completer();
    await tester.tap(find.text('從進度扣回'));
    await settle(tester);
    final row = find.widgetWithText(ListRow, '扣回一筆退款');
    expect(find.descendant(of: row, matching: find.byType(CircularProgressIndicator)), findsOneWidget);
    await tester.tap(find.text('扣回一筆退款'));
    await settle(tester);
    expect(find.text('從進度扣回'), findsNothing, reason: 'no second sheet while the first is on its way');

    held.complete();
    b.writeHeld = null;
    await settle(tester);
    expect(find.descendant(of: row, matching: find.byType(CircularProgressIndicator)), findsNothing);
    expect(b.refundedOnline, {'M20261006A'});
  });
}
