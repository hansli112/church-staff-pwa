import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../domain/models.dart';
import '../../l10n/app_localizations.dart';
import '../../state/calendar.dart';
import '../../state/device_flag.dart';
import '../../state/providers.dart';

/// Whether a [CalendarPromptCard] was put away on this device, by its key.
final _promptHiddenProvider = NotifierProvider.family<DeviceFlag, bool, String>(DeviceFlag.new);

/// Per person per church. Each time it goes with who connected it is news of
/// its own.
final _promptKeyProvider = Provider.family<String, CalendarPrompt>(
  (ref, prompt) => [
    'calendar_prompt_hidden',
    prompt.name,
    ref.watch(currentChurchIdProvider),
    ref.watch(uidProvider),
    if (prompt == CalendarPrompt.connectorLeft) ref.watch(shownCalendarSettingsProvider).value?.revision,
  ].join('/'),
);

/// What the church's Google Calendar needs of me, for admins only; null with
/// nothing, or once put away.
final calendarPromptProvider = Provider<CalendarPrompt?>((ref) {
  // While I am read, that is of the church before.
  final me = ref.watch(meProvider);
  if (me.isLoading || !(me.value?.isAdmin ?? false)) return null;
  final settings = ref.watch(shownCalendarSettingsProvider);
  // Read as not connected until the church is open: not said while reading.
  if (settings.isLoading) return null;
  final prompt = settings.value?.prompt;
  if (prompt == null || !prompt.dismissible) return prompt;
  return ref.watch(_promptHiddenProvider(ref.watch(_promptKeyProvider(prompt)))) ? null : prompt;
});

/// Why the church's Google Calendar went with who connected it.
String connectorGoneText(L10n l10n, ConnectorGone? gone) => switch (gone) {
  ConnectorGone.left => l10n.calConnectorOut,
  ConnectorGone.withdrew => l10n.calConnectorWithdrew,
  null => l10n.calConnectorLeft,
};

/// [prompt] as a row over the events (行事曆, and 選日曆 on 首頁 too): what
/// to do, and there it goes.
class CalendarPromptCard extends ConsumerWidget {
  const CalendarPromptCard(this.prompt, {super.key});

  final CalendarPrompt prompt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final (title, subtitle) = switch (prompt) {
      CalendarPrompt.connect => (l10n.calConnect, l10n.calConnectNoteCard),
      CalendarPrompt.pick => (l10n.calPickCalendar, l10n.calPickNote),
      CalendarPrompt.reconnect => (l10n.calReconnectGoogle, l10n.calReconnectNote),
      CalendarPrompt.connectorLeft => (
        l10n.calReconnectGoogle,
        connectorGoneText(l10n, ref.watch(shownCalendarSettingsProvider).value?.connectorGone),
      ),
    };
    return ListSection(
      children: [
        ListRow(
          leading: Icon(Symbols.calendar_month_rounded, color: AppColors.of(context).accent),
          title: title,
          subtitle: subtitle,
          trailing: prompt.dismissible
              ? IconButton(
                  icon: const Icon(Symbols.close_rounded, size: 20),
                  tooltip: l10n.close,
                  onPressed: () =>
                      ref.read(_promptHiddenProvider(ref.read(_promptKeyProvider(prompt))).notifier).mark(),
                )
              : null,
          onTap: () => context.push(prompt.dismissible ? '/me/calendar/connect' : '/me/calendar'),
        ),
      ],
    );
  }
}
