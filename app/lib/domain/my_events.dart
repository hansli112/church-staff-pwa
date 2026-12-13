import 'models.dart';

/// The events whose roster has [uid], by event id: for 跟我有關的. Whoever
/// is on a duty by a name still listed on it, or through one of
/// [smallGroups] (服事交給小組) the same ([Roster.dutiesOf]); a name taken
/// off the duty is not theirs, though their account is still bound to it.
Set<String> servedAt(Iterable<Roster> rosters, String uid, Set<String> smallGroups) => {
  for (final r in rosters)
    if (r.forEvent case final e? when uid.isNotEmpty && r.dutiesOf(uid: uid, smallGroups: smallGroups).isNotEmpty)
      e.eventId,
};

/// Whether [filters] show [e] for [me]: any one of them does (the union).
/// 跟我有關的: the church's events, my groups' (the services and 小組 I am
/// in or lead, the 事工 I lead), and those whose roster has me ([servedAt],
/// event ids). A service's takes in its 小組's events too: [smallGroupService]
/// has each 小組's key (`small:joy`) and the key of the service it is in.
bool calendarShows(
  Set<String> filters,
  CalendarEvent e,
  Member? me,
  Set<String> servedAt, {
  Map<String, String> smallGroupService = const {},
}) {
  final left = _leftOut(filters);
  // 全部 with some rows left out: every event but those of the rows left out
  // (the church's own, a 小組 in no service and a later 聚會 included). One of
  // several groups left in shows the event.
  if (filters.contains('all') && left.isNotEmpty) {
    bool out(String g) => left.contains(g) || left.contains(smallGroupService[g]);
    return e.groups.isEmpty || e.groups.any((g) => !out(g));
  }
  return filters.any((f) => _calendarFilterShows(f, e, me, servedAt, smallGroupService));
}

/// A row left out of 全部 is saved as `-<key>` beside `all`. An older App
/// reads only `all` from that (what it does not know it skips).
String leftOutFilter(String key) => '-$key';

Set<String> _leftOut(Set<String> filters) => {
  for (final f in filters)
    if (f.startsWith('-')) f.substring(1),
};

/// Whether row [key] shows ticked among [filters]: with 全部, unless it (or
/// its service, [parent]) is left out; 全部 itself only while none is, and
/// 跟我有關的 never then. Otherwise when it, or its [parent], is picked.
bool calendarFilterTicked(Set<String> filters, String key, {String? parent}) {
  if (filters.contains('all')) {
    final left = _leftOut(filters);
    return switch (key) {
      'all' => left.isEmpty,
      'mine' => false,
      _ => !left.contains(key) && !left.contains(parent),
    };
  }
  return filters.contains(key) || (parent != null && filters.contains(parent));
}

bool _calendarFilterShows(
  String filter,
  CalendarEvent e,
  Member? me,
  Set<String> servedAt,
  Map<String, String> smallGroupService,
) => switch (filter) {
  'all' => true,
  'mine' =>
    e.groups.isEmpty ||
        servedAt.contains(e.id) ||
        (me != null &&
            e.groups.any(
              (k) => switch (ChurchGroup.parse(k)) {
                final g? => me.isIn(g) || me.leadsGroup(g),
                null => false,
              },
            )),
  final group => e.groups.any((g) => g == group || smallGroupService[g] == group),
};

/// [picked] with [key] ticked or unticked. 全部 stands alone: ticking
/// another drops it, ticking it clears the rest. In 全部 every row shows
/// ticked, and a tap leaves that one out (saved beside `all`, see
/// [leftOutFilter]) with the rest as they were, as Google Calendar does; a
/// row left out and ticked again is taken off, and none left out is 全部.
/// A service ticked is its 小組 too ([smallGroupService], as in
/// [calendarShows]): ticking it ticks them, ticking all its 小組 is ticking
/// it, and unticking one of them leaves the others ticked, not it. All of
/// its 小組 ticked is still not the service: its own events are not shown
/// until it is ticked. Nothing ticked is [fallback]; with 全部, every row of
/// [everything] (the services and 事工 offered) left out is nothing ticked.
Set<String> toggleCalendarFilter(
  Set<String> picked,
  String key, {
  Map<String, String> smallGroupService = const {},
  String fallback = 'all',
  Set<String> everything = const {},
}) {
  if (key == 'all') return {'all'};
  List<String> smallOf(String service) => [
    for (final e in smallGroupService.entries)
      if (e.value == service) e.key,
  ];
  if (picked.contains('all')) {
    // 「跟我有關的」 shows unticked in 「全部」: a tap on it is the one filter.
    if (key == 'mine') return {'mine'};
    final left = _leftOut(picked);
    final parent = smallGroupService[key];
    if (left.contains(key)) {
      left.remove(key);
    } else if (parent != null && left.contains(parent)) {
      // A 小組 under a service left out: the service comes back, the other
      // 小組 stay out.
      left
        ..remove(parent)
        ..addAll(smallOf(parent).where((k) => k != key));
    } else {
      left
        ..removeAll(smallOf(key))
        ..add(key);
    }
    if (everything.isNotEmpty && left.containsAll(everything)) return {fallback};
    return {'all', for (final k in left) leftOutFilter(k)};
  }
  final next = {...picked};
  if (smallGroupService[key] case final service?) {
    if (next.remove(service)) {
      next
        ..addAll(smallOf(service))
        ..remove(key);
    } else if (!next.remove(key)) {
      next.add(key);
    }
  } else if (!next.remove(key)) {
    next
      ..removeAll(smallOf(key))
      ..add(key);
  }
  return next.isEmpty ? {fallback} : next;
}

/// Those of [saved] still among [offered], in the order of [offered]: what
/// was remembered, less the groups since gone. With `all`, the rows left out
/// of it that are still offered follow (see [leftOutFilter]); without it
/// they mean nothing.
List<String> offeredCalendarFilters(Set<String> saved, List<String> offered) => [
  for (final f in offered)
    if (saved.contains(f)) f,
  if (saved.contains('all'))
    for (final f in offered)
      if (saved.contains(leftOutFilter(f))) leftOutFilter(f),
];
