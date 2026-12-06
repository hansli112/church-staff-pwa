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

/// Whether [filter] shows [e] for [me]. 跟我有關的: the church's events, my
/// groups' (the services and 小組 I am in or lead, the 事工 I lead), and
/// those whose roster has me ([servedAt], event ids).
bool calendarShows(String filter, CalendarEvent e, Member? me, Set<String> servedAt) => switch (filter) {
  'all' => true,
  'mine' =>
    e.group == null ||
        servedAt.contains(e.id) ||
        (me != null &&
            switch (ChurchGroup.parse(e.group!)) {
              final g? => me.isIn(g) || me.leadsGroup(g),
              null => false,
            }),
  final group => e.group == group,
};
