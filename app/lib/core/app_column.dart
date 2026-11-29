import 'dart:math' as math;

import 'package:flutter/material.dart';

/// On a wide window (a desktop browser, a tablet) the app keeps a
/// phone-to-tablet width in the middle instead of stretching rows and
/// toasts edge to edge. Dialogs and sheets open inside it too.
class AppColumn extends StatelessWidget {
  const AppColumn({super.key, required this.child});

  static const maxWidth = 640.0;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    if (mq.size.width <= maxWidth) return child;
    final margin = (mq.size.width - maxWidth) / 2;
    EdgeInsets inside(EdgeInsets e) => e.copyWith(
      left: math.max(0, e.left - margin),
      right: math.max(0, e.right - margin),
    );
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Center(
        child: SizedBox(
          width: maxWidth,
          child: MediaQuery(
            // The margins beside the column already keep it clear of the
            // notch and the rounded corners, so SafeAreas inside it leave
            // at the sides only what the margins do not cover.
            data: mq.copyWith(
              size: Size(maxWidth, mq.size.height),
              padding: inside(mq.padding),
              viewPadding: inside(mq.viewPadding),
              viewInsets: inside(mq.viewInsets),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
