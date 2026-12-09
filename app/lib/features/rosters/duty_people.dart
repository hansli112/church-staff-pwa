import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/design/tokens.dart';
import '../../domain/models.dart';
import '../../domain/shown_roster.dart';
import '../../l10n/app_localizations.dart';
import '../../state/providers.dart';

/// What [roster] shows on the 服事表 tab's card and on a day's or an
/// event's page ([RosterSurface.card]), [me]'s names as mine. Watches its
/// service's 服事項目, for their order, and the church's 小組.
ShownRoster watchShownCard(WidgetRef ref, Roster roster, {String? me}) => shownRoster(
  roster,
  on: RosterSurface.card,
  template: roster.isEvent ? null : ref.watch(servicesProvider.select((s) => s.value?.byId(roster.type)?.duties)),
  smallGroups: _churchSmallGroupIds(ref),
  me: me,
);

/// The 小組 of the church, by id: a duty given to one shows it so; one
/// gone is just its name.
Set<String> _churchSmallGroupIds(WidgetRef ref) => ref
    .watch(
      smallGroupsProvider.select((s) => {for (final g in s.value ?? const <SmallGroupDetails>[]) g.id}.join('\u0000')),
    )
    .split('\u0000')
    .toSet();

/// [name] with an invisible WORD JOINER (U+2060) between its characters,
/// spaces too: a line breaks between names, not inside one. A name longer
/// than the line still breaks where it must.
String keepNameWhole(String name) => name.characters.join('\u2060');

/// [duty]'s people as a line: each name, mine in bold and the accent (as
/// in 表格), and after a 小組
/// given the duty its icon, so the names still start where every other
/// row's do.
List<InlineSpan> dutyPeopleSpans(BuildContext context, ShownDuty duty) {
  final l10n = L10n.of(context);
  final c = AppColors.of(context);
  return [
    for (final (i, name) in duty.people.indexed) ...[
      if (i > 0) TextSpan(text: l10n.listSeparator),
      TextSpan(
        text: keepNameWhole(name.name),
        style: name.mine ? TextStyle(fontWeight: FontWeight.w700, color: c.accent) : null,
      ),
      if (name.smallGroup)
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: 2),
            child: Icon(Symbols.groups_rounded, size: 18, color: c.secondaryLabel, semanticLabel: l10n.smallGroups),
          ),
        ),
    ],
  ];
}
