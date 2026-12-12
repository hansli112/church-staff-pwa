import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/core/design/tokens.dart';
import 'package:martha/domain/models.dart';

import '../support/harness.dart';
import '../support/seed.dart';

void main() {
  testWidgets('首頁 近期活動: a date block is neutral grey whatever the event color, today stays the accent', (
    tester,
  ) async {
    final b = seededChurch(as: staffMei);
    b.addMember(
      'grace',
      const Member(
        uid: 'mei',
        name: '李美玉',
        zones: [
          Zone(serviceType: 'sunday', duties: ['司琴', '招待']),
        ],
        ministryStaff: {'worship'},
      ),
    );
    b.ministries['grace'] = const MinistrySettings(
      ministries: [Ministry(id: 'worship', name: '敬拜團', color: 3)],
      ids: ['worship'],
    );
    b.connectCalendar('grace', calendarName: '教會行事曆');
    b.calendarEvents['grace'] = [
      CalendarEvent(
        id: 'today',
        title: '今天的敬拜',
        start: DateTime(2026, 10, 1, 19),
        end: DateTime(2026, 10, 1, 20),
        groups: const ['ministry:worship'],
      ),
      CalendarEvent(
        id: 'later',
        title: '之後的敬拜',
        start: DateTime(2026, 10, 7, 19),
        end: DateTime(2026, 10, 7, 20),
        groups: const ['ministry:worship'],
      ),
    ];
    await pumpApp(tester, b);
    expect(find.text('近期活動'), findsOneWidget);

    Color? blockColor(String title) {
      final row = find.ancestor(of: find.text(title), matching: find.byType(ListRow));
      final block = find.descendant(of: row, matching: find.byType(DateBlock));
      final box = find.descendant(of: block, matching: find.byType(Container)).first;
      return (tester.widget<Container>(box).decoration! as BoxDecoration).color;
    }

    final colors = AppColors.of(tester.element(find.byType(DateBlock).first));
    expect(blockColor('之後的敬拜'), colors.fill, reason: 'no ministry color on 首頁');
    expect(blockColor('今天的敬拜'), colors.accent);
  });
}
