import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/roster_import.dart';

void main() {
  test('reads each row once: date, duties with trimmed people, events with an int colour', () {
    final rows = ImportRows.parse([
      {
        'date': '2026-10-04',
        'duties': [
          {
            'role': ' 司會 ',
            'people': [' 陳小明 ', ''],
          },
        ],
        'events': [
          {'name': '聖餐', 'color': 4.0},
          {'name': '主題'},
        ],
      },
    ]);
    final row = rows.items.single;
    expect(row.isObject, isTrue);
    expect(row.date, Day(2026, 10, 4));
    expect(row.duties!.single.role, ' 司會 ');
    expect(row.duties!.single.names, ['陳小明']);
    expect(row.events![0].color, 4);
    expect(row.events![0].rawColor, isA<int>());
    expect(row.events![1].color, isNull);
    expect(rows.names, {'陳小明'});
    expect(row.issues.map((i) => i.code), [ImportIssueCode.peopleArray]);
  });

  test(
    'a broken row is kept as it is and says what is wrong; it round-trips',
    () {
      final json = [
        'not an object',
        {
          'date': 'tomorrow',
          'extra': 1,
          'duties': [
            {'role': 3, 'people': 'x'},
            7,
          ],
        },
      ];
      final rows = ImportRows.parse(json);
      expect(rows.items[0].isObject, isFalse);
      expect(rows.items[0].issues.map((i) => i.code), [
        ImportIssueCode.rowObject,
      ]);
      expect(rows.items[1].date, isNull);
      expect(rows.items[1].rawDate, 'tomorrow');
      expect(rows.items[1].duties![0].role, isNull);
      expect(rows.items[1].duties![1].isObject, isFalse);
      expect(rows.items[1].issues, isNotEmpty);
      expect(rows.toJson(), json);
    },
  );

  test("parsing copies: the caller's list is never shared", () {
    final json = [
      {
        'date': '2026-10-04',
        'duties': [
          {
            'role': '司會',
            'people': ['a'],
          },
        ],
      },
    ];
    final rows = ImportRows.parse(json);
    ((json.single['duties']! as List).single as Map)['role'] = 'changed';
    expect(rows.items.single.duties!.single.role, '司會');
    final out = rows.toJson();
    ((out.single as Map)['duties'] as List).clear();
    expect(rows.items.single.duties, hasLength(1));
  });

  test('an infinite colour is left alone, not thrown on, and is an issue', () {
    final rows = ImportRows.parse([
      {
        'date': '2026-10-04',
        'duties': [],
        'events': [
          {'name': '聖餐', 'color': double.infinity},
        ],
      },
    ]);
    expect(rows.items.single.events!.single.rawColor, double.infinity);
    expect(rows.items.single.issues.map((i) => i.code), [
      ImportIssueCode.eventColor,
    ]);
  });

  test('editing returns new rows and leaves the old ones alone', () {
    final rows = ImportRows.parse([
      {'date': '2026-10-04', 'duties': []},
    ]);
    final next = rows
        .withDate(0, Day(2026, 10, 11))
        .withDuty(0, null, role: ' 招待 ', people: const [' 甲 ', ' ', '乙'])
        .withEvent(0, null, name: ' 聖餐 ', color: 2);
    expect(rows.items.single.rawDate, '2026-10-04');
    expect(next.toJson(), [
      {
        'date': '2026-10-11',
        'duties': [
          {
            'role': '招待',
            'people': ['甲', '乙'],
          },
        ],
        'events': [
          {'name': '聖餐', 'color': 2},
        ],
      },
    ]);
    expect(next.withoutDuty(0, 0).items.single.duties, isEmpty);
    expect(next.withoutEvent(0, 0).items.single.events, isEmpty);
    expect(
      identical(rows.withDate(5, Day(2026, 10, 11)), rows),
      isTrue,
      reason: 'no such row: nothing changes',
    );
  });

  test('a rename puts the new name where the old one was, once', () {
    final rows = ImportRows.parse([
      {
        'date': '2026-10-04',
        'duties': [
          {
            'role': '司會',
            'people': [' 美玉 ', '陳小明', '李美玉'],
          },
        ],
      },
    ]);
    expect(rows.renamed('美玉', '李美玉').toJson(), [
      {
        'date': '2026-10-04',
        'duties': [
          {
            'role': '司會',
            'people': ['李美玉', '陳小明'],
          },
        ],
      },
    ]);
  });

  test('scoped keeps only the duties asked for and drops events', () {
    final rows = ImportRows.parse([
      {
        'date': '2026-10-04',
        'duties': [
          {'role': '司會', 'people': []},
          {'role': '招待', 'people': []},
        ],
        'events': [
          {'name': '聖餐'},
        ],
      },
    ]);
    expect(rows.scopedTo((role) => role == '招待').toJson(), [
      {
        'date': '2026-10-04',
        'duties': [
          {'role': '招待', 'people': []},
        ],
      },
    ]);
  });

  test('duties answered as others are named so on every day, merged with one already there', () {
    final rows = ImportRows.parse([
      {
        'date': '2026-10-04',
        'duties': [
          {
            'role': '敬拜',
            'people': ['李美玉'],
          },
          {
            'role': '敬拜主領',
            'people': ['陳志豪', '李美玉'],
          },
        ],
      },
      {
        'date': '2026-10-11',
        'duties': [
          {
            'role': '講道',
            'people': ['王牧師'],
          },
        ],
      },
    ]);
    expect(rows.withDutiesAs(const {'敬拜': '敬拜主領', '講道': '講道'}).toJson(), [
      {
        'date': '2026-10-04',
        'duties': [
          {
            'role': '敬拜主領',
            'people': ['李美玉', '陳志豪'],
          },
        ],
      },
      {
        'date': '2026-10-11',
        'duties': [
          {
            'role': '講道',
            'people': ['王牧師'],
          },
        ],
      },
    ]);
    expect(rows.items.first.duties!.first.role, '敬拜', reason: 'the rows as read stay as they are');
  });

  test('a duty answered notImported is on no row, and the rows keep it', () {
    final rows = ImportRows.parse([
      {
        'date': '2026-10-11',
        'duties': [
          {
            'role': ' 備註 ',
            'people': ['聖餐'],
          },
        ],
      },
    ]);
    final shown = rows.withDutiesAs({'備註': notImported});
    expect(shown.items.single.duties, isEmpty);
    expect(shown.items.single.emptied, isTrue);
    expect(shown.names, isEmpty);
    expect(rows.names, {'聖餐'});
  });
}
