/// 分享服事表's picture (2026-11-19): a service's roster to send to a group
/// chat. A month is one row a duty and one column a day, so it is tall like
/// a phone; one day a list (DayPicture), a season a day a row
/// (SeasonPicture, #320). Only the names arranged, nothing of who cannot
/// serve. Shared again, it marks who changed since its days last went out
/// (2026-11-28, domain/share_changes.dart).
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/design/components.dart';
import '../../core/design/theme.dart';
import '../../core/design/tokens.dart';
import '../../domain/models.dart';
import '../../domain/share_changes.dart';
import '../../domain/share_pages.dart';
import '../../domain/shown_roster.dart';
import '../../l10n/app_localizations.dart';
import 'day_picture.dart';
import 'no_service.dart';
import 'season_picture.dart';

/// The picture: the church's name, the service and month, then the table.
/// Light whatever the phone's look, as a picture is seen in a chat. How
/// the days are set out: [layout] (#320).
class RosterImage extends StatelessWidget {
  const RosterImage({
    super.key,
    required this.church,
    required this.title,
    required this.days,
    required this.duties,
    this.changes,
    this.note,
    this.subtitle,
    this.layout = PictureLayout.dayColumns,
    this.weekdays = false,
  });

  final String church;
  final String title;

  /// The dates it is of, under a [title] that does not say them: every
  /// picture but a month's.
  final String? subtitle;
  final PictureLayout layout;

  /// The weekday under each date: a service that meets more than once a
  /// week. A month's says only the date.
  final bool weekdays;
  final List<Roster> days;
  final List<String> duties;

  /// What to mark since the month's picture was last shared.
  final ShareChanges? changes;

  /// Under the table: how many are marked, or that it is an update.
  final String? note;

  /// 換人 and 拿掉's mark, as a highlighter's on paper: the picture is
  /// always light, so black on it is 16:1 and the grey struck through 5.2:1.
  static const marked = Color(0xFFFFE2A8);

  @override
  Widget build(BuildContext context) => switch (layout) {
    PictureLayout.dayColumns => _dayColumns(context),
    PictureLayout.list => DayPicture(this),
    PictureLayout.dayRows => SeasonPicture(this),
  };

  Widget _dayColumns(BuildContext context) {
    final theme = buildTheme(Brightness.light);
    return Theme(
      data: theme,
      child: Builder(
        builder: (context) {
          final c = AppColors.of(context);
          final line = BorderSide(color: c.separator, width: 0.5);
          Widget cell(Widget child, {bool first = false}) => Padding(
            padding: EdgeInsetsDirectional.fromSTEB(first ? 0 : Space.m, Space.s, 0, Space.s),
            child: child,
          );
          // A duty's row: the cell's padding, the line under it and its most lines of names
          // (one at least); the duty's own name is smaller.
          // In the app's font, as the rest of the app (Martha Latin on
          // Android, the system's on iOS): AppText has no family of its own.
          final body = theme.textTheme.bodyLarge!.copyWith(color: c.label);
          final scaler = MediaQuery.textScalerOf(context);
          double linesHigh(int n) {
            final p = TextPainter(
              text: TextSpan(text: List.filled(n, '國').join('\n'), style: body),
              textScaler: scaler,
              textDirection: Directionality.of(context),
            )..layout();
            final h = p.height;
            p.dispose();
            return h;
          }

          // The names alone: no 小組 icon, no count, nobody greyed.
          final shown = [for (final day in days) shownRoster(day, on: RosterSurface.picture)];
          List<String> names(ShownRoster day, String duty) => [
            for (final p in day.duty(duty)?.people ?? const <ShownName>[]) p.name,
          ];
          final heights = [
            for (final duty in duties)
              Space.s * 2 +
                  line.width +
                  linesHigh(
                    [
                      1,
                      for (final day in shown)
                        if (!day.noService)
                          names(day, duty).length + (changes?.at(day.roster, duty)?.removed.length ?? 0),
                    ].reduce(math.max),
                  ),
          ];
          Widget row(double height, Widget child) => Container(
            height: height,
            alignment: AlignmentDirectional.topStart,
            decoration: BoxDecoration(border: Border(bottom: line)),
            child: child,
          );
          return DefaultTextStyle(
            style: body,
            child: Container(
              color: c.surface,
              padding: const EdgeInsets.all(Space.l),
              child: IntrinsicWidth(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (church.isNotEmpty) Text(church, style: AppText.subheadline.copyWith(color: c.secondaryLabel)),
                    Text(title, style: AppText.title2),
                    if (subtitle case final dates?) Text(dates, style: AppText.headline),
                    const SizedBox(height: Space.m),
                    // A duty a row and a day a column (2026-11-19): a month
                    // is 4 or 5 days, so as many duties as a church has
                    // make it longer, not wider, and it reads on a phone.
                    // The duties' rows are measured, not left to the table,
                    // so that a day with no meeting is one block down them
                    // all (沒有聚會, with why).
                    Table(
                      defaultColumnWidth: const IntrinsicColumnWidth(),
                      defaultVerticalAlignment: TableCellVerticalAlignment.top,
                      children: [
                        TableRow(
                          decoration: BoxDecoration(border: Border(bottom: line)),
                          children: [
                            const SizedBox.shrink(),
                            for (final day in shown) cell(_DayLabel(day, weekday: weekdays)),
                          ],
                        ),
                        if (duties.isNotEmpty)
                          TableRow(
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (final (i, duty) in duties.indexed)
                                    row(
                                      heights[i],
                                      cell(
                                        first: true,
                                        Text(
                                          duty,
                                          style: AppText.footnote.copyWith(
                                            color: c.secondaryLabel,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              for (final day in shown)
                                if (day.noService)
                                  Padding(
                                    // Off the names before it.
                                    padding: const EdgeInsetsDirectional.only(start: Space.s),
                                    child: DecoratedBox(
                                      position: DecorationPosition.foreground,
                                      decoration: BoxDecoration(border: Border(bottom: line)),
                                      child: NoServiceBlock(
                                        reason: offReasonOf(L10n.of(context), day) ?? '',
                                        height: heights.fold<double>(0, (a, b) => a + b),
                                      ),
                                    ),
                                  )
                                else
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      for (final (i, duty) in duties.indexed)
                                        row(
                                          heights[i],
                                          cell(
                                            _Names(names(day, duty), changes?.at(day.roster, duty)),
                                          ),
                                        ),
                                    ],
                                  ),
                            ],
                          ),
                      ],
                    ),
                    if (note != null)
                      Padding(
                        padding: const EdgeInsets.only(top: Space.m),
                        child: Text(note!, style: AppText.footnote.copyWith(color: c.secondaryLabel)),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A cell's names, one a line: those on in someone's place marked, then
/// those taken off struck through.
class _Names extends StatelessWidget {
  const _Names(this.people, this.changes);

  final List<String> people;
  final CellChanges? changes;

  @override
  Widget build(BuildContext context) {
    final changes = this.changes;
    if (changes == null) return Text(people.join('\n'));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final name in people) changes.replaced.contains(name) ? MarkedName(name) : Text(name),
        for (final name in changes.removed) MarkedName(name, struck: true),
      ],
    );
  }
}

/// A name changed since it was shared, as highlighted on paper: someone in
/// another's place, or one taken off, [struck] through. It starts where it
/// would unmarked, the mark showing round it, and takes [Space.xs] more
/// room after it.
class MarkedName extends StatelessWidget {
  const MarkedName(this.name, {super.key, this.struck = false});

  final String name;
  final bool struck;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final start = Directionality.of(context) == ui.TextDirection.rtl ? Space.xs : -Space.xs;
    return Container(
      transform: Matrix4.translationValues(start, 0, 0),
      padding: const EdgeInsets.symmetric(horizontal: Space.xs),
      decoration: BoxDecoration(color: RosterImage.marked, borderRadius: BorderRadius.circular(4)),
      child: Text(
        name,
        style: struck
            ? TextStyle(
                color: c.secondaryLabel,
                decoration: TextDecoration.lineThrough,
                decorationColor: c.secondaryLabel,
              )
            : null,
      ),
    );
  }
}

class _DayLabel extends StatelessWidget {
  const _DayLabel(this.day, {this.weekday = false});

  final ShownRoster day;
  final bool weekday;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(DateFormat.MMMd().format(day.roster.day.midnight), style: const TextStyle(fontWeight: FontWeight.w600)),
        if (weekday)
          Text(
            DateFormat.E().format(day.roster.day.midnight),
            style: AppText.footnote.copyWith(color: AppColors.of(context).secondaryLabel),
          ),
        // The 每週主題, about nine characters a line, two at most.
        if (day.theme case final theme?)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: AppText.footnote.fontSize! * 9),
              child: DayTheme(theme, style: AppText.footnote, maxLines: 2),
            ),
          ),
        for (final e in day.tags)
          Padding(
            padding: const EdgeInsets.only(top: Space.xs),
            child: Tag.event(context, e.name, e.color),
          ),
      ],
    );
  }
}
