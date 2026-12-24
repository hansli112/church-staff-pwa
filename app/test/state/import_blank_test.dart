import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/roster_import.dart';
import 'package:martha/state/import_session.dart';
import 'package:martha/state/providers.dart';

import '../support/harness.dart';
import '../support/seed.dart';

// 照片上空白的服事項目 (#263), from loading the rows to undoing the import.
final d18 = Day(2026, 10, 18), d25 = Day(2026, 10, 25), nov1 = Day(2026, 11, 1);

/// 招待 named on the 18th, blank on the 25th.
final _rows = [
  {
    'date': '2026-10-18',
    'duties': [
      {
        'role': '司琴',
        'people': ['李美玉'],
      },
      {
        'role': '招待',
        'people': ['陳志豪'],
      },
    ],
  },
  {
    'date': '2026-10-25',
    'duties': [
      {
        'role': '司琴',
        'people': ['李美玉'],
      },
      {'role': '招待', 'people': <String>[]},
    ],
  },
];

Map<String, Object> _row(Day day, List<String> ushers, {String usher = '招待'}) => {
  'date': '$day',
  'duties': [
    {
      'role': '司琴',
      'people': ['李美玉'],
    },
    {
      'role': usher,
      'people': [...ushers],
    },
  ],
};

Future<ProviderContainer> opened(MemoryBackend b) async {
  final container = ProviderContainer(overrides: await testOverrides(b));
  addTearDown(container.dispose);
  container.listen(appStageProvider, (_, _) {});
  container.listen(importPlanProvider('sunday'), (_, _) {});
  await pumpEventQueue();
  return container;
}

ImportSession session(ProviderContainer c) => c.read(importSessionProvider('sunday').notifier);
ImportPlan plan(ProviderContainer c) => c.read(importPlanProvider('sunday'))!;
Roster? saved(MemoryBackend b, Day day) => b.rosters['grace']![Roster.idFor('sunday', day)];
List<String> roles(Roster r) => [for (final d in r.duties) d.role];

void main() {
  test('imported without the blank duty, and undone to nothing', () async {
    final b = seededChurch();
    final c = await opened(b);
    session(c).load(_rows);
    final applied = await session(c).applyShown(plan(c), const []);
    await pumpEventQueue();
    expect(roles(saved(b, d25)!), ['司會', '司琴']);
    await applied.undo!();
    await pumpEventQueue();
    expect(saved(b, d25), isNull);
  });

  test('a ticked day is written with nobody yet; the tick follows its date and new rows forget it', () async {
    final b = seededChurch();
    final c = await opened(b);
    session(c).load(_rows);
    session(c).schedule('招待', {d25}, of: [d25]);
    expect(plan(c).notScheduled, isEmpty);

    session(c).setDate(1, nov1);
    expect(plan(c).blanks, {
      '招待': [nov1],
    });
    expect(plan(c).notScheduled, isEmpty);

    // Dated again in the JSON.
    final json = session(c).state.rows.toJson();
    (json[1] as Map)['date'] = '2026-10-25';
    session(c).edit(json);
    expect(plan(c).notScheduled, isEmpty);

    await session(c).applyShown(plan(c), const []);
    await pumpEventQueue();
    expect(saved(b, d25)!.duties.firstWhere((d) => d.role == '招待').people, isEmpty);

    session(c).load(_rows);
    expect(c.read(importSessionProvider('sunday')).scheduled, isEmpty);
  });

  test('unticked again', () async {
    final b = seededChurch();
    final c = await opened(b);
    session(c).load(_rows);
    session(c).schedule('招待', {d25}, of: [d25]);
    session(c).schedule('招待', {}, of: [d25]);
    expect(plan(c).notScheduled, {ImportItem(d25, ImportItemKind.duty, '招待')});
  });

  test('a duty edited to nobody is 待定, not the blank it was', () async {
    final b = seededChurch();
    final c = await opened(b);
    session(c).load(_rows);
    session(c).putDuty(1, 1, role: '招待', people: const []);
    expect(plan(c).blanks, isEmpty);
    expect(plan(c).rosters.last.duties.firstWhere((d) => d.role == '招待').people, isEmpty);
  });

  test("a duty's 負責人 imports a blank as before, and it is accepted", () async {
    final lead = staffHao.withIdentities(const [DutyLead('sunday', '招待')]);
    final b = seededChurch(extra: [lead], as: lead);
    final c = await opened(b);
    session(c).load(_rows);
    expect(plan(c).blanks, isEmpty);
    await session(c).applyShown(plan(c), const []);
    await pumpEventQueue();
    expect(saved(b, d25)!.duties.firstWhere((d) => d.role == '招待').people, isEmpty);
  });

  group('a column or a day blank is judged as the rows were read', () {
    final blankColumn = [_row(d18, []), _row(d25, []), _row(nov1, [])];

    test('someone put on one day by hand does not take it off the others', () async {
      final c = await opened(seededChurch());
      session(c).load(blankColumn);
      session(c).putDuty(0, 1, role: '招待', people: ['陳志豪']);
      expect(plan(c).blanks, isEmpty);
      expect(plan(c).notScheduled, isEmpty);
    });

    test('the only name taken off leaves the blank days as they were', () async {
      final c = await opened(seededChurch());
      session(c).load(_rows);
      session(c).removeDuty(0, 1);
      expect(plan(c).blanks, {
        '招待': [d25],
      });
    });

    test('a day blank throughout stays so with someone put on it', () async {
      final c = await opened(seededChurch());
      session(c).load([
        _row(d18, ['陳志豪']),
        {
          'date': '$d25',
          'duties': [
            {'role': '司琴', 'people': <String>[]},
            {'role': '招待', 'people': <String>[]},
          ],
        },
      ]);
      session(c).putDuty(1, 0, role: '司琴', people: ['李美玉']);
      expect(plan(c).blanks, isEmpty);
    });

    test('an answered duty and an edited date carry it along', () async {
      final c = await opened(seededChurch());
      session(c).load([
        _row(d18, ['陳志豪'], usher: '接待員'),
        _row(d25, [], usher: '接待員'),
      ]);
      session(c).answerDuty('接待員', '招待');
      session(c).setDate(1, nov1);
      expect(plan(c).blanks, {
        '招待': [nov1],
      });
    });

    test('JSON edited is read anew', () async {
      final c = await opened(seededChurch());
      session(c).load(blankColumn);
      final json = session(c).state.rows.toJson();
      (((json[0] as Map)['duties'] as List)[1] as Map)['people'] = ['陳志豪'];
      session(c).edit(json);
      expect(plan(c).blanks, {
        '招待': [d25, nov1],
      });
    });
  });

  test('the ticks of days not listed just now are left alone', () async {
    final b = seededChurch();
    final c = await opened(b);
    session(c).load([
      _row(d18, ['陳志豪']),
      _row(d25, []),
      _row(nov1, []),
    ]);
    session(c).schedule('招待', {d25}, of: [d25, nov1]);
    final change = plan(c).proposed[Roster.idFor('sunday', d25)]!;
    session(c).setKept([for (final r in importDiffRows(change.before, change.after)) r.item], kept: true);
    expect(plan(c).blanks, {
      '招待': [nov1],
    });
    session(c).schedule('招待', {nov1}, of: [nov1]);
    session(c).tickDay(d25);
    expect(plan(c).notScheduled, isEmpty);
  });
}
