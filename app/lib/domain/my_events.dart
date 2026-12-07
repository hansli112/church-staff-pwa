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
    e.group == null ||
        servedAt.contains(e.id) ||
        (me != null &&
            switch (ChurchGroup.parse(e.group!)) {
              final g? => me.isIn(g) || me.leadsGroup(g),
              null => false,
            }),
  final group => e.group == group || (e.group != null && smallGroupService[e.group] == group),
};

/// [picked] with [key] ticked or unticked. 全部 stands alone: ticking
/// another drops it, ticking it clears the rest, and nothing ticked is it.
/// A service ticked is its 小組 too ([smallGroupService], as in
/// [calendarShows]): ticking it ticks them, ticking all its 小組 is ticking
/// it, and unticking one of them leaves the others ticked, not it.
Set<String> toggleCalendarFilter(Set<String> picked, String key, {Map<String, String> smallGroupService = const {}}) {
  if (key == 'all') return {'all'};
  final next = {...picked}..remove('all');
  List<String> smallOf(String service) => [
    for (final e in smallGroupService.entries)
      if (e.value == service) e.key,
  ];
  if (smallGroupService[key] case final service?) {
    final siblings = smallOf(service);
    if (next.remove(service)) {
      next
        ..addAll(siblings)
        ..remove(key);
    } else if (!next.remove(key)) {
      next.add(key);
      if (siblings.every(next.contains)) {
        next
          ..removeAll(siblings)
          ..add(service);
      }
    }
  } else if (!next.remove(key)) {
    next
      ..removeAll(smallOf(key))
      ..add(key);
  }
  return next.isEmpty ? {'all'} : next;
}

/// Those of [saved] still among [offered], in the order of [offered]: what
/// was remembered, less the groups since gone.
List<String> offeredCalendarFilters(Set<String> saved, List<String> offered) => [
  for (final f in offered)
    if (saved.contains(f)) f,
];
