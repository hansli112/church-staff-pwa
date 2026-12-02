/// 同工 on an event: one duty by that name holding everyone who comes, for an
/// event that needs no more than a list of who is there (加同工).
library;

import '../../domain/models.dart';
import '../../l10n/app_localizations.dart';

/// What the duty is called in each language: whoever arranged it, in
/// whichever language, made it so.
final _staffDutyNames = {for (final l in L10n.supportedLocales) lookupL10n(l).groupStaff};

/// Whether [role] is 同工, in any of the app's languages.
bool isEventStaffDuty(String role) => _staffDutyNames.contains(role);

/// Whether [roster] is an event's with 同工 and nothing else: its row on the
/// event says 「同工 5 人」, not 安排服事.
bool hasOnlyEventStaff(Roster roster) =>
    roster.isEvent && roster.duties.isNotEmpty && roster.duties.every((d) => isEventStaffDuty(d.role));
