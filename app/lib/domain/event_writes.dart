import 'models.dart';

/// An event the app saves, read as the backend reads it (functions/src/calendar.ts
/// eventWriteOf; testdata/event_writes.json, eventWrite): its [title]
/// trimmed and cut to 200, [location] to 300, [description] to 4000.
class EventWrite {
  const EventWrite({required this.title, this.location, this.description, this.groups});

  final String title;
  final String? location;
  final String? description;

  /// Null: left out, so an edit keeps whose it is. Empty is the church's.
  final List<String>? groups;
}

/// How many groups an event may be of (#87; functions/src/powers.ts
/// MAX_EVENT_GROUPS): Google keeps them in one property.
const maxEventGroups = 10;

/// The groups of an event as saved (#87), or null when they are not
/// groups: [groups] are group keys (ChurchGroup.key) with a repeat
/// dropped, '' (the church's) only alone, and at most [maxEventGroups]. The
/// church's, `['']` or none, is none.
List<String>? eventGroupsOf(List<String> groups) {
  final keys = {...groups};
  if (keys.any((g) => g.isNotEmpty && ChurchGroup.parse(g) == null)) return null;
  if (keys.contains('')) return keys.length == 1 ? const [] : null;
  return keys.length <= maxEventGroups ? keys.toList() : null;
}

/// The event to save from these fields, or null when it is not one: an
/// empty title (once trimmed), or [groups] that are not (eventGroupsOf).
EventWrite? eventWriteOf({required String title, String? location, String? description, List<String>? groups}) {
  final trimmed = title.trim();
  if (trimmed.isEmpty) return null;
  final kept = groups == null ? null : eventGroupsOf(groups);
  if (groups != null && kept == null) return null;
  return EventWrite(
    title: _cut(trimmed, 200),
    location: location == null ? null : _cut(location, 300),
    description: description == null ? null : _cut(description, 4000),
    groups: kept,
  );
}

/// [s] cut to [n] UTF-16 units, as JavaScript's slice does.
String _cut(String s, int n) => s.length <= n ? s : s.substring(0, n);

/// Which days of a recurring event a save or a delete reaches (重複活動的
/// 套用範圍; Google 日曆's 這項活動／這項活動和後續活動／所有活動). [name] is
/// what the backend is sent (`scope`).
enum RecurScope { thisDay, following, all }

extension RecurScopeWire on RecurScope {
  /// What `calendarWrite` takes: `this`, `following` or `all`.
  String get wire => this == RecurScope.thisDay ? 'this' : name;
}

/// The scope a write gets (functions/src/calendar.ts recurScope,
/// testdata/event_writes.json): [requested] when [me] may write the series
/// as it is, [seriesGroups] (null: none known), and as it would be, [after]
/// (null: deleted); else only the day.
RecurScope recurScope(Member me, RecurScope requested, List<String>? seriesGroups, List<String>? after) =>
    requested == RecurScope.thisDay || seriesGroups == null || !me.mayWriteEvent(seriesGroups, after)
    ? RecurScope.thisDay
    : requested;
