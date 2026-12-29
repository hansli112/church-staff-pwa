/// One day's picture (#320): a duty a line, its names beside it, larger
/// than in a month's.
library;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../domain/shown_roster.dart';
import '../../l10n/app_localizations.dart';
import 'no_service.dart';
import 'picture_page.dart';
import 'roster_image.dart';

class DayPicture extends StatelessWidget {
  const DayPicture(this.picture, {super.key});

  /// Its one day, and the duties in the day's own order.
  final RosterImage picture;

  static const width = 360.0;

  /// The duty's room: six characters, which an iPhone's Chinese sets a
  /// little over 1em wide each (#326).
  static const _dutyWidth = 15.0 * 6 + 2;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: PicturePage(
      padding: Space.l,
      builder: (context, body) {
        final l10n = L10n.of(context);
        final c = AppColors.of(context);
        final day = shownRoster(picture.days.single, on: RosterSurface.picture);
        final date = day.roster.day.midnight;
        final line = Container(height: 0.5, color: c.separator);
        final why = offReasonOf(l10n, day) ?? '';
        Widget names(String duty) {
          final people = day.duty(duty)?.people ?? const <ShownName>[];
          final changes = picture.changes?.at(day.roster, duty);
          final removed = changes?.removed ?? const <String>[];
          final count = people.length + removed.length;
          if (count == 0) return Text(l10n.emptySlot, style: TextStyle(color: c.secondaryLabel));
          return Wrap(
            children: [
              // Each with the mark after it: a line breaks between names,
              // not in one that fits.
              for (var i = 0; i < count; i++)
                Text.rich(
                  TextSpan(
                    children: [
                      if (i >= people.length)
                        WidgetSpan(
                          alignment: PlaceholderAlignment.baseline,
                          baseline: TextBaseline.alphabetic,
                          child: MarkedName(removed[i - people.length], struck: true),
                        )
                      else if (changes?.replaced.contains(people[i].name) ?? false)
                        WidgetSpan(
                          alignment: PlaceholderAlignment.baseline,
                          baseline: TextBaseline.alphabetic,
                          child: MarkedName(people[i].name),
                        )
                      else
                        TextSpan(text: people[i].name),
                      if (i < count - 1) TextSpan(text: l10n.listSeparator),
                    ],
                  ),
                ),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (picture.church.isNotEmpty)
              Text(picture.church, style: AppText.subheadline.copyWith(color: c.secondaryLabel)),
            Text(picture.title, style: AppText.title2),
            Text(DateFormat.MMMEd().format(date), style: AppText.title3),
            if (day.theme case final theme?)
              Padding(
                padding: const EdgeInsets.only(top: Space.xs),
                child: Text(
                  l10n.copyTextLine(l10n.eventTheme, theme),
                  style: AppText.subheadline.copyWith(color: c.secondaryLabel),
                ),
              ),
            if (day.tags.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: Space.s),
                child: Wrap(
                  spacing: Space.s,
                  runSpacing: Space.xs,
                  children: [for (final e in day.tags) Tag.event(context, e.name, e.color)],
                ),
              ),
            const SizedBox(height: Space.m),
            line,
            if (day.noService)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.xl),
                child: Column(
                  children: [
                    Text(l10n.noService, style: AppText.title3, textAlign: TextAlign.center),
                    if (why.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: Space.xs),
                        child: Text(
                          why,
                          style: AppText.body.copyWith(color: c.secondaryLabel),
                          textAlign: TextAlign.center,
                        ),
                      ),
                  ],
                ),
              )
            else
              for (final duty in picture.duties) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: Space.s),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      SizedBox(
                        width: _dutyWidth,
                        child: Text(
                          duty,
                          style: AppText.subheadline.copyWith(color: c.secondaryLabel, fontWeight: FontWeight.w600),
                        ),
                      ),
                      const SizedBox(width: Space.m),
                      Expanded(
                        child: DefaultTextStyle.merge(
                          style: AppText.title3.copyWith(fontWeight: FontWeight.w400),
                          child: names(duty),
                        ),
                      ),
                    ],
                  ),
                ),
                line,
              ],
            if (picture.note case final note?)
              Padding(
                padding: const EdgeInsets.only(top: Space.m),
                child: Text(note, style: AppText.footnote.copyWith(color: c.secondaryLabel)),
              ),
          ],
        );
      },
    ),
  );
}
