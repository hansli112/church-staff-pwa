/// 分享成圖片 (2026-11-19), 分享服事表's 圖片: a month of a service's roster
/// as a picture to send to a group chat. One row a duty and one column a
/// day, so it is tall like a phone; only the names arranged, nothing of
/// who cannot serve. Shared again, it marks who changed since the month's
/// picture last went out (2026-11-28, domain/share_changes.dart).
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/design/components.dart';
import '../../core/design/swipe_pager.dart';
import '../../core/design/theme.dart';
import '../../core/design/tokens.dart';
import '../../domain/day.dart';
import '../../domain/models.dart';
import '../../domain/plan_weeks.dart';
import '../../domain/share_changes.dart';
import '../../domain/shown_roster.dart';
import '../../l10n/app_localizations.dart';
import '../../state/export.dart';
import '../../state/providers.dart';
import '../common/errors.dart';
import 'no_service.dart';
import 'share_format.dart';

/// A month's picture, and what sharing it keeps.
typedef _Picture = ({
  Service? service,
  List<Roster> days,
  List<String> duties,
  String title,
  String monthName,
  AsyncValue<ShareSnapshot?> lastShared,
  ShareChanges? changes,
  String since,
  bool empty,
  bool failed,
  Widget image,
});

/// What was saved in [month] (its first day) before today, which
/// savedRostersProvider leaves out: a month gone by, or this one's first
/// weeks, arranged.
final _pastInMonthProvider = FutureProvider.autoDispose.family<List<Roster>, Day>((ref, month) async {
  final today = ref.watch(todayProvider);
  if (!month.isBefore(today)) return const [];
  final end = addMonths(month, 1);
  return openChurch(ref).pastRosters(from: month, before: end.isBefore(today) ? end : today);
});

/// The picture of a service's month last shared; null when none was, it
/// cannot be read (offline), or I do not arrange the service (表格, for
/// everyone): then nothing is marked.
final _lastSharedProvider = FutureProvider.autoDispose.family<ShareSnapshot?, (String, Day)>((ref, key) async {
  if (!ref.watch(arrangesProvider(key.$1)).any) return null;
  try {
    return await openChurch(ref).shareSnapshots.last(key.$1, key.$2);
  } catch (_) {
    return null;
  }
});

/// The month's picture as it will be shared, [month] (its first day) at
/// first, the months around it a tap away, and 分享.
class RosterImagePane extends ConsumerStatefulWidget {
  const RosterImagePane({super.key, required this.serviceType, required this.month, required this.everyDuty});

  final String serviceType;
  final Day month;
  final bool everyDuty;

  @override
  ConsumerState<RosterImagePane> createState() => _RosterImagePaneState();
}

class _RosterImagePaneState extends ConsumerState<RosterImagePane> {
  late Day _month = widget.month;
  final _picture = GlobalKey();
  bool _sharing = false;

  /// 標出異動: on until turned off.
  bool _marking = true;

  /// The picture as last painted, drawn for [drawsBeforeTapProvider]; null
  /// until it is, and again as soon as it paints differently.
  Uint8List? _drawn;

  /// Counts the paints: a drawing overtaken by one is dropped.
  int _paints = 0;

  void _painted() {
    _drawn = null;
    final paint = ++_paints;
    if (!ref.read(drawsBeforeTapProvider)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || paint != _paints) return;
      try {
        final png = await _draw();
        if (paint == _paints) _drawn = png;
      } catch (_) {
        // Drawn again at the tap, which says what went wrong.
      }
    });
  }

  /// The month shown, as a PNG.
  Future<Uint8List?> _draw() async {
    final boundary = _picture.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final image = await boundary.toImage(pixelRatio: 3);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return png?.buffer.asUint8List();
  }

  /// Shares the picture as [name], then keeps [shown] as the month's last
  /// shared: the next marks what changes after it. Not kept, the next
  /// marks from the one before; the picture went out either way.
  Future<void> _share(String name, SharedMonth shown) async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      // Drawn already, nothing is waited for between the tap and save.
      final png = _drawn ?? await _draw();
      if (png == null || !mounted) return;
      final prefs = ref.read(prefsProvider);
      final saved = await ref.read(fileSaverProvider).save('$name.png', png, 'image/png');
      if (!saved) return;
      await keepShareFormat(prefs, ShareFormat.image);
      if (!mounted) return;
      final church = ref.read(churchDataProvider);
      if (church == null || !ref.read(arrangesProvider(shown.service)).any) return;
      unawaited(
        church.shareSnapshots.keep(shown).then((_) {
          if (mounted) ref.invalidate(_lastSharedProvider((shown.service, shown.month)));
        }, onError: (Object _) {}),
      );
    } catch (e) {
      if (mounted) showToast(context, errorText(L10n.of(context), e));
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  /// [month]'s picture, and what sharing it keeps, read through [ref]: for
  /// the month shown, and the one beside it as it turns.
  _Picture _pictureOf(WidgetRef ref, Day month) {
    final l10n = L10n.of(context);
    final services = ref.watch(servicesProvider);
    final service = services.value?.byId(widget.serviceType);
    final read = ref.watch(savedRostersProvider);
    final upcoming = read.value;
    final past = ref.watch(_pastInMonthProvider(month));
    // Its past weeks too, once read; without them if they cannot be.
    final saved = upcoming == null || past.isLoading ? null : [...?past.value, ...upcoming];
    final arranges = widget.everyDuty ? const Arranges.all() : ref.watch(arrangesProvider(widget.serviceType));
    final monthName = DateFormat.yMMMM().format(month.midnight);
    final today = ref.watch(todayProvider);
    final savedIds = {for (final r in saved ?? const <Roster>[]) r.id};
    final days = [
      if (service != null && saved != null)
        for (final r
            in planMonths(service: service, saved: saved, today: month, month: month, months: 1).firstOrNull?.days ??
                const <Roster>[])
          // A day gone by that nobody arranged is no row of empty cells; a
          // day with no meeting is kept, as 沒有聚會 down its column.
          if (!r.day.isBefore(today) || savedIds.contains(r.id)) r,
    ];
    final duties = service == null ? const <String>[] : planDuties(service, days, arranges);
    final title = l10n.rosterImageTitle(service?.name ?? '', monthName);
    final lastShared = ref.watch(_lastSharedProvider((widget.serviceType, month)));
    final last = lastShared.value;
    final changes = saved == null ? null : shareChanges(last, days, duties);
    final since = changes == null
        ? ''
        : DateFormat.MMMd().format(ref.watch(churchTimeZoneProvider).today(changes.since).midnight);
    final marking = _marking && (changes?.marks ?? false);
    final note = switch (changes) {
      final c? when c.tooMany => l10n.rosterImageUpdated(since),
      final c? when marking => l10n.rosterImageChanges(since, c.count),
      _ => null,
    };
    return (
      service: service,
      days: days,
      duties: duties,
      title: title,
      monthName: monthName,
      lastShared: lastShared,
      changes: changes,
      since: since,
      empty: service != null && saved != null && days.isEmpty,
      // No day to show for want of reading, not for there being none.
      failed:
          days.isEmpty &&
          (past.hasError || (upcoming == null && read.hasError) || (service == null && services.hasError)),
      image: RosterImage(
        church: ref.watch(churchProvider).value?.name ?? '',
        title: title,
        days: days,
        duties: duties,
        changes: marking ? changes : null,
        note: note,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final shown = _pictureOf(ref, _month);
    final service = shown.service;
    final last = shown.lastShared.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: Space.s),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              tooltip: l10n.calPrevMonth,
              icon: const Icon(Symbols.chevron_left_rounded),
              onPressed: () => setState(() => _month = addMonths(_month, -1)),
            ),
            SizedBox(
              width: 160,
              child: Text(shown.monthName, textAlign: TextAlign.center, style: AppText.headline),
            ),
            IconButton(
              tooltip: l10n.calNextMonth,
              icon: const Icon(Symbols.chevron_right_rounded),
              onPressed: () => setState(() => _month = addMonths(_month, 1)),
            ),
          ],
        ),
        Expanded(
          child: Container(
            color: c.background,
            // Swiped sideways, the next month's picture follows the
            // finger in; ‹ › slide it too.
            child: SwipePager<Day>(
              page: _month,
              step: addMonths,
              onChanged: (month) => setState(() => _month = month),
              // Its own Consumer: the month beside, as it turns, read here.
              builder: (context, month) => Consumer(
                builder: (context, ref, _) {
                  final picture = _pictureOf(ref, month);
                  return Padding(
                    padding: const EdgeInsets.all(Space.m),
                    child: Center(
                      child: picture.empty || picture.failed
                          ? BalancedText(
                              picture.failed ? l10n.loadFailed : l10n.copyTextNoneThisMonth,
                              style: AppText.body.copyWith(color: c.secondaryLabel),
                            )
                          // The whole picture, made smaller to fit; shared
                          // at full size.
                          : FittedBox(
                              fit: BoxFit.scaleDown,
                              child: month == _month
                                  ? _PaintedBoundary(key: _picture, onPaint: _painted, child: picture.image)
                                  : RepaintBoundary(child: picture.image),
                            ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        if (shown.changes?.marks ?? false)
          SwitchRow(
            title: l10n.rosterImageMarkChanges(shown.since),
            value: _marking,
            onChanged: (on) => setState(() => _marking = on),
          ),
        Padding(
          padding: const EdgeInsets.all(Space.m),
          child: PrimaryButton(
            label: l10n.share,
            busy: _sharing,
            // Not before the last one is read: shared unmarked, what
            // changed since would never be marked.
            onPressed: shown.days.isEmpty || service == null || shown.lastShared.isLoading
                ? null
                : () => _share(
                    shown.title,
                    SharedMonth.of(
                      service: service.id,
                      month: _month,
                      duties: shown.duties,
                      days: shown.days,
                    ).over(last?.month),
                  ),
          ),
        ),
      ],
    );
  }
}

/// A [RepaintBoundary] that says each time what is inside is painted anew:
/// a name changed, another month, a font come in late.
class _PaintedBoundary extends SingleChildRenderObjectWidget {
  const _PaintedBoundary({super.key, required this.onPaint, super.child});

  final VoidCallback onPaint;

  @override
  RenderRepaintBoundary createRenderObject(BuildContext context) => _RenderPaintedBoundary(onPaint);
}

class _RenderPaintedBoundary extends RenderRepaintBoundary {
  _RenderPaintedBoundary(this.onPaint);

  final VoidCallback onPaint;

  @override
  void paint(PaintingContext context, Offset offset) {
    onPaint();
    super.paint(context, offset);
  }
}

/// The picture: the church's name, the service and month, then the table.
/// Light whatever the phone's look, as a picture is seen in a chat.
class RosterImage extends StatelessWidget {
  const RosterImage({
    super.key,
    required this.church,
    required this.title,
    required this.days,
    required this.duties,
    this.changes,
    this.note,
  });

  final String church;
  final String title;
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
  Widget build(BuildContext context) {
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
                            for (final day in shown) cell(_DayLabel(day)),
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
    final c = AppColors.of(context);
    // The name where it would be unmarked, its mark showing round it.
    final start = Directionality.of(context) == ui.TextDirection.rtl ? Space.xs : -Space.xs;
    Widget marked(String name, {bool struck = false}) => Container(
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final name in people) changes.replaced.contains(name) ? marked(name) : Text(name),
        for (final name in changes.removed) marked(name, struck: true),
      ],
    );
  }
}

class _DayLabel extends StatelessWidget {
  const _DayLabel(this.day);

  final ShownRoster day;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(DateFormat.MMMd().format(day.roster.day.midnight), style: const TextStyle(fontWeight: FontWeight.w600)),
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
