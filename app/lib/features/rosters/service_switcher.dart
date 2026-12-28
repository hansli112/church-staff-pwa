import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/design/tokens.dart';
import '../../domain/models.dart';

/// Switching between services, on 服事表 and 安排服事 (#310): a segmented
/// control under the bar while every name fits it ([ServiceSegments.fits]),
/// else the current one as the bar's title ([ServiceTitle]).
class ServiceSegments extends StatelessWidget {
  const ServiceSegments({super.key, required this.services, required this.selected, required this.onSelected});

  final List<Service> services;
  final String selected;
  final ValueChanged<String> onSelected;

  static const _most = 5;

  /// A segment's own, both sides.
  static const _padding = 24.0;

  /// Whether every one of [services] shows whole in [width] shared evenly:
  /// all names count, so the control stays whichever is chosen.
  static bool fits(BuildContext context, List<Service> services, double width) {
    if (services.length > _most) return false;
    final style = Theme.of(context).segmentedButtonTheme.style?.textStyle?.resolve({WidgetState.selected});
    final cell = width / services.length;
    return services.every((s) => textSize(context, s.name, style).width + _padding <= cell);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.s),
    child: SizedBox(
      width: double.infinity,
      child: SegmentedButton<String>(
        showSelectedIcon: false,
        segments: [for (final s in services) ButtonSegment(value: s.id, label: Text(s.name, maxLines: 1))],
        selected: {selected},
        onSelectionChanged: (v) => onSelected(v.first),
      ),
    ),
  );
}

/// AppBar's own limit on the text size of its title.
const appBarTitleMaxScale = 1.34;

/// How big [text] draws in [style], on as many lines as it takes in [width],
/// the system's text size taken up to [maxScale].
Size textSize(
  BuildContext context,
  String text,
  TextStyle? style, {
  double width = double.infinity,
  double? maxScale,
}) {
  var scaler = MediaQuery.textScalerOf(context);
  if (maxScale != null) scaler = scaler.clamp(maxScaleFactor: maxScale);
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: MediaQuery.boldTextOf(context) ? style?.copyWith(fontWeight: FontWeight.bold) : style,
    ),
    textScaler: scaler,
    textDirection: Directionality.of(context),
    locale: Localizations.maybeLocaleOf(context),
    textWidthBasis: TextWidthBasis.longestLine,
  )..layout(maxWidth: width);
  final size = painter.size;
  painter.dispose();
  return size;
}

/// The current service as the bar's title, with ▾: its name whole, on as
/// many lines as it takes, and a menu of [services] under the bar. [caption]
/// under it says what the page is, where the title alone did before.
class ServiceTitle extends StatelessWidget {
  const ServiceTitle({
    super.key,
    required this.services,
    required this.selected,
    required this.onSelected,
    this.caption,
  });

  final List<Service> services;
  final Service selected;
  final ValueChanged<String> onSelected;
  final String? caption;

  static const _iconSize = 24.0;
  static const _menuWidth = 240.0;
  static const _captionStyle = AppText.footnote;

  static TextStyle? _nameStyle(BuildContext context) => Theme.of(context).appBarTheme.titleTextStyle;

  /// Whether the current one of [services] is the title, on a page [width]
  /// wide: more than one, and not all fit a segmented control.
  static bool replaces(BuildContext context, List<Service> services, double width) =>
      services.length > 1 && !ServiceSegments.fits(context, services, width - 2 * Space.m);

  /// How tall the bar is to hold it in [width].
  static double barHeight(BuildContext context, String name, double width, {String? caption}) =>
      math.max(kToolbarHeight, _height(context, name, width, caption) + Space.s);

  /// How wide it is with nothing wrapped.
  static double widthOf(BuildContext context, String name, {String? caption}) {
    final line = textSize(context, name, _nameStyle(context), maxScale: appBarTitleMaxScale).width + _iconSize;
    if (caption == null) return line;
    return math.max(line, textSize(context, caption, _captionStyle, maxScale: appBarTitleMaxScale).width);
  }

  /// How tall it is in [width].
  static double _height(BuildContext context, String name, double width, String? caption) {
    final line = textSize(
      context,
      name,
      _nameStyle(context),
      width: math.max(0, width - _iconSize),
      maxScale: appBarTitleMaxScale,
    ).height;
    final under = caption == null
        ? 0.0
        : textSize(context, caption, _captionStyle, width: width, maxScale: appBarTitleMaxScale).height;
    return math.max(Space.minTap(Theme.of(context).platform), line + under);
  }

  /// Under the bar, its middle on the middle of the page; no taller than the
  /// room left there, scrolled to [selected].
  Future<void> _open(BuildContext context) async {
    // Still there with this title gone: turned to where segments fit, say,
    // with the menu open.
    final page = Scaffold.of(context);
    final overlay = Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
    final box = page.context.findRenderObject()! as RenderBox;
    final top = box.localToGlobal(Offset(0, page.appBarMaxHeight ?? 0), ancestor: overlay);
    final left = top.dx + (box.size.width - _menuWidth) / 2;
    final room = overlay.size.height - top.dy - MediaQuery.paddingOf(context).bottom - Space.s;
    final accent = AppColors.of(context).accent;
    final picked = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(left, top.dy, overlay.size.width - left - _menuWidth, 0),
      constraints: BoxConstraints(minWidth: _menuWidth, maxWidth: _menuWidth, maxHeight: room),
      initialValue: selected.id,
      items: [
        for (final s in services)
          PopupMenuItem(
            value: s.id,
            child: Semantics(
              selected: s.id == selected.id,
              child: Row(
                children: [
                  Expanded(child: Text(s.name)),
                  if (s.id == selected.id) ...[
                    const SizedBox(width: Space.m),
                    Icon(Symbols.check_rounded, size: 22, color: accent),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
    if (picked != null && page.mounted) onSelected(picked);
  }

  @override
  Widget build(BuildContext context) {
    final secondary = AppColors.of(context).secondaryLabel;
    final least = Space.minTap(Theme.of(context).platform);
    Widget words(String text, {TextStyle? style}) => Text(
      text,
      style: style,
      textAlign: TextAlign.center,
      // The bar's own would cut it at one line.
      softWrap: true,
      overflow: TextOverflow.visible,
      textWidthBasis: TextWidthBasis.longestLine,
    );
    // Said as one: the name, that it is a button, and that it shows a menu.
    return MergeSemantics(
      child: Tooltip(
        message: MaterialLocalizations.of(context).showMenuTooltip,
        child: Semantics(
          button: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(Radii.s),
            onTap: () => _open(context),
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: least, minHeight: least),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(child: words(selected.name)),
                      Icon(Symbols.expand_more_rounded, size: _iconSize, color: secondary),
                    ],
                  ),
                  if (caption case final caption?) words(caption, style: _captionStyle.copyWith(color: secondary)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
