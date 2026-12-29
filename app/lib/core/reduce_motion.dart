import 'package:flutter/material.dart';

/// The iPhone's 減少動態效果 is only [MediaQueryData.reduceMotion]; Flutter
/// sets [MediaQueryData.disableAnimations] for Android's 移除動畫 and the
/// browser's setting, not for it. Below this, either one sets
/// disableAnimations, so the app asks for that alone.
///
/// Framework animations (page and sheet slides) do not read it from here,
/// and stay the platform's.
class StillForReducedMotion extends StatelessWidget {
  const StillForReducedMotion({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return MediaQuery(
      data: mq.copyWith(disableAnimations: mq.disableAnimations || mq.reduceMotion),
      child: child,
    );
  }
}
