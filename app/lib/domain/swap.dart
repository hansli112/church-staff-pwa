/// 找人代 and 交換服事 a member asks for themselves (#92): one of their
/// duties on a day of a service, taken by someone on the duty's list who
/// says yes. functions/src/swaps.ts keeps the same rules; both run
/// testdata/swaps.json.
library;

import 'package:flutter/foundation.dart';

import 'day.dart';
import 'models.dart';
import 'stand_in.dart';

/// 請人代: whoever on the list says 我來 takes it. 交換: one person, on
/// another day, says 接受 and the two trade.
enum SwapKind { cover, swap }

/// Where a request is: waiting, taken (or traded), turned down (a swap's
/// one person said 不方便), taken back by who asked, or void: the day
/// went by or the roster changed under it.
enum SwapStatus { open, taken, declined, withdrawn, voided }

/// A request, as churches/{cid}/swapRequests/{id} keeps it.
@immutable
class SwapRequest {
  const SwapRequest({
    required this.id,
    required this.kind,
    required this.serviceId,
    required this.day,
    required this.duty,
    required this.from,
    required this.fromName,
    this.asked = const [],
    this.passed = const [],
    this.to,
    this.toName,
    this.toDay,
    this.status = SwapStatus.open,
    this.taker,
    this.takerName,
  });

  final String id;
  final SwapKind kind;
  final String serviceId;
  final Day day;
  final String duty;

  /// Who asked, and their name on the roster.
  final String from;
  final String fromName;

  /// 請人代: everyone asked, and those of them who said 不方便.
  final List<String> asked;
  final List<String> passed;

  /// 交換: the one asked, their name, and their day.
  final String? to;
  final String? toName;
  final Day? toDay;

  final SwapStatus status;

  /// Who took it once it is taken.
  final String? taker;
  final String? takerName;

  bool get isOpen => status == SwapStatus.open;

  String get rosterId => Roster.idFor(serviceId, day);
  String? get toRosterId => toDay == null ? null : Roster.idFor(serviceId, toDay!);

  /// 找一位同工代: a 請人代 of one person, [to], whose 不方便 ends it as
  /// 交換's does.
  bool get chosen => kind == SwapKind.cover && to != null;

  /// Whether [uid] may answer it while it is open.
  bool canAnswer(String uid) => kind == SwapKind.cover ? asked.contains(uid) : to == uid;

  SwapRequest copyWith({SwapStatus? status, String? taker, String? takerName, List<String>? passed}) => SwapRequest(
    id: id,
    kind: kind,
    serviceId: serviceId,
    day: day,
    duty: duty,
    from: from,
    fromName: fromName,
    asked: asked,
    passed: passed ?? this.passed,
    to: to,
    toName: toName,
    toDay: toDay,
    status: status ?? this.status,
    taker: taker ?? this.taker,
    takerName: takerName ?? this.takerName,
  );

  /// Open again after 復原: nobody has it.
  SwapRequest get reopened => SwapRequest(
    id: id,
    kind: kind,
    serviceId: serviceId,
    day: day,
    duty: duty,
    from: from,
    fromName: fromName,
    asked: asked,
    passed: passed,
    to: to,
    toName: toName,
    toDay: toDay,
  );

  @override
  bool operator ==(Object other) =>
      other is SwapRequest &&
      other.id == id &&
      other.kind == kind &&
      other.serviceId == serviceId &&
      other.day == day &&
      other.duty == duty &&
      other.from == from &&
      other.fromName == fromName &&
      listEquals(other.asked, asked) &&
      listEquals(other.passed, passed) &&
      other.to == to &&
      other.toName == toName &&
      other.toDay == toDay &&
      other.status == status &&
      other.taker == taker &&
      other.takerName == takerName;

  @override
  int get hashCode => Object.hash(id, kind, day, duty, from, status, taker, Object.hashAll(asked), to, toDay);
}

/// One 首頁 lists under 還沒有人接手 (#267): a 找人代 nobody has taken, as
/// churches/{cid}/openCovers/{requestId}_{uid} keeps it for one who may see
/// it. Nothing of who was asked.
@immutable
class OpenCover {
  const OpenCover({
    required this.requestId,
    required this.serviceId,
    required this.day,
    required this.duty,
    required this.from,
    required this.fromName,
  });

  final String requestId;
  final String serviceId;
  final Day day;
  final String duty;

  /// Who is looking for a cover, and their name on the roster.
  final String from;
  final String fromName;

  String get rosterId => Roster.idFor(serviceId, day);

  @override
  bool operator ==(Object other) =>
      other is OpenCover &&
      other.requestId == requestId &&
      other.serviceId == serviceId &&
      other.day == day &&
      other.duty == duty &&
      other.from == from &&
      other.fromName == fromName;

  @override
  int get hashCode => Object.hash(requestId, serviceId, day, duty, from, fromName);
}

/// Who of [members] sees [from]'s open 找人代 of [duty] in [serviceId]
/// (testdata/swaps.json, coverViewers; functions/src/openCovers.ts): its
/// 負責人 and 牧者 and the duty's 負責人, or with none 行政 and the admins;
/// never [from], nor one [asked] who has not [passed].
List<String> coverViewers(
  Iterable<Member> members,
  String serviceId,
  String duty, {
  required String from,
  required List<String> asked,
  List<String> passed = const [],
}) {
  var leads = [
    for (final m in members)
      if (m.leadTypes.contains(serviceId) ||
          // As the backend's powersOf, not [Member.pastorOf]: the pastors
          // group, whatever pastorOff says of them, admin or not.
          (m.groups.contains(Group.pastors) && !m.pastorOff.contains(serviceId)) ||
          m.leadDuties.contains(DutyLead(serviceId, duty).key))
        m,
  ];
  if (leads.isEmpty) {
    leads = [
      for (final m in members)
        if (m.isAdmin || m.groups.contains(Group.rosterEditors)) m,
    ];
  }
  return [
    for (final m in leads)
      if (m.uid != from && (!asked.contains(m.uid) || passed.contains(m.uid))) m.uid,
  ];
}

/// Of [covers], those still to show on [today], the soonest first: not a day
/// gone by nor a deleted service's ([serviceIds]), and not once the saved
/// day ([rosters], by ID) has no 聚會 or who asked off the duty, which shows
/// before the backend has said so.
List<OpenCover> openCoversShown(
  Iterable<OpenCover> covers, {
  required Day today,
  required Set<String> serviceIds,
  required Map<String, Roster> rosters,
}) =>
    [
      for (final c in covers)
        if (!c.day.isBefore(today) && serviceIds.contains(c.serviceId))
          if (rosters[c.rosterId] case final r when r == null || (!r.noService && isOnDuty(r, c.duty, c.from))) c,
    ]..sort((a, b) {
      final byDay = a.day.compareTo(b.day);
      if (byDay != 0) return byDay;
      final byService = a.serviceId.compareTo(b.serviceId);
      return byService != 0 ? byService : a.duty.compareTo(b.duty);
    });

/// How long after taking a request 復原 still gives it back
/// (functions/src/swaps.ts UNDO_MS).
const swapUndoWindow = Duration(minutes: 10);

/// Whether [uid] is on [duty] of [roster], by name and uid (Roster.dutiesOf).
bool isOnDuty(Roster? roster, String duty, String uid) => roster?.dutiesOf(uid: uid).contains(duty) ?? false;

/// Whom 請人代 asks for [from]'s [duty] on [roster]: everyone else on the
/// duty's list in its service ([StandIns.lists]) who is free that day: not
/// on the duty already, and not away (不能服事的日子, #91), in [members]'
/// order. 找一位同工代 lists them as 選人 does ([StandIns.suggest]). With
/// [anyone] the list check is dropped: 找一位同工代 may name someone off it.
List<String> coverAsked(
  Iterable<Member> members,
  Roster roster,
  String duty,
  String from, {
  Map<String, UnavailableDays> unavailable = const {},
  bool anyone = false,
}) {
  final standIns = StandIns(roster: roster, duty: duty, unavailable: unavailable);
  return [
    for (final m in members)
      if (m.uid != from &&
          (anyone || standIns.lists(m)) &&
          !isOnDuty(roster, duty, m.uid) &&
          standIns.standingOf(m.uid) != Standing.cannotServe)
        m.uid,
  ];
}

/// One to ask to swap with: [name] ([uid]) on [day].
typedef SwapPartner = ({Roster day, String name, String uid});

/// 和別週交換: whom [me], on [duty] of [roster], may ask to swap with: who
/// is on it on the service's days after [today], soonest first, but on a
/// day [me] is on it already, one on [roster] already, or one without an
/// account ([noAccount]), who could never answer. Nor, by their 不能服事的
/// 日子 ([unavailable]), one who cannot serve [roster]'s day, which they
/// would come to, nor a day [me] cannot serve, which [me] would go to.
/// Each could take it ([swapStillHolds]).
List<SwapPartner> swapPartners(
  Iterable<Roster> rosters,
  Roster roster,
  String duty, {
  required String me,
  required Day today,
  Set<String> noAccount = const {},
  Map<String, UnavailableDays> unavailable = const {},
}) {
  final days = [
    for (final r in rosters)
      if (!r.isEvent &&
          !r.noService &&
          r.type == roster.type &&
          r.day.isAfter(today) &&
          r.id != roster.id &&
          !isOnDuty(r, duty, me) &&
          !cannotServeOn(r, me, unavailable, duty))
        r,
  ]..sort((a, b) => a.day.compareTo(b.day));
  return [
    for (final r in days)
      if (r.duties.where((d) => d.role == duty).firstOrNull case final d?)
        for (final name in d.people)
          if (d.uids[name] case final uid?
              when uid != me &&
                  !noAccount.contains(uid) &&
                  !isOnDuty(roster, duty, uid) &&
                  !cannotServeOn(roster, uid, unavailable, duty))
            (day: r, name: name, uid: uid),
  ];
}

/// Whether [request] can still be taken: [from] is still on the duty of
/// [roster] (the request's day), and for 交換 its one person is still on it
/// on [other] (their day), with neither on the other's day already.
bool swapStillHolds(SwapRequest request, Roster? roster, Roster? other) {
  if (!isOnDuty(roster, request.duty, request.from)) return false;
  if (request.kind == SwapKind.cover) return true;
  final to = request.to!;
  return isOnDuty(other, request.duty, to) &&
      !isOnDuty(roster, request.duty, to) &&
      !isOnDuty(other, request.duty, request.from);
}

/// Whether [request]'s rosters are still as taking it left them, so 復原
/// can give it back: its taker where who asked was, and for 交換 who asked
/// on the taker's day (functions/src/swaps.ts undoSwap).
bool swapAsTaken(SwapRequest request, Roster? roster, Roster? other) {
  final taker = request.taker;
  if (taker == null) return false;
  if (request.kind == SwapKind.cover) {
    return isOnDuty(roster, request.duty, taker) && !isOnDuty(roster, request.duty, request.from);
  }
  return isOnDuty(roster, request.duty, taker) &&
      isOnDuty(other, request.duty, request.from) &&
      !isOnDuty(roster, request.duty, request.from) &&
      !isOnDuty(other, request.duty, taker);
}

/// [roster] with [uid] (named [name] there) on [duty] in place of
/// [replaced], where [replaced] was.
Roster replacedOnDuty(Roster roster, String duty, String replaced, String uid, String name) => roster.copyWith(
  duties: [
    for (final d in roster.duties)
      if (d.role != duty)
        d
      else
        () {
          final old = d.uids.entries.firstWhere((e) => e.value == replaced && d.people.contains(e.key)).key;
          return d.copyWith(
            people: [for (final p in d.people) p == old ? name : p],
            uids: {
              for (final e in d.uids.entries)
                if (e.key != old) e.key: e.value,
              name: uid,
            },
          );
        }(),
  ],
);

/// What of [asks] (to me, [me]) still waits on me on [today]: not over,
/// and not one I said 不方便 to.
List<SwapRequest> waitingOnMe(Iterable<SwapRequest> asks, String? me, Day today) => [
  for (final r in asks)
    if (me != null && !r.passed.contains(me) && !r.day.isBefore(today)) r,
];

/// Of my open requests [mine], those on the roster [rosterId], by duty.
Map<String, SwapRequest> openAsksOn(Iterable<SwapRequest> mine, String rosterId) => {
  for (final r in mine)
    if (r.rosterId == rosterId) r.duty: r,
};

/// How many days before a duty 我不行 is so late that the menu says to tell
/// the lead too, and the backend tells the leads at once (#191;
/// functions/src/swaps.ts NUDGE_DAYS).
const coverSoonDays = 3;

/// The days left before [day] on [today] (the church's clock) when that is
/// [coverSoonDays] or fewer, 0 on the day itself; null when there is longer,
/// or it has gone by. testdata/swaps.json holds both sides to it.
int? coverSoon(Day today, Day day) {
  final left = today.daysUntil(day);
  return left >= 0 && left <= coverSoonDays ? left : null;
}

/// Whether a duty on [roster] can be handed on (找人代／交換) at all: a
/// service's day with a meeting, today or later. Not an event's (its leads
/// trade those themselves), a day with no meeting, nor a day gone. The
/// day's page, the roster's menu and 不能服事的日子 all ask this.
bool canAskOnDay(Roster roster, Day today) => !roster.isEvent && !roster.noService && !roster.day.isBefore(today);

/// Whether I ([me]) may ask for a cover or a swap of my [duty] on [roster]:
/// [canAskOnDay], with me on the duty by name and uid. A duty given to my
/// 小組 is not mine to hand on ([isOnDuty] counts mine alone).
bool asksForMyDuty(Roster roster, String duty, String? me, Day today) =>
    me != null && canAskOnDay(roster, today) && isOnDuty(roster, duty, me);
