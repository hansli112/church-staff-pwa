/// A roster as its editors see it, on a day's page and on an event's
/// (活動的服事表): duties to tap, 新增服事項目.
library;

import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../domain/shown_roster.dart';
import '../../l10n/app_localizations.dart';
import '../../state/providers.dart';
import '../../state/roster_actions.dart';
import 'duty_people.dart';
import 'duty_picking.dart';
import 'empty_slot.dart';
import 'future_changes.dart';

/// Whether what editing [roster] reads is loaded; watching it keeps it so.
bool _editingReady(WidgetRef ref, Roster roster) =>
    roster.isEvent ? ref.watch(eventEditingProvider) : ref.watch(rosterEditingProvider(roster.type));

/// What editing [roster] failed to read, with nothing to show, or null.
Object? _editingError(WidgetRef ref, Roster roster) =>
    roster.isEvent ? ref.watch(eventEditingErrorProvider) : ref.watch(rosterEditingErrorProvider(roster.type));

/// A roster as its editors see it: tap a duty, names and all, to pick
/// people, or take it off the day (這一天沒有這項服事). No swipe on a
/// duty: a day's page turns to the next meeting with a swipe.
class EditableRoster extends ConsumerWidget {
  const EditableRoster({
    super.key,
    required this.roster,
    this.title,
    this.whenEmpty,
    this.arranges = const Arranges.all(),
    this.onEditEvents,
    this.onEditTheme,
    this.onAddDuty,
  });

  final Roster roster;

  /// Over it, the day; none where the page names it already.
  final String? title;

  /// What I arrange here: a 事工's 負責人 only its duties, the rest only
  /// show.
  final Arranges arranges;

  /// Shown while it has no duties; by default a hint to add one.
  final Widget? whenEmpty;

  /// Opens 特別活動 from the day's tags, or from 「＋ 特別活動」 where it
  /// has none; null for who may not change them.
  final VoidCallback? onEditEvents;

  /// Opens the 每週主題's sheet from its line, or from 「＋ 主題」 beside
  /// the tags where it has none; null for who may not change it.
  final VoidCallback? onEditTheme;

  /// 新增服事項目, the list's last row; null for who may add none.
  final VoidCallback? onAddDuty;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final ready = _editingReady(ref, roster);
    // Read as the picker opens: who cannot serve the day (#91); and as my
    // name's menu opens, what I asked for (#92).
    ref.watch(unavailableDaysProvider);
    ref.watch(myOpenSwapRequestsProvider);
    final shown = watchShownCard(ref, roster);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _RosterHeader(shown: shown, ready: ready, title: title, onEditEvents: onEditEvents, onEditTheme: onEditTheme),
        ListSection(
          children: [
            for (final duty in shown.duties)
              _DutyRow(
                key: ValueKey('${roster.id}/${duty.role}'),
                roster: roster,
                shown: duty,
                editable: arranges.has(duty.role),
              ),
            if (onAddDuty != null && (roster.duties.isNotEmpty || whenEmpty == null))
              ListRow(
                title: l10n.addDuty,
                leading: const Icon(Symbols.add_rounded),
                onTap: ready ? onAddDuty : null,
              ),
          ],
        ),
        if (roster.duties.isEmpty && (whenEmpty != null || onAddDuty == null))
          whenEmpty ?? EmptyState(message: l10n.addDuty),
        // Its buttons stay grey until what editing reads is read.
        if (_editingError(ref, roster) != null)
          ErrorRetry(
            message: l10n.loadFailed,
            onRetry: () => readEditingAgain(ref, type: roster.isEvent ? null : roster.type),
          ),
      ],
    );
  }
}

/// A service day as its whole-day editors see it (2026-12-10): as
/// [EditableRoster], but a sliver, its duties put in this day's own order by
/// holding one and dragging it. Under them, while that order differs from
/// the service's, 「還原成聚會的順序」.
class ReorderableRoster extends ConsumerWidget {
  const ReorderableRoster({
    super.key,
    required this.roster,
    this.arranges = const Arranges.all(),
    this.onEditEvents,
    this.onEditTheme,
    this.onAddDuty,
  });

  final Roster roster;
  final Arranges arranges;
  final VoidCallback? onEditEvents;
  final VoidCallback? onEditTheme;
  final VoidCallback? onAddDuty;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final ready = _editingReady(ref, roster);
    ref.watch(unavailableDaysProvider);
    ref.watch(myOpenSwapRequestsProvider);
    final shown = watchShownCard(ref, roster);
    final template = ref.watch(servicesProvider.select((s) => s.value?.byId(roster.type)?.duties));
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: _RosterHeader(shown: shown, ready: ready, onEditEvents: onEditEvents, onEditTheme: onEditTheme),
        ),
        ReorderableSection<ShownDuty>(
          items: shown.duties,
          keyOf: (d) => '${roster.id}/${d.role}',
          row: (d) => _DutyRow(roster: roster, shown: d, editable: arranges.has(d.role)),
          after: [
            if (onAddDuty != null)
              ListRow(
                title: l10n.addDuty,
                leading: const Icon(Symbols.add_rounded),
                onTap: ready ? onAddDuty : null,
              ),
          ],
          onReorder: (next) async {
            final roles = [for (final d in next) d.role];
            // Dropped where it was: nothing written, nothing said.
            if (listEquals(roles, [for (final d in shown.duties) d.role])) return;
            await saveWithUndo(
              context,
              l10n.dutyOrderChanged,
              (read) => read(rosterActionsProvider).setDutyOrder(roster, roles),
            );
          },
        ),
        SliverToBoxAdapter(
          child: Column(
            children: [
              if (_editingError(ref, roster) != null)
                ErrorRetry(
                  message: l10n.loadFailed,
                  onRetry: () => readEditingAgain(ref, type: roster.type),
                ),
              if (hasOwnDutyOrder(roster, template))
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Space.m),
                    child: TextButton(
                      onPressed: ready
                          ? () => saveWithUndo(
                              context,
                              l10n.dutyOrderReset,
                              (read) => read(rosterActionsProvider).resetDutyOrder(roster),
                            )
                          : null,
                      child: Text(l10n.dutyOrderResetAction),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The day's title, and under the date its 每週主題 and tags.
class _RosterHeader extends StatelessWidget {
  const _RosterHeader({
    required this.shown,
    required this.ready,
    this.title,
    this.onEditEvents,
    this.onEditTheme,
  });

  final ShownRoster shown;
  final bool ready;
  final String? title;
  final VoidCallback? onEditEvents;
  final VoidCallback? onEditTheme;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title case final title?)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.l, 0),
            child: Text(title, style: AppText.title2),
          ),
        // Under the date, one line: the 每週主題 (tapped, its sheet), cut
        // short with 「…」 where it is long, and the tags whole after it.
        // With no theme, 「＋ 主題」 and the tags.
        if (shown.theme != null ||
            shown.tags.isNotEmpty ||
            onEditEvents != null ||
            (shown.theme == null && onEditTheme != null))
          Padding(
            // Space.s less at the sides, given back inside: the tags line
            // up with the title, the ink reaches a little past them.
            padding: const EdgeInsets.fromLTRB(Space.l - Space.s, Space.xs, Space.l - Space.s, 0),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final tags = shown.tags.isNotEmpty || onEditEvents != null
                    ? Semantics(
                        button: onEditEvents != null,
                        hint: onEditEvents == null || shown.tags.isEmpty ? null : l10n.events,
                        child: _UnderDate(
                          onTap: ready ? onEditEvents : null,
                          child: shown.tags.isEmpty
                              ? _AddTag(l10n.events)
                              : Wrap(
                                  spacing: Space.xs,
                                  runSpacing: Space.xs,
                                  children: [
                                    for (final e in shown.tags) Tag.event(context, e.name, e.color),
                                  ],
                                ),
                        ),
                      )
                    : null;
                if (shown.theme case final theme?) {
                  return Row(
                    children: [
                      Flexible(
                        child: Semantics(
                          button: onEditTheme != null,
                          hint: onEditTheme == null ? null : l10n.eventTheme,
                          child: _UnderDate(
                            onTap: ready ? onEditTheme : null,
                            child: DayTheme(theme, style: AppText.body),
                          ),
                        ),
                      ),
                      // The tags keep at least a third of the line for the theme.
                      if (tags != null)
                        ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: constraints.maxWidth * 2 / 3),
                          child: tags,
                        ),
                    ],
                  );
                }
                return Wrap(
                  children: [
                    // With none yet, 「＋ 主題」 first, its own sheet.
                    if (onEditTheme != null)
                      _UnderDate(onTap: ready ? onEditTheme : null, child: _AddTag(l10n.eventTheme)),
                    ?tags,
                  ],
                );
              },
            ),
          ),
      ],
    );
  }
}

/// What under the date opens a sheet: at least a tap high, its ink a
/// little past what it shows.
class _UnderDate extends StatelessWidget {
  const _UnderDate({required this.onTap, required this.child});

  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.s),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: Space.minTap(Theme.of(context).platform)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.s, vertical: Space.xs),
          child: Align(widthFactor: 1, alignment: AlignmentDirectional.centerStart, child: child),
        ),
      ),
    );
  }
}

/// A grey tag to add what [label] says: 「＋ 主題」 where a day has no
/// 每週主題, 「＋ 特別活動」 where it has no 特別活動.
class _AddTag extends StatelessWidget {
  const _AddTag(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final style = AppText.footnote.copyWith(color: c.secondaryLabel, fontWeight: FontWeight.w600);
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(Space.xs, 2, Space.s, 2),
      decoration: BoxDecoration(color: c.fill, borderRadius: BorderRadius.circular(Radii.s)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Symbols.add_rounded, size: 16, color: c.secondaryLabel),
          const SizedBox(width: 2),
          Text(label, style: style),
        ],
      ),
    );
  }
}

class _DutyRow extends ConsumerWidget {
  const _DutyRow({super.key, required this.roster, required this.shown, this.editable = true});

  final Roster roster;
  final ShownDuty shown;

  Duty get duty => shown.duty;

  /// False for a duty someone else arranges: it only shows.
  final bool editable;

  /// The picker, for the whole row, names and all: who is on it, 請人代
  /// on my own, 和別週交換 with the service's other days.
  Future<void> _pick(BuildContext context, WidgetRef ref) => pickPeople(
    context,
    ref,
    roster,
    duty,
    swapDays: roster.isEvent ? const [] : ref.read(serviceRostersProvider(roster.type)).value ?? const [],
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final platform = Theme.of(context).platform;
    final adding = addingStaffTo(ref, roster, duty.role);
    final ready = editable && !adding && _editingReady(ref, roster);
    return InkWell(
      onTap: ready ? () => _pick(context, ref) : null,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: Space.minTap(platform)),
        child: Padding(
          // One tap target, names and all: it opens the picker.
          padding: const EdgeInsets.symmetric(
            horizontal: Space.m,
            vertical: Space.xs,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 96,
                child: Text(
                  duty.role,
                  style: AppText.subheadline.copyWith(color: c.secondaryLabel),
                ),
              ),
              const SizedBox(width: Space.s),
              Expanded(
                // Nobody yet, to arrange: an open place, as in 安排服事's
                // table; 「待定」 only where it was left so (先空著), or
                // for who may not change it.
                child: duty.people.isEmpty && !duty.undecided && editable
                    ? Semantics(
                        label: l10n.nobodyYet,
                        child: const Align(alignment: AlignmentDirectional.centerStart, child: EmptySlot()),
                      )
                    : duty.people.isEmpty
                    ? Text(
                        l10n.nobodyYet,
                        style: AppText.body.copyWith(color: c.secondaryLabel),
                      )
                    : Text.rich(
                        TextSpan(children: dutyPeopleSpans(context, shown)),
                        style: AppText.body,
                      ),
              ),
              const SizedBox(width: Space.s),
              if (adding)
                const SizedBox.square(dimension: 22, child: CircularProgressIndicator.adaptive(strokeWidth: 2))
              else if (editable)
                Icon(Symbols.chevron_right_rounded, color: c.tertiaryLabel, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

/// Picks a duty to add: one of [suggestions], or a name typed in.
class AddDutySheet extends StatefulWidget {
  const AddDutySheet({super.key, required this.suggestions, this.typed = true});

  final List<String> suggestions;

  /// Whether a duty may be typed in, not only picked: not for a 事工's
  /// 負責人, who adds only the duties it leads.
  final bool typed;

  @override
  State<AddDutySheet> createState() => _AddDutySheetState();
}

class _AddDutySheetState extends State<AddDutySheet> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final typed = _name.text.trim();
    return UnsavedChanges(
      changed: () => _name.text.trim().isNotEmpty,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // A suggestion is added with a tap; a typed name with 新增.
              SheetBar(
                title: l10n.addDuty,
                actions: [
                  if (widget.typed)
                    SecondaryButton(
                      label: l10n.add,
                      onPressed: typed.isEmpty ? null : () => Navigator.pop(context, typed),
                    ),
                ],
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    if (widget.suggestions.isNotEmpty)
                      ListSection(
                        children: [
                          for (final s in widget.suggestions)
                            ListRow(
                              title: s,
                              leading: const Icon(Symbols.add_rounded),
                              onTap: () => Navigator.pop(context, s),
                            ),
                        ],
                      ),
                    if (widget.typed)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.m, Space.m),
                        child: TextField(
                          controller: _name,
                          autofocus: widget.suggestions.isEmpty,
                          textInputAction: TextInputAction.done,
                          maxLength: TextLimits.ledDutyName,
                          // No line break or other control character, as the
                          // backend refuses ([isLedDutyName]).
                          inputFormatters: [
                            FilteringTextInputFormatter.deny(RegExp(r'[\p{Cc}\p{Zl}\p{Zp}]', unicode: true)),
                          ],
                          decoration: InputDecoration(hintText: l10n.dutyName, counterText: ''),
                          onChanged: (_) => setState(() {}),
                          onSubmitted: (v) {
                            if (v.trim().isNotEmpty) Navigator.pop(context, v.trim());
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
