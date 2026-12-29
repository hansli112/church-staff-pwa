import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:shared_preferences/shared_preferences.dart';

import '../data/backend.dart';
import '../domain/church_link.dart';
import '../domain/day.dart';
import '../domain/family.dart';
import '../domain/group_colors.dart';
import '../domain/models.dart';
import '../domain/roster_news.dart';
import '../domain/schedule.dart';
import '../domain/staff.dart';
import '../domain/staff_order.dart';
import '../domain/swap.dart';
import 'current_church.dart';
import 'plan_draft.dart';
import 'shown_changes.dart';

// The calls ([ChurchCalls]) on [churchData] by name, wherever it is read.
export '../data/backend.dart' show ChurchCalls;
export 'current_church.dart';

/// Overridden in main() and in tests.
final backendProvider = Provider<Backend>(
  (ref) => throw UnimplementedError('backendProvider must be overridden'),
);

final prefsProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('prefsProvider must be overridden'),
);

/// The backend's clock: what time it is for anything that depends on it.
/// A test moves time by giving its backend a clock of its own.
final clockProvider = Provider<DateTime Function()>((ref) => ref.watch(backendProvider).clock);

/// Today in the church. Turns over at its midnight, wherever the device is.
final todayProvider = Provider<Day>((ref) {
  final timeZone = ref.watch(churchTimeZoneProvider);
  final now = ref.watch(clockProvider)();
  final today = timeZone.today(now);
  rebuildAt(ref, timeZone.instantOf(today.addDays(1).midnight), now);
  return today;
});

/// Rebuilds the provider at [at], for what changes with time alone. Wakes
/// at least daily: a browser fires a timer over 24.8 days at once.
void rebuildAt(Ref ref, DateTime at, DateTime now) {
  if (!at.isAfter(now)) return;
  final wait = at.difference(now);
  final timer = Timer(wait < const Duration(days: 1) ? wait : const Duration(days: 1), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
}

final authUserProvider = StreamProvider<AuthUser?>(
  (ref) => ref.watch(backendProvider).auth.authState(),
);

/// The signed-in uid, or null. Changes only when the account changes, not
/// when the token refreshes.
final uidProvider = Provider<String?>(
  (ref) => ref.watch(authUserProvider.select((u) => u.value?.uid)),
);

/// My profile as users/{uid} has it.
final savedProfileProvider = StreamProvider<UserProfile?>((ref) {
  final uid = ref.watch(uidProvider);
  if (uid == null) return Stream.value(null);
  return ref.watch(backendProvider).profiles.watch(uid);
});

/// My name and language as I last saved them ([saveProfile]), shown at
/// once while users/{uid} does not have them yet.
final _profileEditsProvider =
    NotifierProvider<ShownChanges<({String name, String? locale})>, Map<String, ({String name, String? locale})>>(
      ShownChanges.new,
    );

/// My profile, my name and language as I last saved them.
final profileProvider = Provider<AsyncValue<UserProfile?>>((ref) {
  final saved = ref.watch(savedProfileProvider);
  final uid = ref.watch(uidProvider);
  final edit = uid == null ? null : ref.watch(_profileEditsProvider)[uid];
  final profile = saved.value;
  if (edit == null || profile == null) return saved;
  return AsyncData(
    UserProfile(
      uid: profile.uid,
      name: edit.name,
      email: profile.email,
      locale: edit.locale,
      appLocale: profile.appLocale,
      photoAiConsent: profile.photoAiConsent,
      notificationsSeen: profile.notificationsSeen,
    ),
  );
});

/// How many of my profile saves ([saveProfile]) are on their way: they
/// count as [savingProvider].
final profileSavesProvider = NotifierProvider<_Count, int>(_Count.new);

class _Count extends Notifier<int> {
  @override
  int build() => 0;

  Future<T> during<T>(Future<T> Function() op) async {
    state++;
    try {
      return await op();
    } finally {
      if (ref.mounted) state--;
    }
  }
}

/// Reads a provider: a page's `ref.read`, or `ProviderContainer.read`, which
/// still reads once the page that asked is gone.
typedef ReadProvider = T Function<T>(ProviderListenable<T> provider);

/// Saves [profile] with my [name] and [locale], shown at once; throws
/// when refused, shown as it was again.
Future<void> saveProfile(ReadProvider read, UserProfile profile, {String? name, String? Function()? locale}) {
  final edit = (name: name ?? profile.name, locale: locale == null ? profile.locale : locale());
  final profiles = read(backendProvider).profiles;
  final saves = read(profileSavesProvider.notifier);
  return read(_profileEditsProvider.notifier).show(
    profile.uid,
    edit,
    () => saves.during(
      () => profiles.save(UserProfile(uid: profile.uid, name: edit.name, email: profile.email, locale: edit.locale)),
    ),
  );
}

/// The church name of an invite code; works signed out.
final invitedChurchProvider = FutureProvider.autoDispose.family<String, String>(
  (ref, code) => ref.watch(backendProvider).cloud.invitedChurchName(code),
);

final membershipsProvider = StreamProvider<List<Membership>>((ref) {
  // Not "no churches" while the saved session is still being restored: that
  // empty list outlived the restore and sent a reload of /rosters to the
  // welcome page.
  if (ref.watch(authUserProvider.select((u) => u.isLoading && !u.hasValue))) return const Stream.empty();
  final uid = ref.watch(uidProvider);
  if (uid == null) return Stream.value(const []);
  return ref.watch(backendProvider).memberships.watchMine(uid);
});

/// My member doc in the current church.
final meProvider = StreamProvider<Member?>((ref) {
  final data = ref.watch(churchDataProvider);
  final uid = ref.watch(uidProvider);
  if (data == null || uid == null) return Stream.value(null);
  return data.member(uid);
});

final servicesProvider = StreamProvider<ServiceSettings>(
  (ref) => openChurch(ref).services(),
);

/// The IDs of the services the church has now; none until read. What a
/// 牧者 some were taken off is asked about (MemberPowers.leadsAnyService).
final currentServiceIdsProvider = Provider<List<String>>((ref) {
  final ids = ref.watch(
    servicesProvider.select((s) => [...?s.value?.services.map((x) => x.id)].join('\u0000')),
  );
  return ids.isEmpty ? const [] : ids.split('\u0000');
});

/// The church's 事工 (#82).
final ministriesProvider = StreamProvider<MinistrySettings>((ref) => openChurch(ref).ministries());

/// The church's 小組 (#85), as it lists them (inChurchOrder): by service,
/// then in the order dragged.
/// Not those of a service deleted: they went with it.
final smallGroupsProvider = StreamProvider<List<SmallGroupDetails>>((ref) {
  // The services' order, as text: a list read anew would be another each time.
  final services = ref.watch(
    servicesProvider.select((s) => s.value == null ? null : [for (final x in s.value!.services) x.id].join('\u0000')),
  );
  final order = services?.split('\u0000');
  return openChurch(ref).smallGroups().map(
    (list) => [
      for (final g in list.inChurchOrder(order ?? const []))
        if (order == null || order.contains(g.service)) g,
    ],
  );
});

/// The church's 其他聚會 (人數統計), in the order dragged (byOrder).
final gatheringsProvider = StreamProvider<List<Gathering>>((ref) => openChurch(ref).attendance.gatherings());

/// The church's groups by name (ChurchGroups); null until they are loaded.
/// 事工 or 小組 that fail to load leave the rest.
final churchGroupsProvider = Provider<ChurchGroups?>((ref) {
  final services = ref.watch(servicesProvider).value;
  final ministries = ref.watch(ministriesProvider);
  final smallGroups = ref.watch(smallGroupsProvider);
  if (services == null ||
      ministries.isLoading && !ministries.hasValue ||
      smallGroups.isLoading && !smallGroups.hasValue) {
    return null;
  }
  return ChurchGroups(
    services: services,
    ministries: ministries.value ?? const MinistrySettings(),
    smallGroups: smallGroups.value ?? const [],
    gatherings: ref.watch(gatheringsProvider).value ?? const [],
  );
});

/// Brings [churchGroupsProvider] and what it is made of up to date, here
/// and now. Called before a page of a group just made opens: with nothing
/// left listening to them while the services changed, the page, the first
/// to read them since, would bring them up to date in its own build, where
/// Riverpod marking its scope dirty is an error (#121).
void settleChurchGroups(WidgetRef ref) => ref.read(churchGroupsProvider);

/// The colors of the church's groups (GroupColors): what an event of a
/// service, 事工 or 小組 shows, and the next free color for a new one.
/// Built from the three settings as the screen watches them.
GroupColors watchGroupColors(WidgetRef ref) => ref.watch(groupColorsProvider);

/// The colors of the church's groups, worked out once for as long as the
/// three settings stay as they are.
final groupColorsProvider = Provider<GroupColors>(
  (ref) => GroupColors(
    services: ref.watch(servicesProvider).value ?? const ServiceSettings(services: []),
    ministries: ref.watch(ministriesProvider).value ?? const MinistrySettings(),
    smallGroups: ref.watch(smallGroupsProvider).value ?? const [],
  ),
);

/// The same, read once for a write (a new group's color) rather than
/// watched: nothing is left listening to the three settings afterwards.
GroupColors readGroupColors(WidgetRef ref) => GroupColors(
  services: ref.read(servicesProvider).value ?? const ServiceSettings(services: []),
  ministries: ref.read(ministriesProvider).value ?? const MinistrySettings(),
  smallGroups: ref.read(smallGroupsProvider).value ?? const [],
);

/// What I arrange on a day of [serviceType] (Member.arranges); nothing
/// while signed out.
final arrangesProvider = Provider.family<Arranges, String>((ref, serviceType) {
  final me = ref.watch(meProvider).value;
  if (me == null) return Arranges.none;
  return me.arranges(serviceType);
});

/// [groups] as the key of [eventArrangesProvider] (value-equal).
String eventGroupsKey(Iterable<String> groups) => groups.join('\n');

/// As [arrangesProvider], on the roster of an event of the groups [key]
/// (eventGroupsKey; '' the church's) (Member.arrangesEvent).
final eventArrangesProvider = Provider.family<Arranges, String>((ref, key) {
  final me = ref.watch(meProvider).value;
  if (me == null) return Arranges.none;
  return me.arrangesEvent(key.isEmpty ? const [] : key.split('\n'));
});

/// Every roster's 備註 in the church, by roster ID.
final rosterNotesProvider = StreamProvider<Map<String, RosterNote>>((ref) => openChurch(ref).rosterNotes.watch());

/// Whether roster [id] has a 備註, for the small icon on its card.
final rosterNotedProvider = Provider.family<bool, String>(
  (ref, id) => ref.watch(rosterNotesProvider.select((n) => !(n.value?[id]?.isEmpty ?? true))),
);

/// The church link at the top of the home page, or null.
final churchLinkProvider = StreamProvider<ChurchLink?>((ref) => openChurch(ref).churchLink.watch());

/// What was last fetched from the church link's content source.
final linkContentProvider = StreamProvider<LinkContent?>((ref) => openChurch(ref).churchLink.content());

/// What the home page shows for the church link, or null when there is
/// none: the fetched content while fresh, then the fixed link.
final shownChurchLinkProvider = Provider<({String title, String body, String url})?>((ref) {
  // Watched directly so switching church marks this stale at once. Through
  // the link's streams alone, which pause while 首頁 is hidden, it would go
  // stale only when 首頁 shows again, mid-frame, and Riverpod would then
  // schedule its rebuild during a build.
  ref.watch(churchDataProvider);
  final link = ref.watch(churchLinkProvider).value;
  if (link == null) return null;
  final loaded = ref.watch(linkContentProvider);
  // Until today's content has come (or if it cannot be read), the link as
  // the admin set it; it is swapped for today's text when that arrives.
  final content = loaded.value;
  ref.watch(todayProvider);
  final now = ref.watch(clockProvider)();
  return shownChurchLink(link, content, now, ref.watch(churchTimeZoneProvider));
});

/// Saved rosters from today on, every service and event, and events'
/// rosters still on today (a retreat begun yesterday). Not an event's
/// roster cancelled with its event: the backend keeps it only for undo.
///
/// While 安排服事 is open, with what it changed and has not saved yet
/// ([planDraftProvider]), so every page it opens shows the same days.
final savedRostersProvider = StreamProvider<List<Roster>>((ref) {
  final from = ref.watch(todayProvider);
  final stored = openChurch(ref)
      .rosters(from: from)
      .map(
        (list) => [
          for (final r in list)
            if (!(r.forEvent?.cancelled ?? false)) r,
        ],
      );
  // The draft laid over each list as it comes, and again as it changes,
  // without listening anew to the backend.
  final out = StreamController<List<Roster>>();
  List<Roster>? last;
  void emit() {
    if (last case final saved?) out.add(withDraft(saved, ref.read(planDraftProvider).shown));
  }

  final sub = stored.listen((saved) {
    final days = ref.read(_storedRostersProvider.notifier);
    // Reading that may find the church has changed, which ends this one:
    // these days are not the new church's.
    if (out.isClosed) return;
    last = saved;
    days.came(saved);
    emit();
  }, onError: out.addError);
  ref.listen(planDraftProvider.select((d) => d.shown), (_, _) => emit());
  ref.onDispose(() {
    sub.cancel();
    out.close();
  });
  return out.stream;
});

/// [savedRostersProvider]'s days as the backend has them, without what
/// 安排服事 has not saved; null till they have come.
class _StoredRosters extends Notifier<List<Roster>?> {
  @override
  List<Roster>? build() {
    ref.watch(churchDataProvider);
    return null;
  }

  void came(List<Roster> rosters) => state = rosters;
}

final _storedRostersProvider = NotifierProvider<_StoredRosters, List<Roster>?>(_StoredRosters.new);

/// How many weeks back arranging looks for how many people a duty takes.
const recentWeeks = 8;

/// Saved rosters of the [recentWeeks] before today, read once a day per
/// church the first time someone arranges: how many people each duty has
/// lately had. Not an event's roster cancelled with its event.
final recentRostersProvider = FutureProvider<List<Roster>>((ref) async {
  final today = ref.watch(todayProvider);
  return [
    for (final r in await openChurch(ref).pastRosters(from: today.addDays(-7 * recentWeeks), before: today))
      if (!(r.forEvent?.cancelled ?? false)) r,
  ];
});

/// Whether I read the member list (Member.readsMembers).
final readsMembersProvider = Provider<bool>((ref) {
  final current = ref.watch(currentServiceIdsProvider);
  return ref.watch(meProvider.select((m) => m.value?.readsMembers(current) ?? false));
});

/// Everyone in the church, read once per church and shared by every
/// screen. Only for admins, 行政 and leads (Member.readsMembers); others get
/// an empty list.
final membersProvider = StreamProvider<List<Member>>((ref) {
  final canRead = ref.watch(readsMembersProvider);
  if (!canRead) return Stream.value(const []);
  return openChurch(ref).members();
});

/// Members moved from self-host who have not signed in yet. Like
/// [membersProvider], only for those who read the member list.
final pendingMembersProvider = StreamProvider<List<PendingMember>>((ref) {
  final canRead = ref.watch(readsMembersProvider);
  if (!canRead) return Stream.value(const []);
  return openChurch(ref).pendingMembers();
});

/// Everyone a roster can name (#94): the members and the 同工 without an
/// account, as [Staff] has them. Like [membersProvider], only for those
/// who read the member list.
final staffProvider = Provider<AsyncValue<Staff>>((ref) {
  final members = ref.watch(membersProvider);
  final pending = ref.watch(pendingMembersProvider).value ?? const <PendingMember>[];
  final smallGroups = ref.watch(smallGroupsProvider).value ?? const <SmallGroupDetails>[];
  return members.whenData((list) => Staff(list, pending: pending, smallGroups: smallGroups));
});

/// The IDs of those in [staffProvider] without an account: nobody to
/// notify.
final noAccountProvider = Provider<Set<String>>(
  (ref) => {for (final p in ref.watch(pendingMembersProvider).value ?? const <PendingMember>[]) p.id},
);

/// Requests to join still waiting (申請加入, #88), oldest first. Only for
/// admins.
final joinRequestsProvider = StreamProvider<List<JoinRequest>>((ref) {
  final isAdmin = ref.watch(meProvider.select((m) => m.value?.isAdmin ?? false));
  if (!isAdmin) return Stream.value(const []);
  final now = ref.watch(clockProvider);
  return openChurch(ref).joining.requests().map(
    (list) => [
      for (final r in list)
        if (r.stateAt(now()) == JoinRequestState.pending) r,
    ]..sort((a, b) => a.createdAt.compareTo(b.createdAt)),
  );
});

/// 認領申請 waiting for an answer, of members still in the church. Only
/// for admins.
final claimAsksProvider = StreamProvider<List<ClaimAsk>>((ref) {
  final isAdmin = ref.watch(meProvider.select((m) => m.value?.isAdmin ?? false));
  if (!isAdmin) return Stream.value(const []);
  return openChurch(ref).claims.asks();
});

/// What I asked: which of the 同工 without an account I say I am.
final myClaimAskProvider = StreamProvider<ClaimAsk?>((ref) {
  final uid = ref.watch(uidProvider);
  if (uid == null) return Stream.value(null);
  return openChurch(ref).claims.askOf(uid);
});

/// The 同工 without an account, for me to find myself among; asked of the
/// backend once wanted.
final claimCandidatesProvider = FutureProvider.autoDispose<List<ClaimCandidate>>(
  (ref) => openChurch(ref).claims.candidates(),
);

final staffOrderProvider = StreamProvider.family<StaffOrder, String>(
  (ref, serviceType) => openChurch(ref).staffOrder(serviceType),
);

/// The changes made in 安排服事 to [serviceType]'s days that wait for
/// 通知同工 (#90), a person and day each. Only for those who read the
/// member list.
final plannedWaitingProvider = StreamProvider.autoDispose.family<List<PlannedWait>, String>((ref, serviceType) {
  final canRead = ref.watch(readsMembersProvider);
  if (!canRead) return Stream.value(const []);
  return openChurch(ref).plannedWaiting(serviceType);
});

/// Whether I arrange any roster, and so see everyone's 不能服事的日子 (#91).
final _arrangesRostersProvider = Provider<bool>((ref) {
  final current = ref.watch(currentServiceIdsProvider);
  return ref.watch(meProvider.select((m) => m.value?.arrangesRosters(current) ?? false));
});

/// My 不能服事的日子 (#91) in the current church.
final myUnavailableDaysProvider = StreamProvider<UnavailableDays>((ref) {
  final uid = ref.watch(uidProvider);
  if (uid == null) return Stream.value(const UnavailableDays());
  return openChurch(ref).unavailable.of(uid);
});

/// What 通知同工填 (#91) asked of me, if ever, and how far I sent mine.
final unavailableAskedProvider = StreamProvider<UnavailableAsked?>((ref) {
  if (ref.watch(uidProvider) == null) return Stream.value(null);
  return openChurch(ref).unavailable.askedOfMe();
});

/// The months each sent their 不能服事的日子 for (#91), by uid: 誰填了.
/// Only for those who arrange rosters; nobody's for others.
final unavailableSentProvider = StreamProvider.autoDispose<Map<String, SentMonths>>((ref) {
  if (!ref.watch(_arrangesRostersProvider)) return Stream.value(const {});
  return openChurch(ref).unavailable.sentMonths();
});

/// 通知同工填 (#91) for a service: whom it asks ([asked], askedToFill) and
/// which months each sent theirs ([through], by uid); who can be picked
/// ([pickable], pickableFor), for 不能服事的日子.
class FillAsk {
  const FillAsk({this.asked = const [], this.pickable = const [], this.noAccount = const [], this.through = const {}});

  final List<Member> asked;
  final List<Member> pickable;

  /// Those of [pickable]'s kind without an account (沒有帳號的同工), as
  /// members: theirs are kept by whoever arranges.
  final List<Member> noAccount;
  final Map<String, SentMonths> through;

  /// 誰填了 for the months [from] to [to].
  UnavailableFill between(Day from, Day to) => whoFilled(asked, through, from: from, to: to);
}

/// 通知同工填 (#91) for [serviceType] now: whom it asks, by what I arrange,
/// and how far each sent theirs.
final fillAskProvider = Provider.autoDispose.family<FillAsk, String>((ref, serviceType) {
  final me = ref.watch(meProvider).value;
  final through = ref.watch(unavailableSentProvider).value ?? const <String, SentMonths>{};
  if (me == null) return FillAsk(through: through);
  final members = ref.watch(membersProvider).value ?? const <Member>[];
  final arranges = ref.watch(arrangesProvider(serviceType));
  final pending = ref.watch(pendingMembersProvider).value ?? const <PendingMember>[];
  final smallGroups = ref.watch(smallGroupsProvider).value ?? const <SmallGroupDetails>[];
  return FillAsk(
    asked: askedToFill(members, serviceType, arranges, me.uid),
    pickable: pickableFor(members, serviceType, arranges),
    noAccount: pickableFor([for (final p in pending) p.asMember(smallGroups)], serviceType, arranges),
    through: through,
  );
});

/// Everyone's 不能服事的日子 (#91), by uid. Only for those who arrange
/// rosters (Member.arrangesRosters); nobody's for others.
final unavailableDaysProvider = StreamProvider<Map<String, UnavailableDays>>((ref) {
  if (!ref.watch(_arrangesRostersProvider)) return Stream.value(const {});
  return openChurch(ref).unavailable.everyones();
});

/// 找人代／交換 (#92) I asked for that are still open.
final myOpenSwapRequestsProvider = StreamProvider<List<SwapRequest>>((ref) {
  if (ref.watch(uidProvider) == null) return Stream.value(const []);
  return openChurch(ref).swaps.mineOpen();
});

/// 找人代／交換 (#92) still open that ask me, by day.
final swapRequestsToMeProvider = StreamProvider<List<SwapRequest>>((ref) {
  if (ref.watch(uidProvider) == null) return Stream.value(const []);
  return openChurch(ref).swaps.toMe();
});

/// The open 找人代 I see as a lead (#267), as the backend keeps them; none
/// where the church's rules are not there yet to let me read them.
final openCoversProvider = StreamProvider<List<OpenCover>>((ref) {
  if (ref.watch(uidProvider) == null) return Stream.value(const []);
  return openChurch(ref).swaps.openCovers();
});

/// What 首頁 lists under 還沒有人接手, the soonest first
/// ([openCoversShown]).
final shownOpenCoversProvider = Provider.autoDispose<List<OpenCover>>((ref) {
  final covers = ref.watch(openCoversProvider).value ?? const <OpenCover>[];
  if (covers.isEmpty) return const [];
  return openCoversShown(
    covers,
    today: ref.watch(todayProvider),
    serviceIds: {for (final s in ref.watch(servicesProvider).value?.services ?? const <Service>[]) s.id},
    rosters: {for (final r in ref.watch(savedRostersProvider).value ?? const <Roster>[]) r.id: r},
  );
});

/// The families I am in (家人).
final myHouseholdsProvider = StreamProvider<List<Household>>((ref) {
  if (ref.watch(uidProvider) == null) return Stream.value(const []);
  return openChurch(ref).family.mine();
});

/// The families asking me in, not answered yet: on 首頁.
final familyAskingProvider = StreamProvider<List<Household>>((ref) {
  if (ref.watch(uidProvider) == null) return Stream.value(const []);
  return openChurch(ref).family.asking();
});

/// My family, without me: those in it, then those asked.
final familyProvider = Provider<List<FamilyPerson>>((ref) {
  // Watched directly, as myServicesProvider does: switching church marks
  // this stale at once, not first while a screen builds.
  ref.watch(churchDataProvider);
  final uid = ref.watch(uidProvider);
  if (uid == null) return const [];
  return familyOf(ref.watch(myHouseholdsProvider).value ?? const [], uid);
});

/// The families [id] is in, for an admin on their page.
final householdsOfProvider = StreamProvider.autoDispose.family<List<Household>, String>(
  (ref, id) => openChurch(ref).family.householdsOf(id),
);

/// Everyone in the church but me, for 加入家人.
final familyAddableProvider = FutureProvider.autoDispose<List<FamilyCandidate>>(
  (ref) => openChurch(ref).family.addable(),
);

/// Request [id] (#92), for who asked and whoever it asks.
final swapRequestProvider = StreamProvider.autoDispose.family<SwapRequest?, String>(
  (ref, id) => openChurch(ref).swaps.request(id),
);

/// The initial rolling draft horizon; saved future days are never hidden.
const rosterWeeks = 13;

/// Extends unsaved weekly drafts without writing any roster documents.
/// Rebuild on account/church changes so another church starts at 13 weeks.
class RosterWeeks extends Notifier<int> {
  RosterWeeks(this.serviceType);

  final String serviceType;

  @override
  int build() {
    ref.watch(uidProvider);
    ref.watch(churchDataProvider);
    return rosterWeeks;
  }

  void showMore() => state += rosterWeeks;
}

final rosterWeeksProvider = NotifierProvider.family<RosterWeeks, int, String>(RosterWeeks.new);

/// The saved days before today the 服事表 tab shows for one service, oldest
/// first; [reachedStart] once there are no more.
typedef EarlierDays = ({List<Roster> rosters, bool loading, bool reachedStart});

/// Goes back one saved day at a time, as asked: most want only last
/// week's. Read once, not live, since a past day is only looked at.
/// Starts over on another account, church or day.
class EarlierRosters extends Notifier<EarlierDays> {
  EarlierRosters(this.serviceType);

  final String serviceType;

  @override
  EarlierDays build() {
    ref.watch(uidProvider);
    ref.watch(churchDataProvider);
    ref.watch(todayProvider);
    return (rosters: const [], loading: false, reachedStart: false);
  }

  Future<void> showOneMore() async {
    final was = state;
    if (was.loading || was.reachedStart) return;
    final asking = (rosters: was.rosters, loading: true, reachedStart: false);
    state = asking;
    final before = was.rosters.isEmpty ? ref.read(todayProvider) : was.rosters.first.day;
    try {
      final r = await openChurch(ref).rosterBefore(serviceType: serviceType, before: before);
      // Not when it started over meanwhile.
      if (!ref.mounted || !identical(state, asking)) return;
      state = (rosters: [?r, ...was.rosters], loading: false, reachedStart: r == null);
    } catch (_) {
      // What it was asked for is gone when it started over.
      if (!ref.mounted || !identical(state, asking)) return;
      state = was;
      rethrow;
    }
  }
}

final earlierRostersProvider = NotifierProvider.family<EarlierRosters, EarlierDays, String>(EarlierRosters.new);

/// A service's roster saved for a past day, or null when nobody was
/// arranged that day: a past day opened from a link, not from the list.
final pastRosterProvider = FutureProvider.autoDispose.family<Roster?, (String, Day)>((ref, key) async {
  final (serviceType, day) = key;
  final r = await openChurch(ref).rosterBefore(serviceType: serviceType, before: day.addDays(1));
  return r?.day == day ? r : null;
});

/// The rosters of one service to show: saved days plus drafts for the
/// other weeks. Computed here, not in build, and only when its inputs
/// change.
final serviceRostersProvider = Provider.family<AsyncValue<List<Roster>>, String>((ref, serviceType) {
  final settings = ref.watch(servicesProvider);
  final saved = ref.watch(savedRostersProvider);
  final today = ref.watch(todayProvider);
  if (settings.hasError) {
    return AsyncError(settings.error!, settings.stackTrace!);
  }
  if (saved.hasError) return AsyncError(saved.error!, saved.stackTrace!);
  final service = settings.value?.byId(serviceType);
  final rosters = saved.value;
  if (service == null || rosters == null) return const AsyncLoading();
  return AsyncData(
    upcomingRosters(
      service: service,
      saved: rosters,
      from: today,
      weeks: ref.watch(rosterWeeksProvider(serviceType)),
    ),
  );
});

/// The days I serve, soonest first.
final myServicesProvider = Provider<AsyncValue<List<MyService>>>((ref) {
  // Watched directly so switching church marks this stale at once. Through
  // the saved rosters alone, it would go stale only when a newly built 首頁
  // (after joining or picking a church from an invite) first reads it, and
  // Riverpod would then schedule its rebuild during a build.
  ref.watch(churchDataProvider);
  final saved = ref.watch(savedRostersProvider);
  final settings = ref.watch(servicesProvider);
  final uid = ref.watch(uidProvider);
  if (saved.hasError) return AsyncError(saved.error!, saved.stackTrace!);
  if (settings.hasError) return AsyncError(settings.error!, settings.stackTrace!);
  final rosters = saved.value;
  final services = settings.value;
  if (rosters == null || services == null || uid == null) return const AsyncLoading();
  // Not a deleted service's: its rosters stay saved, out of sight.
  return AsyncData(
    myServices(
      rosters.where(services.shows),
      uid: uid,
      smallGroups: ref.watch(mySmallGroupsProvider),
    ),
  );
});

/// The 小組 I am in, by id: a duty given to one is mine too (服事交給小組).
final mySmallGroupsProvider = Provider<Set<String>>((ref) {
  final ids = ref.watch(meProvider.select((m) => (m.value?.smallGroups.toList()?..sort())?.join('\u0000')));
  return ids == null || ids.isEmpty ? const {} : ids.split('\u0000').toSet();
});

/// [myServicesProvider]'s days with my family's (家人), soonest first.
final servingWithFamilyProvider = Provider<AsyncValue<List<FamilyServing>>>(
  (ref) => _servingWithFamily(ref, ref.watch(savedRostersProvider)),
);

/// The same as saved, without what 安排服事 has not saved yet: for what
/// shows outside the app.
final storedServingWithFamilyProvider = Provider<AsyncValue<List<FamilyServing>>>((ref) {
  // What brings them.
  ref.listen(savedRostersProvider, (_, _) {});
  final stored = ref.watch(_storedRostersProvider);
  return _servingWithFamily(ref, stored == null ? const AsyncLoading() : AsyncData(stored));
});

AsyncValue<List<FamilyServing>> _servingWithFamily(Ref ref, AsyncValue<List<Roster>> saved) {
  ref.watch(churchDataProvider);
  final settings = ref.watch(servicesProvider);
  final uid = ref.watch(uidProvider);
  final family = ref.watch(familyProvider);
  if (saved.hasError) return AsyncError(saved.error!, saved.stackTrace!);
  if (settings.hasError) return AsyncError(settings.error!, settings.stackTrace!);
  final rosters = saved.value;
  final services = settings.value;
  if (rosters == null || services == null || uid == null) return const AsyncLoading();
  return AsyncData(
    servingWithFamily(
      rosters.where(services.shows),
      me: uid,
      family: family,
      mySmallGroups: ref.watch(mySmallGroupsProvider),
    ),
  );
}

/// Where the app is, which decides the screen the router shows.
enum AppStage {
  loading,
  signedOut,

  /// Signed up with email and password, the email not verified yet: only
  /// verifying it, signing out or deleting the account (AuthUser.mustVerify).
  unverified,
  noChurch,
  churchClosed,
  ready,
}

final appStageProvider = Provider<AppStage>((ref) {
  final user = ref.watch(authUserProvider);
  if (user.isLoading && !user.hasValue) return AppStage.loading;
  if (user.value == null) return AppStage.signedOut;
  if (user.value!.mustVerify) return AppStage.unverified;
  final memberships = ref.watch(membershipsProvider);
  if (!memberships.hasValue) {
    if (memberships.hasError) return AppStage.noChurch;
    ref.watch(churchWarmUpProvider);
    return AppStage.loading;
  }
  // Just signed in, and holding the none from while signed out: the new
  // account's are still coming in. Welcome flashed on a first sign-in.
  if (memberships.isLoading && !memberships.hasError && memberships.value!.isEmpty) return AppStage.loading;
  if (memberships.value!.isEmpty) return AppStage.noChurch;
  // Which of them to open is still being worked out (currentChurchIdProvider).
  if (ref.watch(currentChurchIdProvider) == null) return AppStage.loading;
  final church = ref.watch(churchProvider);
  // Still coming in, and holding the null from before there was a church.
  if (church.isLoading && !church.hasError && church.value == null) return AppStage.loading;
  if (!church.hasValue) {
    return church.hasError ? AppStage.churchClosed : AppStage.loading;
  }
  final c = church.value;
  if (c == null || !c.isActive) return AppStage.churchClosed;
  return AppStage.ready;
});

/// The web build (PWA) rather than a store app. Overridden in tests.
final isWebProvider = Provider<bool>((ref) => kIsWeb);

/// The demo's web build stands in for the Android app on Google Play's
/// screenshots: DEMO_NO_REFRESH leaves out 重新整理, which the app has not
/// (main.dart).
final hideRefreshProvider = Provider<bool>((ref) => false);

/// Whether I am the platform operator (custom claim, checked again by every
/// back-office function).
final isOperatorProvider = FutureProvider<bool>((ref) async {
  if (ref.watch(uidProvider) == null) return false;
  return ref.watch(backendProvider).auth.isOperator();
});
