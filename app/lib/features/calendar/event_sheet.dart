import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'dart:async' show unawaited;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/design/components.dart';
import '../../core/design/linked_text.dart';
import '../../core/dates.dart';
import '../../core/design/tokens.dart';
import '../../data/backend.dart' show WarmUp;
import '../../domain/day.dart';
import '../../domain/event_description.dart';
import '../../domain/event_times.dart';
import '../../domain/event_writes.dart';
import '../../domain/past_events.dart';
import '../../domain/models.dart';
import '../../domain/photo_events.dart';
import '../../domain/text.dart' show characterCount, matchesSearch;
import '../../l10n/app_localizations.dart';
import '../../state/calendar.dart';
import '../../state/calendar_months.dart' show calendarOutOfDate;
import '../../state/church_writes.dart';
import '../../state/providers.dart';
import '../common/church_toast.dart';
import '../common/time_zones.dart';
import '../rosters/event_roster_screen.dart';
import 'calendar_screen.dart' show eventWhen;

/// Read-only details, for people who cannot edit the calendar, with the
/// event's roster.
Future<void> showEventDetail(BuildContext context, CalendarEvent e, {bool editInGoogle = false}) {
  final l10n = L10n.of(context);
  final screen = context;
  final fmt = DateFormat.MMMEd();
  final time = DateFormat.Hm();
  return showAppSheet<void>(
    context,
    // Scrolls: a long description is longer than the tallest sheet.
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.l),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.title, style: AppText.title3),
                  const SizedBox(height: Space.s),
                  Text(
                    switch (e) {
                      _ when e.allDay && e.lastDay == e.day => '${fmt.format(e.start)} ${l10n.calAllDay}',
                      _ when e.allDay => '${fmt.format(e.start)} – ${fmt.format(e.lastDay.midnight)}',
                      _ when e.lastDay == e.day =>
                        '${fmt.format(e.start)} ${time.format(e.start)}–${time.format(e.end)}',
                      _ =>
                        '${fmt.format(e.start)} ${time.format(e.start)} – ${fmt.format(e.end)} ${time.format(e.end)}',
                    },
                    style: AppText.body,
                  ),
                  if (!e.allDay) const ChurchClockNotice(padding: EdgeInsets.only(top: Space.xs)),
                  // A group's event says whose it is (#84); one of a group
                  // since deleted, nothing.
                  if (e.groups.isNotEmpty)
                    Consumer(
                      builder: (context, ref, _) => switch (eventGroupNames(ref, e.groups, l10n.listSeparator)) {
                        final name? => Padding(
                          padding: const EdgeInsets.only(top: Space.xs),
                          child: Text(
                            l10n.eventOfGroup(name),
                            style: AppText.body.copyWith(color: AppColors.of(context).secondaryLabel),
                          ),
                        ),
                        null => const SizedBox.shrink(),
                      },
                    ),
                  if (e.location != null && e.location!.isNotEmpty) ...[
                    const SizedBox(height: Space.xs),
                    // An address to copy, or a meeting's link to open.
                    SelectionArea(
                      child: LinkedText(
                        e.location!,
                        style: AppText.body.copyWith(color: AppColors.of(context).secondaryLabel),
                      ),
                    ),
                  ],
                  // One the viewer would edit, but Google keeps its own
                  // rules for (a birthday): where to change it instead.
                  if (editInGoogle) ...[
                    const SizedBox(height: Space.s),
                    Text(
                      l10n.calGoogleOnly,
                      style: AppText.footnote.copyWith(color: AppColors.of(context).secondaryLabel),
                    ),
                  ],
                ],
              ),
            ),
            // Above the description, which may run long.
            EventRosterRow(
              event: e,
              onOpen: () {
                Navigator.pop(context);
                openEventRoster(screen, e);
              },
            ),
            if (e.description case final d? when plainDescription(d).isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.l),
                // Held to select and copy; its links open with a tap.
                child: SelectionArea(child: LinkedText(plainDescription(d), style: AppText.callout)),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Opens the editor for [event] (null for a new one) and saves through the
/// backend. A new event starts on [day] when one is picked, else today in
/// this month or the month's first, and is [group]'s when that is one I
/// may make (from that group's page); else the church's for admins and
/// 行政; else, a 負責人 with more than one to pick, the group I gave my last
/// new event to, in 屬於 to change; asked whose only the first time (#84,
/// 2026-12-06: before, always asked).
/// Deleting offers 復原, which creates the event again.
Future<void> editEvent(
  BuildContext context,
  WidgetRef ref,
  CalendarEvent? event, {
  required DateTime month,
  Day? day,
  String? group,
}) async {
  // What is written here goes to this church, whichever is open by then.
  final church = ref.read(churchWritesProvider).scope();
  // Saving goes through the backend; start it while the editor is open.
  ref.read(backendProvider).warmUp(WarmUp.calendarWrite);
  final l10n = L10n.of(context);
  final today = ref.read(todayProvider);
  final initialDay =
      event?.start ??
      (day != null
          ? day.midnight
          : month.year == today.year && month.month == today.month
          ? today.midnight
          : month);
  var previous = event;
  final groups = eventGroupChoices(ref, l10n);
  // Per person per church, on this device like the calendar's filter.
  final prefs = ref.read(prefsProvider);
  final lastKey = 'new_event_group/${ref.read(currentChurchIdProvider)}/${ref.read(uidProvider)}';
  final List<String> initialGroups;
  // Picked in the question before the form, which is as by hand in it.
  var asked = false;
  if (event != null) {
    initialGroups = event.groups;
  } else if (groups.isEmpty) {
    // Groups not read yet, or none mine: not given to the church unasked.
    return;
  } else if (newEventGroup([for (final g in groups) g.key], from: group, last: prefs.getString(lastKey))
      case (
            :final key,
          )?) {
    initialGroups = [?key];
  } else {
    final picked = await pickOne(
      context,
      title: l10n.calNewEventGroup,
      options: groups,
      label: (g) => g.label,
      opens: true,
    );
    if (picked == null || !context.mounted) return;
    initialGroups = [?picked.key];
    asked = true;
  }
  final calendarData = ref.read(churchDataProvider)?.calendar;
  var result = await showAppSheet<_EditResult>(
    context,
    expand: true,
    builder: (_) => _EventEditor(
      event: event,
      initialDay: initialDay,
      thisYear: today.year,
      groups: groups,
      initialGroups: initialGroups,
      pastEvents: event == null ? calendarData?.pastEvents : null,
      // Added from a group's page, it is that group's.
      keepsGroups: group != null || asked,
    ),
  );
  if (result?.duplicate == true && context.mounted) {
    // A copy is a new draft, not a write to the original or its roster.
    previous = null;
    final draft = result!.event!;
    result = await showAppSheet<_EditResult>(
      context,
      expand: true,
      builder: (_) => _EventEditor(
        event: draft,
        initialDay: draft.start,
        thisYear: today.year,
        groups: groups,
        initialGroups: draft.groups,
      ),
    );
  }
  if (result == null || !context.mounted) return;
  // Said over whatever page is there: this one may be left before it is
  // answered, or before 重試.
  final feedback = Navigator.of(context, rootNavigator: true).context;
  final calendar = ref.read(calendarActionsProvider);
  final edited = result.event;
  final deleting = result.delete && event != null && !result.openRoster;
  // Asked once: 重試 sends the same again. A copy (複製) is a new event:
  // previous is null, nothing to ask.
  final RecurScope scope;
  if (deleting) {
    final asked = await askRecurScope(context, ref, event, deleting: true);
    if (asked == null) return;
    scope = asked;
  } else if (edited != null && previous != null) {
    final asked = await askRecurScope(context, ref, previous, after: edited.groups);
    if (asked == null) return;
    scope = asked;
  } else {
    scope = RecurScope.thisDay;
  }
  final openRoster = result.openRoster;
  final request = NewEventRequest();
  Future<void> send(CalendarPlace place) async {
    // Not once signed out, or in another church with this page gone.
    bool told() => context.mounted || place.scope.holds;
    try {
      place.scope.check();
      if (deleting) {
        final undo = await calendar.delete(event, scope: scope);
        if (feedback.mounted && told()) {
          showChurchToast(place.scope, feedback, l10n.calDeleted(event.title), onUndo: undo);
        }
        return;
      }
      // Saved before its roster opens: that keeps what was changed here, and
      // a new event needs its id.
      final saved = edited == null
          ? event
          : await calendar.save(edited, previous: previous, scope: scope, request: request);
      // The next new event starts on the group this one went to.
      if (event == null && edited?.group != null) await prefs.setString(lastKey, edited!.group!);
      if (openRoster && context.mounted) {
        if (saved != null && place.scope.holds) openEventRoster(context, saved);
      } else if (edited != null && feedback.mounted && told()) {
        showToast(feedback, l10n.calSaved);
      }
    } catch (e) {
      if (!feedback.mounted || !told()) return;
      final outOfDate = calendarOutOfDate(e);
      final failed = outOfDate ? l10n.calOutOfDate : l10n.saveFailed;
      void retry() {
        if (calendar.isAt(place)) {
          unawaited(send(place));
        } else if (feedback.mounted && told()) {
          showToast(feedback, failed);
        }
      }

      // Sent again only where it was written.
      showChurchToast(place.scope, feedback, failed, onRetry: calendar.isAt(place) && !outOfDate ? retry : null);
    }
  }

  if (context.mounted) await send((scope: church, calendar: calendar.place().calendar));
}

/// Which of a recurring [event]'s days a save or a [deleting] reaches
/// (重複活動的套用範圍, as Google 日曆 asks): 這項活動, 這項活動和後續活動
/// or 所有活動, from below on iPhone. Null when closed without one. Only
/// a day of a recurring event asks, and only of someone who may write the
/// series as the day's group says it is, and as it would be, [after] (null:
/// left as it is); everyone else, and a single event, gets the day alone,
/// unasked (the backend judges it again). The series' first day is not
/// offered 這項活動和後續活動 ([CalendarEvent.firstOfSeries]).
Future<RecurScope?> askRecurScope(
  BuildContext context,
  WidgetRef ref,
  CalendarEvent event, {
  List<String>? after,
  bool deleting = false,
}) async {
  final me = ref.read(meProvider).value;
  if (me == null || event.recurringEventId == null) return RecurScope.thisDay;
  final asked = recurScope(me, RecurScope.all, event.groups, deleting ? null : after ?? event.groups);
  if (asked == RecurScope.thisDay) return RecurScope.thisDay;
  final l10n = L10n.of(context);
  // Not on the series' first day, as in Google 日曆: nothing before it to keep.
  final options = [RecurScope.thisDay, if (!event.firstOfSeries) RecurScope.following, RecurScope.all];
  String label(RecurScope s) => switch ((s, deleting)) {
    (RecurScope.thisDay, false) => l10n.calRecurThis,
    (RecurScope.following, false) => l10n.calRecurFollowing,
    (RecurScope.all, false) => l10n.calRecurAll,
    (RecurScope.thisDay, true) => l10n.calRecurDeleteThis,
    (RecurScope.following, true) => l10n.calRecurDeleteFollowing,
    (RecurScope.all, true) => l10n.calRecurDeleteAll,
  };
  if (Theme.of(context).platform != TargetPlatform.iOS) {
    return pickOne(
      context,
      title: deleting ? l10n.calRecurDeleteTitle : l10n.calRecurSaveTitle,
      options: options,
      label: label,
    );
  }
  // An action sheet with no title, as Apple's Calendar asks.
  return showCupertinoModalPopup<RecurScope>(
    context: context,
    builder: (context) => CupertinoActionSheet(
      actions: [
        for (final o in options)
          CupertinoActionSheetAction(
            isDestructiveAction: deleting,
            onPressed: () => Navigator.pop(context, o),
            child: Text(label(o)),
          ),
      ],
      cancelButton: CupertinoActionSheetAction(
        onPressed: () => Navigator.pop(context),
        child: Text(l10n.cancel),
      ),
    ),
  );
}

/// Whose I may make an event (#84): admins and 行政 the church's or any
/// group's, the church's first; a 負責人 only their groups'.
List<EventGroupChoice> eventGroupChoices(WidgetRef ref, L10n l10n) {
  final me = ref.read(meProvider).value;
  final groups = ref.read(churchGroupsProvider);
  if (me == null || groups == null) return const [];
  return [
    for (final g in groups.eventGroupsOf(me)) (key: g?.group.key, label: g?.name ?? l10n.wholeChurch),
  ];
}

/// The name of the group whose event this is ([ChurchGroup.key]), or null
/// for one no longer there.
String? eventGroupName(WidgetRef ref, String group) => ref.watch(churchGroupsProvider)?.byKey(group)?.name;

/// The names of the groups [keys] it is, joined by [separator], those since
/// deleted left out; null when none is left.
String? eventGroupNames(WidgetRef ref, List<String> keys, String separator) {
  final names = [
    for (final k in keys) ?eventGroupName(ref, k),
  ];
  return names.isEmpty ? null : names.join(separator);
}

/// What the person did with an event read off a roster's photo, in its
/// sheet: [event] changed, or [drop] (不匯入這個活動).
typedef ImportEventEdit = ({ImportEvent? event, bool drop});

/// Opens [event], read off a photo, in the event editor: name, 整天, start,
/// end and 屬於, no color, location or roster. Changed saves nothing to the
/// calendar; the result goes back to the import. Null when closed as it was.
Future<ImportEventEdit?> editImportEvent(BuildContext context, WidgetRef ref, ImportEvent event) async {
  final l10n = L10n.of(context);
  final today = ref.read(todayProvider);
  final result = await showAppSheet<_EditResult>(
    context,
    expand: true,
    builder: (_) => _EventEditor(
      // No day read: the editor starts on today, which the person sees.
      event: event.toCalendar() ?? event.copyWith(day: today).toCalendar(),
      initialDay: today.midnight,
      thisYear: today.year,
      groups: eventGroupChoices(ref, l10n),
      initialGroups: event.groups,
      importing: true,
    ),
  );
  if (result == null) return null;
  if (result.delete) return (event: null, drop: true);
  final edited = result.event;
  return edited == null ? null : (event: event.withCalendar(edited), drop: false);
}

class _EditResult {
  const _EditResult({this.event, this.delete = false, this.openRoster = false, this.duplicate = false});

  final CalendarEvent? event;
  final bool delete;
  final bool duplicate;

  /// Leave the editor for the event's roster, saving [event] first when
  /// it was changed.
  final bool openRoster;
}

/// Whose an event may be, for its editor: the church's (key null) and the
/// groups the person may give it to, each with its name.
typedef EventGroupChoice = ({String? key, String label});

class _EventEditor extends StatefulWidget {
  const _EventEditor({
    required this.event,
    required this.initialDay,
    required this.thisYear,
    required this.groups,
    required this.initialGroups,
    this.importing = false,
    this.pastEvents,
    this.keepsGroups = false,
  });

  /// For a new event only: reads the ones it can start from
  /// ([CalendarData.pastEvents]).
  final Future<List<CalendarEvent>> Function()? pastEvents;

  /// 屬於 is not taken from a past event.
  final bool keepsGroups;

  /// An event read off a photo, to be imported: no color, location,
  /// description, roster or copy, and 不匯入這個活動 for deleting.
  final bool importing;

  final CalendarEvent? event;
  final DateTime initialDay;

  /// Whose it may be (#84); the row opens them only with a choice to make.
  final List<EventGroupChoice> groups;
  final List<String> initialGroups;

  /// Dates in this year are shown without it.
  final int thisYear;

  @override
  State<_EventEditor> createState() => _EventEditorState();
}

class _EventEditorState extends State<_EventEditor> with SingleTickerProviderStateMixin {
  late final _title = TextEditingController(text: widget.event?.title ?? '');
  final _titleFocus = FocusNode();

  /// Set by 安排服事 pressed with no name yet: the name's border in the
  /// error color, until a character is typed.
  bool _nameMissing = false;

  /// One small shake of the name field as it is marked.
  late final _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 360));
  late final _location = TextEditingController(text: widget.event?.location ?? '');
  // As the details show it: one written on Google's web page is HTML.
  late final _description = TextEditingController(text: plainDescription(widget.event?.description ?? ''));
  late EventTimes _times = EventTimes.of(widget.event, initialDay: widget.initialDay);
  late List<String> _groups = widget.initialGroups;

  /// The picker open under 屬於, 開始 or 結束, at most one, as in the
  /// iPhone's Calendar: it opens in place, with the keyboard put away.
  _Picker? _open;

  /// One key each: one shared would carry a picker's turned wheels over to
  /// the next one opened.
  final _pickerKeys = {for (final p in _Picker.values) p: GlobalKey()};

  /// Whether the event was under a day long when the end's wheels opened:
  /// then the end time picks its day by the start. Decided once, so turning
  /// a two-day event's end past the start's time does not cut it to one.
  bool _endWithinDay = true;

  /// The events a new one can start from, asked for once, when the name
  /// first has two characters; none until they are here, or if they cannot
  /// be.
  List<CalendarEvent> _past = const [];
  bool _pastAsked = false;

  /// The name as last typed, not counting a Chinese or Japanese one still
  /// being composed (注音, kana).
  late String _typed = _title.text;

  /// A past event was picked and the name not changed since.
  bool _picked = false;

  /// What was changed by hand: a past event picked leaves it.
  final _byHand = <EventField>{};

  void _nameTyped() {
    final value = _title.value;
    // Android's keyboards keep a whole English or Korean word composing:
    // only a name with 漢字, kana or 注音 waits for it.
    if (value.composing.isValid && !value.composing.isCollapsed && _composedScripts.hasMatch(value.text)) return;
    if (value.text == _typed) return;
    setState(() {
      _typed = value.text;
      _picked = false;
    });
    if (characterCount(_typed.trim()) >= 2) unawaited(_readPast());
  }

  Future<void> _readPast() async {
    final read = widget.pastEvents;
    if (read == null || _pastAsked) return;
    _pastAsked = true;
    try {
      final past = await read();
      if (mounted) setState(() => _past = past);
    } catch (_) {
      // Only a help: a backend without it (calendarPast) or out of reach
      // leaves the form as it is.
    }
  }

  void _startFrom(CalendarEvent past) {
    final start = startFrom(
      past,
      times: _times,
      location: _location.text,
      description: _description.text,
      groups: _groups,
      initialGroups: widget.initialGroups,
      choosable: widget.keepsGroups ? null : {for (final g in widget.groups) g.key},
      edited: _byHand,
    );
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _picked = true;
      _typed = past.title;
      _title.text = past.title;
      _nameMissing = false;
      _open = null;
      _times = start.times;
      _location.text = start.location;
      _description.text = start.description;
      _groups = start.groups;
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _titleFocus.dispose();
    _shake.dispose();
    _location.dispose();
    _description.dispose();
    super.dispose();
  }

  static TimeOfDay _wheel(ClockTime t) => TimeOfDay(hour: t.hour, minute: t.minute);

  static ClockTime _clock(TimeOfDay t) => (hour: t.hour, minute: t.minute);

  /// Opens [picker], or closes it when open. The keyboard goes, so the
  /// picker and the rows below it stay in sight.
  void _toggle(_Picker picker) {
    FocusScope.of(context).unfocus();
    setState(() {
      _open = _open == picker ? null : picker;
      if (_open == _Picker.endTime) _endWithinDay = _times.withinDay;
    });
    // Scrolled up into sight when it opens below the fold.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final opened = _pickerKeys[_open]?.currentContext;
      if (opened == null || !mounted) return;
      Scrollable.ensureVisible(
        opened,
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  /// Asks for the groups in a dialog; what 完成 closes with is the event's.
  Future<void> _pickGroups() async {
    _closePicker();
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await showDialog<List<String>>(
      context: context,
      builder: (_) => EventGroupsDialog(choices: widget.groups, initial: _groups),
    );
    if (picked == null || !mounted || listEquals(picked, _groups)) return;
    _byHand.add(EventField.group);
    setState(() => _groups = picked);
  }

  /// The 屬於 row's value: the names ticked, in the order ticked; from three,
  /// the first and how many in all, as the calendar's filter says it.
  String _groupsSummary(L10n l10n) {
    final names = [
      for (final k in _groups.isEmpty ? <String?>[null] : _groups)
        ?widget.groups.where((g) => g.key == k).firstOrNull?.label,
    ];
    return names.length < 3
        ? names.join(l10n.listSeparator)
        : l10n.calFilterSummary(names.first, names.length, names.length - 1);
  }

  /// A field being typed in closes the picker.
  void _closePicker() {
    if (_open != null) setState(() => _open = null);
  }

  /// The event as edited.
  CalendarEvent get _edited => CalendarEvent(
    id: widget.event?.id,
    title: _title.text.trim(),
    start: _times.start,
    end: _times.end,
    allDay: _times.allDay,
    location: _location.text.trim().isEmpty ? null : _location.text.trim(),
    description: _description.text.trim(),
    recurringEventId: widget.event?.recurringEventId,
    originalStart: widget.event?.originalStart,
    groups: _groups,
  );

  void _save() {
    if (!_savable) return;
    // Nothing changed on a recurring event: nothing to write, nothing to ask.
    if (widget.event?.recurringEventId != null && !_changed) {
      Navigator.pop(context, const _EditResult());
      return;
    }
    Navigator.pop(context, _EditResult(event: _edited));
  }

  /// The event as it was when the editor opened: for a new one, its
  /// defaults.
  late final CalendarEvent _opened;

  @override
  void initState() {
    super.initState();
    _opened = _edited;
    if (widget.pastEvents != null) _title.addListener(_nameTyped);
    // Not autofocus: the list drops the name when it scrolls far off, and
    // building it again would bring the keyboard back over a picker.
    if (widget.event?.id == null && !widget.importing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _titleFocus.requestFocus();
      });
    }
  }

  /// Whether [_edited] differs from [_opened] in anything the editor sets.
  /// A copy (複製) counts from the start: it is lost unless saved.
  bool get _changed {
    if (!widget.importing) {
      if (widget.event case final e? when e.id == null) return true;
    }
    final edited = _edited;
    final e = _opened;
    return edited.title != e.title ||
        edited.start != e.start ||
        edited.end != e.end ||
        edited.allDay != e.allDay ||
        (edited.location ?? '') != (e.location ?? '') ||
        (edited.description ?? '') != (e.description ?? '') ||
        !listEquals(edited.groups, e.groups);
  }

  /// Whether [_edited] can be saved.
  bool get _savable => _title.text.trim().isNotEmpty && _times.valid;

  /// To the roster, saving what was changed here first: a new event's
  /// roster needs its id. Without a name yet, back to the name instead:
  /// the cursor in it, its border marked, a shake, and the screen reader
  /// says why; nothing written on the page and no vibration.
  void _openRoster() {
    if (_title.text.trim().isEmpty) {
      _askName();
      return;
    }
    // The times cannot be picked wrong; still, no edit is dropped.
    if (!_savable) return;
    Navigator.pop(context, _EditResult(event: _changed ? _edited : null, openRoster: true));
  }

  void _askName() {
    setState(() {
      _nameMissing = true;
      _open = null;
    });
    // Focused already, its keyboard may have been put away.
    if (_titleFocus.hasFocus) {
      SystemChannels.textInput.invokeMethod<void>('TextInput.show');
    } else {
      _titleFocus.requestFocus();
    }
    if (!MediaQuery.disableAnimationsOf(context)) _shake.forward(from: 0);
    SemanticsService.sendAnnouncement(View.of(context), L10n.of(context).eventNameFirst, Directionality.of(context));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final like = _picked ? const <CalendarEvent>[] : similarEvents(_past, _typed);
    return UnsavedChanges(
      changed: () => _changed,
      child: Column(
        children: [
          SheetBar(
            title: widget.event?.id == null && !widget.importing ? l10n.calNewEvent : l10n.calEditEvent,
            actions: [
              SecondaryButton(label: l10n.save, onPressed: _savable ? _save : null),
            ],
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom + Space.l),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.s),
                  child: AnimatedBuilder(
                    animation: _shake,
                    // Side to side, settling: three swings within 8 points.
                    builder: (context, child) => Transform.translate(
                      offset: Offset(math.sin(_shake.value * math.pi * 6) * 8 * (1 - _shake.value), 0),
                      child: child,
                    ),
                    child: TextField(
                      controller: _title,
                      focusNode: _titleFocus,
                      onTap: _closePicker,
                      decoration: InputDecoration(
                        hintText: l10n.calTitle,
                        enabledBorder: _nameMissing ? Theme.of(context).inputDecorationTheme.errorBorder : null,
                        focusedBorder: _nameMissing ? Theme.of(context).inputDecorationTheme.errorBorder : null,
                      ),
                      onChanged: (_) => setState(() => _nameMissing = false),
                    ),
                  ),
                ),
                if (like.isNotEmpty)
                  ListSection(
                    header: l10n.calPastEvents,
                    children: [
                      for (final e in like)
                        ListRow(
                          title: e.title,
                          subtitle: _pastLine(l10n, e),
                          subtitleLines: 1,
                          chevron: false,
                          onTap: () => _startFrom(e),
                        ),
                    ],
                  ),
                ListSection(
                  children: [
                    SwitchRow(
                      title: l10n.calAllDay,
                      value: _times.allDay,
                      onChanged: (v) => setState(() {
                        _byHand.add(EventField.times);
                        _times = _times.withAllDay(v);
                        if (v && (_open == _Picker.startTime || _open == _Picker.endTime)) _open = null;
                      }),
                    ),
                    _WhenRow(
                      title: l10n.calStart,
                      thisYear: widget.thisYear,
                      day: _times.startDay,
                      time: _times.allDay ? null : _wheel(_times.startTime),
                      dayOpen: _open == _Picker.startDay,
                      timeOpen: _open == _Picker.startTime,
                      onDay: () => _toggle(_Picker.startDay),
                      onTime: () => _toggle(_Picker.startTime),
                    ),
                    if (_open == _Picker.startDay)
                      _DayPicker(
                        opened: _pickerKeys[_Picker.startDay]!,
                        key: const ValueKey(_Picker.startDay),
                        day: _times.startDay,
                        first: DateTime.utc(_times.startDay.year - 1),
                        onPicked: (d) => setState(() {
                          _times = _times.moveStart(d, _times.startTime);
                          _open = null;
                        }),
                      ),
                    if (_open == _Picker.startTime)
                      _TimeWheels(
                        opened: _pickerKeys[_Picker.startTime]!,
                        key: const ValueKey(_Picker.startTime),
                        time: _wheel(_times.startTime),
                        onChanged: (t) => setState(() {
                          _byHand.add(EventField.times);
                          _times = _times.moveStart(_times.startDay, _clock(t));
                        }),
                      ),
                    _WhenRow(
                      title: l10n.calEnd,
                      thisYear: widget.thisYear,
                      day: _times.endDay,
                      time: _times.allDay ? null : _wheel(_times.endTime),
                      dayOpen: _open == _Picker.endDay,
                      timeOpen: _open == _Picker.endTime,
                      onDay: () => _toggle(_Picker.endDay),
                      onTime: () => _toggle(_Picker.endTime),
                    ),
                    if (_open == _Picker.endDay)
                      _DayPicker(
                        opened: _pickerKeys[_Picker.endDay]!,
                        key: const ValueKey(_Picker.endDay),
                        day: _times.endDay,
                        first: _times.startDay,
                        onPicked: (d) => setState(() {
                          // How many days it lasts.
                          _byHand.add(EventField.times);
                          _times = _times.moveEndDay(d);
                          _open = null;
                        }),
                      ),
                    if (_open == _Picker.endTime)
                      _TimeWheels(
                        opened: _pickerKeys[_Picker.endTime]!,
                        key: const ValueKey(_Picker.endTime),
                        time: _wheel(_times.endTime),
                        onChanged: (t) => setState(() {
                          _byHand.add(EventField.times);
                          _times = _times.setEndTime(_clock(t), wasWithinDay: _endWithinDay);
                        }),
                      ),
                  ],
                ),
                if (!_times.allDay) const ChurchClockNotice(),
                if (!widget.importing) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Space.m),
                    child: TextField(
                      controller: _location,
                      onTap: _closePicker,
                      onChanged: (_) => _byHand.add(EventField.location),
                      decoration: InputDecoration(hintText: l10n.calLocation),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.s),
                    child: TextField(
                      controller: _description,
                      onTap: _closePicker,
                      onChanged: (_) => _byHand.add(EventField.description),
                      decoration: InputDecoration(hintText: l10n.calDescription),
                      keyboardType: TextInputType.multiline,
                      minLines: 2,
                      maxLines: 6,
                    ),
                  ),
                ],
                // Its choices open in a dialog (EventGroupsDialog): a sheet
                // over the sheet lost track of the event.
                ListSection(
                  children: [
                    // Said with one to give it to as well: whose it is
                    // tells who else may change it.
                    if (widget.groups.isNotEmpty) ...[
                      Consumer(
                        builder: (context, ref, _) => ListRow(
                          title: l10n.eventGroup,
                          value: _groupsSummary(l10n),
                          // As the event's bar on the month.
                          valueDot: ref.watch(groupColorsProvider).colorOfGroups(_groups),
                          chevron: false,
                          onTap: widget.groups.length > 1 ? _pickGroups : null,
                        ),
                      ),
                    ],
                  ],
                ),
                // Last of the fields, the times above it: the name's keyboard
                // leaves them in sight as the editor opens.
                if (!widget.importing) EventRosterRow(event: _edited, onOpen: _openRoster),
                if (widget.importing)
                  ListSection(
                    children: [
                      ListRow(
                        title: l10n.importSkipEvent,
                        destructive: true,
                        onTap: () => Navigator.pop(context, const _EditResult(delete: true)),
                      ),
                    ],
                  )
                else if (widget.event?.id != null)
                  ListSection(
                    children: [
                      ListRow(
                        title: l10n.calDuplicate,
                        tinted: true,
                        onTap: _savable
                            ? () => Navigator.pop(context, _EditResult(event: _edited.anew, duplicate: true))
                            : null,
                      ),
                      ListRow(
                        title: l10n.calDelete,
                        destructive: true,
                        onTap: () => Navigator.pop(context, const _EditResult(delete: true)),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

final _composedScripts = RegExp(
  r'[\p{Script=Han}\p{Script=Hiragana}\p{Script=Katakana}\p{Script=Bopomofo}]',
  unicode: true,
);

/// A past event's line under its name: the day it was on, when and where.
String _pastLine(L10n l10n, CalendarEvent e) {
  final date = DateFormat.yMMMd();
  final time = DateFormat.Hm();
  final String when;
  if (e.lastDay == e.day) {
    when = '${date.format(e.start)} ${eventWhen(l10n, e)}';
  } else {
    // Over several days, as the calendar's list says it, with the year.
    final end = shortMonthDay(l10n);
    when = e.allDay
        ? '${date.format(e.start)} – ${end.format(e.lastDay.midnight)}'
        : '${date.format(e.start)} ${time.format(e.start)} – ${end.format(e.end)} ${time.format(e.end)}';
  }
  return [when, if (e.location case final place? when place.isNotEmpty) place].join(l10n.dotSeparator);
}

/// 開始 or 結束: its day, and its time unless the event is all day, each
/// tapped to change.
class _WhenRow extends StatelessWidget {
  const _WhenRow({
    required this.title,
    required this.thisYear,
    required this.day,
    required this.time,
    required this.dayOpen,
    required this.timeOpen,
    required this.onDay,
    required this.onTime,
  });

  final String title;
  final int thisYear;
  final DateTime day;
  final TimeOfDay? time;

  /// Whose picker is open under the row: that one is in the accent color.
  final bool dayOpen;
  final bool timeOpen;
  final VoidCallback onDay;
  final VoidCallback onTime;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final style = AppText.body.copyWith(color: c.label);
    final date = (day.year == thisYear ? DateFormat.MMMEd() : DateFormat.yMMMEd()).format(day);
    final tap = Space.minTap(Theme.of(context).platform);
    // A pill a line of text tall, as the iPhone's Calendar has, so the row
    // is as tall as any other; it takes taps the row's whole height.
    // Every time as wide as the widest a time gets, so 開始's and 結束's
    // pills line up: right-aligned, their dates' edges meet too.
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    );
    var timeWidth = 0.0;
    for (final t in const [
      TimeOfDay(hour: 10, minute: 58),
      TimeOfDay(hour: 22, minute: 58),
      TimeOfDay(hour: 12, minute: 0),
      TimeOfDay(hour: 0, minute: 0),
    ]) {
      painter
        ..text = TextSpan(text: t.format(context), style: DefaultTextStyle.of(context).style.merge(style))
        ..layout();
      if (painter.width > timeWidth) timeWidth = painter.width;
    }
    painter.dispose();
    Widget chip(String text, bool open, VoidCallback onTap, {double? width}) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: tap),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Material(
            color: c.fill,
            borderRadius: BorderRadius.circular(Radii.s),
            child: InkWell(
              borderRadius: BorderRadius.circular(Radii.s),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.s, vertical: 6),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: width ?? 0),
                  child: Text(
                    text,
                    textAlign: TextAlign.center,
                    style: open ? style.copyWith(color: c.accent) : style,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    // Taller than other rows, so 開始's and 結束's pills are apart; the
    // title centered beside them. No length under 結束: the
    // times tell it, as on the iPhone's Calendar (2026-12-02).
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.m),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _whenRowHeight),
        child: Row(
          children: [
            Text(title, style: AppText.body),
            const SizedBox(width: Space.s),
            // With large text the time goes under the day.
            Expanded(
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: Space.xs,
                children: [
                  chip(date, dayOpen, onDay),
                  if (time != null) chip(time!.format(context), timeOpen, onTime, width: timeWidth),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _Picker { startDay, startTime, endDay, endTime }

/// 開始's and 結束's rows' height.
const _whenRowHeight = 52.0;

/// A month to pick a day from, in place under its row: one tap picks it.
/// Typing a date is not offered: 10/18/2026 reads the other way in some
/// places.
class _DayPicker extends StatelessWidget {
  const _DayPicker({super.key, required this.opened, required this.day, required this.first, required this.onPicked});

  /// Where the editor finds the open picker, to scroll it into sight.
  final GlobalKey opened;
  final DateTime day;

  /// The first day that can be picked: for 結束, the start day.
  final DateTime first;
  final ValueChanged<DateTime> onPicked;

  @override
  Widget build(BuildContext context) => DayCalendar(
    key: opened,
    initial: day,
    first: first,
    last: DateTime.utc(day.year + 2, 12, 31),
    onPicked: onPicked,
  );
}

/// Wheels for the hour and minute, in place under their row, as on the
/// iPhone; the time changes as they turn. Minutes go in fives, unless the
/// time was between them when the wheels opened: decided once, as the wheel
/// keeps its place, not its minute, when the step changes.
class _TimeWheels extends StatefulWidget {
  const _TimeWheels({super.key, required this.opened, required this.time, required this.onChanged});

  /// Where the editor finds the open picker, to scroll it into sight.
  final GlobalKey opened;
  final TimeOfDay time;
  final ValueChanged<TimeOfDay> onChanged;

  @override
  State<_TimeWheels> createState() => _TimeWheelsState();
}

class _TimeWheelsState extends State<_TimeWheels> {
  late final _step = widget.time.minute % 5 == 0 ? 5 : 1;

  @override
  Widget build(BuildContext context) => SizedBox(
    key: widget.opened,
    // The iPhone's own wheels' height.
    height: 216,
    child: CupertinoDatePicker(
      mode: CupertinoDatePickerMode.time,
      initialDateTime: DateTime(2000, 1, 1, widget.time.hour, widget.time.minute),
      minuteInterval: _step,
      use24hFormat: MediaQuery.alwaysUse24HourFormatOf(context),
      onDateTimeChanged: (d) => widget.onChanged(TimeOfDay(hour: d.hour, minute: d.minute)),
    ),
  );
}

/// [groups] with [key] ticked or unticked in 屬於 (#87): the church's (null)
/// stands alone, so ticking it clears the rest and ticking a group takes it
/// off; at most [maxEventGroups]. Unticking the last one leaves the
/// church's when that is among the choices ([churchOffered]), else nothing
/// changes.
List<String> toggleEventGroup(List<String> groups, String? key, {required bool churchOffered}) {
  if (key == null) return const [];
  if (groups.contains(key)) {
    final left = [...groups]..remove(key);
    return left.isEmpty && !churchOffered ? groups : left;
  }
  return groups.length >= maxEventGroups ? groups : [...groups, key];
}

/// The dialog 屬於 opens (#87): a search box, the church's first, then the
/// 聚會, 事工 and 小組 among [choices], each row ticked or not. 完成 closes
/// with the groups ticked in the order ticked (keys of [initial] that are not
/// among the choices stay, as a group since deleted or not mine); 取消 or
/// outside closes with none. Not allowed to finish with nothing ticked.
class EventGroupsDialog extends StatefulWidget {
  const EventGroupsDialog({super.key, required this.choices, required this.initial});

  final List<EventGroupChoice> choices;
  final List<String> initial;

  @override
  State<EventGroupsDialog> createState() => _EventGroupsDialogState();
}

class _EventGroupsDialogState extends State<EventGroupsDialog> {
  late List<String> _groups = widget.initial;
  String _query = '';

  bool get _churchOffered => widget.choices.any((g) => g.key == null);

  bool _on(String? key) => key == null ? _groups.isEmpty : _groups.contains(key);

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final shown = [
      for (final g in widget.choices)
        if (matchesSearch(g.label, _query)) g,
    ];
    Widget section(String? header, List<EventGroupChoice> rows) => ListSection(
      header: header,
      children: [
        for (final g in rows)
          ListRow(
            title: g.label,
            selected: _on(g.key),
            onTap: () => setState(() => _groups = toggleEventGroup(_groups, g.key, churchOffered: _churchOffered)),
          ),
      ],
    );
    List<EventGroupChoice> of(String prefix) => [
      for (final g in shown)
        if (g.key?.startsWith(prefix) ?? false) g,
    ];
    final church = [
      for (final g in shown)
        if (g.key == null) g,
    ];
    final sections = [
      if (church.isNotEmpty) section(null, church),
      if (of('service:').isNotEmpty) section(l10n.servicesTitle, of('service:')),
      if (of('ministry:').isNotEmpty) section(l10n.ministries, of('ministry:')),
      if (of('small:').isNotEmpty) section(l10n.smallGroups, of('small:')),
    ];
    return Dialog(
      backgroundColor: c.background,
      insetPadding: const EdgeInsets.symmetric(horizontal: Space.l, vertical: Space.xl),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420, maxHeight: 640),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.m, Space.m, Space.m, Space.xs),
              child: Text(l10n.eventGroup, style: AppText.headline, textAlign: TextAlign.center),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.m),
              child: SearchField(onChanged: (v) => setState(() => _query = v)),
            ),
            Flexible(
              child: ListView(shrinkWrap: true, children: sections),
            ),
            Padding(
              padding: const EdgeInsets.all(Space.s),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
                  TextButton(
                    onPressed: _groups.isEmpty && !_churchOffered ? null : () => Navigator.pop(context, _groups),
                    child: Text(l10n.done),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
