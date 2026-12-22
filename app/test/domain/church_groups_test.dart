import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/models.dart';

final _groups = ChurchGroups(
  services: const ServiceSettings(
    services: [
      Service(id: 'sunday', name: '主日崇拜', weekdays: [7]),
    ],
    ids: ['sunday', 'old'],
  ),
  ministries: const MinistrySettings(
    ministries: [Ministry(id: 'worship', name: '敬拜團')],
  ),
  smallGroups: const [SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday')],
);

void main() {
  test('every group to pick from, with its name: services in use, 事工, 小組', () {
    expect(
      [for (final g in _groups.all) (g.group.key, g.name)],
      [
        ('service:sunday', '主日崇拜'),
        ('ministry:worship', '敬拜團'),
        ('small:joy', '喜樂小組'),
      ],
    );
  });

  test('a key is looked up with its name, a 小組 with the service it is in', () {
    final joy = _groups.byKey('small:joy')!;
    expect(joy.name, '喜樂小組');
    expect((joy.group as SmallGroup).service, 'sunday');
    expect(_groups.byKey('service:old'), isNull, reason: 'deleted');
    expect(_groups.byKey('small:gone'), isNull);
    expect(_groups.byKey(''), isNull, reason: "the church's");
  });

  test("a 小組's service's 負責人 manage it once it is resolved", () {
    const lead = Member(uid: 'u', name: 'u', identities: [ServiceLead('sunday')]);
    expect(lead.managesGroup(_groups.byKey('small:joy')!.group), isTrue);
    expect(lead.managesGroup(const SmallGroup('joy')), isFalse, reason: 'its service not known');
  });

  test('what someone leads, services, then 事工, then 小組', () {
    const me = Member(
      uid: 'u',
      name: 'u',
      identities: [
        SmallGroupLead('joy'),
        MinistryLead('worship'),
        ServiceLead('sunday'),
        ServiceLead('old'),
        ServiceLead('gone'),
      ],
    );
    expect([for (final g in _groups.ledBy(me)) g.name], ['主日崇拜', '敬拜團', '喜樂小組']);
  });

  test("whose an event may be: admins and 行政 the church's first, then every group; a 負責人 their own", () {
    String names(List<NamedGroup?> gs) => [for (final g in gs) g?.name ?? '全教會'].join('、');
    const admin = Member(uid: 'a', name: 'a', role: Role.admin);
    const office = Member(
      uid: 'o',
      name: 'o',
      identities: [OfficeIdentity()],
      groups: {Group.rosterEditors, Group.calendarEditors},
    );
    const lead = Member(uid: 'u', name: 'u', identities: [MinistryLead('worship'), SmallGroupLead('joy')]);
    expect(names(_groups.eventGroupsOf(admin)), '全教會、主日崇拜、敬拜團、喜樂小組');
    expect(names(_groups.eventGroupsOf(office)), '全教會、主日崇拜、敬拜團、喜樂小組');
    expect(names(_groups.eventGroupsOf(lead)), '敬拜團、喜樂小組');
    expect(_groups.eventGroupsOf(const Member(uid: 's', name: 's')), isEmpty);
  });

  test("a duty's 負責人 makes no events: the backend lets them write none", () {
    const dutyLead = Member(uid: 'd', name: 'd', identities: [DutyLead('sunday', '攝影')]);
    expect(dutyLead.makesEvents(const []), isFalse);
    expect(_groups.eventGroupsOf(dutyLead), isEmpty);
    expect(const Member(uid: 'u', name: 'u', identities: [SmallGroupLead('joy')]).makesEvents(const []), isTrue);
  });

  test(
    "新增活動 asks a 負責人 whose it is only with more than one to pick, none chosen before, and not from a group's page",
    () {
      expect(newEventGroup(['ministry:worship', 'small:joy']), isNull, reason: 'asked');
      expect(
        newEventGroup(['ministry:worship', 'small:joy'], last: 'small:joy'),
        (key: 'small:joy'),
        reason: 'the last one chosen, changed in 屬於',
      );
      expect(
        newEventGroup(['ministry:worship', 'small:joy'], last: 'ministry:gone'),
        isNull,
        reason: 'the last one is no longer his to give it to: asked',
      );
      expect(
        newEventGroup(['ministry:worship', 'small:joy'], from: 'ministry:worship', last: 'small:joy'),
        (key: 'ministry:worship'),
        reason: "a group's page wins over the last",
      );
      expect(newEventGroup([null, 'ministry:worship'], last: 'ministry:worship'), (
        key: null,
      ), reason: 'an admin: always the church');
      expect(newEventGroup([null, 'ministry:worship']), (key: null), reason: "an admin: the church's, not asked");
      expect(newEventGroup([null, 'ministry:worship'], from: 'ministry:worship'), (key: 'ministry:worship'));
      expect(newEventGroup(['ministry:worship', 'small:joy'], from: 'small:joy'), (key: 'small:joy'));
      expect(newEventGroup(['ministry:worship']), (key: 'ministry:worship'));
      expect(newEventGroup([null]), (key: null), reason: "the church's, with no group to give it to");
      expect(newEventGroup([]), isNull, reason: 'nothing to make');
      expect(
        newEventGroup(['ministry:worship', 'small:joy'], from: 'service:sunday'),
        isNull,
        reason: 'a page of a group not mine to give it to',
      );
    },
  );
}
