import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/copy_days.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/share_pages.dart';

// 分享服事表's 範圍, and how many days a picture takes (#320).

const sunday = Service(id: 'sunday', name: '主日崇拜', weekdays: [DateTime.sunday], duties: ['司會']);

Service meeting(List<int> weekdays) => Service(id: 'dawn', name: '晨禱', weekdays: weekdays, duties: const ['領會']);

/// Every day [service] meets on in the [months] months from [month].
List<Roster> daysOf(Service service, Day month, int months) =>
    pictureDays(service: service, saved: const [], today: month, month: month, months: months);

/// The months a range of [count] from January 2027 is of.
List<Day> from(Day month, int count) => [for (var i = 0; i < count; i++) Day(month.year, month.month + i, 1)];

/// [count] days in a row from [first].
List<Roster> inRow(Day first, int count) => [
  for (var i = 0; i < count; i++) Roster(type: 'dawn', day: first.addDays(i)),
];

/// Each page as its months and how many days it has: `1-3:13`.
List<String> shape(List<SharePage> pages) => [
  for (final p in pages) '${p.months.first.month}-${p.months.last.month}:${p.days.length}',
];

final january = Day(2027, 1, 1);

void main() {
  group('範圍', () {
    test('接下來 7 天 is only for a service that meets more than once a week', () {
      expect(rosterRanges(sunday), isNot(contains(RosterRange.week)));
      expect(rosterRanges(meeting(const [3, 5])), [
        RosterRange.next,
        RosterRange.week,
        RosterRange.month,
        RosterRange.threeMonths,
        RosterRange.sixMonths,
        RosterRange.picked,
      ]);
    });

    test('opens on the last one shared; from another month, that month in place of 下次 and 接下來 7 天', () {
      final today = Day(2026, 12, 28);
      RosterRange opening(RosterRange? last, Day month, {RosterRange first = RosterRange.month}) =>
          openingRange(last, first: first, month: month, today: today);
      final december = Day(2026, 12, 1);
      expect(opening(null, december), RosterRange.month);
      expect(opening(null, december, first: RosterRange.next), RosterRange.next);
      expect(opening(RosterRange.next, december), RosterRange.next);
      expect(opening(RosterRange.week, december), RosterRange.week);
      expect(opening(null, january, first: RosterRange.next), RosterRange.month);
      expect(opening(RosterRange.next, january), RosterRange.month);
      expect(opening(RosterRange.week, january), RosterRange.month);
      expect(opening(RosterRange.threeMonths, january), RosterRange.threeMonths);
      expect(opening(RosterRange.sixMonths, january), RosterRange.sixMonths);
      // The month's last meeting gone by: the next one's month is this one's too.
      expect(
        openingRange(
          RosterRange.next,
          first: RosterRange.month,
          month: january,
          today: today,
          next: Day(2027, 1, 3),
        ),
        RosterRange.next,
      );
    });

    test('its days: today and six more; months across the year’s end; those picked', () {
      final today = Day(2026, 12, 28);
      final dawn = meeting(const [1, 2, 3, 4, 5]);
      final days = copyDays(service: dawn, saved: const [], today: today, arranges: const Arranges.all());
      List<String> keys(RosterRange range, {Day? month, Set<Day> picked = const {}}) => [
        for (final d in daysInRange(range, days, today: today, month: month ?? today.firstOfMonth, picked: picked))
          d.day.key,
      ];
      expect(keys(RosterRange.next), ['2026-12-28']);
      expect(keys(RosterRange.week), ['2026-12-28', '2026-12-29', '2026-12-30', '2026-12-31', '2027-01-01']);
      expect(keys(RosterRange.month), ['2026-12-28', '2026-12-29', '2026-12-30', '2026-12-31']);
      final three = keys(RosterRange.threeMonths);
      expect((three.first, three.last), ('2026-12-28', '2027-02-26'));
      expect(keys(RosterRange.month, month: january).first, '2027-01-01');
      expect(keys(RosterRange.picked, picked: {Day(2027, 1, 4), Day(2026, 12, 30)}), ['2026-12-30', '2027-01-04']);
    });

    test('a picture’s days: gone by, only the ones arranged; still to come, all it meets on', () {
      final days = pictureDays(
        service: sunday,
        saved: [Roster(type: 'sunday', day: Day(2027, 1, 3))],
        today: Day(2027, 1, 20),
        month: january,
        months: 1,
      );
      expect([for (final d in days) d.day.day], [3, 24, 31]);
    });
  });

  test('one day is a list, two to five a day a column, six and more a day a row; months by themselves', () {
    PictureLayout of(int days) => pictureLayout(RosterRange.picked, days);
    expect(of(1), PictureLayout.list);
    expect([of(2), of(5)], everyElement(PictureLayout.dayColumns));
    expect([of(6), of(40)], everyElement(PictureLayout.dayRows));
    expect(pictureLayout(RosterRange.week, 7), PictureLayout.dayRows);
    expect(pictureLayout(RosterRange.next, 1), PictureLayout.list);
    expect(pictureLayout(RosterRange.month, 31), PictureLayout.dayColumns);
    expect(pictureLayout(RosterRange.month, 1), PictureLayout.dayColumns);
    expect(pictureLayout(RosterRange.threeMonths, 3), PictureLayout.dayRows);
  });

  group('on pictures', () {
    List<String> of(Service service, Day month, int months) =>
        shape(sharePages(daysOf(service, month, months), months: from(month, months)));

    test('a week’s one meeting: a season on one, half a year on two', () {
      expect(of(sunday, january, 3), ['1-3:13']);
      expect(of(sunday, january, 6), ['1-3:13', '4-6:13']);
    });

    test('across the year’s end', () {
      expect(of(sunday, Day(2026, 11, 1), 6), ['11-1:14', '2-4:12']);
    });

    test('twice a week: a season on one, half a year on two', () {
      expect(of(meeting(const [3, 7]), january, 3), ['1-3:26']);
      expect(of(meeting(const [3, 7]), january, 6), hasLength(2));
    });

    test('three times a week: a season takes two, whole months on each; half a year too many', () {
      expect(of(meeting(const [1, 3, 5]), january, 3), ['1-2:25', '3-3:14']);
      expect(of(meeting(const [1, 3, 5]), january, 6).length, greaterThan(maxPages));
    });

    test('every weekday: a season is too many', () {
      expect(of(meeting(const [1, 2, 3, 4, 5]), january, 3).length, greaterThan(maxPages));
    });

    test('14 and 30 days fit one; the 31st takes another, a month cut only in itself', () {
      expect(shape(sharePages(inRow(january, 14))), ['1-1:14']);
      expect(shape(sharePages(inRow(january, 30))), ['1-1:30']);
      expect(shape(sharePages(inRow(january, 31))), ['1-1:16', '1-1:15']);
      // 14 in January and 16 in February, then 17.
      expect(shape(sharePages(inRow(Day(2027, 1, 18), 30))), ['1-2:30']);
      expect(shape(sharePages(inRow(Day(2027, 1, 18), 31))), ['1-1:14', '2-2:17']);
    });

    test('no day is lost or twice', () {
      final days = inRow(january, 75);
      expect([for (final p in sharePages(days)) ...p.days], days);
    });

    test('a month asked for with no day is still said; a picture with none is not there', () {
      final onlyFebruary = [Roster(type: 'sunday', day: Day(2027, 2, 7))];
      expect(shape(sharePages(onlyFebruary, months: from(january, 3))), ['1-3:1']);
      expect(shape(sharePages(onlyFebruary, months: from(january, 6))), ['1-3:1']);
      expect(sharePages(const [], months: from(january, 6)), isEmpty);
    });

    test('more than three months of days picked, few as they are, take two', () {
      final picked = [for (var m = 1; m <= 4; m++) Roster(type: 'sunday', day: Day(2027, m, 7))];
      expect(shape(sharePages(picked)), ['1-3:3', '4-4:1']);
    });
  });

  test('files of the same name are numbered, the rest as they are', () {
    expect(uniqueFileNames(['a.png', 'b.png']), ['a.png', 'b.png']);
    expect(uniqueFileNames(['主日 v1.2.png', '主日 v1.2.png']), ['主日 v1.2 (1).png', '主日 v1.2 (2).png']);
  });
}
