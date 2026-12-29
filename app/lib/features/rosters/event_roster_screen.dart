import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../domain/day.dart';
import '../../domain/event_roster.dart';
import '../../domain/models.dart';
import '../../domain/roster_edit.dart';
import '../../l10n/app_localizations.dart';
import '../../state/providers.dart';
import '../../state/session.dart';
import '../../state/roster_actions.dart';
import '../calendar/calendar_screen.dart';
import '../common/errors.dart';
import 'roster_text_pane.dart';
import 'duty_picking.dart';
import 'editable_roster.dart';
import 'event_staff.dart';
import 'format.dart';
import 'future_changes.dart';
import 'roster_card.dart';
import '../common/saving_indicator.dart';
import 'roster_note.dart';
import 'roster_text.dart';

/// The days an event's roster is on, as its heading says them.
String eventDaysLabel(L10n l10n, Roster r, Day today) => r.lastDay == r.day
    ? dayLabel(l10n, r.day, today)
    : '${dayLabel(l10n, r.day, today)} – ${dayLabel(l10n, r.lastDay, today)}';

/// The saved roster of calendar event [eventId], if it has one on or after
/// today.
///
/// Written anew rather than kept as the 1.0.5 store build had it: patched
/// on iOS, that build's code here ran another page's closure on the event's
/// ID and crashed (Crashlytics, 2026-11-21). A patch runs code it changes
/// itself.
final _eventRosterProvider = Provider.autoDispose.family<Roster?, String>((ref, eventId) {
  final id = Roster.idForEvent(eventId);
  return ref.watch(savedRostersProvider.select((v) => _withId(v.value, id)));
});

Roster? _withId(List<Roster>? rosters, String id) {
  for (final r in rosters ?? const <Roster>[]) {
    if (r.id == id) return r;
  }
  return null;
}

/// The roles a new roster for a day of a recurring event starts with: the
/// latest earlier day's (預設沿用上一次). Read once, from every event's
/// roster; none for a one-off event.
final _seriesRolesProvider = FutureProvider.autoDispose.family<List<String>, CalendarEvent>((ref, e) async {
  if (e.recurringEventId == null) return const [];
  return previousInSeries(e, await ref.churchData.eventRosters());
});

/// Opens [e]'s roster, which [e] lets the page start before it is saved.
void openEventRoster(BuildContext context, CalendarEvent e) =>
    GoRouter.of(context).push('/rosters/event/${e.id}', extra: e);

/// The row on a calendar event to its roster: 安排服事 for those who may
/// arrange it, with how many serve once it has a roster, a new event not
/// yet saved too; for everyone else 服事表 and how many serve, to look.
/// With only 同工 on it (加同工), 同工 and how many, for both.
/// Nothing once the event is over: only rosters still to come are loaded.
/// [onOpen] opens it, closing the sheet first; null while it cannot.
class EventRosterRow extends ConsumerWidget {
  const EventRosterRow({super.key, required this.event, required this.onOpen});

  final CalendarEvent event;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final id = event.id;
    final roster = id == null ? null : ref.watch(_eventRosterProvider(id));
    // All of it or none: admins, 行政 and the event's group's 負責人. An
    // event's roster is not arranged by duty (Member.arrangesEvent).
    final arranges = ref.watch(eventArrangesProvider(eventGroupsKey(event.groups))).any;
    if (roster == null) {
      final ended = eventDays(event).last.isBefore(ref.watch(todayProvider));
      if (ended || !arranges) return const SizedBox.shrink();
    }
    final people = {
      for (final d in roster?.duties ?? const <Duty>[]) ...d.people,
    };
    return ListSection(
      children: [
        ListRow(
          title: roster != null && hasOnlyEventStaff(roster)
              ? l10n.groupStaff
              : arranges
              ? l10n.arrangeEventRoster
              : l10n.eventRoster,
          leading: Icon(arranges ? Symbols.person_add_alt_rounded : Symbols.people_rounded),
          value: roster == null ? null : l10n.eventRosterPeople(people.length),
          onTap: onOpen,
        ),
      ],
    );
  }
}

/// A calendar event's roster (活動的服事表). Everyone can look; admins and
/// roster editors arrange it like a service's day: pick people per duty,
/// add duties, or copy them from another event (沿用). The first change
/// saves it. Opened with no [event] (a push, 我的服事, a reload of the
/// page) it shows the saved roster only.
class EventRosterScreen extends ConsumerWidget {
  const EventRosterScreen({super.key, required this.eventId, this.event});

  final String eventId;
  final CalendarEvent? event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final today = ref.watch(todayProvider);
    final rosters = ref.watch(savedRostersProvider);
    final saved = ref.watch(_eventRosterProvider(eventId));
    final e = event;
    final calendarId = ref.watch(calendarSettingsProvider.select((s) => s.value?.calendarId));
    final roles = e == null ? const <String>[] : ref.watch(_seriesRolesProvider(e)).value ?? const <String>[];
    final roster =
        saved ??
        (e != null && e.id == eventId
            ? eventRoster(
                e,
                duties: [for (final r in roles) Duty(role: r)],
                calendarId: calendarId,
              )
            : null);
    final led = ref.watch(eventArrangesProvider(eventGroupsKey(roster?.forEvent?.groups ?? const [])));
    final canEdit = led.any;
    final whole = led.all;
    // What editing reads, loaded: the buttons to start wait for it, as a
    // write before then fails rather than guess.
    final ready = canEdit && ref.watch(eventEditingProvider);
    final services = ref.watch(servicesProvider).value?.services ?? const <Service>[];
    final actions = ref.read(rosterActionsProvider);
    final addable = roster == null ? const <String>[] : addableDuties(roster, eventDutySuggestions(services), led);
    return Scaffold(
      appBar: AppBar(
        title: Text(roster?.forEvent?.title ?? ''),
        actions: savingActions([
          // 複製文字: the whole of it, for whoever can look. Not before what
          // is saved is read: the draft meanwhile has nobody on it.
          if (rosters.hasValue && roster != null && !roster.noService && roster.duties.isNotEmpty)
            IconButton(
              tooltip: l10n.rosterCopyText,
              icon: const Icon(Symbols.content_copy_rounded),
              onPressed: () async {
                final telemetry = ref.read(telemetryProvider);
                final copied = await copyRosterText(
                  context,
                  rosterText(
                    l10n,
                    name: roster.forEvent!.title,
                    days: [roster],
                    arranges: const Arranges.all(),
                    today: today,
                  ),
                );
                if (copied) telemetry.logEvent('share', {'content_type': 'roster_text', 'method': 'copy'});
              },
            ),
        ]),
      ),
      body: switch (rosters) {
        AsyncValue(hasError: true, hasValue: false) => ErrorRetry(
          message: l10n.loadFailed,
          onRetry: () => ref.invalidate(savedRostersProvider),
        ),
        _ when roster != null => ListView(
          padding: const EdgeInsets.only(bottom: Space.xl),
          children: [
            if (canEdit)
              EditableRoster(
                roster: roster,
                title: eventDaysLabel(l10n, roster, today),
                arranges: led,
                onAddDuty: whole || addable.isNotEmpty
                    ? () => _addDuty(context, ref, roster, addable, any: whole)
                    : null,
                whenEmpty: whole || addable.isNotEmpty
                    ? _StartRoster(
                        onAdd: ready ? () => _addDuty(context, ref, roster, addable, any: whole) : null,
                        // Only while it is empty: what is wanted is another
                        // event's duties to start from, not on top of its own.
                        copies: whole,
                        onCopy: whole && ready ? () => _copyDuties(context, ref, roster) : null,
                        onAddStaff: whole && ready ? () => _addStaff(context, ref, roster) : null,
                      )
                    : EmptyState(message: l10n.eventRosterEmpty),
              )
            else
              RosterDayView(
                roster: roster,
                title: eventDaysLabel(l10n, roster, today),
                themeStyle: AppText.body,
                highlightUid: ref.watch(uidProvider),
              ),
            // Kept with the roster: one not saved yet is saved, as it
            // shows, before its note.
            RosterNoteSection(
              rosterId: roster.id,
              canEdit: canEdit && !roster.lastDay.isBefore(today),
              saveFirst: saved == null ? () => actions.keepEventRoster(roster) : null,
            ),
          ],
        ),
        AsyncValue(hasValue: false) => const SizedBox.shrink(),
        _ => EmptyState(message: l10n.eventRosterGone),
      },
    );
  }

  /// Adds one of [suggestions] or, with [any], a duty typed in.
  Future<void> _addDuty(
    BuildContext context,
    WidgetRef ref,
    Roster roster,
    List<String> suggestions, {
    required bool any,
  }) async {
    final l10n = L10n.of(context);
    final present = {for (final d in roster.duties) d.role};
    final role = await showAppSheet<String>(
      context,
      builder: (context) => AddDutySheet(suggestions: suggestions, typed: any),
    );
    final name = role?.trim() ?? '';
    if (name.isEmpty || present.contains(name) || !context.mounted) return;
    if (!any && !suggestions.contains(name)) return;
    await saveWithUndo(context, l10n.dutyUpdated(name), (read) => read(rosterActionsProvider).addDuty(roster, name));
  }

  /// 加同工: picks the people who come, as the people of one duty, 同工.
  Future<void> _addStaff(BuildContext context, WidgetRef ref, Roster roster) =>
      pickPeople(context, ref, roster, Duty(role: L10n.of(context).groupStaff));

  /// 沿用: adds the duties of an earlier event's roster, without its people.
  Future<void> _copyDuties(BuildContext context, WidgetRef ref, Roster roster) async {
    final l10n = L10n.of(context);
    final today = ref.read(todayProvider);
    final List<Roster> others;
    try {
      others = [
        for (final r in await ref.churchData.eventRosters())
          if (r.day.isBefore(roster.day) && r.duties.isNotEmpty) r,
      ];
    } catch (e) {
      if (context.mounted) showToast(context, errorText(l10n, e));
      return;
    }
    if (!context.mounted) return;
    final from = await showAppSheet<Roster>(
      context,
      expand: others.length > 6,
      builder: (context) => SafeArea(
        child: others.isEmpty
            ? SizedBox(height: 200, child: EmptyState(message: l10n.copyDutiesNone))
            : ListView(
                shrinkWrap: true,
                children: [
                  ListSection(
                    header: l10n.copyDutiesHeader,
                    children: [
                      for (final r in others)
                        ListRow(
                          title: r.forEvent!.title,
                          subtitle: [for (final d in r.duties) d.role].join(l10n.listSeparator),
                          value: dayLabel(l10n, r.day, today),
                          onTap: () => Navigator.pop(context, r),
                        ),
                    ],
                  ),
                ],
              ),
      ),
    );
    if (from == null || !context.mounted) return;
    final present = {for (final d in roster.duties) d.role};
    final count = {for (final d in from.duties) d.role}.difference(present).length;
    if (count == 0) return;
    await saveWithUndo(
      context,
      l10n.dutiesCopied(count),
      (read) => read(rosterActionsProvider).addDuties(roster, [for (final d in from.duties) d.role]),
    );
  }
}

/// An event's roster with no duties yet: what it says, and the two ways to
/// start, one filled and one plain, not two links alike.
class _StartRoster extends StatefulWidget {
  const _StartRoster({required this.onAdd, required this.copies, this.onCopy, this.onAddStaff});

  /// Null, as [onCopy], while what they write with loads.
  final VoidCallback? onAdd;
  final bool copies;
  final Future<void> Function()? onCopy;

  /// 加同工, for who arranges the whole of it; null while it loads.
  final VoidCallback? onAddStaff;

  @override
  State<_StartRoster> createState() => _StartRosterState();
}

class _StartRosterState extends State<_StartRoster> {
  /// 沿用其他活動 reading the other events, or its list open: one tap, one list.
  bool _copying = false;

  Future<void> _copy(Future<void> Function() copy) async {
    if (_copying) return;
    setState(() => _copying = true);
    try {
      await copy();
    } finally {
      if (mounted) setState(() => _copying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final _StartRoster(:onAdd, :copies, :onCopy, :onAddStaff) = widget;
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.l, Space.xl * 2, Space.l, Space.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BalancedText(l10n.eventRosterEmpty, style: AppText.body.copyWith(color: c.secondaryLabel)),
          const SizedBox(height: Space.m),
          // The ＋ hung before the words, so they line up with the lines
          // above and below.
          PrimaryButton(
            label: l10n.addDutyFirst,
            icon: const Icon(Symbols.add_rounded),
            hangIcon: true,
            onPressed: onAdd,
          ),
          if (copies) ...[
            const SizedBox(height: Space.s),
            SecondaryButton(
              label: l10n.copyDuties,
              expand: true,
              onPressed: onCopy == null || _copying ? null : () => _copy(onCopy),
            ),
            const SizedBox(height: Space.s),
            SecondaryButton(label: l10n.addEventStaff, expand: true, onPressed: onAddStaff),
          ],
        ],
      ),
    );
  }
}
