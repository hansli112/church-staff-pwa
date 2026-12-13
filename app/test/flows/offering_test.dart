import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/offering.dart';

import '../support/harness.dart';
import '../support/seed.dart';

// 奉獻統計 (#135). 主日崇拜 meets on Sundays; it is Sunday 10/4, 21:30.

DateTime Function() sundayEvening() =>
    () => ChurchTimeZone.taipei.instantOf(DateTime.utc(2026, 10, 4, 21, 30));

const tithe = OfferingCategory(id: 'tithe', name: '十一奉獻');

/// [b] with 奉獻統計 on since 10/1, one type, and 李美玉 filling in 主日崇拜's.
MemoryBackend withOffering(MemoryBackend b, {bool officeSees = false}) {
  b.churches['grace'] = b.churches['grace']!.copyWith(offeringSince: () => Day(2026, 10, 1));
  b.offeringSettings['grace'] = OfferingSettings(
    categories: const [tithe],
    currency: OfferingCurrency.twd,
    access: OfferingAccess(officeSees: officeSees),
  );
  b.offeringFillers['grace'] = {
    'service:sunday': ['mei'],
  };
  return b;
}

Future<void> go(WidgetTester tester, String path) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
  await settle(tester);
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await settle(tester);
}

void main() {
  testWidgets('an admin turns 奉獻統計 on, sets a type, and fills in Sunday', (tester) async {
    final b = seededChurch(clock: sundayEvening());
    await pumpApp(tester, b);
    await go(tester, '/me');
    await tester.scrollUntilVisible(find.text('奉獻統計'), 200, scrollable: find.byType(Scrollable).last);
    expect(find.text('未開啟'), findsWidgets);
    await tapText(tester, '奉獻統計');
    await tester.tap(find.byType(Switch));
    await settle(tester);
    expect(b.churches['grace']!.offeringSince, Day(2026, 10, 4));

    await tapText(tester, '奉獻設定');
    await tapText(tester, '新增類型');
    await tester.enterText(find.byType(TextField), '十一奉獻');
    await tester.pump();
    await tapText(tester, '儲存');
    final types = b.offeringSettings['grace']!.categories;
    expect(types.map((c) => c.name), ['十一奉獻']);

    await go(tester, '/me/offering');
    await tapText(tester, '10月4日 週日');
    await tester.enterText(find.widgetWithText(TextField, '十一奉獻'), '1,000');
    await tester.pump();
    await tapText(tester, '儲存');
    final day = b.offeringDays['grace']!['service:sunday']![Day(2026, 10, 4)]!.$1;
    expect(day.amounts, {types.single.id: 100000}, reason: 'in minor units: 1,000 dollars');
    expect(find.text('NT\$1,000'), findsOneWidget, reason: 'an admin sees the amount');
  });

  testWidgets('a filler sees only whether it is filled in, never an amount, and fills in her own', (tester) async {
    final b = withOffering(seededChurch(as: staffMei, clock: sundayEvening()));
    b.offeringDays['grace'] = {
      'service:sunday': {
        Day(2026, 9, 27): (const OfferingDay(amounts: {'tithe': 555500}), 'editor'),
      },
    };
    await pumpApp(tester, b);
    await go(tester, '/me/offering');
    expect(find.text('奉獻設定'), findsNothing, reason: "setting it up is an admin's");
    expect(find.text('9月27日 週日'), findsOneWidget);
    expect(inRow('9月27日 週日', '已填'), findsOneWidget);
    expect(find.textContaining('5,555'), findsNothing, reason: 'no amount for a filler');
    expect(inRow('10月4日 週日', '未填'), findsOneWidget);
    await tapText(tester, '10月4日 週日');
    await tester.enterText(find.widgetWithText(TextField, '十一奉獻'), '200');
    await tester.pump();
    await tapText(tester, '儲存');
    expect(b.offeringDays['grace']!['service:sunday']![Day(2026, 10, 4)]!.$1.amounts, {'tithe': 20000});
    expect(inRow('10月4日 週日', '已填'), findsOneWidget);
    expect(find.textContaining('200'), findsNothing);
  });

  testWidgets('a 同工 who fills in nothing has no 奉獻統計 in 設定; nor does 行政 with the switch off', (tester) async {
    final b = withOffering(seededChurch(as: staffHao, clock: sundayEvening(), extra: const [office]));
    await pumpApp(tester, b);
    await go(tester, '/me');
    expect(find.text('奉獻統計'), findsNothing);
    await go(tester, '/me/offering');
    expect(find.text('10月4日 週日'), findsNothing, reason: 'no page for who has no part in it');
  });

  testWidgets('行政 sees the amounts once the admin lets them', (tester) async {
    final b = withOffering(seededChurch(as: office, clock: sundayEvening(), extra: const [office]), officeSees: true);
    b.offeringDays['grace'] = {
      'service:sunday': {
        Day(2026, 9, 27): (const OfferingDay(amounts: {'tithe': 555500}), 'editor'),
      },
    };
    await pumpApp(tester, b);
    await go(tester, '/me/offering');
    expect(inRow('9月27日 週日', 'NT\$5,555'), findsOneWidget);
  });
}

/// [text] in the row titled [title].
Finder inRow(String title, String text) => find.descendant(
  of: find.ancestor(of: find.text(title), matching: find.byType(ListRow)),
  matching: find.text(text),
);
