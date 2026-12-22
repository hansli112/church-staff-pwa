import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/l10n/app_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/core/languages.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/features/church/closed_screen.dart';

import '../support/harness.dart';
import '../support/seed.dart';

const _cloud = CostItem(name: '雲端', amount: 300, currency: Currency.twd, per: CostPeriod.month);
const _domain = CostItem(name: '網域', amount: 600, currency: Currency.twd, per: CostPeriod.year);

void main() {
  Future<void> go(WidgetTester tester, String path) async {
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
    await settle(tester);
  }

  testWidgets('opened again, costs show at once as last read, and change once read anew', (tester) async {
    final b = seededChurch();
    b.auth.operators.add('pastor');
    b.fundingCosts = const [_cloud];
    await pumpApp(tester, b);
    await go(tester, '/admin/funding');
    expect(find.text('雲端'), findsOneWidget);
    await go(tester, '/me');

    b.fundingCosts = const [_cloud, _domain];
    final held = b.backOfficeReadsHeld = Completer();
    await go(tester, '/admin/funding');
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('雲端'), findsOneWidget);
    expect(find.text('網域'), findsNothing);
    // A cost changes from the server's list only.
    await tester.tap(find.text('雲端'));
    await settle(tester);
    expect(find.text('費用項目'), findsNothing);

    held.complete();
    await settle(tester);
    expect(find.text('網域'), findsOneWidget);
    await tester.tap(find.text('雲端'));
    await settle(tester);
    expect(find.text('費用項目'), findsOneWidget);
  });

  testWidgets('支持紀錄 lists each payment by month: how much, which kind, which store, when, refunds counting nothing', (
    tester,
  ) async {
    final b = seededChurch();
    b.auth.operators.add('pastor');
    b.fundingPayments = [
      SupportPayment(
        store: PaymentStore.apple,
        productId: 'tip_small',
        amount: 7.79,
        currency: 'MYR',
        amountTwd: 62,
        month: '2026-10',
        at: DateTime(2026, 10, 1, 9, 15),
      ),
      SupportPayment(
        store: PaymentStore.google,
        productId: 'supporter_monthly',
        amount: 81,
        currency: 'TWD',
        amountTwd: 81,
        month: '2026-10',
        at: DateTime(2026, 10, 1, 8, 30),
      ),
      SupportPayment(
        store: PaymentStore.ecpay,
        productId: 'web_once',
        amount: 24,
        currency: 'TWD',
        amountTwd: 24,
        refundedTwd: 24,
        month: '2026-09',
        at: DateTime(2026, 9, 16, 17, 18),
      ),
      SupportPayment(
        store: PaymentStore.apple,
        productId: 'tip_large',
        amount: 40.8,
        currency: 'HKD',
        amountTwd: 172,
        month: '2026-08',
        at: DateTime(2026, 8, 24, 20, 37),
      ),
    ];
    await pumpApp(tester, b);
    await go(tester, '/admin/funding');
    expect(find.text('10月 2 筆'), findsOneWidget, reason: 'this month, on 雲端費用');
    await tester.tap(find.text('支持紀錄'));
    await settle(tester);

    expect(findShown('2026年10月 · NT\$143'), findsOneWidget);
    // What was paid, by its currency's code: HK\$ would show as \$ alone.
    expect(findShown('NT\$62  MYR 7.79'), findsOneWidget);
    expect(findShown('NT\$172  HKD 40.80'), findsOneWidget);
    expect(findShown('一次性 · App Store'), findsNWidgets(2));
    expect(findShown('每月 · Google Play'), findsOneWidget);
    expect(findShown('10/1 09:15'), findsOneWidget);
    expect(findShown('一次性 NT\$62 · 每月 NT\$81'), findsOneWidget);
    expect(findShown('2026年9月 · NT\$0'), findsOneWidget, reason: 'a refund counts nothing');
    expect(findShown('一次性 · 網站 · 9/16 17:18'), findsOneWidget);
    expect(findShown('已退款'), findsOneWidget);

    await tester.tap(find.text('每月'));
    await settle(tester);
    expect(findShown('2026年10月 · NT\$81'), findsOneWidget);
    expect(findShown('2026年9月 · NT\$0'), findsNothing, reason: 'no 每月 that month');
    expect(findShownContaining('App Store'), findsNothing);
  });

  testWidgets('stats that cannot be read again stay, saying when they were read', (tester) async {
    final b = seededChurch();
    b.auth.operators.add('pastor');
    b.cloud.stats.add(DailyStats(day: testToday, values: const {'users': 40}));
    await pumpApp(tester, b);
    await go(tester, '/admin/stats');
    expect(find.text('40'), findsOneWidget);
    await go(tester, '/me');

    b.setOnline(false);
    await go(tester, '/admin/stats');
    expect(find.text('40'), findsOneWidget);
    expect(find.textContaining('顯示上次的資料'), findsOneWidget);
  });

  testWidgets('stats show the latest day in K, and a day touched on every card', (tester) async {
    final b = seededChurch();
    b.auth.operators.add('pastor');
    final yesterday = testToday.addDays(-1);
    b.cloud.stats
      ..add(DailyStats(day: testToday, values: const {'users': 729, 'users_active_7d': 32486}))
      ..add(DailyStats(day: yesterday, values: const {'users': 129, 'users_active_7d': 16727}));
    await pumpApp(tester, b);
    await go(tester, '/admin/stats');
    expect(find.text(DateFormat.MMMEd().format(testToday.midnight)), findsOneWidget);
    expect(find.text('729'), findsOneWidget);
    expect(find.text('+600'), findsOneWidget, reason: 'a total says how much it grew');
    expect(find.text('32.5K'), findsOneWidget);

    final chart = find.byKey(const Key('statsChart-users'));
    await tester.tapAt(tester.getTopLeft(chart) + const Offset(4, 36));
    await settle(tester);
    expect(find.text(DateFormat.MMMEd().format(yesterday.midnight)), findsOneWidget);
    expect(find.text('129'), findsOneWidget);
    expect(find.text('16.7K'), findsOneWidget, reason: 'every card shows the day touched');
    expect(find.text('+600'), findsNothing);
  });

  testWidgets('stats show who opened the app and the churches editing in 7 days, not 成員 and 服事表', (tester) async {
    final b = seededChurch();
    b.auth.operators.add('pastor');
    final values = {'users': 729, 'members': 670, 'rosters': 752, 'users_active_7d': 412, 'churches_editing_7d': 96};
    b.cloud.stats
      ..add(DailyStats(day: testToday, values: values))
      ..add(DailyStats(day: testToday.addDays(-1), values: {...values, 'users_active_7d': 400}));
    await pumpApp(tester, b);
    await go(tester, '/admin/stats');
    expect(find.text('7 天內打開過的人'), findsOneWidget);
    expect(find.text('412'), findsOneWidget);
    expect(find.text('+12'), findsNothing, reason: 'a week\'s count, not a total that grows');
    expect(find.text('7 天內改過服事表的教會'), findsOneWidget);
    expect(find.text('成員'), findsNothing);
    expect(find.text('服事表'), findsNothing);
  });

  testWidgets('a cost\'s name in the other languages is saved; one left empty is not', (tester) async {
    final b = seededChurch();
    b.auth.operators.add('pastor');
    b.fundingCosts = const [_cloud];
    await pumpApp(tester, b);
    await go(tester, '/admin/funding');

    await tester.tap(find.text('雲端'));
    await settle(tester);
    await tester.tap(find.byKey(const Key('costNamesOther')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('costName-en')), ' Cloud hosting ');
    await tester.enterText(find.byKey(const Key('costName-ja')), 'クラウド');
    await tester.tap(find.text('儲存').last);
    await settle(tester);
    expect(b.fundingCosts.single.names, {AppLanguage.en: 'Cloud hosting', AppLanguage.ja: 'クラウド'});

    await tester.tap(find.text('雲端'));
    await settle(tester);
    expect(find.text('已填 2 種'), findsOneWidget, reason: 'opened again, the row counts what was saved');
    await tester.tap(find.byKey(const Key('costNamesOther')));
    await settle(tester);
    expect(find.text('Cloud hosting'), findsOneWidget, reason: 'opened again, it shows what was saved');
    await tester.enterText(find.byKey(const Key('costName-ja')), '');
    await tester.tap(find.text('儲存').last);
    await settle(tester);
    expect(b.fundingCosts.single.names, {AppLanguage.en: 'Cloud hosting'});
  });

  testWidgets('the cost sheet keeps the other languages folded: amount and period stay on the first screen', (
    tester,
  ) async {
    final b = seededChurch();
    b.auth.operators.add('pastor');
    b.fundingCosts = const [
      CostItem(
        name: '雲端',
        names: {AppLanguage.en: 'Cloud', AppLanguage.ja: 'クラウド', AppLanguage.ko: '클라우드'},
        amount: 300,
        currency: Currency.twd,
        per: CostPeriod.month,
      ),
    ];
    await pumpApp(tester, b);
    tester.view.physicalSize = const Size(390 * 3, 852 * 3);
    await go(tester, '/admin/funding');
    await tester.tap(find.text('雲端'));
    await settle(tester);

    final others = [
      for (final l in AppLanguage.values)
        if (l != AppLanguage.zhHant) l,
    ];
    expect(others, hasLength(8));
    expect(find.text('已填 3 種'), findsOneWidget);
    for (final l in others) {
      expect(find.byKey(Key('costName-${l.tag}')), findsNothing);
    }
    // 852 tall: the amount, the period and the delete button are all in view.
    for (final f in [find.byKey(const Key('costAmount')), find.text('一次性'), find.text('刪除').last]) {
      expect(f, findsOneWidget);
      expect(tester.getBottomLeft(f).dy, lessThan(852));
    }

    await tester.tap(find.byKey(const Key('costNamesOther')));
    await settle(tester);
    for (final l in others) {
      expect(find.byKey(Key('costName-${l.tag}')), findsOneWidget);
    }
    await tester.tap(find.byKey(const Key('costNamesOther')));
    await settle(tester);
    for (final l in others) {
      expect(find.byKey(Key('costName-${l.tag}')), findsNothing);
    }
  });

  testWidgets('all eight other-language names are saved even when the row is folded', (tester) async {
    final b = seededChurch();
    b.auth.operators.add('pastor');
    b.fundingCosts = const [_cloud];
    await pumpApp(tester, b);
    tester.view.physicalSize = const Size(390 * 3, 852 * 3);
    await go(tester, '/admin/funding');
    await tester.tap(find.text('雲端'));
    await settle(tester);
    expect(find.text('已填 0 種'), findsOneWidget);

    await tester.tap(find.byKey(const Key('costNamesOther')));
    await settle(tester);
    final others = [
      for (final l in AppLanguage.values)
        if (l != AppLanguage.zhHant) l,
    ];
    // The fields below the screen are built as the sheet scrolls to them.
    final sheet = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last;
    for (final l in others) {
      final field = find.byKey(Key('costName-${l.tag}'));
      await tester.scrollUntilVisible(field, 80, scrollable: sheet);
      await tester.enterText(field, 'n-${l.tag}');
    }
    await tester.drag(sheet, const Offset(0, 1500));
    await settle(tester);
    await tester.tap(find.byKey(const Key('costNamesOther')));
    await settle(tester);
    expect(find.byKey(Key('costName-${others.first.tag}')), findsNothing);
    expect(find.text('已填 8 種'), findsOneWidget);
    await tester.tap(find.text('儲存').last);
    await settle(tester);
    expect(b.fundingCosts.single.names, {for (final l in others) l: 'n-${l.tag}'});
  });

  for (final lang in [AppLanguage.en, AppLanguage.de, AppLanguage.es, AppLanguage.ptPt, AppLanguage.it]) {
    testWidgets('the cost sheet\'s folded row fits at 2x text in ${lang.tag}', (tester) async {
      final b = seededChurch();
      b.auth.operators.add('pastor');
      b.fundingCosts = const [_cloud];
      await pumpApp(tester, b, deviceLocales: [lang.locale], textScale: 2);
      tester.view.physicalSize = const Size(390 * 3, 852 * 3);
      await go(tester, '/admin/funding');
      await tester.tap(find.text('雲端').first);
      await settle(tester);

      expect(tester.takeException(), isNull);
      final l10n = lookupL10n(lang.locale);
      final row = tester.getRect(find.byKey(const Key('costNamesOther')));
      expect(row.right, lessThanOrEqualTo(390 + 16), reason: 'the row stays on the screen');
      for (final f in [find.byKey(const Key('costAmount')), find.text(l10n.costPerOnce)]) {
        expect(f, findsOneWidget);
        expect(tester.getBottomLeft(f).dy, lessThan(852), reason: 'amount and period stay on the first screen');
      }
    });
  }

  testWidgets('the back office warms up its stats and costs as it opens', (tester) async {
    final b = seededChurch();
    b.auth.operators.add('pastor');
    await pumpApp(tester, b);
    await go(tester, '/admin');
    expect(b.warmedUp, contains(WarmUp.backOffice));
  });
  testWidgets('saved, but not read back: the costs say so and wait for a retry before another change', (tester) async {
    final b = seededChurch();
    b.auth.operators.add('pastor');
    b.fundingCosts = const [_cloud];
    await pumpApp(tester, b);
    await go(tester, '/admin/funding');

    await tester.tap(find.text('雲端'));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('costAmount')), '400');
    final held = b.backOfficeReadsHeld = Completer();
    await tester.tap(find.text('儲存').last);
    await settle(tester);
    held.completeError(const CloudException(CloudErrorCode.unavailable));
    b.backOfficeReadsHeld = null;
    await settle(tester);
    expect(b.fundingCosts.single.amount, 400);
    expect(find.textContaining('顯示上次的資料'), findsOneWidget);
    await tester.tap(find.text('雲端'));
    await settle(tester);
    expect(find.text('費用項目'), findsNothing, reason: 'a change from an out-of-date list would undo the save');

    await tester.tap(find.text('重試'));
    await settle(tester);
    expect(find.textContaining('顯示上次的資料'), findsNothing);
    await tester.tap(find.text('雲端'));
    await settle(tester);
    expect(find.text('費用項目'), findsOneWidget);
  });

  Future<void> openGrace(WidgetTester tester, MemoryBackend b) async {
    b.auth.operators.add('pastor');
    await pumpApp(tester, b);
    await go(tester, '/admin');
    await tester.tap(find.text('恩典堂'));
    await settle(tester);
  }

  /// The row of [name]: its button says what a tap on it does.
  Finder button(String name, String label) =>
      find.descendant(of: find.widgetWithText(ListRow, name), matching: find.widgetWithText(TextButton, label));

  testWidgets('設為管理員 shows at once and goes through in the background; 復原 takes it back', (tester) async {
    final b = seededChurch();
    await openGrace(tester, b);
    expect(button('李美玉', '設為管理員'), findsOneWidget);

    final held = b.adminChangeHeld = Completer();
    await tester.tap(button('李美玉', '設為管理員'));
    await tester.pump();
    expect(button('李美玉', '取消管理員'), findsOneWidget, reason: 'shown before the backend answers');
    expect(find.text('已把「李美玉」設為管理員'), findsOneWidget);
    expect(b.memberOf('grace', 'mei')!.isAdmin, isFalse);
    held.complete();
    b.adminChangeHeld = null;
    await settle(tester);
    expect(b.memberOf('grace', 'mei')!.isAdmin, isTrue);
    expect(button('李美玉', '取消管理員'), findsOneWidget);

    await tester.tap(find.text('復原'));
    await settle(tester);
    expect(b.memberOf('grace', 'mei')!.isAdmin, isFalse);
    expect(button('李美玉', '設為管理員'), findsOneWidget);
  });

  testWidgets('取消管理員 takes an admin off; the only admin has no such button', (tester) async {
    final b = seededChurch();
    await openGrace(tester, b);
    expect(button('王牧師', '取消管理員'), findsNothing, reason: 'a church keeps one admin');

    await tester.tap(button('李美玉', '設為管理員'));
    await settle(tester);
    await tester.tap(button('王牧師', '取消管理員'));
    await settle(tester);
    expect(b.memberOf('grace', 'pastor')!.isAdmin, isFalse);
    expect(find.text('已取消「王牧師」的管理員'), findsOneWidget);
    expect(button('李美玉', '取消管理員'), findsNothing);
  });

  testWidgets(
    '復原 of 取消管理員, even before it is through, gives back what was taken: a 牧者 from before 2026-12-01 keeps being one',
    (
      tester,
    ) async {
      final b = seededChurch(
        extra: const [
          Member(uid: 'lin', name: '林牧師', role: Role.admin, identities: [PastorIdentity(null)]),
        ],
      );
      await openGrace(tester, b);

      final held = b.adminChangeHeld = Completer();
      await tester.tap(button('林牧師', '取消管理員'));
      await settle(tester);
      await tester.tap(find.text('復原'));
      await settle(tester);
      expect(button('林牧師', '取消管理員'), findsOneWidget);
      held.complete();
      b.adminChangeHeld = null;
      await settle(tester);
      expect(b.memberOf('grace', 'lin')!.identities, [const AdminIdentity(), const PastorIdentity(null)]);
    },
  );

  group('復原 of 取消管理員 whose answer was lost', () {
    const lin = Member(uid: 'lin', name: '林牧師', role: Role.admin, identities: [PastorIdentity(null)]);

    /// 復原 tapped while 取消管理員 is on its way, whose answer never comes;
    /// [through]: it was done all the same.
    Future<MemoryBackend> undone(WidgetTester tester, {required bool through}) async {
      final b = seededChurch(extra: const [lin]);
      await openGrace(tester, b);
      final held = b.adminChangeHeld = Completer();
      await tester.tap(button('林牧師', '取消管理員'));
      await settle(tester);
      await tester.tap(find.text('復原'));
      await settle(tester);
      if (through) {
        b.members['grace']!['lin'] = lin.withIdentities([
          for (final i in lin.identities)
            if (!i.makesAdmin) i,
        ]);
      }
      b.adminChangeHeld = null;
      held.completeError(const CloudException(CloudErrorCode.unavailable));
      await settle(tester);
      return b;
    }

    testWidgets('makes them admin again when it went through', (tester) async {
      final b = await undone(tester, through: true);
      expect(b.memberOf('grace', 'lin')!.identities, [const AdminIdentity(), const PastorIdentity(null)]);
      expect(find.text('已復原'), findsOneWidget);
    });

    testWidgets('has nothing to give back when it did not', (tester) async {
      final b = await undone(tester, through: false);
      expect(b.memberOf('grace', 'lin')!.isAdmin, isTrue);
      expect(button('林牧師', '取消管理員'), findsOneWidget);
    });
  });

  group('復原 once the page of the church is left', () {
    const lin = Member(uid: 'lin', name: '林牧師', role: Role.admin, identities: [PastorIdentity(null)]);

    Future<void> leave(WidgetTester tester) async {
      Navigator.of(tester.element(find.widgetWithText(ListRow, '李美玉'))).pop();
      await settle(tester);
      expect(find.text('設為管理員'), findsNothing, reason: 'its page is gone');
    }

    testWidgets('of 設為管理員 takes it back', (tester) async {
      final b = seededChurch();
      await openGrace(tester, b);
      await tester.tap(button('李美玉', '設為管理員'));
      await settle(tester);
      await leave(tester);
      expect(b.memberOf('grace', 'mei')!.isAdmin, isTrue);
      await tester.tap(find.text('復原'));
      await settle(tester);
      expect(b.memberOf('grace', 'mei')!.isAdmin, isFalse);
      expect(find.text('已復原'), findsOneWidget);
    });

    testWidgets('of 取消管理員 gives back what was taken, a 牧者 too', (tester) async {
      final b = seededChurch(extra: const [lin]);
      await openGrace(tester, b);
      await tester.tap(button('林牧師', '取消管理員'));
      await settle(tester);
      await leave(tester);
      await tester.tap(find.text('復原'));
      await settle(tester);
      expect(b.memberOf('grace', 'lin')!.identities, [const AdminIdentity(), const PastorIdentity(null)]);
      expect(find.text('已復原'), findsOneWidget);
    });

    testWidgets('shows on the page opened again', (tester) async {
      final b = seededChurch();
      await openGrace(tester, b);
      await tester.tap(button('李美玉', '設為管理員'));
      await settle(tester);
      await leave(tester);
      await tester.tap(find.text('恩典堂'));
      await settle(tester);
      expect(button('李美玉', '取消管理員'), findsOneWidget);
      await tester.tap(find.text('復原'));
      await settle(tester);
      expect(b.memberOf('grace', 'mei')!.isAdmin, isFalse);
      expect(button('李美玉', '設為管理員'), findsOneWidget);
    });

    testWidgets('that the backend refuses says so', (tester) async {
      final b = seededChurch();
      await openGrace(tester, b);
      await tester.tap(button('李美玉', '設為管理員'));
      await settle(tester);
      await leave(tester);
      b.setOnline(false);
      await tester.tap(find.text('復原'));
      await settle(tester);
      expect(b.memberOf('grace', 'mei')!.isAdmin, isTrue);
      expect(find.text('已復原'), findsNothing);
      expect(find.text('復原失敗，請再試一次'), findsOneWidget);
    });
  });

  testWidgets('復原 refused with the page open puts the row back, saying so', (tester) async {
    final b = seededChurch();
    await openGrace(tester, b);
    await tester.tap(button('李美玉', '設為管理員'));
    await settle(tester);
    b.setOnline(false);
    await tester.tap(find.text('復原'));
    await settle(tester);
    expect(button('李美玉', '取消管理員'), findsOneWidget);
    expect(find.text('已復原'), findsNothing);
    expect(find.text('復原失敗，請再試一次'), findsOneWidget);
  });

  testWidgets('a change the backend refuses goes back, saying why', (tester) async {
    final b = seededChurch();
    await openGrace(tester, b);
    b.setOnline(false);
    await tester.tap(button('李美玉', '設為管理員'));
    await settle(tester);
    expect(b.memberOf('grace', 'mei')!.isAdmin, isFalse);
    expect(button('李美玉', '設為管理員'), findsOneWidget);
    expect(find.text('離線中，連線後才能儲存'), findsOneWidget);
  });

  testWidgets('deleted churches stay out of the list, and a search still finds them', (tester) async {
    final b = seededChurch();
    b.auth.operators.add('pastor');
    b.addChurch('舊教會', status: ChurchStatus.deleted);
    await pumpApp(tester, b);
    await go(tester, '/admin');
    expect(find.text('恩典堂'), findsOneWidget);
    expect(find.text('舊教會'), findsNothing);

    await tester.enterText(find.byType(TextField), '舊');
    await settle(tester);
    expect(find.text('舊教會'), findsOneWidget);
  });

  testWidgets('the list is newest first, 50 at a time, with how many there are; 顯示更多 shows the next', (tester) async {
    final b = seededChurch();
    b.auth.operators.add('pastor');
    for (var i = 1; i <= 54; i++) {
      b.addChurch('教會$i', id: 'c$i');
    }
    b.addChurch('舊教會', status: ChurchStatus.deleted);
    await pumpApp(tester, b);
    await go(tester, '/admin');
    expect(find.text('共 55 間'), findsOneWidget);
    expect(find.text('教會54'), findsOneWidget);

    final list = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(find.text('顯示更多'), 500, scrollable: list);
    expect(find.text('教會5'), findsOneWidget);
    expect(find.text('教會4'), findsNothing);
    await tester.tap(find.text('顯示更多'));
    await settle(tester);
    await tester.scrollUntilVisible(find.text('恩典堂'), 500, scrollable: list);
    expect(find.text('教會4'), findsOneWidget);
    expect(find.text('顯示更多'), findsNothing);
    expect(find.text('舊教會'), findsNothing);
  });

  testWidgets('平台後台 opens with my church deleted', (tester) async {
    final b = seededChurch();
    b.auth.operators.add('pastor');
    b.addChurch('活水教會');
    b.churches['grace'] = b.churches['grace']!.copyWith(status: ChurchStatus.deleted);
    await pumpApp(tester, b);
    expect(find.byType(ClosedScreen), findsOneWidget);
    await go(tester, '/admin');
    expect(find.text('共 1 間'), findsOneWidget);
    expect(find.text('活水教會'), findsOneWidget);
  });

  testWidgets('a search waits for typing to pause, as each one reads every church', (tester) async {
    final b = seededChurch();
    b.auth.operators.add('pastor');
    b.addChurch('舊教會', status: ChurchStatus.deleted);
    await pumpApp(tester, b);
    await go(tester, '/admin');
    b.adminSearches.clear();

    for (final typed in ['舊', '舊教']) {
      await tester.enterText(find.byType(TextField), typed);
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(b.adminSearches, isEmpty);
    await settle(tester);
    expect(b.adminSearches, ['舊教']);
    expect(find.text('舊教會'), findsOneWidget);
  });

  testWidgets('a new search shows a spinner, not the last one\'s churches; one that fails says so, with 重試', (
    tester,
  ) async {
    final b = seededChurch();
    b.auth.operators.add('pastor');
    b.addChurch('舊教會', status: ChurchStatus.deleted);
    await pumpApp(tester, b);
    await go(tester, '/admin');

    await tester.enterText(find.byType(TextField), '舊');
    await settle(tester);
    expect(find.text('舊教會'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '恩');
    await tester.pump();
    expect(find.text('舊教會'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await settle(tester);
    expect(find.text('恩典堂'), findsOneWidget);

    b.auth.operators.remove('pastor');
    await tester.enterText(find.byType(TextField), '恩典');
    await settle(tester);
    expect(find.text('恩典堂'), findsNothing);
    expect(find.widgetWithText(ErrorRetry, '重試'), findsOneWidget);
    b.auth.operators.add('pastor');
    await tester.tap(find.text('重試'));
    await settle(tester);
    expect(find.text('恩典堂'), findsOneWidget);
  });

  testWidgets('a church\'s members that cannot be read say so, with 重試', (tester) async {
    final b = seededChurch();
    b.auth.operators.add('pastor');
    await pumpApp(tester, b);
    await go(tester, '/admin');
    b.auth.operators.remove('pastor');
    await tester.tap(find.text('恩典堂'));
    await settle(tester);
    expect(find.widgetWithText(ErrorRetry, '重試'), findsOneWidget);

    b.auth.operators.add('pastor');
    await tester.tap(find.text('重試'));
    await settle(tester);
    expect(button('李美玉', '設為管理員'), findsOneWidget);
  });

  testWidgets("a member's Apple relay address is left out of the list; a real email stays", (tester) async {
    final b = seededChurch();
    final cid = b.churches.keys.single;
    b.members[cid]!['mei'] = const Member(
      uid: 'mei',
      name: '李美玉',
      email: 'q7x2mbd9kz@privaterelay.appleid.com',
    );
    b.members[cid]!['pastor'] = const Member(uid: 'pastor', name: '王牧師', role: Role.admin, email: 'pastor@gmail.com');
    await openGrace(tester, b);
    expect(find.text('李美玉'), findsOneWidget);
    expect(find.textContaining('privaterelay'), findsNothing);
    expect(find.text('pastor@gmail.com'), findsOneWidget);
  });
}
