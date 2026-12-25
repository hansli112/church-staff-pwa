import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';

import '../support/harness.dart';
import '../support/seed.dart';

// The sections of a 聚會, 事工 and 小組 page come in one order (#142):
// 基本資料（含顏色）, 負責人, the page's own list (服事項目 / 活動), 同工,
// 人數統計, 刪除.

Future<void> open(WidgetTester tester, MemoryBackend b, String path) async {
  await pumpApp(tester, b);
  // Tall enough that every section is built, so each has a place to read.
  tester.view.physicalSize = const Size(393 * 3, 2600 * 3);
  await settle(tester);
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
  await settle(tester);
}

/// The titles in [order], read top to bottom off the page, must come in
/// that order: each one's top is below the one before.
void expectOrder(WidgetTester tester, List<String> order) {
  final tops = [
    for (final t in order)
      () {
        expect(find.text(t), findsWidgets, reason: '$t is on the page');
        return tester.getTopLeft(find.text(t).first).dy;
      }(),
  ];
  for (var i = 1; i < tops.length; i++) {
    expect(tops[i], greaterThan(tops[i - 1]), reason: '${order[i]} comes after ${order[i - 1]}');
  }
}

void main() {
  testWidgets("a 事工's page: 名稱 and 顏色, 負責人, 活動, 同工, 誰回報人數, 刪除事工", (tester) async {
    final b = seededChurch();
    b.churches['grace'] = b.churches['grace']!.copyWith(attendanceSince: () => Day(2026, 10, 1));
    b.ministries['grace'] = const MinistrySettings(
      ministries: [Ministry(id: 'media', name: '多媒體', color: 0)],
      ids: ['media'],
    );
    b.connectCalendar('grace', calendarName: '教會行事曆');
    b.attendance['grace'] = {
      'ministry:media': const AttendanceRecord(
        time: MeetingTime(weekday: DateTime.sunday),
        fillers: ['mei'],
      ),
    };
    await open(tester, b, '/me/groups/ministry/media');
    expectOrder(tester, ['事工名稱', '顏色', '負責人', '活動', '同工', '誰回報人數', '刪除事工']);
  });

  testWidgets("a 小組's page: 名稱, 小組長, 同工, 聚會人數, 刪除小組", (tester) async {
    final b = seededChurch();
    b.churches['grace'] = b.churches['grace']!.copyWith(attendanceSince: () => Day(2026, 10, 1));
    b.smallGroups['grace'] = {
      'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday', weekday: DateTime.friday),
    };
    await open(tester, b, '/me/groups/small/joy');
    expectOrder(tester, ['小組名稱', '小組長', '同工', '聚會人數', '刪除小組']);
  });

  testWidgets("a 聚會's page: 名稱 and 顏色, 負責人, 服事項目, 同工, 聚會人數, 刪除聚會", (tester) async {
    final b = seededChurch();
    b.churches['grace'] = b.churches['grace']!.copyWith(attendanceSince: () => Day(2026, 10, 1));
    await open(tester, b, '/me/groups/service/sunday');
    expectOrder(tester, ['聚會名稱', '顏色', '負責人', '服事項目', '同工', '聚會人數', '刪除聚會']);
  });
}
