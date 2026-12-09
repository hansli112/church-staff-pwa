import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../state/providers.dart';

/// 「儲存中…」 in an app bar once a change, already shown, has gone
/// unconfirmed for a second: one confirmed sooner never shows. After
/// [stuckAfter] (or with no connection, which a write waits on the same
/// way) it stops spinning and says 尚未儲存. Takes no room, so nothing
/// beside it moves as it comes and goes.
class SavingIndicator extends ConsumerStatefulWidget {
  const SavingIndicator({super.key});

  /// How long a change may be unconfirmed before it shows at all.
  static const showAfter = Duration(seconds: 1);

  /// How long it may be unconfirmed before it says it is not saved.
  static const stuckAfter = Duration(seconds: 8);

  @override
  ConsumerState<SavingIndicator> createState() => _SavingIndicatorState();
}

class _SavingIndicatorState extends ConsumerState<SavingIndicator> {
  Timer? _show;
  Timer? _stuck;
  bool _shown = false;
  bool _isStuck = false;

  void _start() {
    _show ??= Timer(SavingIndicator.showAfter, () {
      if (mounted) setState(() => _shown = true);
    });
    _stuck ??= Timer(SavingIndicator.stuckAfter, () {
      if (mounted) setState(() => _isStuck = true);
    });
  }

  void _stop() {
    _show?.cancel();
    _stuck?.cancel();
    _show = _stuck = null;
    _shown = _isStuck = false;
  }

  @override
  void dispose() {
    _show?.cancel();
    _stuck?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final saving = ref.watch(savingProvider).value ?? false;
    if (saving) {
      _start();
    } else {
      _stop();
    }
    if (!saving || !_shown) return const SizedBox.shrink();
    final c = AppColors.of(context);
    final l10n = L10n.of(context);
    final style = AppText.footnote.copyWith(color: c.secondaryLabel);
    // The app bar's own colour, fading in on the leading side: a title long
    // enough to reach it goes under it rather than through it.
    final bar = Theme.of(context).appBarTheme.backgroundColor ?? c.background;
    // Laid out as nothing, drawn to the left of where it stands.
    return SizedBox(
      width: 0,
      height: 0,
      child: OverflowBox(
        alignment: AlignmentDirectional.centerEnd,
        minWidth: 0,
        maxWidth: double.infinity,
        maxHeight: double.infinity,
        child: Semantics(
          liveRegion: true,
          child: IntrinsicHeight(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: Space.m,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: AlignmentDirectional.centerStart,
                        end: AlignmentDirectional.centerEnd,
                        colors: [bar.withValues(alpha: 0), bar],
                      ),
                    ),
                  ),
                ),
                ColoredBox(
                  color: bar,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(end: Space.s),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!_isStuck) ...[
                          SizedBox.square(
                            dimension: 12,
                            child: CircularProgressIndicator.adaptive(
                              strokeWidth: 1.5,
                              valueColor: AlwaysStoppedAnimation(c.secondaryLabel),
                            ),
                          ),
                          const SizedBox(width: Space.xs),
                        ],
                        Text(_isStuck ? l10n.notSaved : l10n.saving, style: style, softWrap: false),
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

/// An app bar's [actions] with [SavingIndicator] before them, as one: iOS
/// centres the title only while there are fewer than two.
List<Widget> savingActions(List<Widget> actions) => [
  Row(mainAxisSize: MainAxisSize.min, children: [const SavingIndicator(), ...actions]),
];
