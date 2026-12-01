import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/components.dart';
import '../../core/perf.dart';
import '../../core/design/tokens.dart';
import '../../domain/models.dart';
import '../../domain/schedule.dart';
import '../../l10n/app_localizations.dart';
import '../../state/providers.dart';
import 'day_block.dart';
import 'duty_people.dart';
import 'format.dart';
import 'no_service.dart';

/// Counts card builds, so tests can check that a change rebuilds only the
/// card it touched.
@visibleForTesting
final rosterCardBuilds = <String, int>{};

/// One day of one service. Watches only its own roster, so a change to
/// another day does not rebuild it.
class RosterCard extends ConsumerWidget {
  const RosterCard({
    super.key,
    required this.serviceType,
    required this.rosterId,
    this.onTap,
  });

  final String serviceType;
  final String rosterId;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roster = ref.watch(
      serviceRostersProvider(serviceType).select((v) {
        for (final r in v.value ?? const <Roster>[]) {
          if (r.id == rosterId) return r;
        }
        return null;
      }),
    );
    if (roster == null) return const SizedBox.shrink();
    perfMark('roster-visible');
    if (kDebugMode) {
      rosterCardBuilds.update(rosterId, (n) => n + 1, ifAbsent: () => 1);
    }
    final today = ref.watch(todayProvider);
    final uid = ref.watch(uidProvider);
    final l10n = L10n.of(context);
    return RosterDayView(
      roster: roster,
      leading: dayBlock(roster.day, today),
      title: dayBesideBlock(l10n, roster.day, today),
      highlightUid: uid,
      onTap: onTap,
      noted: ref.watch(rosterNotedProvider(rosterId)),
    );
  }
}

/// [roster]'s duties in its service's 服事項目 order (a saved day keeps the
/// order it was saved in); an event's as saved.
List<Duty> shownDuties(WidgetRef ref, Roster roster) {
  if (roster.isEvent) return roster.duties;
  final template = ref.watch(servicesProvider.select((s) => s.value?.byId(roster.type)?.duties));
  return template == null ? roster.duties : dutiesInOrder(roster, template);
}

/// The content of a roster day: date, event tags, then each duty and its
/// people. My own name is bold so I find it at a glance; the accent colour
/// stays for actions and status.
class RosterDayView extends ConsumerWidget {
  const RosterDayView({
    super.key,
    required this.roster,
    required this.title,
    this.leading,
    this.highlightUid,
    this.onTap,
    this.onMyDuty,
    this.asked = const {},
    this.past = false,
    this.noted = false,
    this.themeStyle = AppText.subheadline,
  });

  /// The day's 每週主題's: 15 points on a card, 17 on the day's page.
  final TextStyle themeStyle;

  /// The day has a 備註: a small icon by the title says so, to open it.
  final bool noted;

  final Roster roster;
  final String title;

  /// A day gone: its words grey, like past events in a calendar, so it
  /// reads apart from the days ahead.
  final bool past;

  /// Before the title, e.g. the day as a [DateBlock].
  final Widget? leading;
  final String? highlightUid;
  final VoidCallback? onTap;

  /// A duty [highlightUid] is on, tapped: 找人代／交換 (#92). None leaves
  /// the rows as they are.
  final ValueChanged<Duty>? onMyDuty;

  /// My duties here with a request of mine out (#92), by name: what it is,
  /// said at the end of the row.
  final Map<String, String> asked;

  bool _isMe(Duty duty, String name) => highlightUid != null && duty.uids[name] == highlightUid;

  /// [row] of [duty], a button to [onMyDuty] when I am on it, ending with
  /// the request I have out for it, if any.
  Widget _myDuty(BuildContext context, Duty duty, Widget row) {
    final tap = onMyDuty;
    if (tap == null || !duty.people.any((n) => _isMe(duty, n))) return row;
    final c = AppColors.of(context);
    final out = asked[duty.role];
    return Semantics(
      button: true,
      hint: L10n.of(context).swapMenu,
      child: InkWell(
        onTap: () => tap(duty),
        borderRadius: BorderRadius.circular(Radii.s),
        child: Row(
          children: [
            Expanded(child: row),
            if (out != null)
              Text(out, style: AppText.footnote.copyWith(color: c.accent))
            else
              Icon(Symbols.more_horiz_rounded, color: c.tertiaryLabel, size: 20),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = AppColors.of(context);
    final l10n = L10n.of(context);
    final groupIds = churchSmallGroupIds(ref);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.m, Space.s),
      child: Material(
        color: c.surface,
        borderRadius: BorderRadius.circular(Radii.m),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Space.m, 12, Space.m, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (leading != null) ...[leading!, const SizedBox(width: 12)],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  title,
                                  style: AppText.headline.copyWith(color: past ? c.secondaryLabel : null),
                                ),
                              ),
                              if (noted) ...[
                                const SizedBox(width: 6),
                                Icon(
                                  Symbols.sticky_note_2_rounded,
                                  size: 18,
                                  color: c.tertiaryLabel,
                                  semanticLabel: l10n.rosterHasNote,
                                ),
                              ],
                            ],
                          ),
                          if (roster.events.theme case final theme?)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: DayTheme(theme, style: themeStyle),
                            ),
                          if (roster.events.tags case final tags when tags.isNotEmpty) ...[
                            const SizedBox(height: Space.xs),
                            Wrap(
                              spacing: Space.xs,
                              runSpacing: Space.xs,
                              children: [
                                for (final e in tags) Tag.event(context, e.name, e.color),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (onTap != null)
                      Icon(
                        Symbols.chevron_right_rounded,
                        color: c.tertiaryLabel,
                        size: 22,
                      ),
                  ],
                ),
                const SizedBox(height: Space.s),
                if (roster.noService)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // At the top of the first line: body's line is 22, the icon 20.
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: Icon(Symbols.event_busy_rounded, size: 20, color: c.secondaryLabel),
                        ),
                        const SizedBox(width: Space.s),
                        Expanded(
                          child: Text(
                            noServiceLine(l10n, roster.offReason),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.body.copyWith(color: c.secondaryLabel),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  for (final duty in shownDuties(ref, roster))
                    _myDuty(
                      context,
                      duty,
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 96,
                              child: Text(
                                duty.role,
                                style: AppText.subheadline.copyWith(
                                  color: c.secondaryLabel,
                                ),
                              ),
                            ),
                            const SizedBox(width: Space.s),
                            Expanded(
                              child: duty.people.isEmpty
                                  ? Text(
                                      l10n.nobodyYet,
                                      style: AppText.body.copyWith(
                                        color: c.secondaryLabel,
                                      ),
                                    )
                                  : Text.rich(
                                      TextSpan(
                                        children: dutyPeopleSpans(
                                          context,
                                          duty,
                                          groupIds: groupIds,
                                          styleOf: (name) =>
                                              _isMe(duty, name) ? const TextStyle(fontWeight: FontWeight.w700) : null,
                                        ),
                                      ),
                                      style: AppText.body.copyWith(color: past ? c.secondaryLabel : null),
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
