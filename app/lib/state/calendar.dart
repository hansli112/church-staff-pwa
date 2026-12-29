import 'dart:async';
import 'dart:math' show Random;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/backend.dart';
import '../data/cache/calendar_read_cache.dart';
import '../domain/event_writes.dart';
import '../domain/day.dart';
import '../domain/models.dart';
import '../env.dart';
import 'connectivity.dart';
import 'app_update.dart';
import 'calendar_months.dart';
import 'church_writes.dart';
import 'providers.dart';
import 'session.dart';

export 'calendar_months.dart' show CalendarReadStatus;

final calendarSettingsProvider = StreamProvider<CalendarSettings>((ref) {
  if (!ref.watch(churchOpenProvider)) return Stream.value(const CalendarSettings());
  return openChurch(ref).calendar.settings();
});

/// The church's calendar settings are read: its events can be, with or
/// without a Google calendar.
final calendarSettingsReadProvider = Provider<bool>(
  (ref) => ref.watch(calendarSettingsProvider.select((s) => s.hasValue)),
);

/// A calendar being picked or disconnected, as the church's settings will
/// say once the backend has done it, which can wait on it waking up; null
/// with none under way. Failing, it is as it was again.
class CalendarLink extends Notifier<CalendarSettings?> {
  /// The last change of each church: an earlier one's answer changes nothing.
  final _last = <String, Object>{};

  /// The change [state] shows; null once another church was opened.
  Object? _shown;

  /// The last change was answered; its settings may still be on their way.
  bool _answered = false;

  @override
  CalendarSettings? build() {
    // Another church's is its own.
    ref.watch(churchDataProvider);
    _shown = null;
    ref.listen(calendarSettingsProvider, (_, now) {
      if (now.value case final saved?) _arrived(saved);
    });
    return null;
  }

  void _arrived(CalendarSettings saved) {
    final next = state;
    if (next == null) return;
    if (_answered || (saved.connected == next.connected && saved.calendarId == next.calendarId)) state = null;
  }

  /// Refused once the reader has left [scope], where it was picked. False
  /// when another change came after it: whatever became of this one.
  Future<bool> select(CalendarChoice calendar, {required WriteScope scope}) => _send(
    scope,
    CalendarSettings(
      connected: true,
      calendarId: calendar.id,
      calendarName: calendar.name,
      connectedBy: ref.read(calendarSettingsProvider).value?.connectedBy,
    ),
    (writes) => writes.select(calendar.id, calendar.name),
  );

  /// As [select].
  Future<bool> disconnect({required WriteScope scope}) =>
      _send(scope, const CalendarSettings(), (writes) => writes.disconnect());

  Future<bool> _send(
    WriteScope scope,
    CalendarSettings next,
    Future<void> Function(CalendarWrites writes) write,
  ) async {
    scope.check();
    final change = _shown = _last[scope.data.churchId] = Object();
    final before = ref.read(calendarSettingsProvider).value;
    _answered = false;
    state = next;
    try {
      await write(scope.data.calendarWrites);
    } catch (_) {
      if (!ref.mounted) rethrow;
      if (identical(change, _shown)) {
        state = null;
      } else if (!identical(change, _last[scope.data.churchId])) {
        return false;
      }
      rethrow;
    }
    if (!ref.mounted || !identical(change, _shown)) return false;
    _answered = true;
    // Settings that came before the answer, whatever they say, are newer.
    final now = ref.read(calendarSettingsProvider).value;
    if (now != null && !identical(now, before)) state = null;
    return true;
  }
}

final calendarLinkProvider = NotifierProvider<CalendarLink, CalendarSettings?>(CalendarLink.new);

/// [calendarSettingsProvider] as the screens show it: with the change under
/// way ([CalendarLink]). The events are read by the saved ones.
final shownCalendarSettingsProvider = Provider<AsyncValue<CalendarSettings>>((ref) {
  final saved = ref.watch(calendarSettingsProvider);
  final next = ref.watch(calendarLinkProvider);
  return next == null || !saved.hasValue ? saved : AsyncData(next);
});

/// The calendar is being disconnected, not answered yet.
final _disconnectingProvider = Provider<bool>(
  (ref) => ref.watch(calendarLinkProvider.select((next) => next != null && !next.connected)),
);

typedef _CalendarScope = ({ChurchData data, String uid, String? calendarId, String? revision});

/// No retained month survives a change of account, church, access or calendar.
final _calendarScopeProvider = Provider<_CalendarScope?>((ref) {
  final uid = ref.watch(uidProvider);
  final data = ref.watch(churchDataProvider);
  final open = ref.watch(churchOpenProvider);
  final member = ref.watch(meProvider.select((m) => m.hasError || m.isLoading ? null : m.value?.uid));
  final settings = ref.watch(
    calendarSettingsProvider.select(
      (s) => s.hasError || s.isLoading || s.value == null
          ? null
          // With no calendar picked the events are the church's own, the same
          // ones whether or not an account is connected.
          : s.value!.picked
          ? (calendarId: s.value!.calendarId, revision: s.value!.revision)
          : (calendarId: _ownCalendar, revision: _ownCalendar),
    ),
  );
  if (uid == null || data == null || !open || member != uid || settings == null) return null;
  return (data: data, uid: uid, calendarId: settings.calendarId, revision: settings.revision);
});

/// Whose months those of a church with no Google calendar picked are.
const _ownCalendar = 'app';

CalendarCacheScope? _cacheScope(_CalendarScope? scope) {
  if (scope == null || scope.calendarId == null || scope.revision == null) return null;
  return CalendarCacheScope(
    project: deviceCacheProject(),
    uid: scope.uid,
    churchId: scope.data.churchId,
    calendarId: scope.calendarId!,
    revision: scope.revision!,
  );
}

final _calendarCacheProvider = Provider<CalendarReadCache>((ref) => CalendarReadCache(ref.watch(prefsProvider)));

/// Loading a restored session is not an observed loss of access. Actual
/// account/church/membership/calendar changes discard the previous scope.
final calendarCacheLifecycleProvider = Provider<CalendarReadCache>((ref) {
  final cache = ref.watch(_calendarCacheProvider);
  final scope = ref.watch(_calendarScopeProvider);
  final auth = ref.watch(authUserProvider);
  final uid = ref.watch(uidProvider);
  final data = ref.watch(churchDataProvider);
  final member = ref.watch(meProvider);
  final church = ref.watch(churchProvider);
  final settings = ref.watch(calendarSettingsProvider);
  final previous = cache.scope;
  final changedIdentity = previous != null && (uid != previous.uid || data?.churchId != previous.churchId);
  final accessLost =
      (!auth.isLoading && uid == null) ||
      (data != null && !member.isLoading && (member.hasError || member.value?.uid != uid)) ||
      (data != null && !church.isLoading && (church.hasError || !(church.value?.isActive ?? false))) ||
      (ref.watch(churchOpenProvider) && member.value?.uid == uid && !settings.isLoading && settings.hasError);
  if (changedIdentity || accessLost) cache.select(null);
  if (scope != null) cache.select(_cacheScope(scope));
  return cache;
});

/// Alongside the existing events interface, so callers never mistake an
/// offline persisted month for a new successful server read.
final calendarReadStatusProvider = Provider.autoDispose.family<CalendarReadStatus, String>((ref, month) {
  ref.watch(calendarEventsProvider(month));
  final online = ref.watch(onlineProvider);
  final status = ref.watch(_calendarMonthsProvider)?.status(month) ?? const CalendarReadStatus();
  return CalendarReadStatus(
    cached: status.cached || !online,
    fetchedAt: status.fetchedAt,
    refreshError: status.refreshError,
  );
});

/// The months of the calendar the reader may see now; none without access.
final _calendarMonthsProvider = Provider<CalendarMonths?>((ref) {
  final scope = ref.watch(_calendarScopeProvider);
  final cache = ref.watch(calendarCacheLifecycleProvider);
  if (scope == null) return null;
  final months = CalendarMonths(
    key: (uid: scope.uid, churchId: scope.data.churchId, calendarId: scope.calendarId, revision: scope.revision),
    read: scope.data.calendar.events,
    cache: cache,
    cacheScope: _cacheScope(scope),
    clock: ref.watch(clockProvider),
  );
  ref.onDispose(months.close);
  return months;
});

/// Reads the months either side of [month] ahead, so moving to one shows
/// it at once.
void readAhead(WidgetRef ref, DateTime month) {
  final months = ref.read(_calendarMonthsProvider);
  if (months == null) return;
  for (final step in const [-1, 1]) {
    months.prefetch(monthKey(DateTime(month.year, month.month + step)));
  }
}

/// A day a link asked 行事曆 for, until it has shown it; [reading] while its
/// month is read anew, what the link is about being perhaps not in the copy
/// held.
typedef LinkedDay = ({Day day, bool reading});

class CalendarLinkedDay extends Notifier<LinkedDay?> {
  @override
  LinkedDay? build() {
    // Opened by a link from closed, there is no calendar to read yet.
    ref.listen(_calendarMonthsProvider, (_, months) {
      if (state case (:final day, reading: true) when months != null) unawaited(_read(months, day));
    });
    return null;
  }

  void open(Day day) {
    state = (day: day, reading: true);
    if (ref.read(_calendarMonthsProvider) case final months?) unawaited(_read(months, day));
  }

  void shown() => state = null;

  Future<void> _read(CalendarMonths months, Day day) async {
    await months.readAnew(monthKey(day.midnight));
    if (ref.mounted && state?.day == day) state = (day: day, reading: false);
  }
}

final calendarLinkedDayProvider = NotifierProvider<CalendarLinkedDay, LinkedDay?>(CalendarLinkedDay.new);

/// A month's events, from [CalendarMonths]: reused for a minute after the
/// read, shared while read; a refresh or invalidation reads the complete
/// month again.
final calendarEventsProvider = AsyncNotifierProvider.autoDispose.family<_CalendarEvents, List<CalendarEvent>, String>(
  _CalendarEvents.new,
);

class _CalendarEvents extends AsyncNotifier<List<CalendarEvent>> implements CalendarMonthView {
  _CalendarEvents(this.month);

  final String month;
  CalendarMonths? _months;
  bool _built = false;

  /// The month as read, before [_visible].
  List<CalendarEvent>? _events;

  @override
  FutureOr<List<CalendarEvent>> build() {
    final months = ref.watch(_calendarMonthsProvider);
    // Once the grant fails the church has only the events we keep a copy
    // of: the month is read again behind what shows.
    ref.watch(calendarSettingsProvider.select((s) => s.value?.needsReconnect ?? false));
    final same = identical(_months, months);
    // Heard while a page is being built, when it opens on a month kept from
    // before: nothing may change until it is.
    ref.listen(_disconnectingProvider, (_, _) {
      scheduleMicrotask(() {
        if (!ref.mounted) return;
        if (_events case final events? when state.hasValue) state = AsyncData(_visible(events));
      });
    });
    if (!same && _months != null) {
      if (months != null) {
        if (_carriedOver(_months!.key, months.key) case final events?) months.seed(month, events);
      }
      _events = null;
      // Another account, church or calendar: nothing of the old one stays.
      state = const AsyncData([]);
      state = const AsyncLoading();
    }
    // Built again on the same months: a refresh or an invalidation.
    final refresh = _built && same;
    _built = true;
    _months = months;
    if (months == null) return const [];
    months.show(month, this);
    final requestRef = ref;
    ref.onCancel(() => months.pause(month));
    ref.onResume(() {
      months.show(month, this);
      if (!months.fresh(month)) {
        scheduleMicrotask(() {
          if (requestRef.mounted) requestRef.invalidateSelf();
        });
      }
    });
    ref.onDispose(() => months.release(month, this));
    final events = months.events(month, refresh: refresh);
    return events is Future<List<CalendarEvent>>
        ? events.then((read) => identical(_months, months) ? _read(read) : read)
        : _read(events);
  }

  List<CalendarEvent> _read(List<CalendarEvent> events) {
    if (!ref.mounted) return events;
    _events = events;
    return _visible(events);
  }

  /// [events] without those that go with a calendar being disconnected.
  List<CalendarEvent> _visible(List<CalendarEvent> events) =>
      ref.read(_disconnectingProvider) ? _staying(events) : events;

  /// What the month shows until it is read, the church's calendar having
  /// changed: with one picked, the church's own events; with none any more,
  /// those that stay. Null in any other change.
  List<CalendarEvent>? _carriedOver(CalendarKey was, CalendarKey now) {
    final events = _events;
    if (events == null || was.uid != now.uid || was.churchId != now.churchId) return null;
    if (was.calendarId == now.calendarId) return null;
    if (was.calendarId == _ownCalendar) return events;
    return now.calendarId == _ownCalendar ? _staying(events) : null;
  }

  /// Those of a Google calendar's [events] known here to stay without it:
  /// with a team, or a roster. One only added in the app cannot be told from
  /// Google's, and is back once the month is read.
  List<CalendarEvent> _staying(List<CalendarEvent> events) {
    final served = {for (final r in ref.read(savedRostersProvider).value ?? const <Roster>[]) r.id};
    return [
      for (final e in events)
        if ((e.groups.isNotEmpty && e.recurringEventId == null) ||
            (e.id != null && served.contains(Roster.idForEvent(e.id!))))
          e,
    ];
  }

  @override
  void show(List<CalendarEvent> events) => state = AsyncData(_read(events));

  @override
  void reload() => ref.invalidateSelf();

  @override
  void deny(Object error, StackTrace stack) {
    _events = null;
    // Riverpod preserves previous data on AsyncError/AsyncLoading. Replace it
    // first: even the month grid must no longer show unauthorized events.
    // Fail any pending .future before replacing previous data. Riverpod
    // otherwise completes that read with the empty list instead of its error.
    state = AsyncError(error, stack);
    state = const AsyncData([]);
    state = AsyncError(error, stack);
  }
}

/// Where an event was written ([CalendarActions.place]): the church, the
/// account and the calendar.
typedef CalendarPlace = ({WriteScope scope, CalendarKey? calendar});

/// The adding of one new event, the same however often it is sent: an
/// earlier try may have added it, its answer lost.
class NewEventRequest {
  String _id = _newId();
  bool _sent = false;

  static String _newId() {
    final rng = Random.secure();
    return List.generate(32, (_) => rng.nextInt(16).toRadixString(16)).join();
  }

  /// Adds [event], once. Added by an earlier try and deleted since, it is
  /// asked for again: a new one.
  Future<CalendarEvent> _send(CalendarWrites writes, CalendarEvent event, {String? restoreRosterOf}) async {
    Future<CalendarEvent> add() => writes.save(event, requestId: _id, restoreRosterOf: restoreRosterOf);
    final again = _sent;
    _sent = true;
    try {
      return await add();
    } on CloudException catch (e) {
      if (!again || e.code != CloudErrorCode.notFound) rethrow;
      _id = _newId();
      return add();
    }
  }
}

/// Changes to the church's events, sent through the months read
/// now ([CalendarMonths.write]), so every fetched copy shows them at once.
class CalendarActions {
  CalendarActions(this._ref);

  final Ref _ref;

  /// The church, account and calendar now.
  CalendarPlace place() => (scope: _ref.read(churchWritesProvider).scope(), calendar: _months()?.key);

  /// Still at [place]: what failed there may be sent again.
  bool isAt(CalendarPlace place) => place.scope.holds && _months()?.key == place.calendar;

  CalendarMonths? _months() => _ref.mounted ? _ref.read(_calendarMonthsProvider) : null;

  /// Saves [event], new or changed from [previous], and returns it as the
  /// server saved it: a new one with its id. A new one is counted once
  /// saved (GA4 `event_create`), by [via]: `app`, or `photo` for one
  /// read off a roster photo. Tried again, it is sent with the same [request].
  Future<CalendarEvent> save(
    CalendarEvent event, {
    CalendarEvent? previous,
    RecurScope scope = RecurScope.thisDay,
    NewEventRequest? request,
    String via = 'app',
  }) => withEditLock(_ref, () async {
    Future<CalendarEvent> send() {
      final writes = _ref.churchData.calendarWrites;
      return event.id == null
          ? (request ?? NewEventRequest())._send(writes, event)
          : writes.save(event, previous: previous, scope: scope);
    }

    // write answers null only for a deletion.
    final saved =
        (await (_months()?.write(
              event,
              previous: previous,
              wide: scope != RecurScope.thisDay,
              send: send,
              now: _months,
            ) ??
            send()))!;
    if (previous == null && _ref.mounted) _ref.read(telemetryProvider).logEvent('event_create', {'via': via});
    return saved;
  });

  /// Deletes [event], which cancels its roster; with a [scope] wider than
  /// the day, its series' other days too. The returned undo creates it
  /// again, as a new event, with the roster back on it; null for those
  /// other days, which a new event cannot bring back as a series.
  Future<Future<void> Function()?> delete(
    CalendarEvent event, {
    RecurScope scope = RecurScope.thisDay,
  }) => withEditLock(_ref, () async {
    final data = _ref.churchData;
    final months = _months();
    final picked = _ref.read(calendarSettingsProvider).value?.picked ?? true;
    Future<CalendarEvent?> send() async {
      try {
        await data.calendarWrites.delete(event, scope: scope);
      } on CloudException catch (e) {
        // Of the church's own events, someone deleted it already: it is
        // gone, as asked. With a Google calendar picked, it may still be in
        // Google, which the backend can no longer reach.
        if (picked || e.code != CloudErrorCode.notFound) rethrow;
      }
      return null;
    }

    await (months?.write(
          event,
          deleting: true,
          wide: scope != RecurScope.thisDay,
          send: send,
          now: _months,
        ) ??
        send());
    if (scope != RecurScope.thisDay) return null;
    final request = NewEventRequest();
    return () => withEditLock(_ref, () async {
      // The backend writes to the currently selected calendar, so an old
      // undo must not recreate its event in a different one.
      if (months == null || !identical(_months(), months)) throw const CloudException(CloudErrorCode.unavailable);
      await months.write(
        event.anew,
        send: () => request._send(data.calendarWrites, event.anew, restoreRosterOf: event.id),
        now: _months,
      );
    });
  });
}

final calendarActionsProvider = Provider<CalendarActions>(CalendarActions.new);
