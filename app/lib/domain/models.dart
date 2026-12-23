/// Plain data types shared by the repositories, the state layer and the UI.
///
/// Nothing here imports Firebase: IDs are strings and times are [DateTime] or
/// [Day], so the data layer can move off Firestore without touching callers
/// (docs/design.md, 遷移預留).
library;

import 'package:flutter/foundation.dart';

import 'church_time.dart';
import 'day.dart';
import 'holidays.dart';
import 'identities.dart';
import 'limits.dart';
import 'offering.dart';
import 'text.dart';

export 'church_time.dart' show ChurchTimeZone;
export 'attendance.dart';
export 'attendance_fillers.dart';
export 'church_groups.dart';
export 'identities.dart';
export 'unavailable.dart';

part 'powers.dart';

enum ChurchStatus { active, suspended, deleted }

@immutable
class Church {
  const Church({
    required this.id,
    required this.name,
    this.status = ChurchStatus.active,
    this.logoUrl,
    bool? hasLogo,
    this.homeName,
    this.deletedAt,
    this.timeZone = ChurchTimeZone.fallback,
    this.attendanceSince,
    this.offeringSince,
    this.takesJoinRequests = true,
    this.country,
  }) : hasLogo = hasLogo ?? logoUrl != null;

  final String id;
  final String name;
  final ChurchStatus status;

  /// Download URL of the 512px logo, or null when the church has none or
  /// it is still being looked up.
  final String? logoUrl;

  /// Whether the church has a logo, known before its [logoUrl] is: room is
  /// kept for it, and 開始使用 does not ask for one.
  final bool hasLogo;

  /// 主畫面名稱: the shorter name under the home-screen icon, or null to use
  /// [name].
  final String? homeName;
  final DateTime? deletedAt;

  /// Its time zone: its today, its reminders' evening and every time shown
  /// go by it (#73).
  final ChurchTimeZone timeZone;

  /// 回報人數 (#85): on since this day, which no meeting before is asked
  /// for; null while off.
  final Day? attendanceSince;

  /// 奉獻統計 (#135): on since this day; null while off.
  final Day? offeringSince;

  /// Whether someone with its church URL may ask to join (申請加入, #88);
  /// its admin can turn that off.
  final bool takesJoinRequests;

  /// 國家或地區: a [HolidayCountry.code] or [HolidayCountry.other], its
  /// admin's pick or its maker's phone's; null when neither.
  final String? country;

  /// Whose national holidays its calendar shows: its [country]'s, else, with
  /// none picked, its time zone's; null for none.
  HolidayCountry? get holidayCountry =>
      country == null ? HolidayCountry.ofTimeZone(timeZone) : HolidayCountry.byCode(country);

  /// Past this many characters some phones cut the home-screen name off;
  /// the most it may have is `TextLimits.homeName`.
  static const homeNameSafeLength = 6;

  /// How long a church its admin deleted can be restored (RESTORE_DAYS in
  /// functions/src/church.ts).
  static const restoreWindow = Duration(days: 30);

  bool get isActive => status == ChurchStatus.active;

  /// The last moment its admin can restore it; null unless deleted.
  DateTime? get restorableUntil => status == ChurchStatus.deleted ? deletedAt?.add(restoreWindow) : null;

  Church copyWith({
    String? name,
    ChurchStatus? status,
    String? logoUrl,
    bool? hasLogo,
    String? Function()? homeName,
    ChurchTimeZone? timeZone,
    Day? Function()? attendanceSince,
    Day? Function()? offeringSince,
    bool? takesJoinRequests,
    String? country,
  }) => Church(
    id: id,
    name: name ?? this.name,
    status: status ?? this.status,
    logoUrl: logoUrl ?? this.logoUrl,
    hasLogo: hasLogo ?? (logoUrl != null || this.hasLogo),
    homeName: homeName == null ? this.homeName : homeName(),
    deletedAt: deletedAt,
    timeZone: timeZone ?? this.timeZone,
    attendanceSince: attendanceSince == null ? this.attendanceSince : attendanceSince(),
    offeringSince: offeringSince == null ? this.offeringSince : offeringSince(),
    takesJoinRequests: takesJoinRequests ?? this.takesJoinRequests,
    country: country ?? this.country,
  );
}

/// Who someone is in a church. Only [admin] carries permissions; the rest
/// are labels.
enum Role { admin, leader, staff, member }

/// Edit permissions, orthogonal to [Role]. An admin holds all of them.
/// 行政 is [rosterEditors] and [calendarEditors]; a 牧者 [pastors]: the
/// 負責人 of every service, those made later too, but those taken off them
/// ([Member.pastorOff], 2026-12-22).
enum Group {
  rosterEditors('roster-editors'),
  calendarEditors('calendar-editors'),
  pastors('pastors');

  const Group(this.id);

  /// The string stored in Firestore and checked by firestore.rules.
  final String id;

  static Group? byId(String id) {
    for (final group in values) {
      if (group.id == id) return group;
    }
    return null;
  }
}

/// The duties a member can serve in one service.
///
/// A roster editor may only edit the services they hold a zone in.
@immutable
class Zone {
  const Zone({required this.serviceType, this.duties = const [], this.smallGroups = const []});

  final String serviceType;
  final List<String> duties;

  /// Plain member data within this 牧區, unrelated to permission [Group].
  final List<String> smallGroups;

  Zone copyWith({List<String>? duties, List<String>? smallGroups}) => Zone(
    serviceType: serviceType,
    duties: duties ?? this.duties,
    smallGroups: smallGroups ?? this.smallGroups,
  );

  @override
  bool operator ==(Object other) =>
      other is Zone &&
      other.serviceType == serviceType &&
      listEquals(other.duties, duties) &&
      listEquals(other.smallGroups, smallGroups);

  @override
  int get hashCode => Object.hash(serviceType, Object.hashAll(duties), Object.hashAll(smallGroups));
}

/// Kinds of push notification a member can turn off per church.
/// [rosterOversight] is what who oversees a roster hears (admins, 行政, the
/// service's 負責人 and 牧者, the duty's 負責人): its 服事表異動, a
/// 找人代／交換 on it, someone on it leaving; not yet a switch in 設定 → 通知.
/// [event] is a ministry's new or cancelled event, to its 同工 (2026-12-06).
/// [calendar] is to admins: Google refused the church's calendar link, so it
/// has to be connected again (#122c); not a switch in 設定 → 通知.
enum NotificationKind {
  reminder,
  rosterChange,
  memberLeft,
  attendance,
  joinRequest,
  identity,
  swap,
  memberJoined,
  family,
  rosterOversight,
  event,
  calendar,
  offering,
}

/// When a member is reminded of their duties: Monday of the week's duties
/// (Monday to Sunday), some days before each ([ReminderDays]; the name is
/// from when it was the day before), or both. Matches ReminderTiming in
/// functions/src/notifications.ts.
enum ReminderTiming {
  weekly,
  dayBefore,
  both;

  /// The two choices, either or both on.
  bool get onMonday => this != dayBefore;
  bool get daysBefore => this != weekly;

  /// With [onMonday] or [daysBefore] turned as given; null when that leaves
  /// neither on.
  ReminderTiming? turned({bool? onMonday, bool? daysBefore}) {
    final monday = onMonday ?? this.onMonday;
    final before = daysBefore ?? this.daysBefore;
    return monday && before ? both : (monday ? weekly : (before ? dayBefore : null));
  }
}

/// The hours a member may be reminded at, on the church's clock, and the
/// one unless they pick another. Matches REMINDER_HOURS in
/// functions/src/notifications.ts and firestore.rules; webhookSave's
/// 每週服事表 hour is held to it by testdata/callables.json.
abstract final class ReminderHours {
  static const first = 6;
  static const last = 22;
  static const usual = 19;

  static bool valid(Object? hour) => hour is int && hour >= first && hour <= last;
}

/// The hours 什麼時候送通知 may go at: every hour of the church's day, since
/// what takes a webhook is mostly a system, not someone asleep. Matches
/// DIGEST_HOURS in functions/src/webhook.ts; testdata/callables.json
/// (webhookSave) has the rows at both ends.
abstract final class DigestHours {
  static const first = 0;
  static const last = 23;

  static bool valid(Object? hour) => hour is int && hour >= first && hour <= last;
}

/// How many days before a duty a member may be reminded, and the number
/// unless they pick another. Matches REMINDER_DAYS in
/// functions/src/notifications.ts and firestore.rules.
abstract final class ReminderDays {
  static const first = 1;
  static const last = 14;
  static const usual = 1;

  static bool valid(Object? days) => days is int && days >= first && days <= last;

  /// [text] as typed, or null when it is no number from [first] to [last].
  static int? parse(String text) => switch (int.tryParse(text.trim())) {
    final int d when valid(d) => d,
    _ => null,
  };
}

@immutable
class Member {
  const Member({
    required this.uid,
    required this.name,
    this.email = '',
    this.role = Role.staff,
    this.groups = const {},
    this.zones = const [],
    this._identities = const [],
    this.pastorOff = const [],
    this.smallGroups = const {},
    this.ministryStaff = const {},
    this.mutedNotifications = const {},
    this.reminderTiming = ReminderTiming.weekly,
    this.reminderHour = ReminderHours.usual,
    this.reminderDays = ReminderDays.usual,
    this.joinedAt,
  });

  final String uid;
  final String name;
  final String email;
  final Role role;
  final Set<Group> groups;
  final List<Zone> zones;
  final List<Identity> _identities;

  /// The services an admin took off this 牧者 (`pastorOff`, 2026-12-22):
  /// they lead every other one, those made later too. Nothing for an admin,
  /// nor without the pastors group. A deleted service stays on it.
  final List<String> pastorOff;

  /// The 小組 this member is one of (#85).
  final Set<String> smallGroups;

  /// The 事工 this member is a 同工 of (2026-12-06), as `ministryStaff`.
  final Set<String> ministryStaff;
  final Set<NotificationKind> mutedNotifications;
  final ReminderTiming reminderTiming;

  /// The hour reminders come at ([ReminderHours]), on the church's clock.
  final int reminderHour;

  /// How many days before a duty the days-before reminder comes ([ReminderDays]).
  final int reminderDays;
  final DateTime? joinedAt;

  /// 管理員: role admin, as the rules read it.
  bool get isAdmin => role == Role.admin;

  /// Their 身分 (#82), with what the rules grant them shown as one when no
  /// stored one says so: an admin is 管理員, the old permission groups
  /// 行政, the pastors group a whole church's 牧者 (a member doc from
  /// before them, or one an older backend made an admin of;
  /// testdata/church_rules.json, memberIdentities).
  List<Identity> get identities => [
    if (isAdmin && !_identities.any((i) => i.makesAdmin)) const AdminIdentity(),
    if (!isAdmin &&
        (groups.contains(Group.rosterEditors) || groups.contains(Group.calendarEditors)) &&
        !_identities.contains(const OfficeIdentity()))
      const OfficeIdentity(),
    ..._identities,
    if (groups.contains(Group.pastors) && !_identities.contains(const PastorIdentity(null))) const PastorIdentity(null),
  ];

  /// The services they lead, as 負責人 or 牧者; stored as `leadTypes` for
  /// the security rules.
  List<String> get leadTypes => [
    ...{
      for (final i in identities)
        ...switch (i) {
          ServiceLead(:final service) => [service],
          PastorIdentity(:final services?) => services,
          _ => const <String>[],
        },
    },
  ];

  /// The 事工 they lead; stored as `leadMinistries`.
  List<String> get leadMinistries => [
    ...{
      for (final i in identities)
        if (i case MinistryLead(:final ministry)) ministry,
    },
  ];

  /// The 小組 they lead as 小組長 (#85); stored as `leadSmallGroups`.
  List<String> get leadSmallGroups => [
    ...{
      for (final i in identities)
        if (i case SmallGroupLead(:final smallGroup)) smallGroup,
    },
  ];

  /// The duties they lead as their 負責人, `<service>/<duty>`; stored as
  /// `leadDuties`.
  List<String> get leadDuties => [
    ...{
      for (final i in identities)
        if (i case DutyLead(:final key)) key,
    },
  ];

  /// A whole church's 牧者 and neither 管理員 nor 行政: who hears of every
  /// service's 服事表異動 only once they turn it on (2026-12-01;
  /// functions/src/identities.ts pastorOnly).
  bool get pastorOnly => groups.contains(Group.pastors) && !isAdmin && !groups.contains(Group.rosterEditors);

  /// Whether they may upload a file to a 備註: whoever arranges some roster
  /// (storage.rules arrangesSome, which includes 小組長; saveRosterNote
  /// then checks they arrange that roster).
  bool get uploadsNoteFiles =>
      isAdmin ||
      groups.contains(Group.rosterEditors) ||
      groups.contains(Group.pastors) ||
      leadTypes.isNotEmpty ||
      leadMinistries.isNotEmpty ||
      leadSmallGroups.isNotEmpty ||
      leadDuties.isNotEmpty;

  /// This member holding [next] as their 身分, with what the rules and
  /// older apps read set to match: 管理員 is role admin, 行政 the two
  /// permission groups, a whole church's 牧者 the pastors group. One made
  /// the 負責人 of a 聚會, 事工 or 小組 they did not lead before is one of
  /// its 同工 too (2026-12-08; functions/src/identities.ts leadStaff): not
  /// put back when taken out of them while leading, nor taken out when
  /// 負責人 is taken away. A new 服事項目 負責人 is on its list, a 同工 of
  /// the service too. A 牧者 is made none. One made a 牧者 anew leads every
  /// service again, whatever was taken off them before ([pastorOff]).
  Member withIdentities(List<Identity> next) {
    final admin = next.any((i) => i.makesAdmin);
    final fresh = {
      for (final i in next)
        if (!identities.contains(i)) i,
    };
    final led = [...zones];
    for (final i in fresh) {
      final (service, duty) = switch (i) {
        ServiceLead() => (i.service, null),
        DutyLead() => (i.service, i.duty),
        _ => (null, null),
      };
      if (service == null) continue;
      final at = led.indexWhere((z) => z.serviceType == service);
      if (at < 0) {
        led.add(Zone(serviceType: service, duties: [?duty]));
      } else if (duty != null && !led[at].duties.contains(duty)) {
        led[at] = led[at].copyWith(duties: [...led[at].duties, duty]);
      }
    }
    return Member(
      uid: uid,
      name: name,
      email: email,
      role: admin ? Role.admin : (role == Role.admin ? Role.staff : role),
      groups: {
        if (next.contains(const OfficeIdentity())) ...{Group.rosterEditors, Group.calendarEditors},
        if (next.contains(const PastorIdentity(null))) Group.pastors,
      },
      zones: led,
      identities: [
        ...{...next},
      ],
      pastorOff: next.any((i) => i is PastorIdentity) && !identities.any((i) => i is PastorIdentity)
          ? const []
          : pastorOff,
      smallGroups: {
        ...smallGroups,
        for (final i in fresh)
          if (i is SmallGroupLead) i.smallGroup,
      },
      ministryStaff: {
        ...ministryStaff,
        for (final i in fresh)
          if (i is MinistryLead) i.ministry,
      },
      mutedNotifications: mutedNotifications,
      reminderTiming: reminderTiming,
      reminderHour: reminderHour,
      reminderDays: reminderDays,
      joinedAt: joinedAt,
    );
  }

  /// The service types this member holds a zone in, in zone order. Stored
  /// as `zoneTypes` because the security rules cannot look inside [zones].
  List<String> get zoneTypes => [
    for (final type in {for (final zone in zones) zone.serviceType}) type,
  ];

  /// The services of [services] the 服事表 tab shows this member: the 牧區
  /// they belong to and the services they lead, or all of them for admins
  /// and 行政. Only tidies the tab; every member may still read every
  /// roster.
  List<Service> rosterServices(List<Service> services) {
    if (seesAllServices) return services;
    final mine = {
      ...zoneTypes,
      ...leadTypes,
      for (final s in services)
        if (pastorOf(s.id)) s.id,
      for (final i in identities)
        if (i case DutyLead(:final service)) service,
    };
    return [
      for (final s in services)
        if (mine.contains(s.id)) s,
    ];
  }

  /// Whether the 服事表 tab, showing [services], is empty for this member
  /// until an admin puts them in a 牧區: they are in none of them.
  bool waitsForZone(List<Service> services) => services.isNotEmpty && rosterServices(services).isEmpty;

  /// Whether [other] has the same of what an admin sets on a member: name,
  /// role, groups and 牧區. The member's own notification settings are not
  /// part of it.
  bool sameAdminFields(Member other) =>
      uid == other.uid &&
      name == other.name &&
      role == other.role &&
      setEquals(groups, other.groups) &&
      listEquals(zones, other.zones) &&
      listEquals(identities, other.identities) &&
      listEquals(pastorOff, other.pastorOff) &&
      setEquals(smallGroups, other.smallGroups) &&
      setEquals(ministryStaff, other.ministryStaff);

  /// Whether this member is a 同工 of [group]: of the service, the 事工 or
  /// the 小組.
  bool isIn(ChurchGroup group) => switch (group) {
    ServiceGroup(:final id) => zoneTypes.contains(id),
    SmallGroup(:final id) => smallGroups.contains(id),
    MinistryGroup(:final id) => ministryStaff.contains(id),
    GatheringGroup() => false,
  };

  /// This member added to [group] ([member] true; a service with [duties]
  /// and [smallGroups]) or taken out, as setGroupMember writes it.
  Member inGroupAs(
    ChurchGroup group, {
    required bool member,
    List<String> duties = const [],
    List<String> smallGroups = const [],
  }) => switch (group) {
    ServiceGroup(:final id) => copyWith(
      zones: [
        for (final z in zones)
          if (z.serviceType != id) z,
        if (member)
          zones.where((z) => z.serviceType == id).firstOrNull ??
              Zone(serviceType: id, duties: duties, smallGroups: smallGroups),
      ],
    ),
    MinistryGroup(:final id) => copyWith(
      ministryStaff: member ? {...ministryStaff, id} : ({...ministryStaff}..remove(id)),
    ),
    GatheringGroup() => this,
    // Their own 小組, not [smallGroups] (what one new to a service is in there).
    SmallGroup(:final id) => copyWith(
      smallGroups: member ? {...this.smallGroups, id} : ({...this.smallGroups}..remove(id)),
    ),
  };

  /// This member as 小組長 of 小組 [id] or not, as editSmallGroup writes it;
  /// themself when already so.
  Member withSmallGroupLead(String id, {required bool lead}) => leadSmallGroups.contains(id) == lead
      ? this
      : withIdentities([
          for (final i in identities)
            if (i != SmallGroupLead(id)) i,
          if (lead) SmallGroupLead(id),
        ]);

  /// This member, a 牧者, leading [service] or not, as setServicePastor
  /// writes it (functions/src/servicePastors.ts, servicePastorWrite): taken
  /// off it, no 負責人 of it either; given it back, its 負責人 too only with
  /// [lead] (復原). One of given services, as an older app wrote them, is
  /// made the one kind leading the same, of [ids], every service the church
  /// has or had. Themself when no 牧者.
  Member asServicePastor(String service, {required bool leads, bool lead = false, required Iterable<String> ids}) {
    final held = identities;
    final pastors = held.whereType<PastorIdentity>().toList();
    if (pastors.isEmpty) return this;
    final given = [for (final p in pastors) ...?p.services];
    final off = {
      ...given.isEmpty || groups.contains(Group.pastors) ? pastorOff : ids,
    }.where((s) => !given.contains(s) && s != service);
    final wasLead = held.contains(ServiceLead(service));
    final next = [
      if (!held.contains(const PastorIdentity(null))) const PastorIdentity(null),
      for (final i in held)
        if (i != ServiceLead(service) && (i is! PastorIdentity || i.wholeChurch)) i,
      if (leads && (lead || wasLead)) ServiceLead(service),
    ];
    return copyWith(
      identities: next,
      groups: {...groups, Group.pastors},
      pastorOff: [...off, if (!leads) service],
    );
  }

  /// Whether this member is set up to serve [duty] in [serviceType].
  bool serves(String serviceType, String duty) => zones.any(
    (zone) => zone.serviceType == serviceType && zone.duties.contains(duty),
  );

  /// This member with [duty] added to their zone for [serviceType].
  Member withDuty(String serviceType, String duty) {
    if (serves(serviceType, duty)) return this;
    var found = false;
    final next = [
      for (final zone in zones)
        if (zone.serviceType == serviceType)
          () {
            found = true;
            return zone.copyWith(duties: [...zone.duties, duty]);
          }()
        else
          zone,
    ];
    if (!found) next.add(Zone(serviceType: serviceType, duties: [duty]));
    return copyWith(zones: next);
  }

  /// Without [duty] in [serviceType]; still in that 牧區.
  Member withoutDuty(String serviceType, String duty) {
    if (!serves(serviceType, duty)) return this;
    return copyWith(
      zones: [
        for (final zone in zones)
          zone.serviceType == serviceType
              ? zone.copyWith(
                  duties: [
                    for (final d in zone.duties)
                      if (d != duty) d,
                  ],
                )
              : zone,
      ],
    );
  }

  Member copyWith({
    String? name,
    Role? role,
    Set<Group>? groups,
    List<Zone>? zones,
    List<Identity>? identities,
    List<String>? pastorOff,
    Set<String>? smallGroups,
    Set<String>? ministryStaff,
    Set<NotificationKind>? mutedNotifications,
    ReminderTiming? reminderTiming,
    int? reminderHour,
    int? reminderDays,
  }) => Member(
    uid: uid,
    name: name ?? this.name,
    email: email,
    role: role ?? this.role,
    groups: groups ?? this.groups,
    zones: zones ?? this.zones,
    identities: identities ?? _identities,
    pastorOff: pastorOff ?? this.pastorOff,
    smallGroups: smallGroups ?? this.smallGroups,
    ministryStaff: ministryStaff ?? this.ministryStaff,
    mutedNotifications: mutedNotifications ?? this.mutedNotifications,
    reminderTiming: reminderTiming ?? this.reminderTiming,
    reminderHour: reminderHour ?? this.reminderHour,
    reminderDays: reminderDays ?? this.reminderDays,
    joinedAt: joinedAt,
  );
}

/// A colored label on one day's roster: 聖餐, 浸禮, 特會… One with no
/// color is the day's 每週主題: words under its date, not a tag.
@immutable
class EventTag {
  const EventTag({required this.name, required this.color});

  final String name;

  /// One of [EventColors]; stored as its index so dark mode can pick its own
  /// shade. Null: a 每週主題, only ever on one day, never a service's.
  final int? color;

  bool get isTheme => color == null;

  @override
  bool operator ==(Object other) => other is EventTag && other.name == name && other.color == color;

  @override
  int get hashCode => Object.hash(name, color);
}

/// A day's 特別活動 with its 每週主題 first, the rest in their saved order.
List<EventTag> themesFirst(Iterable<EventTag> events) => [
  for (final e in events)
    if (e.isTheme) e,
  for (final e in events)
    if (!e.isTheme) e,
];

/// The words of [events]' 每週主題: empty for none; two, as an older day
/// may have, on one line.
String themeOf(Iterable<EventTag> events) => [
  for (final e in events)
    if (e.isTheme) e.name,
].join(' · ');

/// [events] with [theme] (trimmed) as the day's 每週主題, the only one and
/// first; empty takes it off. The 特別活動 stay as they were.
List<EventTag> withTheme(Iterable<EventTag> events, String theme) {
  final name = theme.trim();
  return [
    if (name.isNotEmpty) EventTag(name: name, color: null),
    for (final e in events)
      if (!e.isTheme) e,
  ];
}

/// Whether [after] is [before] with duty [from] renamed [to] in place and
/// nothing else changed: what functions/src/serviceSettings.ts takes
/// (testdata/church_rules.json, dutyRename).
bool validDutyRename({
  required List<String> before,
  required List<String> after,
  required String from,
  required String to,
}) =>
    from != to &&
    before.contains(from) &&
    !before.contains(to) &&
    listEquals(after, [for (final d in before) d == from ? to : d]);

/// One kind of gathering, e.g. 主日崇拜 on Sundays.
@immutable
class Service {
  const Service({
    required this.id,
    required this.name,
    required this.weekdays,
    this.every = 1,
    this.startsOn,
    this.monthWeeks = const [],
    this.duties = const [],
    this.events = const [],
    this.manyDuties,
    this.color,
  });

  /// Stable ID. Never reused, never deleted (settings/services `ids`).
  final String id;
  final String name;

  /// The days it meets, 1 = Monday … 7 = Sunday: at least one, in that
  /// order. Each has its own roster (晨更 週一到週五).
  final List<int> weekdays;

  /// On its one weekday: every week (1), or every other (2), counted from
  /// [startsOn], a day it meets; or, with [monthWeeks] (1–4), those weeks
  /// of each month (第 1、3 個週五). One on several weekdays meets every
  /// week. Its 聚會時間, as a 小組's (MeetingTime).
  final int every;
  final Day? startsOn;
  final List<int> monthWeeks;

  /// Whether it meets on [day]: what its drafts are made for.
  bool meetsOn(Day day) => weekdays.contains(day.weekday) && onMeetingWeeks(weeks, day);

  /// Which weeks it meets on its weekdays.
  MeetingWeeks get weeks => (every: every, startsOn: startsOn, monthWeeks: monthWeeks);

  /// Whether it meets on fewer weeks than every one: older apps, which
  /// know only its weekdays, would lose that.
  bool get repeats => monthWeeks.isNotEmpty || every == 2;

  /// The roster template: duties a new roster starts with, in order.
  final List<String> duties;

  /// Common special-event tags offered when editing this service's rosters.
  final List<EventTag> events;

  /// The duties that take several people (多人服事): picked in a list
  /// of ticks; for the rest, one tap puts someone in place of whoever was.
  /// Null until an admin first sets one: until then each duty goes by
  /// whether it had two people in the last weeks
  /// (RosterActions.takesOnePerson).
  final List<String>? manyDuties;

  /// Its color, an index of `EventColors` (2026-12-11): what its events and
  /// its 小組's show on the calendar. Null for one made before colors:
  /// [GroupColors.colorOfService] gives it a stable one.
  final int? color;

  Service copyWith({
    String? name,
    List<int>? weekdays,
    List<String>? duties,
    List<EventTag>? events,
    List<String>? manyDuties,
    int? color,
  }) => Service(
    id: id,
    name: name ?? this.name,
    weekdays: const [],
    duties: duties ?? this.duties,
    events: events ?? this.events,
    manyDuties: manyDuties ?? this.manyDuties,
    color: color ?? this.color,
  ).meetingOn(weekdays ?? this.weekdays, every: every, startsOn: startsOn, monthWeeks: monthWeeks);

  /// It meeting on [weekdays], every [every] weeks from [startsOn] or on
  /// [monthWeeks] of each month; several weekdays, every week.
  /// What does not fit is let go: [startsOn] off its weekday, say.
  Service meetingOn(List<int> weekdays, {int every = 1, Day? startsOn, List<int> monthWeeks = const []}) {
    final one = weekdays.length == 1;
    // In order, each once, the first to the fourth.
    final weeks = one
        ? ({...monthWeeks}.where((w) => w >= 1 && w <= Limits.monthWeeks).toList()..sort())
        : const <int>[];
    final biweekly = one && weeks.isEmpty && every == 2 && startsOn?.weekday == weekdays.single;
    return Service(
      id: id,
      name: name,
      weekdays: weekdays,
      every: biweekly ? 2 : 1,
      startsOn: biweekly ? startsOn : null,
      monthWeeks: weeks,
      duties: duties,
      events: events,
      manyDuties: manyDuties,
      color: color,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Service &&
      other.id == id &&
      other.name == name &&
      listEquals(other.weekdays, weekdays) &&
      other.every == every &&
      other.startsOn == startsOn &&
      listEquals(other.monthWeeks, monthWeeks) &&
      listEquals(other.duties, duties) &&
      listEquals(other.events, events) &&
      listEquals(other.manyDuties, manyDuties) &&
      other.color == color;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    Object.hashAll(weekdays),
    every,
    startsOn,
    Object.hashAll(monthWeeks),
    Object.hashAll(duties),
    Object.hashAll(events),
    manyDuties == null ? null : Object.hashAll(manyDuties!),
    color,
  );
}

@immutable
class ServiceSettings {
  const ServiceSettings({required this.services, this.ids = const []});

  /// The church's services, in its order. Deleting one takes it off
  /// here; its rosters stay saved, out of sight, and 復原 puts it back.
  final List<Service> services;

  /// Every service ID ever configured, a deleted one's too. Only grows.
  final List<String> ids;

  Service? byId(String id) {
    for (final service in services) {
      if (service.id == id) return service;
    }
    return null;
  }

  /// Whether [roster] is seen anywhere: an event's, or a service the church
  /// still has. A deleted service's stay saved for 復原, out of sight.
  bool shows(Roster roster) => roster.isEvent || byId(roster.type) != null;

  /// [services] with [ids] grown to include every new ID.
  ServiceSettings withServices(List<Service> services) => ServiceSettings(
    services: services,
    ids: {...ids, for (final s in services) s.id}.toList(),
  );
}

/// One duty on one day: who serves it.
@immutable
class Duty {
  const Duty({
    required this.role,
    this.people = const [],
    this.uids = const {},
    this.groups = const {},
    this.undecided = false,
  });

  final String role;

  /// 待定: left empty on purpose (先空著), so it is no 空格 to fill. Only
  /// while nobody is on it; putting someone on it ends it.
  final bool undecided;

  /// Names as shown, in staff order. Names stay even after the person
  /// deletes their account.
  final List<String> people;

  /// Name → uid for the people who are members, so "my services" and
  /// reminders can find them. Free-text names have no entry.
  final Map<String, String> uids;

  /// 服事交給小組: name → 小組 id for the names in [people] that are a
  /// 小組. Everyone in it holds the duty. Older apps see just the name.
  final Map<String, String> groups;

  Duty copyWith({
    String? role,
    List<String>? people,
    Map<String, String>? uids,
    Map<String, String>? groups,
    bool? undecided,
  }) => Duty(
    role: role ?? this.role,
    people: people ?? this.people,
    uids: uids ?? this.uids,
    groups: groups ?? this.groups,
    // Someone put on it: no longer 待定.
    undecided: (people ?? this.people).isEmpty && (undecided ?? this.undecided),
  );

  /// The 小組 [name] on it is, by id; null for a person or a name typed.
  String? groupOf(String name) => people.contains(name) ? groups[name] : null;

  /// With 小組 [id]'s name here now [name], where it was in [people] and
  /// in [groups] (renamedGroupDuty in functions/src/renames.ts).
  Duty renamedGroup(String id, String name) {
    final old = {
      for (final e in groups.entries)
        if (e.value == id && e.key != name) e.key,
    };
    if (old.isEmpty) return this;
    return copyWith(
      people: {for (final p in people) old.contains(p) ? name : p}.toList(),
      groups: {for (final e in groups.entries) old.contains(e.key) ? name : e.key: e.value},
    );
  }

  /// With [uid]'s name here now [name], where it was in [people] and in
  /// [uids]: one renamed (renamedDuty in functions/src/renames.ts).
  Duty renamed(String uid, String name) {
    final old = {
      for (final e in uids.entries)
        if (e.value == uid && e.key != name) e.key,
    };
    if (old.isEmpty) return this;
    return copyWith(
      people: {for (final p in people) old.contains(p) ? name : p}.toList(),
      uids: {for (final e in uids.entries) old.contains(e.key) ? name : e.key: e.value},
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Duty &&
      other.role == role &&
      listEquals(other.people, people) &&
      mapEquals(other.uids, uids) &&
      mapEquals(other.groups, groups) &&
      other.undecided == undecided;

  @override
  int get hashCode => Object.hash(
    role,
    undecided,
    Object.hashAll(people),
    Object.hashAll(uids.entries.map((e) => '${e.key}=${e.value}')),
    Object.hashAll(groups.entries.map((e) => '${e.key}=${e.value}')),
  );
}

/// A file on a roster's 備註, of any kind: 樂譜, a picture, 練唱音檔, 投影片.
@immutable
class NoteFile {
  const NoteFile({required this.id, required this.name, required this.type, required this.size, required this.url});

  /// Its name in Storage, under the roster's note.
  final String id;

  /// The name it was picked with.
  final String name;

  /// Its content type.
  final String type;

  /// In bytes.
  final int size;

  /// Where it opens.
  final String url;

  bool get isImage => type.startsWith('image/');
  bool get isAudio => type.startsWith('audio/');
  bool get isVideo => type.startsWith('video/');
  bool get isPdf => type == 'application/pdf';

  NoteFile copyWith({String? name}) => NoteFile(id: id, name: name ?? this.name, type: type, size: size, url: url);

  @override
  bool operator ==(Object other) =>
      other is NoteFile &&
      other.id == id &&
      other.name == name &&
      other.type == type &&
      other.size == size &&
      other.url == url;

  @override
  int get hashCode => Object.hash(id, name, type, size, url);
}

/// A content type as Storage keeps one: any kind of file may be on a 備註
/// (functions/src/rosterNotes.ts noteFileType).
bool noteFileType(String type) => type.length <= 200 && RegExp(r'^[\w.+-]+/[\w.+-]+$').hasMatch(type);

/// Whether a file of [type] on a 備註 opens in the browser as it is; any
/// other kind is downloaded, an SVG too, as it may hold a script
/// (storage.rules' opensSafely).
bool opensInline(String type) =>
    type == 'application/pdf' ||
    type == 'text/plain' ||
    (RegExp('^(image|audio|video)/').hasMatch(type) && !type.startsWith('image/svg'));

/// A day's 備註 on its roster: some text, and files. Whoever arranges any
/// of the roster writes it; it goes Limits.noteDays after the last day.
@immutable
class RosterNote {
  const RosterNote({this.text = '', this.files = const []});

  final String text;
  final List<NoteFile> files;

  bool get isEmpty => text.trim().isEmpty && files.isEmpty;

  @override
  bool operator ==(Object other) => other is RosterNote && other.text == text && listEquals(other.files, files);

  @override
  int get hashCode => Object.hash(text, Object.hashAll(files));
}

/// The calendar event a 活動的服事表 belongs to, as the roster keeps it:
/// the title and days are copied from the calendar, which has the say.
@immutable
class RosterEvent {
  RosterEvent({
    required this.eventId,
    required this.title,
    required this.lastDay,
    this.cancelled = false,
    this.calendarId,
    this.recurringEventId,
    this.originalStart,
    String? group,
    List<String>? groups,
  }) : groups = eventGroupsOfKeys(group, groups);

  final String eventId;
  final String title;

  /// Whose the event is (#84, #87, CalendarEvent.groups): none the church's.
  /// Copied by the backend; the app never changes it.
  final List<String> groups;

  /// The first of [groups] (what older apps know): null the church's.
  String? get group => groups.firstOrNull;

  /// Where the event is, for the backend to find it again (eventSync.ts):
  /// the calendar, and for a day of a recurring event its series and the
  /// start it had there, as Google gives them.
  final String? calendarId;
  final String? recurringEventId;
  final String? originalStart;

  /// The event's last day; [Roster.day] is its first.
  final Day lastDay;

  /// The event was deleted: the roster is kept a while but neither shown
  /// nor reminded of. Only the backend sets it.
  final bool cancelled;

  RosterEvent copyWith({bool? cancelled}) => RosterEvent(
    eventId: eventId,
    title: title,
    lastDay: lastDay,
    cancelled: cancelled ?? this.cancelled,
    calendarId: calendarId,
    recurringEventId: recurringEventId,
    originalStart: originalStart,
    groups: groups,
  );

  @override
  bool operator ==(Object other) =>
      other is RosterEvent &&
      listEquals(other.groups, groups) &&
      other.eventId == eventId &&
      other.title == title &&
      other.lastDay == lastDay &&
      other.cancelled == cancelled &&
      other.calendarId == calendarId &&
      other.recurringEventId == recurringEventId &&
      other.originalStart == originalStart;

  @override
  int get hashCode => Object.hash(
    eventId,
    title,
    lastDay,
    cancelled,
    calendarId,
    recurringEventId,
    originalStart,
    Object.hashAll(groups),
  );
}

/// One service on one day, or one calendar event ([forEvent]).
@immutable
class Roster {
  const Roster({
    required this.type,
    required this.day,
    this.duties = const [],
    this.dutyOrder = const [],
    this.events = const [],
    this.saved = true,
    this.forEvent,
    this.noService = false,
    this.noServiceReason = '',
    this.movedTo,
    this.movedFrom,
  });

  /// Document ID: one roster per service per day.
  static String idFor(String type, Day day) => '${day.key}_$type';

  /// Document ID of an event's roster: no date in it, so it stays put
  /// when the event moves.
  static String idForEvent(String eventId) => 'ev_$eventId';

  String get id => forEvent == null ? idFor(type, day) : idForEvent(forEvent!.eventId);

  /// The service ID; empty for an event's roster.
  final String type;

  /// The day; an event's first day.
  final Day day;
  final List<Duty> duties;

  /// 這天自己的服事項目順序 (2026-12-10): the roles of [duties] in the order
  /// this day shows them, over its service's. Empty (none saved) follows the
  /// service's 服事項目; roles no longer on the day are ignored, duties added
  /// since come after. Never on an event's roster.
  final List<String> dutyOrder;

  /// Special-event tags (聖餐, 浸禮…); never on an event's roster.
  final List<EventTag> events;

  /// False for a roster that only exists on screen, built from the service
  /// template because nobody has edited that day yet.
  final bool saved;

  /// The calendar event this roster belongs to, for a 活動的服事表.
  final RosterEvent? forEvent;

  /// 這天沒有聚會: a service's day with no meeting, its people taken off;
  /// kept, greyed, rather than gone, so it does not look missed.
  final bool noService;

  /// Why there is no meeting (過年暫停、聯合聚會), at most
  /// [TextLimits.noServiceReason] characters; empty for none. Only read
  /// while [noService]: 恢復聚會 clears it.
  final String noServiceReason;

  /// [noServiceReason] while the day has no meeting, or null.
  String? get offReason => noService && noServiceReason.isNotEmpty && movedTo == null ? noServiceReason : null;

  /// 改到別天 (#93): this week's meeting moved to [movedTo], its people
  /// with it; the day has no meeting ([noService]) meanwhile.
  final Day? movedTo;

  /// 改到別天 (#93): the day this one's meeting was moved from, a day it
  /// does not meet otherwise.
  final Day? movedFrom;

  bool get isEvent => forEvent != null;

  /// The last day it is on: an event's last, a service's only.
  Day get lastDay => forEvent?.lastDay ?? day;

  Roster copyWith({
    List<Duty>? duties,
    List<String>? dutyOrder,
    List<EventTag>? events,
    Day? day,
    bool? saved,
    RosterEvent? forEvent,
    bool? noService,
    String? noServiceReason,
    Day? Function()? movedTo,
    Day? Function()? movedFrom,
  }) => Roster(
    type: type,
    day: day ?? this.day,
    duties: duties ?? this.duties,
    dutyOrder: dutyOrder ?? this.dutyOrder,
    events: events ?? this.events,
    saved: saved ?? this.saved,
    forEvent: forEvent ?? this.forEvent,
    noService: noService ?? this.noService,
    noServiceReason: noServiceReason ?? this.noServiceReason,
    movedTo: movedTo == null ? this.movedTo : movedTo(),
    movedFrom: movedFrom == null ? this.movedFrom : movedFrom(),
  );

  /// Duties explicitly bound to [uid]. Unbound names are guests, never a
  /// runtime identity guess, even when a member has exactly the same name.
  /// A binding counts only while its name is still listed
  /// (testdata/church_rules.json, rosterIdentity). With [smallGroups]
  /// (theirs), also those given to one of them (服事交給小組).
  List<String> dutiesOf({required String uid, Set<String> smallGroups = const {}}) => [
    for (final duty in duties)
      if (uid.isNotEmpty && duty.uids.entries.any((e) => e.value == uid && duty.people.contains(e.key)) ||
          _givenTo(duty, smallGroups) != null)
        duty.role,
  ];

  /// The duties [uid] holds only as one of [smallGroups] (服事交給小組):
  /// duty → the 小組's name on it.
  Map<String, String> groupDutiesOf({required String uid, required Set<String> smallGroups}) {
    final mine = dutiesOf(uid: uid).toSet();
    return {
      for (final duty in duties)
        if (!mine.contains(duty.role)) duty.role: ?_givenTo(duty, smallGroups),
    };
  }

  /// The name of one of [smallGroups] [duty] is given to, or null.
  static String? _givenTo(Duty duty, Set<String> smallGroups) {
    if (smallGroups.isEmpty) return null;
    for (final e in duty.groups.entries) {
      if (smallGroups.contains(e.value) && duty.people.contains(e.key)) return e.key;
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is Roster &&
      other.type == type &&
      other.day == day &&
      other.saved == saved &&
      other.forEvent == forEvent &&
      other.noService == noService &&
      other.noServiceReason == noServiceReason &&
      other.movedTo == movedTo &&
      other.movedFrom == movedFrom &&
      listEquals(other.duties, duties) &&
      listEquals(other.dutyOrder, dutyOrder) &&
      listEquals(other.events, events);

  @override
  int get hashCode => Object.hash(
    type,
    day,
    saved,
    forEvent,
    noService,
    noServiceReason,
    movedTo,
    movedFrom,
    Object.hashAll(duties),
    Object.hashAll(dutyOrder),
    Object.hashAll(events),
  );
}

/// Whether a 事工's 負責人 who leads [roles] on a day may change it from
/// [before] to [after] (testdata/church_rules.json, ledDuties, as
/// functions/src/ledDuties.ts): only those duties change; a day not made
/// yet may be made with people only on them; never deleted.
bool mayChangeLedDuties(Set<String> roles, Roster? before, Roster? after) {
  if (roles.isEmpty || after == null) return false;
  if (before == null) {
    return after.duties.any((d) => roles.contains(d.role)) &&
        after.duties.every((d) => roles.contains(d.role) || d.people.isEmpty) &&
        after.events.isEmpty;
  }
  List<Duty> others(Roster r) => [
    for (final d in r.duties)
      if (!roles.contains(d.role)) d,
  ];
  // The day's order is not the duties' to write (the backend keeps it).
  return before.copyWith(duties: const [], dutyOrder: const [], saved: true) ==
          after.copyWith(duties: const [], dutyOrder: const [], saved: true) &&
      listEquals(others(before), others(after));
}

/// Line breaks, other control and format characters (but not the joiner
/// inside an emoji): a name with one could read as another service's
/// `service/duty` line in firestore.rules. As BAD_DUTY_CHAR in
/// functions/src/ledDuties.ts.
final _badDutyChar = RegExp(r'[\p{Cc}\p{Zl}\p{Zp}]|(?!\u200d)\p{Cf}', unicode: true);

/// Whether [name] is one a 事工's 負責人 may give a duty: 1 to
/// [TextLimits.ledDutyName] characters, nothing around them, no control
/// character. The input field of the add-duty sheet refuses the same.
bool isLedDutyName(String name) {
  final length = characterCount(name);
  return name == name.trim() && !_badDutyChar.hasMatch(name) && length >= 1 && length <= TextLimits.ledDutyName;
}

/// The one duty a 事工's 負責人 adds to a day (2026-12-10, as
/// functions/src/ledDuties.ts addedLedRole): in [after] and not in [before]
/// (a day not made yet: not among the service's [template] duties, which
/// it is made with), named as [isLedDutyName] says. Null when [ministryLead] is false, when none is added, more
/// than one, one of the [template] (those have their own 負責人), or one
/// named badly.
String? addedLedDuty({
  required bool ministryLead,
  required List<String> template,
  required Roster? before,
  required Roster? after,
}) {
  if (!ministryLead || after == null) return null;
  final known = {for (final d in before?.duties ?? const <Duty>[]) d.role, if (before == null) ...template};
  final roles = [for (final d in after.duties) d.role];
  final added = roles.where((r) => !known.contains(r)).toList();
  if (added.length != 1 || roles.toSet().length != roles.length) return null;
  final role = added.single;
  return isLedDutyName(role) && !template.contains(role) ? role : null;
}

/// [mayChangeLedDuties] for a 事工's 負責人 ([ministryLead]) who leads
/// [roles] on a day of a service with [template] duties, who may also add
/// one duty of their own ([addedLedDuty]) and arrange it
/// (testdata/church_rules.json, ledDutyAdding).
bool mayAddLedDuty({
  required bool ministryLead,
  required Set<String> roles,
  required List<String> template,
  required Roster? before,
  required Roster? after,
}) {
  final added = addedLedDuty(ministryLead: ministryLead, template: template, before: before, after: after);
  // A day not made yet is made as its template plus that one duty, so none
  // of the template's duties is lost.
  if (added != null &&
      before == null &&
      (after!.duties.length != template.length + 1 || !template.every((t) => after.duties.any((d) => d.role == t)))) {
    return false;
  }
  return mayChangeLedDuties(added == null ? roles : {...roles, added}, before, after);
}

/// The global profile at users/{uid}.
@immutable
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.name,
    this.email = '',
    this.locale,
    this.appLocale,
    this.photoAiConsent = false,
    this.notificationsSeen = const {},
    this.seenOn,
  });

  final String uid;
  final String name;
  final String email;

  /// BCP-47 tag such as `zh-Hant`, or null to follow the device.
  final String? locale;

  /// The language the app last showed, chosen or the device's: what the
  /// server writes this person's pushes in. Kept by
  /// [ProfileRepository.setAppLocale], not by saving the profile.
  final String? appLocale;

  /// Agreed that photo recognition sends the photos and the church's
  /// member list to Google's Gemini (App Store 5.1.2(i)): asked once per
  /// account. Kept by [ProfileRepository.agreeToPhotoAi].
  final bool photoAiConsent;

  /// How far each church's 通知列表 is seen, by church ID: the newest
  /// notification shown (#89). Kept by
  /// [ProfileRepository.markNotificationsSeen], not by saving the profile.
  final Map<String, DateTime> notificationsSeen;

  /// The last day (UTC+8, `YYYY-MM-DD`) the app was open, for the
  /// platform's count of who opened it in a week. Kept by
  /// [ProfileRepository.markSeen].
  final String? seenOn;

  UserProfile copyWith({
    String? appLocale,
    bool? photoAiConsent,
    Map<String, DateTime>? notificationsSeen,
    String? seenOn,
  }) => UserProfile(
    uid: uid,
    name: name,
    email: email,
    locale: locale,
    appLocale: appLocale ?? this.appLocale,
    photoAiConsent: photoAiConsent ?? this.photoAiConsent,
    notificationsSeen: notificationsSeen ?? this.notificationsSeen,
    seenOn: seenOn ?? this.seenOn,
  );
}

/// A membership found by the collection-group query: which churches I am in.
@immutable
class Membership {
  const Membership({required this.churchId, required this.member});

  final String churchId;
  final Member member;
}

@immutable
class Invite {
  const Invite({
    required this.code,
    required this.churchId,
    required this.churchName,
    required this.expiresAt,
    this.revoked = false,
    this.createdAt,
    this.zoneTypes = const [],
  });

  final String code;
  final String churchId;
  final String churchName;
  final DateTime expiresAt;
  final bool revoked;
  final DateTime? createdAt;

  /// The 牧區 (service IDs) a member who joins with it belongs to.
  final List<String> zoneTypes;

  bool usableAt(DateTime now) => !revoked && now.isBefore(expiresAt);

  /// Whether it joins [zones] and no other of [services], the church's
  /// services now: one deleted since is not counted, as the list does not
  /// show it. Such an invite is the one to share again for [zones].
  bool joinsJust(Set<String> zones, Set<String> services) =>
      setEquals({...zoneTypes.where(services.contains)}, zones.intersection(services));
}

/// A month of the calendar as the backend names it: `YYYY-MM`.
String monthKey(DateTime m) => '${m.year.toString().padLeft(4, '0')}-${m.month.toString().padLeft(2, '0')}';

/// The groups an event is of (#87) from [groups] or, when only [group] is
/// given (an older cache, a test), that one: group keys without a repeat;
/// none, or '', the church's. The list cannot be changed.
List<String> eventGroupsOfKeys(String? group, List<String>? groups) => List.unmodifiable({
  for (final g in groups ?? [?group])
    if (g.isNotEmpty) g,
});

/// One event on the church's Google Calendar.
@immutable
class CalendarEvent {
  CalendarEvent({
    this.id,
    required this.title,
    required DateTime start,
    required DateTime end,
    this.allDay = false,
    this.location,
    this.description,
    this.recurringEventId,
    this.originalStart,
    this.firstOfSeries = false,
    String? group,
    List<String>? groups,
    this.googleOnly = false,
  }) : start = churchCivilTime(start),
       end = churchCivilTime(end),
       groups = eventGroupsOfKeys(group, groups);

  final String? id;
  final String title;

  /// Whose it is (#84, #87): none the whole church's, else its groups'
  /// ([ChurchGroup.key]), in the order given: the first one's color is the
  /// event's. Made in Google Calendar, it is the church's. The church's is
  /// on its own: never with a group.
  final List<String> groups;

  /// The first of [groups], what older apps read: null the church's.
  String? get group => groups.firstOrNull;

  /// For one day of a recurring event: its series, and the start it had
  /// there, as Google gives it. Read only.
  final String? recurringEventId;
  final String? originalStart;

  /// The day a recurring event starts on, as the backend reads it from the
  /// series: Google 日曆 does not offer 這項活動和後續活動 there, nor do we.
  /// False also when not known (older data, or the series not read): all
  /// three are offered, and the backend judges. Read only.
  final bool firstOfSeries;

  /// One of Google's own (a birthday, an event Gmail made), with rules of
  /// its own: changed only in Google Calendar. Read only.
  final bool googleOnly;

  /// The church's wall time (its time zone's), held in a UTC [DateTime] whatever the
  /// phone's zone; the constructor takes the fields as given. All-day
  /// events: midnight of the first day; [end] is exclusive.
  final DateTime start;
  final DateTime end;
  final bool allDay;
  final String? location;
  final String? description;

  /// The church day the event starts on.
  Day get day => Day(start.year, start.month, start.day);

  /// The last church day the event covers. [end] is exclusive, so an event
  /// that ends at midnight does not reach into the next day.
  Day get lastDay {
    final last = end.isAfter(start) ? end.subtract(const Duration(microseconds: 1)) : start;
    return Day(last.year, last.month, last.day);
  }

  /// Whether the event is on [d].
  bool covers(Day d) => !d.isBefore(day) && !d.isAfter(lastDay);

  /// The event's days between [from] and [to], or null if it has none there.
  ({Day first, Day last})? daysWithin(Day from, Day to) {
    if (day.isAfter(to) || lastDay.isBefore(from)) return null;
    return (first: day.isBefore(from) ? from : day, last: lastDay.isAfter(to) ? to : lastDay);
  }

  /// The months the event shows in, as [monthKey]s: from its first day's
  /// to its last day's.
  List<String> get months {
    final last = lastDay;
    return [
      for (
        var m = DateTime(start.year, start.month);
        !m.isAfter(DateTime(last.year, last.month));
        m = DateTime(m.year, m.month + 1)
      )
        monthKey(m),
    ];
  }

  /// The same event to create again, as after it was deleted.
  CalendarEvent get anew => CalendarEvent(
    title: title,
    start: start,
    end: end,
    allDay: allDay,
    location: location,
    description: description,
    groups: groups,
  );

  CalendarEvent copyWith({
    String? title,
    DateTime? start,
    DateTime? end,
    bool? allDay,
    String? location,
    String? description,
    List<String>? groups,
    bool? firstOfSeries,
  }) => CalendarEvent(
    id: id,
    title: title ?? this.title,
    start: start ?? this.start,
    end: end ?? this.end,
    allDay: allDay ?? this.allDay,
    location: location ?? this.location,
    description: description ?? this.description,
    recurringEventId: recurringEventId,
    originalStart: originalStart,
    firstOfSeries: firstOfSeries ?? this.firstOfSeries,
    groups: groups ?? this.groups,
    googleOnly: googleOnly,
  );
}

/// What an admin is told about the church's Google Calendar, over the events.
enum CalendarPrompt {
  /// None connected: one may be, if the church uses it.
  connect,

  /// Connected, no calendar picked yet.
  pick,

  /// Google no longer honours the grant.
  reconnect,

  /// Let go of with who connected it ([ConnectorGone] says why).
  connectorLeft;

  /// Whether it can be put away: the church goes on without it.
  bool get dismissible => this == connect || this == connectorLeft;
}

/// Why a church's Google Calendar went with who connected it.
enum ConnectorGone {
  /// Out of the church: removed, left, or their account deleted.
  left,

  /// Disconnected it themselves, no longer an admin.
  withdrew,
}

/// An admin's Google account could not edit the church's calendar, when they
/// were to be the one it is connected by; [at] tells one try from another.
typedef TakeOverRefused = ({String uid, DateTime at});

/// churches/{cid}/settings/calendar, written by the backend: the Google
/// calendar the church's events go to. A church has its events with or
/// without one.
@immutable
class CalendarSettings {
  const CalendarSettings({
    this.connected = false,
    this.needsReconnect = false,
    this.connectorLeft = false,
    this.connectorGone,
    this.connectedBy,
    this.takeOverRefused,
    this.calendarName,
    this.calendarId,
    this.revision,
  });

  /// Opaque revision of settings/calendar.updatedAt. Missing revisions never
  /// authorize reuse of a persistent calendar cache.
  final String? revision;

  final bool connected;
  final bool needsReconnect;

  /// Not connected any more, as whoever connected it is gone.
  final bool connectorLeft;

  /// Why, with [connectorLeft]. Null when that was before 2026-12: they were
  /// no longer an admin, which since then keeps it connected.
  final ConnectorGone? connectorGone;

  /// The uid of who connected it. Null for a church connected before 2026-12
  /// whose calendar was not used since, and with none connected.
  final String? connectedBy;

  /// The last taking over that did not work out, until one does.
  final TakeOverRefused? takeOverRefused;

  /// Connected, and Google still honours the grant.
  bool get usable => connected && !needsReconnect;

  /// The picked calendar's Google id, which an event's roster records.
  final String? calendarId;

  /// Null until the admin picks a calendar.
  final String? calendarName;

  /// A Google calendar is picked: the events are its, and those kept with us.
  bool get picked => connected && calendarName != null;

  /// The events go to and come from Google with [uid]'s account: were they to
  /// leave the church, that would stop.
  bool syncsBy(String uid) => usable && picked && connectedBy == uid;

  /// What an admin is told, if anything.
  CalendarPrompt? get prompt => switch (this) {
    CalendarSettings(connected: false, :final connectorLeft) =>
      connectorLeft ? CalendarPrompt.connectorLeft : CalendarPrompt.connect,
    CalendarSettings(needsReconnect: true) => CalendarPrompt.reconnect,
    CalendarSettings(calendarName: null) => CalendarPrompt.pick,
    _ => null,
  };
}

/// 教會連結: the one link an admin puts at the top of everyone's home page,
/// e.g. the church website, giving page or a sign-up form.
@immutable
class ChurchLink {
  const ChurchLink({
    required this.title,
    this.body = '',
    required this.url,
    this.source,
    this.fetchMinute = defaultFetchMinute,
  });

  /// 04:30 on the church's clock.
  static const defaultFetchMinute = 4 * 60 + 30;

  final String title;
  final String body;

  /// Always `https`.
  final String url;

  /// A JSON URL fetched once a day for content that replaces [title],
  /// [body] and [url] while fresh. Set through the backend only.
  final String? source;

  /// When [source] is fetched: minutes after midnight in the church's time
  /// zone, in steps of 15.
  final int fetchMinute;

  /// Whether saving this over [saved] changes what is fetched or when, so
  /// the backend must set the source again. Without a source, the fetch
  /// time does not matter.
  bool changesSourceOf(ChurchLink? saved) =>
      source != saved?.source || (source != null && fetchMinute != saved?.fetchMinute);

  /// Whether [url] is an https URL with a host.
  static bool validUrl(String url) {
    final u = Uri.tryParse(url.trim());
    return u != null && u.scheme == 'https' && u.host.isNotEmpty;
  }

  @override
  bool operator ==(Object other) =>
      other is ChurchLink &&
      other.title == title &&
      other.body == body &&
      other.url == url &&
      other.source == source &&
      other.fetchMinute == fetchMinute;

  @override
  int get hashCode => Object.hash(title, body, url, source, fetchMinute);
}

/// Why fetching the content source failed.
enum LinkFetchError { timeout, tooLarge, badFormat, notToday, notHttps, http, network, unknown }

/// What the backend last fetched from the church link's content source
/// (settings/linkContent).
@immutable
class LinkContent {
  const LinkContent({
    required this.source,
    this.date,
    this.title = '',
    this.body = '',
    this.link,
    this.fetchedAt,
    this.error,
    this.errorStatus,
    this.errorAt,
  });

  /// The source this came from; content of an earlier source is ignored.
  final String source;

  /// The source's civil church date (`YYYY-MM-DD`); absent in error records.
  final String? date;
  final String title;
  final String body;
  final String? link;

  /// Last successful fetch.
  final DateTime? fetchedAt;

  /// The last attempt's failure, or null when it worked.
  final LinkFetchError? error;

  /// The HTTP status for [LinkFetchError.http].
  final int? errorStatus;
  final DateTime? errorAt;

  @override
  bool operator ==(Object other) =>
      other is LinkContent &&
      other.source == source &&
      other.date == date &&
      other.title == title &&
      other.body == body &&
      other.link == link &&
      other.fetchedAt == fetchedAt &&
      other.error == error &&
      other.errorStatus == errorStatus &&
      other.errorAt == errorAt;

  @override
  int get hashCode => Object.hash(source, date, title, body, link, fetchedAt, error, errorStatus, errorAt);
}

/// How the last webhook notice went.
enum WebhookDeliveryError { timeout, network, http }

@immutable
class WebhookDelivery {
  const WebhookDelivery({required this.ok, this.status, this.error, this.event, this.at});

  final bool ok;

  /// The receiver's HTTP status, when it answered.
  final int? status;
  final WebhookDeliveryError? error;

  /// `ping`, `calendar.created`, `roster.changed`, …
  final String? event;
  final DateTime? at;

  @override
  bool operator ==(Object other) =>
      other is WebhookDelivery &&
      other.ok == ok &&
      other.status == status &&
      other.error == error &&
      other.event == event &&
      other.at == at;

  @override
  int get hashCode => Object.hash(ok, status, error, event, at);
}

/// 外部通知: where the church's webhook goes and which changes it reports
/// (churches/{cid}/settings/webhook, written by the backend). The secret
/// is never here.
@immutable
class WebhookSettings {
  const WebhookSettings({
    required this.url,
    this.calendar = false,
    this.roster = false,
    this.weekly = const WeeklyRoster(),
    this.digestHour,
    this.calendarGroups,
    this.lastDelivery,
  });

  final String url;

  /// Calendar events created, changed or deleted.
  final bool calendar;

  /// Roster changes, a few minutes' worth in one notice.
  final bool roster;

  /// 每週服事表: the next 7 days' rosters, once a week.
  final WeeklyRoster weekly;

  /// 什麼時候送通知: null is 立即, each calendar change as it happens and
  /// roster changes every few minutes; else the hour
  /// ([DigestHours.first] to [DigestHours.last], the church's clock)
  /// the day's changes go as one notice.
  final int? digestHour;

  /// Which calendar events it tells about: null is all of them, else the
  /// groups ticked: `church` (全教會), `service:<id>` (a 聚會, its 小組's
  /// events too) and `ministry:<id>` (a 事工). One added later is not in it.
  final List<String>? calendarGroups;
  final WebhookDelivery? lastDelivery;

  WebhookSettings copyWith({String? url, bool? calendar, bool? roster, WeeklyRoster? weekly}) => WebhookSettings(
    url: url ?? this.url,
    calendar: calendar ?? this.calendar,
    roster: roster ?? this.roster,
    weekly: weekly ?? this.weekly,
    digestHour: digestHour,
    calendarGroups: calendarGroups,
    lastDelivery: lastDelivery,
  );

  /// These settings telling about [groups] only, or every event when null.
  WebhookSettings withCalendarGroups(List<String>? groups) => WebhookSettings(
    url: url,
    calendar: calendar,
    roster: roster,
    weekly: weekly,
    digestHour: digestHour,
    calendarGroups: groups,
    lastDelivery: lastDelivery,
  );

  /// These settings sent at [hour] each day, or 立即 when null.
  WebhookSettings sentAt(int? hour) => WebhookSettings(
    url: url,
    calendar: calendar,
    roster: roster,
    weekly: weekly,
    digestHour: hour,
    calendarGroups: calendarGroups,
    lastDelivery: lastDelivery,
  );

  /// These settings, with [delivery] the last notice sent.
  WebhookSettings withDelivery(WebhookDelivery? delivery) => WebhookSettings(
    url: url,
    calendar: calendar,
    roster: roster,
    weekly: weekly,
    digestHour: digestHour,
    calendarGroups: calendarGroups,
    lastDelivery: delivery,
  );

  @override
  bool operator ==(Object other) =>
      other is WebhookSettings &&
      other.url == url &&
      other.calendar == calendar &&
      other.roster == roster &&
      other.weekly == weekly &&
      other.digestHour == digestHour &&
      listEquals(other.calendarGroups, calendarGroups) &&
      other.lastDelivery == lastDelivery;

  @override
  int get hashCode => Object.hash(
    url,
    calendar,
    roster,
    weekly,
    digestHour,
    calendarGroups == null ? null : Object.hashAll(calendarGroups!),
    lastDelivery,
  );
}

/// 每週服事表 (`roster.weekly`): whether the webhook gets the next 7 days'
/// rosters once a week, on [weekday] (1 Monday … 7 Sunday) at [hour] on
/// the church's clock, of every service but those in [skip]. A service
/// added later is in it.
@immutable
class WeeklyRoster {
  const WeeklyRoster({
    this.on = false,
    this.weekday = DateTime.monday,
    this.hour = ReminderHours.usual,
    this.skip = const [],
  });

  final bool on;
  final int weekday;

  /// [ReminderHours.first] to [ReminderHours.last], as the duty reminders'.
  final int hour;

  /// The services left out, by id.
  final List<String> skip;

  WeeklyRoster copyWith({bool? on, int? weekday, int? hour, List<String>? skip}) => WeeklyRoster(
    on: on ?? this.on,
    weekday: weekday ?? this.weekday,
    hour: hour ?? this.hour,
    skip: skip ?? this.skip,
  );

  @override
  bool operator ==(Object other) =>
      other is WeeklyRoster &&
      other.on == on &&
      other.weekday == weekday &&
      other.hour == hour &&
      listEquals(other.skip, skip);

  @override
  int get hashCode => Object.hash(on, weekday, hour, Object.hashAll(skip));

  @override
  String toString() => 'WeeklyRoster(on: $on, weekday: $weekday, hour: $hour, skip: $skip)';
}

/// Someone moved over from the self-host version who has not signed in
/// yet. Their rosters point at [id] (their old uid) until they claim it by
/// signing in with [email], or an admin merges it into a member.
@immutable
class PendingMember {
  const PendingMember({
    required this.id,
    required this.name,
    this.email = '',
    this.role = Role.staff,
    this.groups = const {},
    this.zones = const [],
    this.smallGroups = const {},
    this.ministryStaff = const {},
    this.mutedNotifications = const {},
    this.heardBy = const {},
    this.identities = const [],
    this.pastorOff = const [],
  });

  final String id;
  final String name;
  final String email;
  final Role role;
  final Set<Group> groups;
  final List<Zone> zones;

  /// The 身分 an admin set for them to have once they join (#107): 管理員,
  /// 牧者 or 行政, and what they get at a claim by their email or a merge by
  /// an admin, not at one by name (functions/src/claim.ts presetIdentities).
  /// Not what they hold: no account, so nothing they can do.
  final List<Identity> identities;

  /// The 小組 they were put in here, by ID, besides those [zones] name
  /// from the move.
  final Set<String> smallGroups;

  /// The services taken off them, a 牧者 ([Member.pastorOff]).
  final List<String> pastorOff;

  /// The 事工 they were put in here as a 同工 of, by ID.
  final Set<String> ministryStaff;
  final Set<NotificationKind> mutedNotifications;

  /// Who hears of them, by uid: those with an account in their families
  /// (`heardBy`, kept by the backend from the households,
  /// functions/src/family.ts onHouseholdWritten).
  final Set<String> heardBy;

  /// As a member of what they are in: their services and duties, the 小組
  /// put in here, and those named in [zones], found among [all] by service
  /// and name as claiming does (functions/src/smallGroups.ts: the lowest id
  /// of two with one name).
  Member asMember(List<SmallGroupDetails> all) {
    final byId = [...all]..sort((a, b) => a.id.compareTo(b.id));
    String? named(String service, String name) =>
        byId.where((g) => g.service == service && g.name.trim() == name.trim()).firstOrNull?.id;
    return Member(
      uid: id,
      name: name,
      role: role,
      groups: groups,
      zones: zones,
      ministryStaff: ministryStaff,
      smallGroups: {
        ...smallGroups,
        for (final z in zones)
          for (final name in z.smallGroups) ?named(z.serviceType, name),
      },
    );
  }

  /// With [duty] in [serviceType], as [Member.withDuty].
  PendingMember withDuty(String serviceType, String duty) =>
      copyWith(zones: asMember(const []).withDuty(serviceType, duty).zones);

  /// Without [duty] in [serviceType], as [Member.withoutDuty].
  PendingMember withoutDuty(String serviceType, String duty) =>
      copyWith(zones: asMember(const []).withoutDuty(serviceType, duty).zones);

  PendingMember copyWith({
    String? name,
    List<Zone>? zones,
    Set<String>? smallGroups,
    Set<String>? ministryStaff,
    Set<String>? heardBy,
    List<Identity>? identities,
    List<String>? pastorOff,
  }) => PendingMember(
    id: id,
    name: name ?? this.name,
    email: email,
    role: role,
    groups: groups,
    zones: zones ?? this.zones,
    smallGroups: smallGroups ?? this.smallGroups,
    ministryStaff: ministryStaff ?? this.ministryStaff,
    mutedNotifications: mutedNotifications,
    heardBy: heardBy ?? this.heardBy,
    identities: identities ?? this.identities,
    pastorOff: pastorOff ?? this.pastorOff,
  );

  @override
  bool operator ==(Object other) =>
      other is PendingMember &&
      other.id == id &&
      other.name == name &&
      other.email == email &&
      other.role == role &&
      setEquals(other.groups, groups) &&
      listEquals(other.zones, zones) &&
      setEquals(other.smallGroups, smallGroups) &&
      listEquals(other.pastorOff, pastorOff) &&
      setEquals(other.ministryStaff, ministryStaff) &&
      setEquals(other.mutedNotifications, mutedNotifications) &&
      setEquals(other.heardBy, heardBy) &&
      listEquals(other.identities, identities);

  @override
  int get hashCode => Object.hash(
    id,
    name,
    email,
    role,
    Object.hashAll(groups),
    Object.hashAll(zones),
    Object.hashAllUnordered(smallGroups),
    Object.hashAllUnordered(ministryStaff),
    Object.hashAllUnordered(mutedNotifications),
    Object.hashAllUnordered(heardBy),
    Object.hashAll(identities),
  );
}

/// How long a notification stays in the 通知列表: NOTIFICATION_DAYS in
/// functions/src/notificationList.ts.
const notificationDays = Duration(days: 30);

/// One line of someone's 通知列表 (#89): a push the backend sent them,
/// also of a kind they muted, kept [notificationDays]. Written only by the
/// backend.
@immutable
class NotificationItem {
  const NotificationItem({
    required this.id,
    required this.churchId,
    required this.kind,
    required this.title,
    required this.body,
    required this.link,
    required this.at,
  });

  final String id;

  /// The church it is from: each church's list shows only its own.
  final String churchId;

  /// Null: a kind newer than this app.
  final NotificationKind? kind;
  final String title;
  final String body;

  /// The app route it opens in its church, as the push does.
  final String link;
  final DateTime at;

  @override
  bool operator ==(Object other) =>
      other is NotificationItem &&
      other.id == id &&
      other.churchId == churchId &&
      other.kind == kind &&
      other.title == title &&
      other.body == body &&
      other.link == link &&
      other.at == at;

  @override
  int get hashCode => Object.hash(id, churchId, kind, title, body, link, at);
}

/// How many of [items] are unread: sent after their church's list was last
/// seen ([seen], by church ID; never seen: all of it), to the millisecond.
/// The number on the app icon counts every church's. Matches unreadCount in
/// functions/src/notificationList.ts (testdata/church_rules.json).
int unreadNotifications(Iterable<NotificationItem> items, Map<String, DateTime> seen) => items.where((n) {
  final s = seen[n.churchId];
  return s == null || n.at.millisecondsSinceEpoch > s.millisecondsSinceEpoch;
}).length;

/// One church's 通知列表 (#89): its notifications of [all], newest first,
/// and when it was last seen ([seen]; null: never).
@immutable
class NotificationList {
  NotificationList(this.churchId, Iterable<NotificationItem> all, this.seen)
    : items = [
        for (final n in all)
          if (n.churchId == churchId) n,
      ]..sort((a, b) => b.at.compareTo(a.at));

  final String churchId;
  final List<NotificationItem> items;
  final DateTime? seen;

  /// How many came after it was last seen.
  int get unread => unreadNotifications(items, {churchId: ?seen});

  /// Whether [n] came after it was last seen.
  bool isUnread(NotificationItem n) => unreadNotifications([n], {churchId: ?seen}) > 0;

  /// How far opening it has it seen: up to its newest; null when nothing
  /// is unread, so nothing is written.
  DateTime? get seenOnOpening => unread == 0 ? null : items.first.at;

  /// How far tapping notification [id] has it seen: up to that one, when it
  /// is unread and nothing older is. Seen is a time, so marking it with an
  /// older one unread would take that too. Null: nothing is written.
  DateTime? seenOnTapping(String id) {
    final n = items.where((i) => i.id == id).firstOrNull;
    if (n == null || !isUnread(n)) return null;
    final at = n.at.millisecondsSinceEpoch;
    final olderUnread = items.any((i) => i.id != id && isUnread(i) && i.at.millisecondsSinceEpoch <= at);
    return olderUnread ? null : n.at;
  }

  /// The same list, as seen up to [at].
  NotificationList seenAt(DateTime? at) => NotificationList(churchId, items, at);
}

/// How someone's request to join a church stands (申請加入, #88).
enum JoinRequestState { pending, rejected }

/// Someone without an invite asking to join (申請加入, #88), by uid: what
/// an admin sees to let them in or not. Written only by the backend.
@immutable
class JoinRequest {
  const JoinRequest({
    required this.uid,
    required this.name,
    this.email = '',
    this.note = '',
    required this.createdAt,
    this.rejectedAt,
  });

  final String uid;
  final String name;
  final String email;

  /// What they told the admin; may be empty.
  final String note;
  final DateTime createdAt;

  /// When an admin turned it down; null while waiting.
  final DateTime? rejectedAt;

  /// A request is gone after this many days, answered or not
  /// (JOIN_REQUEST_DAYS in functions/src/joinRequests.ts).
  static const days = 30;

  /// How a request asked [ageDays] days ago stands (testdata/church_rules.json,
  /// joinRequestState); null as if there were none.
  static JoinRequestState? standing(double ageDays, {required bool rejected}) {
    if (ageDays >= days) return null;
    return rejected ? JoinRequestState.rejected : JoinRequestState.pending;
  }

  /// How it stands at [now].
  JoinRequestState? stateAt(DateTime now) =>
      standing(now.difference(createdAt).inMilliseconds / Duration.millisecondsPerDay, rejected: rejectedAt != null);

  @override
  bool operator ==(Object other) =>
      other is JoinRequest &&
      other.uid == uid &&
      other.name == name &&
      other.email == email &&
      other.note == note &&
      other.createdAt == createdAt &&
      other.rejectedAt == rejectedAt;

  @override
  int get hashCode => Object.hash(uid, name, email, note, createdAt, rejectedAt);
}

/// One person in a move file, for 「這位是我」.
@immutable
class MovePerson {
  const MovePerson({required this.id, required this.name, this.email = ''});

  final String id;
  final String name;
  final String email;
}

/// What a move file would bring.
@immutable
class MovePreview {
  const MovePreview({
    required this.members,
    required this.rosters,
    this.services = const [],
    this.people = const [],
    this.skippedRosters = 0,
  });

  final int members;

  /// Roster days.
  final int rosters;
  final List<String> services;
  final List<MovePerson> people;

  /// Days in the file with no readable date or service.
  final int skippedRosters;
}

/// A pending member waiting for the signed-in person, found by their
/// verified email.
@immutable
class PendingClaim {
  const PendingClaim({
    required this.churchId,
    required this.churchName,
    required this.pendingId,
    required this.name,
    this.byName = false,
    this.serves = const [],
  });

  final String churchId;
  final String churchName;
  final String pendingId;

  /// Their name on that church's list.
  final String name;

  /// A few of their duties, to know them by.
  final List<ClaimServe> serves;

  /// No email to claim it with: asked of someone in the church under the
  /// same name, 「服事表上的「黃鎮台」是你嗎？」 (functions/src/claim.ts).
  final bool byName;

  /// Remembered on the device when declined.
  String get key => '$churchId/$pendingId';
}

/// 認領申請: member [uid] ([name]), in no service yet, says they are pending
/// member [pendingId] ([pendingName]); an admin says yes or no
/// (functions/src/claimAsks.ts).
@immutable
class ClaimAsk {
  const ClaimAsk({required this.uid, required this.name, required this.pendingId, required this.pendingName});

  final String uid;
  final String name;
  final String pendingId;
  final String pendingName;

  @override
  bool operator ==(Object other) =>
      other is ClaimAsk &&
      other.uid == uid &&
      other.name == name &&
      other.pendingId == pendingId &&
      other.pendingName == pendingName;

  @override
  int get hashCode => Object.hash(uid, name, pendingId, pendingName);
}

/// One of the church's 同工 without an account, as a member looking for
/// themself sees them: their name, 小組 and a few duties, no email.
@immutable
class ClaimCandidate {
  const ClaimCandidate({
    required this.pendingId,
    required this.name,
    this.smallGroups = const [],
    this.serves = const [],
  });

  final String pendingId;
  final String name;
  final List<String> smallGroups;
  final List<ClaimServe> serves;
}

/// One of a pending member's duties: a day on a roster (their next three,
/// or with none ahead the last three), or with no days at all, a duty of a
/// service they are in (functions/src/claim.ts).
class ClaimServe {
  const ClaimServe({this.day, required this.service, required this.duty});

  final Day? day;
  final String service;
  final String duty;
}
