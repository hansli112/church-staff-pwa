import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/roster_edit.dart';
import 'package:martha/domain/staff_order.dart';

Roster day(int d, Map<String, List<String>> duties) => Roster(
  type: 'sunday',
  day: Day(2026, 10, d),
  duties: [for (final e in duties.entries) Duty(role: e.key, people: e.value)],
);

List<String> people(Roster r, String role) => r.duties.firstWhere((d) => d.role == role).people;

void main() {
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
      expect(canSwapPersonTo('招待', from, '志豪', to), isTrue);
      expect(canSwapPersonTo('招待', from, '志豪', empty), isTrue);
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
      expect(canSwapPersonTo('招待', from, '志豪', there), isFalse, reason: 'on it there already');
      expect(canSwapPersonTo('招待', from, '志豪', from), isFalse);
      expect(canSwapPersonTo('招待', from, '志豪', day(25, {'招待': []}).copyWith(noService: true)), isFalse);
      expect(canSwapPersonTo('招待', from, '阿德', day(25, {'招待': []})), isFalse, reason: 'not on it here');
      expect(canSwapPersonTo('招待', from, '志豪', day(25, {'司會': []})), isFalse, reason: 'no such duty there');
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
  group('a trade lands nobody on a day they cannot serve (#169)', () {
    // 志豪 cannot serve the 11th, 美玉 the 4th; 阿德 typed in, no account.
    final away = {
      'u1': const UnavailableDays().add(Day(2026, 10, 11), Day(2026, 10, 11), note: '回高雄'),
      'u2': const UnavailableDays().add(Day(2026, 10, 4), Day(2026, 10, 4)),
    };
    Roster on(int d, List<String> names) => Roster(
      type: 'sunday',
      day: Day(2026, 10, d),
      duties: [
        Duty(role: '招待', people: names, uids: {for (final n in names) n: ?ids[n == '阿德' ? '' : n]}),
      ],
    );
    String said(List<SwapAway> list) => list.map((a) => '${a.name} ${a.day.day} ${a.note}'.trim()).join(' / ');

    test('one person: whoever goes to a day they cannot serve, either way', () {
      final a = on(4, ['志豪']);
      expect(said(personSwapAway('招待', SwapSide(a, '志豪'), SwapSide(on(11, ['小明']), '小明'), away)), '志豪 11 回高雄');
      expect(said(personSwapAway('招待', SwapSide(a, '志豪'), SwapSide(on(18, ['美玉']), '美玉'), away)), '美玉 4');
      expect(said(personSwapAway('招待', SwapSide(a, '志豪'), SwapSide(on(18, ['小明']), '小明'), away)), '');
      expect(
        said(personSwapAway('招待', SwapSide(a, '志豪'), SwapSide(on(11, []), null), away)),
        '志豪 11 回高雄',
        reason: 'moved to a day nobody is on',
      );
    });

    test('a name with no account has no days it cannot serve', () {
      final a = on(4, ['阿德']);
      expect(personSwapAway('招待', SwapSide(a, '阿德'), SwapSide(on(11, ['小明']), '小明'), away), isEmpty);
    });

    test('the whole duty: everyone on either side, each to the other day', () {
      expect(said(dutySwapAway('招待', on(4, ['志豪', '小明']), on(11, ['美玉', '阿德']), away)), '志豪 11 回高雄 / 美玉 4');
      expect(dutySwapAway('招待', on(4, ['小明']), on(18, ['阿德']), away), isEmpty);
    });

    test('dragged: a day stays open while anyone there, or nobody, can be traded with', () {
      final from = on(4, ['小明']);
      expect(
        canSwapPersonTo('招待', from, '小明', on(11, ['美玉']), unavailable: away),
        isFalse,
        reason: '美玉 cannot the 4th',
      );
      expect(canSwapPersonTo('招待', from, '小明', on(11, ['美玉', '阿德']), unavailable: away), isTrue, reason: '阿德 can');
      expect(canSwapPersonTo('招待', on(4, ['志豪']), '志豪', on(11, []), unavailable: away), isFalse);
      expect(canSwapPersonTo('招待', from, '小明', on(11, ['美玉'])), isTrue, reason: 'without them known, as before');
    });
  });
}
