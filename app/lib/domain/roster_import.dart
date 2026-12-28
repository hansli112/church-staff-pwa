import 'package:characters/characters.dart';
import 'package:flutter/foundation.dart' show listEquals;

import 'day.dart';
import 'models.dart';
import 'roster_edit.dart' show withoutDuty;
import 'staff_order.dart';
import 'text.dart';

/// A deliberate decision for a sheet name. Without one, a member is linked
/// by itself when theirs is the only name it is, or else the only one it is
/// with the family name left off (see [NameMatcher], which also leaves out a
/// title after it); duplicate names, two or more such, and names only close
/// (see [similarMembers]) need confirmation. A guest never acquires a UID,
/// even if their name equals a member's name.
class ImportPersonChoice {
  const ImportPersonChoice.member(this.uid);
  const ImportPersonChoice.guest() : uid = null;

  final String? uid;
}

class ImportQualification {
  const ImportQualification({required this.member, required this.role});
  final Member member;
  final String role;
}

enum ImportIssueCode {
  rowObject,
  rowFields,
  date,
  duplicateDate,
  dutiesArray,
  dutyFields,
  role,
  peopleArray,
  duplicatePeople,
  eventsArray,
  eventObject,
  eventName,
  eventColor,
}

/// A language-neutral validation problem. Item positions are one-based
/// `index` arguments.
class ImportIssue {
  const ImportIssue(this.code, {this.args = const {}});
  final ImportIssueCode code;
  final Map<String, Object> args;
}

class ImportReport {
  ImportReport();

  /// Names that still need a confirmed member or an explicit guest choice.
  final unresolved = <String, List<Member>>{};

  /// Name on the sheet → suffix or near-name candidates, for names still
  /// to confirm.
  final notInList = <String, List<String>>{};

  /// Name on the sheet → the member put on the duty by itself though not
  /// written that way (the sheet says 美玉 or 李美玉牧師, the member is 李美玉).
  /// Open to change.
  final guessed = <String, Member>{};

  /// Name on the sheet → the member someone chose for it (or added as a 同工
  /// for it). Open to change.
  final chosen = <String, Member>{};

  /// Names someone arranged for this once only, no member behind them. Open
  /// to change.
  final guests = <String>{};

  /// Names two or more members could be.
  final ambiguous = <String>{};

  /// Of [ambiguous], names two or more members have.
  final sameName = <String>{};

  /// Name on the sheet → the members to offer first when asking who it is.
  final suggested = <String, List<Member>>{};

  /// Duties the service does not have.
  final unknownDuties = <String>{};

  /// For those of [unknownDuties] with duties of the service near them,
  /// which those are ([similarDuties]).
  var similar = const <String, List<String>>{};
  final missingQualifications = <ImportQualification>[];
  final unknownEvents = <EventTag>[];

  /// Days before today, skipped.
  final pastDays = <String>[];

  /// Rows that could not be read.
  final badRows = <int>[];

  /// One-based row number → actionable format errors. Any error blocks apply.
  final errors = <int, List<ImportIssue>>{};

  bool get isClean =>
      notInList.isEmpty && ambiguous.isEmpty && unknownDuties.isEmpty && pastDays.isEmpty && badRows.isEmpty;
}

enum ImportMode { merge, replace }

class ImportChange {
  const ImportChange({required this.before, required this.after});

  /// Null means there was no saved roster, only a template draft.
  final Roster? before;
  final Roster after;
}

enum ImportItemKind { duty, event }

/// One thing a day's import changes: a duty by its role, a 特別活動 by its
/// name. What the person can keep as it is instead of taking the photo's.
class ImportItem {
  const ImportItem(this.day, this.kind, this.name);
  final Day day;
  final ImportItemKind kind;
  final String name;

  @override
  bool operator ==(Object other) => other is ImportItem && other.day == day && other.kind == kind && other.name == name;

  @override
  int get hashCode => Object.hash(day, kind, name);
}

enum ImportDiffKind { add, change, remove }

/// One line of what importing changes in a day.
class ImportDiffRow {
  const ImportDiffRow(this.item, this.kind, {this.oldDuty, this.newDuty, this.oldEvent, this.newEvent});
  final ImportItem item;
  final ImportDiffKind kind;
  final Duty? oldDuty;
  final Duty? newDuty;
  final EventTag? oldEvent;
  final EventTag? newEvent;

  /// A duty that had people would lose them.
  bool get replaces =>
      item.kind == ImportItemKind.duty && kind != ImportDiffKind.add && (oldDuty?.people.isNotEmpty ?? false);
}

/// What differs between [before] (null: only a template draft, everything
/// is new) and [after], in the order the preview lists it: duties taken
/// off, duties added or changed, events taken off, events added or changed.
List<ImportDiffRow> importDiffRows(Roster? before, Roster after) {
  final day = after.day;
  final rows = <ImportDiffRow>[];
  for (final duty in before?.duties ?? const <Duty>[]) {
    if (!after.duties.any((d) => d.role == duty.role)) {
      rows.add(ImportDiffRow(ImportItem(day, ImportItemKind.duty, duty.role), ImportDiffKind.remove, oldDuty: duty));
    }
  }
  for (final duty in after.duties) {
    final old = before?.duties.where((d) => d.role == duty.role).firstOrNull;
    if (old == duty) continue;
    rows.add(
      ImportDiffRow(
        ImportItem(day, ImportItemKind.duty, duty.role),
        old == null ? ImportDiffKind.add : ImportDiffKind.change,
        oldDuty: old,
        newDuty: duty,
      ),
    );
  }
  for (final event in before?.events ?? const <EventTag>[]) {
    if (!after.events.any((e) => e.name == event.name)) {
      rows.add(
        ImportDiffRow(ImportItem(day, ImportItemKind.event, event.name), ImportDiffKind.remove, oldEvent: event),
      );
    }
  }
  for (final event in after.events) {
    final old = before?.events.where((e) => e.name == event.name).firstOrNull;
    if (old == event) continue;
    rows.add(
      ImportDiffRow(
        ImportItem(day, ImportItemKind.event, event.name),
        old == null ? ImportDiffKind.add : ImportDiffKind.change,
        oldEvent: old,
        newEvent: event,
      ),
    );
  }
  return rows;
}

/// A day of the sheet whose saved roster says there is no meeting, or that
/// it moved to another day (#93): not written unless the person says so.
class ImportOffDay {
  const ImportOffDay({required this.day, this.movedTo, required this.applied, this.read = const []});
  final Day day;

  /// The day the meeting moved to; null for 沒有聚會.
  final Day? movedTo;

  /// Whether the person chose to write it anyway.
  final bool applied;

  /// The duties and names the sheet has for the day.
  final List<({String role, List<String> names})> read;

  /// How many different names the sheet has for the day.
  int get nameCount => {for (final d in read) ...d.names}.length;
}

/// What a day's rows come to, for its one line in the preview: duties put
/// where nobody was or are new ([added]), other changes such as an event's
/// colour ([changed]), and duties that had people and would lose them
/// ([filled]), by their roles ([filledRoles], in the day's order). What is
/// in [keep] is left out.
class ImportDaySummary {
  const ImportDaySummary(this.added, this.changed, this.filled, [this.filledRoles = const [], this.dropped = 0]);
  final int added;
  final int changed;
  final int filled;
  final List<String> filledRoles;

  /// Duties with nobody on them taken off the day.
  final int dropped;
  bool get isEmpty => added + changed + filled + dropped == 0;
}

ImportDaySummary importDaySummary(Iterable<ImportDiffRow> rows, Set<ImportItem> keep) {
  var added = 0, changed = 0, filled = 0, dropped = 0;
  final filledRoles = <String>[];
  for (final row in rows) {
    if (keep.contains(row.item)) continue;
    if (row.replaces) {
      filled++;
      filledRoles.add(row.item.name);
    } else if (row.kind == ImportDiffKind.remove && row.item.kind == ImportItemKind.duty) {
      dropped++;
    } else if (row.kind == ImportDiffKind.add || row.item.kind == ImportItemKind.duty) {
      added++;
    } else {
      changed++;
    }
  }
  return ImportDaySummary(added, changed, filled, filledRoles, dropped);
}

class ImportPlan {
  ImportPlan(
    this.rosters,
    this.order,
    this.report, {
    this.changes = const {},
    this._proposed,
    this.offDays = const {},
    this.blanks = const {},
    this.notScheduled = const {},
  });

  /// 照片上空白的服事項目: by duty, the service's in its order and then those
  /// it lacks, the days to write whose sheet leaves it blank, ticked to be
  /// scheduled or not.
  final Map<String, List<Day>> blanks;

  /// Those of the blanks the day is written without.
  final Set<ImportItem> notScheduled;

  /// The sheet's days with no meeting or moved, in the sheet's order.
  final Map<Day, ImportOffDay> offDays;

  /// The days to write, already merged with what was saved.
  final List<Roster> rosters;

  /// Staff order learned from the sheet, merged into the existing one.
  final StaffOrder order;
  final ImportReport report;
  final Map<String, ImportChange> changes;

  final Map<String, ImportChange>? _proposed;

  /// Every day's change as the photos say, with nothing kept as it was:
  /// what the preview lists to tick. [changes] has only what is written,
  /// without the days whose every change was kept.
  Map<String, ImportChange> get proposed => _proposed ?? changes;

  bool get canApply => rosters.isNotEmpty && report.badRows.isEmpty && report.unresolved.isEmpty;
}

/// The members whose name ends with the sheet's [name]: the family name left
/// off (美玉 for 李美玉). The only ones a name is taken to be by itself.
List<Member> familyNameLeftOff(String name, Iterable<Member> members) {
  final n = name.trim();
  if (n.runes.length < 2) return const [];
  return [
    for (final m in members)
      if (m.name.trim().length > n.length && m.name.trim().endsWith(n)) m,
  ];
}

/// The members a sheet name could be when no member has exactly that name:
/// whose name ends with it (美玉 for 李美玉), else whose name has the same
/// ending but for one character (雅亭 for 黃雅婷). A name of one character is
/// not close to anyone. Only the first kind is put on a duty by itself; the
/// second is asked.
List<Member> similarMembers(String name, Iterable<Member> members) {
  final target = name.trim().runes.toList();
  if (target.length < 2) return const [];
  final all = [
    for (final m in members)
      if (m.name.trim().isNotEmpty) m,
  ];
  final ending = familyNameLeftOff(name, all);
  if (ending.isNotEmpty) return ending;
  return [
    for (final m in all)
      if (_oneOff(target, m.name.trim().runes.toList())) m,
  ];
}

bool _oneOff(List<int> target, List<int> full) {
  if (full.length < target.length) return false;
  final tail = full.sublist(full.length - target.length);
  var diff = 0;
  for (var i = 0; i < target.length; i++) {
    if (target[i] != tail[i] && ++diff > 1) return false;
  }
  return diff == 1;
}

/// Titles a sheet writes after a name (王小明牧師), Simplified ones found by
/// [searchKey]. Not 師母: 王小明師母 is 王小明's wife, not him.
const _titles = ['牧師', '傳道', '長老', '執事', '弟兄', '姊妹', '姐妹'];
final _titleKeys = {for (final t in _titles) searchKey(t)};

bool _endsWithTitle(String name) => _titleKeys.contains(searchKey('${name.characters.takeLast(2)}'));

/// [name] with the title after it written one way, no space before it:
/// 「王小明 牧师」 and 「王小明牧師」 are one name, and so are 姐妹 and 姊妹.
String _oneTitle(String name) {
  final n = name.trim();
  if (!_endsWithTitle(n)) return n;
  var title = searchKey('${n.characters.takeLast(2)}');
  if (title == searchKey('姐妹')) title = searchKey('姊妹');
  return '${'${n.characters.skipLast(2)}'.trim()}$title';
}

/// Who a sheet name matches: the members of that name ([same]), those it is
/// with the family name left off ([ending]), and [close] ones
/// ([similarMembers]). [untitled]: found without the title after the name.
typedef ImportNameMatch = ({List<Member> same, List<Member> ending, List<Member> close, bool untitled});

/// Matches sheet names to members.
class NameMatcher {
  NameMatcher(Iterable<Member> members) : _members = members.toList();

  final List<Member> _members;

  /// The members as their names are compared ([_oneTitle]).
  late final _compared = [for (final m in _members) Member(uid: m.uid, name: _oneTitle(m.name))];

  /// [raw] is looked up as written first; only when that is nobody's name,
  /// with or without the family name, is a title after it left out: never
  /// leaving less than two characters, or another title (長老執事, 主任牧師).
  /// A title alone (長老) names nobody: those it ends are only [close].
  ImportNameMatch match(String raw) {
    final written = _oneTitle(raw);
    List<Member> of(Iterable<Member> compared) {
      final uids = {for (final m in compared) m.uid};
      return [
        for (final m in _members)
          if (uids.contains(m.uid)) m,
      ];
    }

    List<Member> named(String name) => of(_compared.where((m) => m.name == name));
    final exact = _members.where((m) => m.name.trim() == raw.trim()).toList();
    var name = written;
    var same = exact.isNotEmpty ? exact : named(name);
    // 陳長老 is not who a bare 「長老」 is, only who it may be.
    var ending = _titleKeys.contains(searchKey(raw)) ? const <Member>[] : familyNameLeftOff(name, _compared);
    if (same.isEmpty && ending.isEmpty && _endsWithTitle(written)) {
      final bare = '${written.characters.skipLast(2)}';
      if (bare.characters.length >= 2 && !_endsWithTitle(bare) && bare != '主任') {
        name = bare;
        same = named(name);
        ending = familyNameLeftOff(name, _compared);
      }
    }
    final untitled = name != written;
    return (
      same: same,
      ending: of(ending),
      // Nobody is the name without its title: a member written with one may
      // still be close to it as written.
      close: of([
        ...similarMembers(name, _compared),
        if (untitled && same.isEmpty && ending.isEmpty) ...similarMembers(written, _compared),
      ]),
      untitled: untitled,
    );
  }
}

/// [rows] read from photos, with what reading them repeats merged: a day
/// on two rows (the same week on two photos), a duty twice in a day (one
/// split over two columns), a name twice on a duty. The first keeps its
/// place; a later one adds only what is new. Anything not in the
/// documented format is left as it is, for the preview to point out.
List<dynamic> mergeRepeats(List<dynamic> rows) {
  final out = <dynamic>[];
  final byDate = <String, Map<String, dynamic>>{};
  for (final row in rows) {
    final date = row is Map ? row['date'] : null;
    if (row is! Map || date is! String) {
      out.add(row);
      continue;
    }
    final into = byDate[date.trim()];
    if (into == null) {
      final first = <String, dynamic>{for (final e in row.entries) '${e.key}': e.value};
      if (first['duties'] is List) first['duties'] = _mergeDuties(const [], first['duties'] as List<dynamic>);
      byDate[date.trim()] = first;
      out.add(first);
      continue;
    }
    for (final e in row.entries) {
      final key = '${e.key}';
      if (key == 'duties' && into['duties'] is List && e.value is List) {
        into['duties'] = _mergeDuties(into['duties'] as List<dynamic>, e.value as List<dynamic>);
      } else if (key == 'events' && into['events'] is List && e.value is List) {
        final names = {
          for (final ev in into['events'] as List<dynamic>)
            if (ev is Map) ev['name'],
        };
        into['events'] = [
          ...into['events'] as List<dynamic>,
          for (final ev in e.value as List<dynamic>)
            if (ev is! Map || names.add(ev['name'])) ev,
        ];
      } else {
        into.putIfAbsent(key, () => e.value);
      }
    }
  }
  return out;
}

/// [more] duties added to [duties]: one already there by its role gets
/// only the names it lacks.
List<dynamic> _mergeDuties(List<dynamic> duties, List<dynamic> more) {
  final out = <dynamic>[];
  final byRole = <String, Map<String, dynamic>>{};
  for (final duty in [...duties, ...more]) {
    final key = _mergeableRole(duty);
    if (key == null) {
      out.add(duty);
      continue;
    }
    final {'role': String role, 'people': List<dynamic> people} = duty as Map;
    final into = byRole[key];
    if (into == null) {
      final first = {'role': role, 'people': <dynamic>[]};
      byRole[key] = first;
      out.add(first);
      _addNames(first['people']! as List<dynamic>, people);
    } else {
      _addNames(into['people'] as List<dynamic>, people);
    }
  }
  return out;
}

/// The answer for a duty of the sheet that is not to be imported (不匯入): no
/// duty of a service has no name.
const notImported = '';

/// The role [duty] is merged by, trimmed; null for one left on its own: not
/// only a role and a list of people.
String? _mergeableRole(Object? duty) {
  if (duty is! Map || duty.keys.any((k) => k != 'role' && k != 'people')) return null;
  final role = duty['role'], people = duty['people'];
  return role is String && people is List ? role.trim() : null;
}

void _addNames(List<dynamic> names, List<dynamic> more) {
  for (final name in more) {
    if (name is String && names.any((n) => n is String && n.trim() == name.trim())) continue;
    names.add(name);
  }
}

/// The one of [duties] that [role] is, written with other spaces, width or
/// case ([nameKey]); [role] as written when there is none, or two would be.
String dutyAsSet(String role, List<String> duties) {
  final written = role.trim();
  if (duties.contains(written)) return written;
  final key = nameKey(written);
  final same = [
    for (final d in duties)
      if (nameKey(d) == key) d,
  ];
  return same.length == 1 ? same.single : written;
}

/// [rows] with each duty named as the service's [duties] have it
/// ([dutyAsSet]); two spellings of one on a day become one.
List<dynamic> dutiesAsSet(List<dynamic> rows, List<String> duties) => [
  for (final row in rows)
    if (row case {'duties': final List<dynamic> list})
      () {
        var renamed = false;
        final named = [
          for (final duty in list)
            if (duty case {'role': final String role} when dutyAsSet(role, duties) != role.trim())
              () {
                renamed = true;
                return {...duty, 'role': dutyAsSet(role, duties)};
              }()
            else
              duty,
        ];
        return renamed ? {...row, 'duties': _mergeDuties(const [], named)} : row;
      }()
    else
      row,
];

/// Whether duties [a] and [b] are near enough to ask about: two characters
/// or more each, and at the same length all but one the same, or one the
/// head or tail of the other. The server compares the same way
/// (testdata/duty_names.json).
bool nearlyOneDuty(String a, String b) {
  final x = nameKey(a).characters.toList();
  final y = nameKey(b).characters.toList();
  if (x.length < 2 || y.length < 2) return false;
  if (x.length == y.length) {
    return [
          for (var i = 0; i < x.length; i++)
            if (x[i] != y[i]) i,
        ].length <=
        1;
  }
  final (short, long) = x.length < y.length ? (x, y) : (y, x);
  return listEquals(long.sublist(0, short.length), short) ||
      listEquals(long.sublist(long.length - short.length), short);
}

/// For each duty on [rows] the service's [duties] lack, those of them near
/// it, three at most, in the service's order; never one the rows have on
/// the same day as it.
Map<String, List<String>> similarDuties(ImportRows rows, List<String> duties) {
  final days = [
    for (final row in rows.items) {for (final d in row.read) d.role},
  ];
  return {
    for (final role in {for (final day in days) ...day})
      if (!duties.contains(role))
        if ([
              for (final d in duties)
                if (nearlyOneDuty(role, d) && !days.any((day) => day.contains(role) && day.contains(d))) d,
            ].take(3).toList()
            case final near when near.isNotEmpty)
          role: near,
  };
}

/// Builds the days to write from [rows] (the JSON array), for [service].
///
/// The only accepted format is an array of {date, duties, events?} rows:
/// date is YYYY-MM-DD; duties contain {role, people: [name]}; events contain
/// {name, color?: 0..5} (no color = weekly theme). Empty people is []; a word for nobody
/// yet is taken off as the rows are read ([normalizeImportRows]).
/// Invalid rows or unresolved identities block the entire apply; past dates
/// are explicitly reported and omitted.
///
/// Merge replaces mentioned duties/events by name and keeps unmentioned
/// arrangements. Explicit replacement keeps only the supplied duties/events,
/// and those someone is on that the sheet has blank.
/// Palette colors are always the explicit imported values, never inferred.
///
/// Each of [keep] stays as it is saved (merge: untouched; replace: put
/// back): it is read, matched and learned from no more. A day with changes
/// where all of them are kept is not written.
///
/// A blank cell takes nobody off a duty someone is on already.
///
/// With [dropBlank] (someone who arranges the whole day), a duty of the
/// service the sheet leaves blank on a day is not on that day, unless it is
/// one of [scheduled]: then it is there with nobody yet, as one reading 待定
/// is. A day blank throughout, and a duty blank
/// on every day, say nothing: they are written as any empty cell. Which those
/// are is judged by [read], the rows as they were first read, row for row
/// with [rows]: nothing edited since changes it. A blank cell never adds a
/// duty the service lacks to a day; one taken off a saved day stays off with
/// its column blank on every day too.
ImportPlan planImport({
  required ImportRows rows,
  required Service service,
  required List<Member> members,
  required Iterable<Roster> saved,
  required StaffOrder order,
  required Day today,
  Map<String, ImportPersonChoice> people = const {},
  ImportMode mode = ImportMode.merge,
  Set<ImportItem> keep = const {},
  Set<Day> applyOff = const {},
  Set<ImportItem> scheduled = const {},
  bool dropBlank = true,
  ImportRows? read,
}) {
  final report = ImportReport();
  final drops = dropBlank && mode == ImportMode.merge;
  final asRead = (read ?? rows).items;
  bool filled(ImportRowDuty d) => d.people?.isNotEmpty ?? false;
  final filledColumns = {
    for (final row in asRead)
      for (final d in row.duties ?? const <ImportRowDuty>[])
        if (filled(d)) d.role?.trim(),
  };
  final blankDays = <String, List<Day>>{};
  final notScheduled = <ImportItem>{};
  final offDays = <Day, ImportOffDay>{};
  final matcher = NameMatcher(members);
  final matches = <String, ImportNameMatch>{};
  final byDay = <Day, Roster>{
    for (final r in saved)
      if (r.type == service.id) r.day: r,
  };
  final imported = <Roster>[];
  final sheetRosters = <Roster>[];
  final seen = <Day>{};
  final unchanged = <Day>{};

  report.similar = similarDuties(rows, service.duties);

  for (final (i, row) in rows.items.indexed) {
    if (row.issues.isNotEmpty) {
      report.badRows.add(i + 1);
      report.errors[i + 1] = row.issues;
      continue;
    }
    final day = row.date;
    if (day == null || !seen.add(day)) {
      report.badRows.add(i + 1);
      report.errors[i + 1] = [ImportIssue(day == null ? ImportIssueCode.date : ImportIssueCode.duplicateDate)];
      continue;
    }
    if (day.isBefore(today)) {
      report.pastDays.add(day.key);
      continue;
    }
    // As a day the sheet says nothing about.
    if (row.emptied && (row.events?.isEmpty ?? true)) continue;
    final savedDay = byDay[day];
    if (savedDay != null && (savedDay.noService || savedDay.movedTo != null)) {
      final applied = applyOff.contains(day);
      offDays[day] = ImportOffDay(day: day, movedTo: savedDay.movedTo, applied: applied, read: row.read);
      if (!applied) continue;
    }
    var roster = mode == ImportMode.replace
        ? Roster(
            type: service.id,
            day: day,
            saved: byDay.containsKey(day),
            noService: byDay[day]?.noService ?? false,
            noServiceReason: byDay[day]?.noServiceReason ?? '',
            movedTo: byDay[day]?.movedTo,
            movedFrom: byDay[day]?.movedFrom,
          )
        : byDay[day] ??
              Roster(
                type: service.id,
                day: day,
                saved: false,
                duties: [for (final d in service.duties) Duty(role: d)],
              );
    final sheetDuties = <Duty>[];
    final duties = row.duties;
    final blank = <String>[];
    if (duties != null) {
      final says = asRead.elementAtOrNull(i)?.duties?.any(filled) ?? false;
      for (final d in duties) {
        final rawRole = d.role;
        if (rawRole == null) continue;
        final role = rawRole.trim();
        if (keep.contains(ImportItem(day, ImportItemKind.duty, role))) continue;
        final peopleOnDuty = d.names;
        if (!service.duties.contains(role)) report.unknownDuties.add(role);
        if (d.isBlank) {
          // A blank cell takes nobody off, whoever imports.
          final old = byDay[day]?.duties.where((old) => old.role == role && old.people.isNotEmpty).firstOrNull;
          if (old != null) {
            // Replacing starts without it.
            if (mode == ImportMode.replace) roster = roster.copyWith(duties: [...roster.duties, old]);
            continue;
          }
          // A blank cell does not add a duty the service lacks to a day
          // (只在這幾天加), nor put one back on a saved day it was taken off.
          final on = byDay[day]?.duties ?? const <Duty>[];
          final has = on.any((d) => d.role == role);
          final lacked = !service.duties.contains(role);
          final takenOff = on.isNotEmpty && !has;
          if (drops && (lacked ? !has : says && (takenOff || filledColumns.contains(role)))) blank.add(role);
        }
        final ids = <String, String>{};
        final names = <String>[];
        for (final p in peopleOnDuty) {
          final choice = people[p];
          final match = matches[p] ??= matcher.match(p);
          report.suggested[p] = [
            for (final m in members)
              if (match.same.contains(m) || match.close.contains(m)) m,
          ];
          if (choice != null && choice.uid == null) {
            names.add(p);
            report.guests.add(p);
          } else if (choice != null) {
            final member = members.where((m) => m.uid == choice.uid).firstOrNull;
            if (member == null) {
              report.unresolved[p] = const [];
              names.add(p);
            } else {
              names.add(member.name.trim());
              ids[member.name.trim()] = member.uid;
              report.chosen[p] = member;
            }
          } else {
            final (:same, :ending, :close, :untitled) = match;
            // The only member it could be: put on the duty.
            final only = same.length == 1
                ? same.single
                : same.isEmpty && ending.length == 1
                ? ending.single
                : null;
            if (only != null) {
              names.add(only.name.trim());
              ids[only.name.trim()] = only.uid;
              // Not written as theirs: open to change.
              if (same.isEmpty || untitled) report.guessed[p] = only;
              continue;
            }
            names.add(p.trim());
            if (same.length > 1) report.sameName.add(p);
            if (same.isNotEmpty || ending.length > 1) {
              report.ambiguous.add(p);
              report.unresolved[p] = [
                for (final m in members)
                  if (same.contains(m) || ending.contains(m)) m,
              ];
            } else {
              report.notInList[p] = [for (final m in close) m.name.trim()];
              report.unresolved[p] = close;
            }
          }
        }
        // Two names on the sheet confirmed as one person: on it once.
        final once = names.toSet().toList();
        names
          ..clear()
          ..addAll(once);
        for (final uid in ids.values) {
          final member = members.firstWhere((m) => m.uid == uid);
          if (!member.serves(service.id, role) &&
              !report.missingQualifications.any((q) => q.member.uid == uid && q.role == role)) {
            report.missingQualifications.add(ImportQualification(member: member, role: role));
          }
        }
        sheetDuties.add(Duty(role: role, people: names, uids: ids));
        // Only the names change: 沒有聚會 and 改到別天 (#93) stay as they are.
        roster = roster.copyWith(duties: _replace(roster.duties, role, names, ids));
      }
    }
    final events = row.events;
    if (events != null) {
      final incoming = [
        // No colour: the day's 每週主題, as exported.
        for (final e in events)
          if (e.name case final name? when !keep.contains(ImportItem(day, ImportItemKind.event, name.trim())))
            EventTag(name: name.trim(), color: e.color),
      ];
      for (final event in incoming) {
        if (!event.isTheme &&
            !service.events.any((e) => e.name == event.name) &&
            !report.unknownEvents.contains(event)) {
          report.unknownEvents.add(event);
        }
      }
      roster = roster.copyWith(
        events: themesFirst(
          mode == ImportMode.replace
              ? incoming
              : [
                  for (final e in roster.events) incoming.where((next) => next.name == e.name).firstOrNull ?? e,
                  for (final e in incoming)
                    if (!roster.events.any((old) => old.name == e.name)) e,
                ],
        ),
      );
    }
    final original = byDay[day];
    if (mode == ImportMode.replace && original != null) {
      // Replacing starts empty: what was kept is put back.
      for (final item in keep.where((i) => i.day == day)) {
        if (item.kind == ImportItemKind.duty) {
          final old = original.duties.where((d) => d.role == item.name).firstOrNull;
          if (old != null) {
            roster = roster.copyWith(
              duties: roster.duties.any((d) => d.role == old.role)
                  ? [for (final d in roster.duties) d.role == old.role ? old : d]
                  : [...roster.duties, old],
            );
          }
        } else {
          final old = original.events.where((e) => e.name == item.name).firstOrNull;
          if (old != null && !roster.events.any((e) => e.name == old.name)) {
            roster = roster.copyWith(events: themesFirst([...roster.events, old]));
          }
        }
      }
    }
    final full = roster;
    var dropped = [
      for (final role in blank)
        if (!scheduled.contains(ImportItem(day, ImportItemKind.duty, role))) role,
    ];
    // Never every duty of a day.
    if (roster.duties.every((d) => dropped.contains(d.role))) dropped = const [];
    for (final role in dropped) {
      roster = withoutDuty(roster, role);
    }
    if (keep.any((i) => i.day == day)) {
      final baseline =
          original ??
          (mode == ImportMode.replace
              ? Roster(type: service.id, day: day)
              : Roster(
                  type: service.id,
                  day: day,
                  duties: [for (final d in service.duties) Duty(role: d)],
                ));
      // A new day with nothing but its blanks taken off is as unticked.
      var written = original == null ? full : roster;
      // The baseline never had those the service lacks.
      for (final role in dropped) {
        if (!service.duties.contains(role)) written = withoutDuty(written, role);
      }
      if (importDiffRows(baseline, written).isEmpty) unchanged.add(day);
    }
    if (!unchanged.contains(day)) {
      for (final role in blank) {
        (blankDays[role] ??= []).add(day);
      }
    }
    notScheduled.addAll([for (final role in dropped) ImportItem(day, ImportItemKind.duty, role)]);
    imported.add(roster);
    sheetRosters.add(Roster(type: service.id, day: day, duties: sheetDuties));
  }

  // Only deliberately linked members teach an order, never an unresolved
  // sheet name or a guest who happens to share a member's name.
  final learned = StaffOrder.learnFrom([
    for (final r in sheetRosters)
      r.copyWith(
        duties: [
          for (final d in r.duties) d.copyWith(people: d.people.where(d.uids.containsKey).toList()),
        ],
      ),
  ]);
  final nextOrder = order.mergedWith(learned);
  final rosters = [
    for (final r in imported)
      if (!unchanged.contains(r.day)) nextOrder.applyTo(r),
  ];
  return ImportPlan(
    rosters,
    nextOrder,
    report,
    offDays: offDays,
    blanks: {
      // The service's in its order, then those it lacks.
      for (final role in {...service.duties, ...blankDays.keys})
        if (blankDays[role] case final days?) role: days..sort((a, b) => a.compareTo(b)),
    },
    notScheduled: notScheduled,
    changes: {
      for (final r in rosters) r.id: ImportChange(before: byDay[r.day], after: r),
    },
    proposed: keep.isEmpty
        ? null
        : planImport(
            rows: rows,
            service: service,
            members: members,
            saved: saved,
            order: order,
            today: today,
            people: people,
            mode: mode,
            applyOff: applyOff,
            scheduled: scheduled,
            dropBlank: dropBlank,
            read: read,
          ).changes,
  );
}

/// Rows with every event colour that is a whole-number double (what the web
/// build decodes `4` as) turned into an int, so it reads and re-encodes as
/// `4`, and the words for nobody yet ([isNobodyWord]) written one way: a
/// sheet's 「待定」 is not a name. Beside names it is left off; on its own it
/// stays as [undecidedWord], apart from a blank cell.
List<dynamic> normalizeImportRows(List<dynamic> rows) => [
  for (final row in rows)
    if (row is Map)
      {
        ...row,
        if (row['duties'] case final List<dynamic> duties) 'duties': [for (final d in duties) _withoutNobodyWords(d)],
        if (row['events'] case final List<dynamic> events)
          'events': [
            for (final e in events)
              if (e is Map &&
                  e['color'] is double &&
                  (e['color'] as double).isFinite &&
                  (e['color'] as double) == (e['color'] as double).roundToDouble())
                {...e, 'color': (e['color'] as double).toInt()}
              else
                e,
          ],
      }
    else
      row,
];

/// Anything not in the documented format is left as it is.
Object? _withoutNobodyWords(Object? duty) {
  if (duty case final Map<dynamic, dynamic> map) {
    if (map['people'] case final List<dynamic> people) {
      final others = [
        for (final p in people)
          if (p is! String || !isNobodyWord(p)) p,
      ];
      return {
        ...map,
        'people': others.isEmpty && people.isNotEmpty ? [undecidedWord] : others,
      };
    }
  }
  return duty;
}

/// A duty's one entry in the rows' JSON when the sheet says nobody yet: a
/// blank cell's is none.
const undecidedWord = '待定';

/// [rows] as the photo service gave them, with [undecided], the date and
/// duty of each cell that read 待定, marked so. Null from a backend that
/// does not say: which empty cell was blank is unknown, so each is 待定.
List<dynamic> withUndecided(List<dynamic> rows, List<dynamic>? undecided) {
  final said = undecided == null
      ? null
      : {
          for (final e in undecided)
            if (e case {'date': final String date, 'role': final String role}) (date.trim(), role.trim()),
        };
  return [
    for (final row in rows)
      if (row case {'duties': final List<dynamic> duties})
        {
          ...row,
          'duties': [
            for (final duty in duties)
              if (duty case {
                'role': final String role,
                'people': [],
              } when said == null || said.contains(('${row['date']}'.trim(), role.trim())))
                {
                  ...duty,
                  'people': [undecidedWord],
                }
              else
                duty,
          ],
        }
      else
        row,
  ];
}

List<ImportIssue> _rowErrors(Map<dynamic, dynamic> row) {
  final errors = <ImportIssue>[];
  if (row.keys.any((k) => !['date', 'duties', 'events'].contains(k))) {
    errors.add(const ImportIssue(ImportIssueCode.rowFields));
  }
  if (row['date'] is! String || Day.tryParse(row['date'] as String?) == null) {
    errors.add(const ImportIssue(ImportIssueCode.date));
  }
  final duties = row['duties'];
  if (duties is! List) {
    errors.add(const ImportIssue(ImportIssueCode.dutiesArray));
  } else {
    final seen = <String>{};
    for (final (i, duty) in duties.indexed) {
      final args = <String, Object>{'index': i + 1};
      if (duty is! Map || duty.keys.any((k) => !['role', 'people'].contains(k))) {
        errors.add(ImportIssue(ImportIssueCode.dutyFields, args: args));
        continue;
      }
      final role = duty['role'];
      if (role is! String || role.trim().isEmpty || !seen.add(role.trim())) {
        errors.add(ImportIssue(ImportIssueCode.role, args: args));
      }
      final people = duty['people'];
      if (people is! List || people.any((p) => p is! String || p.trim().isEmpty)) {
        errors.add(ImportIssue(ImportIssueCode.peopleArray, args: args));
      } else if (people.map((p) => (p as String).trim()).toSet().length != people.length) {
        errors.add(ImportIssue(ImportIssueCode.duplicatePeople, args: args));
      }
    }
  }
  final events = row['events'];
  if (row.containsKey('events')) {
    if (events is! List) {
      errors.add(const ImportIssue(ImportIssueCode.eventsArray));
    } else {
      final seen = <String>{};
      for (final (i, event) in events.indexed) {
        final args = <String, Object>{'index': i + 1};
        if (event is! Map || event.keys.any((k) => !['name', 'color'].contains(k))) {
          errors.add(ImportIssue(ImportIssueCode.eventObject, args: args));
          continue;
        }
        final name = event['name'];
        if (name is! String || name.trim().isEmpty || !seen.add(name.trim())) {
          errors.add(ImportIssue(ImportIssueCode.eventName, args: args));
        }
        final color = event['color'];
        // None is a 每週主題; one given is one of the ten.
        if (color != null &&
            (color is! num || color != color.roundToDouble() || color < 0 || color >= Ministry.colorCount)) {
          errors.add(ImportIssue(ImportIssueCode.eventColor, args: args));
        }
      }
    }
  }
  return errors;
}

List<Duty> _replace(List<Duty> duties, String role, List<String> names, Map<String, String> ids) {
  final duty = Duty(
    role: role,
    people: names,
    uids: {
      for (final n in names) n: ?ids[n],
    },
  );
  final exists = duties.any((d) => d.role == role);
  return exists ? [for (final d in duties) d.role == role ? duty : d] : [...duties, duty];
}

/// A duty of an imported row, as read: [role] and [people] only when it is
/// an object with them, whatever else it is kept in [raw] for the JSON.
class ImportRowDuty {
  ImportRowDuty._(this.raw)
    : role = raw is Map && raw['role'] is String ? raw['role'] as String : null,
      people = raw is Map && raw['people'] is List ? List<Object?>.of(raw['people'] as List) : null;

  final Object? raw;
  bool get isObject => raw is Map;

  /// As written, not trimmed.
  final String? role;

  /// As written: a name that is not a string is a mistake to fix.
  final List<Object?>? people;

  /// The names, trimmed, blank ones and a word for nobody yet left out.
  List<String> get names => [
    for (final p in people ?? const <Object?>[])
      if (p is String && p.trim().isNotEmpty && !isNobodyWord(p)) p.trim(),
  ];

  /// A blank cell: nobody, and nothing said of it.
  bool get isBlank => people?.isEmpty ?? false;
}

/// A 特別活動 of an imported row, as read.
class ImportRowEvent {
  ImportRowEvent._(this.raw)
    : name = raw is Map && raw['name'] is String ? raw['name'] as String : null,
      rawColor = raw is Map ? raw['color'] : null;

  final Object? raw;
  bool get isObject => raw is Map;

  /// As written, not trimmed.
  final String? name;

  /// The colour as written: null for a 每週主題, anything not a colour is a
  /// mistake to fix.
  final Object? rawColor;

  /// The colour when it is a number; null: a 每週主題.
  int? get color {
    final c = rawColor;
    return c is num && c.isFinite ? c.toInt() : null;
  }
}

/// One row of an import draft, read once: the date, the duties and events,
/// and what is wrong with it. A row that is not an object (JSON pasted
/// wrong) is kept for the person to fix.
class ImportRow {
  ImportRow._(this.json, {this.duties, this.events, this.issues = const [], this.emptied = false});

  factory ImportRow._parse(Object? json, {bool emptied = false}) {
    if (json is! Map) {
      return ImportRow._(json, issues: [const ImportIssue(ImportIssueCode.rowObject)]);
    }
    return ImportRow._(
      json,
      duties: json['duties'] is List ? [for (final d in json['duties'] as List) ImportRowDuty._(d)] : null,
      events: json['events'] is List ? [for (final e in json['events'] as List) ImportRowEvent._(e)] : null,
      issues: _rowErrors(json),
      emptied: emptied,
    );
  }

  /// Every duty it had was answered [notImported].
  final bool emptied;

  /// The row as JSON, with every key it came with.
  final Object? json;

  /// Null when the row has no duties list.
  final List<ImportRowDuty>? duties;

  /// Null when the row has no events list.
  final List<ImportRowEvent>? events;

  /// What is wrong with it, not counting a day another row has too.
  final List<ImportIssue> issues;

  bool get isObject => json is Map;

  /// The date as written.
  Object? get rawDate => json is Map ? (json as Map)['date'] : null;

  /// The day it is for; null when the date is missing or not YYYY-MM-DD.
  Day? get date => rawDate is String ? Day.tryParse(rawDate as String) : null;

  /// [date], read with the spaces around it left off: where it is picked.
  Day? get trimmedDate => rawDate is String ? Day.tryParse((rawDate as String).trim()) : null;

  /// Every name on its duties, trimmed.
  Set<String> get names => {
    for (final d in duties ?? const <ImportRowDuty>[]) ...d.names,
  };

  /// The duties and names it has, as written.
  List<({String role, List<String> names})> get read => [
    for (final d in duties ?? const <ImportRowDuty>[])
      if (d.role case final role?) (role: role.trim(), names: d.names),
  ];
}

/// An import draft's rows: read from JSON once, here, and written back to
/// JSON only to show it or to hand it on. Editing gives new rows, the old
/// ones stay as they were; a row that cannot be edited (no such row, not an
/// object) leaves the rows as they are.
class ImportRows {
  const ImportRows._(this.items);

  const ImportRows.empty() : items = const [];

  /// Reads [json], a list of decoded JSON values, as a copy: an event colour
  /// the web build decoded as a whole-number double is an int.
  factory ImportRows.parse(List<dynamic> json) => ImportRows._([
    for (final row in normalizeImportRows(json)) ImportRow._parse(_copy(row)),
  ]);

  final List<ImportRow> items;

  bool get isEmpty => items.isEmpty;

  /// Every name on the rows, trimmed.
  Set<String> get names => {for (final row in items) ...row.names};

  /// The rows in the documented JSON format, a copy.
  List<dynamic> toJson() => [for (final row in items) _copy(row.json)];

  /// Only the duties [leads] says yes to, and no 特別活動: what a 事工's
  /// 負責人 may import.
  ImportRows scopedTo(bool Function(String role) leads) => ImportRows._([
    for (final row in items)
      if (row.json case final Map<dynamic, dynamic> json)
        ImportRow._parse(
          _copy({
            for (final e in json.entries)
              if (e.key != 'events') e.key: e.value,
            if (json['duties'] is List)
              'duties': [
                for (final d in json['duties'] as List)
                  if (d is Map && d['role'] is String && leads(d['role'] as String)) d,
              ],
          }),
        )
      else
        row,
  ]);

  /// Row [index] is for [date].
  ImportRows withDate(int index, Day date) => _changed(index, (row) => row['date'] = date.toString());

  /// Duty [at] of row [index] (null: a new one, last) is [role] served by
  /// [people], each trimmed, blank ones left out.
  ImportRows withDuty(
    int index,
    int? at, {
    required String role,
    required List<String> people,
  }) => _changed(index, (row) {
    final duties = _list(row, 'duties');
    _put(duties, at, {'role': role.trim(), 'people': _trimmed(people)});
    row['duties'] = duties;
  });

  /// Duty [at] of row [index] taken off.
  ImportRows withoutDuty(int index, int at) => _changed(
    index,
    (row) => row['duties'] = _list(row, 'duties')..removeAt(at),
  );

  /// 特別活動 [at] of row [index] (null: a new one, last) is [name] in
  /// [color]; none, the day's 每週主題.
  ImportRows withEvent(
    int index,
    int? at, {
    required String name,
    required int? color,
  }) => _changed(index, (row) {
    final events = _list(row, 'events');
    _put(events, at, {'name': name.trim(), 'color': ?color});
    row['events'] = events;
  });

  /// 特別活動 [at] of row [index] taken off.
  ImportRows withoutEvent(int index, int at) => _changed(
    index,
    (row) => row['events'] = _list(row, 'events')..removeAt(at),
  );

  /// Duties answered as others ([answers]: the sheet's role to the one it
  /// is) named so on every row that has them, merged with one already on the
  /// day, and those answered [notImported] left out. These rows stay as they
  /// are: an answer can be taken back.
  ImportRows withDutiesAs(Map<String, String> answers) => ImportRows._([
    for (final row in items)
      if (row.json case final Map<dynamic, dynamic> json when _answered(row, answers))
        _answeredRow(json, answers)
      else
        row,
  ]);

  static ImportRow _answeredRow(Map<dynamic, dynamic> json, Map<String, String> answers) {
    final imported = [
      for (final duty in json['duties'] as List)
        if (!_leftOut(duty, answers)) duty,
    ];
    return ImportRow._parse(
      _copy({
        ...json,
        'duties': _mergeDuties(const [], [
          for (final duty in imported)
            if (duty case {'role': final String role} when answers[role.trim()] != null)
              {...duty, 'role': answers[role.trim()]}
            else
              duty,
        ]),
      }),
      emptied: imported.isEmpty,
    );
  }

  static bool _leftOut(Object? duty, Map<String, String> answers) =>
      duty is Map && duty['role'] is String && answers[(duty['role'] as String).trim()] == notImported;

  static bool _answered(ImportRow row, Map<String, String> answers) => row.read.any((d) => answers[d.role] != null);

  /// What each duty of row [index], as [withDutiesAs] shows it, is made of:
  /// the places of its own duties.
  List<List<int>> _sourcesOf(int index, Map<String, String> answers) {
    final row = items[index];
    final duties = row.json is Map ? (row.json as Map)['duties'] : null;
    if (duties is! List) return const [];
    if (!_answered(row, answers)) {
      return [
        for (var i = 0; i < duties.length; i++) [i],
      ];
    }
    final out = <List<int>>[];
    final byRole = <String, List<int>>{};
    for (final (i, duty) in duties.indexed) {
      if (_leftOut(duty, answers)) continue;
      final role = _mergeableRole(duty);
      if (role == null) {
        out.add([i]);
        continue;
      }
      final as = answers[role] ?? role;
      final into = byRole[as];
      if (into == null) {
        out.add(byRole[as] = [i]);
      } else {
        into.add(i);
      }
    }
    return out;
  }

  /// Duty [at] of row [index] as [answers] shows it (null: a new one, last)
  /// changed to [role] served by [people]. Only what it is made of changes:
  /// every other duty, and a role left as shown, stays as the sheet wrote
  /// it, so an answer can still be changed or taken back.
  ImportRows withShownDuty(
    int index,
    int? at, {
    required String role,
    required List<String> people,
    required Map<String, String> answers,
  }) {
    final sources = index < items.length && at != null ? _sourcesOf(index, answers).elementAtOrNull(at) : null;
    if (sources == null) return withDuty(index, null, role: role, people: people);
    final own = items[index].duties!;
    final written = [for (final i in sources) own[i].role?.trim()];
    final shown = withDutiesAs(answers).items[index].duties![at!].role?.trim();
    final same = role.trim() == shown;
    if (sources.length == 1) {
      return withDuty(index, sources.single, role: same ? written.single! : role, people: people);
    }
    // Another role: one duty now, no longer any of those.
    if (!same) {
      return _changed(index, (row) {
        final duties = _list(row, 'duties');
        duties[sources.first] = {'role': role.trim(), 'people': _trimmed(people)};
        for (final i in sources.skip(1).toList().reversed) {
          duties.removeAt(i);
        }
        row['duties'] = duties;
      });
    }
    // Each keeps the names still on it; new ones go to the one the sheet
    // already wrote that way, else the first.
    final left = _trimmed(people);
    final kept = <int, List<String>>{
      for (final i in sources)
        i: [
          for (final name in own[i].names)
            if (left.contains(name)) name,
        ],
    };
    final main = sources.firstWhere((i) => own[i].role?.trim() == shown, orElse: () => sources.first);
    final had = {for (final i in sources) ...own[i].names};
    kept[main]!.addAll(left.where((name) => !had.contains(name)));
    // One with nobody left goes, but not the last of them.
    final drop = [
      for (final i in sources)
        if (kept[i]!.isEmpty && (i != main || kept.values.any((names) => names.isNotEmpty))) i,
    ];
    return _changed(index, (row) {
      final duties = _list(row, 'duties');
      for (final i in sources) {
        duties[i] = {'role': own[i].role!.trim(), 'people': kept[i]};
      }
      for (final i in drop.reversed) {
        duties.removeAt(i);
      }
      row['duties'] = duties;
    });
  }

  /// Duty [at] of row [index] as [answers] shows it taken off, with all it
  /// is made of.
  ImportRows withoutShownDuty(int index, int at, Map<String, String> answers) {
    final sources = index < items.length ? _sourcesOf(index, answers).elementAtOrNull(at) : null;
    if (sources == null) return this;
    return _changed(index, (row) {
      final duties = _list(row, 'duties');
      for (final i in sources.reversed) {
        duties.removeAt(i);
      }
      row['duties'] = duties;
    });
  }

  /// Row [index] without its duties named [role].
  ImportRows withoutDutiesNamed(int index, String role) => _changed(
    index,
    (row) => row['duties'] = [
      for (final d in _list(row, 'duties'))
        if (d is! Map || d['role'] is! String || (d['role'] as String).trim() != role) d,
    ],
  );

  static List<String> _trimmed(List<String> people) => [
    for (final p in people)
      if (p.trim().isNotEmpty) p.trim(),
  ];

  /// [from] written as [to] wherever the rows have it, once on each duty.
  ImportRows renamed(String from, String to) => ImportRows._([
    for (final row in items)
      if (row.json case final Map<dynamic, dynamic> json when json['duties'] is List)
        ImportRow._parse(
          _copy({
            ...json,
            'duties': [
              for (final duty in json['duties'] as List)
                if (duty case {
                  'people': final List<dynamic> people,
                } when people.any((n) => n is String && n.trim() == from))
                  {
                    for (final e in duty.entries) e.key: e.value,
                    'people': {
                      for (final name in people) name is String && name.trim() == from ? to : name,
                    }.toList(),
                  }
                else
                  duty,
            ],
          }),
        )
      else
        row,
  ]);

  ImportRows _changed(
    int index,
    void Function(Map<String, dynamic> row) change,
  ) {
    if (index >= items.length || items[index].json is! Map) return this;
    final row = Map<String, dynamic>.from(items[index].json! as Map);
    change(row);
    return ImportRows._([
      for (final (i, old) in items.indexed) i == index ? ImportRow._parse(_copy(row)) : old,
    ]);
  }

  /// [key]'s list in [row], a copy, empty when it has none.
  static List<dynamic> _list(Map<String, dynamic> row, String key) =>
      row[key] is List ? List<dynamic>.of(row[key] as List<dynamic>) : <dynamic>[];

  /// Puts [item] at [at] of [list], or after the rest when null.
  static void _put(List<dynamic> list, int? at, Object item) =>
      at == null || at >= list.length ? list.add(item) : list[at] = item;
}

/// [v] as a deep copy, its map keys strings as JSON has them.
Object? _copy(Object? v) => switch (v) {
  Map() => {for (final e in v.entries) '${e.key}': _copy(e.value)},
  List() => [for (final x in v) _copy(x)],
  _ => v,
};
