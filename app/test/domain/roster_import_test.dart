import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/roster_import.dart';
import 'package:martha/domain/staff_order.dart';

const service = Service(
  id: 'sunday',
  name: '主日',
  weekdays: [7],
  duties: ['司會', '司琴', '招待'],
  events: [EventTag(name: '聖餐', color: 0)],
);
const members = [
  Member(uid: 'u1', name: '陳小明'),
  Member(uid: 'u2', name: '林大華'),
  Member(uid: 'u3', name: '黃雅婷'),
  Member(uid: 'u4', name: '王大明'),
  Member(uid: 'u5', name: '李大明'),
  Member(uid: 'u6', name: '陳志明'),
];
final today = Day(2026, 10, 1);

ImportPlan plan(
  List<dynamic> rows, {
  List<Roster> saved = const [],
  StaffOrder? order,
  Set<ImportItem> keep = const {},
  Set<Day> applyOff = const {},
}) => planImport(
  rows: ImportRows.parse(rows),
  service: service,
  members: members,
  saved: saved,
  order: order ?? StaffOrder(),
  today: today,
  keep: keep,
  applyOff: applyOff,
);

void main() {
  similarDutyTests();
  honorificTests();

  test('invalid import data reports language-neutral issues with item positions', () {
    final p = plan([
      {
        'date': '2026-10-04',
        'duties': [
          {'role': '司會', 'people': []},
          {
            'role': '司琴',
            'people': [42],
          },
        ],
        'events': [
          {'name': '聖餐', 'color': 10},
        ],
      },
    ]);
    final issues = List<Object>.from(p.report.errors[1]!);
    expect(issues, isNot(contains(isA<String>())));
    expect(p.report.errors[1]!.map((issue) => issue.code), [ImportIssueCode.peopleArray, ImportIssueCode.eventColor]);
    expect(p.report.errors[1]!.first.args, {'index': 2});
    expect(p.report.errors[1]!.last.args, {'index': 1});
  });

  test(
    'duplicate full names need a confirmed UID, and a removed confirmed member cannot fall back to name matching',
    () {
      const duplicates = [Member(uid: 'a', name: '陳小明'), Member(uid: 'b', name: '陳小明')];
      final rows = [
        {
          'date': '2026-10-04',
          'duties': [
            {
              'role': '司會',
              'people': ['陳小明'],
            },
          ],
        },
      ];
      ImportPlan withMembers(List<Member> current, {Map<String, ImportPersonChoice> choices = const {}}) => planImport(
        rows: ImportRows.parse(rows),
        service: service,
        members: current,
        saved: const [],
        order: StaffOrder(),
        today: today,
        people: choices,
      );
      final unresolved = withMembers(duplicates);
      expect(unresolved.canApply, isFalse);
      expect(unresolved.report.unresolved['陳小明']!.map((m) => m.uid), ['a', 'b']);
      final confirmed = withMembers(duplicates, choices: const {'陳小明': ImportPersonChoice.member('b')});
      expect(confirmed.canApply, isTrue);
      expect(confirmed.rosters.single.duties.first.uids, {'陳小明': 'b'});
      final stale = withMembers([duplicates.first], choices: const {'陳小明': ImportPersonChoice.member('b')});
      expect(stale.canApply, isFalse);
      expect(stale.rosters.single.duties.first.uids, isEmpty);
    },
  );

  test('legacy event colors and alternate shapes cannot be accepted as canonical data', () {
    for (final event in [
      '聖餐',
      {'name': '聖餐', 'color': 0xffe53935},
      {'name': '聖餐', 'color': '0'},
      {'name': '聖餐', 'color': 4.5},
      {'name': '聖餐', 'color': -1},
      {'name': '聖餐', 'color': 10},
      // None is a 每週主題 now: see export_test.
      {'name': '聖餐', 'color': 0, 'argb': 1},
    ]) {
      final p = plan([
        {
          'date': '2026-10-04',
          'duties': [],
          'events': [event],
        },
      ]);
      expect(p.canApply, isFalse, reason: '$event');
      expect(p.report.errors[1], isNotEmpty, reason: '$event');
    }
  });

  test('a whole-number color that arrives as a double (web) is accepted and becomes an int', () {
    final rows = [
      {
        'date': '2026-10-04',
        'duties': [],
        'events': [
          {'name': '聖餐', 'color': 4.0},
        ],
      },
    ];
    final p = plan(rows);
    expect(p.report.errors[1] ?? const [], isEmpty);
    expect(p.canApply, isTrue);
    final normalized = normalizeImportRows(rows);
    final color = ((normalized.single as Map)['events'] as List).single['color'];
    expect(color, isA<int>());
    expect(color, 4);
  });

  test('normalizeImportRows leaves an infinite color alone instead of throwing', () {
    final rows = [
      {
        'date': '2026-10-04',
        'duties': [],
        'events': [
          {'name': '聖餐', 'color': double.infinity},
        ],
      },
    ];
    final normalized = normalizeImportRows(rows);
    expect(((normalized.single as Map)['events'] as List).single['color'], double.infinity);
    expect(plan(rows).canApply, isFalse);
  });

  test('exact unique names link a UID, and so does an abbreviation only one member fits', () {
    final p = plan([
      {
        'date': '2026-10-04',
        'duties': [
          {
            'role': '司會',
            'people': ['小明'],
          },
          {
            'role': '招待',
            'people': ['林大華'],
          },
        ],
      },
    ]);
    final r = p.rosters.single;
    expect(r.duties.firstWhere((d) => d.role == '司會').people, ['陳小明']);
    expect(r.duties.firstWhere((d) => d.role == '司會').uids, {'陳小明': 'u1'});
    expect(r.duties.firstWhere((d) => d.role == '招待').uids, {'林大華': 'u2'});
    expect(p.report.guessed['小明']?.uid, 'u1');
    expect(p.report.unresolved, isEmpty);
  });

  test('malformed people and legacy event strings are invalid rows, not successful imports', () {
    final p = plan([
      {'date': '2026-10-04', 'duties': []},
      {
        'date': '2026-10-11',
        'duties': [
          {
            'role': '司琴',
            'people': [42],
          },
        ],
        'events': ['聖餐'],
      },
    ]);
    expect(p.report.badRows, [2]);
    expect(p.rosters.map((r) => r.day.key), ['2026-10-04']);
  });

  test('confirmed candidate binds its UID; explicit guest never auto-links an exact name', () {
    final p = planImport(
      rows: ImportRows.parse([
        {
          'date': '2026-10-04',
          'duties': [
            {
              'role': '招待',
              'people': ['小明', '林大華'],
            },
          ],
        },
      ]),
      service: service,
      members: members,
      saved: const [],
      order: StaffOrder(),
      today: today,
      people: const {
        '小明': ImportPersonChoice.member('u1'),
        '林大華': ImportPersonChoice.guest(),
      },
    );
    final duty = p.rosters.single.duties.firstWhere((d) => d.role == '招待');
    expect(duty.people, ['陳小明', '林大華']);
    expect(duty.uids, {'陳小明': 'u1'});
    expect(p.canApply, isTrue);
  });

  test('canonical event colors survive import and member sheet order is applied', () {
    final order = StaffOrder({
      '招待': ['林大華', '陳小明'],
    });
    final p = plan([
      {
        'date': '2026-10-04',
        'duties': [
          {
            'role': '招待',
            'people': ['陳小明', '林大華'],
          },
        ],
        'events': [
          {'name': '聖餐', 'color': 5},
        ],
      },
    ], order: order);
    expect(p.rosters.single.events, [const EventTag(name: '聖餐', color: 5)]);
    expect(p.order.rankingOf('招待'), ['陳小明', '林大華']);
    expect(p.rosters.single.duties.firstWhere((d) => d.role == '招待').people, ['陳小明', '林大華']);
  });

  test('merge preserves unmentioned duties and events; replacement exposes what will be removed', () {
    final before = Roster(
      type: 'sunday',
      day: Day(2026, 10, 4),
      duties: const [
        Duty(role: '司會', people: ['林大華'], uids: {'林大華': 'u2'}),
      ],
      events: const [EventTag(name: '聖餐', color: 0)],
    );
    final rows = [
      {
        'date': '2026-10-04',
        'duties': [
          {
            'role': '司琴',
            'people': ['陳小明'],
          },
        ],
        'events': [
          {'name': '浸禮', 'color': 2},
        ],
      },
    ];
    final merged = plan(rows, saved: [before]);
    expect(merged.rosters.single.duties.map((d) => d.role), ['司會', '司琴']);
    expect(merged.rosters.single.events.map((e) => e.name), ['聖餐', '浸禮']);
    final replacement = planImport(
      rows: ImportRows.parse(rows),
      service: service,
      members: members,
      saved: [before],
      order: StaffOrder(),
      today: today,
      mode: ImportMode.replace,
    );
    expect(replacement.rosters.single.duties.map((d) => d.role), ['司琴']);
    expect(replacement.rosters.single.events.map((e) => e.name), ['浸禮']);
    expect(replacement.changes[before.id]!.before, before);
    expect(replacement.changes[before.id]!.after, replacement.rosters.single);
  });

  test('unresolved names and invalid rows block apply', () {
    final unresolved = plan([
      {
        'date': '2026-10-04',
        'duties': [
          {
            'role': '司琴',
            'people': ['陳大文'],
          },
        ],
      },
    ]);
    expect(unresolved.canApply, isFalse);
    expect(unresolved.report.unresolved.keys, ['陳大文']);
    final invalid = plan([
      {'date': '2026-10-04', 'duties': []},
      {
        'date': '2026-10-11',
        'duties': [
          {'role': '司琴', 'people': null},
        ],
      },
    ]);
    expect(invalid.canApply, isFalse);
    expect(invalid.report.errors[2], isNotEmpty);
  });

  test('a word for nobody yet on the sheet is an empty duty, not a name', () {
    final p = plan([
      {
        'date': '2026-10-04',
        'duties': [
          {
            'role': '司琴',
            'people': [' 待定 '],
          },
          {
            'role': '鼓',
            'people': ['TBD', '陳小明', '未定'],
          },
        ],
      },
    ]);
    expect(p.report.unresolved, isEmpty);
    expect(p.rosters.single.duties.firstWhere((d) => d.role == '司琴').people, isEmpty);
    expect(p.rosters.single.duties.firstWhere((d) => d.role == '鼓').people, ['陳小明']);
  });

  test('preview reports repairable qualification, duty and common-event gaps without changing settings', () {
    final p = plan([
      {
        'date': '2026-10-04',
        'duties': [
          {
            'role': '鼓',
            'people': ['陳小明'],
          },
        ],
        'events': [
          {'name': '浸禮', 'color': 2},
        ],
      },
    ]);
    expect(p.report.unknownDuties, {'鼓'});
    expect(p.report.missingQualifications.single.member.uid, 'u1');
    expect(p.report.missingQualifications.single.role, '鼓');
    expect(p.report.unknownEvents, [const EventTag(name: '浸禮', color: 2)]);
    expect(p.canApply, isTrue, reason: 'one-day arrangements do not grant settings or member permissions');
    expect(service.duties, ['司會', '司琴', '招待']);
    expect(members.first.zones, isEmpty);
  });

  test('full exact names bind UIDs and canonical events keep the supplied palette color', () {
    final p = plan([
      {
        'date': '2026-10-04',
        'duties': [
          {
            'role': '司會',
            'people': ['陳小明'],
          },
          {
            'role': '招待',
            'people': ['林大華', '陳小明'],
          },
        ],
        'events': [
          {'name': '聖餐', 'color': 0},
        ],
      },
    ]);
    final r = p.rosters.single;
    final mc = r.duties.firstWhere((d) => d.role == '司會');
    expect(mc.people, ['陳小明']);
    expect(mc.uids, {'陳小明': 'u1'});
    expect(r.events.single.color, 0, reason: 'common event colour');
    expect(r.duties.map((d) => d.role), ['司會', '司琴', '招待'], reason: 'template duties kept');
    expect(p.report.isClean, isTrue);
  });

  test('a suffix two members share is written as is and reported', () {
    final p = plan([
      {
        'date': '2026-10-04',
        'duties': [
          {
            'role': '司會',
            'people': ['大明'],
          },
        ],
      },
    ]);
    final mc = p.rosters.single.duties.firstWhere((d) => d.role == '司會');
    expect(mc.people, ['大明']);
    expect(mc.uids, isEmpty);
    expect(p.report.ambiguous, {'大明'});
  });

  test('a name with the family name left off, and only one member, is that member, and can be changed', () {
    final rows = [
      {
        'date': '2026-10-04',
        'duties': [
          {
            'role': '司琴',
            'people': ['小明', '林大華'],
          },
        ],
      },
    ];
    final p = plan(rows);
    final piano = p.rosters.single.duties.firstWhere((d) => d.role == '司琴');
    expect(piano.people, ['陳小明', '林大華']);
    expect(piano.uids, {'陳小明': 'u1', '林大華': 'u2'});
    expect({for (final e in p.report.guessed.entries) e.key: e.value.uid}, {'小明': 'u1'});
    expect(p.report.unresolved, isEmpty);
    expect(p.canApply, isTrue);
    // What someone chose wins over the guess.
    ImportPlan choosing(Map<String, ImportPersonChoice> choices) => planImport(
      rows: ImportRows.parse(rows),
      service: service,
      members: members,
      saved: const [],
      order: StaffOrder(),
      today: today,
      people: choices,
    );
    final guest = choosing({'小明': const ImportPersonChoice.guest()});
    expect(guest.rosters.single.duties.firstWhere((d) => d.role == '司琴').people, ['小明', '林大華']);
    expect(guest.report.guessed, isEmpty);
    expect(guest.report.guests, {'小明'}, reason: 'arranged this once stays listed, to change');
    final other = choosing({'小明': const ImportPersonChoice.member('u2')});
    expect(other.rosters.single.duties.firstWhere((d) => d.role == '司琴').people, ['林大華']);
    expect(other.report.chosen['小明']?.uid, 'u2');
    expect(other.report.guessed, isEmpty);
    // A member of the same name as the photo's is listed too.
    final same = choosing({'林大華': const ImportPersonChoice.member('u2')});
    expect(same.report.chosen['林大華']?.uid, 'u2');
  });

  test('a name one character off one member is asked, even when it is the only one', () {
    final p = plan([
      {
        'date': '2026-10-04',
        'duties': [
          {
            'role': '司琴',
            'people': ['陳志豪', '雅亭'],
          },
        ],
      },
    ]);
    expect(p.report.guessed, isEmpty);
    expect(p.report.unresolved['陳志豪']!.map((m) => m.uid), ['u6']);
    expect(p.report.unresolved['雅亭']!.map((m) => m.uid), ['u3']);
    expect(p.rosters.single.duties.firstWhere((d) => d.role == '司琴').uids, isEmpty);
    expect(p.canApply, isFalse);
  });

  test('two or more members it could be, or one character, is asked', () {
    final p = plan([
      {
        'date': '2026-10-04',
        'duties': [
          {
            'role': '司琴',
            'people': ['大明', '明'],
          },
        ],
      },
    ]);
    expect(p.report.guessed, isEmpty);
    expect(p.report.unresolved['大明']!.map((m) => m.uid), ['u4', 'u5']);
    expect(p.report.unresolved['明'], isEmpty);
    expect(p.canApply, isFalse);
  });

  test('similarMembers: the family name left off, or the same ending but for one character', () {
    List<String> near(String name) => similarMembers(name, members).map((m) => m.uid).toList();
    expect(near('小明'), ['u1']);
    expect(near('大明'), ['u4', 'u5']);
    expect(near('陳志豪'), ['u6']);
    expect(near('志豪'), ['u6'], reason: 'the ending 志明 with one character off');
    expect(near('明'), isEmpty);
    expect(near('張三豐'), isEmpty);
  });

  test('empty people clears a mentioned duty; an unmentioned duty is kept in merge mode', () {
    final p = plan(
      [
        {
          'date': '2026-10-04',
          'duties': [
            {
              'role': '司會',
              'people': [],
            },
          ],
        },
      ],
      saved: [
        Roster(
          type: 'sunday',
          day: Day(2026, 10, 4),
          duties: const [
            Duty(role: '司琴', people: ['林大華']),
          ],
        ),
      ],
    );
    final r = p.rosters.single;
    expect(r.duties.firstWhere((d) => d.role == '司會').people, isEmpty);
    expect(r.duties.firstWhere((d) => d.role == '司琴').people, ['林大華'], reason: 'unmentioned duty stays');
  });

  test('past days, duplicates, unknown duties and broken rows are reported', () {
    final p = plan([
      {'date': '2026-09-27', 'duties': []},
      {
        'date': '2026-10-04',
        'duties': [
          {
            'role': '鼓',
            'people': ['陳小明'],
          },
        ],
      },
      {'date': '2026-10-04', 'duties': []},
      'garbage',
      {'date': '10/11'},
      {'date': 20261018},
    ]);
    expect(p.report.pastDays, ['2026-09-27']);
    expect(p.report.unknownDuties, {'鼓'});
    expect(p.report.badRows, [3, 4, 5, 6]);
    expect(p.rosters.length, 1);
  });

  test('importing events cannot relearn ordering from unmentioned saved duties', () {
    final order = StaffOrder({
      '招待': ['陳小明', '林大華'],
    });
    final p = plan(
      [
        {
          'date': '2026-10-04',
          'duties': [],
          'events': [
            {'name': '聖餐', 'color': 0},
          ],
        },
      ],
      order: order,
      saved: [
        Roster(
          type: 'sunday',
          day: Day(2026, 10, 4),
          duties: const [
            Duty(role: '招待', people: ['林大華', '陳小明'], uids: {'林大華': 'u2', '陳小明': 'u1'}),
          ],
        ),
      ],
    );
    expect(p.order, order);
  });

  test('each invalid row has a clear error and duplicate dates never report successful apply', () {
    final p = plan([
      {'date': '2026-10-04', 'duties': []},
      {'date': '2026-10-04', 'duties': []},
      'not a row',
    ]);
    expect(p.canApply, isFalse);
    expect(p.report.errors[2]!.single.code, ImportIssueCode.duplicateDate);
    expect(p.report.errors[3]!.single.code, ImportIssueCode.rowObject);
  });

  test('two sheet labels confirmed as one person put them on the duty once', () {
    final p = planImport(
      rows: ImportRows.parse([
        {
          'date': '2026-10-04',
          'duties': [
            {
              'role': '招待',
              'people': ['小明', '陳小明'],
            },
          ],
        },
      ]),
      service: service,
      members: members,
      saved: const [],
      today: today,
      order: StaffOrder(),
      people: const {'小明': ImportPersonChoice.member('u1')},
    );
    expect(p.canApply, isTrue);
    expect(p.report.badRows, isEmpty);
    final duty = p.rosters.single.duties.firstWhere((d) => d.role == '招待');
    expect(duty.people, ['陳小明']);
    expect(duty.uids, {'陳小明': 'u1'});
  });

  test('a guest sharing a member name cannot alter that member staff ranking', () {
    final p = planImport(
      rows: ImportRows.parse([
        {
          'date': '2026-10-04',
          'duties': [
            {
              'role': '招待',
              'people': ['林大華', '陳小明'],
            },
          ],
        },
      ]),
      service: service,
      members: members,
      saved: const [],
      today: today,
      order: StaffOrder({
        '招待': ['陳小明', '林大華'],
      }),
      people: const {'林大華': ImportPersonChoice.guest()},
    );
    expect(p.order.rankingOf('招待'), ['陳小明', '林大華']);
  });

  test('learns staff order from the sheet, members only', () {
    final p = plan(
      [
        for (final d in ['2026-10-04', '2026-10-11'])
          {
            'date': d,
            'duties': [
              {
                'role': '招待',
                'people': ['黃雅婷', '外請', '陳小明'],
              },
            ],
          },
      ],
      order: StaffOrder({
        '招待': ['陳小明', '林大華'],
      }),
    );
    expect(p.order.rankingOf('招待'), ['黃雅婷', '陳小明', '林大華']);
    expect(p.rosters.first.duties.firstWhere((d) => d.role == '招待').people, ['黃雅婷', '陳小明', '外請']);
  });

  group('keeping what is saved', () {
    final day = Day(2026, 10, 11);
    final saved = Roster(
      type: 'sunday',
      day: day,
      saved: true,
      duties: const [
        Duty(role: '司會', people: ['王大明'], uids: {'王大明': 'u4'}),
        Duty(role: '司琴', people: ['林大華'], uids: {'林大華': 'u2'}),
      ],
      events: const [EventTag(name: '聖餐', color: 0)],
    );
    final rows = [
      {
        'date': '2026-10-11',
        'duties': [
          {
            'role': '司會',
            'people': ['陳小明'],
          },
          {
            'role': '司琴',
            'people': ['黃雅婷'],
          },
        ],
        'events': [
          {'name': '聖餐', 'color': 3},
          {'name': '浸禮', 'color': 1},
        ],
      },
    ];
    ImportItem duty(String role) => ImportItem(day, ImportItemKind.duty, role);
    ImportItem event(String name) => ImportItem(day, ImportItemKind.event, name);
    List<String> names(ImportPlan p, String role) => p.rosters.single.duties.firstWhere((d) => d.role == role).people;
    final everything = {duty('司會'), duty('司琴'), event('聖餐'), event('浸禮')};

    test('a kept duty is not written, the others are, and the diff still lists both', () {
      final p = plan(rows, saved: [saved], keep: {duty('司會')});
      expect(names(p, '司會'), ['王大明']);
      expect(names(p, '司琴'), ['黃雅婷']);
      final shown = p.proposed.values.single;
      expect(importDiffRows(shown.before, shown.after).map((r) => r.item), [
        duty('司會'),
        duty('司琴'),
        event('聖餐'),
        event('浸禮'),
      ]);
      expect(shown.after.duties.first.people, ['陳小明'], reason: "the photo's, to tick again");
    });

    test('a kept new event is not added and a kept colour stays', () {
      final p = plan(rows, saved: [saved], keep: {event('浸禮'), event('聖餐')});
      expect(p.rosters.single.events, [const EventTag(name: '聖餐', color: 0)]);
    });

    test('a kept duty teaches no staff order and asks for no qualification', () {
      final kept = plan(rows, saved: [saved], keep: {duty('司會')});
      expect(kept.report.missingQualifications.map((q) => q.role), ['司琴']);
      expect(kept.order.rankingOf('司會'), isEmpty);
      final all = plan(rows, saved: [saved]);
      expect(all.report.missingQualifications.map((q) => q.role), ['司會', '司琴']);
    });

    test('a name nobody confirmed does not block once its duty is kept', () {
      final unknown = [
        {
          'date': '2026-10-11',
          'duties': [
            {
              'role': '司會',
              'people': ['外人甲'],
            },
          ],
        },
      ];
      expect(plan(unknown, saved: [saved]).canApply, isFalse);
      expect(plan(unknown, saved: [saved], keep: {duty('司會')}).report.unresolved, isEmpty);
    });

    test('a day whose every change is kept is not written, but still listed', () {
      final p = plan(rows, saved: [saved], keep: everything);
      expect(p.rosters, isEmpty);
      expect(p.changes, isEmpty);
      expect(p.canApply, isFalse);
      expect(p.proposed, hasLength(1));
    });

    test('a day not saved yet, all kept, is not written as an empty roster', () {
      final p = plan(rows, keep: everything);
      expect(p.rosters, isEmpty);
      expect(p.proposed, hasLength(1));
    });

    test('a day with nothing in the diff to keep is written as before', () {
      final same = [
        {
          'date': '2026-10-11',
          'duties': [
            {
              'role': '司會',
              'people': ['王大明'],
            },
          ],
        },
      ];
      expect(plan(same, saved: [saved]).rosters, hasLength(1));
    });

    test('replacing puts a kept removal back', () {
      final p = planImport(
        rows: ImportRows.parse([
          {
            'date': '2026-10-11',
            'duties': [
              {
                'role': '司會',
                'people': ['陳小明'],
              },
            ],
          },
        ]),
        service: service,
        members: members,
        saved: [saved],
        order: StaffOrder(),
        today: today,
        mode: ImportMode.replace,
        keep: {duty('司琴'), event('聖餐')},
      );
      expect(names(p, '司琴'), ['林大華']);
      expect(p.rosters.single.events, [const EventTag(name: '聖餐', color: 0)]);
      expect(names(p, '司會'), ['陳小明']);
    });
  });

  group('a day whose meeting was moved (#93)', () {
    final out = Roster(
      type: 'sunday',
      day: Day(2026, 10, 4),
      noService: true,
      noServiceReason: '改期',
      movedTo: Day(2026, 10, 6),
      duties: const [Duty(role: '司會')],
    );
    final into = Roster(
      type: 'sunday',
      day: Day(2026, 10, 11),
      movedFrom: Day(2026, 10, 9),
      duties: const [Duty(role: '司會')],
    );
    final rows = [
      for (final d in ['2026-10-04', '2026-10-11'])
        {
          'date': d,
          'duties': [
            {
              'role': '司會',
              'people': ['陳小明'],
            },
          ],
        },
    ];

    for (final mode in ImportMode.values) {
      test('keeps noService, movedTo and movedFrom on import ($mode)', () {
        final p = planImport(
          rows: ImportRows.parse(rows),
          service: service,
          members: members,
          saved: [out, into],
          order: StaffOrder(),
          today: today,
          mode: mode,
          applyOff: {Day(2026, 10, 4)},
        );
        final a = p.rosters.firstWhere((r) => r.day == Day(2026, 10, 4));
        final b = p.rosters.firstWhere((r) => r.day == Day(2026, 10, 11));
        expect(a.duties.first.people, ['陳小明']);
        expect(a.noService, isTrue);
        expect(a.noServiceReason, '改期');
        expect(a.movedTo, Day(2026, 10, 6));
        expect(b.duties.first.people, ['陳小明']);
        expect(b.movedFrom, Day(2026, 10, 9));
      });
    }
  });

  group('days with no meeting', () {
    final off = Roster(type: 'sunday', day: Day(2026, 10, 4), noService: true);
    final moved = Roster(type: 'sunday', day: Day(2026, 10, 11), noService: true, movedTo: Day(2026, 10, 10));
    final rows = [
      {
        'date': '2026-10-04',
        'duties': [
          {
            'role': '司會',
            'people': ['陳小明'],
          },
          {
            'role': '司琴',
            'people': ['林大華', '黃雅婷'],
          },
        ],
      },
      {
        'date': '2026-10-11',
        'duties': [
          {
            'role': '司會',
            'people': ['陳小明'],
          },
        ],
      },
      {
        'date': '2026-10-18',
        'duties': [
          {
            'role': '司會',
            'people': ['陳小明'],
          },
        ],
      },
    ];

    test('are not written by default, and the other days are', () {
      final p = plan(rows, saved: [off, moved]);
      expect(p.rosters.map((r) => r.day), [Day(2026, 10, 18)]);
      expect(p.proposed.keys, [Roster.idFor('sunday', Day(2026, 10, 18))]);
      expect(p.offDays.keys, [Day(2026, 10, 4), Day(2026, 10, 11)]);
      expect(p.offDays[Day(2026, 10, 4)]!.applied, isFalse);
      expect(p.offDays[Day(2026, 10, 4)]!.movedTo, isNull);
      expect(p.offDays[Day(2026, 10, 11)]!.movedTo, Day(2026, 10, 10));
    });

    test('count the names read, once each', () {
      final p = plan(rows, saved: [off, moved]);
      expect(p.offDays[Day(2026, 10, 4)]!.nameCount, 3);
      expect(p.offDays[Day(2026, 10, 4)]!.read.map((d) => d.role), ['司會', '司琴']);
      expect(p.offDays[Day(2026, 10, 4)]!.read.last.names, ['林大華', '黃雅婷']);
    });

    test('names on them are not asked about', () {
      final p = plan(
        [
          {
            'date': '2026-10-04',
            'duties': [
              {
                'role': '司會',
                'people': ['不認識'],
              },
            ],
          },
        ],
        saved: [off],
      );
      expect(p.report.unresolved, isEmpty);
      expect(p.canApply, isFalse, reason: 'nothing to write');
    });

    test('are written once chosen, and say so', () {
      final p = plan(rows, saved: [off, moved], applyOff: {Day(2026, 10, 4)});
      expect(p.rosters.map((r) => r.day), [Day(2026, 10, 4), Day(2026, 10, 18)]);
      expect(p.offDays[Day(2026, 10, 4)]!.applied, isTrue);
      expect(p.offDays[Day(2026, 10, 11)]!.applied, isFalse);
    });

    test("another service's no-meeting day does not count", () {
      final other = Roster(type: 'youth', day: Day(2026, 10, 4), noService: true);
      final p = plan(rows, saved: [other]);
      expect(p.offDays, isEmpty);
      expect(p.rosters, hasLength(3));
    });
  });

  group("a day's summary", () {
    ImportDiffRow add(String role) => ImportDiffRow(
      ImportItem(Day(2026, 10, 4), ImportItemKind.duty, role),
      ImportDiffKind.add,
      newDuty: Duty(role: role, people: const ['甲']),
    );
    ImportDiffRow change(String role, List<String> old) => ImportDiffRow(
      ImportItem(Day(2026, 10, 4), ImportItemKind.duty, role),
      ImportDiffKind.change,
      oldDuty: Duty(role: role, people: old),
      newDuty: Duty(role: role, people: const ['乙']),
    );

    test('counts new, changed, and those already filled', () {
      final s = importDaySummary([
        add('司會'),
        add('敬拜'),
        change('司琴', const []),
        change('招待', const ['丙']),
      ], const {});
      expect((s.added, s.changed, s.filled), (3, 0, 1));
    });

    test('names the duties whose people it would replace, in the order of the day', () {
      final s = importDaySummary([
        add('司會'),
        change('司琴', const ['丁']),
        change('敬拜', const []),
        change('招待', const ['丙']),
      ], const {});
      expect(s.filledRoles, ['司琴', '招待']);
    });

    test('a kept duty is not named as replaced', () {
      final rows = [
        change('司琴', const ['丁']),
        change('招待', const ['丙']),
      ];
      expect(importDaySummary(rows, {rows[0].item}).filledRoles, ['招待']);
    });

    test('leaves out what is kept', () {
      final rows = [
        add('司會'),
        change('招待', const ['丙']),
      ];
      final s = importDaySummary(rows, {rows[1].item});
      expect((s.added, s.changed, s.filled), (1, 0, 0));
    });

    test('an event changed counts as changed', () {
      final row = ImportDiffRow(
        ImportItem(Day(2026, 10, 4), ImportItemKind.event, '聖餐'),
        ImportDiffKind.change,
        oldEvent: const EventTag(name: '聖餐', color: 1),
        newEvent: const EventTag(name: '聖餐', color: 2),
      );
      final s = importDaySummary([row], const {});
      expect((s.added, s.changed, s.filled), (0, 1, 0));
    });
  });
}

/// Duties on the sheet that nearly are the service's (#127).
void similarDutyTests() {
  Map<String, Object> row(String date, List<String> roles) => {
    'date': date,
    'duties': [
      for (final r in roles) {'role': r, 'people': <String>[]},
    ],
  };
  List<String> roles(List<dynamic> rows) => [
    for (final d in (rows.single as Map)['duties'] as List) (d as Map)['role'] as String,
  ];

  group('dutiesAsSet', () {
    test('one differing only in spaces, width or case is the service’s', () {
      final out = dutiesAsSet(
        [
          row('2026-10-04', ['招 待', 'ＶＯＣＡＬ', '講道']),
        ],
        ['招待', 'Vocal', '講員'],
      );
      expect(roles(out), ['招待', 'Vocal', '講道']);
    });

    test('left as written when two of the service’s would be it', () {
      final out = dutiesAsSet(
        [
          row('2026-10-04', ['招 待']),
        ],
        ['招待', '招　待'],
      );
      expect(roles(out), ['招 待']);
    });

    test('two spellings on one day become one duty with everyone', () {
      final out = dutiesAsSet(
        [
          {
            'date': '2026-10-04',
            'duties': [
              {
                'role': '招待',
                'people': ['甲', '乙'],
              },
              {
                'role': '招 待',
                'people': ['乙', '丙'],
              },
            ],
          },
        ],
        ['招待'],
      );
      expect(out.single['duties'], [
        {
          'role': '招待',
          'people': ['甲', '乙', '丙'],
        },
      ]);
    });
  });

  group('similarDuties', () {
    Map<String, List<String>> of(List<String> set, List<List<String>> days) => similarDuties(
      ImportRows.parse([
        for (final (i, d) in days.indexed) row('2026-10-${10 + i}', d),
      ]),
      set,
    );

    test('one character off at the same length, or a head or tail of the other', () {
      expect(
        of(
          ['講員'],
          [
            ['講道'],
          ],
        ),
        {
          '講道': ['講員'],
        },
      );
      expect(
        of(
          ['主日招待', '招待組', '招呼'],
          [
            ['招待'],
          ],
        ),
        {
          '招待': ['主日招待', '招待組', '招呼'],
        },
      );
      expect(
        of(
          ['招待'],
          [
            ['主日招待'],
          ],
        ),
        {
          '主日招待': ['招待'],
        },
      );
    });

    test('not one character, not the middle, not two characters off', () {
      expect(
        of(
          ['鼓', '鼓手'],
          [
            ['鼓'],
          ],
        ),
        isEmpty,
      );
      expect(
        of(
          ['主日招待組'],
          [
            ['招待'],
          ],
        ),
        isEmpty,
      );
      expect(
        of(
          ['音控'],
          [
            ['投影'],
          ],
        ),
        isEmpty,
      );
    });

    test('three at most, in the service’s order', () {
      expect(
        of(
          ['音控主手', '音控助手', '直播音控', '現場音控'],
          [
            ['音控'],
          ],
        ),
        {
          '音控': ['音控主手', '音控助手', '直播音控'],
        },
      );
    });

    test('never one the sheet has beside it on any day', () {
      expect(
        of(
          ['司會'],
          [
            ['司琴'],
            ['司琴', '司會'],
          ],
        ),
        isEmpty,
      );
    });

    test('none for a duty the service has', () {
      expect(
        of(
          ['司會', '司琴'],
          [
            ['司琴'],
          ],
        ),
        isEmpty,
      );
    });
  });
}

void honorificTests() {
  group('a title after the name on the sheet', () {
    ImportPlan sheet(String name, [List<Member> church = members]) => planImport(
      rows: ImportRows.parse([
        {
          'date': '2026-10-04',
          'duties': [
            {
              'role': '司會',
              'people': [name],
            },
          ],
        },
      ]),
      service: service,
      members: church,
      saved: const [],
      order: StaffOrder(),
      today: today,
    );
    Duty duty(ImportPlan p) => p.rosters.single.duties.firstWhere((d) => d.role == '司會');

    test('is left out when no member is written that way', () {
      for (final title in [
        '牧師', '傳道', '長老', '執事', '弟兄', '姊妹', '姐妹', //
        '牧师', '传道', '长老', '执事',
      ]) {
        final p = sheet('陳小明$title');
        expect(duty(p).uids, {'陳小明': 'u1'}, reason: title);
        expect(p.report.unresolved, isEmpty, reason: title);
      }
      expect(duty(sheet('陳小明 牧師')).uids, {'陳小明': 'u1'});
    });

    test('師母 is not one: it is the wife of the man named', () {
      for (final name in ['陳小明師母', '陳小明师母', '小明師母']) {
        final p = sheet(name);
        expect(duty(p).uids, isEmpty, reason: name);
        expect(p.report.guessed, isEmpty, reason: name);
        expect(p.report.unresolved[name], isEmpty, reason: name);
      }
    });

    test('is not left out when what remains is a title too', () {
      const church = [
        Member(uid: 'a', name: '陳長老'),
        Member(uid: 'b', name: '王大衛弟兄'),
        Member(uid: 'c', name: '長老'),
        Member(uid: 'd', name: '弟兄'),
      ];
      for (final name in ['長老執事', '长老执事', '弟兄姊妹', '弟兄 姊妹']) {
        final p = sheet(name, church);
        expect(duty(p).uids, isEmpty, reason: name);
        expect(p.report.unresolved.keys, [name]);
      }
    });

    test('is the same title in Simplified or after a space', () {
      const church = [Member(uid: 'a', name: '王小明'), Member(uid: 'b', name: '王小明牧師')];
      for (final name in ['王小明牧师', '王小明 牧師', '小明牧师', '小明 牧師']) {
        expect(duty(sheet(name, church)).uids, {'王小明牧師': 'b'}, reason: name);
      }
    });

    test('still finds a member named with a title who is one character off', () {
      const church = [Member(uid: 'a', name: '王小明牧師')];
      final p = sheet('王小朋牧師', church);
      expect(p.report.unresolved['王小朋牧師']!.map((m) => m.uid), ['a']);
      expect(duty(p).uids, isEmpty);
    });

    test('is left out before a member with a title is asked about', () {
      const church = [Member(uid: 'a', name: '陳小明'), Member(uid: 'b', name: '陳曉明牧師')];
      expect(duty(sheet('陳小明牧師', church)).uids, {'陳小明': 'a'});
    });

    test('left out, the member found is listed as matched, open to change', () {
      expect(sheet('陳小明牧師').report.guessed['陳小明牧師']?.uid, 'u1');
      expect(sheet('陳小明').report.guessed, isEmpty);
    });

    test('left out, the same member twice on a duty is on it once', () {
      final p = plan([
        {
          'date': '2026-10-04',
          'duties': [
            {
              'role': '司會',
              'people': ['陳小明', '陳小明牧師'],
            },
          ],
        },
      ]);
      expect(duty(p).people, ['陳小明']);
      expect(duty(p).uids, {'陳小明': 'u1'});
    });

    test('姐妹 and 姊妹 are one title', () {
      const both = [Member(uid: 'a', name: '李美玉'), Member(uid: 'b', name: '李美玉姊妹')];
      for (final name in ['李美玉姐妹', '美玉姐妹', '李美玉 姐妹']) {
        expect(duty(sheet(name, both)).uids, {'李美玉姊妹': 'b'}, reason: name);
      }
      expect(duty(sheet('李美玉姐妹', const [Member(uid: 'b', name: '李美玉姊妹')])).uids, {'李美玉姊妹': 'b'});
    });

    test('with no name before it puts nobody on by itself', () {
      const church = [Member(uid: 'a', name: '陳長老'), Member(uid: 'b', name: '王牧師'), Member(uid: 'c', name: '林傳道')];
      for (final (name, uid) in [('長老', 'a'), ('长老', 'a'), ('牧師', 'b'), ('傳道', 'c')]) {
        final p = sheet(name, church);
        expect(duty(p).uids, isEmpty, reason: name);
        expect(p.report.guessed, isEmpty, reason: name);
        expect(p.report.unresolved[name]!.map((m) => m.uid), [uid], reason: name);
      }
    });

    test('after 主任 leaves no name', () {
      for (final name in ['主任牧師', '主任 牧师']) {
        final p = sheet(name, const [Member(uid: 'a', name: '王主任')]);
        expect(duty(p).uids, isEmpty, reason: name);
        expect(p.report.unresolved.keys, [name]);
      }
    });

    test('stays when a member is named with it', () {
      const church = [Member(uid: 'a', name: '周小美'), Member(uid: 'b', name: '周小美傳道')];
      expect(duty(sheet('周小美傳道', church)).uids, {'周小美傳道': 'b'});
      expect(duty(sheet('小美傳道', church)).uids, {'周小美傳道': 'b'});
    });

    test('is not left out when less than two characters would remain', () {
      final p = sheet('林牧師', const [Member(uid: 'a', name: '林')]);
      expect(p.report.unresolved.keys, ['林牧師']);
    });

    test('leaves two members of one name to choose from', () {
      const church = [Member(uid: 'a', name: '陳小明'), Member(uid: 'b', name: '陳小明')];
      final p = sheet('陳小明弟兄', church);
      expect(p.canApply, isFalse);
      expect(p.report.unresolved['陳小明弟兄']!.map((m) => m.uid), ['a', 'b']);
    });

    test('is left out to find who is close to the name', () {
      expect(sheet('小明長老').report.guessed['小明長老']?.uid, 'u1');
      expect(sheet('雅亭姊妹').report.unresolved['雅亭姊妹']!.map((m) => m.uid), ['u3']);
      final nobody = sheet('趙子龍執事');
      expect(nobody.report.unresolved['趙子龍執事'], isEmpty);
      expect(nobody.report.notInList['趙子龍執事'], isEmpty);
    });
  });
}
