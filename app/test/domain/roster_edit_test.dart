import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/roster_edit.dart';
import 'package:martha/domain/staff_order.dart';
import 'package:martha/domain/swap_rule.dart';

Roster day(int d, Map<String, List<String>> duties) => Roster(
  type: 'sunday',
  day: Day(2026, 10, d),
  duties: [for (final e in duties.entries) Duty(role: e.key, people: e.value)],
);

List<String> people(Roster r, String role) => r.duties.firstWhere((d) => d.role == role).people;

void main() {
  dutyRemovalTests();

  final order = StaffOrder({
    '招待': ['志豪', '美玉', '小明', '阿德'],
  });
  const ids = {'志豪': 'u1', '美玉': 'u2', '小明': 'u3', '阿德': 'u4'};

  group('uniqueNameIds', () {
    test('drops names two members share', () {
      final map = uniqueNameIds(const [
        Member(uid: 'a', name: '王大明'),
        Member(uid: 'b', name: '王大明 '),
        Member(uid: 'c', name: '李小美'),
      ]);
      expect(map, {'李小美': 'c'});
    });
  });

  group('pickChanges', () {
    const duty = Duty(role: '招待', people: ['志豪', '外請講員'], uids: {'志豪': 'u1'});

    test('the same people, in any order, change nothing', () {
      expect(pickChanges(duty, ['外請講員', '志豪']), isFalse);
    });

    test('someone put on or taken off changes the day', () {
      expect(pickChanges(duty, ['志豪', '外請講員', '美玉']), isTrue);
      expect(pickChanges(duty, ['志豪']), isTrue);
    });

    test('a member now kept as a guest of the same name changes the day', () {
      expect(pickChanges(duty, ['志豪', '外請講員'], guestNames: {'志豪'}), isTrue);
      expect(pickChanges(duty, ['志豪', '外請講員'], guestNames: {'外請講員'}), isFalse);
    });
  });

  group('addableDuties', () {
    final r = day(4, {'招待': [], '司琴': []});

    test('only duties not on the day yet', () {
      expect(addableDuties(r, ['司琴', '音控', '主領'], const Arranges.all()), ['音控', '主領']);
    });

    test("a 事工's 負責人 only adds the duties it leads", () {
      expect(addableDuties(r, ['音控', '主領'], const Arranges.only({'音控'})), ['音控']);
    });
  });

  group('withPeople', () {
    test('sorts by staff order and attaches uids for members only', () {
      final r = withPeople(
        day(4, {'招待': []}),
        '招待',
        ['小明', '外請講員', '志豪', '小明'],
        nameIds: ids,
        order: order,
      );
      expect(people(r, '招待'), ['志豪', '小明', '外請講員']);
      expect(r.duties.single.uids, {'志豪': 'u1', '小明': 'u3'});
    });

    test('adds a duty that is not on the day yet', () {
      final r = withPeople(
        day(4, {
          '司會': ['阿德'],
        }),
        '招待',
        ['美玉'],
        nameIds: ids,
        order: order,
      );
      expect(r.duties.map((d) => d.role), ['司會', '招待']);
    });

    test('withoutDuty removes only that duty', () {
      final r = withoutDuty(
        day(4, {
          '司會': ['阿德'],
          '招待': ['美玉'],
        }),
        '司會',
      );
      expect(r.duties.map((d) => d.role), ['招待']);
    });
  });

  test("withoutDuty takes the duty out of the day's own order too, so one added again starts at the end", () {
    final r = withoutDuty(
      day(4, {'司會': [], '翻譯': []}).copyWith(dutyOrder: const ['翻譯', '司會']),
      '翻譯',
    );
    expect(r.dutyOrder, ['司會']);
  });

  group('swap', () {
    test('the main person stays first after swapping into another week', () {
      final a = day(4, {
        '招待': ['志豪', '小明'],
      });
      final b = day(11, {
        '招待': ['美玉', '阿德'],
      });
      final (a2, b2) = swapPeople(
        '招待',
        SwapSide(a, '志豪'),
        SwapSide(b, '阿德'),
        nameIds: ids,
        order: order,
      );
      expect(people(a2, '招待'), ['小明', '阿德']);
      expect(people(b2, '招待'), ['志豪', '美玉']);
    });

    test('swapping with an empty day moves the person', () {
      final a = day(4, {
        '招待': ['志豪'],
      });
      final b = day(11, {'招待': []});
      final (a2, b2) = swapPeople(
        '招待',
        SwapSide(a, '志豪'),
        SwapSide(b, null),
        nameIds: ids,
        order: order,
      );
      expect(people(a2, '招待'), isEmpty);
      expect(people(b2, '招待'), ['志豪']);
    });

    test('swapping twice undoes it', () {
      final a = day(4, {
        '招待': ['志豪', '小明'],
      });
      final b = day(11, {
        '招待': ['美玉'],
      });
      final (a2, b2) = swapPeople(
        '招待',
        SwapSide(a, '志豪'),
        SwapSide(b, '美玉'),
        nameIds: ids,
        order: order,
      );
      final (a3, b3) = swapPeople(
        '招待',
        SwapSide(a2, '美玉'),
        SwapSide(b2, '志豪'),
        nameIds: ids,
        order: order,
      );
      expect(people(a3, '招待'), ['志豪', '小明']);
      expect(people(b3, '招待'), ['美玉']);
    });

    test('targets: same duty on other days, not people already here', () {
      final from = day(4, {
        '招待': ['志豪', '小明'],
      });
      final targets = swapTargets(
        [
          from,
          day(11, {
            '招待': ['美玉', '小明'],
          }),
          day(18, {'招待': []}),
          day(25, {
            '司會': ['阿德'],
          }),
          day(31, {
            '招待': ['志豪'],
          }),
        ],
        from,
        '招待',
        '志豪',
      );
      expect(targets.map((t) => '${t.roster.day.day}:${t.person}'), [
        '11:美玉',
        '18:null',
      ]);
    });
  });
  group('drag one person (#90)', () {
    final from = day(4, {
      '招待': ['志豪', '小明'],
    });

    test('dropped on someone, trades with them; on nobody, moves there', () {
      final to = day(11, {
        '招待': ['美玉', '阿德'],
      });
      expect(personSwapOn('招待', from, '志豪', to, at: '阿德')?.person, '阿德');
      expect(personSwapOn('招待', from, '志豪', to), isNull, reason: 'dropped on nobody in particular');
      final empty = day(18, {'招待': []});
      final moved = personSwapOn('招待', from, '小明', empty);
      expect((moved?.roster.day.day, moved?.person), (18, null));
      expect(const SwapRule({}).canPersonSwapTo('招待', from, '志豪', to), isTrue);
      expect(const SwapRule({}).canPersonSwapTo('招待', from, '志豪', empty), isTrue);
    });

    test('not onto someone already on it here, a day they are on, the same day, or a day with no meeting', () {
      final both = day(11, {
        '招待': ['小明', '美玉'],
      });
      expect(personSwapOn('招待', from, '志豪', both, at: '小明'), isNull, reason: 'already on it here');
      expect(personSwapOn('招待', from, '志豪', both, at: '美玉')?.person, '美玉');
      final there = day(18, {
        '招待': ['志豪'],
      });
      expect(const SwapRule({}).canPersonSwapTo('招待', from, '志豪', there), isFalse, reason: 'on it there already');
      expect(const SwapRule({}).canPersonSwapTo('招待', from, '志豪', from), isFalse);
      expect(
        const SwapRule({}).canPersonSwapTo('招待', from, '志豪', day(25, {'招待': []}).copyWith(noService: true)),
        isFalse,
      );
      expect(
        const SwapRule({}).canPersonSwapTo('招待', from, '阿德', day(25, {'招待': []})),
        isFalse,
        reason: 'not on it here',
      );
      expect(
        const SwapRule({}).canPersonSwapTo('招待', from, '志豪', day(25, {'司會': []})),
        isFalse,
        reason: 'no such duty there',
      );
    });
  });
  group('swap a whole duty (#90)', () {
    test('trades who is on it, members and all, and leaves the rest', () {
      final a = Roster(
        type: 'sunday',
        day: Day(2026, 10, 4),
        duties: const [
          Duty(role: '司會', people: ['阿德']),
          Duty(role: '招待', people: ['志豪', '小明'], uids: {'志豪': 'u1', '小明': 'u3'}),
        ],
      );
      final b = Roster(
        type: 'sunday',
        day: Day(2026, 10, 11),
        duties: const [
          Duty(role: '招待', people: ['美玉', '來賓'], uids: {'美玉': 'u2'}),
        ],
      );
      final (a2, b2) = withDutySwapped('招待', a, b);
      expect(a2.duties.map((d) => d.role), ['司會', '招待']);
      expect(a2.duties.last, const Duty(role: '招待', people: ['美玉', '來賓'], uids: {'美玉': 'u2'}));
      expect(b2.duties.single, const Duty(role: '招待', people: ['志豪', '小明'], uids: {'志豪': 'u1', '小明': 'u3'}));
      expect(people(a2, '司會'), ['阿德']);
    });

    test('with a day nobody is on yet, moves them there', () {
      final (a2, b2) = withDutySwapped(
        '招待',
        day(4, {
          '招待': ['志豪'],
        }),
        day(11, {'招待': []}),
      );
      expect(people(a2, '招待'), isEmpty);
      expect(people(b2, '招待'), ['志豪']);
    });

    test('only with another day that has the duty and different people on it', () {
      final from = day(4, {
        '招待': ['志豪'],
      });
      bool can(Roster to) => canSwapDuty('招待', from, to);
      expect(
        can(
          day(11, {
            '招待': ['美玉'],
          }),
        ),
        isTrue,
      );
      expect(can(day(18, {'招待': []})), isTrue);
      expect(can(from), isFalse);
      expect(
        can(
          day(25, {
            '招待': ['志豪'],
          }),
        ),
        isFalse,
      );
      expect(
        can(
          day(25, {
            '司會': ['美玉'],
          }),
        ),
        isFalse,
      );
      expect(canSwapDuty('招待', day(4, {'招待': []}), day(11, {'招待': []})), isFalse);
      expect(canSwapDuty('招待', day(4, {'招待': []}), from), isFalse, reason: 'the same day');
    });
  });
}

/// planDutyRemoval and dutiesAhead (#126): a duty off the days after today.
void dutyRemovalTests() {
  group('planDutyRemoval', () {
    final today = Day(2026, 10, 4);
    Roster on(int day, {String type = 'sunday', List<String> duties = const ['司會', '投影']}) => Roster(
      type: type,
      day: Day(2026, 10, day),
      duties: [
        for (final d in duties) Duty(role: d, people: const ['李美玉']),
      ],
      dutyOrder: [...duties.reversed],
    );
    final saved = [
      on(25),
      on(4),
      on(3),
      on(11),
      on(18, duties: const ['司會']),
      on(12, type: 'youth'),
    ];

    test('takes it, people and place in the day’s order, off this service’s days after today only', () {
      final plan = planDutyRemoval(saved: saved, type: 'sunday', role: '投影', today: today);
      expect(plan.before.values.map((r) => r!.day), [Day(2026, 10, 11), Day(2026, 10, 25)]);
      for (final after in plan.after.values) {
        expect(after!.duties.map((d) => d.role), ['司會']);
        expect(after.dutyOrder, ['司會']);
      }
      expect(plan.conflicts, isEmpty);
    });

    test('only the days picked', () {
      final plan = planDutyRemoval(
        saved: saved,
        type: 'sunday',
        role: '投影',
        today: today,
        ids: {Roster.idFor('sunday', Day(2026, 10, 25)), Roster.idFor('sunday', Day(2026, 10, 3))},
      );
      expect(plan.before.values.map((r) => r!.day), [Day(2026, 10, 25)]);
    });

    test('dutiesAhead counts the days after today: those no longer set first, then the service’s in its order', () {
      const service = Service(id: 'sunday', name: '主日崇拜', weekdays: [DateTime.sunday], duties: ['招待', '司會']);
      final ahead = dutiesAhead(service: service, saved: saved, today: today);
      expect(ahead.gone, [(role: '投影', days: 2)]);
      expect(ahead.set, [(role: '司會', days: 3)]);
    });
  });
}
