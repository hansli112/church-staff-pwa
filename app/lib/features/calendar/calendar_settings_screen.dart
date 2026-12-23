import 'dart:async' show unawaited;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../data/backend.dart';
import '../../domain/models.dart';
import '../../l10n/app_localizations.dart';
import '../../state/calendar.dart';
import '../../state/church_writes.dart';
import '../../state/providers.dart';
import '../../state/session.dart';
import '../common/church_toast.dart';
import '../common/errors.dart';
import '../common/time_zones.dart';
import '../common/saving_indicator.dart';
import 'calendar_prompt.dart' show connectorGoneText;

final _calendarListProvider = FutureProvider.autoDispose<List<CalendarChoice>>((ref) {
  // Another's account, once they took it over: it has calendars of its own.
  ref.listen(calendarSettingsProvider.select((s) => s.value?.connectedBy), (was, now) {
    if (was != null && now != null) ref.invalidateSelf();
  });
  return openChurch(ref).calendar.choices();
});

/// Says so when the picked calendar keeps another time zone than the
/// church's: its times look different in Google Calendar than here.
String? _timeZoneDiffers(L10n l10n, String? calendarTimeZone, ChurchTimeZone church) {
  if (calendarTimeZone == null || calendarTimeZone == church.id) return null;
  final known = ChurchTimeZone.byId(calendarTimeZone);
  // Another name for the same clock, winter and summer (Taipei and Hong Kong).
  final sameClock =
      known != null &&
      [DateTime.utc(2026), DateTime.utc(2026, 7)].every((t) => known.offsetAt(t) == church.offsetAt(t));
  if (sameClock) return null;
  return l10n.calendarTimeZoneDiffers(
    known == null ? calendarTimeZone : timeZoneCity(l10n, known),
    timeZoneCity(l10n, church),
  );
}

/// The church's Google Calendar, for admins: a row to connect one, then
/// ([connect]) what to do in Google and the way there; once connected, which
/// calendar the church's events go to. The consent screen opens in a browser
/// sheet over the phone app (the web app's own tab on the web); the backend
/// stores the grant and this page updates when it arrives, closing the sheet
/// where the phone lets it (iOS; on Android its last page says to close it).
///
/// [takeOver] is one another admin connected, to be connected by me instead:
/// the calendar stays, and goes on syncing as it was until my account has it.
class CalendarSettingsScreen extends ConsumerStatefulWidget {
  const CalendarSettingsScreen({
    super.key,
    this.result,
    this.connect = false,
    this.fromSettings = false,
    this.takeOver = false,
    this.removing,
  });

  /// `connected`, `denied`, `expired`, … when the OAuth redirect lands here.
  final String? result;

  /// Opened to connect: the steps, not the row that leads to them.
  final bool connect;

  /// Opened from this page without [connect]: once connected, back to it.
  final bool fromSettings;

  final bool takeOver;

  /// Whose 同工 page, about to be removed, [takeOver] was opened from.
  final String? removing;

  @override
  ConsumerState<CalendarSettingsScreen> createState() => _CalendarSettingsScreenState();
}

class _CalendarSettingsScreenState extends ConsumerState<CalendarSettingsScreen> {
  /// Asking the backend for Google's page: one tap, once.
  bool _connecting = false;

  /// Google's page was opened from here, and nothing has come of it yet.
  bool _left = false;

  /// My last refusal ([CalendarSettings.takeOverRefused]) as Google's page
  /// was opened: another since then is of this try.
  DateTime? _refusedBefore;

  /// When my account was last found not able to edit the calendar.
  DateTime? _refusedAt(CalendarSettings? settings) => switch (settings?.takeOverRefused) {
    (:final uid, :final at) when uid == ref.read(uidProvider) => at,
    _ => null,
  };

  Future<void> _connect() async {
    if (_connecting) return;
    final l10n = L10n.of(context);
    final scope = ref.read(churchWritesProvider).scope();
    setState(() => _connecting = true);
    try {
      final url = await scope.data.calendar.authUrl(takeOver: widget.takeOver, removing: widget.removing);
      if (!scope.holds || !mounted) return;
      _refusedBefore = _refusedAt(ref.read(calendarSettingsProvider).value);
      await launchUrl(
        url,
        mode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.inAppBrowserView,
        webOnlyWindowName: '_self',
      );
      if (mounted) setState(() => _left = true);
    } catch (e) {
      if (mounted && scope.holds) showToast(context, errorText(l10n, e));
    } finally {
      if (mounted) setState(() => _connecting = false);
    }
  }

  /// 先不連接: back to where connecting was started; landed here from
  /// Google on the web, to the calendar.
  void _later() => widget.connect && context.canPop() ? context.pop() : context.go('/calendar');

  /// 取消 of [CalendarSettingsScreen.takeOver], and where it ends: the page it
  /// was opened from. Landed here from Google on the web, that page's address.
  void _back() {
    if (widget.removing case final uid? when widget.result != null || !context.canPop()) {
      context.go('/me/members/$uid');
    } else if (context.canPop()) {
      context.pop();
    } else {
      context.go('/me/calendar');
    }
  }

  void _onTakeOver(CalendarSettings? was, CalendarSettings? now) {
    if (was == null || now == null) return;
    final me = ref.read(uidProvider);
    final done = now.usable && now.connectedBy == me && was.connectedBy != me;
    final refused = _refusedAt(now) != null && _refusedAt(now) != _refusedAt(was);
    if (!done && !refused) return;
    if (_left && !kIsWeb) closeInAppWebView();
    // Disconnected meanwhile, it is connected anew: they pick a calendar here.
    if (!done || !now.picked) return;
    final feedback = Navigator.of(context, rootNavigator: true).context;
    final said = L10n.of(context).calTakenOver;
    _back();
    // Once the page under is there: the toast is said on it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (feedback.mounted) showToast(feedback, said);
    });
  }

  void _onSettings(CalendarSettings? was, CalendarSettings? now) {
    if (widget.takeOver) return _onTakeOver(was, now);
    // Only a change seen here: not the settings arriving as the page opens.
    if (was == null || was.usable || !(now?.usable ?? false)) return;
    if (_left) {
      if (!kIsWeb) closeInAppWebView();
      setState(() => _left = false);
    }
    // With its calendar picked too (the same account again), all is done.
    if (widget.connect && (widget.fromSettings || now!.picked) && context.canPop()) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final read = ref.watch(shownCalendarSettingsProvider);
    ref.listen(calendarSettingsProvider, (before, now) => _onSettings(before?.value, now.value));
    // While it is read, what is there is of before the church was open.
    final settings = read.isLoading ? null : read.value;
    final failed = !const {null, 'connected', 'takenOver'}.contains(widget.result);
    final me = ref.watch(uidProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.calendarSetting), actions: savingActions(const [])),
      body: ListView(
        children: switch (settings) {
          // Not read yet: not 連接 as if it were not connected.
          null => [
            if (read.hasError && !read.isLoading)
              ErrorRetry(message: l10n.loadFailed, onRetry: () => ref.invalidate(calendarSettingsProvider))
            else
              const Padding(
                padding: EdgeInsets.all(Space.xl),
                child: Center(child: CircularProgressIndicator.adaptive()),
              ),
          ],
          CalendarSettings(connected: false) when !widget.connect && !failed && !_left => [
            ListSection(
              footer: _whyGone(l10n, settings),
              children: [
                ListRow(title: l10n.calConnect, onTap: () => context.push('/me/calendar/connect', extra: true)),
              ],
            ),
          ],
          CalendarSettings(connected: false) => _steps(
            l10n,
            unfinished: failed || _left,
            footer: _whyGone(l10n, settings),
          ),
          CalendarSettings(usable: true, picked: true, :final calendarName?, :final connectedBy)
              when widget.takeOver && connectedBy != me =>
            _takeOverSteps(l10n, calendarName, settings),
          CalendarSettings(needsReconnect: true) => [
            if (failed) _unfinished(l10n),
            ListSection(
              header: l10n.googleCalendar,
              footer: l10n.calReconnectNote,
              children: [
                if (settings.calendarName case final name?) ListRow(leading: const _GoogleMark(), title: name),
                ListRow(
                  title: l10n.calReconnect,
                  tinted: true,
                  dimmed: _connecting,
                  onTap: _connecting ? null : _connect,
                ),
                const _DisconnectRow(),
              ],
            ),
          ],
          _ => [_Connected(settings)],
        },
      ),
    );
  }

  String? _whyGone(L10n l10n, CalendarSettings settings) =>
      settings.connectorLeft ? connectorGoneText(l10n, settings.connectorGone) : null;

  /// Connecting was begun and not finished.
  Widget _unfinished(L10n l10n) => ListSection(
    children: [
      ListRow(
        leading: Icon(Symbols.info_rounded, color: AppColors.of(context).secondaryLabel),
        title: l10n.calNotConnectedYet,
        subtitle: widget.result == 'scopes' ? l10n.calConnectScopes : null,
      ),
    ],
  );

  List<Widget> _takeOverSteps(L10n l10n, String calendar, CalendarSettings settings) {
    final refusedAt = _refusedAt(settings);
    final readonly = _left ? refusedAt != null && refusedAt != _refusedBefore : widget.result == 'readonly';
    final unfinished = _left || widget.result != null;
    return [
      if (unfinished)
        ListSection(
          children: [
            ListRow(
              leading: Icon(Symbols.info_rounded, color: AppColors.of(context).secondaryLabel),
              title: readonly ? l10n.calTakeOverReadonly(calendar) : l10n.calNotConnectedYet,
              subtitle: !_left && widget.result == 'scopes' ? l10n.calConnectScopes : l10n.calStillSyncing,
            ),
          ],
        ),
      ListSection(
        header: l10n.calTakeOverTitle,
        children: [
          ListRow(
            leading: const _StepNumber(1),
            title: l10n.calStepAccount,
            subtitle: l10n.calTakeOverAccountNote(calendar),
          ),
          ListRow(leading: const _StepNumber(2), title: l10n.calStepPermissions),
        ],
      ),
      _toGoogle(
        label: readonly
            ? l10n.calOtherAccount
            : unfinished
            ? l10n.calTryAgain
            : l10n.calGoToGoogle,
        other: unfinished ? (label: l10n.cancel, onPressed: _back) : null,
        note: l10n.calTakeOverNote(calendar),
      ),
    ];
  }

  List<Widget> _steps(L10n l10n, {required bool unfinished, String? footer}) => [
    if (unfinished) _unfinished(l10n),
    ListSection(
      header: l10n.calConnect,
      footer: footer,
      children: [
        ListRow(leading: const _StepNumber(1), title: l10n.calStepAccount),
        ListRow(leading: const _StepNumber(2), title: l10n.calStepPermissions),
        ListRow(leading: const _StepNumber(3), title: l10n.calStepCalendar, subtitle: l10n.calStepCalendarNote),
      ],
    ),
    _toGoogle(
      label: unfinished ? l10n.calTryAgain : l10n.calGoToGoogle,
      other: unfinished ? (label: l10n.calConnectLater, onPressed: _later) : null,
      note: l10n.calConnectNote,
    ),
  ];

  /// The button to Google's page, the [other] way on, and [note] under them.
  Widget _toGoogle({
    required String label,
    required ({String label, VoidCallback onPressed})? other,
    required String note,
  }) => Padding(
    padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.m),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.s,
      children: [
        PrimaryButton(label: label, busy: _connecting, onPressed: _connecting ? null : _connect),
        if (other != null) SecondaryButton(label: other.label, expand: true, onPressed: other.onPressed),
        BalancedText(
          note,
          textAlign: TextAlign.center,
          style: AppText.footnote.copyWith(color: AppColors.of(context).secondaryLabel),
        ),
      ],
    ),
  );
}

/// The number of a step, in a thin ring.
class _StepNumber extends StatelessWidget {
  const _StepNumber(this.number);

  final int number;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        border: Border.all(color: c.secondaryLabel),
        shape: BoxShape.circle,
      ),
      // In a ring that does not grow.
      child: Text(
        '$number',
        textScaler: TextScaler.noScaling,
        style: AppText.caption.copyWith(color: c.secondaryLabel),
      ),
    );
  }
}

/// 中斷連接, asked once, then done as far as this page goes ([CalendarLink]).
class _DisconnectRow extends ConsumerWidget {
  const _DisconnectRow({this.leave = false});

  /// Its page has nothing more to show then: back to the one before.
  final bool leave;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    return ListRow(
      title: l10n.calDisconnect,
      destructive: true,
      onTap: () async {
        // This row goes as it is done: a failure is said over whatever page is there.
        final feedback = Navigator.of(context).context;
        final link = ref.read(calendarLinkProvider.notifier);
        final scope = ref.read(churchWritesProvider).scope();
        final ok = await confirmDestructive(
          context,
          title: l10n.calDisconnectTitle,
          message: l10n.calDisconnectBody,
          action: l10n.calDisconnect,
        );
        if (!ok || !feedback.mounted) return;
        if (leave && context.mounted) Navigator.of(context).pop();
        await _sendLink(feedback, l10n, scope, () => link.disconnect(scope: scope));
      },
    );
  }
}

/// Sends a change of the church's calendar made in [scope]; one that fails is
/// said, to send again while still there. Leaving the page changes neither.
Future<void> _sendLink(BuildContext shell, L10n l10n, WriteScope scope, Future<void> Function() change) async {
  final feedback = Navigator.of(shell, rootNavigator: true).context;
  // Signed out meanwhile, the toast outlives the app's pages.
  bool told() => shell.mounted || scope.holds;
  Future<void> send() async {
    if (!feedback.mounted || !told()) return;
    // One that failed before gives way to this one.
    ScaffoldMessenger.of(feedback).hideCurrentSnackBar();
    try {
      await change();
    } catch (e) {
      if (!feedback.mounted || !told()) return;
      final failed = scope.holds ? errorText(l10n, e) : l10n.saveFailed;
      showChurchToast(scope, feedback, failed, onRetry: () => unawaited(send()));
    }
  }

  await send();
}

/// The account the church's calendar is connected by, by its email, and by
/// whom, as far as known.
class _AccountRow extends ConsumerWidget {
  const _AccountRow(this.settings, {this.orCalendar = false});

  final CalendarSettings settings;

  /// By the calendar's name when the email cannot be read, else not at all.
  final bool orCalendar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    // The account's own calendar is listed under its email.
    final account = ref.watch(_calendarListProvider).value?.where((cal) => cal.primary).firstOrNull?.id;
    final by = settings.connectedBy;
    final name = ref.watch(
      membersProvider.select((v) => v.value?.where((m) => m.uid == by).firstOrNull?.name),
    );
    final title = account ?? (orCalendar ? settings.calendarName : null);
    if (title == null) return const SizedBox.shrink();
    return ListRow(
      leading: const _GoogleMark(),
      title: title,
      subtitle: by == ref.watch(uidProvider)
          ? l10n.calConnectedByYou
          : name == null
          ? null
          : l10n.calConnectedBy(name),
    );
  }
}

/// 「Google 日曆」 of 帳號: the church's calendar syncs with my account though I
/// am no admin any more, and here is the way off it.
class MyCalendarConnectionScreen extends ConsumerWidget {
  const MyCalendarConnectionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final settings = ref.watch(shownCalendarSettingsProvider).value;
    final mine = settings != null && settings.usable && settings.connectedBy == ref.watch(uidProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.googleCalendar), actions: savingActions(const [])),
      body: ListView(
        children: [
          if (mine)
            ListSection(
              header: ref.watch(churchProvider).value?.name,
              footer: l10n.calNotAdminNote,
              children: [
                if (!ref.watch(_calendarListProvider).isLoading) _AccountRow(settings, orCalendar: true),
                const _DisconnectRow(leave: true),
              ],
            ),
        ],
      ),
    );
  }
}

/// The account connected, right under it the way off it (disconnecting then
/// connecting switches accounts), and its calendars.
class _Connected extends ConsumerWidget {
  const _Connected(this.settings);

  final CalendarSettings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final list = ref.watch(_calendarListProvider);
    final others = settings.connectedBy != null && settings.connectedBy != ref.watch(uidProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListSection(
          header: l10n.googleCalendar,
          children: [
            if (list.hasValue) _AccountRow(settings),
            if (others && settings.picked)
              ListRow(
                title: l10n.calTakeOver,
                tinted: true,
                chevron: false,
                onTap: () => context.push('/me/calendar/take-over'),
              ),
            const _DisconnectRow(),
          ],
        ),
        list.when(
          // The first call after a while can wait on a cold start.
          loading: () => const Padding(
            padding: EdgeInsets.all(Space.xl),
            child: Center(child: CircularProgressIndicator.adaptive()),
          ),
          error: (e, _) => ErrorRetry(message: l10n.loadFailed, onRetry: () => ref.invalidate(_calendarListProvider)),
          data: (calendars) => _CalendarPicker(calendars: calendars, settings: settings),
        ),
      ],
    );
  }
}

/// The account's calendars, the one in use marked. A tap marks it at once:
/// saving can wait on the backend waking up ([CalendarLink]).
class _CalendarPicker extends ConsumerWidget {
  const _CalendarPicker({required this.calendars, required this.settings});

  final List<CalendarChoice> calendars;
  final CalendarSettings settings;

  Future<void> _pick(BuildContext context, WidgetRef ref, CalendarChoice cal) async {
    final l10n = L10n.of(context);
    final feedback = Navigator.of(context).context;
    final link = ref.read(calendarLinkProvider.notifier);
    final scope = ref.read(churchWritesProvider).scope();
    final telemetry = ref.read(telemetryProvider);
    final first = !settings.picked;
    // The account's own holds its owner's private events too.
    if (cal.primary) {
      final use = await askChoice(
        context,
        title: l10n.calPrimaryTitle,
        message: l10n.calPrimaryBody,
        yes: l10n.calPrimaryUse,
        no: l10n.cancel,
      );
      if (use != true || !feedback.mounted) return;
    }
    await _sendLink(feedback, l10n, scope, () async {
      final done = await link.select(cal, scope: scope);
      if (done && first) telemetry.logEvent('calendar_connect');
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final picked = settings.picked ? settings.calendarId : null;
    final timeZone = _timeZoneDiffers(
      l10n,
      calendars.where((cal) => cal.id == picked).firstOrNull?.timeZone,
      ref.watch(churchTimeZoneProvider),
    );
    return ListSection(
      header: l10n.calPickCalendar,
      footer: [l10n.calPickFooter, ?timeZone].join('\n'),
      children: [
        for (final cal in calendars)
          ListRow(
            title: cal.name,
            subtitle: cal.primary ? l10n.calPrimary : null,
            selected: cal.id == picked,
            // The one in use has nothing to change.
            onTap: cal.id == picked ? () {} : () => _pick(context, ref, cal),
          ),
      ],
    );
  }
}

/// Google's G on white, as on its sign-in button and on 登入方式.
class _GoogleMark extends StatelessWidget {
  const _GoogleMark();

  @override
  Widget build(BuildContext context) => Container(
    width: 22,
    height: 22,
    alignment: Alignment.center,
    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
    child: Image.asset('assets/icons/google_g.png', width: 14, height: 14, excludeFromSemantics: true),
  );
}
