/// The pictures of 分享服事表 full screen (#320), before they are sent: the
/// very files 分享 hands over. As the phone's own photos: pinched or tapped
/// twice to zoom, swiped to the other, pulled down to close.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/where_it_opens.dart';
import '../../l10n/app_localizations.dart';
import '../common/errors.dart';
import 'photo_zoom.dart';

/// A picture to look at: what it is, its size in points, and its file.
typedef ShownPicture = ({String label, Size size, Future<Uint8List?> Function() png});

/// Shows [pictures] full screen, the one [at] first.
Future<void> showPictures(BuildContext context, {required List<ShownPicture> pictures, int at = 0}) {
  final still = MediaQuery.disableAnimationsOf(context);
  return Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      // What is under shows as a picture is pulled down.
      opaque: false,
      transitionDuration: Duration(milliseconds: still ? 0 : 200),
      reverseTransitionDuration: Duration(milliseconds: still ? 0 : 200),
      pageBuilder: (_, _, _) => PictureViewer(pictures: pictures, at: at),
      transitionsBuilder: (_, animation, _, child) => FadeTransition(opacity: animation, child: child),
    ),
  );
}

/// How far a picture of [picture] points, shown whole in [content], is
/// zoomed tapped twice: twice as large, or more where its names (17 points)
/// would still be under 12.
double doubleTapScale({required Size picture, required Size content}) {
  final whole = content.width / picture.width;
  return (12 / (AppText.body.fontSize! * whole)).clamp(2.0, 4.0);
}

class PictureViewer extends StatefulWidget {
  const PictureViewer({super.key, required this.pictures, this.at = 0, this.arrows});

  final List<ShownPicture> pictures;
  final int at;

  /// ‹ › beside the pictures, for a mouse; null for a computer's browser's.
  final bool? arrows;

  @override
  State<PictureViewer> createState() => _PictureViewerState();
}

class _PictureViewerState extends State<PictureViewer> with SingleTickerProviderStateMixin {
  late int _at = widget.at;
  late final _files = [for (final p in widget.pictures) p.png()];
  final _shown = <MemoryImage>{};

  /// Counts the times each picture was left: shown whole again when back.
  late final _left = List.filled(widget.pictures.length, 0);

  /// Where a finger has moved the pictures: sideways or down, the way it
  /// first went.
  final _moved = ValueNotifier(Offset.zero);
  Axis? _way;
  bool _closing = false;

  late final _settle = AnimationController(vsync: this, duration: const Duration(milliseconds: 250));
  Animation<Offset>? _path;

  static const _gap = Space.l;
  static const _flick = 700.0;

  int get _count => widget.pictures.length;
  double get _page => context.size!.width + _gap;
  bool get _still => MediaQuery.disableAnimationsOf(context);

  @override
  void initState() {
    super.initState();
    _settle.addListener(() => _moved.value = _path!.value);
  }

  @override
  void dispose() {
    _settle.dispose();
    _moved.dispose();
    // Tens of megabytes each, opened up.
    for (final image in _shown) {
      image.evict();
    }
    super.dispose();
  }

  void _close() {
    if (_closing) return;
    _closing = true;
    Navigator.of(context).pop();
  }

  void _drag(Offset by) {
    if (_closing) return;
    _settle.stop();
    _way ??= by.dx.abs() > by.dy.abs() ? Axis.horizontal : Axis.vertical;
    final at = _moved.value;
    if (_way == Axis.vertical) {
      _moved.value = Offset(0, math.max(0, at.dy + by.dy));
      return;
    }
    // Past either end it gives less, as a photo does.
    final past = _at == 0 && at.dx + by.dx > 0 || _at == _count - 1 && at.dx + by.dx < 0;
    _moved.value = Offset(at.dx + (past ? by.dx / 3 : by.dx), 0);
  }

  void _letGo(Velocity velocity) {
    if (_closing) return;
    final way = _way;
    _way = null;
    final at = _moved.value;
    final speed = velocity.pixelsPerSecond;
    if (way == Axis.vertical) {
      if (at.dy > 120 || at.dy > 0 && speed.dy > _flick) return _close();
      _settleTo(Offset.zero);
      return;
    }
    final by = speed.dx.abs() > _flick
        ? -speed.dx.sign.toInt()
        : at.dx.abs() > _page / 2
        ? -at.dx.sign.toInt()
        : 0;
    _turn(by);
  }

  /// Turns [by] one picture, from wherever a finger left it.
  void _turn(int by) {
    final to = (_at + by).clamp(0, _count - 1);
    if (to != _at) {
      _left[_at]++;
      // The same place on the screen, from the picture turned to.
      _moved.value += Offset((to - _at) * _page, 0);
      setState(() => _at = to);
    }
    _settleTo(Offset.zero);
  }

  void _settleTo(Offset to) {
    if (_still) {
      _moved.value = to;
      return;
    }
    _path = Tween(begin: _moved.value, end: to).animate(CurvedAnimation(parent: _settle, curve: Curves.easeOutCubic));
    _settle.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final words = MaterialLocalizations.of(context);
    final arrows = widget.arrows ?? (kIsWeb && !isPhoneBrowser(defaultTargetPlatform, web: kIsWeb));
    Widget button(IconData icon, String tooltip, VoidCallback? onPressed) => IconButton(
      tooltip: tooltip,
      color: Colors.white,
      disabledColor: Colors.white38,
      icon: Icon(icon),
      onPressed: onPressed,
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): _close,
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _turn(-1),
          const SingleActivator(LogicalKeyboardKey.arrowRight): () => _turn(1),
        },
        child: Focus(
          autofocus: true,
          child: Semantics(
            onDismiss: _close,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ValueListenableBuilder(
                  valueListenable: _moved,
                  builder: (context, moved, _) => ColoredBox(
                    color: Colors.black.withValues(
                      alpha: 1 - (moved.dy / MediaQuery.sizeOf(context).height).clamp(0.0, 0.7),
                    ),
                  ),
                ),
                Material(
                  type: MaterialType.transparency,
                  child: SafeArea(
                    child: Column(
                      children: [
                        SizedBox(
                          height: kToolbarHeight,
                          child: NavigationToolbar(
                            leading: button(Symbols.close_rounded, l10n.close, _close),
                            middle: _count < 2
                                ? null
                                : Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (arrows)
                                        button(
                                          Symbols.chevron_left_rounded,
                                          words.previousPageTooltip,
                                          _at == 0 ? null : () => _turn(-1),
                                        ),
                                      // Read out with the picture.
                                      ExcludeSemantics(
                                        child: Text(
                                          '${_at + 1}/$_count',
                                          style: AppText.headline.copyWith(color: Colors.white),
                                        ),
                                      ),
                                      if (arrows)
                                        button(
                                          Symbols.chevron_right_rounded,
                                          words.nextPageTooltip,
                                          _at == _count - 1 ? null : () => _turn(1),
                                        ),
                                    ],
                                  ),
                          ),
                        ),
                        Expanded(
                          child: ClipRect(
                            clipBehavior: Clip.none,
                            child: Stack(
                              fit: StackFit.expand,
                              clipBehavior: Clip.none,
                              children: [
                                for (var i = 0; i < _count; i++)
                                  ValueListenableBuilder(
                                    valueListenable: _moved,
                                    builder: (context, moved, child) {
                                      final width = MediaQuery.sizeOf(context).width + _gap;
                                      final x = (i - _at) * width + moved.dx;
                                      return Offstage(
                                        offstage: x.abs() >= width,
                                        child: Transform.translate(offset: Offset(x, moved.dy), child: child),
                                      );
                                    },
                                    child: KeyedSubtree(key: ValueKey((i, _left[i])), child: _picture(i)),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _picture(int i) {
    final l10n = L10n.of(context);
    final picture = widget.pictures[i];
    return ExcludeSemantics(
      excluding: i != _at,
      child: FutureBuilder(
        future: _files[i],
        builder: (context, file) {
          final png = file.data;
          if (png == null) {
            return Center(
              child: file.connectionState == ConnectionState.done
                  ? BalancedText(
                      errorText(l10n, file.error ?? StateError('no picture')),
                      style: AppText.body.copyWith(color: Colors.white),
                    )
                  : const DelayedSpinner(),
            );
          }
          final image = _shown.firstWhere((m) => identical(m.bytes, png), orElse: () => MemoryImage(png));
          _shown.add(image);
          return LayoutBuilder(
            builder: (context, box) {
              final content = applyBoxFit(BoxFit.contain, picture.size, box.biggest).destination;
              return Semantics(
                container: true,
                image: true,
                label: picture.label,
                onIncrease: i == _count - 1 ? null : () => _turn(1),
                onDecrease: i == 0 ? null : () => _turn(-1),
                child: PhotoZoom(
                  content: content,
                  doubleTapScale: doubleTapScale(picture: picture.size, content: content),
                  onWholeDrag: _drag,
                  onWholeDragEnd: _letGo,
                  child: Image(
                    image: image,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.medium,
                    excludeFromSemantics: true,
                    errorBuilder: (_, e, _) => Center(
                      child: BalancedText(errorText(l10n, e), style: AppText.body.copyWith(color: Colors.white)),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
