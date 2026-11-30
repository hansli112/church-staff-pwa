import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../links.dart';
import 'tokens.dart';

/// [text] with its web addresses tappable, opening out of the app; each
/// shown without its https://, and read out whole. A 。 or ) after one is
/// not part of it. Put in a [SelectionArea], it can be selected and copied
/// too, its links still opening with a tap.
class LinkedText extends StatefulWidget {
  const LinkedText(this.text, {super.key, this.style, this.maxLines});

  final String text;
  final TextStyle? style;

  /// At most this many lines, the rest cut with an ellipsis; a link cut
  /// off is not tapped.
  final int? maxLines;

  @override
  State<LinkedText> createState() => _LinkedTextState();
}

final _link = RegExp(r'https?://[^\s<>"「」（）]+[^\s<>"「」（）.,;:!?。，、；：！？)\]]', caseSensitive: false);

class _LinkedTextState extends State<LinkedText> {
  final _taps = <TapGestureRecognizer>[];

  @override
  void dispose() {
    for (final t in _taps) {
      t.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    for (final t in _taps) {
      t.dispose();
    }
    _taps.clear();
    final c = AppColors.of(context);
    final spans = <InlineSpan>[];
    var at = 0;
    for (final m in _link.allMatches(widget.text)) {
      final url = m.group(0)!;
      // One that is no address after all stays plain text.
      final uri = Uri.tryParse(url);
      if (uri == null) continue;
      if (m.start > at) spans.add(TextSpan(text: widget.text.substring(at, m.start)));
      final tap = TapGestureRecognizer()..onTap = () => unawaited(openLink(uri, mode: LaunchMode.externalApplication));
      _taps.add(tap);
      spans.add(
        TextSpan(
          text: url.replaceFirst(RegExp('^https?://', caseSensitive: false), ''),
          style: TextStyle(color: c.accent),
          recognizer: tap,
          semanticsLabel: url,
        ),
      );
      at = m.end;
    }
    final overflow = widget.maxLines == null ? null : TextOverflow.ellipsis;
    if (spans.isEmpty) return Text(widget.text, style: widget.style, maxLines: widget.maxLines, overflow: overflow);
    if (at < widget.text.length) spans.add(TextSpan(text: widget.text.substring(at)));
    return Text.rich(
      TextSpan(children: spans),
      style: widget.style,
      maxLines: widget.maxLines,
      overflow: overflow,
    );
  }
}
