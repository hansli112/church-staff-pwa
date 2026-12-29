/// 分享成圖片 (2026-11-19), 分享服事表's 圖片: some days of a service's
/// roster as a picture to send to a group chat (roster_image.dart): the
/// next meeting's, a month's, three or six months', or the days picked
/// (#320). Six months go out as two pictures at once.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/design/components.dart';
import '../../core/design/swipe_pager.dart';
import '../../core/design/tokens.dart';
import '../../data/backend.dart';
import '../../domain/copy_days.dart';
import '../../domain/day.dart';
import '../../domain/models.dart';
import '../../domain/plan_weeks.dart';
import '../../domain/share_changes.dart';
import '../../domain/share_pages.dart';
import '../../domain/shown_roster.dart';
import '../../l10n/app_localizations.dart';
import '../../state/export.dart';
import '../../state/providers.dart';
import '../../state/session.dart';
import '../common/errors.dart';
import 'picture_viewer.dart';
import 'roster_image.dart';
import 'share_format.dart';
import 'share_range.dart';

/// A month's last shared picture; [read] false when it could not be read
/// (offline): then nothing is marked by it, and nothing kept over it.
typedef _LastShared = ({bool read, ShareSnapshot? snapshot});

/// One picture to share: its [name] is its title and dates, its file's too.
typedef _Picture = ({String name, String label, RosterImage image});

/// The pictures of a 範圍 from a month, and what sharing them keeps.
typedef _Pictures = ({
  Service? service,

  /// 下次's day, in the menu.
  Day? next,

  /// 自訂's days to pick from.
  List<Roster> toPick,
  List<Roster> days,
  List<String> duties,
  List<_Picture> pictures,

  /// Whether each month of [days] is still being read, and what was last
  /// shared of each that was.
  bool reading,
  Map<Day, _LastShared> lastShared,

  /// The days gone by of its months were read: it shows them whole.
  bool whole,

  /// The earliest day whose changes any picture marks; null when none.
  String? since,

  /// What to say in place of the pictures; null to show them.
  String? instead,
});

/// What is shown now, and the 範圍 it is of.
typedef _Shown = ({_Pictures pictures, RosterRange range});

/// What was saved in the months from the first day given, that many, before
/// today, which savedRostersProvider leaves out: months gone by, or this
/// one's first weeks, arranged.
final _pastProvider = FutureProvider.autoDispose.family<List<Roster>, (Day, int)>((ref, key) async {
  final (from, months) = key;
  final today = ref.watch(todayProvider);
  if (months == 0 || !from.isBefore(today)) return const [];
  final end = addMonths(from, months);
  return openChurch(ref).pastRosters(from: from, before: end.isBefore(today) ? end : today);
});

/// The picture of a service's month last shared: none for who does not
/// arrange the service (表格, for everyone), marking nothing.
final _lastSharedProvider = FutureProvider.autoDispose.family<_LastShared, (String, Day)>((ref, key) async {
  if (!ref.watch(arrangesProvider(key.$1)).any) return (read: true, snapshot: null);
  try {
    return (read: true, snapshot: await openChurch(ref).shareSnapshots.last(key.$1, key.$2));
  } catch (_) {
    return (read: false, snapshot: null);
  }
});

/// How many pixels a point of a picture of [size] is drawn with: three, as
/// a month's always was, but no more than twelve million altogether nor 8192
/// a side, which an old phone and a chat still take. A season of 14 duties
/// is about 1100 points a side, three pixels each.
double picturePixelRatio(Size size) => [
  3.0,
  8192 / size.longestSide,
  math.sqrt(12e6 / (size.width * size.height)),
].reduce(math.min);

/// The picture, or the two, as they will be shared, tapped to look at them
/// full screen, and 分享.
class RosterImagePane extends ConsumerStatefulWidget {
  const RosterImagePane({super.key, required this.serviceType, required this.dates, required this.everyDuty});

  final String serviceType;
  final ShareDates dates;
  final bool everyDuty;

  @override
  ConsumerState<RosterImagePane> createState() => _RosterImagePaneState();
}

class _RosterImagePaneState extends ConsumerState<RosterImagePane> {
  /// The one shared last on this phone; a month at first.
  late var _range = openingRangeOf(
    ref,
    ShareFormat.image,
    first: RosterRange.month,
    serviceType: widget.serviceType,
    month: widget.dates.from,
    everyDuty: widget.everyDuty,
  );

  /// The pictures shown, the first and the second.
  final _shown = [for (var i = 0; i < maxPages; i++) GlobalKey()];

  /// As last built: painted, if at all, in the same frame.
  late _Shown _now;

  /// 標出異動: on until turned off.
  bool _marking = true;

  /// The pictures as last painted, once drawn: for 分享, before its tap
  /// where [drawsBeforeTapProvider] says, and for the full screen; empty
  /// again as soon as one paints differently.
  final _drawn = <int, Uint8List>{};

  /// Counts the paints: a drawing overtaken by one is not kept.
  int _paints = 0;

  /// The drawing under way: one at a time, for the memory each takes.
  Future<void> _drawing = Future.value();

  void _painted() {
    _drawn.clear();
    final paint = ++_paints;
    if (!ref.read(drawsBeforeTapProvider)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      for (var i = 0; i < maxPages; i++) {
        if (!mounted || paint != _paints) return;
        if (_shown[i].currentContext == null) continue;
        try {
          await _png(i);
        } catch (_) {
          // Drawn again at the tap, which says what went wrong.
        }
      }
    });
  }

  /// Picture [i] of those shown, as a PNG: the one drawn already, if it was.
  Future<Uint8List?> _png(int i) {
    if (_drawn[i] case final png?) return SynchronousFuture(png);
    final drawn = _drawing.then((_) async => _drawn[i] ?? await _draw(i));
    _drawing = drawn.then((_) {}, onError: (Object _) {});
    return drawn;
  }

  Future<Uint8List?> _draw(int i) async {
    final boundary = _shown[i].currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final paint = _paints;
    // A month's as it always was, whatever its size.
    final ratio = _range == RosterRange.month ? 3.0 : picturePixelRatio(boundary.size);
    final image = await boundary.toImage(pixelRatio: ratio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final png = data?.buffer.asUint8List();
    if (png != null && paint == _paints) _drawn[i] = png;
    return png;
  }

  /// Waits for the next frame, and while what was last shared is being read
  /// for more of them, a second's at most; false once this is gone.
  Future<bool> _nextFrame() async {
    var frames = 0;
    do {
      await WidgetsBinding.instance.endOfFrame;
    } while (mounted && _now.pictures.reading && ++frames < 60);
    return mounted;
  }

  /// Shares the pictures shown, then keeps their days as last shared: the
  /// next marks what changes after them. Not kept, the next marks from the
  /// ones before; the pictures went out either way.
  Future<void> _share() async {
    final dates = widget.dates;
    if (dates.sharing) return;
    dates.sharing = true;
    try {
      // Someone else may change the roster while they are drawn, which takes
      // a second or two: drawn again then, so that every picture and what is
      // kept of them are the same. A few times: it does change once at most.
      _Shown? drawn;
      final pngs = <Uint8List>[];
      for (var tries = 0; drawn == null && tries < 5; tries++) {
        // Not the first time, which is still the tap's own (below).
        if (tries > 0 && !await _nextFrame()) return;
        final paint = _paints;
        pngs.clear();
        for (var i = 0; i < _now.pictures.pictures.length; i++) {
          // Drawn already, nothing is waited for between the tap and the
          // share sheet, which a phone's browser asks.
          final png = _drawn[i] ?? await _png(i);
          if (!mounted) return;
          if (png == null) break;
          pngs.add(png);
        }
        final now = _now;
        final count = now.pictures.pictures.length;
        if (paint == _paints && count > 0 && pngs.length == count && !now.pictures.reading) drawn = now;
      }
      if (drawn == null) throw StateError('the pictures were not drawn');
      final (:pictures, :range) = drawn;
      final names = uniqueFileNames([for (final p in pictures.pictures) '${_fileName(p.name)}.png']);
      final prefs = ref.read(prefsProvider);
      final saver = ref.read(fileSaverProvider);
      final telemetry = ref.read(telemetryProvider);
      final saved = pngs.length == 1
          ? await saver.save(names.single, pngs.single, 'image/png')
          : await saver.saveAll(
              [for (final (i, name) in names.indexed) (name, pngs[i])],
              'image/png',
              title: pictures.service!.name,
            );
      if (!saved) return;
      telemetry.logEvent('share', {'content_type': 'roster_image', 'method': sentBy('image/png')});
      await keepShareFormat(prefs, ShareFormat.image, range: range);
      if (!mounted) return;
      final church = ref.read(churchDataProvider);
      if (church == null || !ref.read(arrangesProvider(widget.serviceType)).any) return;
      unawaited(_keep(church.shareSnapshots, pictures, whole: range.months > 0 && pictures.whole));
    } catch (e) {
      if (mounted) showToast(context, errorText(L10n.of(context), e));
    } finally {
      if (mounted) dates.sharing = false;
    }
  }

  /// Keeps what [shown] shows, a month at a time; one whose last could not
  /// be read, and so marked nothing, is left as it is.
  Future<void> _keep(ShareSnapshotData snapshots, _Pictures shown, {required bool whole}) async {
    for (final MapEntry(key: month, value: before) in shown.lastShared.entries) {
      if (!before.read) continue;
      try {
        await snapshots.keep(
          SharedMonth.of(
            service: widget.serviceType,
            month: month,
            duties: shown.duties,
            days: [
              for (final d in shown.days)
                if (d.day.firstOfMonth == month) d,
            ],
          ),
          whole: whole,
        );
        if (mounted) ref.invalidate(_lastSharedProvider((widget.serviceType, month)));
      } catch (_) {
        // As the ones before stand.
      }
    }
  }

  /// The pictures of [range] from [month], and what sharing them keeps, read
  /// through [ref]: for the months shown, and those beside as they turn.
  _Pictures _picturesOf(WidgetRef ref, RosterRange range, Day month) {
    final l10n = L10n.of(context);
    final services = ref.watch(servicesProvider);
    final service = services.value?.byId(widget.serviceType);
    final read = ref.watch(savedRostersProvider);
    final upcoming = read.value;
    final past = ref.watch(_pastProvider((month, range.months)));
    final arranges = widget.everyDuty ? const Arranges.all() : ref.watch(arrangesProvider(widget.serviceType));
    final today = ref.watch(todayProvider);
    final ready = service != null && upcoming != null && !past.isLoading;
    final fromToday = service == null || upcoming == null
        ? const <Roster>[]
        : copyDaysFor(
            RosterRange.next,
            service: service,
            saved: upcoming,
            today: today,
            month: month,
            arranges: arranges,
          );
    final List<Roster> days;
    if (!ready) {
      days = const [];
    } else if (range.months == 0) {
      days = daysInRange(range, fromToday, today: today, month: month, picked: widget.dates.picked);
    } else {
      days = pictureDays(
        service: service,
        // Their past weeks too, once read; without them if they cannot be.
        saved: [...?past.value, ...upcoming],
        today: today,
        month: month,
        months: range.months,
      );
    }
    final duties = service == null ? const <String>[] : planDuties(service, days, arranges);
    final months = range.months == 0 ? null : [for (var i = 0; i < range.months; i++) addMonths(month, i)];
    final pages = range == RosterRange.month
        ? [
            if (days.isNotEmpty) (months: [month], days: days),
          ]
        : sharePages(days, months: months);
    final tooMany = pages.length > maxPages;

    final lastShared = <Day, _LastShared>{};
    var reading = false;
    for (final m in {for (final d in days) d.day.firstOfMonth}) {
      final last = ref.watch(_lastSharedProvider((widget.serviceType, m)));
      reading |= last.isLoading;
      if (last.value case final value?) lastShared[m] = value;
    }

    final pictures = <_Picture>[];
    DateTime? since;
    final layout = pictureLayout(range, days.length);
    String on(DateTime at) => DateFormat.MMMd().format(ref.watch(churchTimeZoneProvider).today(at).midnight);
    for (final (i, page) in (tooMany ? const <SharePage>[] : pages).indexed) {
      final changes = shareChanges(
        [for (final m in page.months) ?lastShared[m]?.snapshot],
        page.days,
        duties,
      );
      final marks = changes?.marks ?? false;
      if (marks && (since == null || changes!.since.isBefore(since))) since = changes!.since;
      final dates = range.months > 0
          ? monthsName(l10n, page.months.first, page.months.length)
          : datesName(l10n, page.days.first.day, page.days.last.day);
      final name = l10n.rosterImageTitle(service!.name, dates);
      final part = pages.length == 1 ? dates : l10n.rosterImagePart(dates, i + 1, pages.length);
      final aMonth = range == RosterRange.month;
      final marking = marks && _marking;
      pictures.add((
        name: name,
        label: l10n.rosterImageTitle(service.name, part),
        image: RosterImage(
          church: ref.watch(churchProvider).value?.name ?? '',
          title: service.name,
          subtitle: part,
          layout: layout,
          weekdays: !aMonth && service.weekdays.length > 1,
          days: page.days,
          duties: layout == PictureLayout.list
              ? _dutiesOf(page.days.single, service, duties, marking ? changes : null)
              : duties,
          changes: marking ? changes : null,
          note: switch (changes) {
            final c? when c.tooMany => l10n.rosterImageUpdated(on(c.since)),
            final c? when marking => l10n.rosterImageChanges(on(c.since), c.count),
            _ => null,
          },
        ),
      ));
    }

    // Nothing to show for want of reading, not for there being none.
    final failed =
        days.isEmpty &&
        (past.hasError || (upcoming == null && read.hasError) || (service == null && services.hasError));
    return (
      service: service,
      next: nextCopyDay(fromToday)?.day,
      toPick: fromToday,
      days: days,
      duties: duties,
      pictures: pictures,
      reading: reading,
      lastShared: lastShared,
      whole: !past.hasError,
      since: since == null ? null : on(since),
      instead: tooMany
          ? l10n.shareRosterTooMany
          : days.isNotEmpty
          ? null
          : failed
          ? l10n.loadFailed
          : !ready
          ? ''
          : switch (range) {
              RosterRange.month => l10n.copyTextNoneThisMonth,
              RosterRange.threeMonths || RosterRange.sixMonths => l10n.shareRosterNone,
              RosterRange.picked when fromToday.isNotEmpty => l10n.copyTextNothingPicked,
              _ => l10n.copyTextNone,
            },
    );
  }

  /// Of [duties], those one [day] has, in its own order, as 文字 has them;
  /// after them one taken off it that [changes] marks someone on.
  static List<String> _dutiesOf(Roster day, Service service, List<String> duties, ShareChanges? changes) {
    final own = [
      for (final d in shownRoster(day, on: RosterSurface.text, template: service.duties).duties)
        if (duties.contains(d.role)) d.role,
    ];
    return [
      ...own,
      for (final d in duties)
        if (!own.contains(d) && changes?.at(day, d) != null) d,
    ];
  }

  /// [name] without what a file's name cannot have, as a service's may.
  static String _fileName(String name) => name.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '_');

  void _look(_Pictures shown, int at) {
    showPictures(
      context,
      at: at,
      pictures: [
        for (final (i, p) in shown.pictures.indexed)
          (
            label: p.label,
            size: (_shown[i].currentContext?.findRenderObject() as RenderBox?)?.size ?? const Size(1, 1),
            png: () => _png(i),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final dates = widget.dates;
    final service = ref.watch(servicesProvider).value?.byId(widget.serviceType);
    final range = rangeFor(service, _range);
    final shown = _picturesOf(ref, range, dates.from);
    _now = (pictures: shown, range: range);
    final count = shown.pictures.length;
    Widget held(Widget child) => HeldWhileSharing(dates: dates, child: child);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        held(
          ShareRange<RosterRange>(
            value: range,
            options: rosterRanges(service),
            label: (r) => rangeName(l10n, r, next: shown.next),
            onChanged: (r) => setState(() => _range = r),
          ),
        ),
        if (range.months > 0)
          held(ShareMonths(from: dates.from, range: range, onChanged: (month) => dates.from = month)),
        // No taller than its days, and half the room at most.
        if (range == RosterRange.picked && shown.toPick.isNotEmpty)
          Flexible(
            child: held(ShareDayList(days: shown.toPick, today: ref.watch(todayProvider), dates: dates)),
          ),
        if (range.months == 0) const SizedBox(height: Space.m),
        Expanded(
          child: held(
            Container(
              color: c.background,
              child: range.months == 0
                  ? _preview(shown, showing: true)
                  // Swiped sideways, the next months' picture follows the
                  // finger in; ‹ › slide it too.
                  : SwipePager<Day>(
                      key: ValueKey(range),
                      page: dates.from,
                      step: (month, by) => addMonths(month, by * range.months),
                      onChanged: (month) => dates.from = month,
                      // Its own Consumer: the months beside, as they turn, read
                      // here.
                      builder: (context, month) => Consumer(
                        builder: (context, ref, _) =>
                            _preview(_picturesOf(ref, range, month), showing: month == dates.from),
                      ),
                    ),
            ),
          ),
        ),
        if (shown.since case final since?)
          held(
            SwitchRow(
              title: l10n.rosterImageMarkChanges(since),
              value: _marking,
              onChanged: (on) => setState(() => _marking = on),
            ),
          ),
        Padding(
          padding: const EdgeInsets.all(Space.m),
          child: PrimaryButton(
            label: count > 1 ? l10n.shareRosterShareCount(count) : l10n.share,
            busy: dates.sharing,
            // Not before the last ones are read: shared unmarked, what
            // changed since would never be marked.
            onPressed: count == 0 || shown.reading ? null : _share,
          ),
        ),
      ],
    );
  }

  /// [pictures] whole, side by side, made smaller to fit; shared at full
  /// size. Only those [showing] are drawn and tapped.
  Widget _preview(_Pictures pictures, {required bool showing}) => Padding(
    padding: const EdgeInsets.all(Space.m),
    child: Center(
      child: switch (pictures.instead) {
        final words? => BalancedText(
          words,
          style: AppText.body.copyWith(color: AppColors.of(context).secondaryLabel),
        ),
        null => FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, p) in pictures.pictures.indexed) ...[
                if (i > 0) const SizedBox(width: Space.xl),
                if (showing)
                  _Tapped(
                    label: pictures.pictures.length > 1 ? p.label : null,
                    onTap: () => _look(pictures, i),
                    child: _PaintedBoundary(key: _shown[i], onPaint: _painted, child: p.image),
                  )
                else
                  RepaintBoundary(child: p.image),
              ],
            ],
          ),
        ),
      },
    ),
  );
}

/// [child], a picture, tapped to look at it full screen. What it says is
/// still read out; the button is one more stop after it.
class _Tapped extends StatelessWidget {
  const _Tapped({required this.label, required this.onTap, required this.child});

  /// Which picture it is, where there are two.
  final String? label;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      child,
      Positioned.fill(
        child: Semantics(
          container: true,
          button: true,
          label: [?label, L10n.of(context).shareRosterFullScreen].join('\n'),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(onTap: onTap),
          ),
        ),
      ),
    ],
  );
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
