import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/state/export.dart';
import 'package:martha/data/backend.dart';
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
  moreTests();
  testWidgets('行政也能查看金額 is on at once, and off again if it cannot be', (tester) async {
    final b = withOffering(seededChurch(clock: sundayEvening()));
    await pumpApp(tester, b);
    await go(tester, '/me/offering/settings');
    final sw = find.descendant(of: find.widgetWithText(SwitchRow, '行政也能查看金額'), matching: find.byType(Switch));
    b.writeHeld = Completer();
    await tester.tap(sw);
    await settle(tester);
    expect(tester.widget<Switch>(sw).value, isTrue, reason: 'on at once, the backend not yet answered');

    b.writeHeld!.completeError(const CloudException(CloudErrorCode.unavailable));
    await settle(tester);
    expect(tester.widget<Switch>(sw).value, isFalse);
    expect(b.offeringSettings['grace']!.access.officeSees, isFalse);
    expect(findShownContaining('連不上網路'), findsOneWidget, reason: 'told it was not saved');
  });

  testWidgets('奉獻統計 turned on is on at once, and off again if it cannot be', (tester) async {
    final b = seededChurch(clock: sundayEvening());
    await pumpApp(tester, b);
    await go(tester, '/me/offering');
    final sw = find.descendant(of: find.widgetWithText(SwitchRow, '奉獻統計'), matching: find.byType(Switch));
    b.writeHeld = Completer();
    await tester.tap(sw);
    await settle(tester);
    expect(tester.widget<Switch>(sw).value, isTrue, reason: 'on at once');
    b.writeHeld!.completeError(const CloudException(CloudErrorCode.unavailable));
    await settle(tester);
    expect(tester.widget<Switch>(sw).value, isFalse);
    expect(b.churches['grace']!.offeringSince, isNull);
  });

  testWidgets('誰來填: two people ticked quickly are both saved', (tester) async {
    final b = withOffering(seededChurch(clock: sundayEvening()));
    await pumpApp(tester, b);
    await go(tester, '/me/offering');
    await tester.tap(find.text('誰來填').first);
    await settle(tester);
    b.writeHeld = Completer();
    await tester.tap(find.text('陳志豪').last);
    await tester.pump();
    await tester.tap(find.text('林同工').last);
    await settle(tester);
    b.writeHeld!.complete();
    await settle(tester);
    expect(
      b.offeringFillers['grace']!['service:sunday'],
      unorderedEquals(['mei', 'hao', 'editor']),
    );
  });

  testWidgets('誰來填: a tick that cannot be saved is undone, and said once', (
    tester,
  ) async {
    final b = withOffering(seededChurch(clock: sundayEvening()));
    await pumpApp(tester, b);
    await go(tester, '/me/offering');
    await tester.tap(find.text('誰來填').first);
    await settle(tester);
    final before = find.text('陳志豪').evaluate().length;
    b.writeHeld = Completer();
    await tester.tap(find.text('陳志豪').last);
    await settle(tester);
    b.writeHeld!.completeError(
      const CloudException(CloudErrorCode.unavailable),
    );
    await settle(tester);
    expect(find.text('陳志豪').evaluate().length, before);
    expect(b.offeringFillers['grace']!['service:sunday'], ['mei']);
    expect(findShownContaining('連不上網路'), findsOneWidget);
  });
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
    final addRow = find.widgetWithText(ListRow, '新增類型');
    expect(find.descendant(of: addRow, matching: find.byIcon(Symbols.add_rounded)), findsOneWidget);
    expect(
      find.descendant(of: addRow, matching: find.byType(IconTile)),
      findsNothing,
      reason: 'a plain ＋',
    );
    expect(find.descendant(of: addRow, matching: find.byIcon(Symbols.chevron_right_rounded)), findsNothing);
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
    await pumpApp(tester, b);
    await go(tester, '/me/offering');
    expect(find.text('奉獻設定'), findsNothing, reason: "setting it up is an admin's");
    expect(inRow('10月4日 週日', '未填'), findsOneWidget);
    await tapText(tester, '10月4日 週日');
    await tester.enterText(find.widgetWithText(TextField, '十一奉獻'), '200');
    await tester.pump();
    await tapText(tester, '儲存');
    expect(b.offeringDays['grace']!['service:sunday']![Day(2026, 10, 4)]!.$1.amounts, {'tithe': 20000});
    expect(inRow('10月4日 週日', '已填'), findsOneWidget);
    expect(find.textContaining('200'), findsNothing);
  });

  testWidgets('a filler is listed the last 7 days only, and not the day another filled', (tester) async {
    final b = withOffering(seededChurch(as: staffMei, clock: sundayEvening()));
    b.offeringDays['grace'] = {
      'service:sunday': {
        Day(2026, 9, 27): (const OfferingDay(amounts: {'tithe': 555500}), 'editor'),
        Day(2026, 10, 4): (const OfferingDay(amounts: {'tithe': 9000}), 'editor'),
      },
    };
    await pumpApp(tester, b);
    await go(tester, '/me/offering');
    expect(find.text('9月27日 週日'), findsNothing, reason: 'a week ago is out of her days');
    expect(find.text('10月4日 週日'), findsNothing, reason: "another's day is not hers: not listed");
    expect(find.textContaining('9,000'), findsNothing, reason: 'no amount for a filler');
  });

  testWidgets('a church that kept 100 types, few of them in use, is told 100 and not 20', (tester) async {
    final b = withOffering(seededChurch(clock: sundayEvening()));
    b.offeringSettings['grace'] = OfferingSettings(
      categories: [
        for (var i = 0; i < 100; i++) OfferingCategory(id: 't$i', name: '類型$i', order: i, removed: i >= 5),
      ],
      currency: OfferingCurrency.twd,
      access: const OfferingAccess(officeSees: false),
    );
    await pumpApp(tester, b);
    await go(tester, '/me/offering');
    await tapText(tester, '奉獻設定');
    await tapText(tester, '新增類型');
    expect(find.text('奉獻類型最多 100 個'), findsOneWidget);
    expect(find.text('奉獻類型最多 20 個'), findsNothing);
  });

  testWidgets('a viewer is listed the four weeks, not only the last 7 days', (tester) async {
    final b = withOffering(seededChurch(clock: sundayEvening()));
    b.churches['grace'] = b.churches['grace']!.copyWith(offeringSince: () => Day(2026, 8, 1));
    for (final d in [Day(2026, 9, 6), Day(2026, 9, 13)]) {
      b.rosters['grace']![Roster.idFor('sunday', d)] = Roster(type: 'sunday', day: d, duties: const []);
    }
    await pumpApp(tester, b);
    await go(tester, '/me/offering');
    expect(find.text('9月13日 週日'), findsOneWidget);
    expect(find.text('9月6日 週日'), findsNothing, reason: 'four weeks, not five');
  });

  testWidgets('no day before 奉獻統計 came on is listed', (tester) async {
    final b = withOffering(seededChurch(clock: sundayEvening()));
    b.churches['grace'] = b.churches['grace']!.copyWith(offeringSince: () => Day(2026, 9, 28));
    await pumpApp(tester, b);
    await go(tester, '/me/offering');
    expect(find.text('10月4日 週日'), findsOneWidget);
    expect(find.text('9月27日 週日'), findsNothing);
  });

  testWidgets('行政 with the switch off fills in like a filler: every service, no amount, no 統計', (tester) async {
    final b = withOffering(seededChurch(as: office, clock: sundayEvening(), extra: const [office]));
    await pumpApp(tester, b);
    await go(tester, '/me/offering');
    expect(find.text('統計'), findsNothing);
    expect(find.text('奉獻設定'), findsNothing);
    expect(inRow('10月4日 週日', '未填'), findsOneWidget);
    await tapText(tester, '10月4日 週日');
    await tester.enterText(find.widgetWithText(TextField, '十一奉獻'), '70');
    await tester.pump();
    await tapText(tester, '儲存');
    expect(b.offeringDays['grace']!['service:sunday']![Day(2026, 10, 4)]!.$2, 'office');
    expect(find.textContaining('70'), findsNothing);
  });

  testWidgets('a 同工 who fills in nothing has no 奉獻統計 in 設定', (tester) async {
    final b = withOffering(seededChurch(as: staffHao, clock: sundayEvening(), extra: const [office]));
    await pumpApp(tester, b);
    await go(tester, '/me');
    expect(find.text('奉獻統計'), findsNothing);
    await go(tester, '/me/offering');
    expect(find.text('10月4日 週日'), findsNothing, reason: 'no page for who has no part in it');
  });

  testWidgets('行政 sees the amounts once the admin lets them', (tester) async {
    final b = withOffering(seededChurch(as: office, clock: sundayEvening(), extra: const [office]), officeSees: true);
    b.churches['grace'] = b.churches['grace']!.copyWith(offeringSince: () => Day(2026, 9, 1));
    b.rosters['grace']![Roster.idFor('sunday', Day(2026, 9, 27))] = Roster(
      type: 'sunday',
      day: Day(2026, 9, 27),
      duties: const [],
    );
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

class _Saver implements FileSaver {
  final files = <(String, Uint8List, String)>[];

  @override
  Future<bool> save(String name, Uint8List bytes, String mimeType) async {
    files.add((name, bytes, mimeType));
    return true;
  }
}

const thanks = OfferingCategory(id: 'thanks', name: '感恩', order: 1);

void moreTests() {
  testWidgets('a filler opens a day she filled: her amounts are there, and she changes them', (tester) async {
    final b = withOffering(seededChurch(as: staffMei, clock: sundayEvening()));
    b.offeringDays['grace'] = {
      'service:sunday': {
        Day(2026, 10, 4): (const OfferingDay(amounts: {'tithe': 20000}, confirmedBy: '王弟兄'), 'mei'),
      },
    };
    await pumpApp(tester, b);
    await go(tester, '/me/offering');
    await tapText(tester, '10月4日 週日');
    expect(tester.widget<TextField>(find.widgetWithText(TextField, '十一奉獻')).controller!.text, '200');
    expect(find.text('王弟兄'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, '十一奉獻'), '300');
    await tester.pump();
    await tapText(tester, '儲存');
    expect(b.offeringDays['grace']!['service:sunday']![Day(2026, 10, 4)]!.$1.amounts, {'tithe': 30000});
  });

  testWidgets('named a filler while the page is open, she sees the days without opening it again', (tester) async {
    final b = seededChurch(as: staffMei, clock: sundayEvening());
    withOffering(b);
    b.offeringFillers['grace'] = {};
    await pumpApp(tester, b);
    await go(tester, '/me/offering');
    expect(find.text('10月4日 週日'), findsNothing);
    b.offeringFillers['grace'] = {
      'service:sunday': ['mei'],
    };
    b.notify();
    await settle(tester);
    expect(find.text('10月4日 週日'), findsOneWidget);
  });

  testWidgets('首頁 asks a filler for the meetings of the week not filled in, and takes the row away once filled', (
    tester,
  ) async {
    final b = withOffering(seededChurch(as: staffMei, clock: sundayEvening()));
    await pumpApp(tester, b);
    await go(tester, '/home');
    expect(find.text('填寫奉獻'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.ancestor(of: find.text('填寫奉獻'), matching: find.byType(ListSection)),
        matching: find.text('主日崇拜'),
      ),
    );
    await settle(tester);
    await tester.enterText(find.widgetWithText(TextField, '十一奉獻'), '100');
    await tester.pump();
    await tapText(tester, '儲存');
    expect(b.offeringDays['grace']!['service:sunday']![Day(2026, 10, 4)]!.$1.amounts, {'tithe': 10000});
    expect(find.text('填寫奉獻'), findsNothing);
  });

  testWidgets('no 填寫奉獻 on 首頁 for who is no filler, nor while it is off', (tester) async {
    final b = withOffering(seededChurch(as: staffHao, clock: sundayEvening()));
    await pumpApp(tester, b);
    await go(tester, '/home');
    expect(find.text('填寫奉獻'), findsNothing);
  });

  testWidgets('奉獻提醒 is a switch for a filler, and not for who fills in nothing', (tester) async {
    final b = withOffering(seededChurch(as: staffMei, clock: sundayEvening()));
    await pumpApp(tester, b);
    await go(tester, '/me/notifications');
    expect(find.text('奉獻提醒'), findsOneWidget);
    await tester.tap(find.text('奉獻提醒'));
    await settle(tester);
    expect(b.members['grace']!['mei']!.mutedNotifications, {NotificationKind.offering});
  });

  testWidgets('no 奉獻提醒 for a 同工 who is no filler', (tester) async {
    final b = withOffering(seededChurch(as: staffHao, clock: sundayEvening()));
    await pumpApp(tester, b);
    await go(tester, '/me/notifications');
    expect(find.text('奉獻提醒'), findsNothing);
  });

  testWidgets('an admin renames a type, and takes one away: it stays for what was counted, out of the sheet', (
    tester,
  ) async {
    final b = withOffering(seededChurch(clock: sundayEvening()));
    b.offeringSettings['grace'] = b.offeringSettings['grace']!.copyWith(categories: const [tithe, thanks]);
    await pumpApp(tester, b);
    await go(tester, '/me/offering/settings');
    await tapText(tester, '十一奉獻');
    await tester.enterText(find.byType(TextField), '什一');
    await tester.pump();
    await tapText(tester, '儲存');
    expect(b.offeringSettings['grace']!.categories.map((c) => c.name), ['什一', '感恩']);

    await tester.tap(find.byTooltip('刪除').last);
    await settle(tester);
    final left = b.offeringSettings['grace']!.categories;
    expect(left.map((c) => (c.id, c.removed)), [('tithe', false), ('thanks', true)]);
    expect(find.text('感恩'), findsNothing, reason: 'out of the types it lists');

    await go(tester, '/me/offering');
    await tapText(tester, '10月4日 週日');
    expect(find.widgetWithText(TextField, '什一'), findsOneWidget);
    expect(find.widgetWithText(TextField, '感恩'), findsNothing);
  });

  testWidgets('holding a type and dragging it puts it in another order', (tester) async {
    final b = withOffering(seededChurch(clock: sundayEvening()));
    b.offeringSettings['grace'] = b.offeringSettings['grace']!.copyWith(categories: const [tithe, thanks]);
    await pumpApp(tester, b);
    await go(tester, '/me/offering/settings');
    await dragRow(tester, '感恩', -1);
    expect(b.offeringSettings['grace']!.categories.map((c) => c.id), ['thanks', 'tithe']);
    expect(b.offeringSettings['grace']!.categories.map((c) => c.order), [0, 1]);
  });

  group('統計', () {
    MemoryBackend withWeeks(MemoryBackend b) {
      b.offeringSettings['grace'] = b.offeringSettings['grace']!.copyWith(
        categories: const [
          tithe,
          OfferingCategory(id: 'thanks', name: '感恩', order: 1, removed: true),
        ],
      );
      b.offeringDays['grace'] = {
        'service:sunday': {
          Day(2026, 10, 4): (const OfferingDay(amounts: {'tithe': 100000, 'thanks': 50000}), 'mei'),
          Day(2026, 9, 27): (const OfferingDay.none(), 'mei'),
          Day(2026, 9, 20): (const OfferingDay(amounts: {'tithe': 25050}), 'hao'),
        },
      };
      return b;
    }

    testWidgets(
      'the last six weeks a bar each, the total, and each type with its share; a taken-away type by its name',
      (
        tester,
      ) async {
        final b = withWeeks(withOffering(seededChurch(clock: sundayEvening())));
        await pumpApp(tester, b);
        await go(tester, '/me/offering');
        await tapText(tester, '統計');
        expect(find.text('近 6 週'), findsOneWidget);
        for (final start in ['08-24', '08-31', '09-07', '09-14', '09-21', '09-28']) {
          expect(find.byKey(ValueKey('offering-bar-2026-$start')), findsOneWidget);
        }
        expect(inRow('合計', 'NT\$1,750.50'), findsOneWidget);
        expect(find.text('NT\$1,250.50 · 71%'), findsOneWidget);
        expect(inRow('感恩', 'NT\$500 · 29%'), findsOneWidget);
      },
    );

    testWidgets('匯出 shares 奉獻.csv: a row a type counted, with who filled it in', (tester) async {
      final b = withWeeks(withOffering(seededChurch(clock: sundayEvening())));
      final saver = _Saver();
      await pumpApp(tester, b, overrides: [fileSaverProvider.overrideWithValue(saver)]);
      await go(tester, '/me/offering/stats');
      await tapText(tester, '匯出');
      final (name, bytes, mime) = saver.files.single;
      expect(name, '奉獻.csv');
      expect(mime, 'text/csv');
      expect(bytes.take(3), [0xEF, 0xBB, 0xBF]);
      expect(
        utf8.decode(bytes),
        '日期,聚會,類型,金額,填寫人\r\n'
        '2026-09-20,主日崇拜,十一奉獻,250.50,陳志豪\r\n'
        '2026-09-27,主日崇拜,沒收奉獻,,李美玉\r\n'
        '2026-10-04,主日崇拜,十一奉獻,1000,李美玉\r\n'
        '2026-10-04,主日崇拜,感恩,500,李美玉\r\n',
      );
    });

    testWidgets('依月 and 依年 turn the bars over twelve months and five years', (tester) async {
      final b = withWeeks(withOffering(seededChurch(clock: sundayEvening())));
      await pumpApp(tester, b);
      await go(tester, '/me/offering/stats');
      await tester.tap(find.byKey(const ValueKey('offering-period')));
      await settle(tester);
      await tester.tap(find.text('依月').last);
      await settle(tester);
      expect(find.byKey(const ValueKey('offering-bar-2025-11-01')), findsOneWidget);
      expect(find.byKey(const ValueKey('offering-bar-2026-10-01')), findsOneWidget);
      expect(find.byKey(const ValueKey('offering-bar-2025-10-01')), findsNothing);
      expect(inRow('合計', 'NT\$1,750.50'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('offering-period')));
      await settle(tester);
      await tester.tap(find.text('依年').last);
      await settle(tester);
      expect(find.byKey(const ValueKey('offering-bar-2022-01-01')), findsOneWidget);
      expect(find.byKey(const ValueKey('offering-bar-2026-01-01')), findsOneWidget);
    });

    testWidgets('a deleted service stays counted, in 統計 and in the CSV, as 已刪除的聚會', (tester) async {
      final b = withWeeks(withOffering(seededChurch(clock: sundayEvening())));
      final now = b.services['grace']!;
      b.services['grace'] = ServiceSettings(services: now.services, ids: [...now.ids, 'gone']);
      b.offeringDays['grace']!['service:gone'] = {
        Day(2026, 10, 4): (const OfferingDay(amounts: {'tithe': 30000}), 'mei'),
      };
      final saver = _Saver();
      await pumpApp(tester, b, overrides: [fileSaverProvider.overrideWithValue(saver)]);
      await go(tester, '/me/offering/stats');
      expect(inRow('合計', 'NT\$2,050.50'), findsOneWidget, reason: '1,750.50 and the 300 of the deleted one');
      await tapText(tester, '匯出');
      final csv = utf8.decode(saver.files.single.$2);
      expect(csv, contains('2026-10-04,已刪除的聚會,十一奉獻,300,李美玉\r\n'));
    });

    testWidgets('a filler has no 統計, and no page for it', (tester) async {
      final b = withWeeks(withOffering(seededChurch(as: staffMei, clock: sundayEvening())));
      await pumpApp(tester, b);
      await go(tester, '/me/offering');
      expect(find.text('統計'), findsNothing);
      await go(tester, '/me/offering/stats');
      expect(find.text('近 6 週'), findsNothing);
      expect(find.text('匯出'), findsNothing);
    });
  });
}

/// [text] in the row titled [title].
Finder inRow(String title, String text) => find.descendant(
  of: find.ancestor(of: find.text(title), matching: find.byType(ListRow)),
  matching: find.text(text),
);
