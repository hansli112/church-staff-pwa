/// 安排服事's table measured and laid out: for each kind of cell, what it
/// draws and how big that is, worked out together from the
/// [ShownRoster] (顯示的服事表) and the text's look. The screen paints what
/// is laid out here and sizes its rows and columns by it, so what is
/// measured is what is drawn.
///
/// - [DateLine]s: what is under a day's date, at most two lines, in both
///   the one duty's list ([DayListLayout]) and a month's head
///   ([DayHeadLayout]).
/// - [PeopleLayout]: who is in a cell, each name as it is drawn, and how
///   tall they are.
/// - [MonthLayout]: a month's table, a duty a row or a day a row: the
///   heads' height, each row's, and each cell's [PeopleLayout].
/// - [ColumnWidths]: how wide a column is, from the names alone.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../core/design/tokens.dart';
import '../../domain/models.dart';
import '../../domain/shown_roster.dart';

/// Measures text as a [Text] lays it out: the same base style (bold where
/// the phone asks for bold text), scale, locale, line height and width
/// basis as a [Text] takes from where it is ([TextRuler.of]).
class TextRuler {
  TextRuler({
    TextStyle base = const TextStyle(),
    bool bold = false,
    this.scaler = TextScaler.noScaling,
    TextDirection direction = TextDirection.ltr,
    Locale? locale,
    TextWidthBasis widthBasis = TextWidthBasis.parent,
    TextHeightBehavior? heightBehavior,
  }) : _base = base,
       _bold = bold,
       _painter = TextPainter(
         textDirection: direction,
         textScaler: scaler,
         locale: locale,
         textWidthBasis: widthBasis,
         textHeightBehavior: heightBehavior,
       );

  /// As a [Text] in [context] lays it out.
  factory TextRuler.of(BuildContext context) {
    final defaults = DefaultTextStyle.of(context);
    return TextRuler(
      base: defaults.style,
      bold: MediaQuery.boldTextOf(context),
      scaler: MediaQuery.textScalerOf(context),
      direction: Directionality.of(context),
      locale: Localizations.maybeLocaleOf(context),
      widthBasis: defaults.textWidthBasis,
      heightBehavior: defaults.textHeightBehavior ?? DefaultTextHeightBehavior.maybeOf(context),
    );
  }

  final TextScaler scaler;
  final TextStyle _base;
  final bool _bold;
  final TextPainter _painter;
  final _wrapped = <(String, TextStyle, double), String>{};

  TextStyle _style(TextStyle style) {
    final merged = _base.merge(style);
    return _bold ? merged.merge(const TextStyle(fontWeight: FontWeight.bold)) : merged;
  }

  Size size(String text, TextStyle style, {double maxWidth = double.infinity, int? maxLines}) {
    _painter
      ..text = TextSpan(text: text, style: _style(style))
      ..maxLines = maxLines
      ..layout(maxWidth: math.max(0, maxWidth));
    return _painter.size;
  }

  /// [text] in lines no wider than [width], broken only where it has a
  /// space (佐藤／美咲, Worship／Leader), never inside a word: the breaks
  /// are new lines in what it returns. A word alone too wide for a line is
  /// left to break where it must when drawn.
  String wrap(String text, TextStyle style, double width) => _wrapped[(text, style, width)] ??= () {
    final words = text.split(' ').where((w) => w.isNotEmpty).toList();
    if (words.length < 2 || size(text, style).width <= width) return text;
    final lines = <String>[];
    var line = words.first;
    for (final word in words.skip(1)) {
      final longer = '$line $word';
      if (size(longer, style).width <= width) {
        line = longer;
      } else {
        lines.add(line);
        line = word;
      }
    }
    return [...lines, line].join('\n');
  }();

  /// The narrowest [text] fits at on [lines] lines or fewer with no word
  /// broken: a word alone, its own width.
  double narrowest(String text, TextStyle style, {int lines = 2}) {
    final words = text.split(' ').where((w) => w.isNotEmpty).toList();
    final whole = size(text, style).width;
    if (lines < 2 || words.length < 2) return whole;
    var best = whole;
    for (var k = 1; k < words.length; k++) {
      final first = size(words.take(k).join(' '), style).width;
      final rest = narrowest(words.skip(k).join(' '), style, lines: lines - 1);
      best = math.min(best, math.max(first, rest));
    }
    return best;
  }

  void dispose() => _painter.dispose();
}

// ---------------------------------------------------------------------------
// Under a date.

/// One line under a day's date: its [text] in its [style] (the colour the
/// screen's), on up to [maxLines] lines, cut short past them. A date has
/// two lines under it at most ([DateLine.under]).
sealed class DateLine {
  const DateLine(this.text, this.maxLines);

  /// A 特別活動's line, and the count after one.
  static final eventStyle = AppText.caption.copyWith(fontWeight: FontWeight.w600);

  /// A 每週主題's line, and a weekday's.
  static const plainStyle = AppText.caption;

  final String text;
  final int maxLines;

  TextStyle get style;

  /// What is under [day]'s date. A 每週主題 first, plain: alone, on up to
  /// two lines; with 特別活動, one, and the next the first of them in its
  /// colour and how many more. Else its 特別活動: one alone on up to two
  /// lines, two a line each, past two the first and how many more on the
  /// second. Nothing under it: its weekday when [weekday], else nothing.
  static List<DateLine> under(ShownRoster day, {DateTime? weekday}) => switch ((day.theme, day.tags)) {
    (final theme?, []) => [ThemeLine(theme, maxLines: 2)],
    (final theme?, [final tag]) => [ThemeLine(theme), TagLine(tag)],
    (final theme?, [final tag, ...final rest]) => [ThemeLine(theme), TagLine(tag, more: rest.length)],
    (null, []) => [?(weekday == null ? null : WeekdayLine(weekday))],
    (null, [final tag]) => [TagLine(tag, maxLines: 2)],
    (null, [final a, final b]) => [TagLine(a), TagLine(b)],
    (null, [final tag, ...final rest]) => [TagLine(tag), MoreLine(rest.length)],
  };

  /// How tall [lines] are, [width] wide.
  static double heightOf(TextRuler ruler, List<DateLine> lines, double width) => lines.fold(
    0.0,
    (h, line) => h + ruler.size(line.text, line.style, maxWidth: width, maxLines: line.maxLines).height,
  );
}

/// The 每週主題, plain.
final class ThemeLine extends DateLine {
  const ThemeLine(String theme, {int maxLines = 1}) : super(theme, maxLines);

  @override
  TextStyle get style => DateLine.plainStyle;
}

/// A 特別活動 in its colour; [more] after it on the same line, how many
/// more there are.
final class TagLine extends DateLine {
  TagLine(this.tag, {int maxLines = 1, this.more = 0}) : super(tag.name, maxLines);

  final EventTag tag;
  final int more;

  @override
  TextStyle get style => DateLine.eventStyle;
}

/// How many more 特別活動, a line to itself.
final class MoreLine extends DateLine {
  MoreLine(this.more) : super('+$more', 1);

  final int more;

  @override
  TextStyle get style => DateLine.eventStyle;
}

/// 空格: how many cells of the day I arrange have nobody yet, last under
/// its date in 安排服事's table, [text] as the language says it. On two
/// lines where the date is narrower (large text): it widens no column.
final class EmptyLine extends DateLine {
  EmptyLine(String text) : super(text, 2);

  @override
  TextStyle get style => DateLine.plainStyle;
}

/// The day's weekday, nothing else being under its date.
final class WeekdayLine extends DateLine {
  WeekdayLine(DateTime day) : super(DateFormat.E().format(day), 1);

  @override
  TextStyle get style => DateLine.plainStyle;
}

/// A day at the start of its row down the one duty's list, as a calendar
/// has it under its month: the day's number and [lines] under it. Every
/// row is as tall ([rowHeight]); two lines under the date always fit.
abstract final class DayListLayout {
  static const dayStyle = AppText.title3;

  /// The day's number is set tighter than [dayStyle]'s own.
  static const dayHeight = 1.1;

  /// Measured for how much of a 特別活動's name a line shows: most are
  /// four characters or so, the rest are cut short.
  static const eventRuler = '特別活動';

  /// Under [day]'s number: its [DateLine]s, its weekday when nothing else.
  static List<DateLine> lines(ShownRoster day) => DateLine.under(day, weekday: day.roster.day.midnight);

  /// The same for every day, however long their 特別活動: the room is the
  /// duties'. Wide enough for the day's number, the weekdays of [days] and
  /// [eventRuler], up to 140 at the largest text.
  static double widthFor(TextRuler ruler, Iterable<Roster> days) {
    final labels = <(String, TextStyle)>{
      ('30', dayStyle),
      (eventRuler, DateLine.eventStyle),
      for (final day in days) (DateFormat.E().format(day.day.midnight), DateLine.plainStyle),
    };
    var widest = 0.0;
    for (final (text, style) in labels) {
      widest = math.max(widest, ruler.size(text, style, maxLines: 1).width);
    }
    return math.min(140, (Space.m + widest + Space.xs).ceilToDouble());
  }

  /// How tall the day's number and two lines under it are, at [scale], with
  /// the row's line under them.
  static double dateHeight(TextScaler scale) =>
      scale.scale(dayStyle.fontSize!) * dayHeight +
      scale.scale(DateLine.eventStyle.fontSize!) * DateLine.eventStyle.height! * 2 +
      1;

  /// A day's row: two lines of names; a day's number and two lines under
  /// it.
  static double rowHeight(TextScaler scale, TargetPlatform platform) => [
    Space.minTap(platform) + Space.s,
    scale.scale(15) * 1.3 * 2 + Space.m,
    dateHeight(scale),
  ].reduce(math.max);

  /// A month's name's row.
  static double monthHeight(TextScaler scale) => scale.scale(17) * 1.3 + Space.m + Space.s;
}

/// A day at the top of its column, or the start of its row, along a month:
/// the day's number and its weekday on one line at the top, its
/// [DateLine]s under them.
abstract final class DayHeadLayout {
  static const dayStyle = AppText.headline;
  static const weekdayStyle = AppText.caption;

  /// Between the day's number and its weekday.
  static const gap = 3.0;

  static const padding = EdgeInsetsDirectional.fromSTEB(Space.s, Space.s, Space.xs, Space.s);

  /// Under [day]'s number and weekday; last, its 空格 ([empty], what it
  /// says), when it has any.
  static List<DateLine> lines(ShownRoster day, {String? empty}) => [
    ...DateLine.under(day),
    if (empty != null) EmptyLine(empty),
  ];

  /// The narrowest a day's head can be for the longest of [days]' dates
  /// and weekdays to fit their line.
  static double widthFor(TextRuler ruler, Iterable<Roster> days) {
    final weekday = {
      for (final day in days) ruler.size(DateFormat.E().format(day.day.midnight), weekdayStyle).width,
    }.fold(0.0, math.max);
    return (ruler.size('30', dayStyle).width + gap + weekday + padding.horizontal).ceilToDouble();
  }

  /// How tall the tallest head of [days] is, [width] wide: the date's line
  /// and the most lines under any of them, 空格 ([empty]) too, with the
  /// line under it.
  static double heightFor(
    TextRuler ruler,
    Iterable<ShownRoster> days,
    double width, {
    String? Function(ShownRoster day)? empty,
  }) {
    final room = width - padding.horizontal;
    final under = days.map((d) => DateLine.heightOf(ruler, lines(d, empty: empty?.call(d)), room)).fold(0.0, math.max);
    final date = math.max(ruler.size('30', dayStyle).height, ruler.size('日', weekdayStyle).height);
    return (padding.vertical + date + under + 1).ceilToDouble();
  }
}

// ---------------------------------------------------------------------------
// Who is in a cell.

/// How many duties someone has at the day's 聚會, two or more
/// ([ShownName.atOnce]): a small grey number raised after their name,
/// [gap] from it, as a footnote's mark. Nothing is held back for it: it
/// takes the cell's end padding as far as [spare], which a digit fits at
/// the phone's own text size; past that the name gives way.
abstract final class AtOnceCount {
  static const gap = 1.0;

  /// How much of the cell's end padding it may take: a name with it fits
  /// a column as wide as the names alone ([ColumnWidths]).
  static const spare = Space.s;

  /// Its look, but for its colour.
  static const style = TextStyle(fontSize: 11, height: 1, fontWeight: FontWeight.w600);

  /// What [count] takes beside a name, [gap] with it.
  static double widthOf(TextRuler ruler, int count) => gap + ruler.size('$count', style).width;
}

/// One name in a cell as it is drawn: [text] (broken at its spaces to fit,
/// along a month), on up to [maxLines] (null: as many as it takes),
/// wrapping when [softWrap], [cut] short with an ellipsis past them.
class NameLayout {
  const NameLayout(this.name, this.text, {required this.maxLines, required this.softWrap, required this.cut});

  final ShownName name;
  final String text;
  final int? maxLines;
  final bool softWrap;
  final bool cut;

  /// The style it is drawn in, but for its colour: bold when it is mine.
  TextStyle get style => PeopleLayout.styleOf(name);
}

/// Who is on a duty one day as a cell draws them: up to two names a line
/// each ([names]), past two how many [more]; the cell's [padding], of
/// whose end a [AtOnceCount] may take [spare]; [gap] between the names.
class PeopleLayout {
  const PeopleLayout._({
    required this.names,
    required this.more,
    required this.moreInLine,
    required this.gap,
    required this.spare,
    required this.padding,
    required this.height,
  });

  /// A line a name, cut short past it: the one duty's list, and someone
  /// held. Past two, the count after the second, the row's two lines kept.
  factory PeopleLayout.inLine(List<ShownName> people) {
    final (:shown, :more) = twoNames(people);
    final spare = _spare(people);
    return PeopleLayout._(
      names: [for (final n in shown) NameLayout(n, n.name, maxLines: 1, softWrap: false, cut: true)],
      more: more,
      moreInLine: true,
      gap: 0,
      spare: spare,
      padding: _padded(_listPadding, spare),
      height: null,
    );
  }

  /// Along a month's narrow columns, [width] wide with its padding: each
  /// name broken at its spaces to fit, a word kept whole, on as many lines
  /// as that takes; one with a count as many as it was measured to, cut
  /// short past them. Past two, the count under them. [border]: the line
  /// under the cell, inside it.
  factory PeopleLayout.measured(
    List<ShownName> people, {
    required TextRuler ruler,
    required double width,
    double border = 0,
  }) {
    final (:shown, :more) = twoNames(people);
    final spare = _spare(people);
    final nameWidth = width - _monthPadding.horizontal;
    var height = _monthPadding.vertical + border + _nameGap * math.max(0, shown.length - 1);
    final names = <NameLayout>[];
    for (final n in shown) {
      final counted = n.atOnce != null;
      // Beside a count: the end padding as far as [AtOnceCount.spare], the
      // rest of the name's room after the number.
      final room = switch (n.atOnce) {
        final count? => nameWidth + AtOnceCount.spare - AtOnceCount.widthOf(ruler, count),
        null => nameWidth,
      };
      final text = ruler.wrap(n.name, styleOf(n), room);
      final maxLines = counted ? '\n'.allMatches(text).length + 1 : null;
      names.add(NameLayout(n, text, maxLines: maxLines, softWrap: true, cut: counted));
      height += ruler.size(text, styleOf(n), maxWidth: room, maxLines: maxLines).height;
    }
    if (more > 0) height += ruler.size('+$more', nameStyle).height;
    return PeopleLayout._(
      names: names,
      more: more,
      moreInLine: false,
      gap: _nameGap,
      spare: spare,
      padding: _padded(_monthPadding, spare),
      height: height,
    );
  }

  /// A name's look, but for its colour.
  static const nameStyle = AppText.subheadline;

  /// [name]'s look: mine in bold.
  static TextStyle styleOf(ShownName name) => name.mine ? nameStyle.copyWith(fontWeight: FontWeight.w700) : nameStyle;

  /// Between two people along a month.
  static const _nameGap = 6.0;

  /// Around who is in a cell: along a month, the same all round; on the one
  /// duty's list, less above and below.
  static const _monthPadding = EdgeInsets.all(Space.s);
  static const _listPadding = EdgeInsets.fromLTRB(Space.s, Space.xs, Space.s, Space.xs);

  static double _spare(List<ShownName> people) => people.any((p) => p.atOnce != null) ? AtOnceCount.spare : 0;

  static EdgeInsetsGeometry _padded(EdgeInsets p, double spare) =>
      spare == 0 ? p : EdgeInsetsDirectional.fromSTEB(p.left, p.top, p.right - spare, p.bottom);

  final List<NameLayout> names;

  /// How many more than [names] there are.
  final int more;

  /// The count after the last name, on its line; else under it.
  final bool moreInLine;

  /// Between two names.
  final double gap;

  /// The cell's end padding given to the [AtOnceCount]s: the names
  /// without one keep off it.
  final double spare;

  /// Around the names, [spare] already taken off its end.
  final EdgeInsetsGeometry padding;

  /// How tall the cell is for them, its padding and the line under it in;
  /// null on the one duty's list, a row as tall as any.
  final double? height;
}

/// Who a cell names: everyone up to two, past two the first two and how
/// many more. A drag moves one person, so a cell shows two to hold.
({List<T> shown, int more}) twoNames<T>(List<T> all) =>
    all.length <= 2 ? (shown: all, more: 0) : (shown: all.take(2).toList(), more: all.length - 2);

// ---------------------------------------------------------------------------
// A month's table.

/// A month's table, laid out once for the columns' [cellWidth]: a duty a
/// row ([byDuty]), its name at the start and the dates at the top, or a
/// day a row, its date at the start and the duties' names at the top.
/// Each row is as tall as its tallest cell or what starts it, the heads as
/// tall as the tallest; a day with 沒有聚會 makes no row taller.
class MonthLayout {
  MonthLayout({
    required TextRuler ruler,
    required List<ShownRoster> days,
    required List<String> duties,
    required this.byDuty,
    required double startWidth,
    required double dateWidth,
    required this.cellWidth,
    required double least,
    double border = 0,
    String? Function(ShownRoster day)? empty,
  }) {
    for (final role in duties) {
      _dutyNames[role] = byDuty
          ? ruler.wrap(role, dutyNameStyle, startWidth - dutyNamePadding.horizontal)
          : ruler.wrap(role, headStyle, cellWidth - headPadding.horizontal);
    }
    for (final day in days) {
      final cells = _cells[day] = {};
      for (final role in duties) {
        cells[role] = PeopleLayout.measured(
          day.duty(role)?.people ?? const [],
          ruler: ruler,
          width: cellWidth,
          border: border,
        );
      }
    }
    // 沒有聚會 runs on over its row, or is one block down its column (no
    // duty shows), and a day without the duty shows a dash: neither makes
    // a row taller.
    double people(ShownRoster day, String role) => day.duty(role) == null ? 0 : _cells[day]![role]!.height!;
    headHeight = byDuty
        ? DayHeadLayout.heightFor(ruler, days, cellWidth, empty: empty)
        : (duties
                      .map(
                        (r) =>
                            ruler.size(_dutyNames[r]!, headStyle, maxWidth: cellWidth - headPadding.horizontal).height,
                      )
                      .fold(0.0, math.max) +
                  headPadding.vertical +
                  1)
              .ceilToDouble();
    rowHeights = byDuty
        ? [
            for (final role in duties)
              [
                least,
                ruler.size(_dutyNames[role]!, dutyNameStyle, maxWidth: startWidth - dutyNamePadding.horizontal).height +
                    Space.m,
                for (final day in days) people(day, role),
              ].reduce(math.max).ceilToDouble(),
          ]
        : [
            for (final day in days)
              [
                least,
                DayHeadLayout.heightFor(ruler, [day], dateWidth, empty: empty),
                for (final role in duties) people(day, role),
              ].reduce(math.max).ceilToDouble(),
          ];
  }

  /// A duty's name at the start of its row, a duty a row.
  static const dutyNameStyle = TextStyle(fontSize: 13, height: 1.3, fontWeight: FontWeight.w600);
  static const dutyNamePadding = EdgeInsetsDirectional.only(start: Space.s, end: Space.xs);

  /// A duty's name over its column, a day a row.
  static final headStyle = AppText.footnote.copyWith(fontWeight: FontWeight.w600);
  static const headPadding = EdgeInsets.all(Space.s);

  /// The duties' names at the start of their rows are this wide at least:
  /// four characters, longer ones on more lines.
  static const namesWidth = 64.0;

  /// How wide the duties' names' column is, a duty a row: four characters
  /// of a name a line at least, and its longest word whole (賛美リード,
  /// Offering); longer names on more lines, broken at their spaces. No
  /// wider than [ColumnWidths.widest].
  static double startWidthFor(TextRuler ruler, List<String> duties) => math.min(
    ColumnWidths.widest,
    [
      namesWidth,
      for (final name in ['服事項目', ...duties])
        ruler.narrowest(name, dutyNameStyle, lines: name.length) + dutyNamePadding.horizontal,
    ].reduce(math.max).ceilToDouble(),
  );

  final bool byDuty;
  final double cellWidth;

  /// The heads' row: the dates' a duty a row, the duties' names' a day a
  /// row.
  late final double headHeight;

  /// Each row's height, a duty's or a day's, in order.
  late final List<double> rowHeights;

  final _dutyNames = <String, String>{};
  final _cells = Map<ShownRoster, Map<String, PeopleLayout>>.identity();

  /// [role]'s name as it is drawn, broken at its spaces to fit.
  String dutyName(String role) => _dutyNames[role]!;

  /// Who is on [role] on [day], one of the days it was laid out for.
  PeopleLayout cell(ShownRoster day, String role) => _cells[day]![role]!;
}

// ---------------------------------------------------------------------------
// How wide a column is.

/// How wide the columns are at least, measured from the names alone.
/// Measured widths are kept, by text and look: the names barely change
/// between builds, and a build may come with every move of a held cell.
class ColumnWidths {
  /// The narrowest a day's column gets: five of them beside the duties'
  /// names ([MonthLayout.namesWidth]) on a phone 390pt wide; room for a
  /// name of three characters, or the ＋ of a place to fill, and the cell's
  /// padding.
  static const narrowest = Space.xxl + Space.s * 2;

  /// The widest a column gets for a long name; past it, names are cut short
  /// or take more lines.
  static const widest = 120.0;

  final _measured = <(String, TextStyle, double, int), double>{};

  /// Measured again from the next: a font has come, the one standing in
  /// for it measured them.
  void clear() => _measured.clear();

  /// The width of every column, the same for all: the widest of [heads]
  /// (the duties' names, on two lines as the head draws them; a month's
  /// dates have none), and of the people on [duties] on [days] as a cell
  /// shows them ([twoNames]) on [lines] lines, leaving out the longest
  /// tenth of those: they take more lines instead (a day a row, are cut
  /// short). A count after a name widens nothing: it makes do in the
  /// cell's end padding ([AtOnceCount]). Each breaks only at a space, a
  /// word kept whole. Measured in the language shown, so short names
  /// (李美玉) fit more columns than long ones (Christopher Lee). No column is wider than [widest], nor narrower than
  /// [least] or [narrowest]; with the cells' padding and a pixel to spare.
  double wanted(
    TextRuler ruler, {
    required Iterable<String> heads,
    required Set<String> duties,
    required Iterable<Roster> days,
    int lines = 1,
    double least = narrowest,
  }) {
    final scale = ruler.scaler.scale(14);
    double measure(String text, TextStyle style, int lines) =>
        _measured[(text, style, scale, lines)] ??= ruler.narrowest(text, style, lines: lines).ceilToDouble();

    var widest = 0.0;
    for (final head in heads) {
      widest = math.max(widest, measure(head, MonthLayout.headStyle, 2));
    }
    final names = <double>[
      for (final day in days)
        for (final d in day.duties)
          if (duties.contains(d.role))
            for (final name in twoNames(d.people).shown) measure(name, PeopleLayout.nameStyle, lines),
    ]..sort();
    if (names.isNotEmpty) widest = math.max(widest, names[names.length - 1 - names.length ~/ 10]);
    if (_measured.length > 2000) _measured.clear();
    // The dates fit their line however large the text, past [widest] too.
    final low = math.max(least, narrowest);
    return (widest + Space.s * 2 + 1).clamp(low, math.max(low, ColumnWidths.widest));
  }
}
