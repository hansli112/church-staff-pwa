import 'package:flutter/foundation.dart';

import 'day.dart';
import 'event_times.dart';
import 'models.dart';

/// A 行事曆活動 read off a roster's photo, before it is on the calendar
/// (匯入): the title, when it was read to be, and whose it will be. A day
/// the photo did not give is null.
@immutable
class ImportEvent {
  ImportEvent({
    required this.title,
    this.day,
    this.lastDay,
    this.startTime,
    this.endTime,
    this.allDay = true,
    this.notes = '',
    this.low = false,
    String? group,
    List<String>? groups,
  }) : groups = eventGroupsOfKeys(group, groups);

  /// One recognized item (a JSON object: `title`, `date`, `endDate`,
  /// `startTime`, `endTime`, `allDay`, `notes`, `confidence`), or null for
  /// what is not one or has no title. A time given makes it timed, unless
  /// the photo says all day.
  static ImportEvent? fromJson(Object? json, {String? group}) {
    if (json is! Map || json['title'] is! String || (json['title'] as String).trim().isEmpty) return null;
    final day = Day.tryParse(json['date'] is String ? json['date'] as String : null);
    final last = Day.tryParse(json['endDate'] is String ? json['endDate'] as String : null);
    final start = _clock(json['startTime']);
    return ImportEvent(
      title: (json['title'] as String).trim(),
      day: day,
      lastDay: day != null && last != null && last.isAfter(day) ? last : null,
      startTime: start,
      endTime: start == null ? null : _clock(json['endTime']),
      allDay: start == null || json['allDay'] == true,
      notes: json['notes'] is String ? (json['notes'] as String).trim() : '',
      low: json['confidence'] == 'low',
      group: group,
    );
  }

  static ClockTime? _clock(Object? text) {
    final m = text is String ? RegExp(r'^\s*(\d{1,2})[:：](\d{2})\s*$').firstMatch(text) : null;
    if (m == null) return null;
    final (hour, minute) = (int.parse(m[1]!), int.parse(m[2]!));
    return hour < 24 && minute < 60 ? (hour: hour, minute: minute) : null;
  }

  final String title;

  /// The first day, null when the photo gave none.
  final Day? day;

  /// The last day of one that runs several, else null.
  final Day? lastDay;
  final ClockTime? startTime;
  final ClockTime? endTime;
  final bool allDay;
  final String notes;

  /// Read without much confidence, or a whole row's merged special day.
  final bool low;

  /// Whose it will be ([ChurchGroup.key]s), none the whole church's.
  final List<String> groups;

  /// The first of [groups], null the whole church's.
  String? get group => groups.firstOrNull;

  bool get hasDate => day != null;

  ImportEvent copyWith({
    String? title,
    Day? day,
    Day? lastDay,
    bool clearLastDay = false,
    ClockTime? startTime,
    ClockTime? endTime,
    bool? allDay,
    List<String>? groups,
  }) => ImportEvent(
    title: title ?? this.title,
    day: day ?? this.day,
    lastDay: clearLastDay ? null : lastDay ?? this.lastDay,
    startTime: startTime ?? this.startTime,
    endTime: endTime ?? this.endTime,
    allDay: allDay ?? this.allDay,
    notes: notes,
    low: low,
    groups: groups ?? this.groups,
  );

  /// This, with the day, times, name and group of [edited], a calendar
  /// event as the editor made it; the photo's notes and confidence stay.
  ImportEvent withCalendar(CalendarEvent edited) {
    final first = edited.day;
    final last = edited.lastDay;
    return ImportEvent(
      title: edited.title,
      day: first,
      lastDay: last.isAfter(first) ? last : null,
      startTime: edited.allDay ? null : (hour: edited.start.hour, minute: edited.start.minute),
      endTime: edited.allDay ? null : (hour: edited.end.hour, minute: edited.end.minute),
      allDay: edited.allDay,
      notes: notes,
      low: low,
      groups: edited.groups,
    );
  }

  /// Whether [other] is this one read again: the same title, days and
  /// groups, at the same times (one end missing aside). An all-day one beside
  /// a timed one is that one read without its time. With no day, nothing
  /// says they are the same.
  bool _repeats(ImportEvent other) =>
      title == other.title &&
      day != null &&
      day == other.day &&
      lastDay == other.lastDay &&
      listEquals(groups, other.groups) &&
      (allDay ||
          other.allDay ||
          (startTime == other.startTime && (endTime == null || other.endTime == null || endTime == other.endTime)));

  /// This and [other], which [_repeats] it, as one: the times of whichever
  /// read more of them, and as unsure as that reading; when neither read
  /// more, unsure only when both were. What either said in its notes stays.
  ImportEvent _with(ImportEvent other) {
    final fuller = allDay != other.allDay
        ? (allDay ? other : this)
        : allDay || (endTime == null) == (other.endTime == null)
        ? null
        : (endTime != null ? this : other);
    final times = fuller ?? this;
    return ImportEvent(
      title: title,
      day: day,
      lastDay: lastDay,
      startTime: times.startTime,
      endTime: times.endTime,
      allDay: times.allDay,
      notes: {
        for (final text in [notes, other.notes])
          if (text.isNotEmpty) ...text.split('\n'),
      }.join('\n'),
      low: fuller?.low ?? (low && other.low),
      groups: groups,
    );
  }

  /// The event as the calendar keeps it, null while it has no day. Timed
  /// with no end: an hour long; an end not after the start counts as that
  /// too.
  CalendarEvent? toCalendar() {
    final first = day;
    if (first == null) return null;
    final last = lastDay ?? first;
    if (allDay) {
      return CalendarEvent(
        title: title,
        start: first.midnight,
        end: last.addDays(1).midnight,
        allDay: true,
        description: notes.isEmpty ? null : notes,
        groups: groups,
      );
    }
    final s = startTime ?? (hour: 19, minute: 30);
    final start = DateTime.utc(first.year, first.month, first.day, s.hour, s.minute);
    var end = endTime == null
        ? start.add(const Duration(hours: 1))
        : DateTime.utc(last.year, last.month, last.day, endTime!.hour, endTime!.minute);
    if (!end.isAfter(start)) end = start.add(const Duration(hours: 1));
    return CalendarEvent(
      title: title,
      start: start,
      end: end,
      description: notes.isEmpty ? null : notes,
      groups: groups,
    );
  }

  /// Whether the calendar has it already: [existing] has an event that
  /// starts the same day with the same title, spaces at the ends aside.
  bool onCalendar(Iterable<CalendarEvent> existing) =>
      day != null && existing.any((e) => e.day == day && e.title.trim() == title.trim());

  /// The months it covers, as [monthKey]s: where to look for [onCalendar].
  List<String> get months => toCalendar()?.months ?? const [];

  /// Whether it is ticked before the person touches it: it has a day, it
  /// was read with confidence, and the calendar has no such event yet.
  bool checkedAtFirst({required bool duplicate}) => hasDate && !low && !duplicate;
}

/// [events] read off photos, each once: reading them repeats one (on two
/// photos, or twice over in one answer). The first keeps its place.
List<ImportEvent> mergeRepeatedEvents(List<ImportEvent> events) {
  final out = <ImportEvent>[];
  for (final e in events) {
    final i = out.indexWhere((o) => o._repeats(e));
    i < 0 ? out.add(e) : out[i] = out[i]._with(e);
  }
  return out;
}

/// Whose a photo's events are before the person picks: the whole church's
/// when they may make that, else their service's own group, else the only
/// one they may, else the first. [keys] are [NamedGroup]'s [ChurchGroup.key]s
/// they may make events for, null the church's; null when none.
({String? key})? importEventGroup(List<String?> keys, {required String serviceGroup}) {
  if (keys.isEmpty) return null;
  if (keys.contains(null)) return (key: null);
  if (keys.contains(serviceGroup)) return (key: serviceGroup);
  return (key: keys.first);
}
