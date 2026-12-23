part of 'memory_backend.dart';

/// [CalendarData] and [CalendarWrites] of a [MemoryChurchData]. Google Calendar itself is
/// scripted: [MemoryBackend.connectCalendar], the calendars [choices]
/// offers and the events in [MemoryBackend.calendarEvents]. Public for
/// tests that hold or fail its reads and writes.
class MemoryCalendarData implements CalendarData, CalendarWrites {
  MemoryCalendarData(this._c);

  final MemoryChurchData _c;

  @override
  Stream<CalendarSettings> settings() => _c._b.watch(() {
    _c._requireMember();
    return _c._b.calendars[_c.churchId] ?? const CalendarSettings();
  });

  @override
  Future<Uri> authUrl({bool takeOver = false, String? removing}) async {
    _c._functionAdmin();
    _c._b.calendarConsents.add((takeOver: takeOver, removing: removing));
    return Uri.parse('https://accounts.google.com/o/oauth2/v2/auth?state=memory');
  }

  @override
  Future<List<CalendarChoice>> choices() async {
    final me = _adminOrConnector();
    if (_c._b.calendars[_c.churchId]?.needsReconnect ?? false) {
      throw const CloudException(CloudErrorCode.unknown, reason: CloudReason.reconnect);
    }
    return [
      for (final c in _c._b.calendarChoices)
        if (me.isAdmin || c.primary) c,
    ];
  }

  Member _adminOrConnector() => _c._b.functionAccess(
    _c.churchId,
    allowed: (me) => me.isAdmin || _c._b.calendars[_c.churchId]?.connectedBy == me.uid,
  )!;

  @override
  Future<void> select(String calendarId, String calendarName) async {
    _c._functionAdmin();
    await _c._b.calendarSelectHeld?.future;
    _c._b._setCalendar(
      _c.churchId,
      CalendarSettings(
        connected: true,
        calendarName: calendarName,
        calendarId: calendarId,
        connectedBy: _c._b.calendars[_c.churchId]?.connectedBy,
        revision: 'memory:${++_c._b._calendarRevision}',
      ),
    );
  }

  @override
  Future<void> disconnect() async {
    final me = _adminOrConnector();
    await _c._b.calendarDisconnectHeld?.future;
    me.isAdmin
        ? _c._b._setCalendar(_c.churchId, null)
        : _c._b.loseCalendarConnector(_c.churchId, gone: ConnectorGone.withdrew);
  }

  @override
  Future<List<CalendarEvent>> events(String month) async {
    _c._b.requireNetwork();
    _c._b.functionAccess(_c.churchId);
    await _c._b.calendarEventsHeld?.future;
    // Like Google: every event that overlaps the month, including one that
    // began the month before.
    final first = Day.parse('$month-01');
    final last = first.lastOfMonth;
    // With the grant gone Google cannot be read: what we keep a copy of.
    final all = _c._b.calendars[_c.churchId]?.needsReconnect ?? false
        ? _c._b.keptEvents(_c.churchId)
        : _c._b.calendarEvents[_c.churchId] ?? const <CalendarEvent>[];
    // The backend reads the first day of a series from its main event; here
    // it is the earliest day the series has.
    bool startsSeries(CalendarEvent e) =>
        e.recurringEventId != null &&
        all.every((o) => o.recurringEventId != e.recurringEventId || !o.start.isBefore(e.start));
    return [
      for (final e in all)
        if (e.daysWithin(first, last) != null) startsSeries(e) ? e.copyWith(firstOfSeries: true) : e,
    ]..sort((a, b) => a.start.compareTo(b.start));
  }

  @override
  Future<List<CalendarEvent>> pastEvents() async {
    _c._b.requireNetwork();
    _c._b.functionAccess(_c.churchId, allowed: (me) => me.makesEvents(_c._currentServices));
    _c._b.pastEventsReads++;
    await _c._b.pastEventsHeld?.future;
    if (_c._b.pastEventsFailure case final failure?) throw failure;
    final all = _c._b.calendars[_c.churchId]?.needsReconnect ?? false
        ? _c._b.keptEvents(_c.churchId)
        : _c._b.calendarEvents[_c.churchId] ?? const <CalendarEvent>[];
    return pastEventsOf(all, _c._b.churches[_c.churchId]!.timeZone.clock(_c._b.clock()));
  }

  @override
  Future<CalendarEvent> save(
    CalendarEvent event, {
    CalendarEvent? previous,
    String? restoreRosterOf,
    String? requestId,
    RecurScope scope = RecurScope.thisDay,
  }) async {
    _c._requireEventWrite(() => _c._groupsNow(event.id), event.groups);
    _c._requireRestore(restoreRosterOf);
    // As the backend reads it: a title with nothing but spaces is no event.
    final write = eventWriteOf(
      title: event.title,
      location: event.location,
      description: event.description,
      groups: event.groups,
    );
    if (write == null) throw const CloudException(CloudErrorCode.unknown);
    await _c._b.calendarSaveHeld?.future;
    var saved = event.id == null
        ? CalendarEvent(
            id: _c._b.newEventId(),
            title: write.title,
            start: event.start,
            end: event.end,
            allDay: event.allDay,
            location: write.location,
            description: write.description,
            groups: event.groups,
          )
        : (write.title == event.title && write.location == event.location && write.description == event.description)
        ? event
        : event.copyWith(title: write.title, location: write.location, description: write.description);
    final request = event.id != null || requestId == null
        ? null
        : (_c.churchId, _c._b.auth.currentUser!.uid, requestId);
    await _c._b.write(() {
      _c._requireEventWrite(() => _c._groupsNow(event.id), event.groups);
      _c._requireRestore(restoreRosterOf);
      _c._requireChangeable(event.id);
      if (event.id != null) _requireOurs(event, scope);
      final list = _c._b.calendarEvents.putIfAbsent(_c.churchId, () => []);
      if (_c._b.calendarRequests[request] case final added?) {
        // An earlier try added it: as it is now, never made again.
        final now = list.where((e) => e.id == added).firstOrNull;
        if (now == null) throw const CloudException(CloudErrorCode.notFound);
        saved = now;
      } else if (request != null) {
        _c._b.calendarRequests[request] = saved.id!;
      }
      final was = list.where((e) => e.id == saved.id).firstOrNull;
      list.removeWhere((e) => e.id == saved.id);
      list.add(saved);
      if (event.id == null) (_c._b.calendarAdded[_c.churchId] ??= {}).add(saved.id!);
      // The other days of a recurring event it reaches (重複活動的套用範圍),
      // when its caller may write the series as it is: those that still
      // had what this day had, which in Google follow the series; a day
      // changed on its own keeps its own.
      final series = saved.recurringEventId;
      final changed = <CalendarEvent>[saved];
      if (series != null && was != null && scope != RecurScope.thisDay) {
        final others = [
          for (final e in list)
            if (e.recurringEventId == series && e.id != saved.id) e,
        ];
        final seriesGroups = _seriesGroups(others);
        final me = _c._b.memberOf(_c.churchId, _c._b.auth.currentUser?.uid);
        final first = others.every((e) => !e.start.isBefore(was.start));
        final asked = scope == RecurScope.following && first ? RecurScope.all : scope;
        if (me != null &&
            others.isNotEmpty &&
            recurScope(me, asked, seriesGroups, saved.groups) != RecurScope.thisDay) {
          for (final e in others) {
            if (asked == RecurScope.following && e.start.isBefore(was.start)) continue;
            final next = _follow(e, was, saved);
            if (next == e) continue;
            list[list.indexOf(e)] = next;
            changed.add(next);
          }
        }
      }
      // The rosters and calendar change become visible together.
      final rosters = _c._b.rosters[_c.churchId]!;
      for (final day in changed) {
        final from = rosters[Roster.idForEvent(day == saved ? restoreRosterOf ?? day.id! : day.id!)];
        final change = day == saved && restoreRosterOf != null ? EventChange.restored : EventChange.edited;
        if (from != null && eventRosterFate(change, from) != EventRosterFate.nothing) {
          final moved = eventRoster(
            day,
            duties: from.duties,
            calendarId: from.forEvent!.calendarId,
          ).copyWith(saved: true);
          if (day == saved && restoreRosterOf != null) rosters.remove(from.id);
          rosters[moved.id] = moved;
        }
      }
    });
    if (_c._b.calendarAnswerLost) {
      _c._b.calendarAnswerLost = false;
      throw const CloudException(CloudErrorCode.unavailable);
    }
    return saved;
  }

  /// While the events are our own (no calendar picked, or the grant gone),
  /// [event] must be one we have, and written alone: its series is Google's.
  /// With Google, one already gone is fine.
  void _requireOurs(CalendarEvent event, RecurScope scope) {
    final settings = _c._b.calendars[_c.churchId];
    final revoked = settings?.needsReconnect ?? false;
    if (settings?.calendarId != null && !revoked) return;
    final ours = revoked ? _c._b.keptEvents(_c.churchId) : _c._b.calendarEvents[_c.churchId] ?? const [];
    if (!ours.any((e) => e.id == event.id)) throw const CloudException(CloudErrorCode.notFound);
    if (scope != RecurScope.thisDay && event.recurringEventId != null) {
      throw const CloudException(CloudErrorCode.unknown, reason: CloudReason.calendarChanged);
    }
  }

  /// [day] of a series as it follows [saved], which [was] before: each field
  /// that was [was]'s is [saved]'s now (the time of day and length together).
  static CalendarEvent _follow(CalendarEvent day, CalendarEvent was, CalendarEvent saved) {
    final sameTime =
        day.allDay == was.allDay &&
        day.start.hour == was.start.hour &&
        day.start.minute == was.start.minute &&
        day.end.difference(day.start) == was.end.difference(was.start);
    final start = sameTime
        ? DateTime(day.start.year, day.start.month, day.start.day, saved.start.hour, saved.start.minute)
        : day.start;
    return day.copyWith(
      title: day.title == was.title ? saved.title : null,
      location: day.location == was.location ? saved.location : null,
      description: day.description == was.description ? saved.description : null,
      allDay: sameTime ? saved.allDay : null,
      start: start,
      end: sameTime ? start.add(saved.end.difference(saved.start)) : null,
      groups: listEquals(day.groups, was.groups) ? saved.groups : null,
    );
  }

  /// The groups a series has as the calendar would: those most of its
  /// [days] have, none the church's (a day given other groups on its own
  /// keeps them); null for a series with no other day.
  static List<String>? _seriesGroups(List<CalendarEvent> days) {
    final counts = <String, int>{};
    final byKey = <String, List<String>>{};
    for (final e in days) {
      final key = e.groups.join('\n');
      byKey[key] = e.groups;
      counts.update(key, (n) => n + 1, ifAbsent: () => 1);
    }
    String? best;
    for (final MapEntry(:key, :value) in counts.entries) {
      if (best == null || value > counts[best]!) best = key;
    }
    return best == null ? null : byKey[best];
  }

  @override
  Future<void> delete(CalendarEvent event, {RecurScope scope = RecurScope.thisDay}) async {
    _c._requireEventWrite(() => _c._groupsNow(event.id), null);
    await _c._b.write(() {
      _c._requireEventWrite(() => _c._groupsNow(event.id), null);
      _c._requireChangeable(event.id);
      _requireOurs(event, scope);
      final list = _c._b.calendarEvents[_c.churchId] ?? <CalendarEvent>[];
      // The days it reaches (重複活動的套用範圍), when its caller may
      // write the series as it is.
      final series = event.recurringEventId;
      final gone = <CalendarEvent>[
        for (final e in list)
          if (e.id == event.id) e,
      ];
      if (series != null && scope != RecurScope.thisDay) {
        final others = [
          for (final e in list)
            if (e.recurringEventId == series && e.id != event.id) e,
        ];
        final me = _c._b.memberOf(_c.churchId, _c._b.auth.currentUser?.uid);
        final first = others.every((e) => !e.start.isBefore(event.start));
        final asked = scope == RecurScope.following && first ? RecurScope.all : scope;
        if (me != null &&
            others.isNotEmpty &&
            recurScope(me, asked, _seriesGroups(others), null) != RecurScope.thisDay) {
          gone.addAll([
            for (final e in others)
              if (asked == RecurScope.all || !e.start.isBefore(event.start)) e,
          ]);
        }
      }
      final ids = {for (final e in gone) e.id};
      // Not to come back with the calendar left, should it be picked again.
      if (_c._b.calendars[_c.churchId]?.calendarId == null) {
        (_c._b.calendarDeleted[_c.churchId] ??= {}).addAll([for (final id in ids) id!]);
      }
      list.removeWhere((e) => ids.contains(e.id));
      final rosters = _c._b.rosters[_c.churchId]!;
      for (final id in {...ids, event.id}) {
        final r = rosters[Roster.idForEvent(id!)];
        if (eventRosterFate(EventChange.deleted, r) == EventRosterFate.cancelled) {
          rosters[r!.id] = r.copyWith(forEvent: r.forEvent!.copyWith(cancelled: true));
        }
      }
    });
  }
}
