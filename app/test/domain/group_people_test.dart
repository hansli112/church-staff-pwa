import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/group_people.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/staff_order.dart';

const _sunday = ServiceGroup('sunday');

const _admin = Member(
  uid: 'admin',
  name: '王牧師',
  role: Role.admin,
  zones: [Zone(serviceType: 'sunday')],
);
const _mei = Member(
  uid: 'mei',
  name: '李美玉',
  zones: [
    Zone(serviceType: 'sunday', duties: ['司琴', '招待']),
  ],
);
const _hao = Member(
  uid: 'hao',
  name: '陳志豪',
  zones: [
    Zone(serviceType: 'sunday', duties: ['招待']),
  ],
);
const _john = Member(uid: 'john', name: 'John Chen');
const _amy = Member(uid: 'amy', name: '王小美');
final _lead = const Member(uid: 'lead', name: '林同工').withIdentities(const [ServiceLead('sunday')]);

Roster _served(Day day, List<Duty> duties, {String type = 'sunday'}) => Roster(type: type, day: day, duties: duties);

void main() {
  group('who served a service without being one of its 同工', () {
    test('each duty they served and how many times; its 同工 are not among them', () {
      final rosters = [
        _served(Day(2026, 10, 11), const [
          Duty(role: '招待', people: ['John Chen', '李美玉'], uids: {'John Chen': 'john', '李美玉': 'mei'}),
        ]),
        _served(Day(2026, 10, 18), const [
          Duty(role: '招待', people: ['John Chen'], uids: {'John Chen': 'john'}),
          Duty(role: '司會', people: ['John Chen'], uids: {'John Chen': 'john'}),
        ]),
      ];
      final candidates = groupCandidates(_sunday, rosters, [_mei, _john]);
      expect([for (final c in candidates) c.member.uid], ['john']);
      expect(candidates.single.served, {'招待': 2, '司會': 1});
    });

    test('most served first, then by name', () {
      final rosters = [
        _served(Day(2026, 10, 11), const [
          Duty(role: '招待', people: ['王小美'], uids: {'王小美': 'amy'}),
          Duty(role: '司會', people: ['John Chen'], uids: {'John Chen': 'john'}),
        ]),
        _served(Day(2026, 10, 18), const [
          Duty(role: '招待', people: ['王小美'], uids: {'王小美': 'amy'}),
        ]),
      ];
      expect(
        [
          for (final c in groupCandidates(_sunday, rosters, [_john, _amy])) c.member.uid,
        ],
        ['amy', 'john'],
      );
      final even = [
        _served(Day(2026, 10, 11), const [
          Duty(role: '招待', people: ['王小美', 'John Chen'], uids: {'王小美': 'amy', 'John Chen': 'john'}),
        ]),
      ];
      expect(
        [
          for (final c in groupCandidates(_sunday, even, [_amy, _john])) c.member.uid,
        ],
        ['amy', 'john'],
      );
    });

    test('the same count: by 注音, 林 before 張, though 張 has the smaller code point', () {
      const zhang = Member(uid: 'zhang', name: '張大同');
      const lin = Member(uid: 'lin', name: '林小明');
      final rosters = [
        _served(Day(2026, 10, 11), const [
          Duty(role: '招待', people: ['張大同', '林小明'], uids: {'張大同': 'zhang', '林小明': 'lin'}),
        ]),
      ];
      expect(
        [
          for (final c in groupCandidates(_sunday, rosters, [zhang, lin])) c.member.uid,
        ],
        ['lin', 'zhang'],
      );
    });

    test("another service's rosters, an event's, a name with no account and one no longer here count for nothing", () {
      final rosters = [
        _served(Day(2026, 10, 10), const [
          Duty(role: '司會', people: ['John Chen'], uids: {'John Chen': 'john'}),
        ], type: 'youth'),
        Roster(
          type: '',
          day: Day(2026, 10, 12),
          forEvent: RosterEvent(eventId: 'retreat', title: '退修會', lastDay: Day(2026, 10, 12)),
          duties: const [
            Duty(role: '招待', people: ['John Chen'], uids: {'John Chen': 'john'}),
          ],
        ),
        _served(Day(2026, 10, 18), const [
          Duty(role: '招待', people: ['訪客', '已離開'], uids: {'已離開': 'gone'}),
        ]),
      ];
      expect(groupCandidates(_sunday, rosters, [_john]), isEmpty);
    });

    test('once a day however many times their name is on a duty', () {
      final rosters = [
        _served(Day(2026, 10, 18), const [
          Duty(role: '招待', people: ['John Chen', 'John'], uids: {'John Chen': 'john', 'John': 'john'}),
        ]),
      ];
      expect(groupCandidates(_sunday, rosters, [_john]).single.served, {'招待': 1});
    });
  });

  group("a group's people", () {
    final rosters = [
      _served(Day(2026, 10, 18), const [
        Duty(role: '招待', people: ['John Chen'], uids: {'John Chen': 'john'}),
      ]),
    ];

    test('its 同工 and who may be added, each by name; for a service who served it', () {
      final people = groupPeople(_admin, [_mei, _hao, _john, _amy, _admin], _sunday, rosters: rosters);
      expect([for (final m in people.staff) m.uid], ['mei', 'hao', 'admin']);
      expect([for (final m in people.addable) m.uid], ['amy', 'john']);
      expect([for (final c in people.candidates) c.member.uid], ['john']);
    });

    test("a service's 負責人 adds and is offered only who holds no 身分", () {
      final office = const Member(uid: 'office', name: '行政').withIdentities(const [OfficeIdentity()]);
      final rostersToo = [
        ...rosters,
        _served(Day(2026, 10, 25), const [
          Duty(role: '司會', people: ['行政'], uids: {'行政': 'office'}),
        ]),
      ];
      final people = groupPeople(_lead, [_lead, _mei, _john, office], _sunday, rosters: rostersToo);
      expect([for (final m in people.addable) m.uid], ['john']);
      expect([for (final c in people.candidates) c.member.uid], ['john']);
    });

    test('行政 add anyone but are not offered who served it: that row is for who manages the group (2026-12-13)', () {
      final office = const Member(
        uid: 'office',
        name: '張行政',
        groups: {Group.rosterEditors, Group.calendarEditors},
      ).withIdentities(const [OfficeIdentity()]);
      final people = groupPeople(office, [office, _mei, _john, _amy], _sunday, rosters: rosters);
      expect([for (final m in people.addable) m.uid], ['office', 'amy', 'john']);
      expect(people.candidates, isEmpty);
    });

    test('a plain 同工 may add nobody', () {
      final people = groupPeople(_mei, [_mei, _hao, _john], _sunday, rosters: rosters);
      expect([for (final m in people.staff) m.uid], ['mei', 'hao']);
      expect(people.addable, isEmpty);
      expect(people.candidates, isEmpty);
    });

    test('a 小組 has no one who served it: its rosters are not read', () {
      const joy = SmallGroup('joy', service: 'sunday');
      const inJoy = Member(uid: 'joy1', name: '張喜樂', smallGroups: {'joy'});
      final people = groupPeople(_admin, [_mei, inJoy, _john], joy, rosters: rosters);
      expect([for (final m in people.staff) m.uid], ['joy1']);
      expect([for (final m in people.addable) m.uid], ['mei', 'john']);
      expect(people.candidates, isEmpty);
    });
  });

  group('who leads', () {
    test("a group: by name; a service's 牧者 too", () {
      final hao = _hao.withIdentities(const [
        PastorIdentity(['sunday']),
      ]);
      final mei = _mei.withIdentities(const [ServiceLead('sunday')]);
      expect(
        [
          for (final m in groupLeads(_sunday, [hao, _john, mei])) m.uid,
        ],
        ['mei', 'hao'],
      );
      expect(groupLeads(const ServiceGroup('youth'), [hao, mei]), isEmpty);
    });

    test('a 事工', () {
      final mei = _mei.withIdentities(const [MinistryLead('media')]);
      final amy = _amy.withIdentities(const [MinistryLead('media')]);
      expect(
        [
          for (final m in groupLeads(const MinistryGroup('media'), [mei, _john, amy])) m.uid,
        ],
        ['mei', 'amy'],
      );
    });

    test("a duty: its own 負責人, not the service's", () {
      final mei = _mei.withIdentities(const [DutyLead('sunday', '司琴')]);
      final hao = _hao.withIdentities(const [ServiceLead('sunday')]);
      final amy = _amy.withIdentities(const [DutyLead('sunday', '招待')]);
      expect(
        [
          for (final m in dutyLeads('sunday', '司琴', [hao, mei, amy])) m.uid,
        ],
        ['mei'],
      );
      expect(dutyLeads('youth', '司琴', [mei]), isEmpty);
    });
  });

  group("who is on a duty's list", () {
    test('by name, or in its staff order', () {
      final members = [_hao, _mei, _john];
      expect([for (final m in dutyPeople(members, 'sunday', '招待', StaffOrder())) m.uid], ['mei', 'hao']);
      final order = StaffOrder({
        '招待': ['陳志豪'],
      });
      expect([for (final m in dutyPeople(members, 'sunday', '招待', order)) m.uid], ['hao', 'mei']);
      expect([for (final m in dutyPeople(members, 'sunday', '司琴', order)) m.uid], ['mei']);
      expect(dutyPeople(members, 'youth', '招待', order), isEmpty);
    });
  });
}
