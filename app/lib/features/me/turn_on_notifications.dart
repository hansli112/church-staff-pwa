import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../domain/schedule.dart';
import '../../l10n/app_localizations.dart';
import '../../state/app_build.dart';
import '../../state/device_flag.dart';
import '../../state/providers.dart';
import '../../state/push.dart';
import '../../state/session.dart';
import '../church/add_to_home.dart';

/// The page after joining was shown on this device: it comes once.
final notificationsAskedProvider = NotifierProvider<DeviceFlag, bool>(() => DeviceFlag('notifications_asked'));

/// When the home page's 開啟通知 was dismissed on this device: it comes
/// back after 30 days. Dismissed for good before that, counts as now.
final notificationsCardDismissedProvider = NotifierProvider<DeviceDismissedAt, DateTime?>(
  () => DeviceDismissedAt(
    'notifications_card_dismissed_at',
    returnsAfter: const Duration(days: 30),
    legacyKey: 'notifications_card_hidden',
  ),
);

/// The ask when the home page first shows I am in a service was shown on
/// this device: it comes once.
final rosterAskedProvider = NotifierProvider<DeviceFlag, bool>(() => DeviceFlag('roster_notifications_asked'));

/// Whether joining or starting a church goes through
/// [TurnOnNotificationsScreen] first. The permission is the one the session
/// loaded at sign-in; not loaded yet, the home page's card asks instead.
bool notificationsAskDue(WidgetRef ref) =>
    !ref.read(notificationsAskedProvider) && ref.read(pushPermissionProvider).value == PushPermission.notAsked;

/// What asking for notifications says on the home page and in the
/// notification list: when I serve next, if I do; otherwise as after
/// joining.
({String title, String body}) _askText(L10n l10n, WidgetRef ref) {
  final today = ref.watch(todayProvider);
  final next = (ref.watch(myServicesProvider).value ?? const <MyService>[])
      .map((s) => s.roster)
      .where((r) => !r.noService && !r.lastDay.isBefore(today))
      .firstOrNull;
  if (next == null) return (title: l10n.notifAskTitle, body: l10n.notifAskBody);
  final day = next.day;
  final date = day.year == today.year ? DateFormat.MMMd() : DateFormat.yMMMd();
  return (
    title: l10n.notifNextTitle,
    body: day.isAfter(today) ? l10n.notifNextBody(date.format(day.midnight)) : l10n.notifNextBodyToday,
  );
}

/// Asks the phone for permission and registers this device. Registering can
/// fail even when allowed (no APNs token yet); the next launch tries again,
/// so says so instead of looking stuck. With [nudge], a dismissed prompt
/// says to tap 允許.
Future<PushPermission?> enableNotifications(BuildContext context, {bool nudge = false}) async {
  final l10n = L10n.of(context);
  // The phone's prompt sends the app to the background and back, which
  // sees notifications on and takes the home page's card away before this
  // returns, and its ref with it.
  final container = ProviderScope.containerOf(context, listen: false);
  try {
    final result = await container.read(pushServiceProvider).enable();
    container.read(telemetryProvider).logEvent('notification_permission', {'result': result.name});
    // Dismissed, or tucked into the address bar by the browser.
    if (nudge && result == PushPermission.notAsked && context.mounted) showToast(context, l10n.notifNotAllowed);
    return result;
  } catch (e, stack) {
    container.read(telemetryProvider).recordError(e, stack);
    if (context.mounted) showToast(context, l10n.notifRegisterFailed);
    return null;
  } finally {
    container.invalidate(pushPermissionProvider);
  }
}

/// Opens this app's notification settings on the phone. Should the phone
/// have no such page, says where to look instead.
Future<void> openNotificationSettings(BuildContext context, WidgetRef ref) async {
  try {
    await ref.read(pushServiceProvider).openSettings();
  } catch (e, stack) {
    ref.read(telemetryProvider).recordError(e, stack);
    if (context.mounted) showToast(context, L10n.of(context).notifPermissionOff);
  }
}

/// Right after joining or starting a church: what notifications bring, and
/// the phone's own prompt only once 開啟通知 is tapped. Shown once per
/// device, never on a phone's browser, where 加入主畫面 comes first.
class TurnOnNotificationsScreen extends ConsumerStatefulWidget {
  const TurnOnNotificationsScreen({super.key});

  @override
  ConsumerState<TurnOnNotificationsScreen> createState() => _TurnOnNotificationsScreenState();
}

class _TurnOnNotificationsScreenState extends ConsumerState<TurnOnNotificationsScreen> {
  bool _busy = false;

  Future<void> _enable() async {
    setState(() => _busy = true);
    try {
      await enableNotifications(context);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (mounted) context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(Space.l),
              children: [
                Icon(Symbols.notifications_active_rounded, size: 40, color: c.secondaryLabel),
                const SizedBox(height: Space.s),
                BalancedText(l10n.notifAskTitle, style: AppText.title),
                const SizedBox(height: Space.s),
                BalancedText(l10n.notifAskBody, style: AppText.body.copyWith(color: c.secondaryLabel)),
                if (ref.watch(showNotificationsOffProvider)) ...[
                  const SizedBox(height: Space.m),
                  BalancedText(
                    l10n.notifSeenByArrangers,
                    style: AppText.subheadline.copyWith(color: c.secondaryLabel),
                  ),
                ],
                const SizedBox(height: Space.xl),
                PrimaryButton(label: l10n.notifEnable, busy: _busy, onPressed: _enable),
                const SizedBox(height: Space.s),
                SecondaryButton(label: l10n.notifAskLater, expand: true, onPressed: () => context.go('/home')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Whether 開啟通知 is to be shown on the home page (and the notification
/// list): not dismissed, not where 加入主畫面 comes first, and the phone
/// has not allowed them.
final turnOnNotificationsShownProvider = Provider.autoDispose<bool>((ref) {
  ref.watch(notificationsCardDismissedProvider);
  final hidden = ref.read(notificationsCardDismissedProvider.notifier).hiddenAt(ref.watch(clockProvider)());
  if (hidden || ref.watch(addToHomeProvider) != null) return false;
  return switch (ref.watch(pushPermissionProvider).value) {
    PushPermission.notAsked => true,
    PushPermission.denied => ref.watch(pushServiceProvider).canOpenSettings,
    _ => false,
  };
});

/// The home page's 開啟通知, until it is on or dismissed (for 30 days). Turned off on the
/// phone, it opens the phone's settings, since the phone will not ask
/// again; a browser has no such page, so there it is not shown.
class TurnOnNotificationsCard extends ConsumerStatefulWidget {
  const TurnOnNotificationsCard({super.key});

  /// Whether it has anything to show.
  static bool shown(WidgetRef ref) => ref.watch(turnOnNotificationsShownProvider);

  @override
  ConsumerState<TurnOnNotificationsCard> createState() => _TurnOnNotificationsCardState();
}

class _TurnOnNotificationsCardState extends ConsumerState<TurnOnNotificationsCard> {
  /// While the phone asks: asked once.
  bool _busy = false;

  Future<void> _enable() async {
    setState(() => _busy = true);
    try {
      await enableNotifications(context, nudge: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final off = ref.watch(pushPermissionProvider).value == PushPermission.denied;
    final c = AppColors.of(context);
    final (:title, :body) = _askText(l10n, ref);
    // Tinted so it reads as asking, not as one more row of the list below.
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.m, Space.m),
      child: DecoratedBox(
        decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(Radii.m)),
        child: Padding(
          padding: const EdgeInsets.all(Space.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(Symbols.notifications_active_rounded, size: 28, fill: 1, color: c.accent),
                  ),
                  const SizedBox(width: Space.s + Space.xs),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        BalancedText(title, style: AppText.headline, textAlign: TextAlign.start),
                        const SizedBox(height: 2),
                        BalancedText(
                          body,
                          style: AppText.subheadline.copyWith(color: c.secondaryLabel),
                          textAlign: TextAlign.start,
                        ),
                      ],
                    ),
                  ),
                  // Pulled into the card's corner, as drawn.
                  Transform.translate(
                    offset: const Offset(Space.s, -Space.xs - 2),
                    child: SizedBox.square(
                      dimension: 32,
                      child: IconButton(
                        padding: EdgeInsets.zero,
                        icon: const Icon(Symbols.close_rounded, size: 20),
                        tooltip: l10n.notifCardHide,
                        onPressed: _busy ? null : () => ref.read(notificationsCardDismissedProvider.notifier).dismiss(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Space.m),
              PrimaryButton(
                label: off ? l10n.notifOpenSettings : l10n.notifEnable,
                busy: _busy,
                onPressed: off ? () => openNotificationSettings(context, ref) : _enable,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// On the home page while I am in a service: the first time, asks to turn
/// notifications on in a sheet, once per device. Not when the card is held
/// back (加入主畫面 first), and a phone with notifications off and no
/// settings page to open has nothing to offer.
class FirstRosterAsk extends ConsumerStatefulWidget {
  const FirstRosterAsk({super.key});

  @override
  ConsumerState<FirstRosterAsk> createState() => _FirstRosterAskState();
}

class _FirstRosterAskState extends ConsumerState<FirstRosterAsk> {
  bool _scheduled = false;

  Future<void> _ask() async {
    if (!mounted) return;
    ref.read(rosterAskedProvider.notifier).mark();
    final off = ref.read(pushPermissionProvider).value == PushPermission.denied;
    final go = await showAppSheet<bool>(context, builder: (_) => _RosterAskSheet(off: off));
    if (go != true || !mounted) return;
    if (off) {
      await openNotificationSettings(context, ref);
    } else {
      await enableNotifications(context, nudge: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final due =
        !_scheduled &&
        !ref.watch(rosterAskedProvider) &&
        ref.watch(addToHomeProvider) == null &&
        switch (ref.watch(pushPermissionProvider).value) {
          PushPermission.notAsked => true,
          PushPermission.denied => ref.watch(pushServiceProvider).canOpenSettings,
          _ => false,
        };
    if (due) {
      _scheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _ask());
    }
    return const SizedBox.shrink();
  }
}

class _RosterAskSheet extends ConsumerWidget {
  const _RosterAskSheet({required this.off});

  final bool off;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final (:title, :body) = _askText(l10n, ref);
    // Scrolls: on a short phone or with large text it is taller than a sheet gets.
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Space.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BalancedText(title, style: AppText.title),
            const SizedBox(height: Space.s),
            // In Chinese and Japanese a new line for the second sentence: even
            // lines alone can leave its first word (「你」 in Chinese) ending the
            // first. trimRight drops the break added after the 「。」 that ends
            // the Japanese notifAskBody.
            BalancedText(
              body.replaceFirst('。', '。\n').trimRight(),
              style: AppText.body.copyWith(color: c.secondaryLabel),
            ),
            const SizedBox(height: Space.xl),
            PrimaryButton(
              label: off ? l10n.notifOpenSettings : l10n.notifEnable,
              onPressed: () => Navigator.pop(context, true),
            ),
            const SizedBox(height: Space.s),
            SecondaryButton(label: l10n.notifAskLater, expand: true, onPressed: () => Navigator.pop(context, false)),
          ],
        ),
      ),
    );
  }
}
