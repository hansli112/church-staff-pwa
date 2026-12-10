import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/attendance_week.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/limits.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/move_meeting.dart';

void main() {
  const friday = Service(id: 'life', name: '生活團契', weekdays: [DateTime.friday], duties: ['領詩', '司琴']);
  final today = Day(2026, 12, 9);
  final day = Day(2027, 1, 22);
  final roster = Roster(
    type: 'life',
    day: day,
    duties: const [
      Duty(role: '領詩', people: ['王大明']),
      Duty(role: '司琴', people: ['陳美玲']),
    ],
    events: const [EventTag(name: '聖餐', color: 1)],
  );

  group('moveRefused', () {
    test('a day ahead it does not meet on may be moved to', () {
      expect(moveRefused(friday, roster, Day(2027, 1, 23), today: today, saved: const []), isNull);
    });

    test('today too', () {
      expect(moveRefused(friday, roster, today, today: today, saved: const []), isNull);
    });

    test('not a day gone by, nor the day itself', () {
      expect(moveRefused(friday, roster, Day(2026, 12, 8), today: today, saved: const []), MoveRefused.day);
      expect(moveRefused(friday, roster, day, today: today, saved: const []), MoveRefused.day);
    });

    test('not a day it meets anyway', () {
      expect(moveRefused(friday, roster, Day(2027, 1, 29), today: today, saved: const []), MoveRefused.taken);
    });

    test('not a day it has a roster for: one moved there already', () {
      final there = Roster(type: 'life', day: Day(2027, 1, 23), movedFrom: Day(2027, 1, 15));
      expect(moveRefused(friday, roster, Day(2027, 1, 23), today: today, saved: [there]), MoveRefused.taken);
    });

    test('another service\'s roster that day is no matter', () {
      final other = Roster(type: 'youth', day: Day(2027, 1, 23));
      expect(moveRefused(friday, roster, Day(2027, 1, 23), today: today, saved: [other]), isNull);
    });
  });

  test('movedMeeting: the day has no meeting and nobody on it, the new day everything', () {
    final moved = movedMeeting(roster, Day(2027, 1, 23));
    expect(moved.from.id, '2027-01-22_life');
    expect(moved.from.noService, isTrue);
    expect(moved.from.movedTo, Day(2027, 1, 23));
    expect(moved.from.offReason, isNull);
    expect(moved.from.duties.map((d) => d.role), ['領詩', '司琴']);
    expect(moved.from.duties.every((d) => d.people.isEmpty), isTrue);
    expect(moved.from.events, isEmpty);
    expect(moved.to.id, '2027-01-23_life');
    expect(moved.to.movedFrom, day);
    expect(moved.to.noService, isFalse);
    expect(moved.to.duties, roster.duties);
    expect(moved.to.events, roster.events);
  });

  test("the day's own duty order goes with the meeting, and comes back with it", () {
    final ordered = roster.copyWith(dutyOrder: const ['司琴', '領詩']);
    final moved = movedMeeting(ordered, Day(2027, 1, 23));
    expect(moved.to.dutyOrder, ['司琴', '領詩']);
    final changed = moved.to.copyWith(dutyOrder: const ['領詩', '司琴']);
    expect(movedBack(moved.from, changed).dutyOrder, ['領詩', '司琴']);
    expect(movedBack(moved.from, null).dutyOrder, ['司琴', '領詩'], reason: 'its own, with the new day gone');
  });

  group('movedBack', () {
    test('takes what the new day has now', () {
      final moved = movedMeeting(roster, Day(2027, 1, 23));
      final changed = moved.to.copyWith(
        duties: const [
          Duty(role: '領詩', people: ['林小華']),
          Duty(role: '司琴', people: ['陳美玲']),
        ],
      );
      final back = movedBack(moved.from, changed);
      expect(back.noService, isFalse);
      expect(back.movedTo, isNull);
      expect(back.duties, changed.duties);
      expect(back.events, roster.events);
      expect(back.id, roster.id);
    });

    test('with the new day gone, its duties empty', () {
      final moved = movedMeeting(roster, Day(2027, 1, 23));
      final back = movedBack(moved.from, null);
      expect(back.noService, isFalse);
      expect(back.movedTo, isNull);
      expect(back.duties.map((d) => d.role), ['領詩', '司琴']);
    });
  });

  group('a 小組 (moves)', () {
    // 平安小組, on Fridays; today Thursday 10/8.
    const peace = SmallGroupDetails(id: 'peace', name: '平安小組', service: 'sunday', weekday: DateTime.friday);
    final AttendanceGroup group = (
      group: peace.group,
      name: peace.name,
      meetsOn: (Day _, {MeetingTime? time}) => peace.meets,
    );
    final since = Day(2026, 10, 1);
    final today = Day(2026, 10, 8);
    final moved = AttendanceRecord(moves: {Day(2026, 10, 9): Day(2026, 10, 10)});

    test('its next meetings, not one moved already', () {
      expect(movableMeetings(group, since: since, record: const AttendanceRecord(), today: today, weeks: 2), [
        Day(2026, 10, 9),
        Day(2026, 10, 16),
      ]);
      expect(movableMeetings(group, since: since, record: moved, today: today, weeks: 2), [Day(2026, 10, 16)]);
    });

    test('not to a day gone by, one it meets on, or one moved to or from', () {
      MoveRefused? refused(Day from, Day to, [AttendanceRecord record = const AttendanceRecord()]) =>
          groupMoveRefused(group, since: since, record: record, from: from, to: to, today: today);
      expect(refused(Day(2026, 10, 9), Day(2026, 10, 7)), MoveRefused.day);
      expect(refused(Day(2026, 10, 9), Day(2026, 10, 9)), MoveRefused.day);
      expect(refused(Day(2026, 10, 9), Day(2026, 10, 16)), MoveRefused.taken);
      expect(refused(Day(2026, 10, 16), Day(2026, 10, 10), moved), MoveRefused.taken);
      expect(refused(Day(2026, 10, 16), Day(2026, 10, 9), moved), MoveRefused.taken);
      expect(refused(Day(2026, 10, 9), Day(2026, 10, 10)), isNull);
    });

    test('not to a day inside a pause, where it would never be asked', () {
      final paused = AttendanceRecord(
        pauses: [AttendancePause(from: Day(2026, 10, 10), until: Day(2026, 10, 12))],
      );
      MoveRefused? refused(Day to) =>
          groupMoveRefused(group, since: since, record: paused, from: Day(2026, 10, 9), to: to, today: today);
      expect(refused(Day(2026, 10, 10)), MoveRefused.paused);
      expect(refused(Day(2026, 10, 11)), MoveRefused.paused);
      expect(refused(Day(2026, 10, 12)), isNull);
    });

    test('a move added; ones gone by beyond the 人數 looked back on dropped, and past the limit', () {
      final old = {Day(2026, 6, 5): Day(2026, 6, 6), Day(2026, 10, 2): Day(2026, 10, 3)};
      expect(movesWith(old, Day(2026, 10, 9), Day(2026, 10, 10), today: today), {
        Day(2026, 10, 9): Day(2026, 10, 10),
        Day(2026, 10, 2): Day(2026, 10, 3),
      });
      final many = {for (var i = 0; i < 60; i++) Day(2026, 9, 1).addDays(i): Day(2026, 9, 1).addDays(i + 100)};
      final next = movesWith(many, Day(2026, 12, 1), Day(2026, 12, 2), today: today);
      expect(next.length, Limits.attendanceMoves);
      expect(next[Day(2026, 12, 1)], Day(2026, 12, 2));
      expect(next.containsKey(Day(2026, 9, 1)), isFalse, reason: 'the oldest go');
    });
  });
}
