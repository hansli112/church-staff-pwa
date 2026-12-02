/// 安排服事's months (#90): which months the page has this time, which
/// one it shows, where ‹ › and a swipe go (back to a month gone by, read
/// first), how far the one duty's list reaches, and which days 和別週交換
/// offers. The page draws what it says and hands it what is tapped,
/// swiped or scrolled.
library;

import 'dart:math' as math;

import 'day.dart';
import 'models.dart';
import 'plan_weeks.dart';

/// How many months the one duty's list shows at first, and adds as its end
/// nears.
const planListMonthsAtATime = 3;

/// What is picked on 安排服事's months while the page is open: the month
/// ‹ › went to, one gone by being read, how many months the one duty's
/// list has. [view] lays it onto what is read.
class PlanWindow {
  /// The month picked with ‹ › (or the one duty's list starts at, gone by,
  /// with 顯示上個月); null for the one it opens at.
  Day? _picked;

  Day? _going;
  int _resets = 0;
  int _listMonths = planListMonthsAtATime;
  int _room = 0;
  bool _joined = false;

  /// The month gone by being read, named over the table till it is.
  Day? get going => _going;

  /// Counted up when a month gone by cannot be read: the months slide back
  /// to where they were.
  int get resets => _resets;

  /// The months of [service] as read now: [saved] (savedRostersProvider),
  /// and [past], the days gone by read from [readFrom] (a month's first
  /// day) on, [earlier] the month before it with a roster (null: none, or
  /// not known yet). Through next December, so all of next year can be
  /// arranged.
  PlanMonthsView view({
    required Service service,
    required Iterable<Roster> saved,
    required List<Roster> past,
    required Day readFrom,
    required Day? earlier,
    required Day today,
    required Arranges arranges,
  }) {
    final thisMonth = today.firstOfMonth;
    final most = monthsThroughNextYear(thisMonth, today: today);
    final read = _monthsThrough(readFrom, thisMonth) - 1;
    final all = planMonths(
      service: service,
      saved: [...past, ...saved],
      today: today,
      month: readFrom,
      months: read + most,
    );
    return PlanMonthsView._(
      service: service,
      arranges: arranges,
      today: today,
      all: all,
      // A list or a table by the duties to arrange from today on.
      duties: planDuties(service, [for (final m in all) ...m.days.where((d) => !d.day.isBefore(today))], arranges),
      earlier: earlier,
      picked: _picked,
      most: most,
    );
  }

  /// Another service picked: the month looked at stays (its table opens at
  /// it when it has days then); the one duty's list starts over.
  void switched() => _listMonths = planListMonthsAtATime;

  /// [month] shown, from its first day: one before [readFrom] is read first
  /// ([readEarlier]), [going] meanwhile. Not read, it stays where it was,
  /// the months sliding back ([resets]), and says false. [changed] after
  /// each change, to draw it.
  Future<bool> show(
    Day month, {
    required Day readFrom,
    required Future<void> Function(Day month) readEarlier,
    required void Function() changed,
  }) async {
    if (month.isBefore(readFrom)) {
      _going = month;
      changed();
      try {
        await readEarlier(month);
      } catch (_) {
        _going = null;
        _resets++;
        changed();
        return false;
      }
    }
    _going = null;
    _picked = month;
    changed();
    return true;
  }

  /// The one duty's months of [view], from [PlanMonthsView.listStart]: as
  /// many as [fills] says fill the screen, more as they join on ([join]).
  List<PlanMonth> list(PlanMonthsView view, {required bool Function(List<PlanMonth> months) fills}) {
    var months = view._listThrough(_listMonths);
    // Opening, enough months to fill the screen: fewer, and the first
    // layout joins more on, building the table again while the page still
    // slides in.
    while (_listMonths < view._most && !fills(months)) {
      _listMonths = math.min(view._most, _listMonths + planListMonthsAtATime);
      months = view._listThrough(_listMonths);
    }
    _room = math.max(0, view._most - _listMonths);
    _joined = false;
    return months;
  }

  /// Near the one duty's list's end: the next months join on, through next
  /// December, once till it is listed again. Says whether any did.
  bool join() {
    if (_room == 0 || _joined) return false;
    _joined = true;
    _listMonths += math.min(planListMonthsAtATime, _room);
    return true;
  }
}

/// 安排服事's months as [PlanWindow.view] read them, for one build.
class PlanMonthsView {
  PlanMonthsView._({
    required Service service,
    required Arranges arranges,
    required this.today,
    required this.all,
    required this.duties,
    required this.earlier,
    required Day? picked,
    required int most,
  }) : _service = service,
       _arranges = arranges,
       _picked = picked,
       _most = most,
       month = _shown(all, picked, today: today);

  final Service _service;
  final Arranges _arranges;
  final Day? _picked;
  final int _most;
  final Day today;

  /// Every month with a day, gone by ones read too.
  final List<PlanMonth> all;

  /// The duties I arrange from today on: one, a list of its days down the
  /// months; more, a table a month at a time.
  final List<String> duties;

  /// The month gone by before [all] with a roster, to be read; null when
  /// there is none, or not known yet.
  final Day? earlier;

  /// The table's month: the one picked while it has days, else the first
  /// with a day from today on (this month, or the next once this one has
  /// none left), else the last. Null with no month at all.
  final Day? month;

  bool get isTable => duties.length > 1;

  Day get _thisMonth => today.firstOfMonth;

  /// The months with days, in order.
  List<Day> get months => [for (final m in all) m.month];

  /// The month shown, for 分享成圖片 and 排了幾次 to open at: the table's,
  /// this month for the list.
  Day get shown => isTable ? month ?? _thisMonth : _thisMonth;

  /// [month]'s days.
  List<Roster> daysOf(Day month) => [
    for (final m in all)
      if (m.month == month) ...m.days,
  ];

  /// [month]'s own columns: a month gone by what it had ([planMonthDuties]).
  List<String> dutiesOf(Day month) => planMonthDuties(_service, daysOf(month), _arranges, today: today);

  /// The days 和別週交換 offers in the table: from today to two months
  /// after the one [shown].
  List<Roster> get swapDays {
    final reach = addMonths(shown, 3);
    return [
      for (final m in all)
        if (m.month.isBefore(reach)) ...m.days.where((d) => !d.day.isBefore(today)),
    ];
  }

  /// The month [by] on from [from] (‹ › or a swipe), passing over months
  /// with no day: back from the first, [earlier]; null past either end.
  Day? turn(Day from, int by) => by < 0 ? _back(months, from, earlier: earlier) : _step(months, from, by);

  /// Where the one duty's list starts: the month it opens at, or one gone
  /// by 顯示上個月 went back to; not one ahead another service's table was
  /// at.
  Day get listStart {
    final picked = _picked;
    final gone = picked != null && picked.isBefore(_thisMonth) ? picked : null;
    return _shown(all, gone, today: today) ?? _thisMonth;
  }

  /// 顯示上個月 over the one duty's list: the month before [listStart].
  Day? get listBack => _back(months, listStart, earlier: earlier);

  List<PlanMonth> _listThrough(int count) {
    final start = listStart;
    final end = addMonths(_thisMonth, count);
    return [
      for (final m in all)
        if (!m.month.isBefore(start) && m.month.isBefore(end)) m,
    ];
  }
}

/// How many months from [from] (a first day) through [to]'s.
int _monthsThrough(Day from, Day to) => (to.year - from.year) * 12 + to.month - from.month + 1;

/// The month shown of [months]: [picked] while it is one of them, else the
/// first with a day from [today] on, else the last.
Day? _shown(List<PlanMonth> months, Day? picked, {required Day today}) {
  if (picked != null && months.any((m) => m.month == picked)) return picked;
  final ahead = months.where((m) => m.days.any((d) => !d.day.isBefore(today))).firstOrNull;
  return (ahead ?? months.lastOrNull)?.month;
}

/// The month [step] on from [shown] among [months]; null past either end.
Day? _step(List<Day> months, Day shown, int step) {
  final from = months.indexOf(shown);
  final at = from + step;
  return from < 0 || at < 0 || at >= months.length ? null : months[at];
}

/// The month before [shown] of [months], or from the first, [earlier].
Day? _back(List<Day> months, Day shown, {required Day? earlier}) =>
    _step(months, shown, -1) ?? (months.firstOrNull == shown ? earlier : null);
