import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/links.dart';
import '../../data/backend.dart';
import '../../l10n/app_localizations.dart';
import '../../state/current_church.dart';
import '../church/links.dart';
import '../common/errors.dart';
import '../common/saving_indicator.dart';

/// The way in to 服事加到手機日曆, a row of 設定; to have it elsewhere, put it there.
class PhoneCalendarRow extends StatelessWidget {
  const PhoneCalendarRow({super.key});

  @override
  Widget build(BuildContext context) => ListRow(
    leading: const IconTile(Symbols.calendar_month_rounded, color: TileColors.church),
    title: L10n.of(context).phoneCalendar,
    onTap: () => context.push('/me/phone-calendar'),
  );
}

/// My link in this church, read once when the page opens.
final _linkProvider = AsyncNotifierProvider.autoDispose<_Link, String>(_Link.new);

class _Link extends AsyncNotifier<String> {
  Future<String>? _resetting;

  @override
  Future<String> build() => openChurch(ref).phoneCalendar.url();

  /// The link to give out: asked for again if it could not be read, and the
  /// new one while it is being reset, never the old.
  Future<String> current() {
    if (_resetting case final next?) return next;
    if (state.hasError && !state.isLoading) ref.invalidateSelf();
    return future;
  }

  Future<void> reset() async {
    final next = _resetting = ref.churchData.phoneCalendar.reset();
    try {
      final url = await next;
      if (ref.mounted) state = AsyncData(url);
    } catch (_) {
      // Its answer may have been lost on the way: which link works is asked
      // again when it is next needed, not guessed.
      if (ref.mounted) ref.invalidateSelf();
      rethrow;
    } finally {
      _resetting = null;
    }
  }
}

/// Why the link could not be had. Offline, 「連線後才能儲存」 is for saving;
/// nothing is saved here.
String _linkErrorText(L10n l10n, Object e) =>
    e is CloudException && e.code == CloudErrorCode.unavailable ? l10n.errNetwork : errorText(l10n, e);

/// Does [use] with my link, or says why there is none.
Future<void> _withLink(BuildContext context, WidgetRef ref, Future<void> Function(String url) use) async {
  final l10n = L10n.of(context);
  try {
    final url = await ref.read(_linkProvider.notifier).current();
    if (context.mounted) await use(url);
  } catch (e) {
    if (context.mounted) showToast(context, _linkErrorText(l10n, e));
  }
}

Future<void> _copy(BuildContext context, WidgetRef ref) => _withLink(
  context,
  ref,
  (url) => copyText(context, url, copied: L10n.of(context).linkCopied),
);

/// 服事加到手機日曆: my own 服事 in the phone's calendar, by a private link
/// it subscribes to (functions/src/calendarFeed.ts). On an iPhone or a Mac,
/// the Calendar app takes it at a tap; elsewhere, Google Calendar's steps.
class PhoneCalendarScreen extends ConsumerWidget {
  const PhoneCalendarScreen({super.key});

  Future<void> _subscribe(BuildContext context, WidgetRef ref) => _withLink(context, ref, (url) async {
    final opened = await openLink(
      Uri.parse(url.replaceFirst(RegExp('^https?:'), 'webcal:')),
      mode: LaunchMode.externalApplication,
      // A new tab would stay behind, empty.
      webOnlyWindowName: '_self',
    );
    if (!opened && context.mounted) showToast(context, L10n.of(context).errUnknown);
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The web version's is the platform its browser runs on.
    final apple = const {TargetPlatform.iOS, TargetPlatform.macOS}.contains(Theme.of(context).platform);
    if (!apple) return const GoogleCalendarStepsScreen();
    // Read ahead: Safari opens the calendar only right after the tap.
    ref.watch(_linkProvider);
    final l10n = L10n.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.phoneCalendar), actions: const [SavingIndicator()]),
      body: ListView(
        children: [
          ListSection(
            footer: l10n.phoneCalendarFooter,
            children: [
              ListRow(title: l10n.phoneCalendarIphone, tinted: true, onTap: () => _subscribe(context, ref)),
              ListRow(title: l10n.phoneCalendarGoogle, onTap: () => context.push('/me/phone-calendar/google')),
            ],
          ),
          ListSection(
            footer: l10n.phoneCalendarResetFooter,
            children: [
              ListRow(title: l10n.copyPageUrl, tinted: true, onTap: () => _copy(context, ref)),
              const _ResetRow(),
            ],
          ),
        ],
      ),
    );
  }
}

/// How to add it to Google Calendar, which takes a calendar's address only
/// on a computer (https://support.google.com/calendar/answer/37100).
class GoogleCalendarStepsScreen extends ConsumerWidget {
  const GoogleCalendarStepsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final link = ref.watch(_linkProvider);
    final action = TextButton.styleFrom(
      foregroundColor: c.accent,
      padding: EdgeInsets.zero,
      minimumSize: Size(Space.minTap(Theme.of(context).platform), Space.minTap(Theme.of(context).platform)),
      alignment: AlignmentDirectional.centerStart,
      textStyle: AppText.body,
    );
    return Scaffold(
      appBar: AppBar(title: Text(l10n.phoneCalendar), actions: const [SavingIndicator()]),
      body: ListView(
        children: [
          ListSection(
            footer: l10n.phoneCalendarGoogleFooter,
            children: [
              _Step(
                1,
                l10n.phoneCalendarStepSend,
                below: [
                  Text(
                    link.hasError && !link.isLoading ? _linkErrorText(l10n, link.error!) : link.value ?? '',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.subheadline.copyWith(color: c.secondaryLabel),
                  ),
                  Wrap(
                    spacing: Space.l,
                    children: [
                      TextButton(style: action, onPressed: () => _copy(context, ref), child: Text(l10n.copyPageUrl)),
                      TextButton(
                        style: action,
                        onPressed: () => _withLink(
                          context,
                          ref,
                          (url) => shareText(context, url, copied: l10n.linkCopied),
                        ),
                        child: Text(l10n.share),
                      ),
                    ],
                  ),
                ],
              ),
              _Step(2, l10n.phoneCalendarStepOpen),
              _Step(3, l10n.phoneCalendarStepAdd),
              _Step(4, l10n.phoneCalendarStepPaste),
            ],
          ),
          ListSection(footer: l10n.phoneCalendarResetFooter, children: const [_ResetRow()]),
        ],
      ),
    );
  }
}

/// 重設連結, asked first; the page stays there to use while it is done.
class _ResetRow extends ConsumerStatefulWidget {
  const _ResetRow();

  @override
  ConsumerState<_ResetRow> createState() => _ResetRowState();
}

class _ResetRowState extends ConsumerState<_ResetRow> {
  bool _resetting = false;

  Future<void> _reset() async {
    final l10n = L10n.of(context);
    final ok = await confirmDestructive(
      context,
      title: l10n.phoneCalendarResetTitle,
      message: l10n.phoneCalendarResetMessage,
      action: l10n.phoneCalendarResetAction,
    );
    if (!ok || !mounted) return;
    setState(() => _resetting = true);
    // Said on the page under this one, should this one be left meanwhile.
    final feedback = Navigator.of(context).context;
    String said;
    try {
      await ref.read(_linkProvider.notifier).reset();
      said = l10n.phoneCalendarResetDone;
    } catch (e) {
      said = errorText(l10n, e);
    }
    if (feedback.mounted) showToast(feedback, said);
    if (mounted) setState(() => _resetting = false);
  }

  @override
  Widget build(BuildContext context) => ListRow(
    title: L10n.of(context).phoneCalendarReset,
    tinted: true,
    onTap: _resetting ? null : _reset,
  );
}

/// Step [number]: what to do, and [below] it what it needs.
class _Step extends StatelessWidget {
  const _Step(this.number, this.text, {this.below = const []});

  final int number;
  final String text;
  final List<Widget> below;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: Space.minTap(Theme.of(context).platform)),
      child: Padding(
        padding: EdgeInsets.fromLTRB(Space.m, 11, Space.m, below.isEmpty ? 11 : 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 28),
              child: Text('$number', style: AppText.body.copyWith(color: c.secondaryLabel)),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(text, style: AppText.body.copyWith(color: c.label)),
                  ...below,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
