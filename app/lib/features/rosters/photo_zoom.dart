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
/// [content]: what shows in the middle of the child, when that is smaller (a
/// picture not of the screen's shape); its edges count then, and it stays
/// in the middle until it is larger than the screen.
Zoom zoomTo(
  double scale, {
  required Offset scene,
  required Offset under,
  required Size viewport,
  Size? content,
  double maxScale = _maxScale,
}) {
  final s = scale.clamp(1.0, maxScale);
  return (scale: s, offset: _within(under - scene * s, s, viewport, content ?? viewport));
}

Offset _within(Offset offset, double scale, Size viewport, Size content) {
  double one(double at, double room, double size) {
    if (size * scale <= room) return room * (1 - scale) / 2;
    final before = (room - size) / 2;
    return at.clamp(room - (before + size) * scale, -before * scale);
  }

  return Offset(
    one(offset.dx, viewport.width, content.width),
    one(offset.dy, viewport.height, content.height),
  );
}

// InteractiveViewer's friction, and how long it lets a fling run.
const double _drag = 0.0000135;

Duration _glideTime(double velocity, double stillAt) =>
    Duration(milliseconds: (math.log(stillAt / velocity) / math.log(_drag / 100) * 1000).round());

class PhotoZoom extends StatefulWidget {
  const PhotoZoom({
    super.key,
    required this.child,
    this.content,
    this.maxScale = _maxScale,
    this.doubleTapScale,
    this.onWholeDrag,
    this.onWholeDragEnd,
  });

  final Widget child;

  /// What shows in the middle of the child; null for all of it ([zoomTo]).
  final Size? content;
  final double maxScale;

  /// Tapped twice, it zooms to this, and back when it is zoomed at all;
  /// null for a child that does not.
  final double? doubleTapScale;

  /// Told how far one finger moves while the child is whole, and how fast
  /// it was let go: to turn to another or to close. Null for neither.
  final ValueChanged<Offset>? onWholeDrag;
  final ValueChanged<Velocity>? onWholeDragEnd;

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

  // One finger on the child whole: whoever put it there says what it does.
  bool _handedOn = false;
  Offset _tapped = Offset.zero;

  // What a lifted finger leaves it doing.
  late final AnimationController _glide = AnimationController(vsync: this)..addListener(_glided);
  void Function(double t)? _step;

  Size get _viewport => context.size!;

  void _set(Zoom zoom) => setState(() => _zoom = zoom);

  /// [scale] with [scene] of the child [under] that point.
  void _zoomTo(double scale, {required Offset scene, required Offset under}) =>
      _set(_limited(scale, scene: scene, under: under));

  Zoom _limited(double scale, {required Offset scene, required Offset under}) => zoomTo(
    scale,
    scene: scene,
    under: under,
    viewport: _viewport,
    content: widget.content,
    maxScale: widget.maxScale,
  );

  void _moveTo(Offset offset) => _set((
    scale: _zoom.scale,
    offset: _within(offset, _zoom.scale, _viewport, widget.content ?? _viewport),
  ));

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
    _handedOn = widget.onWholeDrag != null && details.pointerCount < 2 && _zoom.scale <= 1.001;
    _startScale = _zoom.scale;
    _held = sceneAt(_zoom, details.localFocalPoint);
  }

  void _update(ScaleUpdateDetails details) {
    // A trackpad's two fingers count as none till they pinch.
    if (_handedOn && details.pointerCount < 2 && details.scale == 1) {
      widget.onWholeDrag!(details.focalPointDelta);
      return;
    }
    _focal = details.localFocalPoint;
    _pinched = (_pinched ?? false) || details.scale != 1;
    _zoomTo(_startScale * details.scale, scene: _held, under: _focal);
    // Stopped at an edge, the fingers hold another point from here on.
    _held = sceneAt(_zoom, _focal);
  }

  void _end(ScaleEndDetails details) {
    _stop();
    if (_handedOn) widget.onWholeDragEnd?.call(details.velocity);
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

  void _doubleTapped() {
    _stop();
    final from = _zoom;
    final to = from.scale > 1.001
        ? _whole
        : _limited(widget.doubleTapScale!, scene: sceneAt(from, _tapped), under: _tapped);
    if (MediaQuery.disableAnimationsOf(context)) return _set(to);
    _run(
      const Duration(milliseconds: 250),
      (t) => _set((
        scale: from.scale + (to.scale - from.scale) * t,
        offset: from.offset + (to.offset - from.offset) * t,
      )),
      then: () => _set(to),
    );
  }

  void _run(Duration time, void Function(double t) step, {VoidCallback? then}) {
    _step = step;
    _glide.duration = time;
    // Stopped before its end, it never gets there.
    _glide.forward().then((_) {
      if (mounted) then?.call();
    });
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
      onDoubleTapDown: widget.doubleTapScale == null ? null : (details) => _tapped = details.localPosition,
      onDoubleTap: widget.doubleTapScale == null ? null : _doubleTapped,
      child: ClipRect(
        child: Transform.translate(
          offset: _zoom.offset,
          child: Transform.scale(scale: _zoom.scale, alignment: Alignment.topLeft, child: widget.child),
        ),
      ),
    ),
  );
}
