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
import 'package:martha/l10n/app_localizations.dart';
import 'package:martha/state/offering.dart';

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
  layoutTests();
  pauseTests();
  churchSwitchTests();
  testWidgets('行政也能查看金額 is on at once, and off again if it cannot be', (
    tester,
  ) async {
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

  testWidgets('奉獻統計 turned on is on at once, and off again if it cannot be', (
    tester,
  ) async {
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

  testWidgets('負責回報 that cannot be saved goes back, and says so once', (
    tester,
  ) async {
    final b = withOffering(seededChurch(clock: sundayEvening()));
    await pumpApp(tester, b);
    await go(tester, '/me/offering/service/sunday');
    await tapText(tester, '負責回報');
    await tapText(tester, '陳志豪');
    b.writeHeld = Completer();
    await tapText(tester, '完成');
    expect(inRow('負責回報', '李美玉、陳志豪'), findsOneWidget, reason: 'at once');
    b.writeHeld!.completeError(const CloudException(CloudErrorCode.unavailable));
    await settle(tester);
    expect(inRow('負責回報', '李美玉'), findsOneWidget);
    expect(b.offeringFillers['grace']!['service:sunday'], ['mei']);
    expect(findShownContaining('連不上網路'), findsOneWidget);
  });

  testWidgets('an admin turns 奉獻統計 on, sets a type, and fills in Sunday', (
    tester,
  ) async {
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
    await tapText(tester, '主日崇拜');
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
    expect(inRow('主日崇拜', '填寫'), findsOneWidget);
    await tapText(tester, '主日崇拜');
    await tester.enterText(find.widgetWithText(TextField, '十一奉獻'), '200');
    await tester.pump();
    await tapText(tester, '儲存');
    expect(b.offeringDays['grace']!['service:sunday']![Day(2026, 10, 4)]!.$1.amounts, {'tithe': 20000});
    expect(inRow('主日崇拜', '已填'), findsOneWidget);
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
    expect(find.text('主日崇拜'), findsNothing, reason: "a week ago is out of her days, another's day is not hers");
    await tester.tap(find.byTooltip('上一週'), warnIfMissed: false);
    await settle(tester);
    expect(find.text('主日崇拜'), findsNothing);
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

  testWidgets('no day before 奉獻統計 came on is listed, nor a week to turn to', (
    tester,
  ) async {
    final b = withOffering(seededChurch(clock: sundayEvening()));
    b.churches['grace'] = b.churches['grace']!.copyWith(offeringSince: () => Day(2026, 9, 28));
    await pumpApp(tester, b);
    await go(tester, '/me/offering/service/sunday');
    expect(findShown('今天 · 10月4日 週日'), findsOneWidget);
    expect(findShown('9月27日 週日'), findsNothing);
    await go(tester, '/me/offering');
    await tester.tap(find.byTooltip('上一週'), warnIfMissed: false);
    await settle(tester);
    await tester.tap(find.byTooltip('上一週'), warnIfMissed: false);
    await settle(tester);
    expect(findShown('9月27日 – 10月3日'), findsOneWidget);
  });

  testWidgets('行政 with the switch off fills in like a filler: every service, no amount, no 統計', (tester) async {
    final b = withOffering(seededChurch(as: office, clock: sundayEvening(), extra: const [office]));
    await pumpApp(tester, b);
    await go(tester, '/me/offering');
    expect(find.text('統計'), findsNothing);
    expect(find.text('奉獻設定'), findsNothing);
    expect(inRow('主日崇拜', '填寫'), findsOneWidget);
    await tapText(tester, '主日崇拜');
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
    expect(find.text('主日崇拜'), findsNothing, reason: 'no page for who has no part in it');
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
    await go(tester, '/me/offering/service/sunday');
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

  @override
  Future<bool> saveAll(List<(String, Uint8List)> all, String mimeType, {required String title}) async {
    files.addAll([for (final (name, bytes) in all) (name, bytes, mimeType)]);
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
    await tapText(tester, '主日崇拜');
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
    expect(find.text('主日崇拜'), findsNothing);
    b.offeringFillers['grace'] = {
      'service:sunday': ['mei'],
    };
    b.notify();
    await settle(tester);
    expect(find.text('主日崇拜'), findsOneWidget);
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

  testWidgets('no 填寫奉獻 on 首頁 for who is no filler, nor while it is off', (
    tester,
  ) async {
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
    await tapText(tester, '主日崇拜');
    expect(find.widgetWithText(TextField, '什一'), findsOneWidget);
    expect(find.widgetWithText(TextField, '感恩'), findsNothing);
  });

  testWidgets('holding a type and dragging it puts it in another order', (
    tester,
  ) async {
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
      (tester) async {
        final b = withWeeks(withOffering(seededChurch(clock: sundayEvening())));
        await pumpApp(tester, b);
        await go(tester, '/me/offering');
        await tapText(tester, '統計');
        expect(find.text('最近 6 週'), findsOneWidget);
        for (final start in ['08-30', '09-06', '09-13', '09-20', '09-27', '10-04']) {
          expect(find.byKey(ValueKey('stats-bar-2026-$start')), findsOneWidget);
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
      await go(tester, '/me/offering');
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

    testWidgets('依月 and 依年 turn the bars over twelve months and five years', (
      tester,
    ) async {
      final b = withWeeks(withOffering(seededChurch(clock: sundayEvening())));
      await pumpApp(tester, b);
      await go(tester, '/me/offering/stats');
      await tester.tap(find.byKey(const ValueKey('stats-period')));
      await settle(tester);
      await tester.tap(find.text('依月').last);
      await settle(tester);
      expect(find.byKey(const ValueKey('stats-bar-2025-11-01')), findsOneWidget);
      expect(find.byKey(const ValueKey('stats-bar-2026-10-01')), findsOneWidget);
      expect(find.byKey(const ValueKey('stats-bar-2025-10-01')), findsNothing);
      expect(inRow('合計', 'NT\$1,750.50'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('stats-period')));
      await settle(tester);
      await tester.tap(find.text('依年').last);
      await settle(tester);
      expect(find.byKey(const ValueKey('stats-bar-2022-01-01')), findsOneWidget);
      expect(find.byKey(const ValueKey('stats-bar-2026-01-01')), findsOneWidget);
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
      await go(tester, '/me/offering');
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
      expect(find.text('最近 6 週'), findsNothing);
      expect(find.text('匯出'), findsNothing);
    });
  });
}

/// Six types, the most a church is likely to count at once.
const sixTypes = [
  tithe,
  thanks,
  OfferingCategory(id: 'c3', name: '建堂', order: 2),
  OfferingCategory(id: 'c4', name: '宣教', order: 3),
  OfferingCategory(id: 'c5', name: '愛心', order: 4),
  OfferingCategory(id: 'c6', name: '其他', order: 5),
];

/// A 390 wide phone, 844 high.
void narrowPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
}

void layoutTests() {
  group('填寫奉獻', () {
    Future<MemoryBackend> openFilled(WidgetTester tester) async {
      final b = withOffering(seededChurch(clock: sundayEvening()));
      b.offeringDays['grace'] = {
        'service:sunday': {
          Day(2026, 10, 4): (const OfferingDay(amounts: {'tithe': 100000}, confirmedBy: '王弟兄'), 'mei'),
        },
      };
      await pumpApp(tester, b);
      await go(tester, '/me/offering');
      await tapText(tester, '主日崇拜');
      return b;
    }

    final amount = find.widgetWithText(TextField, '十一奉獻');
    final closings = <String, Future<void> Function(WidgetTester)>{
      '取消': (tester) => tapText(tester, '取消'),
      'a back': (tester) async {
        await tester.binding.handlePopRoute();
        await settle(tester);
      },
      'a tap outside': (tester) async {
        await tester.tapAt(const Offset(200, 20));
        await settle(tester);
      },
      'a swipe down': (tester) async {
        await tester.fling(find.text('填寫奉獻'), const Offset(0, 500), 2000);
        await settle(tester);
      },
    };
    for (final MapEntry(key: way, value: close) in closings.entries) {
      testWidgets('changed, $way asks 放棄變更？ first: 繼續編輯 keeps what was typed, 放棄變更 drops it', (tester) async {
        final b = await openFilled(tester);
        await tester.enterText(amount, '2000');
        await tester.pump();
        await close(tester);
        expect(find.text('放棄變更？'), findsOneWidget);
        await tapText(tester, '繼續編輯');
        expect(tester.widget<TextField>(amount).controller!.text, '2,000');
        await close(tester);
        await tapText(tester, '放棄變更');
        expect(amount, findsNothing);
        expect(b.offeringDays['grace']!['service:sunday']![Day(2026, 10, 4)]!.$1.amounts, {'tithe': 100000});
      });

      testWidgets('not changed, $way closes it at once', (tester) async {
        await openFilled(tester);
        await close(tester);
        expect(find.text('放棄變更？'), findsNothing);
        expect(amount, findsNothing);
      });
    }

    testWidgets('確認的人 and an amount taken out are changes; the same amount typed otherwise is not', (tester) async {
      await openFilled(tester);
      Future<void> asks() async {
        await tapText(tester, '取消');
        expect(find.text('放棄變更？'), findsOneWidget);
        await tapText(tester, '繼續編輯');
      }

      await tester.enterText(find.widgetWithText(TextField, '確認的人'), '李姊妹');
      await asks();
      await tester.enterText(find.widgetWithText(TextField, '確認的人'), '王弟兄');
      await tester.enterText(amount, '');
      await asks();
      await tester.enterText(amount, '1000');
      await tapText(tester, '取消');
      expect(find.text('放棄變更？'), findsNothing, reason: '1000 is the 1,000 it had');
      expect(amount, findsNothing);
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('with the keyboard up and six types, everything scrolls into sight above it (text $scale)', (
        tester,
      ) async {
        final b = withOffering(seededChurch(clock: sundayEvening()));
        b.offeringSettings['grace'] = b.offeringSettings['grace']!.copyWith(categories: sixTypes);
        await pumpApp(tester, b, textScale: scale);
        narrowPhone(tester);
        await settle(tester);
        await go(tester, '/me/offering');
        await tester.tap(find.text('主日崇拜'));
        await settle(tester);
        const aboveKeyboard = 844.0 - 336;
        final list = find.ancestor(of: find.byType(TextField).first, matching: find.byType(Scrollable)).first;

        // The keyboard comes up over the field tapped: it moves out from under.
        await tester.tap(find.byType(TextField).at(3));
        tester.view.viewInsets = const FakeViewPadding(bottom: 336 * 3);
        addTearDown(tester.view.resetViewInsets);
        await settle(tester);
        final focused = find.ancestor(
          of: find.byWidgetPredicate((w) => w is EditableText && w.focusNode.hasFocus),
          matching: find.byType(TextField),
        );
        expect(tester.getRect(focused).bottom, lessThanOrEqualTo(aboveKeyboard), reason: 'the focused field');

        // From the top, down to the last.
        tester.state<ScrollableState>(list).position.jumpTo(0);
        await settle(tester);
        for (final what in [
          for (final t in sixTypes) find.widgetWithText(TextField, t.name),
          findShown('合計').last,
          find.widgetWithText(TextField, '確認的人'),
        ]) {
          await tester.scrollUntilVisible(what, 60, scrollable: list);
          await settle(tester);
          final box = tester.getRect(what);
          final shown = tester.getRect(list);
          expect(shown.bottom, lessThanOrEqualTo(aboveKeyboard), reason: 'the list ends at the keyboard');
          if (box.bottom > shown.bottom) {
            await tester.drag(list, Offset(0, shown.bottom - box.bottom - 24));
            await settle(tester);
          }
          expect(tester.getRect(what).bottom, lessThanOrEqualTo(aboveKeyboard), reason: '$what');
        }
      });
    }

    testWidgets('確認的人 counts its letters only near the most it takes', (
      tester,
    ) async {
      await openFilled(tester);
      final by = find.widgetWithText(TextField, '確認的人');
      expect(find.text('3/40'), findsNothing);
      await tester.enterText(by, '王' * 32);
      await tester.pump();
      expect(find.text('32/40'), findsOneWidget);
    });
  });

  testWidgets('one sentence of explaining has no full stop, two have one each, in every language', (tester) async {
    for (final locale in L10n.supportedLocales) {
      final l10n = lookupL10n(locale);
      for (final text in [l10n.offeringSub, l10n.offeringWhoSub, l10n.notifOfferingSub]) {
        final stops = RegExp(r'[。.](?=\s|$|[^\s\d])').allMatches(text).length;
        final ends = RegExp(r'[。.]$').hasMatch(text);
        expect(ends, stops > 1, reason: '$locale: $text');
      }
    }
  });

  testWidgets('a type taken away says so, and 復原 puts it back where it was', (
    tester,
  ) async {
    final b = withOffering(seededChurch(clock: sundayEvening()));
    b.offeringSettings['grace'] = b.offeringSettings['grace']!.copyWith(categories: sixTypes);
    await pumpApp(tester, b);
    await go(tester, '/me/offering/settings');
    await tester.tap(find.byTooltip('刪除').at(1));
    await settle(tester);
    expect(find.text('感恩'), findsNothing);
    expect(findShown('已刪除「感恩」'), findsOneWidget);

    // What another admin changed meanwhile stays.
    b.offeringSettings['grace'] = b.offeringSettings['grace']!.copyWith(access: const OfferingAccess(officeSees: true));
    b.notify();
    await settle(tester);
    await tapText(tester, '復原');
    expect(b.offeringSettings['grace']!.categories, sixTypes);
    expect(b.offeringSettings['grace']!.access.officeSees, isTrue);
    expect(find.text('感恩'), findsOneWidget);
  });

  testWidgets('復原 is refused when the types are full again by then', (
    tester,
  ) async {
    final b = withOffering(seededChurch(clock: sundayEvening()));
    b.offeringSettings['grace'] = b.offeringSettings['grace']!.copyWith(categories: const [tithe, thanks]);
    await pumpApp(tester, b);
    await go(tester, '/me/offering/settings');
    await tester.tap(find.byTooltip('刪除').last);
    await settle(tester);
    final now = b.offeringSettings['grace']!;
    b.offeringSettings['grace'] = now.copyWith(
      categories: [
        ...now.categories,
        for (var i = 0; i < 19; i++) OfferingCategory(id: 'n$i', name: '新$i', order: i),
      ],
    );
    b.notify();
    await settle(tester);
    await tapText(tester, '復原');
    expect(findShown('奉獻類型最多 20 個'), findsOneWidget);
    expect(b.offeringSettings['grace']!.active, hasLength(20));
  });

  group('統計\'s bars', () {
    /// The 4th of each month for a year, seven digits each, the latest NT$1,234,567.
    MemoryBackend yearOfMillions() {
      final b = withOffering(seededChurch(clock: sundayEvening()));
      b.offeringDays['grace'] = {
        'service:sunday': {
          for (var i = 0; i < 12; i++)
            Day(2025 + (10 + i) ~/ 12, (10 + i) % 12 + 1, 4): (
              OfferingDay(amounts: {'tithe': 123456700 + (11 - i) * 1000000}),
              'mei',
            ),
        },
      };
      return b;
    }

    final chart = find.byKey(const ValueKey('stats-chart'));
    Finder bar(String start) => find.byKey(ValueKey('stats-bar-$start'));

    Future<void> open(WidgetTester tester, MemoryBackend b, {double scale = 1, String? period}) async {
      await pumpApp(tester, b, textScale: scale);
      narrowPhone(tester);
      await settle(tester);
      await go(tester, '/me/offering/stats');
      if (period == null) return;
      await tester.tap(find.byKey(const ValueKey('stats-period')));
      await settle(tester);
      await tapText(tester, period);
    }

    for (final scale in [1.0, 2.0, 3.0]) {
      for (final period in [null, '依月', '依年']) {
        testWidgets(
          '${period ?? '最近 6 週'}, text $scale: no words cut, shrunk small or run together; bars on one line',
          (tester) async {
            await open(tester, yearOfMillions(), scale: scale, period: period);
            final card = tester.getRect(find.ancestor(of: chart, matching: find.byType(ListSection)));
            final texts = find.descendant(of: chart, matching: find.byType(Text));
            expect(texts, findsWidgets);
            final boxes = <Rect>[];
            for (final e in texts.evaluate()) {
              final box = tester.getRect(find.byWidget(e.widget));
              final said = (e.widget as Text).data!;
              if (said.isEmpty) continue;
              expect(box.left, greaterThanOrEqualTo(card.left), reason: said);
              expect(box.right, lessThanOrEqualTo(card.right), reason: said);
              expect(box.height, greaterThanOrEqualTo(12 * scale * 0.8), reason: '$said is not shrunk to nothing');
              expect(box.height, lessThan(17 * 1.3 * scale * 1.5), reason: '$said is on one line');
              for (final other in boxes) {
                expect(box.deflate(0.5).overlaps(other), isFalse, reason: '$said runs into another');
              }
              boxes.add(box);
            }
            final bars = find.descendant(
              of: chart,
              matching: find.byWidgetPredicate((w) => '${w.key}'.contains('stats-bar-')),
            );
            final bottoms = {for (final e in bars.evaluate()) tester.getRect(find.byWidget(e.widget)).bottom.round()};
            expect(bottoms, hasLength(1), reason: 'bars stand on one line');
          },
        );
      }
    }

    testWidgets('a slow read turns a spinner after a while, not a blank page', (
      tester,
    ) async {
      final read = Day(2026, 10, 4);
      await pumpApp(
        tester,
        withOffering(seededChurch(clock: sundayEvening())),
        overrides: [
          offeringDaysProvider.overrideWith(
            (ref, a) => a.$2.isBefore(read.addDays(-180)) ? const Stream.empty() : Stream.value(const {}),
          ),
        ],
      );
      await go(tester, '/me/offering/stats');
      await tapText(tester, '最近 6 週');
      await tester.tap(find.text('依年').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(DelayedSpinner), findsOneWidget);
      await tester.pump(DelayedSpinner.delay);
      expect(find.byWidgetPredicate((w) => w is CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('the latest with anything given is said over the bars, not the last one empty', (tester) async {
      final b = withOffering(seededChurch(clock: sundayEvening()));
      b.offeringDays['grace'] = {
        'service:sunday': {
          Day(2026, 9, 20): (const OfferingDay(amounts: {'tithe': 20000}), 'mei'),
          Day(2026, 9, 27): (const OfferingDay(amounts: {'tithe': 30000}), 'mei'),
        },
      };
      await open(tester, b);
      expect(find.descendant(of: chart, matching: find.text('NT\$200')), findsNothing);
      expect(find.descendant(of: chart, matching: find.text('NT\$300')), findsOneWidget);
    });

    testWidgets('the latest is said over the bars, and any other tapped or drawn across', (tester) async {
      await open(tester, yearOfMillions(), period: '依月');
      Finder said(String text) => find.descendant(of: chart, matching: find.text(text));
      expect(said('2026年10月'), findsOneWidget);
      expect(said('NT\$1,234,567'), findsOneWidget);
      await tester.tapAt(tester.getCenter(bar('2026-03-01')));
      await settle(tester);
      expect(said('2026年3月'), findsOneWidget);
      expect(said('NT\$1,304,567'), findsOneWidget);
      expect(said('NT\$1,234,567'), findsNothing);

      // A finger drawn along them goes through them.
      await tester.dragFrom(
        tester.getCenter(bar('2026-03-01')),
        tester.getCenter(bar('2026-06-01')) - tester.getCenter(bar('2026-03-01')),
      );
      await settle(tester);
      expect(said('2026年6月'), findsOneWidget);
    });

    testWidgets('each bar is read out: when, and how much', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester, yearOfMillions(), period: '依月');
      expect(
        tester.getSemantics(bar('2026-03-01')),
        isSemantics(label: '2026年3月', value: 'NT\$1,304,567', hasTapAction: true),
      );
      await tester.tap(find.byKey(const ValueKey('stats-period')));
      await settle(tester);
      await tapText(tester, '最近 6 週');
      expect(
        tester.getSemantics(bar('2026-10-04')),
        isSemantics(label: '10月4日 – 10月10日', value: 'NT\$1,234,567'),
      );
      expect(tester.getSemantics(bar('2026-09-13')), isSemantics(label: '9月13日 – 9月19日', value: 'NT\$0'));
      handle.dispose();
    });

    testWidgets('with no type to count, no heading stands over nothing', (
      tester,
    ) async {
      final b = withOffering(seededChurch(clock: sundayEvening()));
      b.offeringSettings['grace'] = b.offeringSettings['grace']!.copyWith(categories: const []);
      await open(tester, b);
      expect(find.text('合計'), findsOneWidget);
      expect(find.text('奉獻類型'), findsNothing);
      expect(tester.getSize(chart).height, lessThan(100), reason: 'nor room kept for bars there are none of');
    });
  });
}

/// [text] in the row titled [title].
Finder inRow(String title, String text) => find.descendant(
  of: find.ancestor(of: findShown(title), matching: find.byType(ListRow)),
  matching: findShown(text),
);

// 各聚會的奉獻統計開關 (#282). Sunday 10/4, with 9/20 and 9/27 met too.

MemoryBackend threeSundays({Member as = pastor, List<Member> extra = const [], List<String> finance = const []}) {
  final b = withOffering(seededChurch(as: as, extra: extra, clock: sundayEvening()));
  b.churches['grace'] = b.churches['grace']!.copyWith(offeringSince: () => Day(2026, 9, 1));
  b.offeringSettings['grace'] = OfferingSettings(
    categories: const [tithe],
    currency: OfferingCurrency.twd,
    access: OfferingAccess(finance: finance),
  );
  for (final day in [Day(2026, 9, 20), Day(2026, 9, 27)]) {
    b.rosters['grace']![Roster.idFor('sunday', day)] = Roster(type: 'sunday', day: day, duties: const []);
  }
  return b;
}

final _offSwitch = find.descendant(of: find.widgetWithText(SwitchRow, '奉獻統計'), matching: find.byType(Switch));
final _offFrom104 = [AttendancePause.off(Day(2026, 10, 4))];

void pauseTests() {
  testWidgets("a meeting's own 奉獻統計 goes off at once, back if it cannot be saved; its days from today drop", (
    tester,
  ) async {
    final b = threeSundays();
    await pumpApp(tester, b);
    await go(tester, '/me/offering/service/sunday');
    expect(tester.widget<Switch>(_offSwitch).value, isTrue, reason: 'on until turned off');
    expect(findShown('今天 · 10月4日 週日'), findsOneWidget);

    b.writeHeld = Completer();
    await tester.tap(_offSwitch);
    await settle(tester);
    expect(tester.widget<Switch>(_offSwitch).value, isFalse, reason: 'at once');
    expect(findShown('今天 · 10月4日 週日'), findsNothing);
    b.writeHeld!.completeError(const CloudException(CloudErrorCode.unavailable));
    await settle(tester);
    expect(tester.widget<Switch>(_offSwitch).value, isTrue);
    expect(findShown('今天 · 10月4日 週日'), findsOneWidget);
    expect(findShownContaining('連不上網路'), findsOneWidget);

    b.writeHeld = null;
    await tester.tap(_offSwitch);
    await settle(tester);
    expect(b.offeringPauses['grace']!['service:sunday'], _offFrom104);
    expect(findShown('9月27日 週日'), findsOneWidget, reason: 'before it was off, still asked');
    expect(findShown('負責回報'), findsOneWidget);
    await go(tester, '/me/offering');
    expect(findShown('9月27日 – 10月3日'), findsOneWidget, reason: "today's is not listed, so it opens the week before");
  });

  testWidgets('首頁 asks nothing of a filler for a meeting whose 奉獻統計 is off', (
    tester,
  ) async {
    final b = threeSundays(as: staffMei);
    b.offeringPauses['grace'] = {'service:sunday': _offFrom104};
    await pumpApp(tester, b);
    await go(tester, '/home');
    expect(find.text('填寫奉獻'), findsNothing);
    await go(tester, '/me/offering');
    expect(find.text('主日崇拜'), findsNothing);
  });

  testWidgets('財務 sees the page with no 奉獻統計 switch on it', (tester) async {
    final b = threeSundays(as: staffHao, finance: ['hao']);
    await pumpApp(tester, b);
    await go(tester, '/me/offering/service/sunday');
    expect(findShown('負責回報'), findsOneWidget);
    expect(find.widgetWithText(SwitchRow, '奉獻統計'), findsNothing);
  });

  testWidgets("a 聚會's page has a 奉獻 row for who see its amounts: the latest meeting, or 未開啟", (tester) async {
    final b = threeSundays();
    b.offeringDays['grace'] = {
      'service:sunday': {
        Day(2026, 9, 27): (const OfferingDay(amounts: {'tithe': 555500}), 'mei'),
      },
    };
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday');
    await tester.scrollUntilVisible(find.text('奉獻'), 200, scrollable: find.byType(Scrollable).last);
    expect(inRow('奉獻', 'NT\$5,555'), findsOneWidget, reason: "today's is not yet 未填");
    expect(inRow('奉獻', '9月27日 週日'), findsOneWidget);
    await tapText(tester, '奉獻');
    expect(find.text('主日崇拜的奉獻'), findsOneWidget);
    await tester.tap(_offSwitch);
    await settle(tester);
    await go(tester, '/me/groups/service/sunday');
    await tester.scrollUntilVisible(find.text('奉獻'), 200, scrollable: find.byType(Scrollable).last);
    expect(inRow('奉獻', '未開啟'), findsOneWidget);
    await tapText(tester, '奉獻');
    expect(tester.widget<Switch>(_offSwitch).value, isFalse, reason: 'the way back to turn it on');
  });

  testWidgets('its 聚會負責人, who sees no amount, has no 奉獻 row', (tester) async {
    final b = threeSundays(as: editor);
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday');
    expect(find.text('服事項目'), findsOneWidget);
    expect(find.text('奉獻'), findsNothing);
  });

  testWidgets("a reminder's link opens that meeting's 填寫奉獻, and the same link opens it again", (tester) async {
    final b = threeSundays(as: staffMei);
    await pumpApp(tester, b);
    await go(tester, '/me/offering?fill=service:sunday&day=2026-10-04');
    expect(findShown('主日崇拜 · 今天 · 10月4日 週日'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, '十一奉獻'), '80');
    await tester.pump();
    await tapText(tester, '儲存');
    expect(b.offeringDays['grace']!['service:sunday']![Day(2026, 10, 4)]!.$1.amounts, {'tithe': 8000});
    await go(tester, '/me/offering?fill=service:sunday&day=2026-10-04');
    expect(tester.widget<TextField>(find.widgetWithText(TextField, '十一奉獻')).controller!.text, '80');
  });

  testWidgets('who sees the amounts is opened a day further back by its link', (
    tester,
  ) async {
    final b = threeSundays();
    await pumpApp(tester, b);
    await go(tester, '/me/offering?fill=service:sunday&day=2026-09-20');
    expect(findShown('主日崇拜 · 9月20日 週日'), findsOneWidget);
  });

  testWidgets('just named a filler, her link waits past the old list kept on the phone for the new one', (
    tester,
  ) async {
    final b = threeSundays(as: staffMei);
    b.offeringFillers['grace'] = {};
    await pumpApp(tester, b);
    await go(tester, '/me/offering?fill=service:sunday&day=2026-10-04');
    expect(find.byType(TextField), findsNothing);
    b.offeringFillers['grace'] = {
      'service:sunday': ['mei'],
    };
    b.notify();
    await settle(tester);
    expect(findShown('主日崇拜 · 今天 · 10月4日 週日'), findsOneWidget);
  });

  testWidgets('a link for a day another filled, or for who fills in nothing, only shows the page', (tester) async {
    final b = threeSundays(as: staffMei);
    b.offeringDays['grace'] = {
      'service:sunday': {
        Day(2026, 10, 4): (const OfferingDay(amounts: {'tithe': 1}), 'editor'),
      },
    };
    await pumpApp(tester, b);
    await go(tester, '/me/offering?fill=service:sunday&day=2026-10-04');
    expect(find.byType(TextField), findsNothing);
    expect(find.text('奉獻統計'), findsWidgets);
    await go(tester, '/me/offering?fill=service:nowhere&day=bad');
    expect(find.byType(TextField), findsNothing);
  });
}

/// 恩典堂 ([threeSundays], 10/4 filled with 9,000) and 希望堂, whose service
/// has the same id, with its own type and money; the one signed in is its
/// [role] there, who fills that service's in.
MemoryBackend twoChurches(Role role) {
  final b = threeSundays();
  b.offeringDays['grace'] = {
    'service:sunday': {
      Day(2026, 10, 4): (const OfferingDay(amounts: {'tithe': 900000}), 'mei'),
    },
  };
  b.addChurch('希望堂', id: 'hope');
  b.churches['hope'] = b.churches['hope']!.copyWith(offeringSince: () => Day(2026, 9, 1));
  b.addMember('hope', Member(uid: 'pastor', name: '王牧師', role: role));
  b.setServices('hope', const [
    Service(id: 'sunday', name: '主日聚會', weekdays: [7]),
  ]);
  b.offeringSettings['hope'] = const OfferingSettings(
    categories: [OfferingCategory(id: 'thanks', name: '感恩奉獻')],
    currency: OfferingCurrency.jpy,
  );
  b.offeringFillers['hope'] = {
    'service:sunday': ['pastor'],
  };
  return b;
}

void churchSwitchTests() {
  final link = '/c/hope?to=${Uri.encodeComponent('/me/offering?fill=service:sunday&day=2026-10-04')}';
  for (final from in ['/home', '/me/offering']) {
    for (final role in [Role.staff, Role.admin]) {
      testWidgets("another church's reminder, from $from, to its ${role.name}: the sheet is all that church's", (
        tester,
      ) async {
        final b = twoChurches(role);
        await pumpApp(tester, b);
        await go(tester, from);
        b.readDelay = const Duration(milliseconds: 200);
        await go(tester, link);
        await settle(tester);
        await settle(tester);
        expect(findShownContaining('沒有權限'), findsNothing);
        expect(findShown('主日聚會 · 今天 · 10月4日 週日'), findsOneWidget);
        expect(find.widgetWithText(TextField, '十一奉獻'), findsNothing);
        expect(tester.widget<TextField>(find.widgetWithText(TextField, '感恩奉獻')).controller!.text, '');
        expect(find.text('¥'), findsWidgets, reason: "希望堂's currency");
      });
    }
  }
}
