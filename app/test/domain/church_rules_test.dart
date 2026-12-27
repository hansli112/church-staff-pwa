import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/languages.dart';
import 'package:martha/data/firebase/codec.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/limits.dart';
import 'package:martha/domain/meeting_time.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/offering.dart';
import 'package:martha/domain/service_changes.dart';

/// The rows functions/test/churchRules.test.ts runs too: both sides must agree.
final _rules = jsonDecode(File('../testdata/church_rules.json').readAsStringSync()) as Map<String, dynamic>;

List<Map<String, dynamic>> _rows(String name) => (_rules[name] as List).cast<Map<String, dynamic>>();

List<String> _strings(Object? v) => (v as List).cast<String>();

/// An event's groups in an eventWriting row (#87): none is no event, a string
/// the one group's list ('' the church's, none), a list as it is.
List<String>? _groupsOf(Object? v) => switch (v) {
  null => null,
  '' => const [],
  final String g => [g],
  final List<dynamic> l => l.cast<String>(),
  _ => throw ArgumentError('$v'),
};

/// The first day of month [m] (`YYYY-MM`), as the app keeps one; null for null.
Day? _month(Object? m) => m == null ? null : Day.parse('$m-01');

SentMonths _sent(Object? stretches) => SentMonths([
  for (final s in stretches as List) (from: _month(s['from'])!, to: _month(s['to'])!),
]);

/// A member with the fields of row [f]: role, groups, 身分 and what they lead.
Member _member(String uid, Map<String, dynamic> f) => Member(
  uid: uid,
  name: uid,
  role: Role.values.byName(f['role'] as String? ?? 'staff'),
  groups: {for (final g in _strings(f['groups'] ?? const [])) ?Group.byId(g)},
  identities: [
    for (final i in (f['identities'] as List?) ?? const []) ?Identity.fromJson(i),
    for (final t in _strings(f['leadTypes'] ?? const [])) ServiceLead(t),
    for (final m in _strings(f['leadMinistries'] ?? const [])) MinistryLead(m),
    for (final g in _strings(f['leadSmallGroups'] ?? const [])) SmallGroupLead(g),
    for (final d in _strings(f['leadDuties'] ?? const [])) ?DutyLead.parse(d),
  ],
);

/// A roster's duties as row [v] has them.
List<Duty> _duties(Object? v) => [
  for (final d in (v as List).cast<Map<String, dynamic>>())
    Duty(
      role: d['role'] as String,
      people: (d['people'] as List).cast<String>(),
      uids: (d['uids'] as Map).cast<String, String>(),
      groups: ((d['groups'] ?? const {}) as Map).cast<String, String>(),
    ),
];

/// Stretches as an unavailableJoin or canRename row writes them.
UnavailableDays _away(Object? spans) => unavailableDaysFromJson({'spans': spans});

List<Map<String, Object>> _written(UnavailableDays days) => [
  for (final s in days.spans)
    {
      'from': s.from.key,
      'to': s.to.key,
      'note': s.note,
      if (s.can.isNotEmpty) 'can': s.can,
      'by': ?s.by,
      if (s.by != null) 'byName': s.byName,
    },
];

void main() {
  group('unavailableJoin', () {
    for (final r in _rows('unavailableJoin')) {
      test(r['why'] as String, () {
        final joined = _away(r['member']).joined(_away(r['pending']), limit: Limits.unavailableSpans);
        expect(_written(joined), r['after']);
      });
    }
  });

  group('canRename', () {
    for (final r in _rows('canRename')) {
      test(r['why'] as String, () {
        final renamed = _away(
          r['spans'],
        ).withCanRenamed(r['service'] as String, r['from'] as String, r['to'] as String);
        expect(renamed == null ? null : _written(renamed), r['after']);
      });
    }
  });

  test("a new church starts with the default services, in its maker's language", () {
    final rules = _rules['defaultServices'] as Map<String, dynamic>;
    expect(rules.keys, [for (final l in AppLanguage.values) l.tag]);
    for (final l in AppLanguage.values) {
      expect([for (final s in defaultServices[l]!) serviceToJson(s)], rules[l.tag], reason: l.tag);
    }
  });

  // Not through meetingTimeFromJson: it drops the weeks it does not know first.
  group('meetingTime', () {
    for (final r in _rows('meetingTime')) {
      test(r['why'] as String, () {
        final t = r['time'] as Map<String, dynamic>;
        final startsOn = t['startsOn'] as String?;
        final day = startsOn == null ? null : Day.tryParse(startsOn);
        // A day that is not a date cannot be a Day: the app never has one.
        if (startsOn != null && day == null) {
          expect(r['smallGroup'], isNull, reason: 'not a date');
          expect(r['gathering'], false, reason: 'not a date');
          return;
        }
        final time = MeetingTime(
          weekday: t['weekday'] as int?,
          every: t['every'] as int? ?? 1,
          startsOn: day,
          monthWeeks: [...?(t['monthWeeks'] as List?)?.cast<int>()],
        );
        final kept = meetingTimeOf(time);
        expect(
          kept == null
              ? null
              : {
                  if (kept.weekday != null) 'weekday': kept.weekday,
                  if (kept.every != 1) 'every': kept.every,
                  if (kept.monthWeeks.isNotEmpty) 'monthWeeks': kept.monthWeeks,
                  if (kept.startsOn != null) 'startsOn': kept.startsOn.toString(),
                },
          r['smallGroup'],
        );
        final before = r['before'] as Map<String, dynamic>?;
        final was = before == null
            ? null
            : MeetingTime(
                weekday: before['weekday'] as int?,
                every: before['every'] as int? ?? 1,
                startsOn: Day.parse(before['startsOn'] as String),
                monthWeeks: [...?(before['monthWeeks'] as List?)?.cast<int>()],
              );
        expect(gatheringTimeOk(time, was: was, restored: r['restored'] == true), r['gathering']);
      });
    }
  });

  group('dutyRename', () {
    for (final r in _rows('dutyRename')) {
      test(r['why'] as String, () {
        expect(
          validDutyRename(
            before: _strings(r['before']),
            after: _strings(r['after']),
            from: r['from'] as String,
            to: r['to'] as String,
          ),
          r['ok'],
        );
      });
    }
  });

  group('rosterIdentity', () {
    for (final r in _rows('rosterIdentity')) {
      test(r['why'] as String, () {
        final roster = Roster(
          type: 'sunday',
          day: Day(2026, 10, 18),
          duties: [
            for (final d in (r['duties'] as List).cast<Map<String, dynamic>>())
              Duty(
                role: d['role'] as String,
                people: _strings(d['people']),
                uids: (d['uids'] as Map).cast<String, String>(),
                groups: ((d['groups'] as Map?) ?? const {}).cast<String, String>(),
              ),
          ],
        );
        expect(
          roster.dutiesOf(uid: r['uid'] as String, smallGroups: _strings(r['smallGroups'] ?? const []).toSet()),
          r['holds'],
        );
      });
    }
  });

  group('movedMembers', () {
    for (final r in _rows('movedMembers')) {
      test(r['why'] as String, () {
        final m = movedMember(id: 'old', name: '李美玉', email: '', source: r['in'] as Map<String, dynamic>);
        final out = r['out'] as Map<String, dynamic>;
        expect(m.role.name, out['role']);
        expect([for (final g in m.groups) g.id], out['groups']);
        expect([
          for (final z in m.zones) {'serviceType': z.serviceType, 'duties': z.duties, 'smallGroups': z.smallGroups},
        ], out['zones']);
        expect([for (final k in m.mutedNotifications) k.name], out['muted']);
      });
    }
  });

  group('memberIdentities', () {
    for (final r in _rows('memberIdentities')) {
      test(r['why'] as String, () {
        final m = memberFromJson('u', {'name': 'u', ...r['doc'] as Map<String, dynamic>});
        expect([for (final i in m.identities) i.toJson()], r['identities']);
      });
    }
  });

  group('identityProjection', () {
    for (final r in _rows('identityProjection')) {
      test(r['why'] as String, () {
        final m = Member(uid: 'u', name: 'u', role: Role.values.byName(r['role'] as String)).withIdentities([
          for (final i in r['identities'] as List) ?Identity.fromJson(i),
        ]);
        final json = memberToJson(m);
        expect({for (final k in (r['out'] as Map).keys) k: json[k]}, r['out']);
      });
    }
  });

  group('leadStaff', () {
    for (final r in _rows('leadStaff')) {
      test(r['why'] as String, () {
        final m = memberFromJson('u', {'name': 'u', ...r['doc'] as Map<String, dynamic>}).withIdentities([
          for (final i in r['identities'] as List) ?Identity.fromJson(i),
        ]);
        final json = memberToJson(m);
        expect({for (final k in (r['out'] as Map).keys) k: json[k]}, r['out']);
      });
    }
  });

  group('rosterEditing', () {
    for (final r in _rows('rosterEditing')) {
      test(r['why'] as String, () {
        final member = Member(
          uid: 'u',
          name: '美玉',
          role: Role.values.byName(r['role'] as String),
          groups: {for (final g in _strings(r['groups'])) Group.values.firstWhere((x) => x.id == g)},
          zones: [for (final t in _strings(r['zoneTypes'])) Zone(serviceType: t)],
          identities: [
            for (final t in _strings(r['leadTypes'])) ServiceLead(t),
            for (final m in _strings(r['leadMinistries'])) MinistryLead(m),
            for (final g in _strings(r['leadSmallGroups'] ?? const [])) SmallGroupLead(g),
            for (final d in _strings(r['leadDuties'] ?? const [])) ?DutyLead.parse(d),
          ],
        );
        final roster = r['roster'] as String;
        // The services every runner's church has.
        expect(
          roster == 'event'
              ? member.canEditEventRoster(
                  (r['eventGroups'] as List?)?.cast<String>() ?? [?(r['eventGroup'] as String?)],
                )
              : member.editsRostersOf(roster, const ['sunday', 'youth']),
          r['may'],
        );
      });
    }
  });

  group('memberListReading', () {
    for (final r in _rows('memberListReading')) {
      test(
        r['why'] as String,
        () => expect(_member('u', r['member'] as Map<String, dynamic>).readsMembers(const []), r['reads']),
      );
    }
  });

  group('unavailableReading', () {
    for (final r in _rows('unavailableReading')) {
      test(
        r['why'] as String,
        () => expect(_member('u', r['member'] as Map<String, dynamic>).arrangesRosters(const []), r['reads']),
      );
    }
  });

  group('noteUploading', () {
    for (final r in _rows('noteUploading')) {
      test(
        r['why'] as String,
        () => expect(_member('u', r['member'] as Map<String, dynamic>).uploadsNoteFiles, r['uploads']),
      );
    }
  });

  group('unavailableWriting', () {
    for (final r in _rows('unavailableWriting')) {
      test(r['why'] as String, () {
        final member = _member('u', r['member'] as Map<String, dynamic>);
        final writes = switch (r['target']) {
          'self' => true,
          final target => member.writesUnavailableFor(pending: target == 'pending', current: const []),
        };
        expect(writes, r['writes']);
      });
    }
  });

  group('askedToFill', () {
    for (final r in _rows('askedToFill')) {
      test(r['why'] as String, () {
        final caller = r['caller'] as Map<String, dynamic>;
        final service = r['service'] as String;
        final members = [
          for (final m in r['members'] as List)
            Member(
              uid: m['uid'] as String,
              name: m['uid'] as String,
              zones: [
                for (final z in m['zones'] as List)
                  Zone(serviceType: z['serviceType'] as String, duties: _strings(z['duties'])),
              ],
            ),
        ];
        final arranges = _member(caller['uid'] as String, caller).arranges(service);
        expect([for (final m in askedToFill(members, service, arranges, caller['uid'] as String)) m.uid], r['asked']);
      });
    }
  });

  group('askedMonths', () {
    ({Day from, Day to})? months(Object? m) => switch (m) {
      final Map<String, dynamic> m => (from: _month(m['from'])!, to: _month(m['to'])!),
      _ => null,
    };
    for (final r in _rows('askedMonths')) {
      test(r['why'] as String, () {
        expect(
          askedMonths(
            months(r['ask'])!,
            before: months(r['before']),
            sent: _sent(r['sent']),
            thisMonth: _month(r['thisMonth'])!,
          ),
          months(r['months']),
        );
      });
    }
  });

  group('sentOnSend', () {
    for (final r in _rows('sentOnSend')) {
      test(r['why'] as String, () {
        final asked = r['asked'] as Map<String, dynamic>?;
        expect(
          sentOnSend(asked == null ? null : (from: _month(asked['from'])!, to: _month(asked['to'])!), _sent(r['sent'])),
          _sent(r['after']),
        );
      });
    }
  });

  group('sentCovers', () {
    for (final r in _rows('sentCovers')) {
      test(r['why'] as String, () {
        expect(_sent(r['sent']).covers(_month(r['from'])!, _month(r['to'])!), r['covers']);
      });
    }
  });

  group('sentMonthsRead', () {
    for (final r in _rows('sentMonthsRead')) {
      test(r['why'] as String, () {
        expect(sentMonthsFromJson({'sentMonths': r['sentMonths'], 'sentThrough': r['sentThrough']}), _sent(r['sent']));
      });
    }
  });

  group('ledDuties', () {
    Roster? day(Object? duties, Object? events) => duties == null
        ? null
        : Roster(
            type: 'sunday',
            day: Day(2030, 10, 6),
            duties: [
              for (final d in duties as List) Duty(role: d['role'] as String, people: _strings(d['people'])),
            ],
            events: [
              for (final e in (events as List?) ?? const [])
                EventTag(name: e['name'] as String, color: e['color'] as int),
            ],
          );
    for (final r in _rows('ledDuties')) {
      test(r['why'] as String, () {
        expect(
          mayChangeLedDuties(
            _strings(r['roles']).toSet(),
            day(r['before'], r['beforeEvents']),
            day(r['after'], r['afterEvents']),
          ),
          r['may'],
        );
      });
    }
  });

  group('ledDutyAdding', () {
    Roster? day(Object? duties) => duties == null
        ? null
        : Roster(
            type: 'sunday',
            day: Day(2030, 10, 6),
            duties: [
              for (final d in duties as List) Duty(role: d['role'] as String, people: _strings(d['people'])),
            ],
          );
    for (final r in _rows('ledDutyAdding')) {
      test(r['why'] as String, () {
        expect(
          mayAddLedDuty(
            ministryLead: r['ministryLead'] as bool,
            roles: _strings(r['roles']).toSet(),
            template: _strings(r['template']),
            before: day(r['before']),
            after: day(r['after']),
          ),
          r['may'],
        );
      });
    }
  });

  group('groupMembership', () {
    const member = _member;
    for (final r in _rows('groupMembership')) {
      test(r['why'] as String, () {
        final g = r['group'] as Map<String, dynamic>;
        final ChurchGroup group = g['smallGroup'] is String
            ? SmallGroup(g['smallGroup'] as String, service: g['service'] as String?)
            : g['ministry'] is String
            ? MinistryGroup(g['ministry'] as String)
            : ServiceGroup(g['service'] as String);
        expect(
          member(
            'caller',
            r['caller'] as Map<String, dynamic>,
          ).mayMove(member('target', r['target'] as Map<String, dynamic>), group),
          r['may'],
        );
      });
    }
  });

  group('dutyListEditing', () {
    for (final r in _rows('dutyListEditing')) {
      test(r['why'] as String, () {
        final caller = _member('caller', r['caller'] as Map<String, dynamic>);
        expect(
          caller.editsDutyList(r['service'] as String, r['duty'] as String),
          r['may'],
        );
      });
    }
  });

  group('serviceDutyEditing', () {
    for (final r in _rows('serviceDutyEditing')) {
      test(r['why'] as String, () {
        final caller = _member('caller', r['caller'] as Map<String, dynamic>);
        expect(
          caller.editsService(r['service'] as String, {...(r['changes'] as List).cast<String>()}),
          r['may'],
        );
      });
    }
  });

  group('eventWriting', () {
    for (final r in _rows('eventWriting')) {
      test(r['why'] as String, () {
        final m = _member('u', r['member'] as Map<String, dynamic>);
        expect(m.mayWriteEvent(_groupsOf(r['before']), _groupsOf(r['after'])), r['may']);
      });
    }
  });

  group('smallGroupEditing', () {
    for (final r in _rows('smallGroupEditing')) {
      test(r['why'] as String, () {
        final m = _member('u', r['member'] as Map<String, dynamic>);
        expect(m.mayEditSmallGroup(r['before'] as String?, r['after'] as String?), r['may']);
      });
    }
  });

  group('smallGroupScheduling', () {
    for (final r in _rows('smallGroupScheduling')) {
      test(r['why'] as String, () {
        final m = _member('u', r['member'] as Map<String, dynamic>);
        expect(
          m.schedulesSmallGroup(SmallGroup(r['smallGroup'] as String, service: r['service'] as String)),
          r['may'],
        );
      });
    }
  });

  group('attendanceAccess', () {
    for (final r in _rows('attendanceAccess')) {
      test(r['why'] as String, () {
        final m = _member('u', r['member'] as Map<String, dynamic>);
        final group = switch (ChurchGroup.parse(r['group'] as String)!) {
          SmallGroup(:final id) => SmallGroup(id, service: r['smallGroupService'] as String?),
          final g => g,
        };
        final fillers = [if (r['filler'] == true) m.uid];
        expect(m.fillsAttendance(group, fillers), r['writes'], reason: 'writes');
        expect(m.readsAttendance(group, fillers), r['reads'], reason: 'reads');
        expect(m.writesAttendance(group), r['manages'] ?? r['writes'], reason: 'manages');
      });
    }
  });

  group('offeringAccess', () {
    for (final r in _rows('offeringAccess')) {
      test(r['why'] as String, () {
        final m = _member('u', r['member'] as Map<String, dynamic>);
        final config = OfferingAccess(finance: [if (r['finance'] == true) m.uid], officeSees: r['officeSees'] == true);
        expect(m.seesOffering(config, 'sunday'), r['sees'], reason: 'sees');
        expect(m.writesOffering(config, 'sunday', [if (r['filler'] == true) m.uid]), r['writes'], reason: 'writes');
        expect(m.switchesOffering(config, 'sunday'), r['switches'], reason: 'switches its 奉獻統計');
      });
    }
  });

  group('offeringChange', () {
    for (final r in _rows('offeringChange')) {
      test(r['why'] as String, () {
        expect(
          mayChangeOffering(
            sees: r['sees'] as bool,
            today: Day.parse(r['today'] as String),
            day: Day.parse(r['day'] as String),
            wasBy: r['wasBy'] as String?,
            uid: r['uid'] as String,
          ),
          r['ok'],
        );
      });
    }
  });

  group('dutyFillers', () {
    for (final r in _rows('dutyFillers')) {
      test(r['why'] as String, () {
        final duties = _duties(r['duties']);
        final holders = dutyHolders(duties, (r['roles'] as List).cast<String>()).toList()..sort();
        expect(holders, r['holders']);
      });
    }
  });

  group('attendanceFillersOn', () {
    for (final r in _rows('attendanceFillersOn')) {
      test(r['why'] as String, () {
        final m = _member('u', r['member'] as Map<String, dynamic>);
        final group = switch (ChurchGroup.parse(r['group'] as String)!) {
          SmallGroup(:final id) => SmallGroup(id, service: r['smallGroupService'] as String?),
          final g => g,
        };
        final fillers = AttendanceFillers(
          group,
          fillers: [if (r['filler'] == true) m.uid],
          fillerDuties: _strings(r['fillerDuties'] ?? const []),
          duties: {if (r['rosterDay'] != null) Day.parse(r['rosterDay'] as String): _duties(r['duties'])},
        );
        final day = Day.parse(r['day'] as String? ?? '2030-10-06');
        expect(fillers.fillsOn(m, day), r['fillsOn'], reason: 'fillsOn');
        expect(fillers.mayRead(m), r['mayRead'], reason: 'mayRead');
      });
    }
  });

  group('attendanceReminded', () {
    for (final r in _rows('attendanceReminded')) {
      test(r['why'] as String, () {
        final m = _member('u', r['member'] as Map<String, dynamic>);
        expect(
          m.remindedOf(r['group'] as String, [if (r['filler'] == true) m.uid], [if (r['leadOff'] == true) m.uid]),
          r['reminded'],
        );
      });
    }
  });

  group('attendanceDue', () {
    for (final r in _rows('attendanceDue')) {
      test(r['why'] as String, () {
        final meets = r['meets'] as Map<String, dynamic>;
        final pauses = (r['pauses'] as List? ?? const []).cast<Map<String, dynamic>>();
        expect(
          attendanceDue(
            Meets(
              weekday: meets['weekday'] as int?,
              weekdays: (meets['weekdays'] as List? ?? const []).cast<int>(),
              roster: meets['roster'] as bool?,
              every: meets['every'] as int? ?? 1,
              startsOn: Day.tryParse(meets['startsOn'] as String?),
              monthWeeks: (meets['monthWeeks'] as List? ?? const []).cast<int>(),
              movedIn: meets['movedIn'] as bool? ?? false,
              movedOut: meets['movedOut'] as bool? ?? false,
            ),
            since: Day.parse(r['since'] as String),
            pauses: [
              for (final p in pauses)
                AttendancePause(from: Day.parse(p['from'] as String), until: Day.parse(p['until'] as String)),
            ],
            moves: {
              for (final e in (r['moves'] as Map<String, dynamic>? ?? const {}).entries)
                Day.parse(e.key): Day.parse(e.value as String),
            },
            day: Day.parse(r['day'] as String),
          ),
          r['due'],
        );
      });
    }
  });

  group('serviceShape', () {
    for (final r in _rows('serviceShape')) {
      test(r['why'] as String, () {
        final service = Service(
          id: 's',
          name: '聚會',
          weekdays: const [DateTime.sunday],
          duties: (r['duties'] as List).cast<String>(),
          events: [
            for (final e in (r['events'] as List).cast<Map<String, dynamic>>())
              EventTag(name: e['name'] as String, color: e['color'] as int),
          ],
          manyDuties: (r['manyDuties'] as List?)?.cast<String>(),
          color: r['color'] as int?,
        );
        expect(validServiceShape(service), r['ok']);
      });
    }
  });

  group('serviceTime', () {
    for (final r in _rows('serviceTime')) {
      test(r['why'] as String, () {
        final service = Service(
          id: 's',
          name: '聚會',
          weekdays: (r['weekdays'] as List).cast<int>(),
          every: r['every'] as int? ?? 1,
          startsOn: Day.tryParse(r['startsOn'] as String?),
          monthWeeks: (r['monthWeeks'] as List?)?.cast<int>() ?? const [],
        );
        expect(validServiceTime(service), r['ok']);
      });
    }
  });

  group('serviceMeets', () {
    for (final r in _rows('serviceMeets')) {
      test(r['why'] as String, () {
        final meets = serviceMeets(
          (r['weekdays'] as List).cast<int>(),
          roster: r['roster'] as bool,
          noService: r['noService'] as bool? ?? false,
          movedIn: r['movedIn'] as bool? ?? false,
          movedOut: r['movedOut'] as bool? ?? false,
          time: serviceTimeFromJson(r['time'] as Map<String, dynamic>?),
          weeks: switch (r['service']) {
            final Map<String, dynamic> w => (
              every: w['every'] as int? ?? 1,
              startsOn: Day.tryParse(w['startsOn'] as String?),
              monthWeeks: (w['monthWeeks'] as List?)?.cast<int>() ?? const <int>[],
            ),
            _ => null,
          },
        );
        expect(
          attendanceDue(meets, since: Day.parse(r['since'] as String), day: Day.parse(r['day'] as String)),
          r['due'],
        );
      });
    }
  });

  group('joinRequestState', () {
    for (final r in _rows('joinRequestState')) {
      test(r['why'] as String, () {
        final state = JoinRequest.standing((r['daysAgo'] as num).toDouble(), rejected: r['rejected'] as bool);
        expect(state?.name, r['state']);
      });
    }
  });

  group('unreadNotifications', () {
    DateTime minute(Object? m) => DateTime.utc(2026).add(Duration(minutes: (m as num).toInt()));
    for (final r in _rows('unreadNotifications')) {
      test(r['why'] as String, () {
        final items = [
          for (final (i, n) in (r['items'] as List<dynamic>).indexed)
            NotificationItem(
              id: '$i',
              churchId: (n as Map<String, dynamic>)['cid'] as String,
              kind: NotificationKind.reminder,
              title: '',
              body: '',
              link: '/home',
              at: minute(n['at']),
            ),
        ];
        final seen = {for (final e in (r['seen'] as Map<String, dynamic>).entries) e.key: minute(e.value)};
        expect(unreadNotifications(items, seen), r['unread']);
      });
    }
  });
}
