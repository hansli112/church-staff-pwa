/// Firestore document <-> domain model.
///
/// Field names are the contract with firestore.rules and the Cloud
/// Functions; docs/data-model.md lists them.
library;

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/day.dart';
import '../../domain/family.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../domain/offering.dart';
import '../../domain/roster_news.dart';
import '../../domain/swap.dart';
import '../backend.dart';

typedef Json = Map<String, dynamic>;

DateTime? readTime(Object? value) => switch (value) {
  Timestamp t => t.toDate(),
  DateTime d => d,
  int ms => DateTime.fromMillisecondsSinceEpoch(ms),
  _ => null,
};

/// [v] as an int when it is a whole-number double: the web build (dart2wasm) reads
/// every number Firestore sends, 4 too, as a double, so `4 is int` is false there.
Object? _whole(Object? v) => v is double && v.isFinite && v == v.roundToDouble() ? v.toInt() : v;

/// [_whole] when it is an int, else null (4.5 and strings are not a count).
int? _wholeInt(Object? v) => switch (_whole(v)) {
  final int n => n,
  _ => null,
};

List<String> _strings(Object? raw) => [
  if (raw is List)
    for (final v in raw)
      if (v is String) v,
];

T _enumByName<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}

Church churchFromJson(String id, Json data, {String? logoUrl}) => Church(
  id: id,
  name: data['name'] as String? ?? '',
  status: _enumByName(
    ChurchStatus.values,
    data['status'],
    ChurchStatus.suspended,
  ),
  logoUrl: logoUrl,
  // Only an open church's is looked up (FirestoreChurchData.church).
  hasLogo:
      data['status'] == ChurchStatus.active.name &&
      data['logoVersion'] is String &&
      (data['logoVersion'] as String).isNotEmpty,
  homeName: data['homeName'] is String ? data['homeName'] as String : null,
  deletedAt: readTime(data['deletedAt']),
  timeZone: ChurchTimeZone.of(data['timeZone'] as String?),
  attendanceSince: Day.tryParse(data['attendanceSince'] as String?),
  offeringSince: Day.tryParse(data['offeringSince'] as String?),
  takesJoinRequests: data['joinRequestsClosed'] != true,
  country: data['country'] is String ? data['country'] as String : null,
);

/// Unknown roles, groups or broken zones are dropped rather than thrown:
/// one bad document must not break the whole member list.
Member memberFromJson(String uid, Json data) {
  final prefs = data['notificationPrefs'];
  return Member(
    uid: uid,
    name: data['name'] as String? ?? '',
    email: data['email'] as String? ?? '',
    role: _enumByName(Role.values, data['role'], Role.member),
    groups: {for (final id in _strings(data['groups'])) ?Group.byId(id)},
    zones: [
      if (data['zones'] is List)
        for (final z in data['zones'] as List<dynamic>)
          if (z is Map && z['serviceType'] is String)
            Zone(
              serviceType: z['serviceType'] as String,
              duties: _strings(z['duties']),
              smallGroups: _strings(z['smallGroups']),
            ),
    ],
    identities: _identitiesOf(data),
    pastorOff: _strings(data['pastorOff']),
    smallGroups: _strings(data['smallGroups']).toSet(),
    ministryStaff: _strings(data['ministryStaff']).toSet(),
    mutedNotifications: {
      for (final name in prefs is Map ? _strings(prefs['muted']) : const <String>[])
        for (final kind in NotificationKind.values)
          if (kind.name == name) kind,
    },
    reminderTiming: _enumByName(
      ReminderTiming.values,
      prefs is Map ? prefs['reminderTiming'] : null,
      ReminderTiming.weekly,
    ),
    reminderHour: switch (_whole(prefs is Map ? prefs['reminderHour'] : null)) {
      final int h when ReminderHours.valid(h) => h,
      _ => ReminderHours.usual,
    },
    reminderDays: switch (_whole(prefs is Map ? prefs['reminderDays'] : null)) {
      final int d when ReminderDays.valid(d) => d,
      _ => ReminderDays.usual,
    },
    joinedAt: readTime(data['joinedAt']),
  );
}

/// A member doc's 身分. Whoever the rules let lead something
/// (`leadTypes`, `leadMinistries`, `leadSmallGroups`, `leadDuties`) with no 身分 stored
/// saying so still leads, after what they hold: a doc from before 身分, or
/// a 小組長 an app from before #85 saved without it, not knowing the kind
/// (testdata/church_rules.json, memberIdentities).
List<Identity> _identitiesOf(Json data) {
  final stored = [
    if (data['identities'] is List)
      for (final i in data['identities'] as List<dynamic>) ?Identity.fromJson(i),
  ];
  bool leadsService(String id) =>
      stored.any((i) => i == ServiceLead(id) || (i is PastorIdentity && (i.services?.contains(id) ?? false)));
  return [
    ...stored,
    for (final id in _strings(data['leadTypes']))
      if (!leadsService(id)) ServiceLead(id),
    for (final id in _strings(data['leadMinistries']))
      if (!stored.contains(MinistryLead(id))) MinistryLead(id),
    for (final id in _strings(data['leadSmallGroups']))
      if (!stored.contains(SmallGroupLead(id))) SmallGroupLead(id),
    for (final key in _strings(data['leadDuties']))
      if (DutyLead.parse(key) case final lead? when !stored.contains(lead)) lead,
  ];
}

/// The fields an admin edits. uid, email and joinedAt are left alone.
Json memberToJson(Member m) => {
  'uid': m.uid,
  'name': m.name,
  'role': m.role.name,
  'groups': [
    for (final g in Group.values)
      if (m.groups.contains(g)) g.id,
  ],
  'zones': [
    for (final z in m.zones) {'serviceType': z.serviceType, 'duties': z.duties, 'smallGroups': z.smallGroups},
  ],
  'zoneTypes': m.zoneTypes,
  // 身分 (#82), and what the rules read of them.
  'identities': [for (final i in m.identities) i.toJson()],
  'leadTypes': m.leadTypes,
  'leadMinistries': m.leadMinistries,
  'leadSmallGroups': m.leadSmallGroups,
  'leadDuties': m.leadDuties,
  'smallGroups': m.smallGroups.toList(),
  'ministryStaff': m.ministryStaff.toList(),
};

/// What an admin saving [after] changes in the notes of temporary 負責人
/// (`tempDutyLeads`, kept by the backend when a 負責人 adds a duty for one
/// day; #115): a name they put in or took out is theirs to give now, so
/// it is not taken back when the day is over. Names held before and after
/// keep their note.
Map<String, Object?> tempDutyLeadsAfterSave(Json current, Member after) {
  final notes = current['tempDutyLeads'];
  if (notes is! Map) return const {};
  Set<String> held(Iterable<Identity> identities) => {
    for (final i in identities)
      if (i is DutyLead) i.key,
  };
  final before = held(memberFromJson('', current).identities);
  final now = held(after.identities);
  final kept = {
    for (final MapEntry(:key, :value) in notes.entries)
      if (key is String && value is String && before.contains(key) == now.contains(key)) key: value,
  };
  if (kept.length == notes.length) return const {};
  if (kept.isEmpty) return {'tempDutyLeads': FieldValue.delete(), 'tempDutyLeadsEnd': FieldValue.delete()};
  return {'tempDutyLeads': kept, 'tempDutyLeadsEnd': kept.values.reduce((a, b) => a.compareTo(b) <= 0 ? a : b)};
}

/// churches/{cid}/smallGroups/{id} (#85).
SmallGroupDetails smallGroupFromJson(String id, Json data) => SmallGroupDetails(
  id: id,
  name: data['name'] as String? ?? '',
  service: data['service'] as String? ?? '',
  weekday: switch (_whole(data['weekday'])) {
    final int w when w >= 1 && w <= 7 => w,
    _ => null,
  },
  every: data['every'] == 2 ? 2 : 1,
  startsOn: Day.tryParse(data['startsOn'] as String?),
  monthWeeks: _monthWeeks(data['monthWeeks']),
  order: _order(data),
);

/// What editSmallGroup takes of [g]; where it is, it keeps.
Json smallGroupToJson(SmallGroupDetails g) => {
  if (g.id.isNotEmpty) 'id': g.id,
  'name': g.name,
  'service': g.service,
  ...meetingTimeToJson(g.time),
};

/// A 聚會時間's weeks of each month, 1–4, as read.
List<int> _monthWeeks(Object? v) => [
  if (v is List)
    for (final w in v.map(_whole))
      if (w is int && w >= 1 && w <= Limits.monthWeeks) w,
];

/// A 聚會時間 as a 小組's, a 其他聚會's or a service's (with no weekday) doc has it.
MeetingTime meetingTimeFromJson(Json? data) => MeetingTime(
  weekday: switch (_whole(data?['weekday'])) {
    final int w when w >= 1 && w <= 7 => w,
    _ => null,
  },
  every: data?['every'] == 2 ? 2 : 1,
  startsOn: Day.tryParse(data?['startsOn'] as String?),
  monthWeeks: _monthWeeks(data?['monthWeeks']),
);

/// [t]'s fields: when it meets monthly, its weeks; else every [MeetingTime.every] weeks.
Json meetingTimeToJson(MeetingTime t) => {
  'weekday': ?t.weekday,
  if (t.monthWeeks.isNotEmpty) 'monthWeeks': t.monthWeeks else if (t.weekday != null) 'every': t.every,
  if (t.weekday != null) 'startsOn': ?t.startsOn?.key,
};

/// churches/{cid}/gatherings/{id}: a 其他聚會.
Gathering gatheringFromJson(String id, Json data) => Gathering(
  id: id,
  name: data['name'] as String? ?? '',
  time: meetingTimeFromJson(data),
  order: _order(data),
);

/// Where a 小組 or a 其他聚會 is in its list, as dragged; null for one never placed.
int? _order(Json data) => switch (_whole(data['order'])) {
  final int o => o,
  _ => null,
};

/// What saving [g] writes: not where it is, which only orderGatherings writes.
Json gatheringToJson(Gathering g) => {'name': g.name, ...meetingTimeToJson(g.time)};

/// attendance/{key} of a service: its 聚會時間 when not by its rosters;
/// every week was 每週都填人數 (#93), which older apps read.
MeetingTime? serviceTimeFromJson(Json? data) => switch (meetingTimeFromJson(data)) {
  final t when t.monthWeeks.isNotEmpty || t.every == 2 => MeetingTime(
    every: t.every,
    startsOn: t.startsOn,
    monthWeeks: t.monthWeeks,
  ),
  _ when data?['everyWeek'] == true => MeetingTime(startsOn: Day.tryParse(data?['startsOn'] as String?)),
  _ => null,
};

/// Who else fills in a group's 人數, attendance/{key}.fillers.
List<String> attendanceFillersFromJson(Json? data) => [
  if (data?['fillers'] is List)
    for (final u in data!['fillers'] as List<dynamic>)
      if (u is String) u,
];

/// The 服事項目 whose people fill in a service's 人數, attendance/{key}.fillerDuties.
List<String> attendanceFillerDutiesFromJson(Json? data) => [
  if (data?['fillerDuties'] is List)
    for (final r in data!['fillerDuties'] as List<dynamic>)
      if (r is String) r,
];

/// The 負責人 taken off a group's 負責回報 (2026-12-13), attendance/{key}.leadsOff.
List<String> attendanceLeadsOffFromJson(Json? data) => [
  if (data?['leadsOff'] is List)
    for (final u in data!['leadsOff'] as List<dynamic>)
      if (u is String) u,
];

/// attendance/{key} and its days (#85).
List<AttendancePause> attendancePausesFromJson(Json? data) => [
  if (data?['pauses'] is List)
    for (final p in data!['pauses'] as List<dynamic>)
      if (p is Map)
        if ((Day.tryParse(p['from'] as String?), Day.tryParse(p['until'] as String?)) case (final from?, final until?))
          AttendancePause(from: from, until: until),
];

Json attendancePausesToJson(List<AttendancePause> pauses) => {
  'pauses': [
    for (final p in pauses) {'from': p.from.key, 'until': p.until.key},
  ],
};

/// 改到別天 (#93): attendance/{key}.moves, from: to.
Map<Day, Day> attendanceMovesFromJson(Json? data) => {
  if (data?['moves'] is Map)
    for (final e in (data!['moves'] as Map<dynamic, dynamic>).entries)
      if ((Day.tryParse(e.key as String?), Day.tryParse(e.value is String ? e.value as String : null)) case (
        final from?,
        final to?,
      ))
        from: to,
};

Json attendanceMovesToJson(Map<Day, Day> moves) => {
  'moves': {for (final e in moves.entries) e.key.key: e.value.key},
};

AttendanceDay? attendanceDayFromJson(Json data) {
  final together = [
    if (data['together'] is List)
      for (final k in data['together'] as List<dynamic>)
        if (k is String) k,
  ];
  if (data['with'] case final String host) return AttendanceDay.joined(host);
  if (data['none'] == true) return AttendanceDay.none(together: together);
  return switch (_whole(data['count'])) {
    final int n => AttendanceDay.count(
      n,
      note: data['note'] as String? ?? '',
      together: together,
      newcomers: _wholeInt(data['newcomers']),
      decisions: _wholeInt(data['decisions']),
    ),
    _ => null,
  };
}

Json attendanceDayToJson(AttendanceDay d, String by) => d.none
    ? {'none': true, 'by': by}
    : {
        'count': d.count,
        if (d.note.isNotEmpty) 'note': d.note,
        'newcomers': ?d.newcomers,
        'decisions': ?d.decisions,
        'by': by,
      };

/// [d] as fillAttendanceByDuty and fillAttendanceTogether take it: no `by`,
/// the note as typed (they trim it).
Json attendanceDayToCall(AttendanceDay d) => d.none
    ? {'none': true}
    : {
        'count': d.count,
        'note': d.note,
        'newcomers': ?d.newcomers,
        'decisions': ?d.decisions,
      };

/// settings/offering (#135); null while the admin has set nothing.
OfferingSettings? offeringSettingsFromJson(Json? data) {
  final currency = OfferingCurrency.byCode(data?['currency'] as String?);
  if (data == null || currency == null) return null;
  return OfferingSettings(
    categories: [
      for (final c in (data['categories'] as List?) ?? const [])
        if (c is Map && c['id'] is String && c['name'] is String)
          OfferingCategory(
            id: c['id'] as String,
            name: c['name'] as String,
            order: (c['order'] as num?)?.toInt() ?? 0,
            removed: c['removed'] == true,
          ),
    ],
    currency: currency,
    access: OfferingAccess(
      finance: [
        for (final u in (data['finance'] as List?) ?? const [])
          if (u is String) u,
      ],
      officeSees: data['officeSees'] == true,
    ),
  );
}

Json offeringSettingsToJson(OfferingSettings s) => {
  'categories': [
    for (final c in s.categories) {'id': c.id, 'name': c.name, 'order': c.order, if (c.removed) 'removed': true},
  ],
  'currency': s.currency.code,
  'finance': s.access.finance,
  'officeSees': s.access.officeSees,
  'updatedAt': FieldValue.serverTimestamp(),
};

List<String> offeringFillersFromJson(Json? data) => [
  for (final u in (data?['fillers'] as List?) ?? const [])
    if (u is String) u,
];

/// offerings/{key}/days/{dateKey}.
OfferingDay offeringDayFromJson(Json data) => OfferingDay(
  amounts: {
    for (final MapEntry(:key, :value) in ((data['amounts'] as Map?) ?? const {}).entries)
      if (key is String && value is num) key: value.toInt(),
  },
  none: data['none'] == true,
  confirmedBy: data['confirmedBy'] as String? ?? '',
);

/// [d] as fillOffering takes it.
Json offeringDayToCall(OfferingDay d) => d.none
    ? {'none': true, if (d.confirmedBy.isNotEmpty) 'confirmedBy': d.confirmedBy}
    : {'amounts': d.amounts, 'confirmedBy': d.confirmedBy};

MinistrySettings ministrySettingsFromJson(Json? data) => MinistrySettings(
  ministries: [
    if (data?['ministries'] is List)
      for (final m in data!['ministries'] as List<dynamic>)
        if (m is Map && m['id'] is String && m['name'] is String)
          // `duties` and `addedIn`, saved before 2026-11-26, mean nothing now.
          Ministry(
            id: m['id'] as String,
            name: m['name'] as String,
            color: switch (_whole(m['color'])) {
              final int c when c >= 0 && c < Ministry.colorCount => c,
              _ => null,
            },
          ),
  ],
  ids: _strings(data?['ids']),
);

Json ministrySettingsToJson(MinistrySettings s) => {
  'ministries': [
    for (final m in s.ministries)
      {
        'id': m.id,
        'name': m.name,
        'color': ?m.color,
      },
  ],
  'ids': s.ids,
};

ChurchLink? churchLinkFromJson(Json? data) {
  final title = data?['title'];
  final url = data?['url'];
  if (title is! String || url is! String) return null;
  return ChurchLink(
    title: title,
    body: data!['body'] as String? ?? '',
    url: url,
    source: data['source'] as String?,
    fetchMinute: (data['fetchMinute'] as num?)?.toInt() ?? ChurchLink.defaultFetchMinute,
  );
}

LinkFetchError? linkFetchErrorFromName(Object? name) {
  if (name == null) return null;
  for (final e in LinkFetchError.values) {
    if (e.name == name) return e;
  }
  return LinkFetchError.unknown;
}

LinkContent? linkContentFromJson(Json? data) {
  final source = data?['source'];
  if (source is! String) return null;
  return LinkContent(
    source: source,
    date: data!['date'] as String?,
    title: data['title'] as String? ?? '',
    body: data['body'] as String? ?? '',
    link: data['link'] as String?,
    fetchedAt: readTime(data['fetchedAt']),
    error: linkFetchErrorFromName(data['error']),
    errorStatus: (data['errorStatus'] as num?)?.toInt(),
    errorAt: readTime(data['errorAt']),
  );
}

/// The fields the app writes; source and fetchMinute belong to the backend.
Json churchLinkToJson(ChurchLink link) => {'title': link.title, 'body': link.body, 'url': link.url};

WebhookDelivery? webhookDeliveryFromJson(Object? raw) {
  if (raw is! Map) return null;
  return WebhookDelivery(
    ok: raw['ok'] == true,
    status: (raw['status'] as num?)?.toInt(),
    error: _enumByNameOrNull(WebhookDeliveryError.values, raw['error']),
    event: raw['event'] as String?,
    at: readTime(raw['at']),
  );
}

T? _enumByNameOrNull<T extends Enum>(List<T> values, Object? name) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return null;
}

WebhookSettings? webhookFromJson(Json? data) {
  final url = data?['url'];
  if (url is! String) return null;
  final events = data!['events'];
  final weekly = data['weekly'];
  return WebhookSettings(
    url: url,
    calendar: events is Map && events['calendar'] == true,
    roster: events is Map && events['roster'] == true,
    weekly: WeeklyRoster(
      on: events is Map && events['weekly'] == true,
      weekday: switch (_whole(weekly is Map ? weekly['weekday'] : null)) {
        final int d when d >= DateTime.monday && d <= DateTime.sunday => d,
        _ => DateTime.monday,
      },
      hour: switch (_whole(weekly is Map ? weekly['hour'] : null)) {
        final int h when ReminderHours.valid(h) => h,
        _ => ReminderHours.usual,
      },
      skip: [
        if (weekly case {'skip': final List<dynamic> skip})
          for (final s in skip)
            if (s is String) s,
      ],
    ),
    digestHour: switch (_whole(data['digestHour'])) {
      final int h when DigestHours.valid(h) => h,
      _ => null,
    },
    calendarGroups: switch (data['calendarGroups']) {
      final List<dynamic> l => [
        for (final g in l)
          if (g is String) g,
      ],
      _ => null,
    },
    lastDelivery: webhookDeliveryFromJson(data['lastDelivery']),
  );
}

/// What `webhookSave` takes to set [hook]; null turns it off.
Json webhookSaveToJson(WebhookSettings? hook) {
  final weekly = hook?.weekly ?? const WeeklyRoster();
  return {
    'url': hook?.url,
    'events': {'calendar': hook?.calendar ?? false, 'roster': hook?.roster ?? false, 'weekly': weekly.on},
    'weekly': weeklyRosterToJson(weekly),
    'digestHour': hook?.digestHour,
    'calendarGroups': hook?.calendarGroups,
  };
}

/// What `webhookSave` takes of [w].
Json weeklyRosterToJson(WeeklyRoster w) => {'weekday': w.weekday, 'hour': w.hour, 'skip': w.skip};

PendingMember pendingMemberFromJson(String id, Json data) {
  final m = memberFromJson(id, data);
  return PendingMember(
    id: id,
    name: m.name,
    email: m.email,
    role: m.role,
    groups: m.groups,
    zones: m.zones,
    smallGroups: m.smallGroups,
    ministryStaff: m.ministryStaff,
    mutedNotifications: m.mutedNotifications,
    pastorOff: m.pastorOff,
    heardBy: {for (final u in data['heardBy'] as List? ?? const []) ?(u is String ? u : null)},
    identities: [
      if (data['identities'] is List)
        for (final i in data['identities'] as List<dynamic>) ?Identity.fromJson(i),
    ],
  );
}

/// A request without its time is as old as can be: gone.
JoinRequest joinRequestFromJson(String uid, Json data) => JoinRequest(
  uid: uid,
  name: data['name'] as String? ?? '',
  email: data['email'] as String? ?? '',
  note: data['note'] as String? ?? '',
  createdAt: readTime(data['createdAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
  rejectedAt: readTime(data['rejectedAt']),
);

ClaimAsk claimAskFromJson(String uid, Json data) => ClaimAsk(
  uid: uid,
  name: data['name'] as String? ?? '',
  pendingId: data['pendingId'] as String? ?? '',
  pendingName: data['pendingName'] as String? ?? '',
);

/// A 家人 household as functions/src/family.ts keeps it.
Household householdFromJson(String id, Json data) {
  List<String> ids(Object? v) => [for (final x in v is List ? v : const []) ?(x is String ? x : null)];
  Map<String, String> names(Object? v) => {
    if (v is Map)
      for (final e in v.entries)
        if (e.key is String && e.value is String) e.key as String: e.value as String,
  };
  return Household(
    id: id,
    people: ids(data['people']),
    noAccount: ids(data['noAccount']),
    invited: ids(data['invited']),
    invitedBy: names(data['invitedBy']),
    names: names(data['names']),
  );
}

/// Those functions/src/family.ts familyCandidates gives.
List<FamilyCandidate> familyCandidatesFromJson(Object? people) => [
  for (final p in people is List ? people : const [])
    if (p is Map && p['id'] is String)
      FamilyCandidate(id: p['id'] as String, name: p['name'] as String? ?? '', account: p['account'] == true),
];

/// A pending member's duties as functions/src/claim.ts servesOf gives them.
List<ClaimServe> claimServesFromJson(Object? serves) => [
  for (final s in serves is List ? serves : const [])
    if (s is Map)
      ClaimServe(
        day: Day.tryParse(s['dateKey'] as String?),
        service: s['service'] as String? ?? '',
        duty: s['duty'] as String? ?? '',
      ),
];

Json notificationPrefsToJson(Set<NotificationKind> muted) => {'muted': mutedToJson(muted)};

/// The update of members/{uid} that writes [prefs]: only the fields given.
Json notificationPrefsUpdate(NotificationPrefs prefs) => {
  if (prefs.muted case final muted?) 'notificationPrefs.muted': mutedToJson(muted),
  if (prefs.reminderTiming case final timing?) 'notificationPrefs.reminderTiming': timing.name,
  'notificationPrefs.reminderHour': ?prefs.reminderHour,
  'notificationPrefs.reminderDays': ?prefs.reminderDays,
};

/// The update of churches/{cid} that writes [fields]: only the fields
/// given, null ones deleted.
Json churchFieldsUpdate(ChurchFields fields) => {
  if (fields.homeName case (final name,)) 'homeName': name ?? FieldValue.delete(),
  if (fields.attendanceSince case (final since,)) 'attendanceSince': since?.key ?? FieldValue.delete(),
  if (fields.offeringSince case (final since,)) 'offeringSince': since?.key ?? FieldValue.delete(),
  if (fields.takesJoinRequests case final on?) 'joinRequestsClosed': on ? FieldValue.delete() : true,
  'country': ?fields.country,
};

/// `notificationPrefs.muted`.
List<String> mutedToJson(Set<NotificationKind> muted) => [
  for (final k in NotificationKind.values)
    if (muted.contains(k)) k.name,
];

/// A 特別活動; one with no color, a day's 每週主題. A service's always has
/// one: [missing] is what it reads as there.
EventTag? _event(Object? raw, {int? missing}) {
  if (raw is! Map || raw['name'] is! String) return null;
  final color = _whole(raw['color']);
  return EventTag(name: raw['name'] as String, color: color is int ? color : missing);
}

/// No color for a 每週主題: older app versions read it as the first.
Json _eventToJson(EventTag e) => {'name': e.name, 'color': ?e.color};

Service serviceFromJson(Json data) =>
    Service(
      id: data['id'] as String,
      name: data['name'] as String? ?? '',
      weekdays: const [],
      duties: _strings(data['duties']),
      events: [
        if (data['events'] is List)
          for (final e in data['events'] as List<dynamic>) ?_event(e, missing: 0),
      ],
      manyDuties: data['manyDuties'] is List ? _strings(data['manyDuties']) : null,
      color: data['color'] is num ? (data['color'] as num).toInt() : null,
    ).meetingOn(
      _weekdays(data),
      every: data['every'] == 2 ? 2 : 1,
      startsOn: Day.tryParse(data['startsOn'] as String?),
      monthWeeks: _monthWeeks(data['monthWeeks']),
    );

/// A service's days: `weekdays` when it meets on more than one, else
/// `weekday` alone, as older apps wrote and still read (the first of them).
List<int> _weekdays(Json data) {
  final many = {
    if (data['weekdays'] is List)
      for (final d in data['weekdays'] as List)
        if (d is num && d >= 1 && d <= 7) d.toInt(),
  };
  if (many.isNotEmpty) return [...many]..sort();
  return [(data['weekday'] as num?)?.toInt().clamp(1, 7) ?? DateTime.sunday];
}

/// Whether any of [services] meets on several days: settings/services
/// says so (`severalDays`), so firestore.rules turns away an older app's
/// write of the list, which would lose their `weekdays`.
bool severalDays(List<Service> services) => services.any((s) => s.weekdays.length > 1);

/// Whether any of [services] meets every other week or on some weeks of
/// each month: settings/services says so (`repeats`), as [severalDays].
bool repeats(List<Service> services) => services.any((s) => s.repeats);

Json serviceToJson(Service s) => {
  'id': s.id,
  'name': s.name,
  'weekday': s.weekdays.first,
  if (s.weekdays.length > 1) 'weekdays': s.weekdays,
  if (s.monthWeeks.isNotEmpty)
    'monthWeeks': s.monthWeeks
  else if (s.every == 2) ...{
    'every': 2,
    'startsOn': ?s.startsOn?.key,
  },
  // Older apps and editService still read it: a service turned off
  // (停用) before 聚會 could be deleted.
  'enabled': true,
  'duties': s.duties,
  'events': [for (final e in s.events) _eventToJson(e)],
  'manyDuties': ?s.manyDuties,
  'color': ?s.color,
};

ServiceSettings serviceSettingsFromJson(Json? data) {
  if (data == null) return const ServiceSettings(services: []);
  return ServiceSettings(
    services: [
      if (data['services'] is List)
        for (final s in data['services'] as List<dynamic>)
          // One turned off (停用) is as good as deleted: it goes at the next save.
          if (s is Map && s['id'] is String && s['enabled'] != false) serviceFromJson(Map<String, dynamic>.from(s)),
    ],
    ids: _strings(data['ids']),
  );
}

List<Duty> _duties(Object? raw) => [
  if (raw is List)
    for (final d in raw)
      if (d is Map && d['role'] is String)
        Duty(
          role: d['role'] as String,
          people: _strings(d['people']),
          uids: {
            if (d['uids'] is Map)
              for (final e in (d['uids'] as Map).entries)
                if (e.key is String && e.value is String) e.key as String: e.value as String,
          },
          groups: {
            if (d['groups'] is Map)
              for (final e in (d['groups'] as Map).entries)
                if (e.key is String && e.value is String) e.key as String: e.value as String,
          },
        ),
];

/// Returns null for a document too broken to show (no type or date, or an
/// event's roster with no event).
Roster? rosterFromJson(Json data) {
  final day = Day.tryParse(data['dateKey'] as String?);
  if (day == null) return null;
  if (data['kind'] == 'event') {
    final eventId = data['eventId'];
    if (eventId is! String || eventId.isEmpty) return null;
    final last = Day.tryParse(data['endDateKey'] as String?);
    return Roster(
      type: '',
      day: day,
      duties: _duties(data['duties']),
      forEvent: RosterEvent(
        eventId: eventId,
        title: data['title'] as String? ?? '',
        lastDay: last == null || last.isBefore(day) ? day : last,
        cancelled: data['cancelledAt'] != null,
        calendarId: data['calendarId'] as String?,
        recurringEventId: data['recurringEventId'] as String?,
        originalStart: data['originalStart'] as String?,
        groups: _eventGroups(data),
      ),
    );
  }
  final type = data['type'];
  if (type is! String || type.isEmpty) return null;
  return Roster(
    type: type,
    day: day,
    duties: _duties(data['duties']),
    // 這天自己的順序: only names, each once; a day from an older version has none.
    dutyOrder: [
      if (data['dutyOrder'] is List) ...{
        for (final role in data['dutyOrder'] as List<dynamic>)
          if (role is String) role,
      },
    ],
    events: [
      if (data['events'] is List)
        for (final e in data['events'] as List<dynamic>) ?_event(e),
    ],
    noService: data['noService'] == true,
    noServiceReason: data['noService'] == true && data['noServiceReason'] is String
        ? (data['noServiceReason'] as String).trim()
        : '',
    movedTo: data['noService'] == true ? Day.tryParse(data['movedTo'] as String?) : null,
    movedFrom: Day.tryParse(data['movedFrom'] as String?),
  );
}

/// An event's roster has no type: app versions from before 活動的服事表
/// read it as broken and leave it out. Only the backend writes
/// cancelledAt.
Json rosterToJson(Roster r) => {
  if (r.forEvent case final e?) ...{
    'kind': 'event',
    'eventId': e.eventId,
    'title': e.title,
    'endDateKey': e.lastDay.key,
    // Written back as read: the rules let the app change none of them.
    'calendarId': ?e.calendarId,
    'recurringEventId': ?e.recurringEventId,
    'originalStart': ?e.originalStart,
    // One group: `group` alone, as before #87; more also `groups`.
    'group': ?e.group,
    if (e.groups.length > 1) 'groups': e.groups,
  } else
    'type': r.type,
  'dateKey': r.day.key,
  'duties': [
    for (final d in r.duties)
      {
        'role': d.role,
        'people': d.people,
        'uids': {
          for (final e in d.uids.entries)
            if (d.people.contains(e.key)) e.key: e.value,
        },
        // 服事交給小組: only when there is one, so the days look as they did.
        if (d.groups.keys.any(d.people.contains))
          'groups': {
            for (final e in d.groups.entries)
              if (d.people.contains(e.key)) e.key: e.value,
          },
      },
  ],
  // Only a service's day with an order of its own, so other days look as they did.
  if (!r.isEvent && r.dutyOrder.isNotEmpty) 'dutyOrder': r.dutyOrder,
  'events': [for (final e in r.events) _eventToJson(e)],
  if (r.noService) 'noService': true,
  'noServiceReason': ?r.offReason,
  if (r.noService) 'movedTo': ?r.movedTo?.key,
  'movedFrom': ?r.movedFrom?.key,
};

Invite inviteFromJson(String code, Json data) => Invite(
  code: code,
  churchId: data['cid'] as String? ?? '',
  churchName: data['churchName'] as String? ?? '',
  expiresAt: readTime(data['expiresAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
  revoked: data['revoked'] as bool? ?? false,
  createdAt: readTime(data['createdAt']),
  zoneTypes: [
    if (data['zoneTypes'] is List)
      for (final t in data['zoneTypes'] as List<dynamic>)
        if (t is String) t,
  ],
);

UserProfile profileFromJson(String uid, Json data) => UserProfile(
  uid: uid,
  name: data['name'] as String? ?? '',
  email: data['email'] as String? ?? '',
  locale: data['locale'] as String?,
  appLocale: data['appLocale'] as String?,
  photoAiConsent: data['photoAiConsentAt'] != null,
  seenOn: data['seenOn'] as String?,
  notificationsSeen: {
    if (data['notificationsSeenAt'] case final Map<dynamic, dynamic> seen)
      for (final e in seen.entries)
        if ((e.key, readTime(e.value)) case (final String cid, final DateTime at)) cid: at,
  },
);

/// users/{uid}/notifications/{id}: written by functions/src/push.ts.
NotificationItem notificationFromJson(String id, Json data) => NotificationItem(
  id: id,
  churchId: data['cid'] as String? ?? '',
  kind: NotificationKind.values.asNameMap()[data['kind']],
  title: data['title'] as String? ?? '',
  body: data['body'] as String? ?? '',
  link: data['link'] as String? ?? '/home',
  at: readTime(data['at']) ?? DateTime.fromMillisecondsSinceEpoch(0),
);

CalendarSettings calendarSettingsFromJson(Json? data) => CalendarSettings(
  connected: data?['connected'] == true,
  needsReconnect: data?['needsReconnect'] == true,
  connectorLeft: data?['connectorLeft'] == true,
  connectorGone: ConnectorGone.values.asNameMap()[data?['connectorGone']],
  connectedBy: data?['connectedBy'] as String?,
  takeOverRefused: switch (data?['takeOver']) {
    {'uid': String uid, 'result': 'readonly', 'at': Timestamp at} => (uid: uid, at: at.toDate()),
    _ => null,
  },
  calendarName: data?['calendarName'] as String?,
  calendarId: data?['calendarId'] as String?,
  revision: switch (data?['updatedAt']) {
    Timestamp stamp => '${stamp.seconds}:${stamp.nanoseconds}',
    _ => null,
  },
);

/// A timed event's time comes on the church's clock with its offset
/// (functions/src/calendar.ts `inZone`): the clock's reading is the time.
final _onChurchClock = RegExp(r'^(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}(:\d{2}(\.\d+)?)?)([+-]\d{2}:\d{2})$');

DateTime _eventTime(String value, bool allDay) {
  if (allDay) return Day.parse(value.substring(0, 10)).midnight;
  final m = _onChurchClock.firstMatch(value);
  if (m == null) throw const FormatException("Calendar time requires the church's offset");
  return DateTime.parse('${m[1]}Z');
}

CalendarEvent? calendarEventFromJson(Object? raw) {
  if (raw is! Map || raw['title'] is! String || raw['start'] is! String || raw['end'] is! String) return null;
  final allDay = raw['allDay'] == true;
  try {
    return CalendarEvent(
      id: raw['id'] as String?,
      title: raw['title'] as String,
      start: _eventTime(raw['start'] as String, allDay),
      end: _eventTime(raw['end'] as String, allDay),
      allDay: allDay,
      location: raw['location'] as String?,
      description: raw['description'] as String?,
      recurringEventId: raw['recurringEventId'] as String?,
      originalStart: raw['originalStart'] as String?,
      firstOfSeries: raw['firstOfSeries'] == true,
      groups: _eventGroups(raw),
      googleOnly: raw['googleOnly'] == true,
    );
  } on FormatException {
    return null;
  }
}

/// Times go on the church's clock without an offset: the backend reads them
/// in the church's time zone.
Json calendarEventToJson(CalendarEvent e) {
  String time(DateTime t) => e.allDay ? Day(t.year, t.month, t.day).key : t.toIso8601String().substring(0, 19);
  return {
    'id': ?e.id,
    'title': e.title,
    'start': time(e.start),
    'end': time(e.end),
    'allDay': e.allDay,
    'location': ?e.location,
    'description': ?e.description,
    // Whose it is (#84, #87): none the church's. `group`, the first, is what
    // an older backend reads; `groups`, all of them, what this one does.
    'group': e.group ?? '',
    'groups': e.groups,
  };
}

/// The groups an event or its roster says (#87): `groups`, else the one
/// `group` of an older cache or document; none the church's.
List<String> _eventGroups(Map<dynamic, dynamic> data) => eventGroupsOfKeys(
  switch (data['group']) {
    final String g when g.isNotEmpty => g,
    _ => null,
  },
  switch (data['groups']) {
    final List<dynamic> l => [
      for (final g in l)
        if (g is String) g,
    ],
    _ => null,
  },
);

/// unavailable/{uid} (#91): `spans`, each {from, to, note, can}. Stretches it
/// cannot read are left out.
UnavailableDays unavailableDaysFromJson(Map<String, dynamic>? data) {
  final spans = <UnavailableSpan>[];
  for (final s in (data?['spans'] as List?) ?? const []) {
    if (s is! Map) continue;
    final (from, to) = (Day.tryParse(s['from'] as String?), Day.tryParse(s['to'] as String?));
    if (from == null || to == null || to.isBefore(from)) continue;
    spans.add(
      UnavailableSpan(
        from,
        to,
        note: s['note'] is String ? s['note'] as String : '',
        can: [for (final k in (s['can'] as List?) ?? const []) ?(k is String ? k : null)]..sort(),
        by: s['by'] is String ? s['by'] as String : null,
        byName: s['byName'] is String ? s['byName'] as String : '',
      ),
    );
  }
  return UnavailableDays(spans..sort((a, b) => a.from.compareTo(b.from)), readTime(data?['updatedAt']));
}

/// The first day of month [key] (`YYYY-MM`), if it is one.
Day? _monthOf(Object? key) => key is String && key.length == 7 ? Day.tryParse('$key-01') : null;

/// The months a member sent their 不能服事的日子 for, from their
/// unavailable/{uid}: `sentMonths` (stretches `{from, to}`, `YYYY-MM`; one
/// that is not months or ends before it begins is nothing); a doc from
/// before it has only `sentThrough`, every month through it
/// (testdata/church_rules.json, sentMonthsRead).
SentMonths sentMonthsFromJson(Map<String, dynamic>? data) {
  final kept = data?['sentMonths'];
  if (kept is List) {
    final stretches = <({Day from, Day to})>[];
    for (final s in kept) {
      if (s is! Map) continue;
      final (from, to) = (_monthOf(s['from']), _monthOf(s['to']));
      if (from != null && to != null && !to.isBefore(from)) stretches.add((from: from, to: to));
    }
    return SentMonths.joined(stretches);
  }
  return switch (_monthOf(data?['sentThrough'])) {
    final through? => SentMonths.through(through),
    _ => const SentMonths(),
  };
}

/// What 通知同工填 asked of a member, from their unavailable/{uid}; null when
/// never asked.
UnavailableAsked? unavailableAskedFromJson(Map<String, dynamic>? data) {
  final asked = data?['asked'];
  if (asked is! Map) return null;
  final (at, from, to) = ((asked['at'] as Timestamp?)?.toDate(), _monthOf(asked['from']), _monthOf(asked['to']));
  if (at == null || from == null || to == null) return null;
  return UnavailableAsked(at: at, from: from, to: to, sentMonths: sentMonthsFromJson(data));
}

/// openCovers/{requestId}_{uid} (#267); null when it cannot be read as one.
OpenCover? openCoverFromJson(Map<String, dynamic> data) {
  final day = Day.tryParse(data['dateKey'] as String?);
  if (day == null ||
      data['requestId'] is! String ||
      data['serviceId'] is! String ||
      data['duty'] is! String ||
      data['from'] is! String) {
    return null;
  }
  return OpenCover(
    requestId: data['requestId'] as String,
    serviceId: data['serviceId'] as String,
    day: day,
    duty: data['duty'] as String,
    from: data['from'] as String,
    fromName: data['fromName'] as String? ?? '',
  );
}

/// swapRequests/{id} (#92); null when it cannot be read as one.
SwapRequest? swapRequestFromJson(String id, Map<String, dynamic> data) {
  final kind = SwapKind.values.asNameMap()[data['kind']];
  final day = Day.tryParse(data['dateKey'] as String?);
  if (kind == null ||
      day == null ||
      data['serviceId'] is! String ||
      data['duty'] is! String ||
      data['from'] is! String) {
    return null;
  }
  List<String> strings(Object? v) => [
    for (final x in (v as List?) ?? const [])
      if (x is String) x,
  ];
  return SwapRequest(
    id: id,
    kind: kind,
    serviceId: data['serviceId'] as String,
    day: day,
    duty: data['duty'] as String,
    from: data['from'] as String,
    fromName: data['fromName'] as String? ?? '',
    asked: strings(data['asked']),
    passed: strings(data['passed']),
    to: data['to'] as String?,
    toName: data['toName'] as String?,
    toDay: Day.tryParse(data['toDateKey'] as String?),
    status: SwapStatus.values.asNameMap()[data['status']] ?? SwapStatus.voided,
    taker: data['taker'] as String?,
    takerName: data['takerName'] as String?,
  );
}

RosterNote rosterNoteFromJson(Json j) => RosterNote(
  text: j['text'] is String ? j['text'] as String : '',
  files: [
    for (final f in (j['files'] is List ? j['files'] as List : const []))
      if (f is Map && f['id'] is String && f['url'] is String)
        NoteFile(
          id: f['id'] as String,
          name: f['name'] is String ? f['name'] as String : f['id'] as String,
          type: f['type'] is String ? f['type'] as String : '',
          size: f['size'] is num ? (f['size'] as num).toInt() : 0,
          url: f['url'] as String,
        ),
  ],
);

/// One person's day waiting for 通知同工, from a plannedPushes entry; null
/// for the day kept for who oversees it (`role: 'overseer'`), whom 通知 N
/// 位同工 does not count, or one not read.
PlannedWait? plannedWaitFromJson(Json j) => switch (j) {
  {'role': 'overseer'} => null,
  {'rosterId': final String rosterId, 'uid': final String uid} => (
    rosterId: rosterId,
    uid: uid,
    roles: [for (final r in j['roles'] as List? ?? const []) ?(r is String ? r : null)],
  ),
  _ => null,
};
