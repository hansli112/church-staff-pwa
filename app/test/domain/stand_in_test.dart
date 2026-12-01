import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/pick_list.dart';
import 'package:martha/domain/serving_around.dart';
import 'package:martha/domain/staff.dart';
import 'package:martha/domain/staff_order.dart';
import 'package:martha/domain/stand_in.dart';

// 能接的人: for one duty on one day, who on its list could take it, how each
// stands (有空、同一場、這天不行), and in what order 選人 and 找一位同工代
// list them.

final sunday = Day(2026, 11, 15);

Member member(String uid, String name, {List<String> duties = const ['司琴'], String service = 'sunday'}) => Member(
  uid: uid,
  name: name,
  zones: [Zone(serviceType: service, duties: duties)],
);

final roster = Roster(
  type: 'sunday',
  day: sunday,
  duties: const [
    Duty(role: '司琴', people: ['王小明'], uids: {'王小明': 'wang'}),
    Duty(role: '招待', people: ['李美玉', '張行政'], uids: {'李美玉': 'mei', '張行政': 'office'}),
  ],
);

final order = StaffOrder({
  '司琴': ['張行政', '趙青', '李美玉'],
});

UnavailableDays off(Day from, Day to) => const UnavailableDays().add(from, to);

void main() {
  test('how each stands: 這天不行 over 同一場, 同一場 only for another duty', () {
    final s = StandIns(
      roster: roster,
      duty: '司琴',
      order: order,
      unavailable: {'office': off(sunday, sunday), 'hao': off(Day(2026, 11, 16), Day(2026, 11, 20))},
    );
    expect(s.standingOf('office'), Standing.cannotServe);
    expect(s.standingOf('mei'), Standing.sameService);
    expect(s.standingOf('wang'), Standing.free, reason: 'on this duty only');
    expect(s.standingOf('hao'), Standing.free, reason: 'away another day');
  });

  test("on the duty's list: who serves it at the service; an event's, at any", () {
    final s = StandIns(roster: roster, duty: '司琴');
    expect(s.lists(member('a', 'A')), isTrue);
    expect(s.lists(member('b', 'B', service: 'youth')), isFalse);
    expect(s.lists(member('c', 'C', duties: ['招待'])), isFalse);
    final event = Roster(
      type: 'event',
      day: sunday,
      duties: const [],
      forEvent: RosterEvent(eventId: 'e', title: '聖誕晚會', lastDay: sunday),
    );
    expect(StandIns(roster: event, duty: '司琴').lists(member('b', 'B', service: 'youth')), isTrue);
  });

  test('找一位同工代: by the 同工排序, the rest by name, 同一場 last', () {
    final s = StandIns(roster: roster, duty: '司琴', order: order);
    final people = [
      (uid: 'hao', name: '陳志豪'),
      (uid: 'mei', name: '李美玉'),
      (uid: 'office', name: '張行政'),
      (uid: 'wu', name: '吳美玉'),
      (uid: 'zhao', name: '趙青'),
    ];
    expect([for (final p in s.suggest(people)) p.uid], ['zhao', 'wu', 'hao', 'office', 'mei']);
    expect(
      [
        for (final p in StandIns(roster: roster, duty: '司琴').suggest(people)) p.uid,
      ],
      ['wu', 'zhao', 'hao', 'office', 'mei'],
    );
  });

  test('a name with spaces around it keeps its place, ranked or not', () {
    final s = StandIns(roster: roster, duty: '司琴', order: order);
    expect(
      [
        for (final p in s.suggest([(uid: 'wu', name: '吳美玉'), (uid: 'zhao', name: ' 趙青 '), (uid: 'hao', name: ' 陳志豪')]))
          p.uid,
      ],
      ['zhao', 'wu', 'hao'],
    );
    expect(s.listOrder([' 陳志豪', '吳美玉 ', '趙青 '], (n) => n), ['趙青 ', '吳美玉 ', ' 陳志豪']);
  });

  test("找一位同工代 lists them as 選人's 建議 does, those who cannot serve the day left out", () {
    final members = [
      member('wang', '王小明'),
      member('mei', '李美玉'),
      member('office', '張行政'),
      member('hao', '陳志豪'),
      member('wu', '吳美玉'),
      member('zhao', '趙青'),
      member('an', '安安'),
    ];
    final unavailable = {'an': off(sunday, sunday)};
    final pick = PickList(
      roster: roster,
      duty: roster.duties.first,
      staff: Staff(members),
      order: order,
      unavailableDays: unavailable,
      around: servingAround(roster, const [], nameOf: (_) => ''),
    );
    final suggested = [
      for (final r in pick.rows.whereType<PickName>())
        if (!r.checked && !pick.cannotServe.contains(r.name)) r.name,
    ];
    final s = StandIns(roster: roster, duty: '司琴', order: order, unavailable: unavailable);
    final asked = [
      for (final m in members)
        if (m.uid != 'wang' && s.lists(m) && s.standingOf(m.uid) != Standing.cannotServe) (uid: m.uid, name: m.name),
    ];
    expect([for (final p in s.suggest(asked)) p.name], suggested);
    expect(suggested, ['趙青', '吳美玉', '陳志豪', '張行政', '李美玉']);
  });
}
