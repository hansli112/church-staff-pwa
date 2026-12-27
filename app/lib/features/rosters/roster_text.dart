/// 複製文字: a roster as plain lines, one a duty, to paste into a chat or a
/// weekly bulletin. Only who is arranged: no note, nothing of who cannot
/// serve, no mark of what changed.
library;

import 'package:intl/intl.dart';

import '../../domain/day.dart';
import '../../domain/models.dart';
import '../../domain/shown_roster.dart';
import '../../l10n/app_localizations.dart';
import 'no_service.dart';

/// [days] of [name] (a service or an event) as text: its title, then each
/// day with the duties [arranges] covers, nobody on one as 待定.
/// [template]: the service's 服事項目, for their order; none for an event.
String rosterText(
  L10n l10n, {
  required String name,
  required List<Roster> days,
  required Arranges arranges,
  required Day today,
  List<String>? template,
}) => [
  l10n.copyTextTitle(name),
  for (final day in days) _dayText(l10n, shownRoster(day, on: RosterSurface.text, template: template), arranges, today),
].join('\n\n');

String _dayText(L10n l10n, ShownRoster shown, Arranges arranges, Day today) {
  final roster = shown.roster;
  // As 服事表 writes a day, the year when it is not this one.
  String date(Day d) => (d.year == today.year ? DateFormat.MMMEd() : DateFormat.yMMMEd()).format(d.midnight);
  var heading = roster.lastDay == roster.day ? date(roster.day) : '${date(roster.day)} – ${date(roster.lastDay)}';
  for (final tag in shown.tags) {
    heading = l10n.copyTextTagged(heading, tag.name);
  }
  final why = offReasonOf(l10n, shown) ?? '';
  return [
    heading,
    if (shown.theme case final theme?) l10n.copyTextLine(l10n.eventTheme, theme),
    if (shown.noService)
      why.isEmpty ? l10n.noService : l10n.copyTextLine(l10n.noService, why)
    else
      for (final duty in shown.duties)
        if (arranges.has(duty.role))
          l10n.copyTextLine(
            duty.role,
            duty.people.isEmpty ? l10n.emptySlot : [for (final p in duty.people) p.name].join(l10n.listSeparator),
          ),
  ].join('\n');
}
