import 'package:flutter/material.dart';

import '../../core/design/components.dart';
import '../../l10n/app_localizations.dart';

/// Says on [child], where the web lands after Google, that the church's
/// calendar is now connected by me ([result] `takenOver`). In the phone app
/// the page itself says so, as it is done (CalendarSettingsScreen).
class TakenOverToast extends StatefulWidget {
  const TakenOverToast(this.result, {super.key, required this.child});

  final String? result;
  final Widget child;

  @override
  State<TakenOverToast> createState() => _TakenOverToastState();
}

class _TakenOverToastState extends State<TakenOverToast> {
  @override
  void initState() {
    super.initState();
    if (widget.result != 'takenOver') return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showToast(context, L10n.of(context).calTakenOver);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
