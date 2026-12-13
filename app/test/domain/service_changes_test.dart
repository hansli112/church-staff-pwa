import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/service_changes.dart';

const _sunday = Service(
  id: 'sunday',
  name: '主日崇拜',
  weekdays: [DateTime.sunday],
  duties: ['司會', '司琴', '招待'],
  events: [
    EventTag(name: '聖餐', color: 0),
    EventTag(name: '浸禮', color: 4),
  ],
  manyDuties: ['招待'],
);

void main() {
  group('changesTo', () {
    test("a duty's changes are the duties' and 多人服事's (serviceDutyEditing)", () {
      expect(_sunday.changesTo(_sunday), isEmpty);
      expect(_sunday.changesTo(_sunday.withDuty('攝影')), {'duties'});
      expect(_sunday.changesTo(_sunday.withoutDuty('招待')), {'duties', 'manyDuties'});
      expect(_sunday.changesTo(_sunday.withDutyRenamed('司會', '主持')), {'duties'});
      expect(_sunday.changesTo(_sunday.withMany('司會', true, now: const ['招待'])), {'manyDuties'});
    });

    test('anything else is named as settings/services keys it', () {
      expect(_sunday.changesTo(_sunday.copyWith(name: '主日聚會')), {'name'});
      expect(_sunday.changesTo(_sunday.copyWith(events: const [])), {'events'});
      expect(_sunday.changesTo(_sunday.copyWith(weekdays: [DateTime.saturday])), {'weekday'});
      expect(
        _sunday.changesTo(_sunday.copyWith(weekdays: [DateTime.saturday, DateTime.sunday])),
        {'weekday', 'weekdays'},
      );
      expect(
        _sunday.changesTo(_sunday.meetingOn(const [DateTime.sunday], monthWeeks: const [1])),
        {'monthWeeks'},
      );
      expect(
        _sunday.changesTo(
          _sunday.meetingOn(const [DateTime.sunday], every: 2, startsOn: Day(2026, 11, 29)),
        ),
        {'every', 'startsOn'},
      );
    });
  });

  group('duties', () {
    test('one added goes last; one it has already leaves it as it is', () {
      expect(_sunday.withDuty('音控').duties, ['司會', '司琴', '招待', '音控']);
      expect(_sunday.withDuty('司琴'), _sunday);
    });

    test('one taken off goes from 多人服事 too', () {
      final next = _sunday.withoutDuty('招待');
      expect(next.duties, ['司會', '司琴']);
      expect(next.manyDuties, isEmpty);
      expect(validServiceShape(next), isTrue);
    });

    test('one renamed keeps its place and its 多人服事', () {
      final next = _sunday.withDutyRenamed('招待', '接待');
      expect(next.duties, ['司會', '司琴', '接待']);
      expect(next.manyDuties, ['接待']);
      expect(validDutyRename(before: _sunday.duties, after: next.duties, from: '招待', to: '接待'), isTrue);
    });

    test('多人服事 set for one duty, the others as they stood, in the duties\' order', () {
      expect(_sunday.withMany('司會', true, now: const ['招待']).manyDuties, ['司會', '招待']);
      expect(_sunday.withMany('招待', false, now: const ['招待']).manyDuties, isEmpty);
    });
  });

  group('特別活動', () {
    test('one added goes last in the next color; one so named already leaves it', () {
      expect(_sunday.withEvent('愛宴').events.last, const EventTag(name: '愛宴', color: 2));
      expect(_sunday.withEvent('聖餐'), _sunday);
    });

    test('the colors go round after the tenth', () {
      var s = _sunday.copyWith(events: const []);
      for (final name in ['一', '二', '三', '四', '五', '六', '七']) {
        s = s.withEvent(name);
      }
      expect(s.events.last.color, 6, reason: 'the seventh takes the first new color');
      for (final name in ['八', '九', '十', '十一']) {
        s = s.withEvent(name);
      }
      expect(s.events.last.color, 0);
      expect(validServiceShape(s), isTrue);
    });

    test('one renamed keeps its color and place; one recolored keeps its name', () {
      expect(_sunday.withEventRenamed('聖餐', '主餐').events.first, const EventTag(name: '主餐', color: 0));
      expect(_sunday.withEventColor('浸禮', 1).events.last, const EventTag(name: '浸禮', color: 1));
    });

    test('one taken off', () {
      expect(_sunday.withoutEvent('聖餐').events, const [EventTag(name: '浸禮', color: 4)]);
    });
  });

  group('still on its rosters ahead', () {
    final today = Day(2026, 10, 18);
    Roster on(Day day, {String type = 'sunday', List<String> duties = const [], List<String> events = const []}) =>
        Roster(
          type: type,
          day: day,
          duties: [for (final d in duties) Duty(role: d)],
          events: [for (final e in events) EventTag(name: e, color: 0)],
        );

    test("the duties and 特別活動 it no longer has, each once, by name; today's and before stay as they were", () {
      final rosters = [
        on(Day(2026, 10, 25), duties: ['司會', '音控', '接待'], events: ['聖餐', '感恩']),
        on(Day(2026, 11, 1), duties: ['音控'], events: ['感恩']),
        on(today, duties: ['舊項目'], events: ['舊活動']),
        on(Day(2026, 10, 11), duties: ['更舊']),
        on(Day(2026, 10, 25), type: 'youth', duties: ['燈光'], events: ['敬拜之夜']),
      ];
      final stale = staleOnRosters(_sunday, rosters, today);
      expect(stale.duties, ['接待', '音控']);
      expect(stale.events, ['感恩']);
    });

    test('nothing when its rosters ahead are in line', () {
      final stale = staleOnRosters(_sunday, [
        on(Day(2026, 10, 25), duties: ['司會', '招待'], events: ['浸禮']),
      ], today);
      expect(stale.duties, isEmpty);
      expect(stale.events, isEmpty);
    });
  });
}
