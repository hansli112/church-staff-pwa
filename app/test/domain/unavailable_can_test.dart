import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/pick_list.dart';
import 'package:martha/domain/roster_edit.dart';
import 'package:martha/domain/shown_roster.dart';
import 'package:martha/domain/staff.dart';
import 'package:martha/domain/staff_order.dart';
import 'package:martha/domain/stand_in.dart';
import 'package:martha/domain/swap.dart';
import 'package:martha/domain/swap_rule.dart';

// 「這天還可以做」(#250d): a day one cannot serve, but for the duties ticked.

Day _dec(int d) => Day(2026, 12, d);

const make = '投影檔案製作';
const run = '操作投影';
const canMake = ['sunday/$make'];

UnavailableSpan span(int from, int to, {String note = '', List<String> can = const []}) =>
    UnavailableSpan(_dec(from), _dec(to), note: note, can: can);

const ho = Member(
  uid: 'ho',
  name: '何志誠',
  zones: [
    Zone(serviceType: 'sunday', duties: [make, run]),
  ],
);

Roster sunday(int d, {List<Duty> duties = const []}) => Roster(type: 'sunday', day: _dec(d), duties: duties);

final away = {
  'ho': UnavailableDays([span(20, 20, note: '回南部', can: canMake)]),
};

void main() {
  test('a ticked duty can be served; the others, other services and events cannot', () {
    expect(cannotServeOn(sunday(20), 'ho', away, make), isFalse);
    expect(cannotServeOn(sunday(20), 'ho', away, run), isTrue);
    final youth = Roster(type: 'youth', day: _dec(20), duties: const []);
    expect(cannotServeOn(youth, 'ho', away, make), isTrue);
    final event = Roster(
      type: 'sunday',
      day: _dec(20),
      duties: const [],
      forEvent: RosterEvent(eventId: 'e', title: '晚會', lastDay: _dec(20)),
    );
    expect(cannotServeOn(event, 'ho', away, make), isTrue);
  });

  test('stretches that tick differently are not one', () {
    final days = UnavailableDays([span(20, 20, note: '回南部', can: canMake)]).add(_dec(21), _dec(21));
    expect(days.spans, [span(20, 20, note: '回南部', can: canMake), span(21, 21)]);
    // Days dragged over that are marked already keep their ticks.
    expect(days.add(_dec(19), _dec(22)).spans, [span(19, 19), span(20, 20, note: '回南部', can: canMake), span(21, 22)]);
  });

  test('taking days out and writing a reason keep the ticks', () {
    final days = UnavailableDays([span(20, 22, can: canMake)]);
    expect(days.without(_dec(21)).spans, [span(20, 20, can: canMake), span(22, 22, can: canMake)]);
    expect(days.edited(days.spans.single, note: ' 出國 ').spans, [span(20, 22, note: '出國', can: canMake)]);
    expect(days.edited(days.spans.single, note: '', can: const []).spans, [span(20, 22)]);
  });

  test("joined as one person's, a day ticks only what every record of it ticks", () {
    final mine = UnavailableDays([span(20, 22, can: canMake)]);
    final theirs = UnavailableDays([span(21, 23, note: '出差')]);
    expect(mine.joined(theirs, limit: 100).spans, [span(20, 20, can: canMake), span(21, 23, note: '出差')]);
    final both = UnavailableDays([
      span(22, 22, can: const ['sunday/$make', 'sunday/$run']),
    ]);
    expect(mine.joined(both, limit: 100).spans, [span(20, 22, can: canMake)]);
    // Touching, ticked differently: apart.
    expect(mine.joined(UnavailableDays([span(23, 23)]), limit: 100).spans, [
      span(20, 22, can: canMake),
      span(23, 23),
    ]);
  });

  test('選人: the ticked duty ranks as free and says so; another says 這天不行', () {
    PickList pick(String role) {
      final duty = Duty(role: role, people: const []);
      return PickList(
        roster: sunday(20, duties: [duty]),
        duty: duty,
        staff: Staff(const [ho]),
        order: StaffOrder(),
        unavailableDays: away,
      );
    }

    final can = pick(make);
    expect(can.cannotServe, isEmpty);
    expect(can.notesOf('何志誠')?.canDo, isTrue);
    expect(can.notesOf('何志誠')?.unavailable?.note, '回南部');
    final cannot = pick(run);
    expect(cannot.cannotServe, {'何志誠'});
    expect(cannot.notesOf('何志誠')?.canDo, isFalse);
  });

  test('a trade onto the day is allowed for the ticked duty only', () {
    Roster on(int d, String role) => sunday(
      d,
      duties: [
        Duty(role: role, people: const ['何志誠'], uids: const {'何志誠': 'ho'}),
      ],
    );
    final rule = SwapRule(away);
    expect(rule.awayOnPerson(make, SwapSide(on(13, make), '何志誠'), SwapSide(sunday(20), null)), isEmpty);
    expect(rule.awayOnPerson(run, SwapSide(on(13, run), '何志誠'), SwapSide(sunday(20), null)), hasLength(1));
    expect(coverAsked(const [ho], sunday(20), make, 'me', unavailable: away), ['ho']);
    expect(coverAsked(const [ho], sunday(20), run, 'me', unavailable: away), isEmpty);
  });

  test("安排服事's table greys the name only off the ticked duty", () {
    final roster = sunday(
      20,
      duties: const [
        Duty(role: make, people: ['何志誠'], uids: {'何志誠': 'ho'}),
        Duty(role: run, people: ['何志誠'], uids: {'何志誠': 'ho'}),
      ],
    );
    final shown = shownRoster(roster, on: RosterSurface.arranging, unavailable: away);
    expect([for (final d in shown.duties) d.people.single.unavailable], [false, true]);
  });

  test('the duties to tick are those one is on the list of, named with the service when in several', () {
    const morning = Service(id: 'sunday', name: '主日崇拜', duties: [run, make], weekdays: [7]);
    const youth = Service(id: 'youth', name: '青年崇拜', duties: ['音控'], weekdays: [6]);
    expect(unavailableCanOptions(ho, const [morning, youth]), [
      (key: 'sunday/$run', label: run),
      (key: 'sunday/$make', label: make),
    ]);
    const both = Member(
      uid: 'ho',
      name: '何志誠',
      zones: [
        Zone(serviceType: 'sunday', duties: [make, '刪掉的']),
        Zone(serviceType: 'youth', duties: ['音控']),
      ],
    );
    expect(unavailableCanOptions(both, const [morning, youth]), [
      (key: 'sunday/$make', label: '主日崇拜 $make'),
      (key: 'youth/音控', label: '青年崇拜 音控'),
    ]);
    expect(unavailableCanOptions(null, const [morning]), isEmpty);
  });
}
