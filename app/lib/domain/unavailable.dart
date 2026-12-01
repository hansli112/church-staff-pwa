/// 不能服事的日子 (#91): the days a member says they cannot serve. A day
/// is a whole day in every service; stretches of them carry an optional
/// note for whoever arranges.
library;

import 'day.dart';
import 'models.dart';

/// [from] to [to], both in, with what the member wrote about it; [by]
/// who marked it when someone else did (admins and 行政 for anyone, those
/// who arrange for one without an account), null when they did themself,
/// and [byName] their name then, for the owner's page.
/// Who wrote it is not what it is: two stretches are the same days with the
/// same note, whoever wrote them, and a change leaves who wrote it to the
/// backend (testdata/callables.json, saveUnavailable).
class UnavailableSpan {
  const UnavailableSpan(this.from, this.to, {this.note = '', this.by, this.byName = ''});

  final Day from;
  final Day to;
  final String note;
  final String? by;
  final String byName;

  bool covers(Day day) => !day.isBefore(from) && !to.isBefore(day);

  @override
  bool operator ==(Object other) =>
      other is UnavailableSpan && other.from == from && other.to == to && other.note == note;

  @override
  int get hashCode => Object.hash(from, to, note);

  @override
  String toString() => '$from–$to${note.isEmpty ? '' : ' $note'}${by == null ? '' : ' ($by)'}';
}

/// A member's 不能服事的日子: stretches in order, none touching another;
/// [updatedAt] when the backend last kept them (null: never, or not yet
/// known), which a change says it was made over. Not part of what they
/// are.
class UnavailableDays {
  const UnavailableDays([this.spans = const [], this.updatedAt]);

  final List<UnavailableSpan> spans;
  final DateTime? updatedAt;

  bool get isEmpty => spans.isEmpty;

  /// The stretch [day] is in, if any.
  UnavailableSpan? on(Day day) {
    for (final s in spans) {
      if (s.covers(day)) return s;
    }
    return null;
  }

  /// The first stretch with a day of [from] to [to] in it: an event's
  /// roster runs over several.
  UnavailableSpan? during(Day from, Day to) {
    for (final s in spans) {
      if (!s.to.isBefore(from) && !to.isBefore(s.from)) return s;
    }
    return null;
  }

  /// [from] to [to] added. Stretches it overlaps or touches become one with
  /// it: [note], or else the first of theirs that says something.
  UnavailableDays add(Day from, Day to, {String note = ''}) {
    if (to.isBefore(from)) (from, to) = (to, from);
    var (start, end, says) = (from, to, note.trim());
    final rest = <UnavailableSpan>[];
    for (final s in spans) {
      if (s.to.addDays(1).isBefore(start) || end.addDays(1).isBefore(s.from)) {
        rest.add(s);
        continue;
      }
      if (s.from.isBefore(start)) start = s.from;
      if (s.to.isAfter(end)) end = s.to;
      if (says.isEmpty) says = s.note;
    }
    return UnavailableDays(_sorted([...rest, UnavailableSpan(start, end, note: says)]));
  }

  /// [from] to [to] (or [from] alone) taken out, splitting a stretch in
  /// two where they are inside it.
  UnavailableDays without(Day from, [Day? to]) {
    var (a, b) = (from, to ?? from);
    if (b.isBefore(a)) (a, b) = (b, a);
    return UnavailableDays([
      for (final s in spans)
        if (s.to.isBefore(a) || b.isBefore(s.from))
          s
        else ...[
          if (s.from.isBefore(a)) UnavailableSpan(s.from, a.addDays(-1), note: s.note, by: s.by, byName: s.byName),
          if (s.to.isAfter(b)) UnavailableSpan(b.addDays(1), s.to, note: s.note, by: s.by, byName: s.byName),
        ],
    ]);
  }

  /// [span] taken out whole.
  UnavailableDays remove(UnavailableSpan span) => UnavailableDays([
    for (final s in spans)
      if (s != span) s,
  ]);

  /// [span] with [note] in place of its own.
  UnavailableDays noted(UnavailableSpan span, String note) => UnavailableDays([
    for (final s in spans) s == span ? UnavailableSpan(s.from, s.to, note: note.trim(), by: s.by, byName: s.byName) : s,
  ]);

  /// What still matters on [today]: stretches over before it are gone.
  UnavailableDays since(Day today) => UnavailableDays([
    for (final s in spans)
      if (!s.to.isBefore(today)) s,
  ], updatedAt);

  /// These and [other]'s as one person's, as the backend joins those of
  /// one without an account into the member who claims them
  /// (functions/src/unavailable.ts joinedSpans): in order, those that
  /// overlap or touch made one, with the first note that says something,
  /// by whoever wrote it when both were someone else's, else their own; at
  /// most [limit], the earliest.
  UnavailableDays joined(UnavailableDays other, {required int limit}) {
    final all = [...spans, ...other.spans]..sort((a, b) => a.from.compareTo(b.from));
    final out = <UnavailableSpan>[];
    for (final s in all) {
      final last = out.lastOrNull;
      if (last != null && !last.to.addDays(1).isBefore(s.from)) {
        out.last = UnavailableSpan(
          last.from,
          s.to.isAfter(last.to) ? s.to : last.to,
          note: last.note.isNotEmpty ? last.note : s.note,
          by: last.by != null && s.by != null ? last.by : null,
          byName: last.by != null && s.by != null ? last.byName : '',
        );
      } else {
        out.add(s);
      }
    }
    return UnavailableDays(out.take(limit).toList(), updatedAt);
  }

  static List<UnavailableSpan> _sorted(List<UnavailableSpan> spans) => spans..sort((a, b) => a.from.compareTo(b.from));

  @override
  bool operator ==(Object other) =>
      other is UnavailableDays &&
      other.spans.length == spans.length &&
      [for (var i = 0; i < spans.length; i++) other.spans[i] == spans[i]].every((same) => same);

  @override
  int get hashCode => Object.hashAll(spans);

  @override
  String toString() => 'UnavailableDays($spans)';
}

/// Whom 安排服事 picks from for [serviceType] (#91): everyone on the list
/// of a duty of it that [arranges] covers, who arranges too; the picker has
/// them first, the rest only by searching.
List<Member> pickableFor(Iterable<Member> members, String serviceType, Arranges arranges) => [
  for (final m in members)
    if (m.zones.any((z) => z.serviceType == serviceType && z.duties.any(arranges.has))) m,
];

/// Whom 通知同工填 tells (#91): [pickableFor] but [me].
List<Member> askedToFill(Iterable<Member> members, String serviceType, Arranges arranges, String me) => [
  for (final m in pickableFor(members, serviceType, arranges))
    if (m.uid != me) m,
];

/// Who of [everyone] cannot serve on [roster]'s days, by uid, with the
/// stretch that says so.
Map<String, UnavailableSpan> unavailableOn(Roster roster, Map<String, UnavailableDays> everyone) => {
  for (final MapEntry(key: uid, value: days) in everyone.entries) uid: ?days.during(roster.day, roster.lastDay),
};

/// Of [mine], every stretch with a day in [from] to [to] (the months asked,
/// whichever service's days they fall on: a day one cannot serve is theirs,
/// not a service's), cut to them, in order; [clash] when one of [days], a
/// service's as 安排服事 has them, is in it. A day with no meeting has
/// nobody to arrange: it clashes with nothing.
List<({Day from, Day to, String note, bool clash})> unavailableInMonths(
  UnavailableDays mine,
  Iterable<Roster> days, {
  required Day from,
  required Day to,
}) => [
  for (final s in mine.spans)
    if (!s.to.isBefore(from) && !to.isBefore(s.from))
      (
        from: s.from.isBefore(from) ? from : s.from,
        to: to.isBefore(s.to) ? to : s.to,
        note: s.note,
        clash: days.any((r) => !r.noService && !r.lastDay.isBefore(s.from) && !s.to.isBefore(r.day)),
      ),
];

/// 不能服事的日子 (#91) from 安排服事's ⋯: of [people] ([pickableFor]), who
/// has days they cannot serve from [today] on, with every stretch of them
/// however far ahead, cut to start [today], [clash] as
/// [unavailableInMonths] has it with [days]; of the rest, who has not sent
/// theirs through this month ([through], by uid), and who has, free. One
/// whose days from [today] on someone else marked, none of their own, has
/// not filled theirs in: 還沒填 still, those days with them. Those of
/// [noAccount] (沒有帳號的同工 [pickableFor] too) on their own, each with
/// their days the same way, if any: nobody asks them, so none has sent.
/// Each in its list's order.
({
  List<({Member member, List<({Day from, Day to, String note, bool clash})> off})> off,
  List<({Member member, List<({Day from, Day to, String note, bool clash})> off})> unsent,
  List<Member> free,
  List<({Member member, List<({Day from, Day to, String note, bool clash})> off})> noAccount,
})
unavailableOverview(
  Iterable<Member> people,
  Map<String, UnavailableDays> everyone,
  Map<String, Day> through,
  Iterable<Roster> days, {
  required Day today,
  Iterable<Member> noAccount = const [],
}) {
  List<({Day from, Day to, String note, bool clash})> offOf(Member m) => unavailableInMonths(
    everyone[m.uid] ?? const UnavailableDays(),
    days,
    from: today,
    to: Day(9999, 12, 31),
  );
  final off = <({Member member, List<({Day from, Day to, String note, bool clash})> off})>[];
  final unsent = <({Member member, List<({Day from, Day to, String note, bool clash})> off})>[];
  final free = <Member>[];
  for (final m in people) {
    final mine = offOf(m);
    final sent = filledThrough(through[m.uid], today.firstOfMonth);
    if (!sent && !_ownFrom(everyone[m.uid], today)) {
      unsent.add((member: m, off: mine));
    } else if (mine.isNotEmpty) {
      off.add((member: m, off: mine));
    } else {
      free.add(m);
    }
  }
  return (off: off, unsent: unsent, free: free, noAccount: [for (final m in noAccount) (member: m, off: offOf(m))]);
}

/// Of [people] ([pickableFor]), by uid, who has not filled in their
/// 不能服事的日子 for [month] (its first day): as [unavailableOverview]'s
/// 還沒填, no day of their own from [today] on, and not sent through
/// [month] itself. Days someone else marked for them (an admin's, 行政's)
/// are not theirs sent: they may have more.
Set<String> notFilledFor(
  Iterable<Member> people,
  Map<String, UnavailableDays> everyone,
  Map<String, Day> through, {
  required Day month,
  required Day today,
}) => {
  for (final m in people)
    if (!_ownFrom(everyone[m.uid], today) && !filledThrough(through[m.uid], month)) m.uid,
};

/// Whether [days] has a stretch from [today] on that its owner marked, not
/// someone else for them.
bool _ownFrom(UnavailableDays? days, Day today) => days?.since(today).spans.any((s) => s.by == null) ?? false;

/// Sent through [through] (送出 or 都可以服事, the first of the last month
/// sent) fills the months up to [to]: none of them after it
/// (testdata/church_rules.json, filledThrough).
bool filledThrough(Day? through, Day to) => through != null && !through.isBefore(to);

/// The months 通知同工填 and 再通知 (#91) ask, in [thisMonth], of one who
/// was last asked [before] (null: never) and sent through [sentThrough]
/// (null: never): stretched over [before] while that is not sent through
/// nor all gone by, from this month on; then from the month after
/// [sentThrough] when that is in it. Each month its first day
/// (testdata/church_rules.json, askedMonths). Only for one not
/// [filledThrough] [ask]'s last, so it is at least a month: for one who
/// is, `from` comes after `to`.
({Day from, Day to}) askedMonths(
  ({Day from, Day to}) ask, {
  ({Day from, Day to})? before,
  Day? sentThrough,
  required Day thisMonth,
}) {
  var (start, end) = (ask.from, ask.to);
  if (before != null && !before.to.isBefore(thisMonth) && !filledThrough(sentThrough, before.to)) {
    final earlier = before.from.isBefore(thisMonth) ? thisMonth : before.from;
    if (earlier.isBefore(start)) start = earlier;
    if (before.to.isAfter(end)) end = before.to;
  }
  if (sentThrough != null && !sentThrough.isBefore(start)) start = Day(sentThrough.year, sentThrough.month + 1, 1);
  return (from: start, to: end);
}

/// What 送出 or 都可以服事 (#91) records as sent through: the later of the
/// last month asked [askedTo] and any sent through before [sentThrough];
/// null for neither (testdata/church_rules.json, sentThroughOnSend).
Day? sentThroughOnSend(Day? askedTo, Day? sentThrough) =>
    sentThrough == null || (askedTo != null && askedTo.isAfter(sentThrough)) ? askedTo : sentThrough;

/// What 通知同工填 (#91) asked of me: the months [from] to [to] (each its
/// first day), asked at [at]; and the last month I sent mine through, if
/// ever.
class UnavailableAsked {
  const UnavailableAsked({required this.at, required this.from, required this.to, this.sentThrough});

  final DateTime at;
  final Day from;
  final Day to;
  final Day? sentThrough;

  /// Sent through the last month asked: answered.
  bool get sent => filledThrough(sentThrough, to);

  /// Its months not all gone by in [today]'s month.
  bool currentOn(Day today) => !to.isBefore(today.firstOfMonth);

  /// Still waiting on me on [today]: not sent, and [currentOn].
  bool waitingOn(Day today) => !sent && currentOn(today);

  @override
  bool operator ==(Object other) =>
      other is UnavailableAsked &&
      other.at == at &&
      other.from == from &&
      other.to == to &&
      other.sentThrough == sentThrough;

  @override
  int get hashCode => Object.hash(at, from, to, sentThrough);

  @override
  String toString() => 'UnavailableAsked($from–$to at $at, sent through $sentThrough)';
}

/// 誰填了 (#91) for some months: who has sent theirs through the last
/// ([filled]) and who not ([waiting]). Of those waiting, [partly] has the
/// last month sent of each who sent some of the months.
class UnavailableFill {
  const UnavailableFill({required this.waiting, required this.filled, this.partly = const {}});

  final List<Member> waiting;
  final List<Member> filled;
  final Map<String, Day> partly;
}

/// 誰填了 (#91) for the months [from] to [to], of [asked] (askedToFill), by
/// how far each sent theirs ([through], by uid): filled when sent through
/// [to], however long ago. Changing one's days is not sending them. Who
/// sent none of the months waits first, then who sent some; each in
/// [asked]'s order.
UnavailableFill whoFilled(Iterable<Member> asked, Map<String, Day> through, {required Day from, required Day to}) {
  final (none, some, filled) = (<Member>[], <Member>[], <Member>[]);
  for (final m in asked) {
    final sent = through[m.uid];
    if (filledThrough(sent, to)) {
      filled.add(m);
    } else if (sent != null && !sent.isBefore(from)) {
      some.add(m);
    } else {
      none.add(m);
    }
  }
  return UnavailableFill(
    waiting: [...none, ...some],
    filled: filled,
    partly: {for (final m in some) m.uid: through[m.uid]!},
  );
}

/// The weekdays (1 = Monday … 7 = Sunday) dimmed on [me]'s 不能服事的日子:
/// those none of the services they are one of the 同工 of meet on. None
/// for one in no service, who might serve any day.
Set<int> dimmedWeekdays(Member me, Iterable<Service> services) {
  final mine = me.zoneTypes.toSet();
  final served = {
    for (final s in services)
      if (mine.contains(s.id)) ...s.weekdays,
  };
  if (served.isEmpty) return const {};
  return {
    for (var w = DateTime.monday; w <= DateTime.sunday; w++)
      if (!served.contains(w)) w,
  };
}
