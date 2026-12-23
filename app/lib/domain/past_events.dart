/// 新增活動: filling the form from a past event of a name like the one being
/// typed.
library;

import 'event_description.dart';
import 'event_times.dart';
import 'models.dart';
import 'text.dart';

/// Those of [events] a new one can start from, as the backend answers them
/// (functions/src/calendar.ts, calendarPast), [now] on the church's clock:
/// the ones over, since the start of this month last year, one of each name,
/// the latest first. Google's own (a birthday) are none.
List<CalendarEvent> pastEventsOf(Iterable<CalendarEvent> events, DateTime now) {
  final from = DateTime.utc(now.year - 1, now.month);
  return _oneOfEachName(
    events.where((e) => !e.googleOnly && !e.end.isAfter(now) && e.end.isAfter(from)).toList()
      ..sort((a, b) => b.start.compareTo(a.start)),
  );
}

List<CalendarEvent> _oneOfEachName(List<CalendarEvent> latestFirst) {
  final names = <String>{};
  return [
    for (final e in latestFirst)
      if (nameKey(e.title) case final name when name.isNotEmpty && names.add(name)) e,
  ];
}

/// At most three of [past] whose name has [query] in it (Simplified or
/// Traditional): those starting with it first, then the latest first. None
/// under two characters.
List<CalendarEvent> similarEvents(List<CalendarEvent> past, String query) {
  if (characterCount(query.trim()) < 2) return const [];
  final key = searchKey(query);
  final like = _oneOfEachName(
    [
      for (final e in past)
        if (searchKey(e.title).contains(key)) e,
    ]..sort((a, b) => b.start.compareTo(a.start)),
  );
  return [
    ...like.where((e) => searchKey(e.title).startsWith(key)),
    ...like.where((e) => !searchKey(e.title).startsWith(key)),
  ].take(3).toList();
}

/// What a past event fills in besides the name, each left alone once changed
/// by hand. [times] is 整天, the times of day and how many days.
enum EventField { times, location, description, group }

typedef EventStart = ({EventTimes times, String location, String description, List<String> groups});

/// The form, having [times], [location], [description] and [groups], after
/// [past] is picked. The first day stays. [choosable]: the groups a new
/// event may be given here (null the church's), or null to leave 屬於 as it
/// is; one of [past]'s not among them leaves [initialGroups].
EventStart startFrom(
  CalendarEvent past, {
  required EventTimes times,
  required String location,
  required String description,
  required List<String> groups,
  required List<String> initialGroups,
  required Set<String?>? choosable,
  required Set<EventField> edited,
}) {
  var next = times;
  if (!edited.contains(EventField.times)) {
    final then = EventTimes.of(past, initialDay: past.start);
    final day = times.startDay;
    next = EventTimes(
      startDay: day,
      endDay: DateTime.utc(day.year, day.month, day.day + then.endDay.difference(then.startDay).inDays),
      startTime: then.startTime,
      endTime: then.endTime,
      allDay: then.allDay,
    );
    // One that ends as it starts could not be saved: an hour, as moving the start gives.
    if (!next.valid) next = next.moveStart(day, next.startTime);
  }
  var group = groups;
  if (!edited.contains(EventField.group) && choosable != null) {
    final picked = past.groups.isEmpty ? <String?>[null] : past.groups;
    group = picked.every(choosable.contains) ? past.groups : initialGroups;
  }
  return (
    times: next,
    location: edited.contains(EventField.location) ? location : past.location ?? '',
    description: edited.contains(EventField.description) ? description : plainDescription(past.description ?? ''),
    groups: group,
  );
}
