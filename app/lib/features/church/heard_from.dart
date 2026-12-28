import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../data/backend.dart';
import '../../l10n/app_localizations.dart';
import '../../state/app_build.dart';
import '../../state/device_flag.dart';
import '../../state/providers.dart';
import '../../state/session.dart';
import '../../state/web_page.dart';
import 'add_to_home.dart';

/// Whether this device has answered or skipped the question for a church:
/// a reload or the browser's back button comes to the page again.
final heardFromAskedProvider = NotifierProvider.family<DeviceFlag, bool, String>(
  (churchId) => DeviceFlag('heard_from_asked_$churchId'),
);

/// [answer] as the screen words it. [store]: the phone's own, or null to
/// name both.
String heardFromLabel(L10n l10n, HeardFrom answer, {AppStore? store}) => switch (answer) {
  HeardFrom.friend => l10n.heardFromFriend,
  HeardFrom.chatGroup => l10n.heardFromChatGroup,
  HeardFrom.search => l10n.heardFromSearch,
  HeardFrom.appStore => l10n.heardFromStoreSearch(store?.name ?? 'both'),
  HeardFrom.instagram => 'Instagram',
  HeardFrom.facebook => 'Facebook',
  HeardFrom.threads => 'Threads',
  HeardFrom.youtube => 'YouTube',
  HeardFrom.other => l10n.heardFromOther,
};

/// Right after creating church [churchId]: where its maker heard of the
/// app. One tap answers and goes on; 略過 goes on too. Either way this
/// device asks once, and nothing waits for the answer's send, but for a
/// short while before a page load would drop it.
class HeardFromScreen extends ConsumerStatefulWidget {
  const HeardFromScreen({super.key, required this.churchId});

  final String churchId;

  @override
  ConsumerState<HeardFromScreen> createState() => _HeardFromScreenState();
}

class _HeardFromScreenState extends ConsumerState<HeardFromScreen> {
  HeardFrom? _picked;

  /// Long enough to see the tick before the page goes.
  static const _ticked = Duration(milliseconds: 300);

  /// The longest the answer's send holds up a page load.
  static const _sendWait = Duration(seconds: 3);

  late final void Function() _stopWatching;

  @override
  void initState() {
    super.initState();
    // The browser's 上一頁 may show this page as it was left, a choice
    // ticked and nothing to tap, or load it anew.
    _stopWatching = ref.read(watchPageRestoredProvider)(_leaveIfAsked);
    WidgetsBinding.instance.addPostFrameCallback((_) => _leaveIfAsked());
  }

  @override
  void dispose() {
    _stopWatching();
    super.dispose();
  }

  /// Back here after answering: home, not onward again, which on a phone's
  /// browser would load the page that 上一頁 just left.
  void _leaveIfAsked() {
    if (mounted && ref.read(heardFromAskedProvider(widget.churchId))) context.go('/home');
  }

  void _markAsked() => ref.read(heardFromAskedProvider(widget.churchId).notifier).mark();

  void _goOn() => goAfterJoining(context, ref, widget.churchId);

  void _skip() {
    _markAsked();
    _goOn();
  }

  Future<void> _answer(HeardFrom answer) async {
    if (_picked != null) return;
    setState(() => _picked = answer);
    _markAsked();
    // Lost if refused or offline: not worth holding anyone up, or asking again.
    final send = ref.read(backendProvider).cloud.setHeardFrom(widget.churchId, answer).catchError((Object _) {});
    ref.read(telemetryProvider).logEvent('heard_from', {'answer': answer.code});
    await Future.wait([
      Future<void>.delayed(_ticked),
      if (joiningLoadsPage(ref, widget.churchId)) send.timeout(_sendWait, onTimeout: () {}),
    ]);
    if (mounted) _goOn();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Scaffold(
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.l, vertical: Space.s),
          child: SecondaryButton(label: l10n.heardFromSkip, expand: true, onPressed: _picked == null ? _skip : null),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: Space.m),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.l),
                  child: BalancedText(l10n.heardFromQuestion, style: AppText.title),
                ),
                const SizedBox(height: Space.s),
                ListSection(
                  children: [
                    for (final answer in HeardFrom.values)
                      ListRow(
                        title: heardFromLabel(l10n, answer, store: AppStore.current),
                        selected: _picked == answer,
                        onTap: () => _answer(answer),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
