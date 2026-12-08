import 'models.dart';

/// An event the app saves, read as the backend reads it (functions/src/calendar.ts
/// eventWriteOf; testdata/event_writes.json, eventWrite): its [title]
/// trimmed and cut to 200, [location] to 300, [description] to 4000.
class EventWrite {
  const EventWrite({required this.title, this.location, this.description, this.group});

  final String title;
  final String? location;
  final String? description;

  /// Null: left out, so an edit keeps whose it is. '' is the church's.
  final String? group;
}

/// The event to save from these fields, or null when it is not one: an
/// empty title (once trimmed), or a [group] that is neither '' nor a
/// group's key (ChurchGroup.key).
EventWrite? eventWriteOf({required String title, String? location, String? description, String? group}) {
  final trimmed = title.trim();
  if (trimmed.isEmpty) return null;
  if (group != null && group.isNotEmpty && ChurchGroup.parse(group) == null) return null;
  return EventWrite(
    title: _cut(trimmed, 200),
    location: location == null ? null : _cut(location, 300),
    description: description == null ? null : _cut(description, 4000),
    group: group,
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
/// as it is, [seriesGroup] (null: none known), and as it would be, [after]
/// (null: deleted); else only the day.
RecurScope recurScope(Member me, RecurScope requested, String? seriesGroup, String? after) =>
    requested == RecurScope.thisDay || seriesGroup == null || !me.mayWriteEvent(seriesGroup, after)
    ? RecurScope.thisDay
    : requested;
