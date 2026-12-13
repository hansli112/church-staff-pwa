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
}) => filters.any((f) => _calendarFilterShows(f, e, me, servedAt, smallGroupService));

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
/// another drops it, ticking it clears the rest.
/// A service ticked is its 小組 too ([smallGroupService], as in
/// [calendarShows]): ticking it ticks them, ticking all its 小組 is ticking
/// it, and unticking one of them leaves the others ticked, not it. All of
/// its 小組 ticked is still not the service: its own events are not shown
/// until it is ticked. Nothing ticked is [fallback].
Set<String> toggleCalendarFilter(
  Set<String> picked,
  String key, {
  Map<String, String> smallGroupService = const {},
  String fallback = 'all',
  Set<String> everything = const {},
}) {
  if (key == 'all') return {'all'};
  // 「跟我有關的」 shows unticked in 「全部」: a tap on it is the one filter.
  if (key == 'mine' && picked.contains('all')) return {'mine'};
  // 「全部」 shows every row ticked, so a tap there unticks that one and the
  // rest stay (as in Google Calendar and iPhone Calendar).
  final next = picked.contains('all') ? {...everything} : ({...picked}..remove('all'));
  List<String> smallOf(String service) => [
    for (final e in smallGroupService.entries)
      if (e.value == service) e.key,
  ];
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
  if (next.isEmpty) return {fallback};
  // Every row ticked again is 「全部」 again (a later 聚會 shows, and so do
  // the church's own events).
  if (everything.isNotEmpty && next.containsAll(everything)) return {'all'};
  return next;
}

/// Those of [saved] still among [offered], in the order of [offered]: what
/// was remembered, less the groups since gone.
List<String> offeredCalendarFilters(Set<String> saved, List<String> offered) => [
  for (final f in offered)
    if (saved.contains(f)) f,
];
