import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/share_changes.dart';
import 'package:martha/features/rosters/roster_image.dart';
import 'package:martha/features/rosters/share_roster_sheet.dart';
import 'package:martha/state/export.dart';
import 'package:martha/state/providers.dart';
import 'package:martha/state/session.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../support/harness.dart';
import '../support/seed.dart';
import '../support/telemetry.dart';

// 分享服事表: one sheet for the picture, the text and the table of a
// service's roster. The tests start on Thursday 1 October 2026: 10/4 (聖餐)
// and 10/11 are saved, the other Sundays not yet.

const format = 'rosterShare.format';

class Saver implements FileSaver {
  Saver({this.done = true});

  /// False: the share sheet closed without using it.
  final bool done;
  final files = <(String, Uint8List, String)>[];

  @override
  Future<bool> save(String name, Uint8List bytes, String mimeType) async {
    files.add((name, bytes, mimeType));
    return done;
  }

  @override
  Future<bool> saveAll(List<(String, Uint8List)> all, String mimeType, {required String title}) async {
    files.addAll([for (final (name, bytes) in all) (name, bytes, mimeType)]);
    return done;
  }
}

/// A church whose days gone by cannot be read.
class _NoPast extends MemoryBackend {
  _NoPast({required super.clock});

  @override
  ChurchData church(String churchId) => _NoPastData(this, churchId);
}

class _NoPastData extends MemoryChurchData {
  _NoPastData(super.backend, super.churchId);

  @override
  Future<List<Roster>> pastRosters({required Day from, required Day before}) async => throw StateError('offline');
}

Future<void> go(WidgetTester tester, String path) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
  await settle(tester);
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await settle(tester);
}

/// Opens 分享服事表 from 表格.
Future<void> open(WidgetTester tester) async {
  await go(tester, '/rosters/table/sunday');
  await tester.tap(find.byTooltip('分享服事表'));
  await settle(tester);
}

final tablePreview = find.byKey(const ValueKey('table-preview'));

/// The preview's cells, row by row.
List<List<String>> cells(WidgetTester tester) {
  final table = tester.widget<Table>(find.descendant(of: tablePreview, matching: find.byType(Table)));
  return [
    for (final row in table.children)
      [
        for (final cell in row.children)
          tester.widget<Text>(find.descendant(of: find.byWidget(cell), matching: find.byType(Text))).data ?? '',
      ],
  ];
}

VoidCallback? copyPressed(WidgetTester tester) =>
    tester.widget<FilledButton>(find.widgetWithText(FilledButton, '複製')).onPressed;

VoidCallback? csvPressed(WidgetTester tester) =>
    tester.widget<TextButton>(find.widgetWithText(TextButton, '存成 CSV 檔')).onPressed;

/// Taps 分享 on the picture and waits for it to be drawn and handed over.
Future<void> sharePicture(WidgetTester tester, Saver saver) async {
  final before = saver.files.length;
  await tester.tap(find.widgetWithText(FilledButton, '分享'));
  // Drawn off the test's clock: as long as it takes, under load too.
  for (var i = 0; i < 50 && saver.files.length == before; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();
  }
  await settle(tester);
}

Future<void> done(WidgetTester tester) => tapText(tester, '完成');

const october = [
  ['日期', '星期', '主題、特別活動', '司會', '司琴', '招待'],
  ['2026/10/4', '週日', '聖餐', '林同工', '李美玉', '陳志豪、李美玉'],
  ['2026/10/11', '週日', '', '王牧師', '', '李美玉'],
  ['2026/10/18', '週日', '', '', '', ''],
  ['2026/10/25', '週日', '', '', '', ''],
];

void main() {
  testWidgets('打開是圖片; 文字 and 表格 beside it, the sheet as tall for each', (tester) async {
    await pumpApp(tester, seededChurch(as: staffHao));
    await go(tester, '/rosters/table/sunday');
    expect(find.byTooltip('複製文字'), findsNothing, reason: 'one button for all three');
    await open(tester);
    final sheet = find.byType(BottomSheet);
    expect(find.descendant(of: sheet, matching: find.text('分享服事表')), findsOneWidget);
    expect(find.byType(RosterImage), findsOneWidget);
    expect(find.widgetWithText(FilledButton, '分享'), findsOneWidget);
    final top = tester.getTopLeft(sheet).dy;
    final foot = tester.getBottomLeft(find.widgetWithText(FilledButton, '分享')).dy;

    await tapText(tester, '文字');
    expect(find.byType(RosterImage), findsNothing);
    expect(find.byKey(const ValueKey('copy-preview')), findsOneWidget);
    expect(tester.getTopLeft(sheet).dy, top);
    expect(tester.getBottomLeft(find.widgetWithText(FilledButton, '複製')).dy, foot);

    await tapText(tester, '表格');
    expect(tablePreview, findsOneWidget);
    expect(find.text('可以貼到 Excel 或 Google 試算表'), findsOneWidget);
    expect(tester.getTopLeft(sheet).dy, top);
    expect(tester.getBottomLeft(find.widgetWithText(TextButton, '存成 CSV 檔')).dy, foot);
  });

  group('the format used last is what opens', () {
    Future<Object?> saved(WidgetTester tester) async => (await phonePrefs())[format];

    testWidgets('not by looking: only by sharing, copying or saving', (tester) async {
      await pumpApp(tester, seededChurch(as: staffHao));
      await open(tester);
      await tapText(tester, '表格');
      await done(tester);
      expect(await saved(tester), isNull);
      await open(tester);
      expect(find.byType(RosterImage), findsOneWidget);
    });

    testWidgets('複製文字 keeps 文字', (tester) async {
      captureOutbox(tester);
      await pumpApp(tester, seededChurch(as: staffHao));
      await open(tester);
      await tapText(tester, '文字');
      await tapText(tester, '複製');
      expect(await saved(tester), 'text');
      await open(tester);
      expect(find.byKey(const ValueKey('copy-preview')), findsOneWidget);
    });

    testWidgets('複製 of 表格 keeps 表格; opened on it next', (tester) async {
      captureOutbox(tester);
      await pumpApp(tester, seededChurch(as: staffHao));
      await open(tester);
      await tapText(tester, '表格');
      await tapText(tester, '複製');
      expect(await saved(tester), 'table');
      await open(tester);
      expect(tablePreview, findsOneWidget);
    });

    testWidgets('sharing the picture keeps 圖片; saving CSV keeps 表格', (tester) async {
      final saver = Saver();
      await pumpApp(
        tester,
        seededChurch(as: staffHao),
        savedPrefs: {format: 'text'},
        overrides: [fileSaverProvider.overrideWithValue(saver)],
      );
      await open(tester);
      await tapText(tester, '圖片');
      await sharePicture(tester, saver);
      expect(await saved(tester), 'image');
      await tapText(tester, '表格');
      await tapText(tester, '存成 CSV 檔');
      expect(await saved(tester), 'table');
    });

    testWidgets('not when the share sheet is closed unused', (tester) async {
      final saver = Saver(done: false);
      await pumpApp(
        tester,
        seededChurch(as: staffHao),
        savedPrefs: {format: 'text'},
        overrides: [fileSaverProvider.overrideWithValue(saver)],
      );
      await open(tester);
      await tapText(tester, '圖片');
      await sharePicture(tester, saver);
      await tapText(tester, '表格');
      await tapText(tester, '存成 CSV 檔');
      expect(saver.files, hasLength(2));
      expect(await saved(tester), 'text');
    });

    testWidgets('not when the clipboard refuses: the text is shown to copy by hand', (tester) async {
      captureOutbox(tester, blocked: true);
      await pumpApp(tester, seededChurch(as: staffHao));
      await open(tester);
      await tapText(tester, '表格');
      await tapText(tester, '複製');
      expect(
        tester.widget<SelectableText>(find.byType(SelectableText)).data,
        startsWith('日期\t星期\t主題、特別活動\t司會\t司琴\t招待\n2026/10/4\t週日\t聖餐'),
      );
      expect(await saved(tester), isNull);
    });
  });

  group('counted as shared (GA4), by what was sent and how, nothing of the roster', () {
    Future<RecordingTelemetry> openWith(WidgetTester tester, {Saver? saver, bool blocked = false}) async {
      final telemetry = RecordingTelemetry();
      captureOutbox(tester, blocked: blocked);
      await pumpApp(
        tester,
        seededChurch(as: staffHao),
        overrides: [
          telemetryProvider.overrideWithValue(telemetry),
          if (saver != null) fileSaverProvider.overrideWithValue(saver),
        ],
      );
      await open(tester);
      return telemetry;
    }

    testWidgets('the picture shared', (tester) async {
      final saver = Saver();
      final telemetry = await openWith(tester, saver: saver);
      await sharePicture(tester, saver);
      expect(telemetry.named('share'), [
        {'content_type': 'roster_image', 'method': 'share'},
      ]);
    });

    testWidgets('the text copied', (tester) async {
      final telemetry = await openWith(tester);
      await tapText(tester, '文字');
      await tapText(tester, '複製');
      expect(telemetry.named('share'), [
        {'content_type': 'roster_text', 'method': 'copy'},
      ]);
    });

    testWidgets('the table copied, and saved as CSV', (tester) async {
      final saver = Saver();
      final telemetry = await openWith(tester, saver: saver);
      await tapText(tester, '表格');
      await tapText(tester, '存成 CSV 檔');
      await tapText(tester, '複製');
      expect(telemetry.named('share'), [
        {'content_type': 'roster_table', 'method': 'share'},
        {'content_type': 'roster_table', 'method': 'copy'},
      ]);
    });

    testWidgets('not when the share sheet is closed unused, nor when the clipboard refuses', (tester) async {
      final saver = Saver(done: false);
      final telemetry = await openWith(tester, saver: saver, blocked: true);
      await sharePicture(tester, saver);
      await tapText(tester, '表格');
      await tapText(tester, '存成 CSV 檔');
      await tapText(tester, '複製');
      expect(telemetry.named('share'), isEmpty);
    });
  });

  group('表格', () {
    testWidgets('到 January as it opens; the six months to pick from, today’s first', (tester) async {
      await pumpApp(tester, seededChurch(as: staffHao));
      await open(tester);
      await tapText(tester, '表格');
      expect(find.text('範圍'), findsOneWidget);
      expect(cells(tester).last.first, '2027/1/31');
      await tapText(tester, '到2027年1月');
      for (final month in ['2026年10月', '2026年11月', '2026年12月', '2027年1月', '2027年2月', '2027年3月']) {
        expect(find.text('到$month'), findsWidgets);
      }
      expect(find.text('到2027年4月'), findsNothing);
      await tapText(tester, '到2026年10月');
      expect(cells(tester), october);
      await tapText(tester, '到2026年10月');
      await tapText(tester, '到2027年3月');
      expect(cells(tester).last.first, '2027/3/28');
    });

    testWidgets('複製 puts it as tab text on the clipboard, and says so', (tester) async {
      final out = captureOutbox(tester);
      await pumpApp(tester, seededChurch(as: staffHao));
      await open(tester);
      await tapText(tester, '表格');
      await tapText(tester, '到2027年1月');
      await tapText(tester, '到2026年10月');
      await tapText(tester, '複製');
      expect(out.copied, [october.map((r) => r.join('\t')).join('\n')]);
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('已複製服事表'), findsOneWidget);
    });

    testWidgets('存成 CSV 檔: named for the service and the months, with a BOM', (tester) async {
      final saver = Saver();
      await pumpApp(tester, seededChurch(as: staffHao), overrides: [fileSaverProvider.overrideWithValue(saver)]);
      await open(tester);
      await tapText(tester, '表格');
      await tapText(tester, '存成 CSV 檔');
      await tapText(tester, '到2027年1月');
      await tapText(tester, '到2026年12月');
      await tapText(tester, '存成 CSV 檔');
      await tapText(tester, '到2026年12月');
      await tapText(tester, '到2026年10月');
      await tapText(tester, '存成 CSV 檔');
      expect(
        [for (final (name, _, _) in saver.files) name],
        ['主日崇拜服事表 2026年10月到2027年1月.csv', '主日崇拜服事表 2026年10月到12月.csv', '主日崇拜服事表 2026年10月.csv'],
      );
      final (_, bytes, mime) = saver.files.last;
      expect(mime, 'text/csv');
      expect(bytes.take(3), [0xEF, 0xBB, 0xBF]);
      expect(
        utf8.decode(bytes.sublist(3)),
        '${october.map((r) => r.join(',')).join('\r\n')}\r\n',
      );
    });

    testWidgets('沒有聚會 in the 主題 column, two on a duty, a 特別活動 after the 主題', (tester) async {
      final b = seededChurch(as: staffHao);
      final rosters = b.rosters['grace']!;
      rosters['2026-10-04_sunday'] = rosters['2026-10-04_sunday']!.copyWith(
        events: const [
          EventTag(name: '等候的盼望', color: null),
          EventTag(name: '聖餐', color: 0),
        ],
      );
      rosters['2026-10-11_sunday'] = Roster(
        type: 'sunday',
        day: Day(2026, 10, 11),
        duties: const [
          Duty(role: '司會', people: ['王牧師']),
        ],
        noService: true,
        noServiceReason: '聯合聚會',
      );
      await pumpApp(tester, b);
      await open(tester);
      await tapText(tester, '表格');
      expect(cells(tester)[1][2], '等候的盼望、聖餐');
      expect(cells(tester)[1][5], '陳志豪、李美玉');
      expect(cells(tester)[2], ['2026/10/11', '週日', '沒有聚會：聯合聚會', '', '', '']);
    });

    testWidgets('who arranges some duties only has those columns, from 安排服事', (tester) async {
      await pumpApp(
        tester,
        seededChurch(
          extra: [
            staffMei.withIdentities(const [DutyLead('sunday', '司琴')]),
          ],
          as: staffMei,
        ),
      );
      await go(tester, '/rosters/plan/sunday');
      await tester.tap(find.byIcon(Symbols.more_horiz_rounded));
      await settle(tester);
      await tapText(tester, '分享服事表');
      await tapText(tester, '表格');
      expect(cells(tester).first, ['日期', '星期', '主題、特別活動', '司琴']);
      expect(cells(tester)[1], ['2026/10/4', '週日', '聖餐', '李美玉']);
    });

    testWidgets('nothing from today on: said, and neither button works', (tester) async {
      final b = seededChurch(as: staffHao);
      b.rosters['grace']!.clear();
      // A service with no 服事項目 has no day to put in a table.
      b.services['grace'] = const ServiceSettings(
        services: [
          Service(id: 'sunday', name: '主日崇拜', weekdays: [DateTime.sunday], duties: []),
        ],
      );
      await pumpApp(tester, b);
      await open(tester);
      await tapText(tester, '表格');
      expect(find.text('接下來沒有服事表'), findsOneWidget);
      expect(copyPressed(tester), isNull);
      expect(csvPressed(tester), isNull);
    });
  });

  testWidgets('not copied or saved before the rosters are read', (tester) async {
    final reading = StreamController<List<Roster>>();
    addTearDown(reading.close);
    await pumpApp(
      tester,
      seededChurch(as: staffHao),
      overrides: [savedRostersProvider.overrideWith((ref) => reading.stream)],
    );
    unawaited(
      showShareRoster(
        tester.element(find.byType(Scaffold).last),
        serviceType: 'sunday',
        month: Day(2026, 10, 1),
        everyDuty: true,
      ),
    );
    await settle(tester);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, '分享')).onPressed, isNull);
    await tapText(tester, '文字');
    expect(copyPressed(tester), isNull);
    await tapText(tester, '表格');
    expect(copyPressed(tester), isNull);
    expect(csvPressed(tester), isNull);
  });

  group('the picture of rosters that cannot be read says so, not that there are none', () {
    const failed = '載入失敗，請檢查網路後再試一次';
    Future<void> expectFailed(WidgetTester tester) async {
      // The months beside it, off the screen, say it too.
      expect(find.text(failed).hitTestable(), findsOneWidget);
      expect(find.text('這個月沒有服事表'), findsNothing);
      expect(find.byType(RosterImage), findsNothing);
      expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, '分享')).onPressed, isNull);
    }

    Future<void> openPicture(WidgetTester tester) async {
      unawaited(
        showShareRoster(
          tester.element(find.byType(Scaffold).last),
          serviceType: 'sunday',
          month: Day(2026, 10, 1),
          everyDuty: true,
        ),
      );
      await settle(tester);
    }

    testWidgets('a month gone by', (tester) async {
      await pumpApp(
        tester,
        seededChurch(
          as: staffHao,
          into: _NoPast(clock: testClock),
        ),
      );
      await openPicture(tester);
      await tester.tap(find.byTooltip('上個月').last);
      await settle(tester);
      await expectFailed(tester);
    });

    testWidgets('the saved rosters', (tester) async {
      await pumpApp(
        tester,
        seededChurch(as: staffHao),
        overrides: [savedRostersProvider.overrideWith((ref) => Stream.error(StateError('offline')))],
      );
      await openPicture(tester);
      await expectFailed(tester);
    });

    testWidgets('聚會', (tester) async {
      await pumpApp(
        tester,
        seededChurch(as: staffHao),
        overrides: [servicesProvider.overrideWith((ref) => Stream.error(StateError('offline')))],
      );
      await openPicture(tester);
      await expectFailed(tester);
    });
  });

  group('a phone’s browser opens the share sheet only right after a tap', () {
    /// Time off the test's clock, for the picture to be drawn.
    Future<void> drawn(WidgetTester tester) async {
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump();
      }
    }

    Future<Saver> openPhoneBrowser(WidgetTester tester, {MemoryBackend? backend, bool done = true}) async {
      final saver = Saver(done: done);
      await pumpApp(
        tester,
        backend ?? seededChurch(as: staffHao),
        overrides: [
          fileSaverProvider.overrideWithValue(saver),
          drawsBeforeTapProvider.overrideWithValue(true),
        ],
      );
      await open(tester);
      await drawn(tester);
      return saver;
    }

    /// Taps 分享: the picture handed over in the tap.
    Future<Uint8List> tapShare(WidgetTester tester, Saver saver) async {
      final before = saver.files.length;
      await tester.tap(find.widgetWithText(FilledButton, '分享'));
      expect(saver.files, hasLength(before + 1));
      await settle(tester);
      return saver.files.last.$2;
    }

    testWidgets('the picture is handed over in the tap itself', (tester) async {
      final saver = await openPhoneBrowser(tester);
      await tester.tap(find.widgetWithText(FilledButton, '分享'));
      expect(saver.files.single.$1, '主日崇拜 2026年10月.png');
      await settle(tester);
    });

    testWidgets('the month turned to, not the one drawn first', (tester) async {
      // Closed unused, so nothing is kept to mark the next by.
      final saver = await openPhoneBrowser(tester, done: false);
      final october = await tapShare(tester, saver);
      await tester.tap(find.byTooltip('下個月').last);
      await settle(tester);
      await drawn(tester);
      final november = await tapShare(tester, saver);
      expect(saver.files.last.$1, '主日崇拜 2026年11月.png');
      expect(november, isNot(october));
      await tester.tap(find.byTooltip('上個月').last);
      await settle(tester);
      await drawn(tester);
      expect(await tapShare(tester, saver), october);
    });

    testWidgets('as 標出異動 is now, not as it was drawn first', (tester) async {
      // Who may arrange it: nothing is marked for anyone else.
      final b = seededChurch();
      final fourth = b.rosters['grace']!['2026-10-04_sunday']!;
      b.shareSnapshots['grace'] = {
        'sunday_2026-10': ShareSnapshot(
          month: SharedMonth.of(
            service: 'sunday',
            month: Day(2026, 10, 1),
            duties: const ['司會', '司琴', '招待'],
            days: [fourth],
          ),
          at: DateTime.utc(2026, 9, 20, 4),
          by: 'editor',
        ),
      };
      b.rosters['grace']![fourth.id] = fourth.copyWith(
        duties: [
          for (final d in fourth.duties)
            d.role == '司會' ? const Duty(role: '司會', people: ['王牧師'], uids: {'王牧師': 'pastor'}) : d,
        ],
      );
      final saver = await openPhoneBrowser(tester, backend: b, done: false);
      Future<void> toggle() async {
        await tester.tap(find.text('標出 9月20日分享後的異動'));
        await settle(tester);
        await drawn(tester);
      }

      final marked = await tapShare(tester, saver);
      await toggle();
      expect(await tapShare(tester, saver), isNot(marked));
      await toggle();
      expect(await tapShare(tester, saver), marked);
    });
  });

  testWidgets('a month with nothing in it says so instead of an empty picture', (tester) async {
    final b = seededChurch(as: staffHao);
    await pumpApp(tester, b);
    await open(tester);
    await tester.tap(find.byTooltip('上個月').last);
    await settle(tester);
    expect(find.text('這個月沒有服事表'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, '分享')).onPressed, isNull);
  });

  for (final (width, height, scale) in [(390.0, 844.0, 1.0), (390.0, 844.0, 1.5), (375.0, 667.0, 1.5)]) {
    testWidgets('$width×$height text ×$scale: five Sundays of three-character names, nothing overflows', (
      tester,
    ) async {
      final b = seededChurch(as: staffHao, clock: () => DateTime.utc(2026, 11, 1, 4));
      for (final date in [1, 8, 15, 22, 29]) {
        final day = Day(2026, 11, date);
        b.rosters['grace']!['${day.key}_sunday'] = Roster(
          type: 'sunday',
          day: day,
          duties: const [
            Duty(role: '司會', people: ['陳志玲']),
            Duty(role: '招待', people: ['游怡柏', '楊豪惠']),
          ],
        );
      }
      await pumpApp(tester, b, textScale: scale);
      tester.view.physicalSize = Size(width * 3, height * 3);
      await settle(tester);
      await open(tester);
      for (final (tab, last) in [
        ('圖片', find.widgetWithText(FilledButton, '分享')),
        ('文字', find.widgetWithText(FilledButton, '複製')),
        ('表格', find.widgetWithText(TextButton, '存成 CSV 檔')),
      ]) {
        await tapText(tester, tab);
        expect(tester.takeException(), isNull, reason: tab);
        expect(tester.getRect(last).bottom, lessThanOrEqualTo(height), reason: tab);
      }
    });
  }
}
