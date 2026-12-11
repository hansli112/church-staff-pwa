import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import '../domain/group_colors.dart';
import '../domain/models.dart';
import '../domain/my_events.dart';
import 'calendar.dart';
import 'providers.dart';

/// Which events the calendar shows (#84): any of `mine` (跟我有關的), `all`
/// or a service's or 事工's ([ChurchGroup.key]); the union of those ticked.
/// Remembered per church on this device; at first `all` for admins and 行政,
/// who look after the whole church, and `mine` for everyone else.
///
/// What was picked, as remembered. What is in effect is
/// [shownCalendarFilterProvider].
class CalendarFilter extends Notifier<Set<String>> {
  String? get _church => ref.read(currentChurchIdProvider);
  // The one picked, before it was several: still read, never written.
  String get _legacyKey => 'calendar_filter/$_church';
  String get _key => 'calendar_filters/$_church';

  @override
  Set<String> build() {
    ref.watch(currentChurchIdProvider);
    ref.watch(
      meProvider.select((m) => m.value?.inGroup(Group.calendarEditors)),
    );
    final prefs = ref.read(prefsProvider);
    final saved = prefs.getStringList(_key) ?? [?prefs.getString(_legacyKey)];
    return saved.isEmpty ? {first} : saved.toSet();
  }

  /// The one this member starts on.
  String get first => (ref.read(meProvider).value?.inGroup(Group.calendarEditors) ?? false) ? 'all' : 'mine';

  void set(Set<String> filters) {
    state = filters;
    ref.read(prefsProvider).setStringList(_key, filters.toList());
  }
}

final calendarFilterProvider = NotifierProvider<CalendarFilter, Set<String>>(
  CalendarFilter.new,
);

/// One of the filters to pick from.
class CalendarFilterOption {
  const CalendarFilterOption(
    this.key,
    this.name, {
    this.color,
    this.children = const [],
  });
  final String key;
  final String name;
  final int? color;

  /// The 小組 of a service, under it.
  final List<CalendarFilterOption> children;

  CalendarFilterOption named(String name) => CalendarFilterOption(key, name, color: color, children: children);
}

/// The filters to pick from, with their names: 跟我有關的, 全部, each
/// service's, with its 小組 under it, and each 事工's (service and 事工 with their colour).
/// 全教會 alone is not one: 跟我有關的 has the church's, and it read the same
/// as 全部. A 小組 in no service shows under none, but in 全部 and, for its
/// people, 跟我有關的. Null until the groups are read.
final calendarFilterOptionsProvider = Provider<List<CalendarFilterOption>?>((
  ref,
) {
  final groups = ref.watch(churchGroupsProvider);
  if (groups == null) return null;
  final colors = GroupColors(
    services: ref.watch(servicesProvider).value ?? const ServiceSettings(services: []),
    ministries: ref.watch(ministriesProvider).value ?? const MinistrySettings(),
    smallGroups: ref.watch(smallGroupsProvider).value ?? const [],
  );
  final all = groups.all;
  return [
    const CalendarFilterOption('mine', ''),
    const CalendarFilterOption('all', ''),
    for (final g in all)
      if (g.group is ServiceGroup)
        CalendarFilterOption(
          g.group.key,
          g.name,
          color: colors.colorOfGroup(g.group.key),
          children: [
            for (final s in all)
              if (s.group case SmallGroup(:final service) when service == (g.group as ServiceGroup).id)
                CalendarFilterOption(s.group.key, s.name),
          ],
        )
      else if (g.group is MinistryGroup)
        CalendarFilterOption(
          g.group.key,
          g.name,
          color: colors.colorOfGroup(g.group.key),
        ),
  ];
});

/// Each 小組's key and its service's, for those in one.
final calendarSmallGroupServiceProvider = Provider<Map<String, String>>((ref) {
  final groups = ref.watch(churchGroupsProvider);
  return {
    for (final g in groups?.all ?? const <NamedGroup>[])
      if (g.group case SmallGroup(:final service?)) g.group.key: ServiceGroup(service).key,
  };
});

/// The filters in effect: those picked that are still offered (a group
/// gone, or a 小組 or 全教會 picked before they left the menu are dropped),
/// in the menu's order; none left shows what this member starts on instead.
final shownCalendarFilterProvider = Provider<Set<String>>((ref) {
  final picked = ref.watch(calendarFilterProvider);
  final filters = ref.watch(calendarFilterOptionsProvider);
  if (filters == null) return picked;
  final offered = offeredCalendarFilters(picked, [
    for (final f in filters) ...[f.key, for (final c in f.children) c.key],
  ]);
  return offered.isEmpty ? {ref.read(calendarFilterProvider.notifier).first} : offered.toSet();
});

/// Every event's roster, read once: for 跟我有關的 in a month gone by,
/// which the rosters still to come do not cover.
final _eventRostersProvider = FutureProvider<List<Roster>>((ref) {
  ref.watch(churchDataProvider);
  return ref.churchData.eventRosters();
});

/// The events whose roster I am on, by event id: for 跟我有關的. With
/// [past], those gone by as well.
final _servedAtProvider = Provider.family<Set<String>, bool>((ref, past) {
  final uid = ref.watch(uidProvider);
  final mine = ref.watch(mySmallGroupsProvider);
  final rosters = [
    ...?ref.watch(savedRostersProvider).value,
    if (past) ...?ref.watch(_eventRostersProvider).value,
  ];
  return uid == null ? const {} : servedAt(rosters, uid, mine);
});

/// The events of [month] the filters in effect show, as 行事曆 lists them.
/// Loading, error and reloading are those of the month's read. 跟我有關的
/// in a month gone by also reads every event's roster.
///
/// Read with `ref.watch` as [watch]. A page of 行事曆 that is not on screen
/// is paused, and an in-between provider watched from it is woken in the
/// middle of a build (setState during build), so the page calls this itself
/// rather than going through [calendarShownEventsProvider].
AsyncValue<List<CalendarEvent>> calendarShownEvents(T Function<T>(ProviderListenable<T>) watch, DateTime month) {
  final events = watch(calendarEventsProvider(monthKey(month)));
  final today = watch(todayProvider);
  final me = watch(meProvider).value;
  final filter = watch(shownCalendarFilterProvider);
  final past = filter.contains('mine') && month.isBefore(DateTime(today.year, today.month));
  final served = watch(_servedAtProvider(past));
  final smallOf = watch(calendarSmallGroupServiceProvider);
  // Filter the value kept through a reload, so a refresh doesn't empty the page.
  final shown = [
    for (final e in events.value ?? const <CalendarEvent>[])
      if (calendarShows(filter, e, me, served, smallGroupService: smallOf)) e,
  ];
  // Data kept through a reload stays data; only a month never read is loading or an error.
  if (events.hasValue) return AsyncData(shown);
  return events.whenData((_) => shown);
}

/// [calendarShownEvents] for whoever is not a page of 行事曆.
final calendarShownEventsProvider = Provider.autoDispose.family<AsyncValue<List<CalendarEvent>>, DateTime>(
  (ref, month) => calendarShownEvents(ref.watch, month),
);

/// Whether an event is on 跟我有關的 as 首頁 has it: the events I serve at,
/// by the rosters ahead, worked out when those change, not on every build of
/// 首頁. Not [calendarShownEventsProvider]'s: watched by 首頁, the shared
/// family rebuilt during a church switch's build (church_url_test), so this
/// stays its own autoDispose provider.
final homeMineEventProvider = Provider.autoDispose<bool Function(CalendarEvent)>(
  (ref) {
    final me = ref.watch(meProvider).value;
    final uid = ref.watch(uidProvider);
    final served = uid == null
        ? const <String>{}
        : servedAt(
            ref.watch(savedRostersProvider).value ?? const <Roster>[],
            uid,
            ref.watch(mySmallGroupsProvider),
          );
    // No smallGroupService: it only matters to a group's own filter, not 跟我有關的.
    return (e) => calendarShows(const {'mine'}, e, me, served);
  },
);
