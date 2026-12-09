import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/event_roster.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/state/calendar.dart';
import 'package:martha/state/calendar_filter.dart';
import 'package:martha/state/providers.dart';

import '../support/harness.dart';
import '../support/seed.dart';

const worship = Ministry(id: 'worship', name: '敬拜團');

CalendarEvent event(String id, DateTime start, {String? group}) =>
    CalendarEvent(id: id, title: id, start: start, end: start.add(const Duration(hours: 2)), group: group);

/// 陳志豪 (hao) in 恩典堂, with two small groups in two services, and events
/// in September and October.
MemoryBackend church({Member as = staffHao}) {
  final b = seededChurch(as: as);
  b.ministries['grace'] = const MinistrySettings(ministries: [worship], ids: ['worship']);
  b.smallGroups['grace'] = {
    'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday'),
    'peace': const SmallGroupDetails(id: 'peace', name: '平安小組', service: 'youth'),
  };
  b.connectCalendar('grace', calendarName: '教會行事曆');
  final retreat = event('retreat', DateTime(2026, 9, 19, 9), group: 'service:youth');
  b.calendarEvents['grace'] = [
    event('church', DateTime(2026, 10, 10, 19)),
    event('youth-camp', DateTime(2026, 10, 17, 19), group: 'service:youth'),
    event('joy-bbq', DateTime(2026, 10, 24, 17), group: 'small:joy'),
    event('peace-bbq', DateTime(2026, 10, 25, 17), group: 'small:peace'),
    retreat,
    event('sept-youth', DateTime(2026, 9, 26, 9), group: 'service:youth'),
  ];
  b.rosters['grace']![Roster.idForEvent('retreat')] = eventRoster(
    retreat,
    duties: const [
      Duty(role: '司琴', people: ['陳志豪'], uids: {'陳志豪': 'hao'}),
    ],
  ).copyWith(saved: true);
  return b;
}

Future<ProviderContainer> open(MemoryBackend b, {Map<String, Object> prefs = const {}}) async {
  final container = ProviderContainer(
    overrides: await testOverrides(b, savedPrefs: prefs),
    retry: (_, _) => null,
  );
  addTearDown(container.dispose);
  container.listen(appStageProvider, (_, _) {});
  container.listen(meProvider, (_, _) {});
  container.listen(calendarSettingsProvider, (_, _) {});
  container.listen(churchGroupsProvider, (_, _) {});
  container.listen(ministriesProvider, (_, _) {});
  await pumpEventQueue();
  await pumpEventQueue();
  return container;
}

/// The ids 行事曆 lists for [month] once read.
Future<Set<String>> shown(ProviderContainer c, DateTime month) async {
  c.listen(calendarShownEventsProvider(month), (_, _) {});
  await pumpEventQueue();
  await pumpEventQueue();
  return {for (final e in c.read(calendarShownEventsProvider(month)).value ?? const <CalendarEvent>[]) e.id!};
}

void main() {
  test('跟我有關的 is where a member starts, and 全部 for those who look after the church', () async {
    final c = await open(church());
    expect(c.read(shownCalendarFilterProvider), {'mine'});
    final a = await open(church(as: pastor));
    expect(a.read(shownCalendarFilterProvider), {'all'});
  });

  test("跟我有關的 shows the church's events, and in a month gone by the events I served at", () async {
    final c = await open(church());
    expect(await shown(c, DateTime(2026, 10)), {'church'});
    expect(await shown(c, DateTime(2026, 9)), {'retreat'}, reason: "青年崇拜's, but he played 司琴");
  });

  test('全部 shows every event', () async {
    final c = await open(church());
    c.read(calendarFilterProvider.notifier).set({'all'});
    expect(await shown(c, DateTime(2026, 10)), {'church', 'youth-camp', 'joy-bbq', 'peace-bbq'});
  });

  test("a service's filter shows its 小組's events, and only its own", () async {
    final c = await open(church());
    c.read(calendarFilterProvider.notifier).set({'service:sunday'});
    expect(await shown(c, DateTime(2026, 10)), {'joy-bbq'});
    c.read(calendarFilterProvider.notifier).set({'service:youth'});
    expect(await shown(c, DateTime(2026, 10)), {'youth-camp', 'peace-bbq'});
  });

  test('a filter whose group is gone is dropped, and none left is where the member starts', () async {
    final c = await open(church());
    c.read(calendarFilterProvider.notifier).set({'service:youth', 'service:gone', 'small:joy', 'ministry:gone'});
    expect(c.read(shownCalendarFilterProvider), {'service:youth', 'small:joy'});
    c.read(calendarFilterProvider.notifier).set({'service:gone'});
    expect(c.read(shownCalendarFilterProvider), {'mine'});
    expect(c.read(calendarFilterProvider), {'service:gone'}, reason: 'what was picked is kept');
  });

  test('the options are mine, all, each service with its 小組, and each 事工', () async {
    final c = await open(church());
    final options = c.read(calendarFilterOptionsProvider)!;
    expect([for (final o in options) o.key], ['mine', 'all', 'service:sunday', 'service:youth', 'ministry:worship']);
    expect([for (final o in options[2].children) o.key], ['small:joy']);
    expect([for (final o in options[3].children) o.key], ['small:peace']);
    expect(c.read(calendarSmallGroupServiceProvider), {'small:joy': 'service:sunday', 'small:peace': 'service:youth'});
  });

  test('what is picked is remembered per church, and the single filter saved before is still read', () async {
    final c = await open(church());
    c.read(calendarFilterProvider.notifier).set({'service:youth', 'all'});
    final saved = await phonePrefs();
    expect(saved['calendar_filters/grace'], unorderedEquals(['service:youth', 'all']));
    expect(saved.containsKey('calendar_filter/grace'), isFalse, reason: 'the old key is never written');

    final again = await open(church(), prefs: saved);
    expect(again.read(calendarFilterProvider), {'service:youth', 'all'});

    final legacy = await open(church(), prefs: {'calendar_filter/grace': 'service:youth'});
    expect(legacy.read(calendarFilterProvider), {'service:youth'});

    final both = await open(
      church(),
      prefs: {
        'calendar_filter/grace': 'service:youth',
        'calendar_filters/grace': ['mine'],
      },
    );
    expect(both.read(calendarFilterProvider), {'mine'}, reason: 'the new key wins');
  });

  test("首頁's 跟我有關的 is the church's events and those I serve at, whatever filter 行事曆 has", () async {
    final b = church();
    final c = await open(b);
    c.read(calendarFilterProvider.notifier).set({'all'});
    final isMine = c.listen(homeMineEventProvider, (_, _) {});
    await pumpEventQueue();
    final events = b.calendarEvents['grace']!;
    expect(
      [
        for (final e in events)
          if (isMine.read()(e)) e.id,
      ],
      ['church'],
    );
  });

  test("a month read again keeps what it showed until the new read is in, so 行事曆 doesn't empty meanwhile", () async {
    final b = church();
    final c = await open(b);
    final month = DateTime(2026, 10);
    expect(await shown(c, month), {'church'});
    final held = Completer<void>();
    b.calendarEventsHeld = held;
    c.invalidate(calendarEventsProvider(monthKey(month)));
    // Read at once: the month is loading again, its events not yet back.
    await pumpEventQueue();
    final reading = c.read(calendarShownEventsProvider(month));
    expect(reading.value?.map((e) => e.id), ['church']);
    held.complete();
    await pumpEventQueue();
    expect(await shown(c, month), {'church'});
  });

  test('a month whose read again fails keeps what it showed, to retry from', () async {
    final b = church();
    final c = await open(b);
    final month = DateTime(2026, 10);
    expect(await shown(c, month), {'church'});
    final held = Completer<void>();
    b.calendarEventsHeld = held;
    c.invalidate(calendarEventsProvider(monthKey(month)));
    await pumpEventQueue();
    held.completeError(Exception('offline'));
    await pumpEventQueue();
    final reading = c.read(calendarShownEventsProvider(month));
    expect(reading.value?.map((e) => e.id), ['church']);
  });
}
