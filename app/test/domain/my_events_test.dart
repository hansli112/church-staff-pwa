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
      expect(calendarShows('all', mine, null, const {}), isTrue);
      final church = CalendarEvent(title: '感恩', start: DateTime(2026, 11, 8), end: DateTime(2026, 11, 8, 1), id: 'z');
      expect(calendarShows('mine', church, null, const {}), isTrue);
    });

    test('a group\'s event is mine when its roster has me', () {
      expect(calendarShows('mine', mine, null, const {}), isFalse);
      expect(calendarShows('mine', mine, null, const {'a'}), isTrue);
    });

    test('a group filter shows that group\'s', () {
      expect(calendarShows('service:sunday', mine, null, const {}), isTrue);
      expect(calendarShows('service:youth', mine, null, const {}), isFalse);
    });
  });
}
