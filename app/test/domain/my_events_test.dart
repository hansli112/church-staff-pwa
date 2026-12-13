import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/my_events.dart';

/// An event's roster with [duties].
Roster _event(String id, List<Duty> duties) => Roster(
  type: '',
  day: Day(2026, 11, 8),
  duties: duties,
  forEvent: RosterEvent(eventId: id, title: '洗禮', lastDay: Day(2026, 11, 8)),
);

void main() {
  const byName = Duty(role: '招待', people: ['李美玉'], uids: {'李美玉': 'mei'});
  const byGroup = Duty(role: '招待', people: ['喜樂小組'], groups: {'喜樂小組': 'joy'});
  const groupGone = Duty(role: '招待', groups: {'喜樂小組': 'joy'});
  // Bound to 美玉, whose name was taken off the list.
  const nameGone = Duty(role: '招待', uids: {'李美玉': 'mei'});

  group('servedAt', () {
    test('an event is mine by name, or through my 小組 while its name is still on the duty', () {
      final rosters = [
        _event('a', [byName]),
        _event('b', [byGroup]),
        _event('c', [groupGone]),
      ];
      expect(servedAt(rosters, 'mei', const {}), {'a'});
      expect(servedAt(rosters, 'mei', const {'joy'}), {'a', 'b'});
      expect(servedAt(rosters, 'mei', const {'peace'}), {'a'});
    });

    test('a name taken off the duty is not mine, the account still bound to it', () {
      // Changed from the calendar's old `holds`, which counted it; as
      // Roster.dutiesOf and testdata/church_rules.json rosterIdentity.
      expect(
        servedAt(
          [
            _event('a', [nameGone]),
          ],
          'mei',
          const {},
        ),
        isEmpty,
      );
    });

    test('only an event\'s roster counts, and not without an account', () {
      final service = Roster(type: 'sunday', day: Day(2026, 11, 8), duties: const [byName]);
      expect(servedAt([service], 'mei', const {}), isEmpty);
      expect(
        servedAt(
          [
            _event('a', [byName]),
          ],
          '',
          const {},
        ),
        isEmpty,
      );
    });
  });

  group('calendarShows', () {
    final mine = CalendarEvent(
      title: '洗禮',
      start: DateTime(2026, 11, 8),
      end: DateTime(2026, 11, 8, 1),
      id: 'a',
      group: 'service:sunday',
    );

    test('all shows everything; the church\'s own events are mine too', () {
      expect(calendarShows({'all'}, mine, null, const {}), isTrue);
      final church = CalendarEvent(title: '感恩', start: DateTime(2026, 11, 8), end: DateTime(2026, 11, 8, 1), id: 'z');
      expect(calendarShows({'mine'}, church, null, const {}), isTrue);
    });

    test('a group\'s event is mine when its roster has me', () {
      expect(calendarShows({'mine'}, mine, null, const {}), isFalse);
      expect(calendarShows({'mine'}, mine, null, const {'a'}), isTrue);
    });

    test('a group filter shows that group\'s', () {
      expect(calendarShows({'service:sunday'}, mine, null, const {}), isTrue);
      expect(calendarShows({'service:youth'}, mine, null, const {}), isFalse);
    });
    test('several filters show the union: an event any of them shows', () {
      expect(calendarShows({'service:youth', 'service:sunday'}, mine, null, const {}), isTrue);
      expect(calendarShows({'service:youth', 'mine'}, mine, null, const {}), isFalse);
      expect(calendarShows({'service:youth', 'mine'}, mine, null, const {'a'}), isTrue);
      expect(calendarShows(const {}, mine, null, const {}), isFalse);
    });
  });

  group('toggleCalendarFilter', () {
    test('every row ticked again is 全部 again, so a later 聚會 shows', () {
      const rows = {'service:sunday', 'ministry:worship'};
      expect(toggleCalendarFilter({'service:sunday'}, 'ministry:worship', everything: rows), {'all'});
      // With 跟我有關的 beside them, which 全部 holds too.
      expect(toggleCalendarFilter({'mine', 'service:sunday'}, 'ministry:worship', everything: rows), {'all'});
    });

    test('ticking one drops 全部', () {
      expect(toggleCalendarFilter({'mine'}, 'service:sunday'), {'mine', 'service:sunday'});
    });

    test('from 全部 every row shows ticked: a tap unticks that one and the rest stay (2026-12-13)', () {
      const rows = {'service:sunday', 'service:youth', 'ministry:worship'};
      expect(toggleCalendarFilter({'all'}, 'ministry:worship', everything: rows), {'service:sunday', 'service:youth'});
      expect(
        toggleCalendarFilter({'all'}, 'service:sunday', everything: const {'service:sunday'}, fallback: 'mine'),
        {'mine'},
        reason: 'the last one unticked',
      );
      expect(
        toggleCalendarFilter(
          {'all'},
          'small:joy',
          everything: rows,
          smallGroupService: const {'small:joy': 'service:youth', 'small:peace': 'service:youth'},
        ),
        {'service:sunday', 'ministry:worship', 'small:peace'},
        reason: 'a 小組 unticked: its service gives way to the other 小組',
      );
    });

    test('ticking 全部 clears the rest', () {
      expect(toggleCalendarFilter({'mine', 'service:sunday'}, 'all'), {'all'});
      expect(toggleCalendarFilter({'all'}, 'all'), {'all'});
    });

    test('unticking the last one goes back to where this member starts', () {
      expect(toggleCalendarFilter({'mine'}, 'mine'), {'all'});
      expect(toggleCalendarFilter({'mine'}, 'mine', fallback: 'mine'), {'mine'});
      expect(toggleCalendarFilter({'service:sunday'}, 'service:sunday', fallback: 'mine'), {'mine'});
      expect(toggleCalendarFilter({'mine', 'service:sunday'}, 'mine'), {'service:sunday'});
    });
  });

  group('an event of several groups (#87)', () {
    final e = CalendarEvent(
      title: '聯合',
      start: DateTime(2026, 11, 8),
      end: DateTime(2026, 11, 8, 1),
      id: 'x',
      groups: const ['ministry:a', 'ministry:b'],
    );

    test('any one group ticked shows it', () {
      expect(calendarShows({'ministry:b'}, e, null, const {}), isTrue);
      expect(calendarShows({'ministry:a'}, e, null, const {}), isTrue);
      expect(calendarShows({'ministry:c'}, e, null, const {}), isFalse);
    });

    test('mine only when it is the church\'s, I serve at it, or I am in one of them', () {
      expect(calendarShows({'mine'}, e, null, const {}), isFalse);
      expect(calendarShows({'mine'}, e, null, const {'x'}), isTrue);
    });
  });

  group('小組 under a service', () {
    final inYouth = {'small:joy': 'service:youth', 'small:peace': 'service:youth', 'small:grace': 'service:sunday'};
    CalendarEvent of(String group) =>
        CalendarEvent(title: '烤肉', start: DateTime(2026, 11, 8), end: DateTime(2026, 11, 8, 1), id: 'x', group: group);

    test('a service shows its 小組\' events too', () {
      expect(calendarShows({'service:youth'}, of('small:joy'), null, const {}, smallGroupService: inYouth), isTrue);
      expect(calendarShows({'service:youth'}, of('small:grace'), null, const {}, smallGroupService: inYouth), isFalse);
      expect(calendarShows({'service:youth'}, of('small:joy'), null, const {}), isFalse, reason: 'none known');
    });

    test('one 小組 ticked shows its own only, not the service\'s', () {
      final filters = {'small:joy'};
      expect(calendarShows(filters, of('small:joy'), null, const {}, smallGroupService: inYouth), isTrue);
      expect(calendarShows(filters, of('small:peace'), null, const {}, smallGroupService: inYouth), isFalse);
      expect(calendarShows(filters, of('service:youth'), null, const {}, smallGroupService: inYouth), isFalse);
    });

    test('a 小組 that changed service goes with the new one', () {
      final moved = {...inYouth, 'small:joy': 'service:sunday'};
      expect(calendarShows({'service:youth'}, of('small:joy'), null, const {}, smallGroupService: moved), isFalse);
      expect(calendarShows({'service:sunday'}, of('small:joy'), null, const {}, smallGroupService: moved), isTrue);
    });

    test('ticking a service takes its 小組 into it; all of them ticked is not the service', () {
      expect(toggleCalendarFilter({'small:joy'}, 'service:youth', smallGroupService: inYouth), {'service:youth'});
      expect(toggleCalendarFilter({'small:joy'}, 'small:peace', smallGroupService: inYouth), {
        'small:joy',
        'small:peace',
      });
      expect(toggleCalendarFilter({'all'}, 'small:joy', smallGroupService: inYouth), {'small:joy'});
    });

    test('unticking one 小組 of a ticked service leaves the others, not the service', () {
      expect(toggleCalendarFilter({'service:youth'}, 'small:joy', smallGroupService: inYouth), {'small:peace'});
      expect(toggleCalendarFilter({'small:joy'}, 'small:joy', smallGroupService: inYouth), {'all'});
      expect(toggleCalendarFilter({'service:youth'}, 'service:youth', smallGroupService: inYouth), {'all'});
    });
  });

  group('offeredCalendarFilters', () {
    test('keeps those still offered, in the order of the menu', () {
      expect(
        offeredCalendarFilters({'ministry:gone', 'service:sunday', 'mine'}, ['mine', 'all', 'service:sunday']),
        ['mine', 'service:sunday'],
      );
    });

    test('none offered is empty', () {
      expect(offeredCalendarFilters({'ministry:gone'}, ['mine', 'all']), isEmpty);
    });
  });
}
