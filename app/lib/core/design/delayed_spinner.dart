import 'dart:async';

import 'package:flutter/material.dart';

/// What a page shows while it has nothing to show yet, not even what this
/// device read last time: nothing for the first second, then a spinner in
/// the middle. Read within the second, the page comes in with no spinner
/// at all.
class DelayedSpinner extends StatefulWidget {
  const DelayedSpinner({super.key});

  /// How long the page stays blank before the spinner shows.
  static const delay = Duration(seconds: 1);

  @override
  State<DelayedSpinner> createState() => _DelayedSpinnerState();
}

class _DelayedSpinnerState extends State<DelayedSpinner> {
  late final Timer _timer;
  var _shown = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(DelayedSpinner.delay, () => setState(() => _shown = true));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _shown ? const Center(child: CircularProgressIndicator.adaptive()) : const SizedBox.shrink();
}
