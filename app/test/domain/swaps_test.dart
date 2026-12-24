import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/firebase/codec.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/staff_order.dart';
import 'package:martha/domain/stand_in.dart';
import 'package:martha/domain/swap.dart';

/// The rows functions/test/swaps.test.ts runs too: both sides must agree.
final _rules = jsonDecode(File('../testdata/swaps.json').readAsStringSync()) as Map<String, dynamic>;

List<Map<String, dynamic>> _rows(String name) => (_rules[name] as List).cast<Map<String, dynamic>>();

List<Duty> _duties(Object? list) => [
  for (final d in list as List)
    Duty(
      role: d['role'] as String,
      people: (d['people'] as List).cast<String>(),
      uids: (d['uids'] as Map).cast<String, String>(),
    ),
];

/// Who is away, as a row has it: uid → spans.
Map<String, UnavailableDays> _away(Object? away) => {
  for (final MapEntry(:key, :value) in (away as Map).entries) key as String: unavailableDaysFromJson({'spans': value}),
};

void main() {
  group('coverViewers (testdata/swaps.json)', () {
    for (final r in _rows('coverViewers')) {
      test(r['why'] as String, () {
        final members = [
          for (final m in (r['members'] as List).cast<Map<String, dynamic>>())
            Member(
              uid: m['uid'] as String,
              name: '',
              role: m['role'] == 'admin' ? Role.admin : Role.staff,
              groups: {
                for (final g in (m['groups'] as List?) ?? const [])
                  g == 'pastors' ? Group.pastors : Group.rosterEditors,
              },
              identities: [
                for (final s in (m['leadTypes'] as List?) ?? const []) ServiceLead(s as String),
                for (final key in (m['leadDuties'] as List?) ?? const [])
                  DutyLead((key as String).split('/').first, key.split('/').last),
              ],
              pastorOff: ((m['pastorOff'] as List?) ?? const []).cast<String>(),
            ),
        ];
        expect(
          coverViewers(
            members,
            r['service'] as String,
            r['duty'] as String,
            from: r['from'] as String,
            asked: (r['asked'] as List).cast<String>(),
            passed: (r['passed'] as List).cast<String>(),
          ),
          r['viewers'],
        );
      });
    }
  });

  group('coverSoon', () {
    for (final r in _rows('coverSoon')) {
      test(r['why'] as String, () {
        expect(coverSoon(Day.parse(r['today'] as String), Day.parse(r['dateKey'] as String)), r['days']);
      });
    }
  });

  group('coverAsked', () {
    for (final r in _rows('coverAsked')) {
      test(r['why'] as String, () {
        final members = [
          for (final m in r['members'] as List)
            Member(
              uid: m['uid'] as String,
              name: (m['name'] ?? m['uid']) as String,
              zones: [
                for (final z in m['zones'] as List)
                  Zone(serviceType: z['serviceType'] as String, duties: (z['duties'] as List).cast<String>()),
              ],
            ),
        ];
        final away = _away(r['away']);
        final roster = Roster(
          type: r['service'] as String,
          day: Day.parse(r['dateKey'] as String),
          duties: _duties(r['duties']),
        );
        final asked = coverAsked(
          members,
          roster,
          r['duty'] as String,
          r['from'] as String,
          unavailable: away,
          anyone: r['anyone'] == true,
        );
        expect(asked, r['asked']);
        // 找一位同工代's order: the app's, after the backend says whom.
        if (r['ranking'] case final List<dynamic> ranking) {
          final order = StaffOrder({r['duty'] as String: ranking.cast<String>()});
          final people = [
            for (final uid in asked) (uid: uid, name: members.firstWhere((m) => m.uid == uid).name),
          ];
          final suggested = StandIns(roster: roster, duty: r['duty'] as String, order: order).suggest(people);
          expect([for (final p in suggested) p.uid], r['suggested']);
        }
      });
    }
  });

  group('stillHolds', () {
    for (final r in _rows('stillHolds')) {
      test(r['why'] as String, () {
        final day = Day(2026, 11, 15);
        final other = Day(2026, 11, 22);
        final request = SwapRequest(
          id: 'r',
          kind: SwapKind.values.byName(r['kind'] as String),
          serviceId: 'sunday',
          day: day,
          duty: r['duty'] as String,
          from: r['from'] as String,
          fromName: '',
          to: r['to'] as String?,
          toDay: r['to'] == null ? null : other,
        );
        Roster? on(Day d, Object? duties) =>
            duties == null ? null : Roster(type: 'sunday', day: d, duties: _duties(duties));
        expect(swapStillHolds(request, on(day, r['duties']), on(other, r['other'])), r['holds']);
      });
    }
  });

  test('taking it puts the taker where who asked was, and keeps the rest', () {
    final roster = Roster(
      type: 'sunday',
      day: Day(2026, 11, 15),
      duties: const [
        Duty(role: '招待', people: ['王小明', '陳志豪'], uids: {'王小明': 'wang', '陳志豪': 'hao'}),
      ],
    );
    expect(
      replacedOnDuty(roster, '招待', 'wang', 'mei', '李美玉').duties.single,
      const Duty(role: '招待', people: ['李美玉', '陳志豪'], uids: {'陳志豪': 'hao', '李美玉': 'mei'}),
    );
  });

  group('swapPartners', () {
    Roster sunday(int day, Map<String, String> pianists) => Roster(
      type: 'sunday',
      day: Day(2026, 11, day),
      duties: [Duty(role: '司琴', people: pianists.keys.toList(), uids: pianists)],
    );
    final mine = sunday(15, {'王小明': 'wang'});
    final rosters = [
      sunday(29, {'李美玉': 'mei'}),
      sunday(22, {'陳志豪': 'hao', '林同工': 'lin'}),
      sunday(8, {'張行政': 'office'}),
      sunday(6, {'王小明': 'wang', '吳美玉': 'wu'}),
      mine,
      Roster(
        type: 'youth',
        day: Day(2026, 11, 21),
        duties: const [
          Duty(role: '司琴', people: ['趙青'], uids: {'趙青': 'zhao'}),
        ],
      ),
    ];

    for (final r in _rows('swapPartners')) {
      test(r['why'] as String, () {
        final days = [
          for (final d in r['rosters'] as List)
            Roster(type: d['service'] as String, day: Day.parse(d['dateKey'] as String), duties: _duties(d['duties'])),
        ];
        final mine = days.firstWhere((d) => d.type == r['service'] && d.day.key == r['dateKey']);
        final partners = swapPartners(
          days,
          mine,
          r['duty'] as String,
          me: r['me'] as String,
          today: Day.parse(r['today'] as String),
          noAccount: {...(r['noAccount'] as List).cast<String>()},
          unavailable: _away(r['away']),
        );
        expect([
          for (final p in partners) [p.day.day.key, p.uid],
        ], r['partners']);
      });
    }

    test('each one offered could take it', () {
      for (final p in swapPartners(rosters, mine, '司琴', me: 'wang', today: Day(2026, 11, 1))) {
        final request = SwapRequest(
          id: 'r',
          kind: SwapKind.swap,
          serviceId: 'sunday',
          day: mine.day,
          duty: '司琴',
          from: 'wang',
          fromName: '王小明',
          to: p.uid,
          toDay: p.day.day,
        );
        expect(swapStillHolds(request, mine, p.day), isTrue, reason: p.name);
      }
    });
  });
  group('waitingOnMe', () {
    final today = Day(2026, 10, 1);
    test('not one I said 不方便 to, nor one over', () {
      expect(
        [
          for (final r in waitingOnMe([_ask()], 'yu', today)) r.id,
        ],
        ['r1'],
      );
      expect(
        waitingOnMe(
          [
            _ask(passed: const ['yu']),
          ],
          'yu',
          today,
        ),
        isEmpty,
      );
      expect(waitingOnMe([_ask(day: Day(2026, 9, 27))], 'yu', today), isEmpty);
      expect(waitingOnMe([_ask()], null, today), isEmpty);
    });
  });

  group('asksForMyDuty', () {
    final today = Day(2026, 10, 1);
    Roster roster({Day? day, bool noService = false, RosterEvent? event}) => Roster(
      type: 'sunday',
      day: day ?? Day(2026, 10, 4),
      noService: noService,
      forEvent: event,
      duties: const [
        Duty(role: '司琴', people: ['李美玉'], uids: {'李美玉': 'mei'}),
        Duty(role: '值日', people: ['小組甲'], groups: {'小組甲': 'g1'}),
      ],
    );

    test('my own duty on a service day, today or later', () {
      expect(asksForMyDuty(roster(), '司琴', 'mei', today), isTrue);
      expect(asksForMyDuty(roster(day: today), '司琴', 'mei', today), isTrue);
      expect(canAskOnDay(roster(), today), isTrue);
    });

    test('not a day gone, a day with no meeting, or an event', () {
      expect(asksForMyDuty(roster(day: Day(2026, 9, 27)), '司琴', 'mei', today), isFalse);
      expect(asksForMyDuty(roster(noService: true), '司琴', 'mei', today), isFalse);
      expect(canAskOnDay(roster(noService: true), today), isFalse);
      final event = roster(
        event: RosterEvent(eventId: 'e1', title: '佈道會', lastDay: Day(2026, 10, 4)),
      );
      expect(asksForMyDuty(event, '司琴', 'mei', today), isFalse);
      expect(canAskOnDay(event, today), isFalse);
    });

    test('not another one\'s duty, one given to my 小組, or without an account', () {
      expect(asksForMyDuty(roster(), '司琴', 'yu', today), isFalse);
      expect(asksForMyDuty(roster(), '值日', 'mei', today), isFalse);
      expect(asksForMyDuty(roster(), '司琴', null, today), isFalse);
    });
  });

  group('openAsksOn', () {
    test('only that roster, by duty', () {
      final piano = _ask();
      final other = _ask(id: 'r2', day: Day(2026, 10, 11));
      final asks = openAsksOn([piano, other], piano.rosterId);
      expect(asks.keys, ['司琴']);
      expect(asks['司琴']!.id, 'r1');
    });
  });
}

SwapRequest _ask({String id = 'r1', Day? day, List<String> passed = const []}) => SwapRequest(
  id: id,
  kind: SwapKind.cover,
  serviceId: 'sunday',
  day: day ?? Day(2026, 10, 4),
  duty: '司琴',
  from: 'mei',
  fromName: '李美玉',
  asked: const ['yu'],
  passed: passed,
);
