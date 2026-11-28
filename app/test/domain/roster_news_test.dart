import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/roster_news.dart';

// testdata/roster_changes.json, which functions/src/rosterNews.ts runs too.
void main() {
  final data = jsonDecode(File('../testdata/roster_changes.json').readAsStringSync()) as Map<String, dynamic>;
  List<String>? roles(Object? v) => v == null ? null : [...(v as List).cast<String>()];

  group('where a roster change came from', () {
    final rows = (data['via'] as List).cast<Map<String, dynamic>>();

    test('the app writes what the table says it does, and nothing else', () {
      expect(RosterVia.values.map((v) => v.name), [
        for (final r in rows)
          if (r['by'] == 'app') r['via'],
      ]);
    });

    for (final r in rows.where((r) => r['by'] == 'app')) {
      test('${r['via']} waits for 通知同工 only when the table says so', () {
        expect(RosterVia.values.byName(r['via'] as String).waitsForNotice, r['tells'] == 'planned');
      });
    }
  });

  group('what waits for 通知同工', () {
    for (final c in (data['planned'] as List).cast<Map<String, dynamic>>()) {
      test(c['name'] as String, () {
        final next = plannedAfter(
          roles(c['waiting']),
          before: roles(c['before'])!,
          after: roles(c['after'])!,
          told: c['told'] as bool,
        );
        expect(next?.toSet(), roles(c['next'])?.toSet());
      });
    }
  });

  group('what 通知 tells', () {
    for (final c in (data['told'] as List).cast<Map<String, dynamic>>()) {
      test(c['name'] as String, () {
        final arranges = roles(c['arranges']);
        final told = plannedTold(
          roles(c['waiting'])!,
          roles(c['holds'])!,
          arranges == null ? const Arranges.all() : Arranges.only(arranges.toSet()),
        );
        expect(told.added.toSet(), roles(c['added'])!.toSet());
        expect(told.removed.toSet(), roles(c['removed'])!.toSet());
        expect(told.next?.toSet(), roles(c['next'])?.toSet());
      });
    }
  });

  group('whom 安排服事’s 通知 would tell', () {
    final today = Day(2026, 10, 1);
    final day = Roster(type: 'sunday', day: Day(2026, 10, 11));
    Set<String> toTell({
      Map<String, Roster?> before = const {},
      Map<String, Roster?> after = const {},
      List<PlannedWait> waiting = const [],
      List<Roster> saved = const [],
      Arranges arranges = const Arranges.all(),
    }) => plannedToTell(
      before: before,
      after: after,
      waiting: waiting,
      saved: saved,
      groupMembers: const {
        'joy': {'mei', 'hao'},
      },
      arranges: (_) => arranges,
      unreachable: const {'p1'},
      me: 'me',
      today: today,
    );

    test('everyone in a 小組 a duty is given to, but me', () {
      final given = day.copyWith(
        duties: const [
          Duty(role: '招待', people: ['喜樂小組'], groups: {'喜樂小組': 'joy'}),
        ],
      );
      expect(toTell(before: {day.id: day}, after: {day.id: given}), {'mei', 'hao'});
    });

    test('one holding it by name hears nothing more when it is given to their 小組 too', () {
      final named = day.copyWith(
        duties: const [
          Duty(role: '招待', people: ['李美玉'], uids: {'李美玉': 'mei'}),
        ],
      );
      final both = day.copyWith(
        duties: const [
          Duty(role: '招待', people: ['李美玉', '喜樂小組'], uids: {'李美玉': 'mei'}, groups: {'喜樂小組': 'joy'}),
        ],
      );
      expect(toTell(before: {day.id: named}, after: {day.id: both}), {'hao'});
    });

    test('of what waits, only what differs from before now; not on a day gone by; not one nobody hears of', () {
      final played = day.copyWith(
        duties: const [
          Duty(role: '司琴', people: ['李美玉', '林小恩'], uids: {'李美玉': 'mei', '林小恩': 'p1'}),
        ],
      );
      final past = Roster(type: 'sunday', day: Day(2026, 9, 27));
      expect(
        toTell(
          saved: [played, past],
          waiting: [
            (rosterId: day.id, uid: 'mei', roles: const ['司琴']),
            (rosterId: past.id, uid: 'hao', roles: const ['司琴']),
          ],
        ),
        isEmpty,
      );
      expect(toTell(before: {day.id: day}, after: {day.id: played}), {'mei'});
    });

    test('a 負責人 of a duty: only theirs', () {
      final both = day.copyWith(
        duties: const [
          Duty(role: '司琴', people: ['李美玉'], uids: {'李美玉': 'mei'}),
          Duty(role: '招待', people: ['陳志豪'], uids: {'陳志豪': 'hao'}),
        ],
      );
      expect(toTell(before: {day.id: day}, after: {day.id: both}, arranges: const Arranges.only({'司琴'})), {'mei'});
    });

    test('one without an account whose family hears of them counts, put on just now', () {
      final played = day.copyWith(
        duties: const [
          Duty(role: '司琴', people: ['林小安'], uids: {'林小安': 'p2'}),
        ],
      );
      expect(toTell(before: {day.id: day}, after: {day.id: played}), {'p2'});
    });

    test('a 負責人 of a duty: one waiting for theirs and another counts, for theirs', () {
      final both = day.copyWith(
        duties: const [
          Duty(role: '司琴', people: ['李美玉'], uids: {'李美玉': 'mei'}),
          Duty(role: '招待', people: ['李美玉', '陳志豪'], uids: {'李美玉': 'mei', '陳志豪': 'hao'}),
        ],
      );
      expect(
        toTell(
          saved: [both],
          waiting: [
            (rosterId: day.id, uid: 'mei', roles: const []),
            (rosterId: day.id, uid: 'hao', roles: const []),
          ],
          arranges: const Arranges.only({'司琴'}),
        ),
        {'mei'},
      );
    });
  });
}
