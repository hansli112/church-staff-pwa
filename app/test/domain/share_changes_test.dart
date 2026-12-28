import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/share_changes.dart';

const duties = ['司會', '司琴', '招待'];

Roster day(int date, List<Duty> duties, {bool noService = false}) =>
    Roster(type: 'sunday', day: Day(2026, 12, date), duties: duties, noService: noService);

/// [names] on [role], each its own uid but those typed (a leading `*`).
Duty on(String role, List<String> names) => Duty(
  role: role,
  people: [for (final n in names) n.replaceFirst('*', '')],
  uids: {
    for (final n in names)
      if (!n.startsWith('*')) n: 'uid-$n',
  },
);

/// What was shared of [days], on 11月20日.
ShareSnapshot shared(List<Roster> days, {List<String> shownDuties = duties}) => ShareSnapshot(
  month: SharedMonth.of(service: 'sunday', month: Day(2026, 12, 1), duties: shownDuties, days: days),
  at: DateTime.utc(2026, 11, 20, 4),
  by: 'pastor',
);

void main() {
  final before = [
    day(6, [
      on('司會', ['謝志涵']),
      on('司琴', ['劉豪淑']),
      on('招待', ['周志玲', '何志誠']),
    ]),
    day(13, [
      on('司會', ['賴志恩']),
      on('司琴', ['郭豪雅']),
      on('招待', ['朱志涵']),
    ]),
  ];

  test('nothing shared yet: nothing to mark', () {
    expect(shareChanges(const [], before, duties), isNull);
  });

  test('the same as shared: nothing marked', () {
    final changes = shareChanges([shared(before)], before, duties)!;
    expect(changes.count, 0);
    expect(changes.marks, isFalse);
    expect(changes.tooMany, isFalse);
  });

  test('someone on in place of another is 換人: the new name is marked', () {
    final now = [
      before[0],
      day(13, [
        on('司會', ['潘志翰']),
        on('司琴', ['郭豪雅']),
        on('招待', ['朱志涵']),
      ]),
    ];
    final changes = shareChanges([shared(before)], now, duties)!;
    expect(changes.count, 1);
    expect(changes.marks, isTrue);
    final cell = changes.at(now[1], '司會')!;
    expect(cell.replaced, {'潘志翰'});
    expect(cell.removed, isEmpty);
    expect(changes.at(now[1], '司琴'), isNull);
    expect(changes.since, DateTime.utc(2026, 11, 20, 4));
  });

  test('someone taken off is marked where they were, the cell empty or not', () {
    final now = [
      day(6, [
        on('司會', []),
        on('司琴', ['劉豪淑']),
        on('招待', ['周志玲']),
      ]),
      before[1],
    ];
    final changes = shareChanges([shared(before)], now, duties)!;
    expect(changes.at(now[0], '司會')!.removed, ['謝志涵']);
    expect(changes.at(now[0], '招待')!.removed, ['何志誠']);
    expect(changes.at(now[0], '招待')!.replaced, isEmpty);
    expect(changes.count, 2);
  });

  test('a duty gone from the day is everyone on it taken off', () {
    final now = [
      day(6, [
        on('司琴', ['劉豪淑']),
        on('招待', ['周志玲', '何志誠']),
      ]),
      before[1],
    ];
    expect(shareChanges([shared(before)], now, duties)!.at(now[0], '司會')!.removed, ['謝志涵']);
  });

  test('filled in where it was empty, or beside who was there, is no change', () {
    final empty = [
      day(6, [
        on('司會', ['謝志涵']),
        on('司琴', []),
        on('招待', ['周志玲']),
      ]),
      day(13, const []),
    ];
    final now = [
      day(6, [
        on('司會', ['謝志涵']),
        on('司琴', ['劉豪淑']),
        on('招待', ['周志玲', '何志誠']),
      ]),
      before[1],
    ];
    final changes = shareChanges([shared(empty)], now, duties)!;
    expect(changes.count, 0);
    expect(changes.marks, isFalse);
  });

  test('one taken off and two put on: the first is 換人, the other put beside', () {
    final now = [
      day(6, [
        on('司會', ['謝志涵']),
        on('司琴', ['劉豪淑']),
        on('招待', ['周志玲', '施志恩', '陳志玲']),
      ]),
      before[1],
    ];
    final cell = shareChanges([shared(before)], now, duties)!.at(now[0], '招待')!;
    expect(cell.replaced, {'施志恩'});
    expect(cell.removed, isEmpty);
  });

  test('two taken off and one put on: one 換人, the other taken off', () {
    final now = [
      day(6, [
        on('司會', ['謝志涵']),
        on('司琴', ['劉豪淑']),
        on('招待', ['施志恩']),
      ]),
      before[1],
    ];
    final changes = shareChanges([shared(before)], now, duties)!;
    final cell = changes.at(now[0], '招待')!;
    expect(cell.replaced, {'施志恩'});
    expect(cell.removed, ['何志誠'], reason: 'the first taken off is the one in their place');
    expect(changes.count, 2);
  });

  test('a person renamed since is the same person; a name typed goes by its name', () {
    final typed = [
      day(6, [
        on('司會', ['謝志涵']),
        on('司琴', ['*劉豪淑']),
      ]),
    ];
    final now = [
      day(6, [
        const Duty(role: '司會', people: ['謝志恆'], uids: {'謝志恆': 'uid-謝志涵'}),
        on('司琴', ['*劉豪淑']),
      ]),
    ];
    expect(shareChanges([shared(typed)], now, duties)!.count, 0);
  });

  test('a 同工 without an account who claims one, or a name typed now a member, is the same person', () {
    final pending = [
      day(6, const [
        Duty(role: '司會', people: ['謝志涵'], uids: {'謝志涵': 'pending-1'}),
        Duty(role: '司琴', people: ['劉豪淑']),
      ]),
    ];
    final now = [
      day(6, [
        on('司會', ['謝志涵']),
        on('司琴', ['劉豪淑']),
      ]),
    ];
    expect(shareChanges([shared(pending)], now, duties)!.count, 0);
  });

  test('too many by the names in the cells compared, not the whole picture', () {
    // A 負責人 sees 司琴 only: both its names changed is too many.
    final now = [
      day(6, [
        on('司會', ['謝志涵']),
        on('司琴', ['甲']),
        on('招待', ['周志玲', '何志誠']),
      ]),
      day(13, [
        on('司會', ['賴志恩']),
        on('司琴', ['乙']),
        on('招待', ['朱志涵']),
      ]),
    ];
    expect(shareChanges([shared(before)], now, const ['司琴'])!.tooMany, isTrue);
    expect(shareChanges([shared(before)], now, duties)!.tooMany, isFalse);
  });

  test("kept over the last, a picture of some duties keeps the others' as they were", () {
    final all = shared(before).month;
    final piano = SharedMonth.of(
      service: 'sunday',
      month: Day(2026, 12, 1),
      duties: const ['司琴'],
      days: [
        day(6, [
          on('司琴', ['江豪子']),
        ]),
        before[1],
      ],
    );
    final kept = piano.over(all);
    expect(kept.duties, ['司琴', '司會', '招待']);
    expect(kept.days['2026-12-06']!['司琴']!.single.name, '江豪子');
    expect(kept.days['2026-12-06']!['司會']!.single.name, '謝志涵');
    expect(kept.days['2026-12-06']!['招待']!.length, 2);
    expect(piano.over(null), piano);
    expect(all.over(piano), all, reason: 'every duty shown: nothing kept from before');
  });

  test('a 小組 goes by its id', () {
    final host = on('司會', ['謝志涵']);
    final group = [
      day(6, [
        host,
        const Duty(role: '招待', people: ['喜樂小組'], groups: {'喜樂小組': 'sg1'}),
      ]),
    ];
    final renamed = [
      day(6, [
        host,
        const Duty(role: '招待', people: ['平安小組'], groups: {'平安小組': 'sg1'}),
      ]),
    ];
    final other = [
      day(6, [
        host,
        const Duty(role: '招待', people: ['恩典小組'], groups: {'恩典小組': 'sg2'}),
      ]),
    ];
    expect(shareChanges([shared(group)], renamed, duties)!.count, 0);
    expect(shareChanges([shared(group)], other, duties)!.at(other[0], '招待')!.replaced, {'恩典小組'});
  });

  test('a day or a duty not in the picture shared is not compared', () {
    final now = [
      ...before,
      day(20, [
        on('司會', ['呂志怡']),
      ]),
    ];
    final onlyHost = shared(before, shownDuties: const ['司會']);
    final changed = [
      day(6, [
        on('司會', ['謝志涵']),
        on('司琴', ['江豪子']),
      ]),
      before[1],
      day(20, [
        on('司會', ['呂志怡']),
      ]),
    ];
    expect(shareChanges([shared(before)], now, duties)!.count, 0);
    expect(shareChanges([onlyHost], changed, duties)!.count, 0);
  });

  test('a day with no meeting now is not compared', () {
    final now = [day(6, const [], noService: true), before[1]];
    expect(shareChanges([shared(before)], now, duties)!.count, 0);
  });

  test('more changes than half the names shared: too many, nothing marked', () {
    // 7 names shared: 4 changes is over half, 3 is not.
    Roster changed(int date, String host, String piano) => day(date, [
      on('司會', [host]),
      on('司琴', [piano]),
      on('招待', date == 6 ? ['周志玲', '何志誠'] : ['朱志涵']),
    ]);
    final three = [changed(6, '甲', '乙'), changed(13, '丙', '郭豪雅')];
    final four = [changed(6, '甲', '乙'), changed(13, '丙', '丁')];
    final some = shareChanges([shared(before)], three, duties)!;
    expect(some.count, 3);
    expect(some.tooMany, isFalse);
    expect(some.marks, isTrue);
    final many = shareChanges([shared(before)], four, duties)!;
    expect(many.tooMany, isTrue);
    expect(many.marks, isFalse);
    expect(many.at(four[0], '司會'), isNull, reason: 'nothing is marked');
  });

  test('kept as JSON and read back the same', () {
    final month = shared(before).month;
    final again = SharedMonth.fromJson(month.toJson());
    expect(again, month);
    expect(month.id, 'sunday_2026-12');
    expect(month.names, 7);
  });

  group('下次 and 自訂 share some days of a month (#320)', () {
    final december = Day(2026, 12, 1);
    final thursday = DateTime.utc(2026, 12, 3, 4);

    /// The picture of [days] alone.
    SharedMonth picture(List<Roster> days, {List<String> shownDuties = duties}) =>
        SharedMonth.of(service: 'sunday', month: december, duties: shownDuties, days: days);

    /// [month] as the backend keeps and gives it back, shared at [at].
    ShareSnapshot stored(SharedMonth month, DateTime at) =>
        ShareSnapshot(month: SharedMonth.fromJson(month.toJson())!, at: at, by: 'pastor');

    final sixth = day(6, [
      on('司會', ['潘志翰']),
      on('司琴', ['劉豪淑']),
      on('招待', ['周志玲', '何志誠']),
    ]);

    test('only those days are new: the rest stay as shared, and when', () {
      final now = stored(picture([sixth]).keptOver(shared(before), whole: false), thursday);
      expect(now.month.days.keys, unorderedEquals(['2026-12-06', '2026-12-13']));
      expect(now.month.days['2026-12-06']!['司會']!.single.name, '潘志翰');
      expect(now.month.days['2026-12-13']!['司會']!.single.name, '賴志恩');
      expect(now.atOf('2026-12-06'), thursday);
      expect(now.atOf('2026-12-13'), DateTime.utc(2026, 11, 20, 4));
    });

    test('a third share keeps each day’s own time', () {
      final second = stored(picture([sixth]).keptOver(shared(before), whole: false), thursday);
      final third = stored(
        picture([
          day(20, [
            on('司會', ['呂志怡']),
          ]),
        ]).keptOver(second, whole: false),
        DateTime.utc(2026, 12, 9),
      );
      expect(third.atOf('2026-12-13'), DateTime.utc(2026, 11, 20, 4));
      expect(third.atOf('2026-12-06'), thursday);
      expect(third.atOf('2026-12-20'), DateTime.utc(2026, 12, 9));
    });

    test('nothing shared before: those days alone', () {
      final alone = picture([sixth]);
      expect(alone.keptOver(null, whole: false), alone);
    });

    test('the duties a day’s picture did not show stay as they were, that day’s too', () {
      final piano = picture(
        [
          day(6, [
            on('司琴', ['江豪子']),
          ]),
        ],
        shownDuties: const ['司琴'],
      );
      final kept = piano.keptOver(shared(before), whole: false);
      expect(kept.duties, unorderedEquals(duties));
      expect(kept.days['2026-12-06']!['司琴']!.single.name, '江豪子');
      expect(kept.days['2026-12-06']!['司會']!.single.name, '謝志涵');
      expect(kept.days['2026-12-13']!['司琴']!.single.name, '郭豪雅');
    });

    test('the whole month again takes the place of every day, each at one time', () {
      final second = stored(picture([sixth]).keptOver(shared(before), whole: false), thursday);
      final whole = stored(picture([sixth, before[1]]).keptOver(second, whole: true), DateTime.utc(2026, 12, 9));
      expect(whole.month, picture([sixth, before[1]]));
      for (final date in whole.month.days.keys) {
        expect(whole.atOf(date), DateTime.utc(2026, 12, 9));
      }
    });

    test('a day kept from before says when it was shared; one just shared does not, the server does', () {
      final json = picture([sixth]).keptOver(shared(before), whole: false).toJson();
      final days = {for (final d in json['days']! as List) (d as Map)['date']: d['at']};
      expect(days, {'2026-12-06': null, '2026-12-13': '2026-11-20T04:00:00.000Z'});
      expect(json.keys, unorderedEquals(['type', 'month', 'duties', 'days']), reason: 'the rules allow no more');
    });

    test('kept before days had a time, or with one that is none: when the picture was shared', () {
      final json = shared(before).month.toJson();
      ((json['days']! as List).first as Map)['at'] = 7;
      ((json['days']! as List).last as Map)['at'] = 'soon';
      final old = ShareSnapshot(month: SharedMonth.fromJson(json)!, at: thursday, by: 'pastor');
      expect(old.month.days, hasLength(2));
      expect(old.atOf('2026-12-06'), thursday);
      expect(old.atOf('2026-12-13'), thursday);
    });

    test('the date said is the earliest of the days marked, not of the month', () {
      final second = stored(picture([sixth]).keptOver(shared(before), whole: false), thursday);
      final again = day(6, [
        on('司會', ['甲']),
        on('司琴', ['劉豪淑']),
        on('招待', ['周志玲', '何志誠']),
      ]);
      final both = [
        again,
        day(13, [
          on('司會', ['乙']),
          on('司琴', ['郭豪雅']),
          on('招待', ['朱志涵']),
        ]),
      ];
      expect(shareChanges([second], [again, before[1]], duties)!.since, thursday);
      expect(shareChanges([second], both, duties)!.since, DateTime.utc(2026, 11, 20, 4));
    });

    test('a picture of several months is compared with each month’s own', () {
      final january = Roster(
        type: 'sunday',
        day: Day(2027, 1, 3),
        duties: [
          on('司會', ['李惠君']),
        ],
      );
      final last = [
        shared(before),
        ShareSnapshot(
          month: SharedMonth.of(service: 'sunday', month: Day(2027, 1, 1), duties: duties, days: [january]),
          at: thursday,
          by: 'pastor',
        ),
      ];
      final now = [
        ...before,
        january.copyWith(
          duties: [
            on('司會', ['盧惠怡']),
          ],
        ),
      ];
      final changes = shareChanges(last, now, duties)!;
      expect(changes.count, 1);
      expect(changes.at(now.last, '司會')!.replaced, {'盧惠怡'});
      expect(changes.since, thursday);
    });
  });
}
