/// A child to be pinched and dragged, as InteractiveViewer does it. Not
/// InteractiveViewer itself: it needs code of vector_math that the released
/// iOS app does not have, so a patch with it cannot go out (#259).
library;

import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

/// How far the child is zoomed, and where its top left corner is put.
typedef Zoom = ({double scale, Offset offset});

const double _maxScale = 8;
const Zoom _whole = (scale: 1, offset: Offset.zero);

/// The point of the child that [zoom] puts at [point] of the screen.
Offset sceneAt(Zoom zoom, Offset point) => (point - zoom.offset) / zoom.scale;

/// Zoomed to [scale] with [scene] of the child [under] that point of the
/// screen, as near as the limits allow: the child is as large as the
/// [viewport], so it is never smaller than whole and no edge comes inside.
Zoom zoomTo(double scale, {required Offset scene, required Offset under, required Size viewport}) {
  final s = scale.clamp(1.0, _maxScale);
  return (scale: s, offset: _within(under - scene * s, s, viewport));
}

Offset _within(Offset offset, double scale, Size viewport) => Offset(
  offset.dx.clamp(viewport.width * (1 - scale), 0.0),
  offset.dy.clamp(viewport.height * (1 - scale), 0.0),
);

// InteractiveViewer's friction, and how long it lets a fling run.
const double _drag = 0.0000135;

Duration _glideTime(double velocity, double stillAt) =>
    Duration(milliseconds: (math.log(stillAt / velocity) / math.log(_drag / 100) * 1000).round());

class PhotoZoom extends StatefulWidget {
  const PhotoZoom({super.key, required this.child});

  final Widget child;

  @override
  State<PhotoZoom> createState() => _PhotoZoomState();
}

class _PhotoZoomState extends State<PhotoZoom> with SingleTickerProviderStateMixin {
  Zoom _zoom = _whole;

  // Of the gesture under way: its scale at the start, the point of the child
  // held, where the fingers last were, and whether it is a pinch or a drag
  // (null while it has not moved).
  double _startScale = 1;
  Offset _held = Offset.zero;
  Offset _focal = Offset.zero;
  bool? _pinched;

  // What a lifted finger leaves it doing.
  late final AnimationController _glide = AnimationController(vsync: this)..addListener(_glided);
  void Function(double t)? _step;

  Size get _viewport => context.size!;

  void _set(Zoom zoom) => setState(() => _zoom = zoom);

  /// [scale] with [scene] of the child [under] that point.
  void _zoomTo(double scale, {required Offset scene, required Offset under}) =>
      _set(zoomTo(scale, scene: scene, under: under, viewport: _viewport));

  void _moveTo(Offset offset) => _set((scale: _zoom.scale, offset: _within(offset, _zoom.scale, _viewport)));

  void _stop() {
    _step = null;
    _glide.reset();
  }

  void _glided() {
    // InteractiveViewer leaves out the tick it ends on.
    if (!_glide.isAnimating) return;
    // Slowing down, as Curves.decelerate does.
    final left = 1 - _glide.value;
    _step?.call(1 - left * left);
  }

  void _start(ScaleStartDetails details) {
    _stop();
    _pinched = null;
    _startScale = _zoom.scale;
    _held = sceneAt(_zoom, details.localFocalPoint);
  }

  void _update(ScaleUpdateDetails details) {
    _focal = details.localFocalPoint;
    _pinched = (_pinched ?? false) || details.scale != 1;
    _zoomTo(_startScale * details.scale, scene: _held, under: _focal);
    // Stopped at an edge, the fingers hold another point from here on.
    _held = sceneAt(_zoom, _focal);
  }

  void _end(ScaleEndDetails details) {
    _stop();
    switch (_pinched) {
      case true:
        final velocity = details.scaleVelocity.abs();
        if (velocity < 0.1) return;
        final from = _zoom.scale;
        final time = _glideTime(velocity, 0.1);
        final to = FrictionSimulation(
          _drag * kDefaultMouseScrollToScaleFactor,
          from,
          details.scaleVelocity / 10,
        ).x(time.inMilliseconds / 1000);
        _run(time, (t) => _zoomTo(from + (to - from) * t, scene: sceneAt(_zoom, _focal), under: _focal));
      case false:
        final velocity = details.velocity.pixelsPerSecond;
        if (velocity.distance < kMinFlingVelocity) return;
        final from = _zoom.offset;
        final to = Offset(
          FrictionSimulation(_drag, from.dx, velocity.dx).finalX,
          FrictionSimulation(_drag, from.dy, velocity.dy).finalX,
        );
        _run(_glideTime(velocity.distance, 10), (t) => _moveTo(from + (to - from) * t));
      case null:
        return;
    }
  }

  void _run(Duration time, void Function(double t) step) {
    _step = step;
    _glide.duration = time;
    _glide.forward();
  }

  // A mouse wheel and a browser's pinch zoom about the pointer, a trackpad
  // scroll moves.
  void _signal(PointerSignalEvent event) {
    final at = event.localPosition;
    final double change;
    if (event is PointerScrollEvent) {
      if (event.kind == PointerDeviceKind.trackpad) return _moveTo(_zoom.offset - event.scrollDelta);
      if (event.scrollDelta.dy == 0) return;
      change = math.exp(-event.scrollDelta.dy / kDefaultMouseScrollToScaleFactor);
    } else if (event is PointerScaleEvent) {
      change = event.scale;
    } else {
      return;
    }
    _zoomTo(_zoom.scale * change, scene: sceneAt(_zoom, at), under: at);
  }

  @override
  void dispose() {
    _glide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerSignal: _signal,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onScaleStart: _start,
      onScaleUpdate: _update,
      onScaleEnd: _end,
      child: ClipRect(
        child: Transform.translate(
          offset: _zoom.offset,
          child: Transform.scale(scale: _zoom.scale, alignment: Alignment.topLeft, child: widget.child),
        ),
      ),
    ),
  );
}
