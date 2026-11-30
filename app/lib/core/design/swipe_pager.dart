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
/// title above changes then, not after the slide; or, with [onTurn], tells
/// [onTurn] then and [onChanged] once the page settles. [page] changed
/// from outside (‹ ›) slides there when [step] reaches it in one, else
/// fades.
///
/// [builder] builds any page, not only the one shown: while one turns, the
/// one beside it shows too, and once a page settles those to either side
/// are built ahead, out of sight, so a swipe finds them ready. A page built
/// is kept till the pager is built again: then, unless [builtFrom] is the
/// same, the one shown is built again at once and the others before they
/// show. The one [page] names is built last. With [swipe] off, only a
/// [PagerSwipe] in a page turns it (a table that also scrolls sideways,
/// while it fits), or nothing does (days marked by a drag): ‹ › still
/// slide.
class SwipePager<T extends Object> extends StatefulWidget {
  const SwipePager({
    super.key,
    required this.page,
    required this.step,
    required this.onChanged,
    required this.builder,
    this.onTurn,
    this.builtFrom = _unsaid,
    this.swipe = true,
  });

  final T page;

  /// The page [by] on from [page] (1 the next, -1 the one before); null
  /// past either end.
  final T? Function(T page, int by) step;
  final ValueChanged<T> onChanged;
  final Widget Function(BuildContext context, T page) builder;

  /// Told as the finger lets go which page it turns to (the one shown, when
  /// it goes back): for a title above, to change then. Given, [onChanged]
  /// waits till the page settles, so what is built from it is not built
  /// again while the pages slide.
  final ValueChanged<T>? onTurn;

  /// What [builder] builds from besides the page, for a pager built again
  /// to keep the pages it built while this is the same (==). Not given,
  /// they are built again.
  final Object? builtFrom;
  final bool swipe;

  @override
  State<SwipePager<T>> createState() => _SwipePagerState<T>();
}

/// [SwipePager.builtFrom] not given.
const Object _unsaid = Object();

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

  /// Which side the page beside shows on: -1, 0 or 1. Only whether each
  /// page shows listens: the pages move without the pager built again.
  final _side = ValueNotifier(0);

  /// Each page in the pager as last built: the one shown, the one beside
  /// it as it turns, and those to either side built ahead.
  final _built = <T, Widget>{};

  /// The pages of [_built] built by this [SwipePager]'s builder: the rest
  /// are built again before they show.
  final _fresh = <T>{};

  /// Whether this build builds the pages to either side ahead.
  var _ahead = false;
  var _aheadAsked = false;

  var _dragging = false;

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

  @override
  void initState() {
    super.initState();
    _askAhead();
  }

  void _moved() {
    final side = _slide.value.sign.toInt();
    if (side == _side.value) return;
    _side.value = side;
    // The page coming in not built yet, or built from what has changed
    // since: built now.
    final beside = side == 0 ? null : widget.step(_shown, side);
    if (beside != null && !_fresh.contains(beside)) setState(() {});
  }

  /// Once this frame is drawn, unless the pages are moving, those to
  /// either side of the one shown are built out of sight, if they are not.
  void _askAhead() {
    if (_aheadAsked) return;
    _aheadAsked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _aheadAsked = false;
      if (!mounted || _dragging || _slide.isAnimating) return;
      final beside = [
        for (final by in const [-1, 1]) widget.step(_shown, by),
      ].nonNulls;
      if (beside.every(_fresh.contains)) return;
      setState(() => _ahead = true);
    });
  }

  /// [page] taken out of the pager: turned back to, it starts afresh, as
  /// it did when only the pages showing were built.
  void _forget(T page) {
    _built.remove(page);
    _fresh.remove(page);
  }

  @override
  void didUpdateWidget(SwipePager<T> old) {
    super.didUpdateWidget(old);
    if (identical(widget.builtFrom, _unsaid) || widget.builtFrom != old.builtFrom) _fresh.clear();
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
      _forget(_shown);
      _shown = page;
      _slide.value = 0;
      if (!_still) _fade.forward(from: 0);
      _askAhead();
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
    final from = _shown;
    if (by != 0) _shown = widget.step(_shown, by) ?? _shown;
    _target = null;
    _slide.value = 0;
    if (_shown != from) _forget(from);
    setState(() {});
    _tell(_shown);
    _askAhead();
  }

  void _tell(T page) {
    if (widget.page == page) return;
    _told = page;
    widget.onChanged(page);
  }

  void _dragStart(DragStartDetails _) {
    _dragging = true;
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
    _dragging = false;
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
        widget.onTurn?.call(to);
        final from = _shown;
        setState(() {
          _shown = to;
          _forget(from);
        });
        _tell(to);
      }
      _askAhead();
      return;
    }
    widget.onTurn?.call(to ?? _shown);
    if (to != null && widget.onTurn == null) _tell(to);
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
    _side.dispose();
    _fadeIn.dispose();
    _fade.dispose();
    super.dispose();
  }

  /// [page] as last built; built again when [now], unless by this
  /// [SwipePager]'s builder.
  Widget _pageOf(T page, {required bool now}) {
    final built = _built[page];
    if (built != null && (!now || _fresh.contains(page))) return built;
    _fresh.add(page);
    return _built[page] = widget.builder(context, page);
  }

  @override
  Widget build(BuildContext context) {
    final ahead = _ahead;
    _ahead = false;
    final side = _side.value;
    // Each page with where it stands from the one shown: that one, the one
    // beside it as it turns, and those to either side once built ahead.
    final pages = [(_shown, 0)];
    for (final by in const [-1, 1]) {
      final page = widget.step(_shown, by);
      if (page != null && (by == side || ahead || _built.containsKey(page))) pages.add((page, by));
    }
    _built.removeWhere((page, _) => !pages.any((p) => p.$1 == page));
    _fresh.retainAll(_built.keys);
    // The page shown outside last: what it sets up as it builds stands.
    pages.sort((a, b) => (a.$1 == widget.page ? 1 : 0) - (b.$1 == widget.page ? 1 : 0));
    final built = [for (final (page, at) in pages) _pageOf(page, now: ahead || at == 0 || at == side)];
    final behavior = ScrollConfiguration.of(context);
    Widget stack = ClipRect(
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          for (final (i, (page, at)) in pages.indexed)
            // The same widgets whichever page is shown, so the one turned
            // to keeps its state, its scroll too.
            KeyedSubtree(
              key: ValueKey<T>(page),
              // One built ahead stays out of sight, its clocks stopped, till
              // it comes in: only this is built again then.
              child: ValueListenableBuilder<int>(
                valueListenable: _side,
                builder: (context, side, child) {
                  final shows = at == 0 || at == side;
                  return TickerMode(
                    enabled: shows,
                    child: Offstage(offstage: !shows, child: child),
                  );
                },
                child: SlideTransition(
                  position: _slide.drive(_Beside(at.toDouble())),
                  textDirection: Directionality.of(context),
                  child: FadeTransition(
                    opacity: page == _shown ? _fadeIn : kAlwaysCompleteAnimation,
                    child: IgnorePointer(
                      ignoring: page != _shown,
                      child: ExcludeSemantics(
                        excluding: page != _shown,
                        child: ScrollConfiguration(
                          behavior: behavior.copyWith(scrollbars: page == _shown),
                          // Painted once, then only moved as it slides.
                          child: RepaintBoundary(child: built[i]),
                        ),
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
