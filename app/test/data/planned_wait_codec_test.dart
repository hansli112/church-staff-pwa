import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/firebase/codec.dart';

/// 安排服事's plannedPushes as Firestore keeps them (functions/src/rosterNewsQueue.ts):
/// one person's day waiting for 通知同工, or the day kept for who oversees it.
void main() {
  test('one person’s day: what they had on it before', () {
    final wait = plannedWaitFromJson({
      'cid': 'C1',
      'rosterId': '2026-12-06_sunday',
      'uid': 'mei',
      'roles': ['司琴', 3],
      'serviceId': 'sunday',
      'sendAt': null,
    })!;
    expect((wait.rosterId, wait.uid), ('2026-12-06_sunday', 'mei'));
    expect(wait.roles, ['司琴']);
    expect(plannedWaitFromJson({'rosterId': 'r', 'uid': 'mei'})!.roles, isEmpty);
  });

  test('the day kept for who oversees it is no one’s to count, even with a uid', () {
    expect(plannedWaitFromJson({'cid': 'C1', 'rosterId': 'r', 'role': 'overseer', 'dutiesBefore': []}), isNull);
    expect(plannedWaitFromJson({'rosterId': 'r', 'uid': 'pastor', 'role': 'overseer'}), isNull);
  });

  test('one not read', () {
    expect(plannedWaitFromJson({'rosterId': 'r'}), isNull);
    expect(plannedWaitFromJson({'uid': 3, 'rosterId': 'r'}), isNull);
  });
}
