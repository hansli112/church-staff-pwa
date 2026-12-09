import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show KeepAliveLink;

import '../data/backend.dart';
import '../domain/day.dart';
import '../domain/models.dart';
import '../domain/photo_events.dart';
import '../domain/roster_import.dart';
import 'calendar.dart';
import 'church_writes.dart';
import 'providers.dart';
import 'roster_actions.dart';
import 'session.dart';
import 'staff_actions.dart';

/// A calendar event read off the photos, and whether the person ticked or
/// cleared it; [ticked] null: as it is at first ([ImportEvent.checkedAtFirst]).
@immutable
class DraftEvent {
  const DraftEvent(this.event, {this.ticked});

  final ImportEvent event;
  final bool? ticked;
}

/// What is being imported into one service before it is applied: the rows,
/// from photos or pasted JSON, as edited, merged into the days; who each
/// name is. It belongs to the church and account that opened it.
@immutable
class ImportDraft {
  const ImportDraft({
    this.rows = const [],
    this.loaded = false,
    this.people = const {},
    this.busy = false,
    this.error,
    this.scopeChanged = false,
    this.fromPhotos = false,
    this.events = const [],
    this.keep = const {},
    this.applyOff = const {},
  });

  /// The rows in the documented JSON format, each a decoded JSON value.
  final List<dynamic> rows;

  /// Whether rows were loaded: an empty list from a photo still previews.
  final bool loaded;

  /// Names the person said who they are: a member, or arranged this once.
  final Map<String, ImportPersonChoice> people;

  /// Recognizing photos or changing the service's settings.
  final bool busy;

  /// Why the last photos or pasted text gave no rows: a [CloudException],
  /// a [FormatException], or the photos could not be read.
  final Object? error;

  /// The church or account changed, which dropped the earlier draft. Said
  /// until rows are loaded or something else goes wrong.
  final bool scopeChanged;

  /// The rows were read from photos, not pasted.
  final bool fromPhotos;

  /// The calendar events read off the same photos, as edited (行事曆活動).
  final List<DraftEvent> events;

  /// What the person kept as it is saved, not taking the photo's: a duty by
  /// its role or a 特別活動 by its name, in a day.
  final Set<ImportItem> keep;

  /// Days with no meeting, or moved (#93), the person chose to write
  /// anyway: left alone otherwise.
  final Set<Day> applyOff;

  /// Every name on the rows, trimmed.
  Set<String> get names => {
    for (final row in rows)
      if (row case {'duties': final List<dynamic> duties})
        for (final duty in duties)
          if (duty case {'people': final List<dynamic> people})
            for (final name in people)
              if (name is String && name.trim().isNotEmpty) name.trim(),
  };

  ImportDraft copyWith({
    List<dynamic>? rows,
    bool? loaded,
    Map<String, ImportPersonChoice>? people,
    bool? busy,
    Object? error,
    bool clearError = false,
    bool? fromPhotos,
    List<DraftEvent>? events,
    Set<ImportItem>? keep,
    Set<Day>? applyOff,
  }) => ImportDraft(
    rows: rows ?? this.rows,
    loaded: loaded ?? this.loaded,
    people: people ?? this.people,
    busy: busy ?? this.busy,
    error: clearError ? null : error ?? this.error,
    scopeChanged: scopeChanged && !clearError && error == null,
    fromPhotos: fromPhotos ?? this.fromPhotos,
    events: events ?? this.events,
    keep: keep ?? this.keep,
    applyOff: applyOff ?? this.applyOff,
  );
}

/// What [ImportSession.applyShown] did.
@immutable
class ImportApplied {
  const ImportApplied({
    required this.days,
    required this.eventsMade,
    required this.eventsFailed,
    required this.eventsOnly,
    this.undo,
  });

  /// How many days of the preview were written.
  final int days;

  /// How many of the ticked events got onto the calendar.
  final int eventsMade;

  /// The titles of the ticked events that did not.
  final List<String> eventsFailed;

  /// Only events were imported, no days.
  final bool eventsOnly;

  /// Takes the days back, and what was remembered of the service's duties
  /// with them. Null when no days were written: events are not undone.
  final Future<void> Function()? undo;

  /// Which of the four things there is to say about it.
  ImportOutcome get outcome {
    final ticked = eventsMade + eventsFailed.length;
    return switch ((eventsOnly, eventsMade)) {
      (true, 0) => ImportOutcome.nothingDone,
      (true, _) => ImportOutcome.eventsOnly,
      (false, 0) when ticked == 0 || eventsFailed.length == ticked => ImportOutcome.daysOnly,
      _ => ImportOutcome.daysAndEvents,
    };
  }
}

/// What an import [ImportApplied] amounts to, for saying it.
enum ImportOutcome { nothingDone, eventsOnly, daysOnly, daysAndEvents }

/// One service's import, from rows to applying them. A change of church or
/// account starts over, and work begun before it (photos being read, a
/// settings change) never lands in the new draft.
class ImportSession extends Notifier<ImportDraft> {
  ImportSession(this.serviceType);

  final String serviceType;

  /// Which draft is current; work begun on an earlier one is dropped.
  Object _draft = Object();

  @override
  ImportDraft build() {
    ref.onCancel(_onLeft);
    // Built again, the links made before are gone with it.
    _kept = null;
    final scope = (ref.watch(currentChurchIdProvider), ref.watch(uidProvider));
    final changed = _scope != null && _scope != scope;
    _scope = scope;
    _draft = Object();
    return ImportDraft(scopeChanged: changed);
  }

  (String?, String?)? _scope;

  /// Names the current draft: a caller that waited (on a sheet, a photo
  /// picker) checks it is still the same before acting.
  Object get draftKey => _draft;

  /// Whether [draft] is still the current one: work begun on an earlier
  /// draft is dropped.
  bool _isCurrent(Object draft) => ref.mounted && identical(draft, _draft);

  /// Reads [images] into rows, replacing the draft's. Kept while it reads,
  /// and its rows until the page is next left: the photos were counted,
  /// and the page left meanwhile shows them when opened again.
  Future<void> recognize(List<PhotoInput> images) async {
    final draft = _draft;
    _kept ??= ref.keepAlive();
    _reading++;
    state = state.copyWith(busy: true, clearError: true);
    try {
      final read = await ref.churchData.photos.recognize(serviceType, images);
      if (_isCurrent(draft)) load(read.rows, fromPhotos: true, calendarEvents: read.calendarEvents);
    } catch (e) {
      if (_isCurrent(draft)) fail(e);
    } finally {
      _reading--;
      if (_isCurrent(draft)) state = state.copyWith(busy: false);
    }
  }

  /// Photos being read, and what keeps this alive for them.
  int _reading = 0;
  KeepAliveLink? _kept;

  /// The page left: let go, unless photos are still being read; then once
  /// it is opened on their rows and left again.
  void _onLeft() {
    if (_reading > 0) return;
    _kept?.close();
    _kept = null;
  }

  /// No rows came, because of [error].
  void fail(Object error) => state = state.copyWith(error: error);

  /// What I arrange in this service: a 事工's 負責人 only its duties (#82).
  Arranges get arranges => ref.read(arrangesProvider(serviceType));

  /// [rows] as given, or for a 事工's 負責人 with only the duties it leads
  /// and no 特別活動: the rest of the day is not theirs to import.
  List<dynamic> _scoped(List<dynamic> rows) {
    final copy = jsonDecode(jsonEncode(rows)) as List<dynamic>;
    final arranges = this.arranges;
    if (arranges.all) return copy;
    return [
      for (final row in copy)
        if (row is Map)
          {
            for (final e in row.entries)
              if (e.key != 'events') e.key: e.value,
            if (row['duties'] is List)
              'duties': [
                for (final d in row['duties'] as List)
                  if (d is Map && d['role'] is String && arranges.has(d['role'] as String)) d,
              ],
          }
        else
          row,
    ];
  }

  /// Loads [rows] as new: who each name is is asked again. [fromPhotos]:
  /// read from photos rather than pasted.
  /// [calendarEvents]: the 行事曆活動 read off the same photos, each to be
  /// whose it is by default ([_defaultGroup]).
  void load(List<dynamic> rows, {bool fromPhotos = false, List<dynamic> calendarEvents = const []}) {
    final group = _defaultGroup;
    state = state.copyWith(
      // Never share the recognizer's response or a caller's list.
      rows: _scoped(fromPhotos ? mergeRepeats(rows) : rows),
      loaded: true,
      people: const {},
      clearError: true,
      fromPhotos: fromPhotos,
      keep: const {},
      applyOff: const {},
      events: [
        for (final json in fromPhotos ? calendarEvents : const [])
          if (ImportEvent.fromJson(json, group: group) case final e?) DraftEvent(e),
      ],
    );
  }

  /// Whose a photo's events are before the person picks: the church's when
  /// they may make that, else this service's, else one they may.
  String? get _defaultGroup => importEventGroup(
    ref.read(importEventGroupsProvider) ?? const [],
    serviceGroup: ServiceGroup(serviceType).key,
  )?.key;

  /// Event [index] as edited in its sheet. Ticked once it has a day: a
  /// person who filled it in means it.
  void editCalendarEvent(int index, ImportEvent event) {
    final events = state.events;
    if (index >= events.length) return;
    final old = events[index];
    state = state.copyWith(
      events: [
        for (final (i, e) in events.indexed)
          i == index ? DraftEvent(event, ticked: old.event.hasDate ? old.ticked : (event.hasDate ? true : null)) : e,
      ],
    );
  }

  /// Event [index] ticked or cleared.
  void tickCalendarEvent(int index, bool ticked) {
    final events = state.events;
    if (index >= events.length) return;
    state = state.copyWith(
      events: [for (final (i, e) in events.indexed) i == index ? DraftEvent(e.event, ticked: ticked) : e],
    );
  }

  /// 不匯入這個活動: event [index] leaves the list.
  void dropCalendarEvent(int index) {
    final events = state.events;
    if (index >= events.length) return;
    state = state.copyWith(events: [...events.take(index), ...events.skip(index + 1)]);
  }

  /// Puts [events] on the calendar, one by one, each only if its group is
  /// one I may make events for. The titles of those that did not get there.
  Future<List<String>> _createEvents(List<ImportEvent> events) async {
    final allowed = ref.read(importEventGroupsProvider) ?? const <String?>[];
    final calendar = ref.read(calendarActionsProvider);
    final failed = <String>[];
    for (final event in events) {
      final made = event.toCalendar();
      if (made == null || !(event.groups.isEmpty ? allowed.contains(null) : event.groups.every(allowed.contains))) {
        failed.add(event.title);
        continue;
      }
      try {
        await calendar.save(made, via: 'photo');
      } catch (_) {
        failed.add(event.title);
      }
    }
    return failed;
  }

  /// Loads pasted [text], which must be a JSON array.
  /// [text] may be an AI's whole reply: a ```json fence or a sentence
  /// around the array is left out.
  void paste(String text) {
    final start = text.indexOf('['), end = text.lastIndexOf(']');
    try {
      final rows = jsonDecode(start >= 0 && end > start ? text.substring(start, end + 1) : text);
      if (rows is! List) throw const FormatException();
      load(rows);
    } on FormatException catch (e) {
      fail(e);
    }
  }

  /// Replaces the rows with [rows], edited: who each name is stays.
  void edit(List<dynamic> rows) => state = state.copyWith(rows: _scoped(rows), clearError: true);

  /// Row [index] as it is now, changed by [change]; a row that is not an
  /// object (JSON pasted wrong) is left.
  void _change(int index, void Function(Map<String, dynamic> row) change) {
    final rows = state.rows;
    if (index >= rows.length || rows[index] is! Map) return;
    final row = Map<String, dynamic>.from(rows[index] as Map);
    change(row);
    edit([for (final (i, old) in rows.indexed) i == index ? row : old]);
  }

  /// [key]'s list in [row], a copy, empty when it has none.
  static List<dynamic> _list(Map<String, dynamic> row, String key) =>
      row[key] is List ? List<dynamic>.of(row[key] as List<dynamic>) : <dynamic>[];

  /// Puts [item] at [at] of [list], or after the rest when null.
  static void _put(List<dynamic> list, int? at, Object item) =>
      at == null || at >= list.length ? list.add(item) : list[at] = item;

  /// Row [index] is for [date].
  void setDate(int index, Day date) {
    final rows = state.rows;
    final old = index < rows.length && rows[index] is Map ? (rows[index] as Map)['date'] : null;
    _change(index, (row) => row['date'] = date.toString());
    // What was kept on that day stays kept on the day it moved to, unless
    // another row still has the old day.
    if (old is! String || old == date.toString()) return;
    final stays = [
      for (final (i, r) in rows.indexed)
        if (i != index && r is Map && r['date'] == old) r,
    ].isNotEmpty;
    if (stays) return;
    final from = Day.tryParse(old);
    if (from == null) return;
    state = state.copyWith(
      keep: {for (final k in state.keep) k.day == from ? ImportItem(date, k.kind, k.name) : k},
      applyOff: {for (final d in state.applyOff) d == from ? date : d},
    );
  }

  /// A kept [kind] item named [from] on row [index] is now named [to].
  void _rekey(int index, ImportItemKind kind, String? from, String to) {
    final rows = state.rows;
    final date = index < rows.length && rows[index] is Map ? (rows[index] as Map)['date'] : null;
    final day = date is String ? Day.tryParse(date) : null;
    if (day == null || from == null || from == to) return;
    state = state.copyWith(
      keep: {
        for (final k in state.keep) k.day == day && k.kind == kind && k.name == from ? ImportItem(day, kind, to) : k,
      },
    );
  }

  /// The [key] ('role' or 'name') of item [at] in [list] of row [index], if any.
  String? _oldName(int index, String list, int? at, String key) {
    final rows = state.rows;
    if (at == null || index >= rows.length || rows[index] is! Map) return null;
    final items = (rows[index] as Map)[list];
    if (items is! List || at >= items.length || items[at] is! Map) return null;
    final v = (items[at] as Map)[key];
    return v is String ? v : null;
  }

  /// Duty [at] of row [index] (null: a new one, last) is [role], served by
  /// [people], each trimmed, blank ones left out.
  void putDuty(int index, int? at, {required String role, required List<String> people}) {
    final was = _oldName(index, 'duties', at, 'role');
    _putDuty(index, at, role: role, people: people);
    _rekey(index, ImportItemKind.duty, was, role.trim());
  }

  void _putDuty(int index, int? at, {required String role, required List<String> people}) => _change(index, (row) {
    final duties = _list(row, 'duties');
    _put(duties, at, {
      'role': role.trim(),
      'people': [
        for (final p in people)
          if (p.trim().isNotEmpty) p.trim(),
      ],
    });
    row['duties'] = duties;
  });

  /// Takes duty [at] off row [index].
  void removeDuty(int index, int at) => _change(index, (row) => row['duties'] = _list(row, 'duties')..removeAt(at));

  /// 特別活動 [at] of row [index] (null: a new one, last) is [name] in
  /// [color]; none, the day's 每週主題.
  void putEvent(int index, int? at, {required String name, required int? color}) {
    final was = _oldName(index, 'events', at, 'name');
    _putEvent(index, at, name: name, color: color);
    _rekey(index, ImportItemKind.event, was, name.trim());
  }

  void _putEvent(int index, int? at, {required String name, required int? color}) => _change(index, (row) {
    final events = _list(row, 'events');
    _put(events, at, {'name': name.trim(), 'color': ?color});
    row['events'] = events;
  });

  /// Takes 特別活動 [at] off row [index].
  void removeEvent(int index, int at) => _change(index, (row) => row['events'] = _list(row, 'events')..removeAt(at));

  /// [items] kept as they are saved, or taken from the photo again.
  void setKept(Iterable<ImportItem> items, {required bool kept}) =>
      state = state.copyWith(keep: kept ? {...state.keep, ...items} : state.keep.difference(items.toSet()));

  /// A day with no meeting, or moved, written as the photo says
  /// ([apply]), or left alone again.
  void setApplyOff(Day day, {required bool apply}) =>
      state = state.copyWith(applyOff: apply ? {...state.applyOff, day} : state.applyOff.difference({day}));

  void choose(String name, ImportPersonChoice choice) =>
      state = state.copyWith(people: {...state.people, name: choice});

  /// [from] written as [to] wherever the rows have it: a name the person
  /// typed for one on the sheet. Who [to] is is asked as for any name.
  void rename(String from, String to) => edit([
    for (final row in state.rows)
      if (row case {'duties': final List<dynamic> duties})
        {
          for (final e in row.entries) e.key: e.value,
          'duties': [
            for (final duty in duties)
              if (duty case {
                'people': final List<dynamic> people,
              } when people.any((n) => n is String && n.trim() == from))
                {
                  for (final e in duty.entries) e.key: e.value,
                  'people': {
                    for (final name in people) name is String && name.trim() == from ? to : name,
                  }.toList(),
                }
              else
                duty,
          ],
        }
      else
        row,
  ]);

  /// Makes [name] one of the service's 同工 without an account (新增同工),
  /// as picking someone for a duty does, and puts them on the sheet's
  /// [name] so it stays listed as matched, open to change. Done once the
  /// church's list has them, the rows' [name] theirs: until then, busy, so
  /// nobody adds them twice.
  Future<void> addStaff(String name) {
    final draft = _draft;
    return _repair(() async {
      final uid = await ref.read(staffActionsProvider).add(name, ServiceGroup(serviceType));
      if (_isCurrent(draft)) choose(name, ImportPersonChoice.member(uid));
    });
  }

  /// The members [name] could be: same name, or close to it.
  List<Member> candidates(String name) {
    // The 同工 without an account too, as the plan matches them.
    final members = ref.read(staffProvider).value?.all ?? const <Member>[];
    final similar = similarMembers(name, members).map((m) => m.uid).toSet();
    return [
      for (final member in members)
        if (member.name.trim() == name || similar.contains(member.uid) || member.uid == state.people[name]?.uid) member,
    ];
  }

  Service get _service =>
      ref.read(servicesProvider).requireValue.byId(serviceType) ?? (throw StateError('No service $serviceType'));

  /// Admins: adds [role] to the service's duties.
  Future<void> addDuty(String role) => _repair(() {
    final before = _service;
    if (before.duties.contains(role)) return Future.value();
    return ref.read(churchWritesProvider).service(before, before.copyWith(duties: [...before.duties, role])).done;
  });

  /// Admins, once [shown] is applied: everyone it scheduled for one of the
  /// service's duties they were not on the list for is put on it, as
  /// picking them by hand does. A duty not in the settings puts nobody on.
  /// Answers with the undo, for the import's 復原.
  ({Future<void> done, Future<void> Function() undo}) _rememberDuties(ImportPlan shown) {
    final actions = ref.read(rosterActionsProvider);
    final duties = _service.duties;
    final added = [
      for (final q in shown.report.missingQualifications)
        if (duties.contains(q.role)) q,
    ];
    return (
      done: Future.wait([for (final q in added) actions.grantDuty(q.member, serviceType, q.role)]),
      undo: () => Future.wait([for (final q in added) actions.revokeDuty(q.member, serviceType, q.role)]),
    );
  }

  /// Admins: adds [event] to the service's common events.
  Future<void> addCommonEvent(EventTag event) => _repair(() {
    final before = _service;
    if (before.events.any((e) => e.name == event.name)) return Future.value();
    return ref.read(churchWritesProvider).service(before, before.copyWith(events: [...before.events, event])).done;
  });

  /// Rethrows a failure, unless the draft changed meanwhile.
  Future<void> _repair(Future<void> Function() write) async {
    if (state.busy) return;
    state = state.copyWith(busy: true);
    final draft = _draft;
    try {
      await write();
    } catch (_) {
      if (_isCurrent(draft)) rethrow;
    } finally {
      if (_isCurrent(draft)) state = state.copyWith(busy: false);
    }
  }

  /// Whether [shown] has no days to write, but is clear of what is wrong
  /// with them, and there are [ticked] events: only events are imported.
  static bool eventsOnly(ImportPlan shown, List<ImportEvent> ticked) =>
      shown.rosters.isEmpty && shown.report.badRows.isEmpty && shown.report.unresolved.isEmpty && ticked.isNotEmpty;

  /// Applies [shown], the preview the person saw, and the events they
  /// [ticked]: the days first, and only once they are written the events
  /// (the calendar's permission is checked for each; those that did not get
  /// there are listed). Admins also have the duties it scheduled people for
  /// remembered. Throws what [apply] does, a [CloudException] when the
  /// rosters changed since [shown].
  Future<ImportApplied> applyShown(ImportPlan shown, List<ImportEvent> ticked) async {
    final onlyEvents = eventsOnly(shown, ticked);
    final write = onlyEvents ? null : apply(shown);
    await write?.done;
    final failed = ticked.isEmpty ? const <String>[] : await _createEvents(ticked);
    Future<void> Function()? forget;
    if (!onlyEvents && (ref.read(meProvider).value?.editsServiceSettings ?? false)) {
      // Goes on after the page closes: one that fails only means a search
      // next time, so it is recorded, not shown.
      final telemetry = ref.read(telemetryProvider);
      final remembered = _rememberDuties(shown);
      unawaited(remembered.done.catchError((Object e, StackTrace s) => telemetry.recordError(e, s)));
      forget = remembered.undo;
    }
    return ImportApplied(
      days: shown.rosters.length,
      eventsMade: ticked.length - failed.length,
      eventsFailed: failed,
      eventsOnly: onlyEvents,
      undo: write == null
          ? null
          : () async {
              await write.undo();
              await forget?.call();
            },
    );
  }

  /// Applies [shown], the preview the person saw. If the rosters changed
  /// since, [CloudErrorCode.conflict]: the new difference must be seen first.
  ChurchWrite apply(ImportPlan shown) {
    final write = ref
        .read(rosterActionsProvider)
        .applyImport(
          serviceType,
          state.rows,
          people: state.people,
          keep: state.keep,
          applyOff: state.applyOff,
          preview: shown,
        );
    final telemetry = ref.read(telemetryProvider);
    final method = state.fromPhotos ? 'photo' : 'text';
    // Counted once written (GA4), by where the rows came from: photos go
    // through Gemini, which costs.
    return (
      done: write.done.then((_) => telemetry.logEvent('roster_import', {'method': method})),
      undo: write.undo,
    );
  }
}

final importSessionProvider = NotifierProvider.autoDispose.family<ImportSession, ImportDraft, String>(
  ImportSession.new,
);

/// The import of [serviceType]'s draft as it would be applied now, planned
/// again whenever the draft or the church's data changes. Null until rows
/// are loaded, or while what it reads is not loaded.
final importPlanProvider = Provider.autoDispose.family<ImportPlan?, String>((ref, serviceType) {
  final draft = ref.watch(importSessionProvider(serviceType));
  final ready = ref.watch(rosterEditingProvider(serviceType));
  if (!draft.loaded || !ready) return null;
  return ref
      .read(rosterActionsProvider)
      .previewImport(
        serviceType,
        draft.rows,
        people: draft.people,
        keep: draft.keep,
        applyOff: draft.applyOff,
        read: ref.watch,
      );
});

/// Whose events I may make ([ChurchGroup.key], null the church's) from an
/// import, as the calendar's new-event editor offers them; null when I may
/// make none, or the calendar is not connected or the groups not read: then
/// the import has no 活動 section.
final importEventGroupsProvider = Provider.autoDispose<List<String?>?>((ref) {
  final me = ref.watch(meProvider).value;
  final groups = ref.watch(churchGroupsProvider);
  final ready = ref.watch(calendarSettingsProvider.select((s) => s.value?.ready ?? false));
  if (me == null || groups == null || !ready || !me.makesEvents) return null;
  final keys = [for (final g in groups.eventGroupsOf(me)) g?.group.key];
  return keys.isEmpty ? null : keys;
});

/// One of a photo's events as the 活動 section shows it.
typedef ImportEventRow = ({int index, ImportEvent event, bool duplicate, bool checked});

/// [serviceType]'s draft events, with which are on the calendar already
/// (read from the months they fall in) and which are ticked: what the
/// person did, else as at first. Empty when the import has no 活動 section.
final importEventsProvider = Provider.autoDispose.family<List<ImportEventRow>, String>((ref, serviceType) {
  final draft = ref.watch(importSessionProvider(serviceType));
  if (draft.events.isEmpty || ref.watch(importEventGroupsProvider) == null) return const [];
  final months = {for (final e in draft.events) ...e.event.months};
  // Months not read yet count as having none; they are read again when they arrive.
  final existing = [
    for (final m in months) ...(ref.watch(calendarEventsProvider(m)).value ?? const <CalendarEvent>[]),
  ];
  return [
    for (final (i, e) in draft.events.indexed)
      (
        index: i,
        event: e.event,
        duplicate: e.event.onCalendar(existing),
        checked: e.ticked ?? e.event.checkedAtFirst(duplicate: e.event.onCalendar(existing)),
      ),
  ];
});
