import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/roster_table.dart';

// 分享服事表's 表格: a day a row, a duty a column, as a spreadsheet takes it.

const sunday = Service(id: 'sunday', name: '主日崇拜', weekdays: [DateTime.sunday], duties: ['司會', '招待']);

/// A Thursday.
final today = Day(2026, 12, 24);

final words = (
  date: '日期',
  weekday: '星期',
  topic: '主題、特別活動',
  separator: '、',
  weekdayOf: (Day d) => d.weekday == DateTime.sunday ? '週日' : '週六',
  offOf: (Roster r) => r.offReason == null ? '沒有聚會' : '沒有聚會：${r.offReason}',
);

Roster day(
  Day d, {
  List<Duty> duties = const [],
  List<EventTag> events = const [],
  bool noService = false,
  String? why,
}) => Roster(type: 'sunday', day: d, duties: duties, events: events, noService: noService, noServiceReason: why ?? '');

List<Roster> daysFor(int months, {List<Roster> saved = const [], Arranges arranges = const Arranges.all()}) =>
    tableDays(service: sunday, saved: saved, today: today, arranges: arranges, months: months);

void main() {
  test('1 to 6 months: from today to the end of the last, today’s month the first', () {
    // The last Sunday of each month from December 2026.
    final last = [
      Day(2026, 12, 27),
      Day(2027, 1, 31),
      Day(2027, 2, 28),
      Day(2027, 3, 28),
      Day(2027, 4, 25),
      Day(2027, 5, 30),
    ];
    for (final (i, end) in last.indexed) {
      final days = daysFor(i + 1);
      expect(days.first.day, Day(2026, 12, 27), reason: '${i + 1}');
      expect(days.last.day, end, reason: '${i + 1}');
    }
  });

  test('a day saved past the range is not in it', () {
    final days = daysFor(1, saved: [day(Day(2027, 6, 6))]);
    expect([for (final d in days) d.day], [Day(2026, 12, 27)]);
  });

  test('a day a row: date, weekday, 主題 and 特別活動, then each duty; none arranged is blank', () {
    final rows = rosterRows(
      [
        day(
          Day(2027, 1, 3),
          events: const [
            EventTag(name: '新年感恩', color: null),
            EventTag(name: '聖餐', color: 0),
          ],
          duties: const [
            Duty(role: '招待', people: ['吳志誠', '潘惠豪']),
          ],
        ),
        day(
          Day(2027, 2, 7),
          noService: true,
          why: '春節',
          duties: const [
            Duty(role: '招待', people: ['吳志誠']),
          ],
        ),
        day(Day(2027, 2, 14)),
      ],
      ['司會', '招待'],
      words,
    );
    expect(rows, [
      ['日期', '星期', '主題、特別活動', '司會', '招待'],
      ['2027/1/3', '週日', '新年感恩、聖餐', '', '吳志誠、潘惠豪'],
      ['2027/2/7', '週日', '沒有聚會：春節', '', ''],
      ['2027/2/14', '週日', '', '', ''],
    ]);
  });

  test('no meeting: why, then the day’s 主題 and 特別活動, as the text has them', () {
    final off = day(
      Day(2027, 2, 7),
      noService: true,
      why: '聯合聚會',
      events: const [
        EventTag(name: '新年感恩', color: null),
        EventTag(name: '聖餐', color: 0),
      ],
    );
    expect(rosterRows([off], ['司會'], words)[1], ['2027/2/7', '週日', '沒有聚會：聯合聚會、新年感恩、聖餐', '']);
  });

  test('CSV: a BOM for Excel, CRLF, a comma or a quote or a line break quoted', () {
    expect(
      rosterCsv([
        ['日期', 'a,b'],
        ['2027/1/3', '他說"好"\n再來'],
      ]),
      '\uFEFF日期,"a,b"\r\n2027/1/3,"他說""好""\n再來"\r\n',
    );
  });

  test('a cell a spreadsheet would run as a formula gets an apostrophe before it', () {
    const risky = ['=1+1', '+886', '-2', '@SUM(A1)', '＝1', '\tx'];
    final csv = rosterCsv([risky]);
    expect(csv, "\uFEFF'=1+1,'+886,'-2,'@SUM(A1),'＝1,'\tx\r\n");
    expect(rosterTsv([risky]), "'=1+1\t'+886\t'-2\t'@SUM(A1)\t'＝1\t' x");
  });

  test('tab text: a row a line, a tab between cells; none inside a cell, a leading quote kept', () {
    expect(
      rosterTsv([
        ['日期', '主題'],
        ['2027/1/3', 'a\tb\r\nc'],
        ['2027/1/10', '"愛"的腳蹤'],
      ]),
      '日期\t主題\n2027/1/3\ta b c\n2027/1/10\t"""愛""的腳蹤"',
    );
  });
}
