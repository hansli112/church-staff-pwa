/// Turning month by month, or week by week, as Google's calendar does: the
/// page follows the finger and the next comes in beside it; let go short
/// of half way it goes back, past half or flicked it turns. ‹ › slide the
/// same way; a jump further (a month picked from the wheels, 這個月) comes
/// in with a short fade. With 減少動態效果 on, the page changes at once.
library;

import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

/// Pages of [T] side by side, [page] shown. A swipe sideways turns to the
/// page [step] gives, and tells [onChanged] as the finger lets go, so a
/// title above changes then, not after the slide. [page] changed from
/// outside (‹ ›) slides there when [step] reaches it in one, else fades.
///
/// [builder] builds any page, not only the one shown: while one turns, the
/// one beside it shows too. The one [page] names is built last. With
/// [swipe] off, only a [PagerSwipe] in a page turns it (a table that also
/// scrolls sideways, while it fits), or nothing does (days marked by a
/// drag): ‹ › still slide.
class SwipePager<T extends Object> extends StatefulWidget {
  const SwipePager({
    super.key,
    required this.page,
    required this.step,
    required this.onChanged,
    required this.builder,
    this.swipe = true,
  });

  final T page;

  /// The page [by] on from [page] (1 the next, -1 the one before); null
  /// past either end.
  final T? Function(T page, int by) step;
  final ValueChanged<T> onChanged;
  final Widget Function(BuildContext context, T page) builder;
  final bool swipe;

  @override
  State<SwipePager<T>> createState() => _SwipePagerState<T>();
}

/// In a [SwipePager]'s page: sideways drags on [child] turn the pages.
class PagerSwipe extends StatelessWidget {
  const PagerSwipe({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final pager = context.dependOnInheritedWidgetOfExactType<_PagerScope>()?.pager;
    if (pager == null) return child;
    return pager._drags(child);
  }
}

class _PagerScope extends InheritedWidget {
  const _PagerScope({required this.pager, required super.child});

  final _SwipePagerState<Object> pager;

  @override
  bool updateShouldNotify(_PagerScope old) => old.pager != pager;
}

class _SwipePagerState<T extends Object> extends State<SwipePager<T>> with TickerProviderStateMixin {
  /// Where the pages stand, in pages from [_shown]: 0 at rest, toward 1
  /// while the next comes in, toward -1 the one before.
  late final _slide = AnimationController.unbounded(vsync: this)..addListener(_moved);

  /// A page jumped to from further away comes in with this.
  late final _fade = AnimationController(vsync: this, duration: const Duration(milliseconds: 180), value: 1);
  late final _fadeIn = CurvedAnimation(parent: _fade, curve: Curves.easeOut);

  /// The page at rest at 0.
  late T _shown = widget.page;

  /// The page turning in, and which way (1 or -1), while it turns.
  T? _target;
  var _targetBy = 0;

  /// The page last told to [SwipePager.onChanged], until [SwipePager.page]
  /// comes back with it: not taken for a turn from outside.
  T? _told;

  /// Which side the page beside stands on: -1, 0 or 1.
  var _side = 0;

  /// How far a drag has gone, in pages, with 減少動態效果 on: nothing moves.
  var _pull = 0.0;

  static final _spring = SpringDescription.withDampingRatio(mass: 1, stiffness: 500, ratio: 1);
  static final _omega = math.sqrt(_spring.stiffness / _spring.mass);

  /// A flick at least this fast turns the page, however short.
  static const _flick = 500.0;

  bool get _still => MediaQuery.disableAnimationsOf(context);

  /// 1 where the next page lies to the right of the screen's reading
  /// direction (left to right), -1 in Arabic and Hebrew.
  double get _forward => Directionality.of(context) == TextDirection.rtl ? -1 : 1;

  double get _width {
    final w = context.size?.width ?? 0;
    return w > 0 ? w : 1;
  }

  void _moved() {
    final side = _slide.value.sign.toInt();
    if (side != _side) setState(() => _side = side);
  }

  @override
  void didUpdateWidget(SwipePager<T> old) {
    super.didUpdateWidget(old);
    final page = widget.page;
    if (page == old.page) return;
    if (page == _told) {
      _told = null;
      return;
    }
    _told = null;
    final from = _target ?? _shown;
    if (page == from) return;
    final by = widget.step(from, 1) == page
        ? 1
        : widget.step(from, -1) == page
        ? -1
        : 0;
    if (_still || by == 0) {
      _slide.stop();
      _target = null;
      _shown = page;
      _slide.value = 0;
      if (!_still) _fade.forward(from: 0);
      return;
    }
    // Mid-turn: on from where the page turning in stands now.
    if (_target != null) {
      _slide.stop();
      _shown = _target as T;
      _slide.value -= _targetBy;
    }
    _turn(by, page);
  }

  /// Turns [by] one page toward [to] (0 back to [_shown]), from wherever it
  /// stands, at [velocity] pages a second.
  void _turn(int by, T? to, {double velocity = 0}) {
    _target = by == 0 ? null : to;
    _targetBy = by;
    final distance = (by - _slide.value).abs();
    // No faster than it can stop without running past.
    final v = velocity.clamp(-_omega * distance, _omega * distance);
    _slide
        .animateWith(
          SpringSimulation(
            _spring,
            _slide.value,
            by.toDouble(),
            v,
            tolerance: const Tolerance(distance: 1e-3, velocity: 1e-2),
          ),
        )
        .then((_) => _settle());
  }

  void _settle() {
    if (!mounted) return;
    final by = _slide.value.round().clamp(-1, 1);
    if (by != 0) _shown = widget.step(_shown, by) ?? _shown;
    _target = null;
    _slide.value = 0;
    setState(() {});
    _tell(_shown);
  }

  void _tell(T page) {
    if (widget.page == page) return;
    _told = page;
    widget.onChanged(page);
  }

  void _dragStart(DragStartDetails _) {
    _slide.stop();
    _target = null;
    _pull = 0;
  }

  void _dragUpdate(DragUpdateDetails d) {
    final moved = -(d.primaryDelta ?? 0) * _forward / _width;
    if (_still) {
      _pull += moved;
      return;
    }
    var at = (_slide.value + moved).clamp(-1.0, 1.0);
    // Nothing that way: it stays.
    if (at > 0 && widget.step(_shown, 1) == null || at < 0 && widget.step(_shown, -1) == null) at = 0;
    _slide.value = at;
  }

  void _dragEnd(DragEndDetails d) {
    final px = -(d.primaryVelocity ?? 0) * _forward;
    final at = _still ? _pull : _slide.value;
    var by = 0;
    if (px.abs() >= _flick) {
      // Flicked back toward where it started: back.
      by = at != 0 && at.sign != px.sign ? 0 : px.sign.toInt();
    } else if (at.abs() > 0.5) {
      by = at.sign.toInt();
    }
    final to = by == 0 ? null : widget.step(_shown, by);
    if (to == null) by = 0;
    if (_still) {
      _pull = 0;
      if (to != null) {
        setState(() => _shown = to);
        _tell(to);
      }
      return;
    }
    if (to != null) _tell(to);
    _turn(by, to, velocity: px / _width);
  }

  Widget _drags(Widget child) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    onHorizontalDragStart: _dragStart,
    onHorizontalDragUpdate: _dragUpdate,
    onHorizontalDragEnd: _dragEnd,
    onHorizontalDragCancel: () => _dragEnd(DragEndDetails(primaryVelocity: 0)),
    dragStartBehavior: DragStartBehavior.start,
    child: child,
  );

  @override
  void dispose() {
    _slide.dispose();
    _fadeIn.dispose();
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final beside = _side == 0 ? null : widget.step(_shown, _side);
    final pages = [(_shown, 0.0), if (beside != null) (beside, _side.toDouble())];
    // The page shown outside last: what it sets up as it builds stands.
    pages.sort((a, b) => (a.$1 == widget.page ? 1 : 0) - (b.$1 == widget.page ? 1 : 0));
    final behavior = ScrollConfiguration.of(context);
    Widget stack = ClipRect(
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          for (final (page, at) in pages)
            // The same widgets whichever page is shown, so the one turned
            // to keeps its state, its scroll too.
            KeyedSubtree(
              key: ValueKey<T>(page),
              child: SlideTransition(
                position: _slide.drive(_Beside(at)),
                textDirection: Directionality.of(context),
                child: FadeTransition(
                  opacity: page == _shown ? _fadeIn : kAlwaysCompleteAnimation,
                  child: IgnorePointer(
                    ignoring: page != _shown,
                    child: ExcludeSemantics(
                      excluding: page != _shown,
                      child: ScrollConfiguration(
                        behavior: behavior.copyWith(scrollbars: page == _shown),
                        child: widget.builder(context, page),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    if (widget.swipe) stack = _drags(stack);
    return _PagerScope(pager: this as _SwipePagerState<Object>, child: stack);
  }
}

/// Where a page [at] pages from the one at rest stands while they have
/// moved t pages: never past the next.
class _Beside extends Animatable<Offset> {
  const _Beside(this.at);

  final double at;

  @override
  Offset transform(double t) => Offset(at - t.clamp(-1.0, 1.0), 0);
}
