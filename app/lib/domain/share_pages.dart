/// 分享服事表's 範圍 and how the days in it are put on pictures (#320).
library;

import 'copy_days.dart';
import 'day.dart';
import 'models.dart';
import 'plan_weeks.dart';

/// What 圖片 and 文字 can share: 下次, 接下來 7 天, a month, three, six, or the
/// days picked (自訂).
enum RosterRange {
  next,
  week,
  month(1),
  threeMonths(3),
  sixMonths(6),
  picked;

  const RosterRange([this.months = 0]);

  /// How many months it runs from its first; 0 when it is not months.
  final int months;
}

/// The 範圍 [service] can be shared by, in order: 接下來 7 天 only for one
/// that meets more than once a week, else it is 下次.
List<RosterRange> rosterRanges(Service? service) => [
  for (final r in RosterRange.values)
    if (r != RosterRange.week || (service?.weekdays.length ?? 0) > 1) r,
];

/// [picked], or 下次 where [service] has no such 範圍: 接下來 7 天 kept from
/// one that meets more often. As [picked] until the service is read.
RosterRange rangeFor(Service? service, RosterRange picked) =>
    service == null || rosterRanges(service).contains(picked) ? picked : RosterRange.next;

/// The 範圍 to open on, [last] being the one shared last on this phone and
/// [first] the one for the first time. Opened from another month ([month])
/// than this one and the [next] meeting's, 下次 and 接下來 7 天 give that
/// month instead.
RosterRange openingRange(
  RosterRange? last, {
  required RosterRange first,
  required Day month,
  required Day today,
  Day? next,
}) {
  final range = last ?? first;
  final soon = range == RosterRange.next || range == RosterRange.week;
  final elsewhere = month != today.firstOfMonth && month != next?.firstOfMonth;
  return soon && elsewhere ? RosterRange.month : range;
}

/// Those of [days] (copyDays, from [today] on) in [range]: its months from
/// [month] (its first day), or the days [picked].
List<Roster> daysInRange(
  RosterRange range,
  List<Roster> days, {
  required Day today,
  required Day month,
  Set<Day> picked = const {},
}) => switch (range) {
  RosterRange.next => [?nextCopyDay(days)],
  RosterRange.week => _between(days, today, today.addDays(7)),
  RosterRange.picked => [
    for (final d in days)
      if (picked.contains(d.day)) d,
  ],
  _ => _between(days, month, addMonths(month, range.months)),
};

List<Roster> _between(List<Roster> days, Day from, Day before) => [
  for (final d in days)
    if (!d.day.isBefore(from) && d.day.isBefore(before)) d,
];

/// How a picture sets its days out.
enum PictureLayout {
  /// One day: a duty a line.
  list,

  /// Few days: a duty a row, a day a column.
  dayColumns,

  /// Many: a day a row, a duty a column, as a church prints a season's.
  dayRows,
}

/// A month alone is [PictureLayout.dayColumns] however many days it has,
/// three or six [PictureLayout.dayRows]; the rest go by their [days].
PictureLayout pictureLayout(RosterRange range, int days) => switch (range) {
  RosterRange.month => PictureLayout.dayColumns,
  RosterRange.threeMonths || RosterRange.sixMonths => PictureLayout.dayRows,
  _ => switch (days) {
    <= 1 => PictureLayout.list,
    <= 5 => PictureLayout.dayColumns,
    _ => PictureLayout.dayRows,
  },
};

/// One picture's days, and the months it is of, the first day of each.
typedef SharePage = ({List<Day> months, List<Roster> days});

/// The most months and days a picture of [PictureLayout.dayRows] takes, and
/// the most pictures shared at once.
const pageMonths = 3;
const pageDays = 30;
const maxPages = 2;

/// [days], in order, put on pictures a month at a time: a month goes whole
/// on the next picture when it would not fit on this one, and only one with
/// more than [pageDays] itself is cut, in even parts. [months]: the months
/// asked for, which a picture is of though none of their days is on it;
/// those of [days] when not given. A picture with no day is left out.
List<SharePage> sharePages(List<Roster> days, {List<Day>? months}) {
  final pages = <SharePage>[];
  SharePage open = (months: [], days: []);
  void close() {
    if (open.days.isNotEmpty) pages.add(open);
    open = (months: [], days: []);
  }

  for (final month in months ?? {for (final d in days) d.day.firstOfMonth}.toList()) {
    final own = [
      for (final d in days)
        if (d.day.firstOfMonth == month) d,
    ];
    if (open.months.length == pageMonths || open.days.length + own.length > pageDays) close();
    final parts = own.isEmpty ? 1 : (own.length / pageDays).ceil();
    for (var i = 0; i < parts; i++) {
      if (i > 0) close();
      open.months.add(month);
      open.days.addAll(own.sublist(_cut(own.length, i, parts), _cut(own.length, i + 1, parts)));
    }
  }
  close();
  return pages;
}

/// Where part [i] of [parts] of [length] starts, the first parts the longer.
int _cut(int length, int i, int parts) => (length * i / parts).ceil();

/// [names], those the same numbered before their ending: `a (1).png`,
/// `a (2).png`.
List<String> uniqueFileNames(List<String> names) => [
  for (final (i, name) in names.indexed)
    if (names.where((n) => n == name).length == 1)
      name
    else
      name.replaceFirst(RegExp(r'(?=\.[^.]*$)|$'), ' (${names.take(i + 1).where((n) => n == name).length})'),
];

/// The days of [service] a picture of the [months] months from [month] (its
/// first day) shows: every one it meets on, arranged yet or not, but of
/// those gone by before [today] only the ones [saved].
List<Roster> pictureDays({
  required Service service,
  required List<Roster> saved,
  required Day today,
  required Day month,
  required int months,
}) {
  final kept = {for (final r in saved) r.id};
  return [
    for (final m in planMonths(service: service, saved: saved, today: month, month: month, months: months))
      for (final r in m.days)
        // A day gone by that nobody arranged is no row of empty cells; a
        // day with no meeting is kept, to say so.
        if (!r.day.isBefore(today) || kept.contains(r.id)) r,
  ];
}
