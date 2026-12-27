/// 分享服事表's 表格 (#283): a service's days as rows and columns, a day a
/// row and a duty a column, to paste into a spreadsheet or save as CSV.
library;

import 'copy_days.dart';
import 'day.dart';
import 'export.dart';
import 'models.dart';
import 'plan_weeks.dart';
import 'shown_roster.dart';

/// The words of the table, in the language it is made in: the first
/// columns' names, what goes between people and tags, a day's weekday, and
/// what 沒有聚會 says.
typedef TableWords = ({
  String date,
  String weekday,
  String topic,
  String separator,
  String Function(Day day) weekdayOf,
  String Function(Roster day) offOf,
});

/// The most months 表格 takes, and what it opens at.
const tableMonthsMax = 6;
const tableMonthsUsual = 4;

/// [copyDays] up to the end of the [months]th month, today's the first.
List<Roster> tableDays({
  required Service service,
  required Iterable<Roster> saved,
  required Day today,
  required Arranges arranges,
  required int months,
}) {
  final end = addMonths(Day(today.year, today.month, 1), months);
  return [
    for (final d in copyDays(
      service: service,
      saved: saved,
      today: today,
      arranges: arranges,
      months: months,
    ))
      if (d.day.isBefore(end)) d,
  ];
}

/// The columns' names, then a row a day of [days]: its date, weekday,
/// 主題 and 特別活動 (after 沒有聚會 and why), then who is on each of [duties], blank
/// for nobody.
List<List<String>> rosterRows(List<Roster> days, List<String> duties, TableWords words) => [
  [words.date, words.weekday, words.topic, ...duties],
  for (final day in days) _row(shownRoster(day, on: RosterSurface.text), duties, words),
];

List<String> _row(ShownRoster shown, List<String> duties, TableWords words) {
  final d = shown.roster.day;
  return [
    '${d.year}/${d.month}/${d.day}',
    words.weekdayOf(d),
    [if (shown.noService) words.offOf(shown.roster), ?shown.theme, for (final t in shown.tags) t.name].join(
      words.separator,
    ),
    for (final duty in duties)
      [for (final p in shown.duty(duty)?.people ?? const <ShownName>[]) p.name].join(words.separator),
  ];
}

/// A cell a spreadsheet would run as a formula (CSV injection, as OWASP
/// lists its first characters) is kept as text by an apostrophe.
String _asText(String cell) => cell.startsWith(RegExp('[=+\\-@\t\r\n＝＋－＠]')) ? "'$cell" : cell;

/// [rows] as a CSV file, as 匯出資料 writes them.
String rosterCsv(List<List<String>> rows) => csvOf([
  for (final row in rows) [for (final cell in row) _asText(cell)],
]);

/// [rows] as the clipboard of a spreadsheet: a tab between cells and a
/// line a row, so none of either inside a cell.
String rosterTsv(List<List<String>> rows) {
  String cell(String v) {
    final flat = _asText(v).replaceAll(RegExp('[\t\r\n]+'), ' ');
    // A quote first would be read as quoting the cell.
    return flat.startsWith('"') ? '"${flat.replaceAll('"', '""')}"' : flat;
  }

  return [for (final row in rows) row.map(cell).join('\t')].join('\n');
}
