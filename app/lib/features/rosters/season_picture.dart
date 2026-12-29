/// Many days' picture (#320): a day a row and a duty a column, as a church
/// prints a season's roster. As wide as its names need, so none is cut.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../domain/shown_roster.dart';
import '../../l10n/app_localizations.dart';
import 'no_service.dart';
import 'picture_page.dart';
import 'roster_image.dart';

class SeasonPicture extends StatefulWidget {
  const SeasonPicture(this.picture, {super.key});

  final RosterImage picture;

  @override
  State<SeasonPicture> createState() => _SeasonPictureState();
}

class _SeasonPictureState extends State<SeasonPicture> {
  /// Past this many columns the date is again at the end of the row: by
  /// then the first is off the screen, zoomed in to read.
  static const _dutiesWithOneDate = 12;

  static const _gap = 12.0;

  /// A name longer than this goes on another line, as one in Latin letters
  /// may, rather than widen the whole picture.
  static const _longName = 136.0;

  /// How far a shaded day is past the table on each side.
  static const _shadeOut = 6.0;

  @override
  void initState() {
    super.initState();
    // A font come in late (the web's) measures otherwise.
    PaintingBinding.instance.systemFonts.addListener(_measureAgain);
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_measureAgain);
    super.dispose();
  }

  void _measureAgain() => setState(() {});

  @override
  Widget build(BuildContext context) => PicturePage(padding: Space.m, builder: _page);

  Widget _page(BuildContext context, TextStyle body) {
    final picture = widget.picture;
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final days = [for (final day in picture.days) shownRoster(day, on: RosterSurface.picture)];
    final measure = _Measure(Directionality.of(context), Localizations.maybeLocaleOf(context));
    final date = body.merge(AppText.headline);
    final small = body.merge(AppText.footnote).copyWith(color: c.secondaryLabel);
    final heading = small.copyWith(fontWeight: FontWeight.w600);
    String dateOf(ShownRoster day) => DateFormat.Md().format(day.roster.day.midnight);
    String weekdayOf(ShownRoster day) => DateFormat.E().format(day.roster.day.midnight);

    double widest(Iterable<double> widths) => widths.fold(0, math.max);
    // A 主題 is five characters a line, a tag up to seven, as wide as the
    // phone sets them (#326).
    final themeWidth = measure.width('國' * 5, small);
    final tagWidth = measure.width('國' * 7, heading);
    final datesWidth = widest([
      for (final day in days) ...[
        measure.width(dateOf(day), date),
        if (picture.weekdays) measure.width(weekdayOf(day), small),
        if (day.theme case final theme?)
          math.max(math.min(themeWidth, measure.width(theme, small)), measure.word(theme, small, most: _longName)),
        for (final e in day.tags)
          Space.s * 2 +
              math.max(
                math.min(tagWidth, measure.width(e.name, heading)),
                measure.word(e.name, heading, most: _longName),
              ),
      ],
    ]);
    final endWidth = picture.duties.length > _dutiesWithOneDate
        ? widest([for (final day in days) measure.width(dateOf(day), date)])
        : null;
    double nameWidth(String name) =>
        math.max(math.min(_longName, measure.width(name, body)), measure.word(name, body, most: double.infinity));
    final widths = [
      for (final duty in picture.duties)
        measure.inTwoLines(
          duty,
          heading,
          least: widest([
            small.fontSize! * 4,
            // Up to four characters are one line: an iPhone's Chinese is a
            // little over 1em wide (#326).
            if (duty.characters.length <= 4) measure.width(duty, heading),
            for (final day in days) ...[
              for (final p in day.duty(duty)?.people ?? const <ShownName>[]) nameWidth(p.name),
              for (final name in picture.changes?.at(day.roster, duty)?.removed ?? const <String>[]) nameWidth(name),
            ],
          ]),
        ),
    ];
    final table = datesWidth + widths.fold<double>(0, (sum, w) => sum + _gap + w) + (endWidth ?? -_gap) + _gap;
    final church = body.merge(AppText.subheadline).copyWith(color: c.secondaryLabel);
    final title = body.merge(AppText.title2);
    final head = widest([
      measure.width(picture.church, church),
      measure.width(picture.title, title),
      measure.width(picture.subtitle ?? '', date),
    ]);

    // 沒有聚會 and why on one line, where the duties are too few for it.
    final off = widest([
      for (final day in days)
        if (day.noService) measure.width(noServiceLine(l10n, offReasonOf(l10n, day)), body),
    ]);

    Widget line({bool strong = false}) =>
        Container(height: strong ? 1.5 : 0.5, color: strong ? c.secondaryLabel : c.separator);
    Widget row({required Widget first, required List<Widget> cells, Widget? last}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: datesWidth, child: first),
          for (final (i, cell) in cells.indexed) ...[
            const SizedBox(width: _gap),
            SizedBox(width: widths[i], child: cell),
          ],
          if (last != null) ...[const SizedBox(width: _gap), SizedBox(width: endWidth, child: last)],
        ],
      ),
    );
    Widget label(ShownRoster day) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(dateOf(day), style: date),
        if (picture.weekdays) Text(weekdayOf(day), style: small),
        if (day.theme case final theme?) DayTheme(theme, style: small, maxLines: 3),
        for (final e in day.tags)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Tag.event(context, e.name, e.color),
          ),
      ],
    );
    Widget cell(ShownRoster day, String duty) {
      final people = [for (final p in day.duty(duty)?.people ?? const <ShownName>[]) p.name];
      final changes = picture.changes?.at(day.roster, duty);
      // A mark is wider than its name, into the gap after it.
      Widget marked(String name, {bool struck = false}) => OverflowBox(
        alignment: AlignmentDirectional.topStart,
        fit: OverflowBoxFit.deferToChild,
        maxWidth: widths[picture.duties.indexOf(duty)] + Space.s,
        child: MarkedName(name, struck: struck),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final name in people) changes?.replaced.contains(name) ?? false ? marked(name) : Text(name),
          for (final name in changes?.removed ?? const <String>[]) marked(name, struck: true),
        ],
      );
    }

    Widget dayRow(ShownRoster day) {
      final last = endWidth == null ? null : Text(dateOf(day), style: date);
      if (!day.noService) {
        return row(first: label(day), cells: [for (final duty in picture.duties) cell(day, duty)], last: last);
      }
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.xs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: datesWidth, child: label(day)),
            const SizedBox(width: _gap),
            Expanded(
              child: Text(
                noServiceLine(l10n, offReasonOf(l10n, day)),
                style: TextStyle(color: c.secondaryLabel),
              ),
            ),
            if (last != null) SizedBox(width: endWidth, child: last),
          ],
        ),
      );
    }

    Widget shaded(Widget child) => Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          left: -_shadeOut,
          right: -_shadeOut,
          child: ColoredBox(color: c.background),
        ),
        child,
      ],
    );

    return SizedBox(
      width: math.max(table, math.min(math.max(head, datesWidth + _gap + off), pictureHeadWidth)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PictureHead(church: picture.church, title: picture.title, dates: picture.subtitle),
          const SizedBox(height: Space.m),
          row(
            first: const SizedBox.shrink(),
            cells: [for (final duty in picture.duties) Text(duty, style: heading, maxLines: 2)],
          ),
          line(),
          for (final (i, day) in days.indexed) ...[
            // Every other one shaded, to follow it across without its date
            // at the end.
            if (i.isOdd) shaded(dayRow(day)) else dayRow(day),
            // A line where a month ends.
            if (i == days.length - 1 || days[i + 1].roster.day.firstOfMonth != day.roster.day.firstOfMonth)
              line(strong: true),
          ],
          if (picture.note case final note?)
            Padding(
              padding: const EdgeInsets.only(top: Space.m),
              child: Text(note, style: small),
            ),
        ],
      ),
    );
  }
}

/// How wide words are as [Text] lays them out, unscaled: rounded up, so
/// that they fit in the room given.
class _Measure {
  _Measure(this.direction, this.locale);

  final TextDirection direction;
  final Locale? locale;
  final _known = <(String, TextStyle), double>{};

  TextPainter _paint(String text, TextStyle style, {int? maxLines, double maxWidth = double.infinity}) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: direction,
    locale: locale,
    maxLines: maxLines,
  )..layout(maxWidth: maxWidth);

  double width(String text, TextStyle style) => _known[(text, style)] ??= () {
    final p = _paint(text, style);
    final w = p.width.ceilToDouble() + 1;
    p.dispose();
    return w;
  }();

  /// The longest word of [text] that is not in Chinese or Japanese, which
  /// go on the next line anywhere.
  double word(String text, TextStyle style, {required double most}) => math.min(
    most,
    [
      for (final m in RegExp(r'[^\s\u2E80-\u9FFF\uF900-\uFAFF\uFF00-\uFFEF]+').allMatches(text)) width(m[0]!, style),
    ].fold(0, math.max),
  );

  /// The narrowest from [least] on that [text] fits in two lines of.
  double inTwoLines(String text, TextStyle style, {required double least}) {
    var w = math.max(least, word(text, style, most: double.infinity));
    final whole = width(text, style);
    while (w < whole) {
      final p = _paint(text, style, maxLines: 2, maxWidth: w);
      final fits = !p.didExceedMaxLines;
      p.dispose();
      if (fits) break;
      w += 4;
    }
    return w;
  }
}
