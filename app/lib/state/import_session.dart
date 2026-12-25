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
import 'original_file.dart';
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

/// How far the write of a draft's preview got.
enum ImportWrite { writing, written }

/// What is being imported into one service before it is applied: the rows,
/// from photos or pasted JSON, as edited, merged into the days; who each
/// name is. It belongs to the church and account that opened it.
@immutable
class ImportDraft {
  const ImportDraft({
    this.rows = const ImportRows.empty(),
    this.read = const ImportRows.empty(),
    this.loaded = false,
    this.people = const {},
    this.busy = false,
    this.error,
    this.scopeChanged = false,
    this.fromPhotos = false,
    this.events = const [],
    this.keep = const {},
    this.scheduled = const {},
    this.applyOff = const {},
    this.answers = const {},
    this.photos = const [],
    this.original,
    this.added = const {},
    this.load = 0,
    this.write,
    this.photo,
    this.file,
    this.readingSince,
  });

  /// The rows in the documented JSON format, read.
  final ImportRows rows;

  /// [rows] as they were read, from photos or JSON, before any edit in the
  /// preview: what says whether a column or a day was blank altogether.
  final ImportRows read;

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
  /// its role as [rows] wrote it, or a 特別活動 by its name, in a day. Read
  /// as [kept].
  final Set<ImportItem> keep;

  /// [keep] as the duties are now answered.
  Set<ImportItem> get kept => _answered(keep);

  /// The duties of days the sheet leaves blank that the person ticked to be
  /// scheduled (照片上空白的服事項目), by their role as [rows] wrote it. Read as
  /// [scheduledNow].
  final Set<ImportItem> scheduled;

  /// [scheduled] as the duties are now answered.
  Set<ImportItem> get scheduledNow => _answered(scheduled);

  Set<ImportItem> _answered(Set<ImportItem> items) => {
    for (final k in items)
      if (k.kind != ImportItemKind.duty) k else if (roleOf(k.name) case final role?) ImportItem(k.day, k.kind, role),
  };

  /// What the duty [written] on the sheet is imported as; null: it is not
  /// ([notImported]), which no name is equal to, a blank one included.
  String? roleOf(String written) => switch (answers[written]) {
    null => written,
    notImported => null,
    final other => other,
  };

  /// Days with no meeting, or moved (#93), the person chose to write
  /// anyway: left alone otherwise.
  final Set<Day> applyOff;

  /// What each duty the service lacks was said to be, by the name [rows]
  /// wrote: one of the service's; as its own name, that it is added on these
  /// days only (只在這幾天加); or [notImported]. [rows] stay as written, so an
  /// answer can be changed or taken back.
  final Map<String, String> answers;

  /// Names added as 同工 while importing.
  final Set<String> added;

  /// The photos the rows were read from, to look at again. In memory only.
  final List<Uint8List> photos;

  /// The file the rows were read from, to look at again. In memory only;
  /// null: photos, or pasted.
  final ({String name, Uint8List bytes})? original;

  /// Which load of rows this is: a page tells one it came back to from one
  /// read since.
  final int load;

  /// [rows] as they are imported: each duty as [answers] has it.
  ImportRows get effective => answers.isEmpty ? rows : rows.withDutiesAs(answers);

  /// [read] with each duty as [answers] has it, row for row with [effective].
  ImportRows get effectiveRead => answers.isEmpty ? read : read.withDutiesAs(answers);

  /// These rows being imported, or imported; null: not yet, or it failed.
  final ImportWrite? write;

  /// Something not imported yet that leaving the page keeps.
  bool get hasDraft => loaded && write != ImportWrite.written && (!rows.isEmpty || events.isNotEmpty);

  /// The first photo being read, to show while it is: only until read.
  final Uint8List? photo;

  /// The name of the file being read, or last read or refused; null: photos.
  final String? file;

  /// When reading the photos or the file began.
  final DateTime? readingSince;

  /// Every name on the rows, trimmed.
  Set<String> get names => rows.names;

  ImportDraft copyWith({
    ImportRows? rows,
    ImportRows? read,
    bool? loaded,
    Map<String, ImportPersonChoice>? people,
    bool? busy,
    Object? error,
    bool clearError = false,
    bool? fromPhotos,
    List<DraftEvent>? events,
    Set<ImportItem>? keep,
    Set<ImportItem>? scheduled,
    Set<Day>? applyOff,
    Map<String, String>? answers,
    List<Uint8List>? photos,
    ({String name, Uint8List bytes})? Function()? original,
    Set<String>? added,
    int? load,
    ImportWrite? write,
    bool clearWrite = false,
    Uint8List? photo,
    String? Function()? file,
    DateTime? readingSince,
    bool clearReading = false,
  }) => ImportDraft(
    rows: rows ?? this.rows,
    read: read ?? this.read,
    loaded: loaded ?? this.loaded,
    people: people ?? this.people,
    busy: busy ?? this.busy,
    error: clearError ? null : error ?? this.error,
    scopeChanged: scopeChanged && !clearError && error == null,
    fromPhotos: fromPhotos ?? this.fromPhotos,
    events: events ?? this.events,
    keep: keep ?? this.keep,
    scheduled: scheduled ?? this.scheduled,
    applyOff: applyOff ?? this.applyOff,
    answers: answers ?? this.answers,
    photos: photos ?? this.photos,
    original: original == null ? this.original : original(),
    added: added ?? this.added,
    load: load ?? this.load,
    write: clearWrite ? null : write ?? this.write,
    photo: clearReading ? null : photo ?? this.photo,
    file: file == null ? this.file : file(),
    readingSince: clearReading ? null : readingSince ?? this.readingSince,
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

/// What makes an event of a photo the same one when the photo is read
/// again, and where it was to be made. Its notes too: two the person made
/// alike may differ by them alone.
typedef _EventKey = ({
  String churchId,
  String? uid,
  String title,
  DateTime start,
  DateTime end,
  String groups,
  String? notes,
});

_EventKey _eventKey(CalendarEvent e, WriteScope scope) => (
  churchId: scope.data.churchId,
  uid: scope.uid,
  title: e.title,
  start: e.start,
  end: e.end,
  groups: e.groups.join(','),
  notes: e.description,
);

/// The photo events that failed, to be sent under the same request when
/// imported again: the page closes after an import, and its draft with it.
class _UnansweredEvents {
  final _requests = <(_EventKey, NewEventRequest)>[];

  void addAll(Iterable<(_EventKey, NewEventRequest)> missed) => _requests.addAll(missed);

  NewEventRequest? take(_EventKey key) {
    final i = _requests.indexWhere((r) => r.$1 == key);
    return i < 0 ? null : _requests.removeAt(i).$2;
  }
}

final _unansweredEventsProvider = Provider<_UnansweredEvents>((_) => _UnansweredEvents());

/// One service's import, from rows to applying them. A change of church or
/// account starts over, and work begun before it (photos being read, a
/// settings change) never lands in the new draft.
class ImportSession extends Notifier<ImportDraft> {
  ImportSession(this.serviceType);

  final String serviceType;

  /// Which draft is current; work begun on an earlier one is dropped.
  Object _draft = Object();

  /// Which church and account this was built for.
  Object _built = Object();

  @override
  ImportDraft build() {
    ref.onCancel(_onLeft);
    // Signed out, or in another church: not the next person's to find.
    ref.onDispose(_closeOriginal);
    // Told here: onCancel may not read the state.
    listenSelf((_, next) {
      _holds = next.hasDraft;
      _scopeSaid = next.scopeChanged;
    });
    _holds = false;
    // Built again, the links made before are gone with it.
    _kept = null;
    _resumeNext = false;
    // A draft gone on with after my rights shrank: only what I still
    // arrange. A kept one hears of it when its page opens again.
    ref.listen(arrangesProvider(serviceType), (_, next) {
      if (next.any && !next.all && state.loaded) state = state.copyWith(rows: _scoped(state.rows, state.answers));
    });
    // Kept drafts too: not to be found again by the next account or church.
    ref.watch(accountEpochProvider);
    final scope = (ref.watch(currentChurchIdProvider), ref.watch(uidProvider));
    final changed = _scope != null && _scope != scope;
    _scope = scope;
    _draft = Object();
    _built = Object();
    // One change builds this twice, for the church and then for the epoch:
    // still to be said the second time.
    return ImportDraft(scopeChanged: changed || _scopeSaid);
  }

  /// The draft now says the church or account changed.
  bool _scopeSaid = false;

  (String?, String?)? _scope;

  /// Names the current draft: a caller that waited (on a sheet, a photo
  /// picker) checks it is still the same before acting.
  Object get draftKey => _draft;

  /// Whether [draft] is still the current one: work begun on an earlier
  /// draft is dropped.
  bool _isCurrent(Object draft) => ref.mounted && identical(draft, _draft);

  /// Starts over with an empty draft: nothing here is the import begun now.
  /// Work begun on the draft so far is dropped, its rows stay until others
  /// are loaded: another import is beginning.
  void supersede() {
    _draft = Object();
    state = state.copyWith(busy: false, clearReading: true, clearError: true);
  }

  /// Imported: nothing to keep once the page is left.
  void finish() {
    _finished = true;
    _closeOriginal();
    // Other photos being read need it still.
    if (_reading > 0) return;
    _kept?.close();
    _kept = null;
  }

  /// Whether the next page opened goes straight to the preview (繼續 on the
  /// toast), asked once.
  bool takeResume() {
    final resume = _resumeNext;
    _resumeNext = false;
    return resume;
  }

  void resumeNext() => _resumeNext = true;
  bool _resumeNext = false;
  bool _finished = false;

  /// Whether there is a draft ([ImportDraft.hasDraft]).
  bool _holds = false;

  /// Reads [images] into rows, replacing the draft's. Kept while it reads,
  /// and its rows until imported: the photos were counted, and the page
  /// left meanwhile shows them when opened again.
  /// With [file], [images] is that one file, by name: nothing to look at.
  Future<void> recognize(List<PhotoInput> images, {String? file}) async {
    final draft = _draft;
    _kept ??= ref.keepAlive();
    _reading++;
    final photos = [
      for (final image in file == null ? images : const <PhotoInput>[])
        // The same bytes, not a copy: the picture would be read again.
        _bytesOf(image),
    ];
    state = state.copyWith(
      busy: true,
      clearError: true,
      photo: photos.firstOrNull,
      file: () => file,
      readingSince: DateTime.now(),
    );
    try {
      final read = await ref.churchData.photos.recognize(serviceType, images);
      if (_isCurrent(draft)) {
        load(
          read.rows,
          fromPhotos: true,
          calendarEvents: read.calendarEvents,
          photos: photos,
          original: file == null ? null : (name: file, bytes: _bytesOf(images.single)),
        );
      }
    } catch (e) {
      if (_isCurrent(draft)) fail(e, file: file);
    } finally {
      _reading--;
      if (_isCurrent(draft)) state = state.copyWith(busy: false, clearReading: true);
    }
  }

  static Uint8List _bytesOf(PhotoInput image) => switch (image.bytes) {
    final Uint8List bytes => bytes,
    final bytes => Uint8List.fromList(bytes),
  };

  /// Photos being read, and what keeps this alive for them.
  int _reading = 0;
  KeepAliveLink? _kept;

  /// The page left: let go, unless photos are being read or there is a
  /// draft; kept, the page opened again goes on with it.
  void _onLeft() {
    _closeOriginal();
    if (_reading > 0 || (!_finished && _holds)) return;
    _kept?.close();
    _kept = null;
  }

  /// Opens the file the rows were read from (原檔). False: no app opens it.
  Future<bool> openOriginal(String title) async {
    final original = state.original;
    if (original == null) return false;
    final files = ref.read(originalFilesProvider);
    _opened = files;
    return files.open(original.name, original.bytes, title: title);
  }

  /// What has a copy of the file on the phone, once it was opened.
  OriginalFiles? _opened;

  void _closeOriginal() {
    unawaited(_opened?.clear());
    _opened = null;
  }

  /// No rows came, because of [error]; [file]: the name of the file it is
  /// about.
  void fail(Object error, {String? file}) => state = state.copyWith(error: error, file: () => file);

  /// What I arrange in this service: a 事工's 負責人 only its duties (#82).
  Arranges get arranges => ref.read(arrangesProvider(serviceType));

  /// [rows] as given, or for a 事工's 負責人 with only the duties it leads
  /// and no 特別活動: the rest of the day is not theirs to import.
  ImportRows _scoped(ImportRows rows, [Map<String, String> answers = const {}]) {
    final arranges = this.arranges;
    if (arranges.all) return rows;
    return rows.scopedTo((role) {
      final as = answers[role.trim()];
      // One not imported is judged by its own name, to stay for another answer.
      return arranges.has(as == null || as == notImported ? role : as);
    });
  }

  /// Loads [rows] as new: who each name is is asked again. [fromPhotos]:
  /// read from photos rather than pasted.
  /// [calendarEvents]: the 行事曆活動 read off the same photos, each to be
  /// whose it is by default ([_defaultGroup]).
  void load(
    List<dynamic> rows, {
    bool fromPhotos = false,
    List<dynamic> calendarEvents = const [],
    List<Uint8List> photos = const [],
    ({String name, Uint8List bytes})? original,
  }) {
    final group = _defaultGroup;
    _finished = false;
    _kept ??= ref.keepAlive();
    // Read as a copy: never shares the recognizer's response or a caller's list.
    final read = _scoped(
      ImportRows.parse(fromPhotos ? mergeRepeats(dutiesAsSet(rows, _duties)) : dutiesAsSet(rows, _duties)),
    );
    state = state.copyWith(
      rows: read,
      read: read,
      loaded: true,
      people: const {},
      clearError: true,
      fromPhotos: fromPhotos,
      keep: const {},
      scheduled: const {},
      applyOff: const {},
      answers: const {},
      photos: photos,
      original: () => original,
      added: const {},
      load: state.load + 1,
      clearWrite: true,
      events: [
        for (final event in mergeRepeatedEvents([
          for (final json in fromPhotos ? calendarEvents : const []) ?ImportEvent.fromJson(json, group: group),
        ]))
          DraftEvent(event),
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
  /// one I may make events for, and only while I am in [scope], the church
  /// the photo was read for. The titles of those that did not get there.
  Future<List<String>> _createEvents(List<ImportEvent> events, WriteScope scope) async {
    final allowed = ref.read(importEventGroupsProvider) ?? const <String?>[];
    final calendar = ref.read(calendarActionsProvider);
    final unanswered = ref.read(_unansweredEventsProvider);
    final missed = <(_EventKey, NewEventRequest)>[];
    final failed = <String>[];
    for (final event in events) {
      final made = event.toCalendar();
      if (made == null ||
          !scope.holds ||
          !(event.groups.isEmpty ? allowed.contains(null) : event.groups.every(allowed.contains))) {
        failed.add(event.title);
        continue;
      }
      // One that failed before may have been made, its answer lost.
      final key = _eventKey(made, scope);
      final request = unanswered.take(key) ?? NewEventRequest();
      try {
        await calendar.save(made, request: request, via: 'photo');
      } catch (_) {
        failed.add(event.title);
        missed.add((key, request));
      }
    }
    // Only now: two the person made alike are two events.
    unanswered.addAll(missed);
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
  void edit(List<dynamic> rows) {
    final before = jsonEncode(state.rows.toJson());
    _rewrite(ImportRows.parse(dutiesAsSet(rows, _duties)));
    // Changed in the JSON, they are read anew.
    if (jsonEncode(state.rows.toJson()) != before) state = state.copyWith(read: state.rows);
  }

  /// [_set], for a change that may take duties off a day: each takes its
  /// unticking with it, so no later answer lands on it. One only renamed
  /// where it stands, its names as they were, stays unticked.
  void _rewrite(ImportRows rows) {
    var before = state.rows;
    _set(rows);
    final after = state.rows;
    before = _moveWithDates(before, after);
    List<({String role, List<String> names})> on(ImportRows rows, Day day) => [
      for (final row in rows.items)
        if (row.date == day) ...row.read,
    ];
    Set<ImportItem> carried(Set<ImportItem> items) {
      final out = <ImportItem>{};
      for (final k in items) {
        final old = on(before, k.day), now = on(after, k.day);
        final was = {for (final d in old) d.role}, has = {for (final d in now) d.role};
        // Not one of the sheet's, or there still.
        if (k.kind != ImportItemKind.duty || !was.contains(k.name) || has.contains(k.name)) {
          out.add(k);
          continue;
        }
        for (final (i, d) in old.indexed) {
          if (d.role == k.name && i < now.length && !was.contains(now[i].role) && listEquals(now[i].names, d.names)) {
            out.add(ImportItem(k.day, k.kind, now[i].role));
          }
        }
      }
      return out;
    }

    state = state.copyWith(keep: carried(state.keep), scheduled: carried(state.scheduled));
  }

  /// What was kept or ticked on a day goes with it to another date, when the
  /// date is all that changed of it, as edited in the JSON. All at once: days
  /// may trade dates. Answers with [before] dated that way, to compare by day.
  ImportRows _moveWithDates(ImportRows before, ImportRows after) {
    if (before.items.length != after.items.length) return before;
    bool same(ImportRow a, ImportRow b) =>
        a.read.length == b.read.length &&
        a.read.indexed.every((d) => d.$2.role == b.read[d.$1].role && listEquals(d.$2.names, b.read[d.$1].names));
    // A date on two rows says nothing of which is meant.
    bool alone(ImportRows rows, Day day) => rows.items.where((r) => r.date == day).length == 1;
    final moves = <Day, Day>{};
    var dated = before;
    for (final (i, old) in before.items.indexed) {
      final from = old.date, to = after.items[i].date;
      if (from == null || to == null || from == to || !same(old, after.items[i])) continue;
      if (!alone(before, from) || !alone(after, to)) continue;
      moves[from] = to;
      dated = dated.withDate(i, to);
    }
    if (moves.isNotEmpty) {
      state = state.copyWith(
        keep: {for (final k in state.keep) ImportItem(moves[k.day] ?? k.day, k.kind, k.name)},
        scheduled: {for (final k in state.scheduled) ImportItem(moves[k.day] ?? k.day, k.kind, k.name)},
        applyOff: {for (final d in state.applyOff) moves[d] ?? d},
      );
    }
    return dated;
  }

  /// The service's duties as set; none before they are read.
  List<String> get _duties => ref.read(servicesProvider).value?.byId(serviceType)?.duties ?? const [];

  /// The service lacks [from]: it is [to], one of its duties, on every day
  /// that has it ([to] the same: only on these days). [from] is a name the
  /// sheet wrote, or one an earlier answer gave, gone from the service since:
  /// then all the sheet's names answered so are answered again. Answers with
  /// how many days, and the undo, refused once it was answered again.
  ({int days, Future<void> Function() undo}) answerDuty(String from, String to) {
    final before = state.answers;
    final written = before.containsKey(from)
        ? {from}
        : {
            for (final row in state.rows.items)
              for (final d in row.read)
                if (state.roleOf(d.role) == from) d.role,
          };
    final days = state.rows.items.where((row) => row.read.any((d) => written.contains(d.role))).length;
    // [from] too when it stays: said, and not to be asked about again.
    final next = {...before, for (final name in written) name: to, if (to == from) from: to};
    state = state.copyWith(answers: next, clearError: true);
    final draft = _draft;
    return (
      days: days,
      undo: () async {
        if (!_isCurrent(draft) || !identical(state.answers, next)) {
          throw const CloudException(CloudErrorCode.conflict);
        }
        state = state.copyWith(answers: before);
      },
    );
  }

  void _set(ImportRows rows) => state = state.copyWith(rows: _scoped(rows, state.answers), clearError: true);

  /// Row [index] is for [date].
  void setDate(int index, Day date) {
    final rows = state.rows;
    final old = index < rows.items.length ? rows.items[index].rawDate : null;
    final next = rows.withDate(index, date);
    if (!identical(rows, next)) _set(next);
    // What was kept on that day stays kept on the day it moved to, unless
    // another row still has the old day.
    if (old is! String || old == date.toString()) return;
    final stays = [
      for (final (i, r) in rows.items.indexed)
        if (i != index && r.rawDate == old) r,
    ].isNotEmpty;
    if (stays) return;
    final from = Day.tryParse(old);
    if (from == null) return;
    state = state.copyWith(
      keep: {for (final k in state.keep) k.day == from ? ImportItem(date, k.kind, k.name) : k},
      scheduled: {for (final k in state.scheduled) k.day == from ? ImportItem(date, k.kind, k.name) : k},
      applyOff: {for (final d in state.applyOff) d == from ? date : d},
    );
  }

  /// Everything of [day] ticked again, what is not imported too, so that no
  /// later answer finds it unticked.
  void tickDay(Day day) => state = state.copyWith(
    keep: {
      for (final k in state.keep)
        if (k.day != day) k,
    },
  );

  /// A kept [kind] item named [from] on row [index] is now named [to].
  void _rekey(int index, ImportItemKind kind, String? from, String to) {
    final rows = state.rows;
    final day = index < rows.items.length ? rows.items[index].date : null;
    if (day == null || from == null || from == to) return;
    bool isFrom(ImportItem k) =>
        k.day == day && k.kind == kind && (kind == ImportItemKind.duty ? state.roleOf(k.name) : k.name) == from;
    Set<ImportItem> renamed(Set<ImportItem> items) => {
      for (final k in items) isFrom(k) ? ImportItem(day, kind, to) : k,
    };
    state = state.copyWith(keep: renamed(state.keep), scheduled: renamed(state.scheduled));
  }

  /// Duty [at] of row [index] (null: a new one, last) is [role], served by
  /// [people], each trimmed, blank ones left out.
  void putDuty(int index, int? at, {required String role, required List<String> people}) {
    final rows = state.effective;
    role = dutyAsSet(role, _duties);
    final was = at == null || index >= rows.items.length ? null : rows.items[index].duties?.elementAtOrNull(at)?.role;
    final name = role.trim();
    // Put there by hand, it takes the place of the one of that name left out,
    // unticking and all, and is asked about again: it would not show.
    final hidden = state.answers[name] == notImported;
    var written = state.rows;
    if (hidden) {
      written = written.withoutDutiesNamed(index, name);
      final day = index < written.items.length ? written.items[index].date : null;
      Set<ImportItem> without(Set<ImportItem> items) => {
        for (final k in items)
          if (k.day != day || k.kind != ImportItemKind.duty || k.name != name) k,
      };
      state = state.copyWith(keep: without(state.keep), scheduled: without(state.scheduled));
    }
    _rekey(index, ImportItemKind.duty, was, name);
    // Saved with nobody, it is a duty of the day, not a blank cell.
    final put = people.any((p) => p.trim().isNotEmpty) ? people : const [undecidedWord];
    _rewrite(written.withShownDuty(index, at, role: role, people: put, answers: state.answers));
    if (hidden) state = state.copyWith(answers: {...state.answers}..remove(name));
  }

  /// Takes duty [at] off row [index].
  void removeDuty(int index, int at) => _rewrite(state.rows.withoutShownDuty(index, at, state.answers));

  /// 特別活動 [at] of row [index] (null: a new one, last) is [name] in
  /// [color]; none, the day's 每週主題.
  void putEvent(int index, int? at, {required String name, required int? color}) {
    final rows = state.rows;
    final was = at == null || index >= rows.items.length ? null : rows.items[index].events?.elementAtOrNull(at)?.name;
    _rekey(index, ImportItemKind.event, was, name.trim());
    _set(state.rows.withEvent(index, at, name: name, color: color));
  }

  /// Takes 特別活動 [at] off row [index].
  void removeEvent(int index, int at) => _set(state.rows.withoutEvent(index, at));

  /// [items] kept as they are saved, or taken from the photo again.
  void setKept(Iterable<ImportItem> items, {required bool kept}) {
    var keep = state.keep;
    for (final item in items) {
      bool isItem(ImportItem k) =>
          k.day == item.day &&
          k.kind == item.kind &&
          (k.kind == ImportItemKind.duty ? state.roleOf(k.name) : k.name) == item.name;
      if (!kept) {
        keep = {
          for (final k in keep)
            if (!isItem(k)) k,
        };
        continue;
      }
      // By what the sheet wrote there, so another answer takes it along.
      final written = {
        if (item.kind == ImportItemKind.duty)
          for (final row in state.rows.items)
            if (row.date == item.day)
              for (final d in row.read)
                if (state.roleOf(d.role) == item.name) d.role,
      };
      keep = {
        ...keep,
        if (written.isEmpty) item else for (final name in written) ImportItem(item.day, item.kind, name),
      };
    }
    state = state.copyWith(keep: keep);
  }

  /// Of [of], days the sheet leaves [role] blank, it is scheduled on [days]
  /// and no other. Days not among them keep what was ticked.
  void schedule(String role, Set<Day> days, {required Iterable<Day> of}) {
    // By what the sheet wrote there, as [setKept] keeps.
    Set<String> written(Day day) => {
      for (final row in state.rows.items)
        if (row.date == day)
          for (final d in row.read)
            if (state.roleOf(d.role) == role) d.role,
    };
    state = state.copyWith(
      scheduled: {
        for (final k in state.scheduled)
          if (state.roleOf(k.name) != role || !of.contains(k.day)) k,
        for (final day in days)
          for (final name in written(day)) ImportItem(day, ImportItemKind.duty, name),
      },
    );
  }

  /// A day with no meeting, or moved, written as the photo says
  /// ([apply]), or left alone again.
  void setApplyOff(Day day, {required bool apply}) =>
      state = state.copyWith(applyOff: apply ? {...state.applyOff, day} : state.applyOff.difference({day}));

  void choose(String name, ImportPersonChoice choice) =>
      state = state.copyWith(people: {...state.people, name: choice});

  /// [choose], with the undo, refused once [name] was chosen again.
  Future<void> Function() chooseWithUndo(String name, ImportPersonChoice choice) {
    final before = state.people[name];
    choose(name, choice);
    final draft = _draft;
    return () async {
      if (!_isCurrent(draft) || !identical(state.people[name], choice)) {
        throw const CloudException(CloudErrorCode.conflict);
      }
      state = state.copyWith(people: {...state.people}..remove(name));
      if (before != null) choose(name, before);
    };
  }

  /// [from] written as [to] wherever the rows have it: a name the person
  /// typed for one on the sheet. Who [to] is is asked as for any name.
  void rename(String from, String to) => _set(state.rows.renamed(from, to));

  /// Makes [name] one of the service's 同工 without an account (新增同工),
  /// as picking someone for a duty does, and puts them on the sheet's
  /// [name] so it stays listed as matched, open to change. Done once the
  /// church's list has them, the rows' [name] theirs: until then, busy, so
  /// nobody adds them twice.
  Future<void> addStaff(String name) {
    final draft = _draft;
    return _repair(() async {
      final uid = await ref.read(staffActionsProvider).add(name, ServiceGroup(serviceType));
      if (!_isCurrent(draft)) return;
      choose(name, ImportPersonChoice.member(uid));
      state = state.copyWith(added: {...state.added, name});
    });
  }

  /// The members [name] could be, as [report] matched it, and the one
  /// chosen for it.
  List<Member> candidates(String name, ImportReport? report) {
    // The 同工 without an account too, as the plan matches them.
    final members = ref.read(staffProvider).value?.all ?? const <Member>[];
    final suggested = {for (final m in report?.suggested[name] ?? const <Member>[]) m.uid};
    return [
      for (final member in members)
        if (suggested.contains(member.uid) || member.uid == state.people[name]?.uid) member,
    ];
  }

  Service get _service =>
      ref.read(servicesProvider).requireValue.byId(serviceType) ?? (throw StateError('No service $serviceType'));

  /// Admins: adds [role] to the service's duties. Shown at once, saved in
  /// the background: the import goes on meanwhile. Null when it is there.
  ChurchWrite? addDuty(String role) {
    final before = _service;
    if (before.duties.contains(role)) return null;
    final write = ref.read(churchWritesProvider).service(before, before.copyWith(duties: [...before.duties, role]));
    // One of the service's now: no longer answered as another.
    final answer = state.answers[role];
    if (answer != null) state = state.copyWith(answers: {...state.answers}..remove(role));
    final draft = _draft;
    return (
      done: write.done,
      undo: () async {
        await write.undo();
        if (answer != null && _isCurrent(draft)) state = state.copyWith(answers: {...state.answers, role: answer});
      },
    );
  }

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
  ///
  /// The draft says how far it got, and is finished with once written, page
  /// or no page; another loaded meanwhile is left alone.
  Future<ImportApplied> applyShown(ImportPlan shown, List<ImportEvent> ticked) async {
    final built = _built;
    final load = state.load;
    bool same() => ref.mounted && identical(built, _built) && state.load == load;
    state = state.copyWith(write: ImportWrite.writing);
    try {
      final applied = await _writeShown(shown, ticked);
      if (same()) {
        state = state.copyWith(write: ImportWrite.written);
        finish();
      }
      return applied;
    } catch (_) {
      if (same()) state = state.copyWith(clearWrite: true);
      rethrow;
    }
  }

  Future<ImportApplied> _writeShown(ImportPlan shown, List<ImportEvent> ticked) async {
    final scope = ref.read(churchWritesProvider).scope();
    final onlyEvents = eventsOnly(shown, ticked);
    final write = onlyEvents ? null : apply(shown);
    await write?.done;
    final failed = ticked.isEmpty ? const <String>[] : await _createEvents(ticked, scope);
    Future<void> Function()? forget;
    // Only in the church it was imported into.
    if (!onlyEvents && scope.holds && (ref.read(meProvider).value?.editsServiceSettings ?? false)) {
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
              if (scope.holds) await forget?.call();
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
          state.effective,
          people: state.people,
          keep: state.kept,
          scheduled: state.scheduledNow,
          asRead: state.effectiveRead,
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
        draft.effective,
        people: draft.people,
        keep: draft.kept,
        scheduled: draft.scheduledNow,
        asRead: draft.effectiveRead,
        applyOff: draft.applyOff,
        read: ref.watch,
      );
});

/// Whose events I may make ([ChurchGroup.key], null the church's) from an
/// import, as the calendar's new-event editor offers them; null when I may
/// make none, or the calendar's settings or the groups are not read: then
/// the import has no 活動 section.
final importEventGroupsProvider = Provider.autoDispose<List<String?>?>((ref) {
  final me = ref.watch(meProvider).value;
  final groups = ref.watch(churchGroupsProvider);
  final settingsRead = ref.watch(calendarSettingsReadProvider);
  if (me == null || groups == null || !settingsRead) return null;
  if (!me.makesEvents(ref.watch(currentServiceIdsProvider))) return null;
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
