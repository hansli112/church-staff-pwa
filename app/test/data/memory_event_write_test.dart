import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/event_writes.dart';
import 'package:martha/domain/models.dart';

import '../support/seed.dart';

/// What the memory backend does with an event it is asked to save, as
/// functions/src/calendar.ts does (testdata/event_writes.json has the rows).
CalendarEvent _day(int n, {String? group}) => CalendarEvent(
  id: 's1_$n',
  title: '禱告會',
  start: DateTime(2026, 10, n, 19),
  end: DateTime(2026, 10, n, 20),
  recurringEventId: 's1',
  group: group,
);

/// 負責人 of 敬拜團 and 青年.
const _both = Member(uid: 'both', name: '雙負責人', identities: [MinistryLead('worship'), MinistryLead('youth')]);

MemoryBackend _church(Member as, {String? seriesGroup = 'ministry:worship'}) {
  final b = seededChurch(as: as, extra: const [office, _both]);
  b.ministries['grace'] = const MinistrySettings(
    ministries: [
      Ministry(id: 'worship', name: '敬拜團'),
      Ministry(id: 'youth', name: '青年'),
      Ministry(id: 'prayer', name: '禱告'),
    ],
    ids: ['worship', 'youth', 'prayer'],
  );
  b.connectCalendar('grace', calendarName: '教會行事曆');
  b.calendarEvents['grace'] = [
    for (final n in [7, 14, 21]) _day(n, group: seriesGroup),
  ];
  return b;
}

Map<int, String?> _groups(MemoryBackend b) => {
  for (final e in b.calendarEvents['grace']!) int.parse(e.id!.substring(3)): e.group,
};

void main() {
  test('a day given to another group stays that day alone; all its days take the series along, for 行政', () async {
    final b = _church(office);
    final writes = b.church('grace').calendarWrites;
    await writes.save(_day(14, group: 'ministry:youth'));
    expect(_groups(b), {7: 'ministry:worship', 14: 'ministry:youth', 21: 'ministry:worship'});
    await writes.save(_day(14, group: 'ministry:prayer'), scope: RecurScope.thisDay);
    expect(_groups(b)[21], 'ministry:worship');
    // 10/21 for all its days: 10/14, changed on its own, keeps what it has.
    await writes.save(_day(21, group: 'ministry:youth'), scope: RecurScope.all);
    expect(_groups(b), {7: 'ministry:youth', 14: 'ministry:prayer', 21: 'ministry:youth'});
  });

  test('a day changed on its own keeps its own group when the series goes', () async {
    final b = _church(office);
    b.calendarEvents['grace']![2] = _day(21, group: 'ministry:prayer');
    b.calendarEvents['grace']!.add(_day(28, group: 'ministry:worship'));
    await b.church('grace').calendarWrites.save(_day(14, group: 'ministry:youth'), scope: RecurScope.all);
    expect(_groups(b), {7: 'ministry:youth', 14: 'ministry:youth', 21: 'ministry:prayer', 28: 'ministry:youth'});
  });

  test('this day and the following: the days before it are left as they were', () async {
    final b = _church(office);
    b.calendarEvents['grace']!.add(_day(28, group: 'ministry:worship'));
    await b.church('grace').calendarWrites.save(_day(21, group: 'ministry:youth'), scope: RecurScope.following);
    expect(_groups(b), {7: 'ministry:worship', 14: 'ministry:worship', 21: 'ministry:youth', 28: 'ministry:youth'});
  });

  test('all the days renamed and moved to another time follow, a day changed on its own keeps its own', () async {
    final b = _church(office);
    b.calendarEvents['grace']![2] = CalendarEvent(
      id: 's1_21',
      title: '禱告會',
      start: DateTime(2026, 10, 21, 15),
      end: DateTime(2026, 10, 21, 16),
      recurringEventId: 's1',
      group: 'ministry:worship',
    );
    await b
        .church('grace')
        .calendarWrites
        .save(
          CalendarEvent(
            id: 's1_14',
            title: '晨禱',
            start: DateTime(2026, 10, 14, 20),
            end: DateTime(2026, 10, 14, 21, 30),
            recurringEventId: 's1',
            group: 'ministry:worship',
          ),
          scope: RecurScope.all,
        );
    final days = {for (final e in b.calendarEvents['grace']!) e.id!: e};
    expect(days['s1_7']!.title, '晨禱');
    expect(days['s1_7']!.start, DateTime.utc(2026, 10, 7, 20));
    expect(days['s1_7']!.end, DateTime.utc(2026, 10, 7, 21, 30));
    expect(days['s1_21']!.title, '晨禱', reason: 'its name was the series\'');
    expect(days['s1_21']!.start, DateTime.utc(2026, 10, 21, 15), reason: 'its time was its own');
  });

  test("a 負責人 asking for all the days of a series that is another group's gets only the day", () async {
    final b = _church(_both, seriesGroup: 'ministry:prayer');
    b.calendarEvents['grace']![1] = _day(14, group: 'ministry:worship');
    await b.church('grace').calendarWrites.save(_day(14, group: 'ministry:youth'), scope: RecurScope.all);
    expect(_groups(b), {7: 'ministry:prayer', 14: 'ministry:youth', 21: 'ministry:prayer'});
  });

  test('a 負責人 giving all the days of their series to another group of theirs takes it along', () async {
    final b = _church(_both);
    await b.church('grace').calendarWrites.save(_day(14, group: 'ministry:youth'), scope: RecurScope.all);
    expect(_groups(b), {7: 'ministry:youth', 14: 'ministry:youth', 21: 'ministry:youth'});
  });

  test('deleting: the day alone, or all its days, or it and the days after, with the rosters', () async {
    final b = _church(office);
    b.calendarEvents['grace']!.add(_day(28, group: 'ministry:worship'));
    final writes = b.church('grace').calendarWrites;
    await writes.delete(_day(7));
    expect(_groups(b).keys, [14, 21, 28]);
    await writes.delete(_day(21), scope: RecurScope.following);
    expect(_groups(b).keys, [14]);
    await writes.delete(_day(14), scope: RecurScope.all);
    expect(_groups(b), isEmpty);
  });

  test('a 負責人 deleting all the days of a series that is not theirs deletes the day only', () async {
    final b = _church(_both, seriesGroup: 'ministry:prayer');
    b.calendarEvents['grace']![1] = _day(14, group: 'ministry:worship');
    await b.church('grace').calendarWrites.delete(_day(14, group: 'ministry:worship'), scope: RecurScope.all);
    expect(_groups(b).keys, [7, 21]);
  });

  test('a title is trimmed, and one of nothing but spaces is refused', () async {
    final b = _church(office);
    final saved = await b
        .church('grace')
        .calendarWrites
        .save(
          CalendarEvent(title: '  聖誕晚會 ', start: DateTime(2026, 12, 24, 19), end: DateTime(2026, 12, 24, 20)),
        );
    expect(saved.title, '聖誕晚會');
    await expectLater(
      b
          .church('grace')
          .calendarWrites
          .save(
            CalendarEvent(title: '   ', start: DateTime(2026, 12, 24, 19), end: DateTime(2026, 12, 24, 20)),
          ),
      throwsA(isA<CloudException>().having((e) => e.code, 'code', CloudErrorCode.unknown)),
    );
  });
}
