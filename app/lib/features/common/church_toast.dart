import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/components.dart';
import '../../state/church_writes.dart';
import '../../state/providers.dart';

/// [showToast] of something done in [scope], taken as it was begun: its
/// 復原, 重試 or [action] is never sent to another church or by another
/// account. Already elsewhere, only [message] is said; going elsewhere
/// while it shows takes it away.
void showChurchToast(
  WriteScope scope,
  BuildContext context,
  String message, {
  FutureOr<void> Function()? onUndo,
  VoidCallback? onRetry,
  ({String label, VoidCallback onPressed})? action,
  Duration duration = const Duration(seconds: 5),
}) {
  if (!scope.holds || (onUndo ?? onRetry ?? action) == null) return showToast(context, message, duration: duration);
  // Tapped as the toast is going: nothing.
  VoidCallback here(VoidCallback act) => () {
    if (scope.holds) act();
  };
  showToast(
    context,
    message,
    duration: duration,
    onUndo: onUndo == null
        ? null
        : () {
            scope.check();
            return onUndo();
          },
    onRetry: onRetry == null ? null : here(onRetry),
    action: action == null ? null : (label: action.label, onPressed: here(action.onPressed)),
    around: (text) => _WhileIn(scope: scope, child: text),
  );
}

/// Takes the toast [child] is in away once the reader has left [scope].
class _WhileIn extends ConsumerWidget {
  const _WhileIn({required this.scope, required this.child});

  final WriteScope scope;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void check() {
      if (!scope.holds) ScaffoldMessenger.of(context).hideCurrentSnackBar();
    }

    ref.listen(currentChurchIdProvider, (_, _) => check());
    ref.listen(uidProvider, (_, _) => check());
    return child;
  }
}
