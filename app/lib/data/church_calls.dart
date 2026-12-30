part of 'backend.dart';

/// A write the backend makes for the church, sent as is to one of
/// functions/src's callables ([callable]): no Firestore of the app's own
/// in it. [ChurchData.run] makes it; [ChurchCalls] names each.
///
/// The memory backend does each the way its functions/src file does, and
/// EchoingChurchData shows those that change what is listed at once.
sealed class ChurchCall<R> {
  const ChurchCall();

  /// The callable's name in functions/src/index.ts.
  String get callable;

  /// What it is sent, besides the church's ID.
  Map<String, Object?> get data;

  /// What it answers, from what the callable returned.
  R answer(Map<String, Object?> data);
}

/// A [ChurchCall] answering nothing.
sealed class _Write extends ChurchCall<void> {
  const _Write();

  @override
  void answer(Map<String, Object?> data) {}
}

int _count(Object? n) => (n as num?)?.toInt() ?? 0;

final class AnswerJoinRequest extends _Write {
  const AnswerJoinRequest(this.uid, {required this.allow});
  final String uid;
  final bool allow;

  @override
  String get callable => 'answerJoinRequest';

  @override
  Map<String, Object?> get data => {'uid': uid, 'allow': allow};
}

final class DeleteSmallGroup extends _Write {
  const DeleteSmallGroup(this.id);
  final String id;

  @override
  String get callable => 'editSmallGroup';

  @override
  Map<String, Object?> get data => {'op': 'delete', 'id': id};
}

final class OrderSmallGroups extends _Write {
  const OrderSmallGroups(this.service, this.ids);
  final String service;
  final List<String> ids;

  @override
  String get callable => 'editSmallGroup';

  @override
  Map<String, Object?> get data => {'op': 'order', 'service': service, 'ids': ids};
}

final class NotifyPlanned extends ChurchCall<PlannedNotice> {
  const NotifyPlanned(this.serviceTypes, {this.rosterIds = const []});

  /// The services told at once: one notice each person, whatever their number.
  final List<String> serviceTypes;

  /// Days of it just saved: told once the backend has read them.
  final List<String> rosterIds;

  @override
  String get callable => 'notifyPlanned';

  @override
  Map<String, Object?> get data => {'serviceIds': serviceTypes, if (rosterIds.isNotEmpty) 'rosterIds': rosterIds};

  @override
  PlannedNotice answer(Map<String, Object?> data) => (people: _count(data['people']), later: data['later'] == true);
}

/// A read: who has 服事表異動 off (#341), which only their own account can read.
final class NotificationsOff extends ChurchCall<Set<String>> {
  const NotificationsOff(this.serviceTypes, this.ids, {this.rosterIds = const []});
  final List<String> serviceTypes;

  /// Whom it asks about: uids, and IDs of the 同工 without an account.
  final List<String> ids;

  /// As [NotifyPlanned.rosterIds].
  final List<String> rosterIds;

  @override
  String get callable => 'notificationsOff';

  @override
  Map<String, Object?> get data => {
    'serviceIds': serviceTypes,
    'ids': ids,
    if (rosterIds.isNotEmpty) 'rosterIds': rosterIds,
  };

  @override
  Set<String> answer(Map<String, Object?> data) => {...((data['off'] as List?) ?? const []).whereType<String>()};
}

final class AskCover extends ChurchCall<int> {
  const AskCover(this.roster, this.duty, {this.to});
  final Roster roster;
  final String duty;

  /// 找一位同工代: the one person asked.
  final String? to;

  @override
  String get callable => 'askCover';

  @override
  Map<String, Object?> get data => {'serviceId': roster.type, 'dateKey': roster.day.key, 'duty': duty, 'to': ?to};

  @override
  int answer(Map<String, Object?> data) => _count(data['asked']);
}

/// One 找一位同工代 may ask: their ID and name.
typedef CoverCandidate = ({String uid, String name});

/// Whom 找一位同工代 may ask: [people] on the duty's list, then [others]
/// not on it.
typedef CoverCandidates = ({List<CoverCandidate> people, List<CoverCandidate> others});

/// A read: whom 找一位同工代 may ask, which the app cannot work out itself.
final class CoverCandidatesCall extends ChurchCall<CoverCandidates> {
  const CoverCandidatesCall(this.roster, this.duty);
  final Roster roster;
  final String duty;

  @override
  String get callable => 'coverCandidates';

  @override
  Map<String, Object?> get data => {'serviceId': roster.type, 'dateKey': roster.day.key, 'duty': duty};

  @override
  CoverCandidates answer(Map<String, Object?> data) {
    List<CoverCandidate> read(Object? list) => [
      for (final p in (list as List?) ?? const [])
        if (p is Map && p['uid'] is String && p['name'] is String) (uid: p['uid'] as String, name: p['name'] as String),
    ];
    return (people: read(data['people']), others: read(data['others']));
  }
}

/// One 和別週交換 may ask: their ID and name, and their day.
typedef SwapCandidate = ({String uid, String name, Day day});

/// A read: whom 和別週交換 may ask, which the app cannot work out itself:
/// it cannot read the others' 不能服事的日子.
final class SwapCandidates extends ChurchCall<List<SwapCandidate>> {
  const SwapCandidates(this.roster, this.duty);
  final Roster roster;
  final String duty;

  @override
  String get callable => 'swapCandidates';

  @override
  Map<String, Object?> get data => {'serviceId': roster.type, 'dateKey': roster.day.key, 'duty': duty};

  @override
  List<SwapCandidate> answer(Map<String, Object?> data) => [
    for (final p in (data['people'] as List?) ?? const [])
      if (p case {'uid': final String uid, 'name': final String name, 'dateKey': final String key})
        if (Day.tryParse(key) case final day?) (uid: uid, name: name, day: day),
  ];
}

final class AskSwap extends _Write {
  const AskSwap(this.roster, this.duty, this.other, this.uid);
  final Roster roster;
  final String duty;
  final Roster other;
  final String uid;

  @override
  String get callable => 'askSwap';

  @override
  Map<String, Object?> get data => {
    'serviceId': roster.type,
    'dateKey': roster.day.key,
    'duty': duty,
    'with': uid,
    'withDateKey': other.day.key,
  };
}

final class AnswerSwap extends _Write {
  const AnswerSwap(this.id, {required this.yes});
  final String id;
  final bool yes;

  @override
  String get callable => 'answerSwap';

  @override
  Map<String, Object?> get data => {'id': id, 'yes': yes};
}

final class UndoSwap extends _Write {
  const UndoSwap(this.id);
  final String id;

  @override
  String get callable => 'undoSwap';

  @override
  Map<String, Object?> get data => {'id': id};
}

final class WithdrawSwap extends _Write {
  const WithdrawSwap(this.id);
  final String id;

  @override
  String get callable => 'withdrawSwap';

  @override
  Map<String, Object?> get data => {'id': id};
}

final class AskUnavailable extends ChurchCall<int> {
  const AskUnavailable(this.serviceType, {required this.from, required this.to});
  final String serviceType;
  final Day from;
  final Day to;

  @override
  String get callable => 'askUnavailable';

  @override
  Map<String, Object?> get data => {
    'serviceId': serviceType,
    'from': from.key.substring(0, 7),
    'to': to.key.substring(0, 7),
  };

  @override
  int answer(Map<String, Object?> data) => _count(data['people']);
}

final class RemindUnavailable extends ChurchCall<int> {
  const RemindUnavailable(this.serviceType, {required this.from, required this.to});
  final String serviceType;
  final Day from;
  final Day to;

  @override
  String get callable => 'remindUnavailable';

  @override
  Map<String, Object?> get data => {
    'serviceId': serviceType,
    'from': from.key.substring(0, 7),
    'to': to.key.substring(0, 7),
  };

  @override
  int answer(Map<String, Object?> data) => _count(data['people']);
}

/// Keeps [days] as the 不能服事的日子 of [uid] (null: the caller's own),
/// made over what was kept at [since] (null: nothing yet): refused
/// ([CloudErrorCode.conflict]) once someone kept them since. Answers when
/// it kept them, for the next change to be made over.
final class SaveUnavailable extends ChurchCall<DateTime> {
  const SaveUnavailable(this.days, {this.uid, required this.since});
  final UnavailableDays days;
  final String? uid;
  final DateTime? since;

  @override
  String get callable => 'saveUnavailableDays';

  @override
  Map<String, Object?> get data => {
    'spans': [
      for (final s in days.spans) // 這天還可以做 sent always: absent would keep what is there.
        {'from': s.from.key, 'to': s.to.key, 'note': s.note, 'can': s.can},
    ],
    'uid': ?uid,
    'since': since?.millisecondsSinceEpoch,
  };

  @override
  DateTime answer(Map<String, Object?> data) =>
      DateTime.fromMillisecondsSinceEpoch((data['updatedAt'] as num?)?.toInt() ?? 0);
}

final class SendUnavailable extends _Write {
  /// [month] (its first day): only that one of the months asked is sent (#128h).
  const SendUnavailable({this.month});
  final Day? month;

  @override
  String get callable => 'sendUnavailableDays';

  @override
  Map<String, Object?> get data => {
    if (month != null) 'month': month!.key.substring(0, 7),
  };
}

final class SetGroupMember extends _Write {
  const SetGroupMember(
    this.uid,
    this.group, {
    required this.member,
    this.duties = const [],
    this.smallGroups = const [],
  });
  final String uid;
  final ChurchGroup group;
  final bool member;
  final List<String> duties;
  final List<String> smallGroups;

  @override
  String get callable => 'setGroupMember';

  @override
  Map<String, Object?> get data => {
    'uid': uid,
    ...switch (group) {
      ServiceGroup(:final id) => {'service': id, if (member) 'duties': duties, if (member) 'smallGroups': smallGroups},
      MinistryGroup(:final id) => {'ministry': id},
      // A 其他聚會 has no 同工 of its own; nobody asks.
      GatheringGroup() => throw const CloudException(CloudErrorCode.unknown),
      SmallGroup(:final id) => {'smallGroup': id},
    },
    'member': member,
  };
}

final class SetMinistryColor extends _Write {
  const SetMinistryColor(this.id, this.color);
  final String id;
  final int color;

  @override
  String get callable => 'setMinistryColor';

  @override
  Map<String, Object?> get data => {'id': id, 'color': color};
}

/// Someone new by name, without an account, a 同工 of [group] (a service,
/// a 事工 or a 小組).
final class AddByName extends ChurchCall<String> {
  const AddByName(this.name, this.group);
  final String name;
  final ChurchGroup group;

  @override
  String get callable => 'addByName';

  @override
  Map<String, Object?> get data => {
    'name': name,
    ...switch (group) {
      ServiceGroup(:final id) => {'service': id},
      MinistryGroup(:final id) => {'ministry': id},
      SmallGroup(:final id) => {'smallGroup': id},
      GatheringGroup() => throw const CloudException(CloudErrorCode.unknown),
    },
  };

  @override
  String answer(Map<String, Object?> data) => data['id']! as String;
}

/// On a duty's list ([on]) or off it.
final class SetDuty extends _Write {
  const SetDuty(this.uid, this.serviceType, this.duty, {required this.on});
  final String uid;
  final String serviceType;
  final String duty;
  final bool on;

  @override
  String get callable => 'setDuty';

  @override
  Map<String, Object?> get data => {'uid': uid, 'service': serviceType, 'duty': duty, 'on': on};
}

/// Takes service [service] off 牧者 [uid], or gives it back ([leads]); given
/// back as its 負責人 too with [lead] (復原). Answers whether they were its
/// 負責人 besides, as it was. [ids], every service the church has or had,
/// is for showing it at once, not sent.
final class SetServicePastor extends ChurchCall<bool> {
  const SetServicePastor(this.uid, this.service, {required this.leads, this.lead = false, this.ids = const []});
  final String uid;
  final String service;
  final bool leads;
  final bool lead;
  final List<String> ids;

  @override
  String get callable => 'setServicePastor';

  @override
  Map<String, Object?> get data => {'uid': uid, 'service': service, 'leads': leads, 'lead': lead};

  @override
  bool answer(Map<String, Object?> data) => data['wasLead'] == true;
}

final class SetTimeZone extends _Write {
  const SetTimeZone(this.timeZone);
  final ChurchTimeZone timeZone;

  @override
  String get callable => 'setChurchTimeZone';

  @override
  Map<String, Object?> get data => {'timeZone': timeZone.id};
}

final class RenameChurch extends _Write {
  const RenameChurch(this.name);
  final String name;

  @override
  String get callable => 'renameChurch';

  @override
  Map<String, Object?> get data => {'name': name};
}

final class DeleteChurch extends _Write {
  const DeleteChurch();

  @override
  String get callable => 'deleteChurch';

  @override
  Map<String, Object?> get data => const {};
}

final class RestoreChurch extends _Write {
  const RestoreChurch();

  @override
  String get callable => 'restoreChurch';

  @override
  Map<String, Object?> get data => const {};
}

final class MergePending extends _Write {
  const MergePending(this.pendingId, this.uid);
  final String pendingId;
  final String uid;

  @override
  String get callable => 'mergePending';

  @override
  Map<String, Object?> get data => {'pendingId': pendingId, 'uid': uid};
}

final class RenamePending extends _Write {
  const RenamePending(this.id, this.name);
  final String id;
  final String name;

  @override
  String get callable => 'renamePending';

  @override
  Map<String, Object?> get data => {'pendingId': id, 'name': name};
}

final class RenameMember extends _Write {
  const RenameMember(this.uid, this.name);
  final String uid;
  final String name;

  @override
  String get callable => 'renameMember';

  @override
  Map<String, Object?> get data => {'uid': uid, 'name': name};
}

final class AskClaim extends _Write {
  const AskClaim(this.pendingId);
  final String? pendingId;

  @override
  String get callable => 'askClaim';

  @override
  Map<String, Object?> get data => {'pendingId': pendingId};
}

final class AnswerClaim extends _Write {
  const AnswerClaim(this.uid, {required this.allow});
  final String uid;
  final bool allow;

  @override
  String get callable => 'answerClaim';

  @override
  Map<String, Object?> get data => {'uid': uid, 'allow': allow};
}

final class AddFamily extends _Write {
  const AddFamily(this.id);
  final String id;

  @override
  String get callable => 'addFamily';

  @override
  Map<String, Object?> get data => {'id': id};
}

final class AnswerFamily extends _Write {
  const AnswerFamily(this.householdId, {required this.yes});
  final String householdId;
  final bool yes;

  @override
  String get callable => 'answerFamily';

  @override
  Map<String, Object?> get data => {'householdId': householdId, 'yes': yes};
}

final class RemoveFamily extends _Write {
  const RemoveFamily(this.id);
  final String id;

  @override
  String get callable => 'removeFamily';

  @override
  Map<String, Object?> get data => {'id': id};
}

final class RemoveFromHousehold extends _Write {
  const RemoveFromHousehold(this.householdId, this.id);
  final String householdId;
  final String id;

  @override
  String get callable => 'removeFromHousehold';

  @override
  Map<String, Object?> get data => {'householdId': householdId, 'id': id};
}

/// Each [ChurchCall], by name, as the app asks for them.
extension ChurchCalls on ChurchData {
  /// 加入家人: [id], anyone else in the church, into my family. One without
  /// an account is in at once; one with an account is asked, with a push.
  Future<void> addFamily(String id) => run(AddFamily(id));

  /// 接受 ([yes]) or 不要, by one asked into [householdId]: accepting
  /// brings the family they had into it.
  Future<void> answerFamily(String householdId, {required bool yes}) => run(AnswerFamily(householdId, yes: yes));

  /// 移出, or 收回 for one asked: [id] out of my family.
  Future<void> removeFamily(String id) => run(RemoveFamily(id));

  /// An admin, on [id]'s page: [id] out of family [householdId].
  Future<void> removeFromHousehold(String householdId, String id) => run(RemoveFromHousehold(householdId, id));

  /// The caller says they are pending member [pendingId]; null takes it
  /// back. The admins are told.
  Future<void> askClaim(String? pendingId) => run(AskClaim(pendingId));

  /// An admin answers member [uid]'s ask: [allow] merges the pending member
  /// they named into them. Either way the ask goes.
  Future<void> answerClaim(String uid, {required bool allow}) => run(AnswerClaim(uid, allow: allow));

  /// Renames pending member [id] (admins and 行政), on the rosters they are
  /// on too: a typo fixed. [CloudErrorCode.duplicateName] for a name
  /// someone in the church has.
  Future<void> renamePending(String id, String name) => run(RenamePending(id, name));

  /// 改同工的名字: admins and 行政 call member [uid] [name] in this church
  /// only, on its rosters too; their own new account name is theirs
  /// everywhere again. [CloudErrorCode.duplicateName] for a name someone in
  /// the church has.
  Future<void> renameMember(String uid, String name) => run(RenameMember(uid, name));

  /// Lets [uid] in, as an invite would (no 身分, no 牧區), or turns them
  /// down (admins). Letting in a request no longer waiting is
  /// [CloudReason.requestGone]; while the church takes none,
  /// [CloudReason.requestsClosed].
  Future<void> answerJoinRequest(String uid, {required bool allow}) => run(AnswerJoinRequest(uid, allow: allow));

  /// Closes 小組 [id], taking it off its 小組長 and 同工; its 人數 stay.
  Future<void> deleteSmallGroup(String id) => run(DeleteSmallGroup(id));

  /// Puts [service]'s 小組 in the order of [ids], every one of them: who
  /// opens them (Member.mayEditSmallGroup). Refused
  /// ([CloudErrorCode.conflict]) once its 小組 are not [ids].
  Future<void> orderSmallGroups(String service, List<String> ids) => run(OrderSmallGroups(service, ids));

  /// 通知同工 for [serviceTypes], by someone who arranges every one of them:
  /// everyone put on or taken off their days in 安排服事 since hears it, one
  /// push each however many services it spans. In quiet hours
  /// ([PlannedNotice.later]) they wait until 7:00.
  /// [rosterIds]: their days saved a moment ago (安排服事's 完成), whose news
  /// the backend reads first.
  Future<PlannedNotice> notifyPlanned(List<String> serviceTypes, {List<String> rosterIds = const []}) =>
      run(NotifyPlanned(serviceTypes, rosterIds: rosterIds));

  /// Which of [ids] a push of 服事表異動 would reach on no device (#341), by
  /// whoever may [notifyPlanned] for [serviceTypes]: no reason given. Of a
  /// 同工 without an account, whether none of their family but me would
  /// hear. One I could not tell is left out, as is everyone while the
  /// operator has it off ([MinimumBuilds.showNotificationsOff]).
  Future<Set<String>> notificationsOff(
    List<String> serviceTypes,
    List<String> ids, {
    List<String> rosterIds = const [],
  }) => run(NotificationsOff(serviceTypes, ids, rosterIds: rosterIds));

  /// 請人代 for my [duty] on [roster], a service's day from today on:
  /// everyone on the duty's list free that day ([coverAsked]). How many it
  /// asked; with nobody, the leads and those serving that day are told
  /// instead and it is 0. One open request per duty and day.
  ///
  /// With [to], 找一位同工代: asks that one person alone, one [coverAsked]
  /// would ask ([CloudReason.away] when they marked the day as one they
  /// cannot serve); their 不方便 ends it.
  Future<int> askCover(Roster roster, String duty, {String? to}) => run(AskCover(roster, duty, to: to));

  /// Whom 找一位同工代 may ask for my [duty] on [roster]: those [askCover]
  /// would ask, the ones away that day left out.
  Future<CoverCandidates> coverCandidates(Roster roster, String duty) => run(CoverCandidatesCall(roster, duty));

  /// Whom 和別週交換 may ask for my [duty] on [roster]: who is on it on the
  /// service's days from tomorrow on, soonest first ([swapPartners]), but
  /// not one who cannot serve my day, nor on a day I cannot serve.
  Future<List<SwapCandidate>> swapCandidates(Roster roster, String duty) => run(SwapCandidates(roster, duty));

  /// 和別週交換: my [duty] on [roster] for [uid]'s on [other], a day of the
  /// same service from tomorrow on. Asks them alone: refused
  /// ([CloudReason.away]) when they cannot serve my day, and when I cannot
  /// serve theirs.
  Future<void> askSwap(Roster roster, String duty, Roster other, String uid) => run(AskSwap(roster, duty, other, uid));

  /// 我來 or 接受 ([yes]), or 不方便, to request [id], by one it asks. A
  /// request no longer open, or no longer holding, is refused with
  /// [CloudReason.swapClosed].
  Future<void> answerSwap(String id, {required bool yes}) => run(AnswerSwap(id, yes: yes));

  /// 復原 of taking request [id], soon after and while the rosters are as
  /// it left them; [CloudErrorCode.conflict] once they moved on.
  Future<void> undoSwap(String id) => run(UndoSwap(id));

  /// 收回: who asked takes request [id] back.
  Future<void> withdrawSwap(String id) => run(WithdrawSwap(id));

  /// 通知同工填 (#91), by whoever arranges [serviceType], for the months of
  /// [from] to [to]: one push each to those of [askedToFill] who have not
  /// sent theirs through [to], asking the months they have not. How many it
  /// told.
  Future<int> askUnavailable(String serviceType, {required Day from, required Day to}) =>
      run(AskUnavailable(serviceType, from: from, to: to));

  /// Keeps [days] as the caller's own 不能服事的日子 (#91), or [uid]'s for
  /// one who may (Member.writesUnavailableFor): what someone else marks
  /// says it was them. Made over what was kept at [since] (null: nothing
  /// yet), refused ([CloudErrorCode.conflict]) once someone kept them
  /// since. At most [Limits.unavailableSpans] stretches, each note at most
  /// [TextLimits.unavailableNote] characters. When it kept them.
  Future<DateTime> saveUnavailable(UnavailableDays days, {String? uid, required DateTime? since}) =>
      run(SaveUnavailable(days, uid: uid, since: since));

  /// Keeps that the caller sent theirs now (送出, or 都可以服事): the
  /// months they were asked, with those they sent before.
  Future<void> sendUnavailable({Day? month}) => run(SendUnavailable(month: month));

  /// 再通知 (#91), from 誰填了 for the months of [from] to [to]: as
  /// [askUnavailable]. How many.
  Future<int> remindUnavailable(String serviceType, {required Day from, required Day to}) =>
      run(RemindUnavailable(serviceType, from: from, to: to));

  /// 加為同工 ([member] true; for a service with the [duties] they serve and
  /// their [smallGroups] there) or 移出 [group], a service, a 事工 or a 小組:
  /// by an admin, or by its 負責人 for a plain 同工 (Member.mayMove). Changes nothing else on member [uid].
  Future<void> setGroupMember(
    String uid,
    ChurchGroup group, {
    required bool member,
    List<String> duties = const [],
    List<String> smallGroups = const [],
  }) => run(SetGroupMember(uid, group, member: member, duties: duties, smallGroups: smallGroups));

  /// Gives 事工 [id] its [color] (0-9), by its 負責人 or an admin; changes
  /// nothing else of it.
  Future<void> setMinistryColor(String id, int color) => run(SetMinistryColor(id, color));

  /// 加入同工 by [name]: someone who does not use the app, made one of
  /// [group]'s 同工 without an account (a pending member, no email),
  /// by whoever may add a plain 同工 to it. [CloudErrorCode.duplicateName]
  /// for a name someone in the church has. Their ID.
  Future<String> addByName(String name, ChurchGroup group) => run(AddByName(name, group));

  /// Puts member [uid] on the list of [duty] in [serviceType] (#94),
  /// applied to the member as they are when written: one of its 同工 now
  /// if they were not, and nothing else on them changes. Only a duty the
  /// service has; by whoever edits its list (Member.editsDutyList).
  Future<void> grantDuty(String uid, String serviceType, String duty) => run(SetDuty(uid, serviceType, duty, on: true));

  /// Takes member [uid] off the list of [duty] in [serviceType], the same
  /// way; still one of its 同工. Any duty, one gone from the service too.
  Future<void> revokeDuty(String uid, String serviceType, String duty) =>
      run(SetDuty(uid, serviceType, duty, on: false));

  /// Sets the church's time zone (admins). Rosters keep their dates; the
  /// calendar's times are then shown on the new clock.
  Future<void> setTimeZone(ChurchTimeZone timeZone) => run(SetTimeZone(timeZone));

  /// Renames the church (admins), as everyone in it sees it.
  Future<void> renameChurch(String name) => run(RenameChurch(name));

  /// Deletes the church while it is open (admins); restorable for 30 days.
  Future<void> deleteChurch() => run(const DeleteChurch());

  /// Reopens the church its admin deleted under 30 days ago; an open church
  /// stays open. A suspended one, or one deleted longer ago, is
  /// [CloudErrorCode.churchClosed].
  Future<void> restoreChurch() => run(const RestoreChurch());

  /// Merges a pending member into a member (admins).
  Future<void> mergePending(String pendingId, String uid) => run(MergePending(pendingId, uid));
}
