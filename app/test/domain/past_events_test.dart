import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/event_times.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/past_events.dart';

CalendarEvent _on(String title, DateTime day, {List<String> groups = const []}) => CalendarEvent(
  title: title,
  start: DateTime.utc(day.year, day.month, day.day, 19),
  end: DateTime.utc(day.year, day.month, day.day, 21, 30),
  location: '大堂',
  description: '<p>備茶點</p>',
  groups: groups,
);

List<String> _titles(List<CalendarEvent> events) => [for (final e in events) e.title];

void main() {
  group('what of the church’s events can be started from', () {
    final now = DateTime.utc(2026, 10, 2, 10);

    test('those over, back to the same month last year, one of each name, the latest', () {
      final events = [
        _on('聖誕 晚會', DateTime.utc(2025, 12, 24)),
        _on('聖誕晚會', DateTime.utc(2025, 12, 26)),
        CalendarEvent(title: '十月初', start: DateTime.utc(2025, 10), end: DateTime.utc(2025, 10, 2), allDay: true),
        CalendarEvent(title: '太久', start: DateTime.utc(2025, 9, 29), end: DateTime.utc(2025, 9, 30), allDay: true),
        CalendarEvent(title: '今天整天', start: DateTime.utc(2026, 10, 2), end: DateTime.utc(2026, 10, 3), allDay: true),
        _on('下週', DateTime.utc(2026, 10, 9)),
        CalendarEvent(title: '生日', start: DateTime.utc(2026, 9), end: DateTime.utc(2026, 9, 2), googleOnly: true),
      ];
      expect(_titles(pastEventsOf(events, now)), ['聖誕晚會', '十月初']);
    });
  });

  group('testdata/past_events.json, as the backend', () {
    final rules = jsonDecode(File('../testdata/past_events.json').readAsStringSync()) as Map<String, dynamic>;
    DateTime wall(Object? t) => DateTime.parse('${(t as String).length == 10 ? '${t}T00:00:00' : t}Z');
    for (final r in (rules['rows'] as List).cast<Map<String, dynamic>>()) {
      test(r['why'] as String, () {
        final events = [
          for (final e in (r['events'] as List).cast<Map<String, dynamic>>())
            CalendarEvent(
              title: e['title'] as String,
              start: wall(e['start']),
              end: wall(e['end']),
              allDay: e['allDay'] == true,
              googleOnly: e['googleOnly'] == true,
            ),
        ];
        expect(_titles(pastEventsOf(events, wall(r['now']))), r['out']);
      });
    }
  });

  group('the ones like the name typed', () {
    final past = [
      _on('青年聖誕聚會', DateTime.utc(2026, 9, 1)),
      _on('聖誕晚會', DateTime.utc(2025, 12, 24)),
      _on('聖誕晚會彩排', DateTime.utc(2025, 12, 23)),
      _on('聖誕節報佳音', DateTime.utc(2025, 12, 20)),
      _on('同工會', DateTime.utc(2026, 9, 4)),
    ];

    test('at most three, those starting with it first, then latest first', () {
      expect(_titles(similarEvents(past, '聖誕')), ['聖誕晚會', '聖誕晚會彩排', '聖誕節報佳音']);
      expect(_titles(similarEvents(past, '晚會')), ['聖誕晚會', '聖誕晚會彩排']);
      expect(_titles(similarEvents(past, '誕聚')), ['青年聖誕聚會']);
    });

    test('Simplified or Traditional, spaces or not', () {
      expect(_titles(similarEvents(past, '圣诞 晚')), ['聖誕晚會', '聖誕晚會彩排']);
    });

    test('nothing under two characters, or when none is like it', () {
      expect(similarEvents(past, '聖'), isEmpty);
      expect(similarEvents(past, ' 聖 '), isEmpty);
      expect(similarEvents(past, '聚餐'), isEmpty);
    });
  });

  group('starting from a past event', () {
    final initial = EventTimes.of(null, initialDay: DateTime.utc(2026, 12, 24));
    EventStart start(
      CalendarEvent past, {
      EventTimes? times,
      String location = '',
      String description = '',
      List<String> groups = const ['service:youth'],
      Set<String?>? choosable = const {null, 'service:youth', 'service:sunday'},
      Set<EventField> edited = const {},
    }) => startFrom(
      past,
      times: times ?? initial,
      location: location,
      description: description,
      groups: groups,
      initialGroups: const ['service:youth'],
      choosable: choosable,
      edited: edited,
    );

    test('its times, place, text and group, on the day picked', () {
      final s = start(_on('聖誕晚會', DateTime.utc(2025, 12, 24), groups: ['service:sunday']));
      expect(s.times.start, DateTime.utc(2026, 12, 24, 19));
      expect(s.times.end, DateTime.utc(2026, 12, 24, 21, 30));
      expect(s.location, '大堂');
      expect(s.description, '備茶點');
      expect(s.groups, ['service:sunday']);
    });

    test('one of several days keeps as many', () {
      final camp = CalendarEvent(
        title: '營會',
        start: DateTime.utc(2026, 7, 3),
        end: DateTime.utc(2026, 7, 6),
        allDay: true,
      );
      final s = start(camp);
      expect(
        (s.times.allDay, s.times.start, s.times.end),
        (true, DateTime.utc(2026, 12, 24), DateTime.utc(2026, 12, 27)),
      );
    });

    test('one that ended as it started lasts an hour, so it can be saved', () {
      final bare = CalendarEvent(title: '同工會', start: DateTime.utc(2026, 9, 4, 19), end: DateTime.utc(2026, 9, 4, 19));
      final s = start(bare);
      expect((s.times.start, s.times.end), (DateTime.utc(2026, 12, 24, 19), DateTime.utc(2026, 12, 24, 20)));
    });

    test('what was changed by hand stays', () {
      final mine = initial.moveStart(initial.startDay, (hour: 18, minute: 0));
      final s = start(
        _on('聖誕晚會', DateTime.utc(2025, 12, 24), groups: ['service:sunday']),
        times: mine,
        location: '副堂',
        description: '我寫的',
        edited: {...EventField.values},
      );
      expect((s.times, s.location, s.description), (mine, '副堂', '我寫的'));
      expect(s.groups, ['service:youth']);
    });

    test('an empty one takes the place of what another brought', () {
      final bare = CalendarEvent(title: '同工會', start: DateTime.utc(2026, 9, 4, 19), end: DateTime.utc(2026, 9, 4, 20));
      final s = start(bare, location: '大堂', description: '備茶點');
      expect((s.location, s.description), ('', ''));
    });

    test('a group that cannot be picked here leaves the one there was', () {
      final church = _on('福音茶會', DateTime.utc(2026, 3, 1));
      expect(start(church).groups, isEmpty);
      expect(start(church, groups: ['service:sunday'], choosable: {'service:youth'}).groups, ['service:youth']);
      // Added from a group's page.
      expect(start(church, choosable: null).groups, ['service:youth']);
    });
  });
}
