import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/shown_roster.dart';

Roster sunday(List<Duty> duties, {List<EventTag> events = const [], bool noService = false, String reason = ''}) =>
    Roster(
      type: 'sunday',
      day: Day(2026, 10, 11),
      duties: duties,
      events: events,
      noService: noService,
      noServiceReason: reason,
    );

Duty on(String role, String name, String uid) => Duty(role: role, people: [name], uids: {name: uid});

List<String> roles(ShownRoster shown) => [for (final d in shown.duties) d.role];

void main() {
  group('duty order', () {
    final saved = sunday(const [
      Duty(role: '司琴'),
      Duty(role: '奉獻禱告'),
      Duty(role: '司會'),
      Duty(role: '歌者 2'),
    ]);

    test("a service's day in its 服事項目 order; ones the service lacks after them, as saved", () {
      for (final on in RosterSurface.values) {
        expect(roles(shownRoster(saved, on: on, template: const ['司會', '歌者 2', '司琴'])), [
          '司會',
          '歌者 2',
          '司琴',
          '奉獻禱告',
        ], reason: '$on');
      }
    });

    test('with no template (the service not read yet), as saved', () {
      expect(roles(shownRoster(saved, on: RosterSurface.card)), ['司琴', '奉獻禱告', '司會', '歌者 2']);
    });

    test("an event's, as saved", () {
      final event = Roster(
        type: '',
        day: Day(2026, 12, 24),
        duties: saved.duties,
        forEvent: RosterEvent(eventId: 'xmas', title: '聖誕晚會', lastDay: Day(2026, 12, 24)),
      );
      expect(roles(shownRoster(event, on: RosterSurface.card, template: const ['司會'])), [
        '司琴',
        '奉獻禱告',
        '司會',
        '歌者 2',
      ]);
    });

    group("a day's own order (dutyOrder, 2026-12-10)", () {
      const template = ['司會', '歌者 2', '司琴'];
      final day = saved.copyWith(dutyOrder: const ['司琴', '奉獻禱告', '司會', '歌者 2']);

      test("on the card it comes before the service's order", () {
        expect(roles(shownRoster(day, on: RosterSurface.card, template: template)), ['司琴', '奉獻禱告', '司會', '歌者 2']);
      });

      test("without a dutyOrder the service's order, as before", () {
        expect(
          roles(
            shownRoster(
              saved.copyWith(dutyOrder: const []),
              on: RosterSurface.card,
              template: template,
            ),
          ),
          [
            '司會',
            '歌者 2',
            '司琴',
            '奉獻禱告',
          ],
        );
      });

      test('a duty taken off the day, still listed, is ignored', () {
        final fewer = day.copyWith(
          duties: [
            for (final d in day.duties)
              if (d.role != '司會') d,
          ],
        );
        expect(roles(shownRoster(fewer, on: RosterSurface.card, template: template)), ['司琴', '奉獻禱告', '歌者 2']);
      });

      test("a duty added after it comes last, among such in the service's order, else as saved", () {
        final more = day.copyWith(
          duties: [
            ...day.duties,
            const Duty(role: '音控'),
            const Duty(role: '招待'),
          ],
          dutyOrder: const ['司琴', '司會'],
        );
        expect(
          roles(shownRoster(more, on: RosterSurface.card, template: const ['招待', '司會', '歌者 2', '司琴'])),
          ['司琴', '司會', '招待', '歌者 2', '奉獻禱告', '音控'],
        );
      });

      test("the table, the picture and an event's roster keep the service's / saved order", () {
        for (final on in [RosterSurface.arranging, RosterSurface.table, RosterSurface.gone, RosterSurface.picture]) {
          expect(roles(shownRoster(day, on: on, template: template)), ['司會', '歌者 2', '司琴', '奉獻禱告'], reason: '$on');
        }
        final event = Roster(
          type: '',
          day: Day(2026, 12, 24),
          duties: saved.duties,
          dutyOrder: const ['司會'],
          forEvent: RosterEvent(eventId: 'xmas', title: '聖誕晚會', lastDay: Day(2026, 12, 24)),
        );
        expect(roles(shownRoster(event, on: RosterSurface.card, template: template)), [
          '司琴',
          '奉獻禱告',
          '司會',
          '歌者 2',
        ]);
      });

      test('has its own order only while it shows differently from the service\'s', () {
        expect(hasOwnDutyOrder(day, template), isTrue);
        expect(hasOwnDutyOrder(saved, template), isFalse);
        expect(hasOwnDutyOrder(saved.copyWith(dutyOrder: const ['司會', '歌者 2', '司琴']), template), isFalse);
        expect(hasOwnDutyOrder(day, null), isFalse, reason: 'service not read yet');
      });
    });

    test('a duty by its name; null for one the day does not have', () {
      final shown = shownRoster(saved, on: RosterSurface.picture);
      expect(shown.duty('司會')?.duty, const Duty(role: '司會'));
      expect(shown.duty('音控'), isNull);
    });
  });

  group('特別活動', () {
    const communion = EventTag(name: '聖餐', color: 0);
    const baptism = EventTag(name: '浸禮', color: 4);
    const theme = EventTag(name: '恩典夠用', color: null);

    test('the 每週主題 is the one with no colour; the rest are the tags, in their saved order', () {
      final shown = shownRoster(sunday(const [], events: [baptism, theme, communion]), on: RosterSurface.card);
      expect(shown.theme, '恩典夠用');
      expect(shown.tags, [baptism, communion]);
      final none = shownRoster(sunday(const [], events: [communion, baptism]), on: RosterSurface.card);
      expect(none.theme, isNull);
      expect(none.tags, [communion, baptism]);
    });

    test('two themes, as an older day may have, on one line', () {
      final shown = shownRoster(
        sunday(
          const [],
          events: const [
            theme,
            EventTag(name: '信心', color: null),
          ],
        ),
        on: RosterSurface.table,
      );
      expect(shown.theme, '恩典夠用 · 信心');
      expect(shown.tags, isEmpty);
    });

    test('a day with no meeting keeps them', () {
      final shown = shownRoster(sunday(const [], events: [theme, communion], noService: true), on: RosterSurface.card);
      expect(shown.theme, '恩典夠用');
      expect(shown.tags, [communion]);
    });
  });

  group('沒有聚會', () {
    test('no duty shows, and why', () {
      final shown = shownRoster(
        sunday([on('司琴', '美玉', 'mei')], noService: true, reason: '聯合聚會'),
        on: RosterSurface.arranging,
      );
      expect(shown.noService, isTrue);
      expect(shown.reason, '聯合聚會');
      expect(shown.duties, isEmpty);
      expect(shown.duty('司琴'), isNull);
    });

    test('with no reason written, none', () {
      expect(shownRoster(sunday(const [], noService: true), on: RosterSurface.card).reason, isNull);
    });

    test('a day that meets has no reason, whatever was left', () {
      final shown = shownRoster(sunday(const [], reason: '舊的'), on: RosterSurface.card);
      expect(shown.noService, isFalse);
      expect(shown.reason, isNull);
    });
  });

  group('marks', () {
    // 美玉 on three duties, 志豪 on one, a guest on two, a 小組 on two, and
    // a binding whose name is no longer listed.
    final day = sunday(const [
      Duty(role: '司會', people: ['美玉'], uids: {'美玉': 'mei'}),
      Duty(role: '司琴', people: ['美玉'], uids: {'美玉': 'mei'}),
      Duty(
        role: '招待',
        people: ['美玉', '志豪', '青年小組', '舊小組'],
        uids: {'美玉': 'mei', '志豪': 'hao'},
        groups: {'青年小組': 'g1', '舊小組': 'gone'},
      ),
      Duty(role: '音控', people: ['青年小組'], groups: {'青年小組': 'g1'}),
      Duty(role: '投影'),
      Duty(role: '燈光', people: ['客人']),
      Duty(role: '奉獻', people: ['客人']),
      Duty(role: '讀經', uids: {'志豪': 'hao'}),
    ]);
    final everyone = {
      'hao': UnavailableDays([UnavailableSpan(Day(2026, 10, 10), Day(2026, 10, 12), note: '出差')]),
      'mei': UnavailableDays([UnavailableSpan(Day(2026, 10, 18), Day(2026, 10, 18))]),
    };
    ShownRoster show(RosterSurface on) =>
        shownRoster(day, on: on, smallGroups: const {'g1'}, unavailable: everyone, me: 'hao');

    test('on the card: a 小組 of the church has its icon, one gone none; my own name', () {
      expect(show(RosterSurface.card).duty('招待')!.people, const [
        ShownName('美玉'),
        ShownName('志豪', mine: true),
        ShownName('青年小組', smallGroup: true),
        ShownName('舊小組'),
      ]);
      expect(show(RosterSurface.card).duty('招待')!.mine, isTrue);
      expect(show(RosterSurface.card).duty('司會')!.mine, isFalse);
    });

    test('arranging: how many duties, two or more, by account only; who cannot serve the day', () {
      final shown = show(RosterSurface.arranging);
      expect(shown.duty('司會')!.people, const [ShownName('美玉', atOnce: 3)]);
      expect(shown.duty('招待')!.people, const [
        ShownName('美玉', atOnce: 3),
        ShownName('志豪', unavailable: true),
        ShownName('青年小組'),
        ShownName('舊小組'),
      ], reason: '志豪 once: the 讀經 binding is not listed; no 小組 icon');
      expect(shown.duty('燈光')!.people, const [ShownName('客人')], reason: 'a guest is not counted');
      expect(shown.duty('音控')!.people, const [ShownName('青年小組')], reason: 'nor a 小組');
    });

    test('nobody else on two duties: no count', () {
      final shown = shownRoster(sunday([on('司會', '美玉', 'mei')]), on: RosterSurface.arranging);
      expect(shown.duty('司會')!.people, const [ShownName('美玉')]);
    });

    test('the table: my own name only', () {
      expect(show(RosterSurface.table).duty('招待')!.people, const [
        ShownName('美玉'),
        ShownName('志豪', mine: true),
        ShownName('青年小組'),
        ShownName('舊小組'),
      ]);
    });

    test('a day gone by and the picture: the names alone', () {
      for (final on in [RosterSurface.gone, RosterSurface.picture]) {
        final shown = show(on);
        for (final d in shown.duties) {
          expect(d.people, [for (final n in d.duty.people) ShownName(n)], reason: '$on ${d.role}');
        }
      }
    });

    test('nobody is mine without a me', () {
      final shown = shownRoster(day, on: RosterSurface.card, smallGroups: const {'g1'});
      expect(shown.duties.any((d) => d.mine), isFalse);
    });

    test('an empty duty shows nobody', () {
      expect(show(RosterSurface.arranging).duty('投影')!.people, isEmpty);
      expect(show(RosterSurface.card).duty('讀經')!.people, isEmpty);
    });
  });
}
