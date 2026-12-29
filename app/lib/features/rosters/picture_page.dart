/// What a day's picture and a season's have alike (#320): light, in the
/// app's font, the words as large on every phone.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../core/design/theme.dart';
import '../../core/design/tokens.dart';

/// [builder] on white, given the text style to lay out from. A picture is
/// drawn to be sent: 較大的文字 and 粗體文字 on the phone that makes it do
/// not change it.
class PicturePage extends StatelessWidget {
  const PicturePage({super.key, required this.padding, required this.builder});

  final double padding;
  final Widget Function(BuildContext context, TextStyle body) builder;

  @override
  Widget build(BuildContext context) {
    final theme = buildTheme(Brightness.light);
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling, boldText: false),
      child: Theme(
        data: theme,
        child: Builder(
          builder: (context) {
            final c = AppColors.of(context);
            // AppText has no family of its own: the theme's.
            final body = theme.textTheme.bodyLarge!.merge(AppText.body).copyWith(color: c.label);
            return DefaultTextStyle(
              style: body,
              child: ColoredBox(
                color: c.surface,
                child: Padding(
                  padding: EdgeInsets.all(padding),
                  child: builder(context, body),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// The widest what is over a table makes its picture.
const pictureHeadWidth = 420.0;

/// Over every picture (#325): the church's name, then the service's on the
/// left and the [dates] on the right of one line, on one baseline. Where
/// there is no room for both, the dates go on the next line: a picture is no
/// wider to have them on one.
class PictureHead extends StatelessWidget {
  const PictureHead({super.key, required this.church, required this.title, this.dates});

  final String church;
  final String title;
  final String? dates;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (church.isNotEmpty) Text(church, style: AppText.subheadline.copyWith(color: c.secondaryLabel)),
        _NameAndDates(
          children: [
            Text(title, style: AppText.title2),
            if (dates case final dates?) Text(dates, style: AppText.headline),
          ],
        ),
      ],
    );
  }
}

class _NameAndDates extends MultiChildRenderObjectWidget {
  const _NameAndDates({required super.children});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderNameAndDates();
}

class _Line extends ContainerBoxParentData<RenderBox> {}

/// A [Row] with a baseline that wraps, which neither it nor [Wrap] does; and
/// with no [LayoutBuilder], as a month's picture asks how wide it would be.
class _RenderNameAndDates extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _Line>, RenderBoxContainerDefaultsMixin<RenderBox, _Line> {
  /// The least between the two on one line.
  static const _gap = Space.l;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Line) child.parentData = _Line();
  }

  /// The wider of the two, not both on one line.
  @override
  double computeMaxIntrinsicWidth(double height) {
    var widest = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      widest = math.max(widest, child.getMaxIntrinsicWidth(double.infinity));
    }
    return math.min(widest, pictureHeadWidth);
  }

  @override
  double computeMinIntrinsicWidth(double height) => computeMaxIntrinsicWidth(height);

  @override
  void performLayout() {
    final width = constraints.hasBoundedWidth
        ? constraints.maxWidth
        : constraints.constrainWidth(computeMaxIntrinsicWidth(double.infinity));
    final loose = BoxConstraints(maxWidth: width);
    final name = firstChild!..layout(loose, parentUsesSize: true);
    final dates = childAfter(name);
    var height = name.size.height;
    (name.parentData! as _Line).offset = Offset.zero;
    if (dates != null) {
      dates.layout(loose, parentUsesSize: true);
      final at = dates.parentData! as _Line;
      if (name.size.width + _gap + dates.size.width <= width) {
        final nameBase = name.getDistanceToBaseline(TextBaseline.alphabetic)!;
        final datesBase = dates.getDistanceToBaseline(TextBaseline.alphabetic)!;
        final base = math.max(nameBase, datesBase);
        (name.parentData! as _Line).offset = Offset(0, base - nameBase);
        at.offset = Offset(width - dates.size.width, base - datesBase);
        height = math.max(base - nameBase + height, base - datesBase + dates.size.height);
      } else {
        at.offset = Offset(0, height);
        height += dates.size.height;
      }
    }
    size = constraints.constrain(Size(width, height));
  }

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
