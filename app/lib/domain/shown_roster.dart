/// 顯示的服事表: what one day's roster shows, wherever it is shown. The
/// duties in order with their people, each name's marks, the 每週主題 and
/// the 特別活動, or 沒有聚會 and why. Each screen draws it its own way;
/// what it draws is decided here.
library;

import 'package:flutter/foundation.dart' show listEquals;

import 'models.dart';

/// Where a day's roster is shown. Each shows only its own marks:
///
/// | | 小組 icon | mine | count | 這天不行 |
/// | --- | --- | --- | --- | --- |
/// | [card] | ✓ | ✓ | | |
/// | [arranging] | | | ✓ | ✓ |
/// | [table] | | ✓ | | |
/// | [gone] | | | | |
/// | [picture] | | | | |
/// | [text] | | | | |
enum RosterSurface {
  /// The 服事表 tab's card, a day's page and an event's (活動的服事表):
  /// a 小組 given a duty has its icon, my own name stands out.
  card(smallGroup: true, mine: true, ownOrder: true),

  /// 安排服事, a day from today on to arrange: after a name on two duties
  /// or more that day, how many; who cannot serve the day greyed (#91).
  arranging(atOnce: true, unavailable: true),

  /// 表格, a day from today on, only to look at: my own cells marked.
  table(mine: true),

  /// A day gone by in 安排服事 or 表格: the names alone, greyed by the
  /// table.
  gone(),

  /// 分享服事表's 圖片: the names alone, as a group chat reads them.
  picture(),

  /// 分享服事表's 文字 and 表格: the names alone, each day read by itself.
  text(ownOrder: true);

  const RosterSurface({
    this.smallGroup = false,
    this.mine = false,
    this.atOnce = false,
    this.unavailable = false,
    this.ownOrder = false,
  });

  final bool smallGroup;
  final bool mine;
  final bool atOnce;
  final bool unavailable;

  /// Duties in the day's own order ([Roster.dutyOrder]), not only the
  /// service's: where the day is looked at by itself, not in a table of days.
  final bool ownOrder;
}

/// One name on a shown duty, and its marks. A mark its [RosterSurface]
/// does not show is never set.
class ShownName {
  const ShownName(
    this.name, {
    this.smallGroup = false,
    this.mine = false,
    this.atOnce,
    this.unavailable = false,
  });

  final String name;

  /// A 小組 of the church given the duty (服事交給小組): its icon after the
  /// name. One since gone is just its name.
  final bool smallGroup;

  /// The one looking ([shownRoster]'s me) is on it.
  final bool mine;

  /// How many duties they are on that day, when two or more; by account
  /// only: no name without one, no 小組.
  final int? atOnce;

  /// They marked the day as one they cannot serve (#91).
  final bool unavailable;

  @override
  bool operator ==(Object other) =>
      other is ShownName &&
      other.name == name &&
      other.smallGroup == smallGroup &&
      other.mine == mine &&
      other.atOnce == atOnce &&
      other.unavailable == unavailable;

  @override
  int get hashCode => Object.hash(name, smallGroup, mine, atOnce, unavailable);

  @override
  String toString() => [
    name,
    if (smallGroup) '小組',
    if (mine) 'mine',
    if (atOnce case final n?) '×$n',
    if (unavailable) '這天不行',
  ].join(' ');
}

/// One duty of a shown day: its [duty] as saved, to act on, and who is on
/// it as shown.
class ShownDuty {
  const ShownDuty(this.duty, this.people);

  final Duty duty;
  final List<ShownName> people;

  String get role => duty.role;

  /// The one looking is on it.
  bool get mine => people.any((p) => p.mine);
}

/// What one day's roster shows ([shownRoster]).
class ShownRoster {
  const ShownRoster._(this.roster, this.duties, this.theme, this.tags);

  final Roster roster;

  /// Its duties in order, each with its people; none on a day with no
  /// meeting.
  final List<ShownDuty> duties;

  /// The 每週主題, the first line under the date; two (as an older day may
  /// have) on one line. Null for none.
  final String? theme;

  /// The 特別活動 with a colour, in their saved order.
  final List<EventTag> tags;

  /// 沒有聚會: [reason] says why, and no duty shows.
  bool get noService => roster.noService;

  /// Why there is no meeting, or null: none written, or a day that meets.
  String? get reason => roster.offReason;

  /// [role] on the day, or null: the day has no such duty, or no meeting.
  ShownDuty? duty(String role) {
    for (final d in duties) {
      if (d.role == role) return d;
    }
    return null;
  }
}

/// What [roster] shows [on] a surface.
///
/// A service's day has its duties in its 服事項目 order, [template]: a
/// saved day keeps the order it was saved in, a duty added later comes
/// last, so without it a reordered template would not reach it; duties the
/// service no longer has follow, as saved. An event's (活動的服事表), or one
/// with no [template] (the service not read yet), keeps its saved order.
///
/// A day with its own order ([Roster.dutyOrder], 2026-12-10) shows it where
/// [on] looks at one day ([RosterSurface.ownOrder]): the duties it lists
/// first, in its order (one no longer on the day is skipped); those it does
/// not list (added since) after them, in the service's order, the rest as
/// saved.
///
/// [smallGroups]: the church's 小組 by id, for the 小組 icon. [unavailable]:
/// everyone's 不能服事的日子 by uid. [me]: the uid of the one looking. Each
/// is read only where [on] shows its mark.
ShownRoster shownRoster(
  Roster roster, {
  required RosterSurface on,
  List<String>? template,
  Set<String> smallGroups = const {},
  Map<String, UnavailableDays> unavailable = const {},
  String? me,
}) {
  final words = themeOf(roster.events);
  final theme = words.isEmpty ? null : words;
  final tags = [
    for (final e in roster.events)
      if (!e.isTheme) e,
  ];
  if (roster.noService) return ShownRoster._(roster, const [], theme, tags);

  final atOnce = on.atOnce ? _dutiesAtOnce(roster) : const <String, int>{};
  final off = on.unavailable && unavailable.isNotEmpty
      ? unavailableOn(roster, unavailable)
      : const <String, UnavailableSpan>{};
  final ordered = roster.isEvent || template == null
      ? roster.duties
      : _inOrder(roster.duties, [
          if (on.ownOrder) ...roster.dutyOrder,
          ...template,
        ]);
  return ShownRoster._(
    roster,
    [
      for (final duty in ordered)
        ShownDuty(duty, [
          for (final name in duty.people)
            if (duty.uids[name] case final uid)
              ShownName(
                name,
                smallGroup: on.smallGroup && smallGroups.contains(duty.groupOf(name)),
                mine: on.mine && me != null && uid == me,
                atOnce: atOnce[uid],
                unavailable: off[uid] != null && !off[uid]!.allows(roster, duty.role),
              ),
        ]),
    ],
    theme,
    tags,
  );
}

/// Whether [roster] shows its duties differently from its service's
/// ([template], null while the service is not read): the day has its own
/// order (the one to 還原成聚會的順序).
bool hasOwnDutyOrder(Roster roster, List<String>? template) {
  if (roster.isEvent || template == null || roster.dutyOrder.isEmpty) return false;
  List<String> roles(Roster r) => [
    for (final d in shownRoster(r, on: RosterSurface.card, template: template).duties) d.role,
  ];
  return !listEquals(roles(roster), roles(roster.copyWith(dutyOrder: const [])));
}

/// [duties] in [template]'s order, the rest after them as they were.
List<Duty> _inOrder(List<Duty> duties, List<String> template) {
  int rank(Duty d) {
    final i = template.indexOf(d.role);
    return i < 0 ? template.length : i;
  }

  final indexed = duties.indexed.toList()
    ..sort((a, b) {
      final byTemplate = rank(a.$2).compareTo(rank(b.$2));
      return byTemplate != 0 ? byTemplate : a.$1.compareTo(b.$1);
    });
  return [for (final (_, d) in indexed) d];
}

/// Per uid, how many duties at [roster] they are on, those on two or more:
/// the picker's 同一場. By account only, a binding counted while its name
/// is still listed.
Map<String, int> _dutiesAtOnce(Roster roster) {
  final count = <String, int>{};
  for (final d in roster.duties) {
    for (final uid in {
      for (final e in d.uids.entries)
        if (d.people.contains(e.key) && e.value.isNotEmpty) e.value,
    }) {
      count[uid] = (count[uid] ?? 0) + 1;
    }
  }
  return {
    for (final MapEntry(key: uid, value: n) in count.entries)
      if (n > 1) uid: n,
  };
}
