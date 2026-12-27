import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/app_localizations.dart';
import '../../state/providers.dart';

/// 重新整理 in an app bar, on the web only: a mouse cannot pull a page down
/// as a finger does, and the pull is no way for the keyboard either. In
/// the app there is only the pull. Off while [onRefresh] reads.
class RefreshButton extends ConsumerStatefulWidget {
  const RefreshButton({super.key, required this.onRefresh});

  final Future<void> Function() onRefresh;

  @override
  ConsumerState<RefreshButton> createState() => _RefreshButtonState();
}

class _RefreshButtonState extends ConsumerState<RefreshButton> {
  bool _reading = false;

  Future<void> _refresh() async {
    setState(() => _reading = true);
    try {
      await widget.onRefresh();
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(isWebProvider) || ref.watch(hideRefreshProvider)) return const SizedBox.shrink();
    return IconButton(
      tooltip: L10n.of(context).refresh,
      icon: const Icon(Symbols.refresh_rounded),
      onPressed: _reading ? null : _refresh,
    );
  }
}
