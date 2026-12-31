import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals, mapEquals, setEquals;

import '../../core/languages.dart';
import '../../domain/day.dart';
import '../../domain/event_roster.dart';
import '../../domain/event_writes.dart';
import '../../domain/family.dart';
import '../../domain/holidays.dart';
import '../../domain/limits.dart';
import '../../domain/meeting_time.dart';
import '../../domain/models.dart';
import '../../domain/name_order.dart';
import '../../domain/offering.dart';
import '../../domain/past_events.dart';
import '../../domain/service_changes.dart';
import '../../domain/share_changes.dart';
import '../../domain/roster_file.dart';
import '../../domain/roster_news.dart';
import '../../domain/staff_order.dart';
import '../../domain/stand_in.dart';
import '../../domain/swap.dart';
import '../../domain/text.dart';
import '../backend.dart';
import '../connectivity.dart';

part 'church_data.dart';
part 'small_groups.dart';
part 'rosters.dart';
part 'unavailable.dart';
part 'swaps.dart';
part 'service_settings.dart';
part 'group_members.dart';
part 'invites.dart';
part 'church.dart';
part 'claim.dart';
part 'family.dart';
part 'auth.dart';
part 'calendar.dart';
part 'roster_notes.dart';
part 'share_snapshots.dart';
part 'photos.dart';
part 'attendance.dart';
part 'offering.dart';
part 'read_once.dart';
part 'cloud.dart';

/// An in-memory [Backend] for widget tests and the offline demo: a verified
/// fake.
///
/// It keeps only the rules the screens depend on (who may read or write
/// what, invites, the last admin, an unverified email, a closed church),
/// and every one of them is checked against the real backend by the
/// contract tests in test/contract, which run the same cases on this class
/// and on the Firebase emulators. Whatever the backend computes beyond that
/// (reading a move file, fetching a church link's source, sending a
/// webhook, Google Calendar, photo recognition, the funding target) is not
/// imitated: those answers are scripted through the fields below.
class MemoryBackend implements Backend {
  MemoryBackend({DateTime Function()? clock}) : clock = clock ?? DateTime.now {
    auth = MemoryAuth(forgetEmpty: _forgetEmpty);
    profiles = _Profiles(this);
    memberships = _Memberships(this);
    cloud = MemoryCloud(this);
    platform = _Platform(this);
  }

  @override
  final TransportConnectivity connectivity = TransportConnectivity();

  /// Whether the simulated network reaches the backend. What the app last
  /// observed ([connectivity]) can lag behind it, as on a phone.
  bool _network = true;

  void setOnline(bool online) {
    _network = online;
    connectivity.observe(online);
  }

  /// Like a real request: refused while the network is down, and a reply
  /// tells the app it is online again.
  void requireNetwork() {
    if (!_network) {
      connectivity.observe(false);
      throw offlineReadOnly;
    }
    connectivity.observe(true);
  }

  @override
  final DateTime Function() clock;

  @override
  late final MemoryAuth auth;
  @override
  late final ProfileRepository profiles;
  @override
  late final MembershipRepository memberships;
  @override
  late final MemoryCloud cloud;
  @override
  late final PlatformData platform;

  /// What the backend last published for the support page.
  Funding? funding;

  /// The oldest store builds still allowed to run.
  MinimumBuilds minimumBuilds = const MinimumBuilds();

  /// The accounts with no device that gets notifications (`users.fcm`, or
  /// their only one turned off in its settings: `users.pushStatus`).
  final noDevice = <String>{};

  /// Each church's `heardFrom`, by church ID.
  final heardFrom = <String, HeardFrom>{};

  /// How many times the app started reading [minimumBuilds].
  int minimumBuildsReads = 0;

  /// The operator's cost list.
  List<CostItem> fundingCosts = [];

  /// The payments 支持紀錄 lists, newest first, as the backend keeps them.
  List<SupportPayment> fundingPayments = [];

  /// Scripted: what the backend publishes once the operator changes the
  /// costs. Null leaves [funding] as it is.
  Funding Function(List<CostItem> costs)? publishFunding;

  /// 線上支持 payments by order number, and those the operator took off.
  final onlinePayments = <String, ({int amount, String month})>{};
  final refundedOnline = <String>{};

  final churches = <String, Church>{};

  /// Each query the back office searched churches for, as the backend
  /// scans every church for each one.
  final adminSearches = <String>[];
  final members = <String, Map<String, Member>>{};
  final services = <String, ServiceSettings>{};

  /// settings/ministries per church (#82); none until an admin makes one.
  final ministries = <String, MinistrySettings>{};

  /// churches/{cid}/smallGroups per church (#85), by id.
  final smallGroups = <String, Map<String, SmallGroupDetails>>{};

  /// 奉獻統計 (#135) per church: settings/offering, then per service key its
  /// fillers and days (with who filled each in).
  final offeringSettings = <String, OfferingSettings>{};
  final offeringFillers = <String, Map<String, List<String>>>{};

  /// offerings/{key}.pauses, by church.
  final offeringPauses = <String, Map<String, List<AttendancePause>>>{};
  final offeringDays = <String, Map<String, Map<Day, (OfferingDay, String)>>>{};

  /// 人數統計 per church and group key (#85).
  final attendance = <String, Map<String, AttendanceRecord>>{};

  /// 提醒 on 人數總覽 (#93) per church and group key: the day it was last
  /// reminded, the meeting it was about, and whom it told.
  final attendanceReminders = <String, Map<String, ({Day on, Day day, List<String> told})>>{};

  /// 提醒 on 奉獻統計 (#273), as [attendanceReminders].
  final offeringReminders = <String, Map<String, ({Day on, Day day, List<String> told})>>{};
  var _smallGroupIds = 0;

  /// churches/{cid}/gatherings per church: the 其他聚會, by id.
  final gatherings = <String, Map<String, Gathering>>{};
  var _gatheringIds = 0;
  final rosters = <String, Map<String, Roster>>{};

  /// 備註 per church, by roster ID; and files uploaded for them, by
  /// `rosterId/id`, kept or not.
  final rosterNotes = <String, Map<String, RosterNote>>{};
  final noteUploads = <String, Map<String, NoteFile>>{};

  /// 分享成圖片's last picture of each month per church, by
  /// `<service>_<YYYY-MM>`.
  final shareSnapshots = <String, Map<String, ShareSnapshot>>{};

  /// Who uploaded each of [noteUploads], by church, then rosterId/id.
  final _noteUploaders = <String, Map<String, String>>{};
  var _noteFileIds = 0;

  /// 安排服事 (#90): per church, by `rosterId/uid`, someone put on or taken
  /// off a day there and not told yet: the service, and what they had on
  /// the day before (functions/src/rosterNewsPeople.ts, plannedPushes).
  final planned = <String, Map<String, ({String service, List<String> roles})>>{};

  /// 不能服事的日子 (#91) per church, by uid.
  final unavailable = <String, Map<String, UnavailableDays>>{};

  /// What 通知同工填 (#91) asked of each, per church, by uid; and the months
  /// each sent theirs for (sentMonths).
  final unavailableAsked = <String, Map<String, ({DateTime at, Day from, Day to})>>{};
  final unavailableSent = <String, Map<String, SentMonths>>{};

  /// 找人代／交換 (#92) per church, by id, and when each was taken.
  final swapRequests = <String, Map<String, SwapRequest>>{};
  final swapTakenAt = <String, DateTime>{};
  var _swapIds = 0;
  final staffOrders = <String, Map<String, StaffOrder>>{};
  final invites = <String, Invite>{};
  final users = <String, UserProfile>{};

  /// Each person's 通知列表 (#89), by uid, in the order sent.
  final notifications = <String, List<NotificationItem>>{};
  final calendars = <String, CalendarSettings>{};

  /// What the Google account offers to pick from (calendarList).
  List<CalendarChoice> calendarChoices = const [
    (id: 'cal-1', name: '教會行事曆', timeZone: 'Asia/Taipei', primary: false),
    (id: 'cal-2', name: '青年行事曆', timeZone: 'Asia/Taipei', primary: false),
  ];
  final churchLinks = <String, ChurchLink>{};
  final linkContents = <String, LinkContent>{};

  /// Pending members per church, by ID.
  final pendingMembers = <String, Map<String, PendingMember>>{};

  /// Requests to join (申請加入, #88) per church, by uid.
  final joinRequests = <String, Map<String, JoinRequest>>{};

  /// 認領申請 per church, by the uid of who asked.
  final claimAsks = <String, Map<String, ClaimAsk>>{};

  /// 家人 per church, by ID (functions/src/family.ts).
  final households = <String, Map<String, Household>>{};
  var _familyIds = 0;

  /// As adoptLink (functions/src/account.ts): [uid]'s profile and
  /// notifications go, if it is in no church and asking to join none.
  bool _forgetEmpty(String uid) {
    if (members.values.any((m) => m.containsKey(uid)) || joinRequests.values.any((r) => r.containsKey(uid))) {
      return false;
    }
    users.remove(uid);
    notifications.remove(uid);
    notify();
    return true;
  }

  /// How [uid]'s request to church [cid] stands now.
  JoinRequestState? joinRequestState(String cid, String uid) => joinRequests[cid]?[uid]?.stateAt(clock());

  /// The rosters a move recorded naming each pending member, per church:
  /// the only days a claim or a merge points at the member instead.
  final pendingRosterIds = <String, Map<String, List<String>>>{};

  /// Uploaded move files by path.
  final moveFiles = <String, List<int>>{};

  /// Scripted: what reading any uploaded move file gives, a [MovePreview]
  /// or the [CloudException] the backend would throw.
  Object moveAnswer = const CloudException(CloudErrorCode.moveInvalid);
  final webhooks = <String, WebhookSettings>{};

  /// The webhook secret per church: only the backend has it.
  final webhookSecrets = <String, String>{};

  /// The links of 服事加到手機日曆, by church and member.
  final phoneCalendars = <(String, String), String>{};

  /// Scripted: while set, a new link of 服事加到手機日曆 waits for it.
  Completer<void>? phoneCalendarHeld;

  /// Scripted: while set, the link of 服事加到手機日曆 read now comes back
  /// only once it completes, as it was when asked.
  Completer<void>? phoneCalendarReadHeld;

  /// Scripted: what the receiver does with the next notices.
  WebhookDelivery webhookAnswer = const WebhookDelivery(ok: true, status: 200);

  /// Notices sent, as (church, event).
  final webhookSent = <(String, String)>[];

  /// Scripted: what fetching each content source URL gives, a
  /// [LinkContent] (its title, body and link) or a [LinkFetchError].
  /// Unknown URLs fail with [LinkFetchError.network].
  final linkSourceAnswers = <String, Object>{};

  /// One explicit source-fetch reply, used by the next set/retry operation.
  LinkSourceResult? nextLinkResult;

  /// Sources fetched by [ChurchLinkData.save], in order.
  final linkSourceFetches = <String>[];

  /// Scripted: while set, the link content stream delivers nothing until
  /// this completes, as on a slow network. Completing it with an error
  /// fails the stream instead.
  Completer<void>? linkContentHeld;

  /// Scripted: while set, a member's own 不能服事的日子 come back changed
  /// only once this completes: the backend keeps them through a function,
  /// and the snapshot follows its answer, sometimes after it.
  Completer<void>? unavailableEchoHeld;

  /// Scripted Google Calendar: the events per church, and its calendars
  /// ([connectCalendar] stands in for the OAuth callback).
  final calendarEvents = <String, List<CalendarEvent>>{};

  /// What each Google calendar has while it is not the one picked, by its
  /// id: shown once it is.
  final calendarContents = <String, List<CalendarEvent>>{};

  /// The events added in the app, per church: they stay when the calendar goes.
  final calendarAdded = <String, Set<String>>{};

  /// Those deleted while no calendar was picked: gone from the next one too.
  final calendarDeleted = <String, Set<String>>{};

  /// The event each request to add one added, by church, person and request.
  final calendarRequests = <(String, String, String)?, String>{};

  /// Scripted: while set, reading a month's events waits for this to
  /// complete, as on a slow network. Completing it with an error fails it.
  Completer<void>? calendarEventsHeld;

  /// How many times the events to start a new one from were read.
  int pastEventsReads = 0;

  /// Scripted: reading them fails with this, as on a backend without it.
  Object? pastEventsFailure;

  /// Scripted: while set, reading them waits for this to complete.
  Completer<void>? pastEventsHeld;

  /// Scripted: while set, saving an event waits for this to complete, as
  /// on a slow network.
  Completer<void>? calendarSaveHeld;

  /// Scripted: the next event saved is saved, but its answer never arrives.
  bool calendarAnswerLost = false;

  /// Scripted: while set, picking a calendar waits for this to complete, as
  /// on a cold start.
  Completer<void>? calendarSelectHeld;

  /// Scripted: while set, disconnecting the calendar waits for this.
  Completer<void>? calendarDisconnectHeld;

  /// Scripted: while set, previewing an invite waits for this to complete,
  /// as on a slow network.
  Completer<void>? invitePreviewHeld;

  /// Scripted: while set, opening, changing or deleting a 小組 waits for
  /// this to complete, as on a slow network or a cold start. Completing it
  /// with an error fails it.
  Completer<void>? smallGroupSaveHeld;

  /// Scripted: the read of openCovers is refused, as by rules from before
  /// them.
  bool openCoversRefused = false;

  /// Scripted: while set, everyone's 不能服事的日子 are read only once this
  /// completes, as on a slow network.
  Completer<void>? unavailableReadHeld;

  /// Scripted: while set, every write waits for this to complete, as on a
  /// slow network. Completing it with an error fails them.
  Completer<void>? writeHeld;

  /// Scripted: while set, 立即發送 waits for this to complete, as the
  /// notice on its way does. Completing it with an error fails it.
  Completer<void>? webhookSendHeld;

  /// Scripted: while set, adding or taking out 家人 waits for this to
  /// complete, as on a slow network or a cold start.
  Completer<void>? familyHeld;

  /// Scripted: while set, renaming someone (renameMember, renamePending)
  /// waits for this to complete, as the backend takes seconds over a
  /// church's rosters. Completing it with an error fails it.
  Completer<void>? renameHeld;

  /// Scripted: while set, 合併 (mergePending) waits for this to complete,
  /// as it takes seconds on the real backend.
  Completer<void>? mergeHeld;

  /// Scripted: while set, the back office's stats and costs wait for this
  /// to complete, as on a slow network.
  Completer<void>? backOfficeReadsHeld;

  /// Scripted: while set, a church's members read once (ReadOnceData.members,
  /// .member, .church, .offeringSettings) wait for this to complete, as on a connection that never answers.
  Completer<void>? readOnceHeld;

  /// Scripted: while set, the back office's 設為管理員 and 取消管理員 wait
  /// for this to complete, as on a slow network or a cold start.
  Completer<void>? adminChangeHeld;

  /// Scripted: while set, an account's memberships deliver nothing until
  /// this completes, as on a slow network.
  Completer<void>? membershipsHeld;

  /// Scripted: while set, a claim makes the member, then waits for this
  /// before pointing the rosters at them and dropping the pending member,
  /// as the backend does over a slow network.
  Completer<void>? claimRepointHeld;

  /// Pending members said yes to, by church, the rosters still being
  /// pointed at whoever claimed them (the backend's claimedFrom).
  final claiming = <String, Set<String>>{};

  /// Scripted: photos used this month per church, the limit, whether the
  /// platform's budget is left, and what recognition returns.
  final photosUsed = <String, int>{};
  int photoLimit = Limits.photosPerMonth;
  bool photoPlatformOpen = true;
  List<dynamic> recognized = const [];

  /// The files each recognition was sent, in order.
  final List<List<PhotoInput>> photosSent = [];

  /// The calendar events photos are read as, beside [recognized].
  List<dynamic> recognizedEvents = const [];

  /// Scripted: photo recognition answers once this completes.
  Future<void>? recognizing;

  /// Scripted: how long photo recognition takes (the short videos).
  Duration recognizeDelay = Duration.zero;

  /// Scripted: what recognition fails with (Gemini down), the photo given back.
  Object? recognizeFailure;

  /// Set to make the next write fail, to test error handling.
  Object? failNextWrite;

  /// Simulated latency for every write.
  Duration writeDelay = Duration.zero;

  /// Scripted: how long what is listened to from now on takes to first
  /// deliver, as another church's does over a network.
  Duration readDelay = Duration.zero;

  final _changes = StreamController<void>.broadcast(sync: true);

  void notify() => _changes.add(null);

  /// A stream of [read]'s value now and after every change, without
  /// repeats. A read that throws emits the error.
  Stream<T> watch<T>(T Function() read, {bool Function(T a, T b)? equals}) {
    late StreamController<T> controller;
    StreamSubscription<void>? sub;
    var hasLast = false;
    T? last;
    Timer? first;
    void emit() {
      try {
        final value = read();
        final same = hasLast && (equals != null ? equals(last as T, value) : last == value);
        if (same) return;
        hasLast = true;
        last = value;
        controller.add(value);
      } catch (e, st) {
        hasLast = false;
        controller.addError(e, st);
      }
    }

    controller = StreamController<T>(
      onListen: () {
        void listen() => sub = _changes.stream.listen((_) => emit());
        if (readDelay == Duration.zero) {
          scheduleMicrotask(emit);
          listen();
        } else {
          first = Timer(readDelay, () {
            emit();
            listen();
          });
        }
      },
      // Not awaited: `first` would wait on it, and fake-async tests never
      // finish that future.
      onCancel: () {
        first?.cancel();
        sub?.cancel();
      },
    );
    return controller.stream;
  }

  /// When a write first left an open request unborne, by its id.
  final _swapVoidedAt = <String, DateTime>{};

  /// As functions/src/swaps.ts reopenUndone: one a change voided opens again
  /// only if put back within 復原's time; later it stays void.
  void _keepLateVoids() {
    final now = clock();
    for (final MapEntry(key: cid, value: requests) in swapRequests.entries) {
      if (!churches.containsKey(cid)) continue;
      final church = MemoryChurchData(this, cid);
      for (final r in requests.values.toList()) {
        if (!r.isOpen) continue;
        if (!church._current(r).isOpen) {
          _swapVoidedAt.putIfAbsent(r.id, () => now);
        } else if (_swapVoidedAt.remove(r.id) case final at? when now.difference(at) > swapUndoWindow) {
          requests[r.id] = r.copyWith(status: SwapStatus.voided);
        }
      }
    }
  }

  Future<void> write(void Function() change) async {
    final release = connectivity.beginWrite();
    try {
      requireNetwork();
      final uid = auth.currentUser?.uid;
      if (writeDelay > Duration.zero) await Future<void>.delayed(writeDelay);
      await writeHeld?.future;
      requireNetwork();
      if (auth.currentUser?.uid != uid) throw const CloudException(CloudErrorCode.permissionDenied);
      final failure = failNextWrite;
      if (failure != null) {
        failNextWrite = null;
        throw failure;
      }
      change();
      _keepLateVoids();
      notify();
    } finally {
      release();
    }
  }

  @override
  ChurchData church(String churchId) => MemoryChurchData(this, churchId);

  /// What pages have warmed up, oldest first. Nothing here needs starting.
  final warmedUp = <WarmUp>[];

  @override
  void warmUp(WarmUp what) => warmedUp.add(what);

  // Seeding helpers for tests and the demo.

  String addChurch(
    String name, {
    String? id,
    ChurchStatus status = ChurchStatus.active,
    ChurchTimeZone timeZone = ChurchTimeZone.fallback,
    String? country,
  }) {
    final cid = id ?? 'c${churches.length + 1}';
    churches[cid] = Church(id: cid, name: name, status: status, timeZone: timeZone, country: country);
    members[cid] = {};
    rosters[cid] = {};
    staffOrders[cid] = {};
    services[cid] = const ServiceSettings(services: [], ids: []);
    notify();
    return cid;
  }

  void addMember(String cid, Member member) {
    members[cid]![member.uid] = member;
    notify();
  }

  /// A push the backend sent [uid], in their 通知列表 (#89).
  void addNotification(String uid, NotificationItem n) {
    (notifications[uid] ??= []).add(n);
    notify();
  }

  /// A member moved from self-host who has not signed in yet, named on the
  /// rosters [rosterIds] (what a move records).
  void addPending(String cid, PendingMember pending, {List<String> rosterIds = const []}) {
    (pendingMembers[cid] ??= {})[pending.id] = pending;
    (pendingRosterIds[cid] ??= {})[pending.id] = rosterIds;
    notify();
  }

  void setServices(String cid, List<Service> list) {
    services[cid] = (services[cid] ?? const ServiceSettings(services: [])).withServices(list);
    notify();
  }

  Member? memberOf(String cid, String? uid) => uid == null ? null : members[cid]?[uid];

  bool isActiveMember(String cid, String? uid) =>
      memberOf(cid, uid) != null && churches[cid]?.status == ChurchStatus.active;

  /// The signed-in member of [cid], which must be open.
  Member requireMember(String cid) {
    final uid = auth.currentUser?.uid;
    if (!isActiveMember(cid, uid)) {
      throw const CloudException(CloudErrorCode.permissionDenied);
    }
    return memberOf(cid, uid)!;
  }

  /// The signed-in admin of [cid], which must be open.
  Member requireAdmin(String cid) {
    final me = requireMember(cid);
    if (!me.isAdmin) throw const CloudException(CloudErrorCode.permissionDenied);
    return me;
  }

  /// The caller's access to [cid], decided as functions/src/access.ts does
  /// for every function that acts in a church: a non-member is refused, a
  /// member of a closed church is told it is closed, then [allowed] decides.
  /// [anyone] lets in non-members (claiming a pending member), [allowClosed]
  /// a closed church (restoring it).
  Member? functionAccess(
    String cid, {
    bool Function(Member me)? allowed,
    bool anyone = false,
    bool allowClosed = false,
  }) {
    requireNetwork();
    final uid = auth.currentUser?.uid;
    if (uid == null) throw const CloudException(CloudErrorCode.permissionDenied);
    final church = churches[cid];
    final me = memberOf(cid, uid);
    if (anyone) {
      if (church == null) throw const CloudException(CloudErrorCode.notFound);
    } else if (me == null) {
      throw const CloudException(CloudErrorCode.permissionDenied);
    }
    if (!(church?.isActive ?? false) && !allowClosed) {
      throw const CloudException(CloudErrorCode.churchClosed);
    }
    if (allowed != null && (me == null || !allowed(me))) {
      throw const CloudException(CloudErrorCode.permissionDenied);
    }
    return me;
  }

  int _calendarRevision = 0;

  /// What each of Google's consent pages was asked for.
  final calendarConsents = <({bool takeOver, String? removing})>[];

  /// Simulates Google Calendar's OAuth callback for [cid]. Its grant having
  /// been refused, the calendar picked before is picked again, unless the
  /// account no longer [reachesPicked]. [by]: who consented.
  void connectCalendar(
    String cid, {
    String? calendarName,
    String? calendarId,
    bool reachesPicked = true,
    String? by,
  }) {
    final was = calendars[cid];
    if (calendarName == null && reachesPicked && was != null && was.needsReconnect && was.picked) {
      calendarName = was.calendarName;
      calendarId = was.calendarId;
    }
    _setCalendar(
      cid,
      CalendarSettings(
        connected: true,
        calendarName: calendarName,
        calendarId: calendarName == null ? null : (calendarId ?? 'cal-$cid'),
        connectedBy: by,
        revision: 'memory:${++_calendarRevision}',
      ),
    );
  }

  /// Simulates Google's callback once [uid] took [cid]'s calendar over, or
  /// with their account not able to edit it ([refused]).
  void takeOverCalendar(String cid, String uid, {bool refused = false}) {
    final was = calendars[cid]!;
    calendars[cid] = CalendarSettings(
      connected: true,
      calendarName: was.calendarName,
      calendarId: was.calendarId,
      connectedBy: refused ? was.connectedBy : uid,
      // Each at a time of its own, where the clock stands still too.
      takeOverRefused: refused
          ? (uid: uid, at: (was.takeOverRefused?.at ?? clock()).add(const Duration(seconds: 1)))
          : null,
      revision: refused ? was.revision : 'memory:${++_calendarRevision}',
    );
    notify();
  }

  /// Google stops honouring [cid]'s grant.
  void breakCalendar(String cid) {
    final was = calendars[cid]!;
    calendars[cid] = CalendarSettings(
      connected: true,
      needsReconnect: true,
      calendarName: was.calendarName,
      calendarId: was.calendarId,
      connectedBy: was.connectedBy,
      revision: was.revision,
    );
    notify();
  }

  /// [cid]'s calendar goes with who connected it; [gone] null as it was
  /// before 2026-12, when they were no longer an admin.
  void loseCalendarConnector(String cid, {ConnectorGone? gone}) => _setCalendar(
    cid,
    CalendarSettings(connectorLeft: true, connectorGone: gone, revision: 'memory:${++_calendarRevision}'),
  );

  /// [uid] is out of [cid]: a calendar they connected goes with them.
  void _releaseCalendar(String cid, String uid) {
    if (calendars[cid]?.connectedBy == uid) loseCalendarConnector(cid, gone: ConnectorGone.left);
  }

  /// [cid]'s calendar becomes [next]'s, or none. As calendarKeep.ts and
  /// calendarMove.ts: of the one left, what is to stay stays; of the one
  /// picked, everything is there too, but what was deleted here meanwhile.
  void _setCalendar(String cid, CalendarSettings? next) {
    final left = calendars[cid]?.calendarId;
    final id = next?.calendarId;
    if (left != id) {
      if (left != null) {
        final all = calendarEvents[cid] ?? const <CalendarEvent>[];
        calendarContents[left] = [...all];
        calendarEvents[cid] = keptEvents(cid);
      }
      if (id != null) {
        final kept = calendarEvents[cid] ?? const <CalendarEvent>[];
        final ids = {for (final e in kept) e.id, ...?calendarDeleted.remove(cid)};
        calendarEvents[cid] = [
          ...kept,
          for (final e in calendarContents.remove(id) ?? const <CalendarEvent>[])
            if (!ids.contains(e.id)) e,
        ];
      }
    }
    next == null ? calendars.remove(cid) : calendars[cid] = next;
    notify();
  }

  /// [cid]'s events we keep a copy of: those added in the app, and those with
  /// a team or a roster. A day of a series is an event of its own then, and
  /// one with only its series' team stays with the series, in Google.
  List<CalendarEvent> keptEvents(String cid) {
    final all = calendarEvents[cid] ?? const <CalendarEvent>[];
    bool kept(CalendarEvent e) {
      final roster = rosters[cid]?[Roster.idForEvent(e.id!)];
      if (roster != null && !(roster.forEvent?.cancelled ?? false)) return true;
      if (calendarAdded[cid]?.contains(e.id) ?? false) return true;
      if (e.groups.isEmpty) return false;
      if (e.recurringEventId == null) return true;
      final others = [
        for (final o in all)
          if (o.recurringEventId == e.recurringEventId && o.id != e.id) o,
      ];
      return others.isNotEmpty && !listEquals(MemoryCalendarData._seriesGroups(others), e.groups);
    }

    return [
      for (final e in all)
        if (kept(e))
          CalendarEvent(
            id: e.id,
            title: e.title,
            start: e.start,
            end: e.end,
            allDay: e.allDay,
            location: e.location,
            description: e.description,
            groups: e.groups,
          ),
    ];
  }

  int _secrets = 0;
  String newWebhookSecret() => 'whsec_memory${++_secrets}';

  int _phoneCalendars = 0;
  String newPhoneCalendar() => 'https://example.com/ical/${'demo${++_phoneCalendars}'.padRight(43, '-')}.ics';

  int _events = 0;
  String newEventId() => 'ev${++_events}';
}

/// A person's name, on a profile or a member: refused past
/// [TextLimits.profileName] as firestore.rules refuses past its guard.
void _checkName(String name) {
  if (!withinTextLimit(name, TextLimits.profileName)) throw const CloudException(CloudErrorCode.permissionDenied);
}

bool _sameList<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

final _random = Random();
const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

String _randomCode() => List.generate(
  8,
  (_) => _alphabet[_random.nextInt(_alphabet.length)],
).join();

/// Moved data in [cid] waiting for [email] becomes [uid], new to the
/// church, as a claim does (claim.ts takeWaiting); whether there was one.
bool _takeWaiting(MemoryBackend b, String cid, String uid, String email) {
  final key = email.trim().toLowerCase();
  if (key.isEmpty) return false;
  final p = b.pendingMembers[cid]?.values.where((p) => p.email.trim().toLowerCase() == key).firstOrNull;
  if (p == null) return false;
  b.members[cid]![uid] = _joined(b, cid, p, uid: uid, email: email, carry: true);
  _settlePending(b, cid, p.id, uid);
  b.notify();
  return true;
}

/// Points the rosters the move recorded for pending member [pid] at [uid]
/// instead, and drops [pid]; as functions/src/claim.ts does.
void _settlePending(MemoryBackend b, String cid, String pid, String uid) {
  b.pendingMembers[cid]!.remove(pid);
  b.pendingRosterIds[cid]?.remove(pid);
  b.claimAsks[cid]?.removeWhere((_, a) => a.pendingId == pid);
  _repointFamily(b, cid, pid, uid, b.members[cid]?[uid]?.name ?? '');
  _repointFillers(b, cid, pid, uid);
  // As moveUnavailable: their days joined with the member's own.
  final unavailable = b.unavailable[cid];
  if (unavailable?.remove(pid) case final theirs?) {
    final mine = unavailable![uid] ?? const UnavailableDays();
    final now = b.clock();
    final was = mine.updatedAt;
    unavailable[uid] = UnavailableDays(
      mine.joined(theirs, limit: Limits.unavailableSpans).spans,
      was != null && !now.isAfter(was) ? was.add(const Duration(milliseconds: 1)) : now,
    );
  }
  final rosters = b.rosters[cid]!;
  // The days the move recorded, and any they were put on since.
  for (final key in [...rosters.keys]) {
    final value = rosters[key]!;
    if (!value.duties.any((d) => d.uids.containsValue(pid))) continue;
    rosters[key] = value.copyWith(
      duties: [
        for (final d in value.duties)
          d.copyWith(uids: {for (final e in d.uids.entries) e.key: e.value == pid ? uid : e.value}),
      ],
    );
  }
}

/// 負責回報 naming pending member [pid] name [uid] instead, once (null:
/// deleted, dropped); as functions/src/attendance.ts repointFillers.
void _repointFillers(MemoryBackend b, String cid, String pid, String? uid) {
  final records = b.attendance[cid];
  if (records == null) return;
  for (final key in [...records.keys]) {
    final record = records[key]!;
    if (!record.fillers.contains(pid)) continue;
    records[key] = record.copyWith(
      fillers: {
        for (final u in record.fillers)
          if (u != pid) u else ?uid,
      }.toList(),
    );
  }
}

/// A person's name as a member doc keeps it: personName in
/// functions/src/limits.ts.
String _personName(String? name) => cutText(name ?? '', TextLimits.profileName);

/// [value] trimmed, if it is 1 to [max] characters; what `text()` in
/// functions/src/common.ts takes.
String _text(String value, int max) {
  final t = value.trim();
  if (t.isEmpty || !withinTextLimit(t, max)) throw const CloudException(CloudErrorCode.unknown);
  return t;
}

/// A church name: a name, not a web address (isWebAddress in
/// functions/src/church.ts).
String _churchName(String value) {
  final name = _text(value, TextLimits.churchName);
  if (RegExp(r'^(?:[a-z][a-z0-9+.-]*://|www\.|marthasit\.com(?:/|$))', caseSensitive: false).hasMatch(name)) {
    throw const CloudException(CloudErrorCode.unknown, reason: CloudReason.nameIsUrl);
  }
  return name;
}

/// A pending member's old permission groups as 身分 (#82), as
/// claimedGroups in functions/src/claim.ts: calendar-editors folds into
/// 行政; roster-editors alone, their 牧區's rosters in self-host, makes them
/// 負責人 of the services they are in.
List<Identity> _claimedLeads(PendingMember p) {
  if (p.groups.contains(Group.calendarEditors)) return const [OfficeIdentity()];
  if (!p.groups.contains(Group.rosterEditors)) return const [];
  return [
    for (final type in {for (final z in p.zones) z.serviceType}) ServiceLead(type),
  ];
}

/// The 小組 of church [cid] that pending member [p]'s zones name (self-host
/// kept them by name), the lowest ID of two with one name: as
/// claimedSmallGroups in functions/src/smallGroups.ts.
Set<String> _namedSmallGroups(MemoryBackend b, String cid, PendingMember p) {
  final byId = [...?b.smallGroups[cid]?.values]..sort((x, y) => x.id.compareTo(y.id));
  return {
    for (final z in p.zones)
      for (final name in z.smallGroups)
        if (name.trim().isNotEmpty)
          ?byId.where((g) => g.service == z.serviceType && g.name.trim() == name.trim()).firstOrNull?.id,
  };
}

/// [m] also holding the 身分 pending member [p] brings: those its groups
/// give, and for a 小組長 there (role leader) leading the 小組 [named]; and,
/// when [carry] (known to be them: their verified email, or an admin's
/// merge), those set on it (#107, presetIdentities in claim.ts: 管理員,
/// 牧者 and 行政 only).
Member _withClaimedLeads(Member m, PendingMember p, {Set<String> named = const {}, bool carry = false}) {
  final joined = m.withIdentities([
    ...m.identities,
    ..._claimedLeads(p),
    if (p.role == Role.leader)
      for (final id in named) SmallGroupLead(id),
    if (carry) ...p.identities.where((i) => i is AdminIdentity || i is OfficeIdentity || i is PastorIdentity),
  ]);
  // As presetPastorOff: what was taken off them comes along, but to one a
  // 牧者 already, who keeps theirs.
  return carry && !m.groups.contains(Group.pastors) && joined.groups.contains(Group.pastors)
      ? joined.copyWith(pastorOff: p.pastorOff)
      : joined;
}

/// [uid], new to church [cid], joining as pending member [p] was, signed
/// in with [email]: as claim.ts joinedMember.
Member _joined(
  MemoryBackend b,
  String cid,
  PendingMember p, {
  required String uid,
  required String email,
  required bool carry,
}) {
  final named = _namedSmallGroups(b, cid, p);
  return _withClaimedLeads(
    Member(
      uid: uid,
      name: p.name,
      email: email,
      role: p.role,
      zones: p.zones,
      smallGroups: {...named, ...p.smallGroups},
      ministryStaff: p.ministryStaff,
      mutedNotifications: p.mutedNotifications,
      joinedAt: b.clock(),
    ),
    p,
    named: named,
    carry: carry,
  );
}

/// Member [m] of church [cid] with pending member [p] merged in: as
/// claim.ts mergedMember. [carry]: as [_withClaimedLeads].
Member _merged(MemoryBackend b, String cid, Member m, PendingMember p, {required bool carry}) =>
    _absorb(m, p, named: _namedSmallGroups(b, cid, p), carry: carry);

/// [m] with the groups, zones and leads of pending member [p] added, and
/// the 小組 [named] its zones name.
Member _absorb(Member m, PendingMember p, {Set<String> named = const {}, bool carry = false}) =>
    _withClaimedLeads(m, p, named: named, carry: carry).copyWith(
      mutedNotifications: {...m.mutedNotifications, ...p.mutedNotifications},
      smallGroups: {...m.smallGroups, ...named, ...p.smallGroups},
      ministryStaff: {...m.ministryStaff, ...p.ministryStaff},
      zones: [
        for (final type in {...m.zoneTypes, for (final z in p.zones) z.serviceType})
          Zone(
            serviceType: type,
            duties: {
              for (final z in [...m.zones, ...p.zones])
                if (z.serviceType == type) ...z.duties,
            }.toList(),
            smallGroups: {
              for (final z in [...m.zones, ...p.zones])
                if (z.serviceType == type) ...z.smallGroups,
            }.toList(),
          ),
      ],
    );

/// Someone in a self-host export, [source] their user document (null when
/// it has none), as the move makes them a pending member: what
/// mapMember in functions/src/importer.ts does
/// (testdata/church_rules.json, movedMembers).
PendingMember movedMember({
  required String id,
  required String name,
  required String email,
  Map<dynamic, dynamic>? source,
}) {
  List<String> strings(Object? values) => [
    if (values is List)
      for (final value in values)
        if (value is String) value,
  ];
  final prefs = source?['notificationPrefs'];
  final muted = prefs is Map ? strings(prefs['muted']) : const <String>[];
  return PendingMember(
    id: id,
    name: name,
    email: email,
    role: source == null
        ? Role.staff
        : Role.values.where((role) => role.name == source['role']).firstOrNull ?? Role.member,
    groups: {for (final id in strings(source?['groups'])) ?Group.byId(id)},
    zones: [
      if (source?['zones'] is List)
        for (final zone in source!['zones'] as List)
          if (zone is Map && zone['serviceType'] is String)
            Zone(
              serviceType: zone['serviceType'] as String,
              duties: strings(zone['ministries']),
              smallGroups: strings(zone['smallGroups']),
            ),
    ],
    mutedNotifications: {
      for (final kind in NotificationKind.values)
        if (muted.contains(kind.name)) kind,
      if (prefs is Map && prefs['weeklyRosterReminder'] == false) NotificationKind.reminder,
    },
  );
}

/// The services a new church starts with, in its maker's language. The
/// Cloud Function seeds the same lists (functions/src/languages.ts;
/// testdata/church_rules.json).
const defaultServices = {
  AppLanguage.zhHant: [
    Service(
      id: 'sunday',
      name: '主日崇拜',
      weekdays: [DateTime.sunday],
      duties: ['司會', '敬拜', '司琴', '音控', '投影', '招待'],
      events: [
        EventTag(name: '聖餐', color: 0),
        EventTag(name: '浸禮', color: 4),
      ],
    ),
  ],
  AppLanguage.zhHans: [
    Service(
      id: 'sunday',
      name: '主日崇拜',
      weekdays: [DateTime.sunday],
      duties: ['领会', '敬拜主领', '司琴', '音控', '投影', '招待'],
      events: [
        EventTag(name: '圣餐', color: 0),
        EventTag(name: '浸礼', color: 4),
      ],
    ),
  ],
  AppLanguage.en: [
    Service(
      id: 'sunday',
      name: 'Sunday Service',
      weekdays: [DateTime.sunday],
      duties: ['Host', 'Worship Leader', 'Piano', 'Sound', 'Slides', 'Usher'],
      events: [
        EventTag(name: 'Communion', color: 0),
        EventTag(name: 'Baptism', color: 4),
      ],
    ),
  ],
  AppLanguage.ja: [
    Service(
      id: 'sunday',
      name: '主日礼拝',
      weekdays: [DateTime.sunday],
      duties: ['司会', '賛美リード', '奏楽', '音響', 'スライド', '受付'],
      events: [
        EventTag(name: '聖餐式', color: 0),
        EventTag(name: '洗礼式', color: 4),
      ],
    ),
  ],
  AppLanguage.ko: [
    Service(
      id: 'sunday',
      name: '주일예배',
      weekdays: [DateTime.sunday],
      duties: ['사회', '찬양 인도', '반주', '음향', '자막', '안내'],
      events: [
        EventTag(name: '성찬', color: 0),
        EventTag(name: '세례', color: 4),
      ],
    ),
  ],
  AppLanguage.it: [
    Service(
      id: 'sunday',
      name: 'Culto domenicale',
      weekdays: [DateTime.sunday],
      duties: ['Conduzione', 'Guida della lode', 'Pianoforte', 'Audio', 'Slide', 'Accoglienza'],
      events: [
        EventTag(name: 'Cena del Signore', color: 0),
        EventTag(name: 'Battesimo', color: 4),
      ],
    ),
  ],
  AppLanguage.de: [
    Service(
      id: 'sunday',
      name: 'Sonntagsgottesdienst',
      weekdays: [DateTime.sunday],
      duties: ['Moderation', 'Lobpreisleitung', 'Klavier', 'Ton', 'Folien', 'Begrüßung'],
      events: [
        EventTag(name: 'Abendmahl', color: 0),
        EventTag(name: 'Taufe', color: 4),
      ],
    ),
  ],
  AppLanguage.es: [
    Service(
      id: 'sunday',
      name: 'Culto del domingo',
      weekdays: [DateTime.sunday],
      duties: ['Dirección', 'Alabanza', 'Piano', 'Sonido', 'Diapositivas', 'Ujier'],
      events: [
        EventTag(name: 'Santa Cena', color: 0),
        EventTag(name: 'Bautismo', color: 4),
      ],
    ),
  ],
  AppLanguage.ptPt: [
    Service(
      id: 'sunday',
      name: 'Culto dominical',
      weekdays: [DateTime.sunday],
      duties: ['Direção', 'Louvor', 'Piano', 'Som', 'Diapositivos', 'Receção'],
      events: [
        EventTag(name: 'Ceia do Senhor', color: 0),
        EventTag(name: 'Batismo', color: 4),
      ],
    ),
  ],
};

/// Church [c] as deleting it leaves it, at [at].
Church _deleted(Church c, DateTime at) => Church(
  id: c.id,
  name: c.name,
  status: ChurchStatus.deleted,
  logoUrl: c.logoUrl,
  homeName: c.homeName,
  deletedAt: at,
  timeZone: c.timeZone,
  country: c.country,
  attendanceSince: c.attendanceSince,
  offeringSince: c.offeringSince,
);

/// A few of [p]'s duties, as functions/src/claim.ts finds them.
List<ClaimServe> _servesOfPending(MemoryBackend b, String cid, PendingMember p) {
  final names = {for (final s in b.services[cid]?.services ?? const <Service>[]) s.id: s.name};
  final today = b.churches[cid]!.timeZone.today(b.clock());
  final days = [
    for (final key in b.pendingRosterIds[cid]?[p.id] ?? const <String>[])
      if (b.rosters[cid]?[key] case final r? when r.forEvent == null)
        // A name no longer listed in the duty is no one's (rosterIdentity).
        if (r.duties.where((d) => d.uids.entries.any((e) => e.value == p.id && d.people.contains(e.key))).firstOrNull
            case final d?)
          ClaimServe(day: r.day, service: names[r.type] ?? '', duty: d.role),
  ]..sort((a, b) => a.day!.compareTo(b.day!));
  final ahead = [
    for (final s in days)
      if (!s.day!.isBefore(today)) s,
  ];
  final shown = ahead.isNotEmpty ? ahead : days.reversed.toList();
  if (shown.isNotEmpty) return shown.take(3).toList();
  return [
    for (final z in p.zones)
      for (final duty in z.duties) ClaimServe(service: names[z.serviceType] ?? '', duty: duty),
  ].take(3).toList();
}
