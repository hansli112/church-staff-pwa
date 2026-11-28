/// 服事表異動, before the backend reads any document: where a roster write
/// came from and what waits for 通知同工 (#90). functions/src/rosterNews.ts
/// keeps the same; both run testdata/roster_changes.json.
library;

import 'package:flutter/foundation.dart';

import 'day.dart';
import 'models.dart';

/// Where a roster write came from, as the app writes it (`via`). The
/// backend tells people by it; it writes others of its own, which the app
/// may not (firestore.rules).
enum RosterVia {
  /// An edit of the day: told at once.
  app,

  /// 安排服事: the pushes wait for 通知同工.
  plan,

  /// A whole import, or its undo: only the webhook hears, once.
  import;

  /// Whether the pushes wait for 通知同工.
  bool get waitsForNotice => this == plan;
}

/// What waits for 通知同工 for one person on one day once a change puts
/// them from [before] to [after]: the duties they had before the first
/// change that waits, or null for nothing. [waiting] is what waited until
/// now. [told] when this change reaches them some other way (made outside
/// 安排服事, or by them): then it is taken as having always been so. Once
/// they have what they had before, nothing is left to tell.
List<String>? plannedAfter(
  List<String>? waiting, {
  required List<String> before,
  required List<String> after,
  required bool told,
}) {
  if (waiting == null) return told || setEquals(before.toSet(), after.toSet()) ? null : before;
  final roles = told
      ? [
          for (final r in waiting)
            if (after.contains(r) || !before.contains(r)) r,
          for (final r in after)
            if (!before.contains(r) && !waiting.contains(r)) r,
        ]
      : waiting;
  return setEquals(roles.toSet(), after.toSet()) ? null : roles;
}

/// One person's day changed in 安排服事 and not told yet
/// (`plannedPushes`): what they had on [rosterId] before.
typedef PlannedWait = ({String rosterId, String uid, List<String> roles});

/// Holds a duty as one of a 小組 (functions/src/rosters.ts groupDuty).
const _group = '\u001f';

/// Who holds what on [day], as functions/src/rosters.ts dutiesByUid: by
/// name, and as one of a 小組 a duty is given to ([groupMembers]: who is
/// in each), unless they hold it by name.
Map<String, Set<String>> holdersOn(Roster? day, Map<String, Set<String>> groupMembers) {
  final out = <String, Set<String>>{};
  if (day == null) return out;
  for (final d in day.duties) {
    for (final MapEntry(key: name, value: uid) in d.uids.entries) {
      if (uid.isNotEmpty && d.people.contains(name)) (out[uid] ??= {}).add(d.role);
    }
  }
  for (final d in day.duties) {
    for (final MapEntry(key: name, value: id) in d.groups.entries) {
      if (!d.people.contains(name)) continue;
      for (final uid in groupMembers[id] ?? const <String>{}) {
        if (!(out[uid]?.contains(d.role) ?? false)) (out[uid] ??= {}).add('${d.role}$_group$id');
      }
    }
  }
  return out;
}

/// 安排服事's 完成 (#90): whom 通知 would tell, as
/// functions/src/rosterChange.ts sendPlanned does, of the days changed
/// here ([before] → [after], by roster ID) and those already waiting
/// ([waiting]): each but [me] whose duties [arranges] has (by service)
/// differ, on a day not gone by ([today]), from what they had before the
/// first change not told. [saved] is every day as saved now. One of the
/// 同工 without an account ([noAccount]) only when already waiting.
Set<String> plannedToTell({
  Map<String, Roster?> before = const {},
  Map<String, Roster?> after = const {},
  required List<PlannedWait> waiting,
  required List<Roster> saved,
  required Map<String, Set<String>> groupMembers,
  required Arranges Function(String type) arranges,
  required Set<String> noAccount,
  required String me,
  required Day today,
}) {
  final now = {for (final r in saved) r.id: r, ...after};
  final waits = {for (final w in waiting) (w.rosterId, w.uid): w.roles};
  final out = <String>{};
  for (final id in {...waiting.map((w) => w.rosterId), ...after.keys}) {
    final day = now[id] ?? before[id];
    if (day == null || day.isEvent || day.lastDay.isBefore(today)) continue;
    final mine = arranges(day.type);
    final to = holdersOn(now[id], groupMembers);
    // Not changed here: only what waits is news.
    final from = before.containsKey(id) ? holdersOn(before[id], groupMembers) : to;
    for (final uid in {
      ...to.keys,
      ...from.keys,
      for (final (r, uid) in waits.keys)
        if (r == id) uid,
    }) {
      if (uid == me || out.contains(uid)) continue;
      final waited = waits[(id, uid)];
      if (waited == null && noAccount.contains(uid)) continue;
      final had = waited?.toSet() ?? from[uid] ?? const <String>{};
      final has = to[uid] ?? const <String>{};
      final news = had.difference(has).union(has.difference(had));
      if (news.any((r) => mine.has(r.split(_group).first))) out.add(uid);
    }
  }
  return out;
}
