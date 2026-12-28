import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/roster_import.dart';
import 'package:martha/domain/staff_order.dart';

// 照片上空白的服事項目 (#263): those days have no such duty unless ticked.
const service = Service(id: 'sunday', name: '主日', weekdays: [7], duties: ['司會', '司琴', '導播']);
const members = [Member(uid: 'u1', name: '陳小明'), Member(uid: 'u2', name: '林大華')];
final today = Day(2026, 10, 1);
final d4 = Day(2026, 10, 4), d11 = Day(2026, 10, 11);

Map<String, Object> row(Day day, Map<String, List<String>> duties) => {
  'date': '$day',
  'duties': [
    for (final e in duties.entries) {'role': e.key, 'people': e.value},
  ],
};

/// 導播 named on the 4th, blank on the 11th.
final sheet = [
  row(d4, {
    '司會': ['陳小明'],
    '導播': ['林大華'],
  }),
  row(d11, {
    '司會': ['陳小明'],
    '導播': [],
  }),
];

ImportPlan plan(
  List<dynamic> rows, {
  List<Roster> saved = const [],
  Set<ImportItem> keep = const {},
  Set<ImportItem> scheduled = const {},
  Set<Day> applyOff = const {},
  bool dropBlank = true,
}) => planImport(
  rows: ImportRows.parse(rows),
  service: service,
  members: members,
  saved: saved,
  order: StaffOrder(),
  today: today,
  keep: keep,
  scheduled: scheduled,
  applyOff: applyOff,
  dropBlank: dropBlank,
);

Roster written(ImportPlan p, Day day) => p.rosters.firstWhere((r) => r.day == day);
List<String> roles(ImportPlan p, Day day) => [for (final d in written(p, day).duties) d.role];
List<String>? people(ImportPlan p, Day day, String role) =>
    written(p, day).duties.where((d) => d.role == role).firstOrNull?.people;
ImportItem duty(Day day, String role) => ImportItem(day, ImportItemKind.duty, role);
Roster savedDay(Day day, List<Duty> duties) => Roster(type: 'sunday', day: day, duties: duties);

void main() {
  test('a day where the sheet leaves a duty blank has no such duty', () {
    final p = plan(sheet);
    expect(roles(p, d11), ['司會', '司琴']);
    expect(people(p, d4, '導播'), ['林大華']);
    expect(p.blanks, {
      '導播': [d11],
    });
    expect(p.notScheduled, {duty(d11, '導播')});
  });

  test('a ticked day is scheduled, with nobody yet, and stays listed to untick', () {
    final p = plan(sheet, scheduled: {duty(d11, '導播')});
    expect(people(p, d11, '導播'), isEmpty);
    expect(p.blanks, {
      '導播': [d11],
    });
    expect(p.notScheduled, isEmpty);
  });

  test('a cell that says 待定 is not blank: it is scheduled with nobody yet', () {
    final p = plan([
      sheet.first,
      row(d11, {
        '司會': ['陳小明'],
        '導播': ['待定'],
      }),
    ]);
    expect(people(p, d11, '導播'), isEmpty);
    expect(p.blanks, isEmpty);
    expect(p.report.unresolved, isEmpty);
  });

  test('someone the app has that day stays on, and the day is not listed', () {
    final p = plan(
      sheet,
      saved: [
        savedDay(d11, const [
          Duty(role: '導播', people: ['林大華'], uids: {'林大華': 'u2'}),
        ]),
      ],
    );
    expect(people(p, d11, '導播'), ['林大華']);
    expect(p.blanks, isEmpty);
  });

  test('an empty duty the app has that day is taken off, not counted as added', () {
    final p = plan(
      sheet,
      saved: [
        savedDay(d11, const [
          Duty(role: '司會', people: ['陳小明'], uids: {'陳小明': 'u1'}),
          Duty(role: '導播'),
        ]),
      ],
    );
    expect(roles(p, d11), ['司會']);
    final change = p.changes[Roster.idFor('sunday', d11)]!;
    final summary = importDaySummary(importDiffRows(change.before, change.after), const {});
    expect((summary.added, summary.changed, summary.filled, summary.dropped), (0, 0, 0, 1));
    expect(summary.isEmpty, isFalse);
  });

  test('a column blank on every day is left as before', () {
    final p = plan([
      row(d4, {
        '司會': ['陳小明'],
        '導播': [],
      }),
      row(d11, {
        '司會': ['陳小明'],
        '導播': [],
      }),
    ]);
    expect(people(p, d4, '導播'), isEmpty);
    expect(people(p, d11, '導播'), isEmpty);
    expect(p.blanks, isEmpty);
  });

  test('a duty taken off a saved day is not put back by a column blank on every day', () {
    final rows = [
      row(d11, {
        '司會': ['陳小明'],
        '導播': [],
      }),
    ];
    final saved = savedDay(d11, const [Duty(role: '司會'), Duty(role: '司琴')]);
    final p = plan(rows, saved: [saved]);
    expect(roles(p, d11), ['司會', '司琴']);
    expect(p.blanks, {
      '導播': [d11],
    });
    expect(p.notScheduled, {duty(d11, '導播')});
    expect(people(plan(rows, saved: [saved], scheduled: {duty(d11, '導播')}), d11, '導播'), isEmpty);
  });

  test('a day blank throughout takes nothing off, and nobody off it', () {
    final p = plan(
      [
        sheet.first,
        row(d11, {'司會': [], '導播': []}),
      ],
      saved: [
        savedDay(d11, const [
          Duty(role: '司會', people: ['陳小明'], uids: {'陳小明': 'u1'}),
          Duty(role: '導播'),
        ]),
      ],
    );
    expect(people(p, d11, '司會'), ['陳小明']);
    expect(people(p, d11, '導播'), isEmpty);
    expect(p.blanks, isEmpty);
  });

  test('past days and days with no meeting left unticked do not count', () {
    final p = plan(
      [
        sheet.first,
        row(Day(2026, 9, 27), {
          '司會': ['陳小明'],
          '導播': [],
        }),
        sheet.last,
      ],
      saved: [Roster(type: 'sunday', day: d11, noService: true)],
    );
    expect(p.blanks, isEmpty);
  });

  test('a day unticked is not written and does not count', () {
    final p = plan(sheet, keep: {duty(d11, '司會'), duty(d11, '司琴')});
    expect([for (final r in p.rosters) r.day], [d4]);
    expect(p.blanks, isEmpty);
  });

  test('a day unticked that only takes an empty duty off is not written', () {
    final saved = savedDay(d11, const [
      Duty(role: '司會', people: ['陳小明'], uids: {'陳小明': 'u1'}),
      Duty(role: '導播'),
    ]);
    final p = plan(sheet, saved: [saved], keep: {duty(d11, '導播')});
    expect([for (final r in p.rosters) r.day], [d4]);
    expect(p.blanks, isEmpty);
  });

  test('no day is left without a duty', () {
    final saved = savedDay(d11, const [Duty(role: '導播')]);
    final p = plan(sheet, saved: [saved], keep: {duty(d11, '司會')});
    expect(p.changes[Roster.idFor('sunday', d11)], isNull);
    expect(p.rosters.every((r) => r.duties.isNotEmpty), isTrue);
  });

  // 只在這幾天加: the days someone is on it.
  group('a duty the service lacks', () {
    final drums = [
      row(d4, {
        '司會': ['陳小明'],
        '鼓': ['林大華'],
      }),
      row(d11, {
        '司會': ['陳小明'],
        '鼓': [],
      }),
    ];

    test('is not added to a day the sheet leaves it blank, unless ticked', () {
      final p = plan(drums);
      expect(people(p, d4, '鼓'), ['林大華']);
      expect(roles(p, d11), ['司會', '司琴', '導播']);
      expect(p.blanks, {
        '鼓': [d11],
      });
      expect(p.notScheduled, {duty(d11, '鼓')});
      expect(people(plan(drums, scheduled: {duty(d11, '鼓')}), d11, '鼓'), isEmpty);
    });

    test('is not added by a column or a day blank throughout', () {
      final p = plan([
        row(d4, {'司會': [], '鼓': []}),
        row(d11, {
          '司會': ['陳小明'],
          '鼓': [],
        }),
      ]);
      expect(roles(p, d4), ['司會', '司琴', '導播']);
      expect(roles(p, d11), ['司會', '司琴', '導播']);
      expect(p.blanks, {
        '鼓': [d4, d11],
      });
    });

    test('stays on a saved day that has it', () {
      final p = plan(
        drums,
        saved: [
          savedDay(d11, const [Duty(role: '司會'), Duty(role: '鼓')]),
        ],
      );
      expect(people(p, d11, '鼓'), isEmpty);
      expect(p.blanks, isEmpty);
    });

    test('a new day unticked but for that blank is not written', () {
      final p = plan(drums, keep: {duty(d11, '司會')});
      expect([for (final r in p.rosters) r.day], [d4]);
      expect(p.blanks, isEmpty);
    });
  });

  final theirs = savedDay(d11, const [
    Duty(role: '導播', people: ['林大華'], uids: {'林大華': 'u2'}),
  ]);

  test('someone who arranges only some duties keeps who is on too, and takes no duty off', () {
    final p = plan(sheet, dropBlank: false, saved: [theirs]);
    expect(people(p, d11, '導播'), ['林大華']);
    expect(p.blanks, isEmpty);
    final change = p.changes[Roster.idFor('sunday', d11)]!;
    expect(importDiffRows(change.before, change.after).map((r) => r.item), isNot(contains(duty(d11, '導播'))));
    expect(roles(plan(sheet, dropBlank: false), d11), ['司會', '司琴', '導播']);
  });

  // The 11th read as the 4th, then set right in the preview (#275).
  test('a blank row dated onto a day with someone on the duty leaves them on', () {
    final read = ImportRows.parse([
      row(d4, {
        '司會': ['陳小明'],
        '導播': [],
      }),
    ]);
    final p = planImport(
      rows: read.withDate(0, d11),
      read: read,
      service: service,
      members: members,
      saved: [theirs],
      order: StaffOrder(),
      today: today,
      dropBlank: false,
    );
    expect(people(p, d11, '導播'), ['林大華']);
  });

  test('replacing a day keeps who is on a duty the sheet leaves blank', () {
    final p = planImport(
      rows: ImportRows.parse(sheet),
      service: service,
      members: members,
      saved: [theirs],
      order: StaffOrder(),
      today: today,
      mode: ImportMode.replace,
    );
    expect(people(p, d11, '導播'), ['林大華']);
  });

  test('a word for nobody yet in any language stays apart from blank', () {
    for (final word in ['TBD', ' 未定 ', '미정']) {
      final rows = ImportRows.parse([
        row(d11, {
          '導播': [word],
        }),
      ]);
      expect(rows.items.single.duties!.single.people, ['待定'], reason: word);
      expect(rows.items.single.names, isEmpty, reason: word);
    }
  });

  group('the photo service says which cells read 待定', () {
    final read = [
      row(d11, {'司會': [], '導播': []}),
    ];
    List<Object?> peopleOf(List<dynamic> rows) => [
      for (final d in (rows.single as Map)['duties'] as List) (d as Map)['people'],
    ];

    test('those are marked, the rest stay blank', () {
      final marked = withUndecided(read, [
        {'date': '2026-10-11', 'role': '導播'},
      ]);
      expect(peopleOf(marked), [
        <String>[],
        ['待定'],
      ]);
    });

    test('a backend that does not say: every empty cell is 待定, as before', () {
      expect(peopleOf(withUndecided(read, null)), [
        ['待定'],
        ['待定'],
      ]);
    });
  });
}
