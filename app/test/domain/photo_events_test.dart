import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/event_times.dart';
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

  test('a time written with a full-width colon is read', () {
    final e = event({'title': '野餐', 'date': '2027-01-10', 'startTime': '9：30', 'endTime': '11：00'});
    expect((e.startTime, e.endTime, e.allDay), ((hour: 9, minute: 30), (hour: 11, minute: 0), false));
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

  group('the same event read more than once is one', () {
    const picnic = {'title': '野餐', 'date': '2027-01-10'};
    const morning = {...picnic, 'startTime': '09:30', 'endTime': '11:00', 'allDay': false};
    const evening = {...picnic, 'startTime': '19:30', 'allDay': false};

    List<ImportEvent> merged(List<Map<String, dynamic>> found) =>
        mergeRepeatedEvents([for (final j in found) event(j)]);
    List<(String, ClockTime?, ClockTime?)> read(List<Map<String, dynamic>> found) => [
      for (final e in merged(found)) (e.title, e.allDay ? null : e.startTime, e.allDay ? null : e.endTime),
    ];
    const nineThirty = (hour: 9, minute: 30), eleven = (hour: 11, minute: 0), halfSeven = (hour: 19, minute: 30);

    test('same title, day and times', () {
      expect(read([picnic, picnic, picnic]), [('野餐', null, null)]);
      expect(
        read([
          morning,
          {...morning, 'startTime': '9:30'},
        ]),
        [('野餐', nineThirty, eleven)],
      );
    });

    test('the one with a time wins over the all-day one, either way round', () {
      expect(read([picnic, morning]), [('野餐', nineThirty, eleven)]);
      expect(read([morning, picnic]), [('野餐', nineThirty, eleven)]);
    });

    test('the one with an end wins over the one without', () {
      expect(
        read([
          {...picnic, 'startTime': '09:30'},
          morning,
        ]),
        [('野餐', nineThirty, eleven)],
      );
    });

    test('two times in a day are two events, and an all-day one beside them adds none', () {
      expect(read([morning, evening, picnic]), [('野餐', nineThirty, eleven), ('野餐', halfSeven, null)]);
      expect(read([picnic, morning, evening]), [('野餐', nineThirty, eleven), ('野餐', halfSeven, null)]);
    });

    test('another title, day or last day is another event', () {
      expect(
        merged([
          picnic,
          {...picnic, 'title': '受洗'},
          {...picnic, 'date': '2027-01-17'},
          {...picnic, 'endDate': '2027-01-11'},
        ]),
        hasLength(4),
      );
    });

    test('with no day, two of a title may be two days: both stay', () {
      expect(
        merged([
          {'title': '野餐'},
          {'title': '野餐'},
        ]),
        hasLength(2),
      );
    });

    test('unsure as the reading that gave the time was', () {
      bool low(Map<String, dynamic> a, String sureA, Map<String, dynamic> b, String sureB) {
        final [e] = merged([
          {...a, 'confidence': sureA},
          {...b, 'confidence': sureB},
        ]);
        return e.low;
      }

      final noEnd = {...picnic, 'startTime': '09:30'};
      // The time from one side only: an all-day one, then one with no end.
      for (final (lacking, giving) in [(picnic, morning), (noEnd, morning)]) {
        expect(low(lacking, 'high', giving, 'low'), isTrue);
        expect(low(giving, 'low', lacking, 'high'), isTrue);
        expect(low(lacking, 'low', giving, 'high'), isFalse);
        expect(low(giving, 'high', lacking, 'low'), isFalse);
      }
      // Both read the same: one sure reading is enough.
      expect(low(morning, 'high', morning, 'low'), isFalse);
      expect(low(picnic, 'low', picnic, 'high'), isFalse);
    });

    test('another group is another event', () {
      expect(
        mergeRepeatedEvents([
          ImportEvent.fromJson(picnic, group: 'service:youth')!,
          ImportEvent.fromJson(picnic)!,
        ]),
        hasLength(2),
      );
    });

    test('notes that differ are all kept, and one confident reading ticks it', () {
      final [e] = merged([
        {...picnic, 'notes': '第一梯', 'confidence': 'low'},
        {...picnic, 'notes': '第二梯'},
        {...picnic, 'notes': '第一梯'},
      ]);
      expect((e.notes, e.low), ('第一梯\n第二梯', false));
    });
  });

  test('whose: the church if I may, else my service, else the first', () {
    expect(importEventGroup([null, 'service:youth'], serviceGroup: 'service:youth'), (key: null));
    expect(importEventGroup(['ministry:a', 'service:youth'], serviceGroup: 'service:youth'), (key: 'service:youth'));
    expect(importEventGroup(['ministry:a', 'small:b'], serviceGroup: 'service:youth'), (key: 'ministry:a'));
    expect(importEventGroup([], serviceGroup: 'service:youth'), isNull);
  });
}
