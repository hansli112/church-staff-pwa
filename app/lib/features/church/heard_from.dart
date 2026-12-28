import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../data/backend.dart';
import '../../l10n/app_localizations.dart';
import '../../state/app_build.dart';
import '../../state/providers.dart';
import '../../state/session.dart';
import 'add_to_home.dart';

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
/// app. One tap answers and goes on; 略過 goes on too. Either way it is
/// asked this once, and the answer is sent behind: nothing waits for it.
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

  void _goOn() => goAfterJoining(context, ref, widget.churchId);

  Future<void> _answer(HeardFrom answer) async {
    if (_picked != null) return;
    setState(() => _picked = answer);
    // Lost if refused or offline: not worth holding anyone up, or asking again.
    unawaited(ref.read(backendProvider).cloud.setHeardFrom(widget.churchId, answer).catchError((Object _) {}));
    ref.read(telemetryProvider).logEvent('heard_from', {'answer': answer.code});
    await Future<void>.delayed(_ticked);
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
          child: SecondaryButton(label: l10n.heardFromSkip, expand: true, onPressed: _picked == null ? _goOn : null),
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
