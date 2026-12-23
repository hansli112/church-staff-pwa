import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/schedule.dart';

Day _nov(int d) => Day(2026, 11, d);

void main() {
  test('a day, or a stretch either way round, covers its days', () {
    final days = const UnavailableDays().add(_nov(16), _nov(16)).add(_nov(25), _nov(20), note: '出國');
    expect(days.spans, [UnavailableSpan(_nov(16), _nov(16)), UnavailableSpan(_nov(20), _nov(25), note: '出國')]);
    expect(days.on(_nov(22))?.note, '出國');
    expect(days.on(_nov(17)), isNull);
  });

  test('days next to or over a stretch join it, keeping what it says', () {
    final days = const UnavailableDays()
        .add(_nov(20), _nov(25), note: '出國')
        .add(_nov(26), _nov(26))
        .add(_nov(18), _nov(19))
        .add(_nov(10), _nov(10));
    expect(days.spans, [UnavailableSpan(_nov(10), _nov(10)), UnavailableSpan(_nov(18), _nov(26), note: '出國')]);
    expect(days.add(_nov(11), _nov(17)).spans, [UnavailableSpan(_nov(10), _nov(26), note: '出國')]);
    expect(days.add(_nov(24), _nov(27), note: '探親').spans.last, UnavailableSpan(_nov(18), _nov(27), note: '探親'));
  });

  test('taking a day out of a stretch splits it', () {
    final days = const UnavailableDays().add(_nov(20), _nov(25), note: '出國');
    expect(days.without(_nov(22)).spans, [
      UnavailableSpan(_nov(20), _nov(21), note: '出國'),
      UnavailableSpan(_nov(23), _nov(25), note: '出國'),
    ]);
    expect(days.without(_nov(20)).spans, [UnavailableSpan(_nov(21), _nov(25), note: '出國')]);
    expect(days.without(_nov(26)), days);
    expect(const UnavailableDays().add(_nov(3), _nov(3)).without(_nov(3)).isEmpty, isTrue);
  });

  test('taking days out, either way round, splits or drops each stretch they cross', () {
    final days = const UnavailableDays().add(_nov(3), _nov(5)).add(_nov(10), _nov(20), note: '出國');
    expect(days.without(_nov(15), _nov(4)).spans, [
      UnavailableSpan(_nov(3), _nov(3)),
      UnavailableSpan(_nov(16), _nov(20), note: '出國'),
    ]);
    expect(days.without(_nov(12), _nov(13)).spans, [
      UnavailableSpan(_nov(3), _nov(5)),
      UnavailableSpan(_nov(10), _nov(11), note: '出國'),
      UnavailableSpan(_nov(14), _nov(20), note: '出國'),
    ]);
    expect(days.without(_nov(1), _nov(30)).isEmpty, isTrue);
  });

  test('a stretch is noted or taken out whole', () {
    final days = const UnavailableDays().add(_nov(20), _nov(25)).add(_nov(3), _nov(3));
    final trip = days.spans.last;
    expect(days.edited(trip, note: ' 出國 ').on(_nov(21))?.note, '出國');
    expect(days.remove(trip).spans, [UnavailableSpan(_nov(3), _nov(3))]);
  });

  test('from today on, stretches already over are gone; one under way stays', () {
    final days = const UnavailableDays().add(_nov(3), _nov(5)).add(_nov(9), _nov(12)).add(_nov(20), _nov(20));
    expect(days.since(_nov(10)).spans, [UnavailableSpan(_nov(9), _nov(12)), UnavailableSpan(_nov(20), _nov(20))]);
  });

  test("who cannot serve on a roster's days, an event's over several", () {
    final everyone = {
      'mei': const UnavailableDays().add(_nov(20), _nov(25), note: '出國'),
      'hao': const UnavailableDays().add(_nov(15), _nov(15)),
    };
    expect(unavailableOn(Roster(type: 'sunday', day: _nov(22)), everyone), {
      'mei': UnavailableSpan(_nov(20), _nov(25), note: '出國'),
    });
    expect(unavailableOn(Roster(type: 'sunday', day: _nov(29)), everyone), isEmpty);
    final retreat = Roster(
      type: '',
      day: _nov(14),
      forEvent: RosterEvent(eventId: 'e1', title: '退修會', lastDay: _nov(16)),
    );
    expect(unavailableOn(retreat, everyone).keys, ['hao']);
  });

  test(
    'a month asked, by the person: every day they marked, on whichever service’s day; those this one meets on marked',
    () {
      final mei = const UnavailableDays()
          .add(_nov(20), _nov(25), note: '出國')
          .add(_nov(7), _nov(7))
          .add(_nov(15), _nov(15))
          .add(Day(2026, 10, 30), _nov(2))
          .add(Day(2026, 12, 6), Day(2026, 12, 6));
      final days = [
        for (final d in [1, 8, 15, 22, 29]) Roster(type: 'sunday', day: _nov(d), noService: d == 15),
      ];
      expect(unavailableInMonths(mei, days, from: _nov(1), to: _nov(30)), [
        (from: _nov(1), to: _nov(2), note: '', clash: true),
        (from: _nov(7), to: _nov(7), note: '', clash: false),
        (from: _nov(15), to: _nov(15), note: '', clash: false),
        (from: _nov(20), to: _nov(25), note: '出國', clash: true),
      ]);
      expect(unavailableInMonths(const UnavailableDays(), days, from: _nov(1), to: _nov(30)), isEmpty);
    },
  );

  test('a stretch is the same days and note whoever wrote it; when kept is not what they are', () {
    final d = Day(2026, 12, 13);
    expect(UnavailableSpan(d, d, by: 'pastor', byName: '王牧師'), UnavailableSpan(d, d));
    expect(UnavailableDays([UnavailableSpan(d, d)], DateTime(2026)), UnavailableDays([UnavailableSpan(d, d)]));
    final kept = UnavailableDays([UnavailableSpan(d, d.addDays(2), note: '出國', by: 'pastor', byName: '王牧師')]);
    expect(kept.without(d.addDays(1)).spans.map((s) => s.byName), ['王牧師', '王牧師'], reason: 'split, still theirs');
    expect(
      kept.edited(kept.spans.single, note: '回南部').spans.single.by,
      'pastor',
      reason: 'the backend says whose once kept',
    );
  });

  test("one without an account claimed: their days and the member's as one, touching ones joined", () {
    Day dec(int d) => Day(2026, 12, d);
    final mine = UnavailableDays([UnavailableSpan(dec(5), dec(6), note: '出國')], DateTime(2026, 11));
    final theirs = UnavailableDays([
      UnavailableSpan(dec(7), dec(7), by: 'lead', byName: '林同工'),
      UnavailableSpan(dec(20), dec(20), by: 'lead', byName: '林同工'),
    ]);
    final joined = mine.joined(theirs, limit: 100);
    expect(joined.spans, [UnavailableSpan(dec(5), dec(7), note: '出國'), UnavailableSpan(dec(20), dec(20))]);
    expect([for (final s in joined.spans) s.by], [null, 'lead'], reason: 'joined with her own: hers');
    expect(joined.updatedAt, DateTime(2026, 11));
    expect(mine.joined(theirs, limit: 1).spans.length, 1, reason: 'the earliest, at most');
  });

  test('the overview lists those without an account on their own, each with their days, never as not sent', () {
    const kid = Member(uid: 'kid', name: '林小恩');
    const grown = Member(uid: 'grown', name: '蔡志翰');
    final today = Day(2026, 10, 1);
    final o = unavailableOverview(
      const [],
      {'kid': const UnavailableDays().add(Day(2026, 10, 11), Day(2026, 10, 11))},
      const {},
      const [],
      today: today,
      noAccount: const [kid, grown],
    );
    expect([for (final n in o.noAccount) (n.member.uid, n.off.length)], [('kid', 1), ('grown', 0)]);
    expect([o.off.length, o.unsent.length, o.free.length], [0, 0, 0]);
  });

  test('the overview keeps one with only days an admin marked for them as 還沒填, those days with them', () {
    const wu = Member(uid: 'wu', name: '吳宗翰');
    const zheng = Member(uid: 'zheng', name: '鄭家豪');
    const lin = Member(uid: 'lin', name: '林建宏');
    final today = Day(2026, 12, 1);
    UnavailableDays marked(Day d) => UnavailableDays([UnavailableSpan(d, d, by: 'admin', byName: '王牧師')]);
    final o = unavailableOverview(
      const [wu, zheng, lin],
      {
        'wu': marked(Day(2027, 1, 17)),
        'zheng': UnavailableDays([
          UnavailableSpan(Day(2027, 1, 10), Day(2027, 1, 10), note: '出差'),
          UnavailableSpan(Day(2027, 1, 17), Day(2027, 1, 17), by: 'admin', byName: '王牧師'),
        ]),
        'lin': marked(Day(2027, 1, 24)),
      },
      {'lin': SentMonths.through(Day(2026, 12, 1))},
      const [],
      today: today,
    );
    expect([for (final u in o.unsent) (u.member.uid, u.off.length)], [('wu', 1)]);
    expect([for (final f in o.off) f.member.uid], ['zheng', 'lin'], reason: 'their own days, or sent theirs');
    expect(o.free, isEmpty);
  });

  test('asked of me: sent once sent through the last month asked; waiting until it is over', () {
    final at = DateTime.utc(2026, 11, 20, 9);
    final asked = UnavailableAsked(at: at, from: Day(2026, 12, 1), to: Day(2027, 1, 1));
    expect(asked.waitingOn(_nov(23)), isTrue);
    SentMonths sent(Day from, Day to) => SentMonths([(from: from, to: to)]);
    expect(
      UnavailableAsked(at: at, from: asked.from, to: asked.to, sentMonths: sent(asked.from, asked.to)).sent,
      isTrue,
    );
    expect(
      UnavailableAsked(at: at, from: asked.from, to: asked.to, sentMonths: SentMonths.through(Day(2027, 3, 1))).sent,
      isTrue,
    );
    final some = UnavailableAsked(at: at, from: asked.from, to: asked.to, sentMonths: sent(asked.from, asked.from));
    expect(some.sent, isFalse, reason: 'only December sent');
    final later = UnavailableAsked(at: at, from: asked.from, to: asked.to, sentMonths: sent(asked.to, asked.to));
    expect(later.sent, isFalse, reason: 'only January sent: December was never');
    expect(some.waitingOn(_nov(23)), isTrue);
    expect(asked.waitingOn(Day(2027, 1, 31)), isTrue);
    expect(asked.waitingOn(Day(2027, 2, 1)), isFalse);
  });

  test('who filled the months: sent through the last; who sent some of them waits after who sent none', () {
    const mei = Member(uid: 'mei', name: '李美玉');
    const hao = Member(uid: 'hao', name: '林豪佳');
    const yu = Member(uid: 'yu', name: '高宇軒');
    const lin = Member(uid: 'lin', name: '小林');
    const zhi = Member(uid: 'zhi', name: '張志明');
    const ai = Member(uid: 'ai', name: '王愛');
    final fill = whoFilled(
      const [mei, hao, yu, lin, zhi, ai],
      {
        'mei': SentMonths.through(Day(2027, 1, 1)),
        'hao': SentMonths.through(Day(2027, 3, 1)),
        'lin': SentMonths.through(Day(2027, 4, 1)),
        'zhi': SentMonths.through(Day(2026, 11, 1)),
        // January to March sent, December never: waits, with nothing to say it sent the first.
        'ai': SentMonths([(from: Day(2027, 1, 1), to: Day(2027, 3, 1))]),
      },
      from: Day(2026, 12, 1),
      to: Day(2027, 3, 1),
    );
    expect(fill.waiting, [yu, zhi, mei, ai], reason: 'zhi sent only before the months');
    expect(fill.partly, {'mei': Day(2027, 1, 1)});
    expect(fill.filled, [hao, lin]);
    expect(whoFilled(const [mei], const {}, from: Day(2026, 12, 1), to: Day(2026, 12, 1)).waiting, [mei]);
  });

  test("the weekdays dimmed: those none of one's services meet on; none for one in no service", () {
    const services = [
      Service(id: 'sunday', name: '主日崇拜', weekdays: [7]),
      Service(id: 'dawn', name: '晨更', weekdays: [1, 2, 3, 4, 5]),
      Service(id: 'prayer', name: '禱告會', weekdays: [3]),
    ];
    const mei = Member(
      uid: 'mei',
      name: '李美玉',
      zones: [
        Zone(serviceType: 'sunday'),
        Zone(serviceType: 'prayer'),
      ],
    );
    expect(dimmedWeekdays(mei, services), {1, 2, 4, 5, 6});
    expect(dimmedWeekdays(const Member(uid: 'hao', name: '陳志豪'), services), isEmpty);
  });

  group('servingBetween: what 標不行 on a day waits on (提案 (b))', () {
    Roster sunday(int d, List<Duty> duties, {String type = 'sunday', bool noService = false}) =>
        Roster(type: type, day: Day(2026, 12, d), duties: duties, noService: noService);
    Duty duty(String role, Map<String, String> uids, {Map<String, String> groups = const {}}) =>
        Duty(role: role, people: [...uids.keys, ...groups.keys], uids: uids, groups: groups);
    final rosters = [
      sunday(27, [
        duty('司會', {'李美玉': 'mei'}),
      ]),
      sunday(20, [
        duty('司會', {'李美玉': 'mei'}),
        duty('司琴', {'陳志豪': 'hao'}),
        duty('讀經', {'李美玉': 'mei', '陳志豪': 'hao'}),
      ]),
      sunday(20, [
        duty('司琴', {'李美玉': 'mei'}),
      ], type: 'youth'),
      sunday(13, [
        duty('招待', const {}, groups: {'喜樂小組': 'joy'}),
      ]),
      sunday(6, [
        duty('司會', {'李美玉': 'mei'}),
      ], noService: true),
      Roster(
        type: '',
        day: Day(2026, 12, 24),
        duties: [
          duty('招待', {'李美玉': 'mei'}),
        ],
        forEvent: RosterEvent(eventId: 'xmas', title: '聖誕晚會', lastDay: Day(2026, 12, 26)),
      ),
    ];

    test('a day: each service of mine on it, with my duties in its order', () {
      final on20 = servingBetween(rosters, 'mei', Day(2026, 12, 20), Day(2026, 12, 20));
      expect(
        [for (final s in on20) '${s.roster.type} ${s.duties.join('、')}'],
        [
          'sunday 司會、讀經',
          'youth 司琴',
        ],
      );
      expect(servingBetween(rosters, 'mei', Day(2026, 12, 21), Day(2026, 12, 21)), isEmpty);
      expect(servingBetween(rosters, 'hao', Day(2026, 12, 27), Day(2026, 12, 27)), isEmpty);
    });

    test('days dragged over, either way round: those served on, by day', () {
      final days = servingBetween(rosters, 'mei', Day(2026, 12, 31), Day(2026, 12, 1));
      expect([for (final s in days) s.roster.day.day], [20, 20, 27]);
    });

    test("not a day with no meeting, an event's (no 找人代 there), or a duty only my 小組 holds", () {
      expect(servingBetween(rosters, 'mei', Day(2026, 12, 6), Day(2026, 12, 6)), isEmpty);
      expect(servingBetween(rosters, 'mei', Day(2026, 12, 24), Day(2026, 12, 26)), isEmpty);
      expect(servingBetween(rosters, 'mei', Day(2026, 12, 13), Day(2026, 12, 13)), isEmpty);
    });
  });

  test('還沒填 for a day: no 不能服事的日子 from today on, nor sent through its month', () {
    Member m(String uid) => Member(uid: uid, name: uid);
    final notFilled = notFilledFor(
      [m('none'), m('dec'), m('jan'), m('off')],
      {'off': const UnavailableDays().add(Day(2027, 2, 7), Day(2027, 2, 7))},
      {'dec': SentMonths.through(Day(2026, 12, 1)), 'jan': SentMonths.through(Day(2027, 1, 1))},
      month: Day(2027, 1, 1),
      today: Day(2026, 12, 1),
    );
    expect(notFilled, {'none', 'dec'});
  });

  test('還沒填 for a month never asked between two sent: sent December–January, then March–April (#122)', () {
    const mei = Member(uid: 'mei', name: 'mei');
    final sent = {
      'mei': SentMonths([(from: Day(2026, 12, 1), to: Day(2027, 1, 1)), (from: Day(2027, 3, 1), to: Day(2027, 4, 1))]),
    };
    Set<String> notFilled(Day month) =>
        notFilledFor(const [mei], const {}, sent, month: month, today: Day(2026, 12, 1));
    expect(notFilled(Day(2027, 1, 1)), isEmpty);
    expect(notFilled(Day(2027, 2, 1)), {'mei'}, reason: 'February was never asked');
    expect(notFilled(Day(2027, 3, 1)), isEmpty);
  });

  test('還沒填 still, with only days an admin marked for them: those are not theirs sent', () {
    Member m(String uid) => Member(uid: uid, name: uid);
    final notFilled = notFilledFor(
      [m('marked'), m('both')],
      {
        'marked': UnavailableDays([UnavailableSpan(Day(2027, 1, 3), Day(2027, 1, 3), by: 'admin', byName: '王牧師')]),
        'both': UnavailableDays([
          UnavailableSpan(Day(2027, 1, 3), Day(2027, 1, 3), by: 'admin', byName: '王牧師'),
          UnavailableSpan(Day(2027, 1, 17), Day(2027, 1, 17)),
        ]),
      },
      const {},
      month: Day(2027, 1, 1),
      today: Day(2026, 12, 1),
    );
    expect(notFilled, {'marked'});
  });

  test('the months asked still to send: not sent, not gone by; waiting while any is (#128h)', () {
    final at = DateTime(2026, 12, 1);
    final asked = UnavailableAsked(
      at: at,
      from: Day(2026, 12, 1),
      to: Day(2027, 2, 1),
      sentMonths: SentMonths([(from: Day(2027, 1, 1), to: Day(2027, 1, 1))]),
    );
    expect(asked.unsentOn(Day(2026, 12, 3)), [
      Day(2026, 12, 1),
      Day(2027, 2, 1),
    ]);
    expect(asked.unsentOn(Day(2027, 1, 5)), [
      Day(2027, 2, 1),
    ], reason: 'December is gone by');
    expect(asked.waitingOn(Day(2027, 1, 5)), isTrue);
    expect(asked.partlySentOn(Day(2026, 12, 3)), isTrue, reason: 'one of three');
    expect(asked.partlySentOn(Day(2027, 1, 5)), isTrue, reason: 'one of the two not gone by');
    expect(asked.asks(Day(2027, 2, 1)), isTrue);
    expect(asked.asks(Day(2027, 3, 1)), isFalse);
    final done = UnavailableAsked(
      at: at,
      from: asked.from,
      to: asked.to,
      sentMonths: SentMonths([(from: Day(2026, 12, 1), to: Day(2027, 2, 1))]),
    );
    expect(done.waitingOn(Day(2026, 12, 3)), isFalse);
    expect(done.unsentOn(Day(2026, 12, 3)), isEmpty);
    expect(done.partlySentOn(Day(2026, 12, 3)), isFalse, reason: 'all of it');
    final none = UnavailableAsked(at: at, from: asked.from, to: asked.to);
    expect(none.partlySentOn(Day(2026, 12, 3)), isFalse, reason: 'none of it');
  });
}
