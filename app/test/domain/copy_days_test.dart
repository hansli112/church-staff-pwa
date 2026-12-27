import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/copy_days.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';

const sunday = Service(id: 'sunday', name: '主日崇拜', weekdays: [DateTime.sunday], duties: ['司會', '司琴']);

/// A Thursday.
final today = Day(2026, 10, 1);

Roster day(
  int month,
  int date, {
  List<Duty> duties = const [Duty(role: '司會')],
  bool noService = false,
  Day? movedTo,
}) => Roster(type: 'sunday', day: Day(2026, month, date), duties: duties, noService: noService, movedTo: movedTo);

List<String> keys(Iterable<Roster> days) => [for (final d in days) '${d.day.month}/${d.day.day}'];

List<Roster> daysFor(List<Roster> saved, {Arranges arranges = const Arranges.all()}) =>
    copyDays(service: sunday, saved: saved, today: today, arranges: arranges);

void main() {
  test('from today on: saved days and the ones it meets on, no day gone by', () {
    final days = daysFor([day(9, 27), day(10, 4), day(10, 1)]);
    expect(keys(days).take(3), ['10/1', '10/4', '10/11']);
    expect(days.last.day.isAfter(Day(2026, 12, 20)), isTrue, reason: 'about a season ahead');
  });

  test('a day saved far ahead is there too, not another service’s', () {
    final days = daysFor([
      Roster(
        type: 'youth',
        day: Day(2026, 10, 3),
        duties: const [Duty(role: '司會')],
      ),
      Roster(
        type: 'sunday',
        day: Day(2027, 6, 5),
        duties: const [Duty(role: '司會')],
      ),
    ]);
    expect(days.last.day, Day(2027, 6, 5));
    expect(days[days.length - 2].day, Day(2027, 1, 31), reason: 'no empty drafts up to it');
    expect(days.where((d) => d.type != 'sunday'), isEmpty);
  });

  test('arranging some duties: a day with none of them is left out, one with no meeting kept', () {
    final days = daysFor(
      [
        day(10, 4, duties: const [Duty(role: '司會')]),
        day(10, 11, noService: true),
        day(10, 18, duties: const [Duty(role: '司琴')]),
      ],
      arranges: const Arranges.only({'司琴'}),
    );
    expect(keys(days).take(3), ['10/11', '10/18', '10/25']);
  });

  test('這個月 is today to the month’s end', () {
    final days = daysFor([day(10, 1), day(10, 31), day(11, 1)]);
    expect(keys(thisMonthDays(days, today)), ['10/1', '10/4', '10/11', '10/18', '10/25', '10/31']);
    expect(thisMonthDays(days, Day(2026, 9, 30)), isEmpty);
  });

  test('下次 is the first of them, past a day whose meeting was moved', () {
    expect(nextCopyDay(daysFor([day(10, 1)]))!.day, today);
    final moved = daysFor([day(10, 4, noService: true, movedTo: Day(2026, 10, 9)), day(10, 9)]);
    expect(nextCopyDay(moved)!.day, Day(2026, 10, 9));
    expect(nextCopyDay(daysFor([day(10, 4, noService: true)]))!.day, Day(2026, 10, 4), reason: '停聚 is said');
    expect(nextCopyDay(const []), isNull);
  });
}
