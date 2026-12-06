import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/photo_events.dart';

ImportEvent event(Map<String, dynamic> json) => ImportEvent.fromJson(json)!;

CalendarEvent existing(String title, Day day) =>
    CalendarEvent(title: title, start: day.midnight, end: day.addDays(1).midnight, allDay: true);

void main() {
  test('what is not an event with a title is left out', () {
    expect(ImportEvent.fromJson('x'), isNull);
    expect(ImportEvent.fromJson({'title': '  '}), isNull);
    expect(ImportEvent.fromJson({'date': '2026-10-04'}), isNull);
  });

  test('a date only is an all-day event; a time makes it timed unless the photo says all day', () {
    expect(event({'title': '受洗', 'date': '2026-10-18'}).allDay, isTrue);
    expect(event({'title': '詩班', 'date': '2026-10-18', 'startTime': '19:30', 'allDay': false}).allDay, isFalse);
    expect(event({'title': '退修會', 'date': '2026-10-18', 'startTime': '09:00', 'allDay': true}).allDay, isTrue);
  });

  test('all day: the calendar ends the day after the last one', () {
    final c = event({'title': '退修會', 'date': '2026-10-18', 'endDate': '2026-10-19', 'allDay': true}).toCalendar()!;
    expect(c.allDay, isTrue);
    expect(c.day, Day(2026, 10, 18));
    expect(c.lastDay, Day(2026, 10, 19));
  });

  test('timed with no end is an hour long; an end not after the start counts the same', () {
    final noEnd = event({'title': 'a', 'date': '2026-10-18', 'startTime': '19:30', 'allDay': false}).toCalendar()!;
    expect(noEnd.end, DateTime.utc(2026, 10, 18, 20, 30));
    final early = event({
      'title': 'a',
      'date': '2026-10-18',
      'startTime': '19:30',
      'endTime': '19:00',
      'allDay': false,
    }).toCalendar()!;
    expect(early.end, DateTime.utc(2026, 10, 18, 20, 30));
    final both = event({
      'title': 'a',
      'date': '2026-10-18',
      'startTime': '19:30',
      'endTime': '21:00',
      'allDay': false,
    }).toCalendar()!;
    expect((both.start, both.end), (DateTime.utc(2026, 10, 18, 19, 30), DateTime.utc(2026, 10, 18, 21)));
  });

  test('a bad time or an end day before the first is ignored', () {
    final e = event({'title': 'a', 'date': '2026-10-18', 'endDate': '2026-10-01', 'startTime': '25:00'});
    expect(e.lastDay, isNull);
    expect(e.startTime, isNull);
    expect(e.allDay, isTrue);
  });

  test('no date: nothing to put on the calendar, and not ticked', () {
    final e = event({'title': '野餐'});
    expect(e.hasDate, isFalse);
    expect(e.toCalendar(), isNull);
    expect(e.checkedAtFirst(duplicate: false), isFalse);
  });

  test('ticked at first unless low confidence, undated, or already on the calendar', () {
    expect(event({'title': 'a', 'date': '2026-10-18', 'confidence': 'high'}).checkedAtFirst(duplicate: false), isTrue);
    expect(event({'title': 'a', 'date': '2026-10-18', 'confidence': 'low'}).checkedAtFirst(duplicate: false), isFalse);
    expect(event({'title': 'a', 'date': '2026-10-18'}).checkedAtFirst(duplicate: true), isFalse);
  });

  test('already on the calendar: same day, same title with the spaces at the ends trimmed', () {
    final e = event({'title': ' 受洗 ', 'date': '2026-10-18'});
    expect(e.onCalendar([existing('受洗 ', Day(2026, 10, 18))]), isTrue);
    expect(e.onCalendar([existing('受洗', Day(2026, 10, 19))]), isFalse);
    expect(e.onCalendar([existing('受洗禮', Day(2026, 10, 18))]), isFalse);
  });

  test('whose: the church if I may, else my service, else the first', () {
    expect(importEventGroup([null, 'service:youth'], serviceGroup: 'service:youth'), (key: null));
    expect(importEventGroup(['ministry:a', 'service:youth'], serviceGroup: 'service:youth'), (key: 'service:youth'));
    expect(importEventGroup(['ministry:a', 'small:b'], serviceGroup: 'service:youth'), (key: 'ministry:a'));
    expect(importEventGroup([], serviceGroup: 'service:youth'), isNull);
  });
}
