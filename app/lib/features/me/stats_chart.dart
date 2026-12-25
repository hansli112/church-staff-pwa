import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/design/delayed_spinner.dart';
import '../../core/design/tokens.dart';
import '../../domain/day.dart';
import '../../domain/stats_period.dart';
import '../../l10n/app_localizations.dart';
import 'week_bar.dart';

/// One bar of a [StatsChart]: from its first day, as tall as [amount]
/// (null: nothing told in it), which [text] says in full.
typedef StatsBar = ({Day start, int? amount, String text});

/// 統計's bars, 奉獻's and 人數's (2026-12-25): one a week, month or year, as
/// tall as its amount against the biggest. One is picked, darker than the
/// rest, and said in full over them: when, and how much. At first the latest
/// with anything told; any other by a tap, or drawing across.
class StatsChart extends StatefulWidget {
  const StatsChart({super.key, required this.period, required this.bars, this.note});

  final StatsPeriod period;
  final List<StatsBar> bars;

  /// After when the picked one is (平均每次); null for none.
  final String? note;

  @override
  State<StatsChart> createState() => _StatsChartState();
}

class _StatsChartState extends State<StatsChart> {
  static const _tallest = 120.0;

  /// Between two labels side by side.
  static const _apart = 4.0;

  int? _picked;

  /// Under a bar: its first day, its month or its year.
  String _tick(StatsBar b) => switch (widget.period) {
    StatsPeriod.weeks => DateFormat.Md().format(b.start.midnight),
    StatsPeriod.months => DateFormat.MMM().format(b.start.midnight),
    StatsPeriod.years => DateFormat.y().format(b.start.midnight),
  };

  /// All of when a bar is: 12月13日 – 12月19日, 2026年11月, 2026年.
  String _when(StatsBar b) => switch (widget.period) {
    StatsPeriod.weeks => weekLabel(b.start, widget.bars.last.start),
    StatsPeriod.months => DateFormat.yMMM().format(b.start.midnight),
    StatsPeriod.years => DateFormat.y().format(b.start.midnight),
  };

  static Size _size(BuildContext context, String text, TextStyle style) {
    // As Text sets it with 粗體文字 on, wider.
    final bold = MediaQuery.boldTextOf(context) ? style.copyWith(fontWeight: FontWeight.bold) : style;
    final painter = TextPainter(
      text: TextSpan(text: text, style: DefaultTextStyle.of(context).style.merge(bold)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
      maxLines: 1,
    )..layout();
    try {
      return painter.size;
    } finally {
      painter.dispose();
    }
  }

  /// Where the ticks go, by bar: under its middle, or as far in as the edge
  /// has it; every one, or every second, third… from [picked]'s, which is
  /// always there, as many as stand apart.
  static Map<int, double> _ticksAt(List<double> widths, double width, int picked) {
    final slot = width / widths.length;
    double left(int i) => math.max(0, math.min(slot * (i + 0.5) - widths[i] / 2, width - widths[i]));
    for (var step = 1; ; step++) {
      final shown = [
        for (var i = 0; i < widths.length; i++)
          if ((i - picked) % step == 0) i,
      ];
      final apart = [
        for (var k = 1; k < shown.length; k++) left(shown[k]) - left(shown[k - 1]) - widths[shown[k - 1]],
      ].every((gap) => gap >= _apart);
      if (apart) return {for (final i in shown) i: left(i)};
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final l10n = L10n.of(context);
    final bars = widget.bars;
    final biggest = bars.fold<int>(0, (a, b) => math.max(a, b.amount ?? 0));
    // No room kept for bars there are none of.
    final tallest = biggest == 0 ? 2.0 : _tallest;
    final latest = bars.lastIndexWhere((b) => b.amount != null);
    final picked = _picked ?? (latest < 0 ? bars.length - 1 : latest);

    TextStyle tickStyle(int i) => i == picked
        ? AppText.caption.copyWith(color: c.label, fontWeight: FontWeight.w600)
        : AppText.caption.copyWith(color: c.secondaryLabel);

    Widget said(String text, TextStyle style) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, style: style, maxLines: 1),
    );

    return Padding(
      key: const ValueKey('stats-chart'),
      padding: const EdgeInsets.all(Space.m),
      child: LayoutBuilder(
        builder: (context, box) {
          final slot = box.maxWidth / bars.length;
          final ticks = [for (final b in bars) _tick(b)];
          final sizes = [for (var i = 0; i < bars.length; i++) _size(context, ticks[i], tickStyle(i))];
          final ticksAt = _ticksAt([for (final s in sizes) s.width], box.maxWidth, picked);
          final line = sizes.fold<double>(0, (a, s) => math.max(a, s.height));

          void pick(int i) => setState(() => _picked = i);
          void pickAt(Offset at) => pick((at.dx / slot).floor().clamp(0, bars.length - 1));

          Widget bar(int i) => Semantics(
            container: true,
            label: _when(bars[i]),
            value: bars[i].text,
            selected: i == picked,
            onTap: () => pick(i),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                key: ValueKey('stats-bar-${bars[i].start.key}'),
                height: biggest == 0 ? tallest : (tallest * (bars[i].amount ?? 0) / biggest).clamp(2, tallest),
                margin: const EdgeInsets.symmetric(horizontal: Space.xs),
                decoration: BoxDecoration(
                  color: i == picked ? c.accent : c.accent.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(Radii.s),
                ),
              ),
            ),
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Each bar says the same of itself. One under the other where
              // they do not fit side by side.
              ExcludeSemantics(
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: Space.s,
                  children: [
                    said(
                      [_when(bars[picked]), ?widget.note].join(l10n.dotSeparator),
                      AppText.footnote.copyWith(color: c.secondaryLabel),
                    ),
                    said(bars[picked].text, AppText.headline),
                  ],
                ),
              ),
              const SizedBox(height: Space.m),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTapDown: (e) => pickAt(e.localPosition),
                onHorizontalDragStart: (e) => pickAt(e.localPosition),
                onHorizontalDragUpdate: (e) => pickAt(e.localPosition),
                child: SizedBox(
                  height: tallest,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [for (var i = 0; i < bars.length; i++) Expanded(child: bar(i))],
                  ),
                ),
              ),
              const SizedBox(height: Space.xs),
              ExcludeSemantics(
                child: SizedBox(
                  height: line,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (final MapEntry(key: i, value: left) in ticksAt.entries)
                        Positioned(
                          left: left,
                          top: 0,
                          child: Text(ticks[i], style: tickStyle(i), maxLines: 1, softWrap: false),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// In place of a [StatsChart] still being read, as when another period is
/// picked: a spinner after a while. Keyed by what is read, to wait anew.
class StatsReading extends StatelessWidget {
  const StatsReading({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(Space.xl),
    child: DelayedSpinner(),
  );
}

/// What a [StatsChart] turns over: 近 6 週, 依月, 依年.
class StatsPeriodMenu extends StatelessWidget {
  const StatsPeriodMenu({super.key, required this.period, required this.onChanged});

  final StatsPeriod period;
  final ValueChanged<StatsPeriod> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return StatsMenu<StatsPeriod>(
      key: const ValueKey('stats-period'),
      value: period,
      options: StatsPeriod.values,
      label: (p) => switch (p) {
        StatsPeriod.weeks => l10n.offeringStatsWeeks(StatsPeriod.weeks.count),
        StatsPeriod.months => l10n.offeringStatsMonths,
        StatsPeriod.years => l10n.offeringStatsYears,
      },
      onChanged: onChanged,
    );
  }
}

/// The row over a [StatsChart] its [menus] are in: at either end while they
/// fit, else one under the other.
class StatsMenus extends StatelessWidget {
  const StatsMenus({super.key, required this.menus});

  final List<Widget> menus;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Space.l, Space.m, Space.l, 0),
    child: SizedBox(
      width: double.infinity,
      child: Wrap(alignment: WrapAlignment.spaceBetween, spacing: Space.m, children: menus),
    ),
  );
}

/// [value], and a menu of [options] to change it (the ▾ of the canvas).
class StatsMenu<T> extends StatelessWidget {
  const StatsMenu({
    super.key,
    required this.value,
    required this.options,
    required this.label,
    required this.onChanged,
  });

  final T value;
  final List<T> options;
  final String Function(T) label;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => PopupMenuButton<T>(
    initialValue: value,
    onSelected: onChanged,
    itemBuilder: (_) => [
      for (final o in options)
        PopupMenuItem(
          value: o,
          child: Semantics(
            selected: o == value,
            child: Row(
              children: [
                Expanded(child: Text(label(o))),
                if (o == value) ...[
                  const SizedBox(width: Space.m),
                  Icon(Symbols.check_rounded, size: 22, color: AppColors.of(context).accent),
                ],
              ],
            ),
          ),
        ),
    ],
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: Space.minTap(Theme.of(context).platform)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(label(value), style: AppText.headline, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          Icon(Symbols.expand_more_rounded, color: AppColors.of(context).accent),
        ],
      ),
    ),
  );
}
