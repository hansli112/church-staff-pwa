import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../domain/limits.dart';
import '../../domain/shown_roster.dart';
import '../../l10n/app_localizations.dart';

/// 沒有聚會, or 沒有聚會・{reason} with why: one line, each language's own
/// joiner.
String noServiceLine(L10n l10n, String? reason) =>
    reason == null || reason.isEmpty ? l10n.noService : l10n.noServiceBecause(reason);

/// What a day with no meeting says after 沒有聚會: why, or the day its
/// meeting was moved to (改到別天, #93); null for neither.
String? offReasonOf(L10n l10n, ShownRoster shown) => switch (shown.roster.movedTo) {
  final to? => l10n.movedTo(DateFormat.MMMd().format(to.midnight)),
  null => shown.reason,
};

/// Whether 沒有聚會 is written down, a character a line, in [locale]:
/// Chinese and Japanese, which are written that way too. Korean and
/// English keep their lines across.
bool writesDown(Locale locale) => locale.languageCode == 'zh' || locale.languageCode == 'ja';

/// The faint stripes under a day with no meeting: [fill], then a hairline
/// of [line], at 135°.
abstract final class NoServiceStripes {
  static const light = (fill: Color(0xFFF7F7F9), line: Color(0xFFE3E3E8));
  static const dark = (fill: Color(0xFF141416), line: Color(0xFF2A2A2D));

  static ({Color fill, Color line}) of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

/// 7 of the fill, 1 of the line, repeated across at 135°.
class _Stripes extends CustomPainter {
  const _Stripes(this.fill, this.line);

  final Color fill;
  final Color line;

  static const _gap = 7.0;
  static const _width = 1.0;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = fill);
    canvas.save();
    canvas.clipRect(rect);
    final paint = Paint()
      ..color = line
      ..strokeWidth = _width;
    // Lines x + y = c, (_gap + _width) apart across them.
    final step = (_gap + _width) * math.sqrt2;
    for (var c = step / 2; c < size.width + size.height + step; c += step) {
      canvas.drawLine(Offset(c, 0), Offset(c - size.height, size.height), paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Stripes old) => old.fill != fill || old.line != line;
}

/// A day with no meeting over all its rows: the stripes, edge to edge, and
/// [NoServiceCard] in the middle. As tall as it is given, or [height]
/// where it is measured for its width (the picture's table); it makes no
/// row taller, its card smaller if it must.
class NoServiceBlock extends StatelessWidget {
  const NoServiceBlock({super.key, this.reason = '', this.height, this.onTap});

  final String reason;
  final double? height;
  final VoidCallback? onTap;

  /// The widest a card written across is in the picture.
  static const _pictureWidth = 120.0;

  @override
  Widget build(BuildContext context) {
    final stripes = NoServiceStripes.of(context);
    Widget card(double height, double width) => Padding(
      padding: const EdgeInsets.all(Space.xs),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: math.max(0, width - Space.xs * 2)),
            child: NoServiceCard(reason: reason, height: height - Space.xs * 2),
          ),
        ),
      ),
    );
    Widget block = CustomPaint(
      painter: _Stripes(stripes.fill, stripes.line),
      child: switch (height) {
        final h? => SizedBox(height: h, child: card(h, _pictureWidth + Space.xs * 2)),
        null => LayoutBuilder(builder: (context, box) => card(box.maxHeight, box.maxWidth)),
      },
    );
    if (onTap != null) {
      block = GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: block);
    }
    return block;
  }
}

/// 沒有聚會 on a small card, with why: down, a character a line, why in
/// columns to its left, where [writesDown]; else across, why under it.
/// Screen readers hear it as one line.
class NoServiceCard extends StatelessWidget {
  const NoServiceCard({super.key, this.reason = '', this.height = double.infinity});

  final String reason;

  /// The height it fits in: why goes on in another column past it.
  final double height;

  static const _padding = EdgeInsets.symmetric(vertical: 12, horizontal: 6);
  static const _wordsStyle = TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.2);
  static const _reasonStyle = TextStyle(fontSize: 13, fontWeight: FontWeight.w400, height: 1.2);

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final words = l10n.noService;
    final wordsStyle = _wordsStyle.copyWith(color: c.label);
    final reasonStyle = _reasonStyle.copyWith(color: c.secondaryLabel);
    final Widget inside;
    if (writesDown(Localizations.localeOf(context))) {
      // As many characters a column as fit, and never fewer than 沒有聚會's.
      final scale = MediaQuery.textScalerOf(context);
      final fits = ((height - _padding.vertical) / scale.scale(_reasonStyle.fontSize! * _reasonStyle.height!)).floor();
      final perColumn = math.max(words.characters.length, fits);
      final chars = reason.characters.toList();
      final columns = [
        for (var i = 0; i < chars.length; i += perColumn) chars.sublist(i, math.min(i + perColumn, chars.length)),
      ];
      inside = Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Read from the right: the last column of why furthest left.
          for (final column in columns.reversed) ...[
            Text(column.join('\n'), style: reasonStyle, textAlign: TextAlign.center),
            const SizedBox(width: 3),
          ],
          if (columns.isNotEmpty) const SizedBox(width: 1),
          Text(words.characters.join('\n'), style: wordsStyle, textAlign: TextAlign.center),
        ],
      );
    } else {
      inside = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(words, style: wordsStyle, textAlign: TextAlign.center),
          if (reason.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(reason, style: reasonStyle, textAlign: TextAlign.center, maxLines: 4, overflow: TextOverflow.ellipsis),
          ],
        ],
      );
    }
    return Semantics(
      container: true,
      label: noServiceLine(l10n, reason),
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: c.separator, width: 0.5),
          ),
          child: Padding(padding: _padding, child: inside),
        ),
      ),
    );
  }
}

/// 沒有聚會的原因: one line, at most [TextLimits.noServiceReason]
/// characters; 完成 closes with what is typed (empty for none).
class NoServiceReasonSheet extends StatefulWidget {
  const NoServiceReasonSheet({super.key, required this.initial});

  final String initial;

  @override
  State<NoServiceReasonSheet> createState() => _NoServiceReasonSheetState();
}

class _NoServiceReasonSheetState extends State<NoServiceReasonSheet> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return UnsavedChanges(
      changed: () => _text.text.trim() != widget.initial,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SheetBar(
                title: l10n.noServiceReasonTitle,
                actions: [SecondaryButton(label: l10n.done, onPressed: () => Navigator.pop(context, _text.text))],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.m),
                child: TextField(
                  controller: _text,
                  autofocus: true,
                  maxLength: TextLimits.noServiceReason,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(hintText: l10n.noServiceReasonHint),
                  onSubmitted: (v) => Navigator.pop(context, v),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
