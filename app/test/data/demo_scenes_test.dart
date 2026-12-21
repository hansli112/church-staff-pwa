import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/memory/demo_scenes.dart';
import 'package:martha/domain/day.dart';

void main() {
  test('a church just made has its admin alone in it, signed in', () {
    final b = demoScene('t1-admin')!;
    expect(b.members['demo']!.values.map((m) => m.name), ['張傳道']);
    expect(b.auth.currentUser?.uid, 'pastor');
  });

  test('陳志明, just joined, is asked whether the 陳志明 typed on 司琴 is them', () async {
    final b = demoScene('t1-member')!;
    final claims = await b.cloud.pendingClaims();
    expect(claims, hasLength(1));
    expect(claims.single.byName, isTrue);
    expect(claims.single.name, '陳志明');
    expect(claims.single.serves.map((s) => (s.service, s.duty)), [('主日崇拜', '司琴')]);
  });

  test("February's 不能服事的日子: twelve 同工, nine sent, 林雅婷 away on 2/14", () {
    expect(demoScene('b1-ask')!.unavailableAsked['demo'], isNull);
    final b = demoScene('b1-results')!;
    final staff = b.members['demo']!.values.where((m) => m.uid != 'pastor');
    expect(staff, hasLength(12));
    expect(b.unavailableSent['demo'], hasLength(9));
    final lin = staff.firstWhere((m) => m.name == '林雅婷');
    final span = b.unavailable['demo']![lin.uid]!.spans.single;
    expect((span.from, span.note), (Day(2027, 2, 14), '出國'));
    final piano = b.rosters['demo']!['${Day(2027, 2, 14).key}_sunday']!.duties.firstWhere((d) => d.role == '司琴');
    expect(piano.people, isEmpty, reason: 'left for the video to fill');
    for (final roster in b.rosters['demo']!.values) {
      final names = [for (final d in roster.duties) ...d.people];
      expect(names.toSet(), hasLength(names.length), reason: '${roster.day}: nobody twice a day');
    }
  });

  test('林雅婷 is asked about February and has not sent it', () {
    final b = demoScene('b1-staff')!;
    final me = b.auth.currentUser!.uid;
    expect(b.unavailableAsked['demo']![me]?.from, Day(2027, 2, 1));
    expect(b.unavailableSent['demo']![me], isNull);
  });

  test('no scene named, no church', () {
    expect(demoScene(null), isNull);
    expect(demoScene('other'), isNull);
  });
}
