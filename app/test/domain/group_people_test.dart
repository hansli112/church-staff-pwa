import 'package:flutter_test/flutter_test.dart';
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

void main() {
  group("a group's people", () {
    test('its 同工 and who may be added, each by name', () {
      final people = groupPeople(_admin, [_mei, _hao, _john, _amy, _admin], _sunday);
      expect([for (final m in people.staff) m.uid], ['mei', 'hao', 'admin']);
      expect([for (final m in people.addable) m.uid], ['amy', 'john']);
    });

    test("a service's 負責人 adds only who holds no 身分", () {
      final office = const Member(uid: 'office', name: '行政').withIdentities(const [OfficeIdentity()]);
      final people = groupPeople(_lead, [_lead, _mei, _john, office], _sunday);
      expect([for (final m in people.addable) m.uid], ['john']);
    });

    test('行政 add anyone', () {
      final office = const Member(
        uid: 'office',
        name: '張行政',
        groups: {Group.rosterEditors, Group.calendarEditors},
      ).withIdentities(const [OfficeIdentity()]);
      final people = groupPeople(office, [office, _mei, _john, _amy], _sunday);
      expect([for (final m in people.addable) m.uid], ['office', 'amy', 'john']);
    });

    test('a plain 同工 may add nobody', () {
      final people = groupPeople(_mei, [_mei, _hao, _john], _sunday);
      expect([for (final m in people.staff) m.uid], ['mei', 'hao']);
      expect(people.addable, isEmpty);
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

    test('a service: not an admin taken off it, who leads it all the same', () {
      final hao = _hao
          .copyWith(role: Role.admin)
          .withIdentities(const [AdminIdentity(), PastorIdentity(null)])
          .copyWith(pastorOff: ['youth']);
      expect(groupLeads(const ServiceGroup('youth'), [hao]), isEmpty);
      expect(
        [
          for (final m in groupLeads(_sunday, [hao])) m.uid,
        ],
        ['hao'],
      );
      expect(hao.leadsService('youth'), isTrue);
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
