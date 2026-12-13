import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/models.dart';

void main() {
  const sunday = ServiceGroup('sunday');
  const youth = ServiceGroup('youth');
  const worship = MinistryGroup('worship');
  const care = MinistryGroup('care');

  test('an admin changes the color of any 聚會 and 事工', () {
    const admin = Member(uid: 'a', name: '王牧師', role: Role.admin);
    for (final g in [sunday, youth, worship, care]) {
      expect(admin.editsGroupColor(g), isTrue, reason: g.key);
    }
  });

  test("a service's 負責人 changes that service's only", () {
    const lead = Member(uid: 'l', name: '林同工', identities: [ServiceLead('sunday')]);
    expect(lead.editsGroupColor(sunday), isTrue);
    expect(lead.editsGroupColor(youth), isFalse);
    expect(lead.editsGroupColor(worship), isFalse);
  });

  test("a 事工's 負責人 changes that 事工's only", () {
    const lead = Member(uid: 'l', name: '陳志豪', identities: [MinistryLead('worship')]);
    expect(lead.editsGroupColor(worship), isTrue);
    expect(lead.editsGroupColor(care), isFalse);
    expect(lead.editsGroupColor(sunday), isFalse);
  });

  test('the whole church’s 牧者 changes every 聚會, no 事工 (as the settings page and the backend do)', () {
    const pastor = Member(uid: 'p', name: '林牧師', identities: [PastorIdentity(null)], groups: {Group.pastors});
    expect(pastor.editsGroupColor(sunday), isTrue);
    expect(pastor.editsGroupColor(youth), isTrue);
    expect(pastor.editsGroupColor(worship), isFalse);
  });

  test('a 小組, a 其他聚會 and a plain 同工 have none to change', () {
    const lead = Member(uid: 'l', name: '小組長', identities: [SmallGroupLead('joy')]);
    expect(lead.editsGroupColor(const SmallGroup('joy')), isFalse);
    expect(lead.editsGroupColor(const GatheringGroup('g')), isFalse);
    const plain = Member(uid: 'm', name: '李美玉');
    expect(plain.editsGroupColor(sunday), isFalse);
    expect(plain.editsGroupColor(worship), isFalse);
  });
}
