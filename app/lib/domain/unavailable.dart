/// 不能服事的日子 (#91): the days a member says they cannot serve. A day
/// is a whole day in every service; stretches of them carry an optional
/// note for whoever arranges.
library;

import 'package:flutter/foundation.dart' show listEquals;

import 'day.dart';
import 'models.dart';

/// [from] to [to], both in, with what the member wrote about it and the
/// duties they can still serve then ([can], 這天還可以做); [by]
/// who marked it when someone else did (admins and 行政 for anyone, those
/// who arrange for one without an account), null when they did themself,
/// and [byName] their name then, for the owner's page.
/// Who wrote it is not what it is: two stretches are the same days with the
/// same note and ticks, whoever wrote them, and a change leaves who wrote it to the
/// backend (testdata/callables.json, saveUnavailable).
class UnavailableSpan {
  const UnavailableSpan(this.from, this.to, {this.note = '', this.can = const [], this.by, this.byName = ''});

  final Day from;
  final Day to;
  final String note;

  /// The duties of 聚會 they can still serve on these days, each [canKey],
  /// sorted. Events' rosters do not look.
  final List<String> can;
  final String? by;
  final String byName;

  bool covers(Day day) => !day.isBefore(from) && !to.isBefore(day);

  /// A duty of a service as [can] keeps it (a service's ID has no `/`, as
  /// `leadDuties` has it).
  static String canKey(String service, String duty) => '$service/$duty';

  /// Whether [duty] on [roster] is one they can still serve.
  bool allows(Roster roster, String duty) => !roster.isEvent && can.contains(canKey(roster.type, duty));

  /// The duties of [service] in [can].
  List<String> dutiesOf(String service) => [
    for (final k in can)
      if (k.startsWith('$service/')) k.substring(service.length + 1),
  ];

  @override
  bool operator ==(Object other) =>
      other is UnavailableSpan &&
      other.from == from &&
      other.to == to &&
      other.note == note &&
      listEquals(other.can, can);

  @override
  int get hashCode => Object.hash(from, to, note, Object.hashAll(can));

  @override
  String toString() =>
      '$from–$to${note.isEmpty ? '' : ' $note'}${can.isEmpty ? '' : ' +${can.join(',')}'}${by == null ? '' : ' ($by)'}';
}

/// A member's 不能服事的日子: stretches in order, none overlapping, those
/// that touch ticking differently;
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

  /// [from] to [to] added. A stretch with duties ticked stays as it is;
  /// the days of [from] to [to] outside it become one with the stretches
  /// that tick none they overlap or touch: [note], or else the first of
  /// theirs that says something.
  UnavailableDays add(Day from, Day to, {String note = ''}) {
    if (to.isBefore(from)) (from, to) = (to, from);
    final ticked = [
      for (final s in spans)
        if (s.can.isNotEmpty) s,
    ];
    var plain = [
      for (final s in spans)
        if (s.can.isEmpty) s,
    ];
    var fresh = [(from, to)];
    for (final t in ticked) {
      fresh = [
        for (final (a, b) in fresh)
          if (t.to.isBefore(a) || b.isBefore(t.from))
            (a, b)
          else ...[
            if (a.isBefore(t.from)) (a, t.from.addDays(-1)),
            if (b.isAfter(t.to)) (t.to.addDays(1), b),
          ],
      ];
    }
    for (final (a, b) in fresh) {
      var (start, end, says) = (a, b, note.trim());
      final rest = <UnavailableSpan>[];
      for (final s in plain) {
        if (s.to.addDays(1).isBefore(start) || end.addDays(1).isBefore(s.from)) {
          rest.add(s);
          continue;
        }
        if (s.from.isBefore(start)) start = s.from;
        if (s.to.isAfter(end)) end = s.to;
        if (says.isEmpty) says = s.note;
      }
      plain = _sorted([...rest, UnavailableSpan(start, end, note: says)]);
    }
    return UnavailableDays(_sorted([...ticked, ...plain]));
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
          if (s.from.isBefore(a)) _cut(s, s.from, a.addDays(-1)),
          if (s.to.isAfter(b)) _cut(s, b.addDays(1), s.to),
        ],
    ]);
  }

  /// [span] taken out whole.
  UnavailableDays remove(UnavailableSpan span) => UnavailableDays([
    for (final s in spans)
      if (s != span) s,
  ]);

  /// [span] with [note] in place of its own, and [can] when given.
  UnavailableDays edited(UnavailableSpan span, {required String note, List<String>? can}) => UnavailableDays([
    for (final s in spans)
      s == span
          ? UnavailableSpan(
              s.from,
              s.to,
              note: note.trim(),
              can: [...(can ?? s.can)]..sort(),
              by: s.by,
              byName: s.byName,
            )
          : s,
  ]);

  static UnavailableSpan _cut(UnavailableSpan s, Day from, Day to) =>
      UnavailableSpan(from, to, note: s.note, can: s.can, by: s.by, byName: s.byName);

  /// These once duty [from] of [service] is named [to], as
  /// functions/src/unavailable.ts renamedCanSpans: ticked under the new
  /// name, a tick of [to] left from a duty taken away before gone; null
  /// when no stretch ticks either.
  UnavailableDays? withCanRenamed(String service, String from, String to) {
    final (was, now) = (UnavailableSpan.canKey(service, from), UnavailableSpan.canKey(service, to));
    if (!spans.any((s) => s.can.contains(was) || s.can.contains(now))) return null;
    return UnavailableDays([
      for (final s in spans)
        UnavailableSpan(
          s.from,
          s.to,
          note: s.note,
          can: [
            for (final k in s.can)
              if (k != now) k == was ? now : k,
          ]..sort(),
          by: s.by,
          byName: s.byName,
        ),
    ], updatedAt);
  }

  /// What still matters on [today]: stretches over before it are gone.
  UnavailableDays since(Day today) => UnavailableDays([
    for (final s in spans)
      if (!s.to.isBefore(today)) s,
  ], updatedAt);

  /// These and [other]'s as one person's, as the backend joins those of
  /// one without an account into the member who claims them
  /// (functions/src/unavailable.ts joinedSpans): a day ticks only what
  /// every stretch over it ticks, so a claim never ticks a day more.
  /// Stretches that overlap or touch and tick the same are one, with the
  /// first note that says something, by whoever wrote it when all were
  /// someone else's, else their own; at most [limit], the earliest.
  UnavailableDays joined(UnavailableDays other, {required int limit}) {
    final both = [...spans, ...other.spans];
    // By first day, those of one day as they were.
    final all = [
      for (final (_, s)
          in both.indexed.toList()..sort((a, b) {
            final byDay = a.$2.from.compareTo(b.$2.from);
            return byDay != 0 ? byDay : a.$1.compareTo(b.$1);
          }))
        s,
    ];
    // Where what covers a day may change.
    final edges = {
      for (final s in all) ...[s.from, s.to.addDays(1)],
    }.toList()..sort((a, b) => a.compareTo(b));
    final runs = <({Day from, Day to, List<String> can, Set<int> of})>[];
    for (var i = 0; i + 1 < edges.length; i++) {
      final (from, to) = (edges[i], edges[i + 1].addDays(-1));
      final of = {
        for (final (j, s) in all.indexed)
          if (s.covers(from)) j,
      };
      if (of.isEmpty) continue;
      var can = all[of.first].can;
      for (final j in of) {
        can = [
          for (final k in can)
            if (all[j].can.contains(k)) k,
        ];
      }
      final last = runs.lastOrNull;
      if (last != null && last.to.addDays(1) == from && listEquals(last.can, can)) {
        runs.last = (from: last.from, to: to, can: can, of: {...last.of, ...of});
      } else {
        runs.add((from: from, to: to, can: can, of: of));
      }
    }
    return UnavailableDays([
      for (final run in runs.take(limit))
        () {
          final of = [for (final j in run.of.toList()..sort()) all[j]];
          final theirs = of.every((s) => s.by != null);
          return UnavailableSpan(
            run.from,
            run.to,
            note: of.map((s) => s.note).firstWhere((n) => n.isNotEmpty, orElse: () => ''),
            can: run.can,
            by: theirs ? of.first.by : null,
            byName: theirs ? of.first.byName : '',
          );
        }(),
    ], updatedAt);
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

/// The duties [member] may tick as ones they can still serve on a day they
/// cannot (這天還可以做): those they are on the list of, in [services]'
/// order, each as [UnavailableSpan.canKey], named with its service when
/// they are in several. None for one on no list: nothing to tick.
List<({String key, String label})> unavailableCanOptions(Member? member, Iterable<Service> services) {
  final listed = [
    for (final s in services)
      for (final d in s.duties)
        if (member?.serves(s.id, d) ?? false) (service: s, duty: d),
  ];
  final several = {for (final l in listed) l.service.id}.length > 1;
  return [
    for (final l in listed)
      (key: UnavailableSpan.canKey(l.service.id, l.duty), label: several ? '${l.service.name} ${l.duty}' : l.duty),
  ];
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
/// theirs for this month ([through], what each sent, by uid), and who has, free. One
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
  Map<String, SentMonths> through,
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
    final sent = through[m.uid]?.has(today.firstOfMonth) ?? false;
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
/// 還沒填, no day of their own from [today] on, and not sent
/// [month]. Days someone else marked for them (an admin's, 行政's)
/// are not theirs sent: they may have more.
Set<String> notFilledFor(
  Iterable<Member> people,
  Map<String, UnavailableDays> everyone,
  Map<String, SentMonths> through, {
  required Day month,
  required Day today,
}) => {
  for (final m in people)
    if (!_ownFrom(everyone[m.uid], today) && !(through[m.uid]?.has(month) ?? false)) m.uid,
};

/// Whether [days] has a stretch from [today] on that its owner marked, not
/// someone else for them.
bool _ownFrom(UnavailableDays? days, Day today) => days?.since(today).spans.any((s) => s.by == null) ?? false;

/// The months a member has sent (送出 or 都可以服事, each month its first
/// day), as stretches in order, none touching another: a month between two
/// stretches was never asked, so it is not sent (testdata/church_rules.json,
/// sentCovers).
class SentMonths {
  const SentMonths([this.stretches = const []]);

  /// What a doc from before `sentMonths` meant by `sentThrough`: every month
  /// through it.
  SentMonths.through(Day through) : stretches = [(from: Day(2000, 1, 1), to: through)];

  final List<({Day from, Day to})> stretches;

  bool get isEmpty => stretches.isEmpty;

  /// The latest month sent.
  Day? get last => stretches.lastOrNull?.to;

  /// The stretch with [month] in it, if any.
  ({Day from, Day to})? at(Day month) {
    for (final s in stretches) {
      if (!s.from.isAfter(month) && !s.to.isBefore(month)) return s;
    }
    return null;
  }

  bool has(Day month) => at(month) != null;

  /// Every month [from] to [to] sent.
  bool covers(Day from, Day to) => switch (at(from)) {
    final s? => !s.to.isBefore(to),
    _ => false,
  };

  /// Some month [from] to [to] sent.
  bool overlaps(Day from, Day to) => stretches.any((s) => !s.to.isBefore(from) && !s.from.isAfter(to));

  /// These and the months [from] to [to], where they run on or overlap made
  /// one stretch (testdata/church_rules.json, sentOnSend).
  SentMonths add(Day from, Day to) => SentMonths.joined([...stretches, (from: from, to: to)]);

  /// [all] in order, those that overlap or run on made one.
  static SentMonths joined(Iterable<({Day from, Day to})> all) {
    final out = <({Day from, Day to})>[];
    for (final s in [...all]..sort((a, b) => a.from.compareTo(b.from))) {
      final last = out.lastOrNull;
      if (last != null && !s.from.isAfter(_after(last.to))) {
        out.last = (from: last.from, to: s.to.isAfter(last.to) ? s.to : last.to);
      } else {
        out.add(s);
      }
    }
    return SentMonths(out);
  }

  @override
  bool operator ==(Object other) =>
      other is SentMonths &&
      other.stretches.length == stretches.length &&
      [
        for (var i = 0; i < stretches.length; i++)
          other.stretches[i].from == stretches[i].from && other.stretches[i].to == stretches[i].to,
      ].every((same) => same);

  @override
  int get hashCode => Object.hashAll([for (final s in stretches) Object.hash(s.from, s.to)]);

  @override
  String toString() => 'SentMonths(${[for (final s in stretches) '${s.from}–${s.to}'].join(', ')})';
}

/// The month after [month] (its first day).
Day _after(Day month) => Day(month.year, month.month + 1, 1);

/// The month before [month] (its first day).
Day _before(Day month) => Day(month.year, month.month - 1, 1);

/// The months 通知同工填 and 再通知 (#91) ask, in [thisMonth], of one who
/// was last asked [before] (null: never) and has sent [sent]: stretched
/// over [before] while that is not all sent nor all gone by, from this
/// month on; then past the stretch sent that begins it, and before the one
/// that ends it. Each month its first day (testdata/church_rules.json,
/// askedMonths). Only for one who has not sent every month of [ask], so it
/// is at least a month: for one who has, `from` comes after `to`.
({Day from, Day to}) askedMonths(
  ({Day from, Day to}) ask, {
  ({Day from, Day to})? before,
  SentMonths sent = const SentMonths(),
  required Day thisMonth,
}) {
  var (start, end) = (ask.from, ask.to);
  if (before != null) {
    final earlier = before.from.isBefore(thisMonth) ? thisMonth : before.from;
    if (!before.to.isBefore(thisMonth) && !sent.covers(earlier, before.to)) {
      if (earlier.isBefore(start)) start = earlier;
      if (before.to.isAfter(end)) end = before.to;
    }
  }
  final (first, last) = (sent.at(start), sent.at(end));
  return (from: first == null ? start : _after(first.to), to: last == null ? end : _before(last.from));
}

/// What 送出 or 都可以服事 (#91) records as sent: [sent] before and the
/// months last asked [asked] (null: never), where they run on made one
/// (testdata/church_rules.json, sentOnSend).
SentMonths sentOnSend(({Day from, Day to})? asked, SentMonths sent) =>
    asked == null ? sent : sent.add(asked.from, asked.to);

/// What 通知同工填 (#91) asked of me: the months [from] to [to] (each its
/// first day), asked at [at]; and the months I have sent mine for.
class UnavailableAsked {
  const UnavailableAsked({
    required this.at,
    required this.from,
    required this.to,
    this.sentMonths = const SentMonths(),
  });

  final DateTime at;
  final Day from;
  final Day to;
  final SentMonths sentMonths;

  /// Sent every month asked: answered.
  bool get sent => sentMonths.covers(from, to);

  /// Its months not all gone by in [today]'s month.
  bool currentOn(Day today) => !to.isBefore(today.firstOfMonth);

  /// The months asked not sent and not gone by in [today]'s month, each its
  /// first day, in order: what 送出 is still to do, a month at a time (#128h).
  List<Day> unsentOn(Day today) => [
    for (var m = from; !m.isAfter(to); m = _after(m))
      if (!m.lastOfMonth.isBefore(today) && !sentMonths.has(m)) m,
  ];

  /// The months asked not gone by in [today]'s month, sent or not.
  List<Day> monthsOn(Day today) => [
    for (var m = from; !m.isAfter(to); m = _after(m))
      if (!m.lastOfMonth.isBefore(today)) m,
  ];

  /// Some of the months asked not gone by sent, and some not: home says
  /// how many are left rather than all that was asked.
  bool partlySentOn(Day today) {
    final left = unsentOn(today).length;
    return left > 0 && left < monthsOn(today).length;
  }

  /// Still waiting on me on [today]: some month asked not sent, not all
  /// gone by.
  bool waitingOn(Day today) => unsentOn(today).isNotEmpty;

  /// Whether [month] is one of the months asked.
  bool asks(Day month) => !month.isBefore(from) && !month.isAfter(to);

  @override
  bool operator ==(Object other) =>
      other is UnavailableAsked &&
      other.at == at &&
      other.from == from &&
      other.to == to &&
      other.sentMonths == sentMonths;

  @override
  int get hashCode => Object.hash(at, from, to, sentMonths);

  @override
  String toString() => 'UnavailableAsked($from–$to at $at, sent $sentMonths)';
}

/// 誰填了 (#91) for some months: who has sent theirs for every month
/// ([filled]) and who not ([waiting]). Of those waiting, [partly] has the
/// last month sent of each who sent the first of the months and not all.
class UnavailableFill {
  const UnavailableFill({required this.waiting, required this.filled, this.partly = const {}});

  final List<Member> waiting;
  final List<Member> filled;
  final Map<String, Day> partly;
}

/// 誰填了 (#91) for the months [from] to [to], of [asked] (askedToFill), by
/// what each sent ([sent], by uid): filled when every month is sent, however
/// long ago. Changing one's days is not sending them. Who sent none of the
/// months waits first, then who sent some; each in [asked]'s order. Of
/// those who sent some, [UnavailableFill.partly] has the last month of the
/// stretch sent from [from], of each who sent it.
UnavailableFill whoFilled(
  Iterable<Member> asked,
  Map<String, SentMonths> sent, {
  required Day from,
  required Day to,
}) {
  final (none, some, filled) = (<Member>[], <Member>[], <Member>[]);
  final partly = <String, Day>{};
  for (final m in asked) {
    final theirs = sent[m.uid];
    if (theirs != null && theirs.covers(from, to)) {
      filled.add(m);
    } else if (theirs != null && theirs.overlaps(from, to)) {
      some.add(m);
      if (theirs.at(from) case final s?) partly[m.uid] = s.to;
    } else {
      none.add(m);
    }
  }
  return UnavailableFill(waiting: [...none, ...some], filled: filled, partly: partly);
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
