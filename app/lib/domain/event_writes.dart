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

/// Whether a day of an event that was [before]'s is given to another group:
/// [group] left out (null) gives nothing.
bool dayChangesGroup(String before, String? group) => group != null && group != before;

/// Whether the other days of a recurring event go with a day given to
/// [group] (重複活動照系列存; functions/src/calendar.ts seriesFollows,
/// testdata/event_writes.json): the day is given away, the series is not
/// that group's already, and [me] may write the series as it is,
/// [seriesGroup] (null: none known), as well as the day.
bool seriesFollows(Member me, String? seriesGroup, String before, String? group) =>
    dayChangesGroup(before, group) &&
    seriesGroup != null &&
    seriesGroup != group &&
    me.mayWriteEvent(seriesGroup, group);
