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
  String? Function(Object error)? undoError,
}) {
  if (!scope.holds || (onUndo ?? onRetry ?? action) == null) return showToast(context, message, duration: duration);
  showToast(
    context,
    message,
    duration: duration,
    onUndo: onUndo,
    onRetry: onRetry,
    action: action,
    undoError: undoError,
    // Tapped as the toast is going: nothing done, nothing said.
    live: () => scope.holds,
    around: (text) => _WhileIn(live: () => scope.holds, child: text),
  );
}

/// [showToast] of a change to my own account that did not save, whichever
/// church is open: once [live] says another is signed in, 重試 does nothing
/// and the toast goes away.
void showAccountRetryToast(
  BuildContext context,
  String message, {
  required bool Function() live,
  required VoidCallback onRetry,
}) {
  if (!live()) return showToast(context, message);
  showToast(
    context,
    message,
    onRetry: onRetry,
    live: live,
    around: (text) => _WhileIn(live: live, child: text),
  );
}

/// [showDeferredUndo] of something done in [scope]: [commit] is sent to its
/// church, whichever is open by then, but not in another account's name.
/// Signed in to another, it is not sent, and [onUndo] shows it again.
void showChurchDeferredUndo(
  WriteScope scope,
  BuildContext context,
  String message, {
  required Future<void> Function() commit,
  required VoidCallback onUndo,
  void Function(Object error)? onError,
}) => showDeferredUndo(
  context,
  message,
  commit: () async => scope.sameAccount ? await commit() : onUndo(),
  onUndo: onUndo,
  onError: onError,
);

/// Takes the toast [child] is in away once a change of church or account
/// leaves it no longer [live], or as it comes up, when that happened while
/// it waited for the one before.
class _WhileIn extends ConsumerStatefulWidget {
  const _WhileIn({required this.live, required this.child});

  final bool Function() live;
  final Widget child;

  @override
  ConsumerState<_WhileIn> createState() => _WhileInState();
}

class _WhileInState extends ConsumerState<_WhileIn> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  void _check() {
    if (mounted && !widget.live()) ScaffoldMessenger.of(context).hideCurrentSnackBar();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(currentChurchIdProvider, (_, _) => _check());
    ref.listen(uidProvider, (_, _) => _check());
    return widget.child;
  }
}
