import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/state/export.dart';
import 'package:martha/state/session.dart';

import '../support/harness.dart';
import '../support/seed.dart';
import '../support/telemetry.dart';

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await settle(tester);
}

Future<void> go(WidgetTester tester, String location) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
  await settle(tester);
}

class _Saver implements FileSaver {
  _Saver({this.saves = true});

  /// False: the share sheet is closed without saving.
  final bool saves;
  final files = <(String, Uint8List, String)>[];

  @override
  Future<bool> save(String name, Uint8List bytes, String mimeType) async {
    files.add((name, bytes, mimeType));
    return saves;
  }

  @override
  Future<bool> saveAll(List<(String, Uint8List)> all, String mimeType, {required String title}) async {
    files.addAll([for (final (name, bytes) in all) (name, bytes, mimeType)]);
    return saves;
  }
}

void main() {
  testWidgets('an admin exports the church into a zip', (tester) async {
    final saver = _Saver();
    final telemetry = RecordingTelemetry();
    await pumpApp(
      tester,
      seededChurch(),
      overrides: [fileSaverProvider.overrideWithValue(saver), telemetryProvider.overrideWithValue(telemetry)],
    );
    await go(tester, '/me/church');
    await tester.scrollUntilVisible(find.text('匯出資料'), 200);
    await tapText(tester, '匯出資料');

    final (name, bytes, mime) = saver.files.single;
    expect(name, startsWith('martha-恩典堂-'));
    expect(mime, 'application/zip');
    final zip = ZipDecoder().decodeBytes(bytes);
    final json = jsonDecode(utf8.decode(zip.findFile('martha-export.json')!.content)) as Map<String, dynamic>;
    expect(json['church']['id'], 'grace');
    expect((json['members'] as List).length, 5);
    expect((json['rosters'] as List).length, 2);
    expect(utf8.decode(zip.findFile('服事表.csv')!.content), contains('2026-10-04,主日崇拜,招待,陳志豪、李美玉'));
    expect(telemetry.named('church_export'), [null]);
    expect(find.text('已匯出'), findsOneWidget);
  });

  testWidgets('with 人數統計 on, the zip holds 聚會人數.csv too, every group from the day it came on', (tester) async {
    final saver = _Saver();
    final b = seededChurch();
    b.churches['grace'] = b.churches['grace']!.copyWith(attendanceSince: () => Day(2026, 9, 20));
    b.attendance['grace'] = {
      'service:sunday': AttendanceRecord(days: {Day(2026, 9, 27): const AttendanceDay.count(120, note: '聖餐')}),
    };
    await pumpApp(tester, b, overrides: [fileSaverProvider.overrideWithValue(saver)]);
    await go(tester, '/me/church');
    await tester.scrollUntilVisible(find.text('匯出資料'), 200);
    await tapText(tester, '匯出資料');

    final zip = ZipDecoder().decodeBytes(saver.files.single.$2);
    expect(utf8.decode(zip.findFile('聚會人數.csv')!.content), '日期,聚會,人數,備註\r\n2026-09-27,主日崇拜,120,聖餐\r\n');
  });

  testWidgets("the schedule is in the admin's language", (tester) async {
    final saver = _Saver();
    await pumpApp(
      tester,
      seededChurch(),
      deviceLocales: const [Locale('en', 'US')],
      overrides: [fileSaverProvider.overrideWithValue(saver)],
    );
    await go(tester, '/me/church');
    await tester.scrollUntilVisible(find.text('Export data'), 200);
    // Clear of the tab bar, which the list runs under.
    await tester.drag(find.byType(ListView).last, const Offset(0, -200));
    await settle(tester);
    await tapText(tester, 'Export data');

    final zip = ZipDecoder().decodeBytes(saver.files.single.$2);
    final csv = utf8.decode(zip.findFile('Schedules.csv')!.content);
    expect(csv, startsWith('Date,Service or event,Role,Team members\r\n'));
    expect(csv, contains('2026-10-04,主日崇拜,招待,"陳志豪, 李美玉"'));
  });

  testWidgets('closing the share sheet without saving is not an export', (tester) async {
    final telemetry = RecordingTelemetry();
    await pumpApp(
      tester,
      seededChurch(),
      overrides: [
        fileSaverProvider.overrideWithValue(_Saver(saves: false)),
        telemetryProvider.overrideWithValue(telemetry),
      ],
    );
    await go(tester, '/me/church');
    await tester.scrollUntilVisible(find.text('匯出資料'), 200);
    await tapText(tester, '匯出資料');

    expect(find.text('已匯出'), findsNothing);
    expect(telemetry.events, isEmpty);
  });

  testWidgets('a read that never comes back stops in time and says so', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b, overrides: [fileSaverProvider.overrideWithValue(_Saver())]);
    await go(tester, '/me/church');
    await tester.scrollUntilVisible(find.text('匯出資料'), 200);
    b.readOnceHeld = Completer();
    await tapText(tester, '匯出資料');
    await tester.pump(exportWait);
    await tester.pump();
    expect(find.text('連不上網路，請檢查後再試一次'), findsOneWidget);
    b.readOnceHeld!.complete();
    await settle(tester);
  });

  testWidgets('only admins can export', (tester) async {
    await pumpApp(tester, seededChurch(as: editor));
    await go(tester, '/me/church');
    expect(find.text('匯出資料'), findsNothing);
  });
}
