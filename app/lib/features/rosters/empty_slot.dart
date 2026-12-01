import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/design/tokens.dart';

/// A duty nobody is on yet: a dashed box with a ＋, as an open place, not
/// 「待定」, which is left so on purpose (先空著). In 安排服事's table at the
/// start of the cell, under the duty's name, as names are: a column cut at
/// the screen's edge still shows both. [wide]: across the row, the only
/// duty shown, with no name above it; else as wide as the room it has, up
/// to a ＋'s box. On the day's own page where the names would be.
class EmptySlot extends StatelessWidget {
  const EmptySlot({super.key, this.wide = false});

  final bool wide;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: wide ? double.infinity : Space.xxl + Space.s),
      child: CustomPaint(
        // tertiaryLabel: 3:1 or better, as a control's edge needs.
        painter: _Dashes(c.tertiaryLabel),
        child: SizedBox(
          height: Space.minTap(Theme.of(context).platform) - Space.s,
          width: double.infinity,
          child: Icon(Symbols.add_rounded, size: 20, color: c.tertiaryLabel),
        ),
      ),
    );
  }
}

class _Dashes extends CustomPainter {
  const _Dashes(this.color);

  final Color color;

  // Every empty cell is the same size: its dashes are measured out once.
  static final _paths = <Size, Path>{};

  static Path _dashed(Size size) {
    final box = RRect.fromRectAndRadius((Offset.zero & size).deflate(0.5), const Radius.circular(Radii.s));
    final dashes = Path();
    for (final metric in (Path()..addRRect(box)).computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 7) {
        dashes.addPath(metric.extractPath(at, math.min(at + 4, metric.length)), Offset.zero);
      }
    }
    return dashes;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    if (_paths.length > 8 && !_paths.containsKey(size)) _paths.clear();
    canvas.drawPath(_paths.putIfAbsent(size, () => _dashed(size)), paint);
  }

  @override
  bool shouldRepaint(_Dashes old) => old.color != color;
}
