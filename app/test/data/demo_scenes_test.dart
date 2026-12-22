import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/memory/demo_scenes.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/roster_import.dart';
import 'package:martha/domain/serve_counts.dart';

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

  test('the invited scene opens the invite link, nobody signed in', () async {
    final b = demoScene('t1-invited')!;
    expect(b.auth.currentUser, isNull);
    expect(demoSceneStart, startsWith('/c/demo/join/'));
    expect(await b.cloud.invitedChurchName(demoSceneStart!.split('/').last), '恩典之家');
    demoScene('t1-admin');
    expect(demoSceneStart, isNull);
  });

  test('a scene keeps its moment', () {
    expect(demoScene('b2-admin')!.clock().isAfter(DateTime(2027, 1, 6, 10)), isTrue);
    expect(demoScene('b2-admin')!.clock().isBefore(DateTime(2027, 1, 6, 11)), isTrue);
  });

  test('黃俊傑 serves eight Sundays running, twice on two of them; 林佳穎 is free in February', () {
    final b = demoScene('b2-admin')!;
    final rosters = b.rosters['demo']!.values;
    final serves = serveCounts(rosters, services: b.services['demo']!, from: Day(2027, 1, 1), to: Day(2027, 3, 1));
    final huang = serves.first;
    expect((huang.name, huang.days, huang.weeks, huang.twiceDays, huang.mostADay), ('黃俊傑', 8, 8, 2, 2));
    expect(serves.skip(1).every((c) => c.days < 8 && !c.longRun), isTrue);
    for (final r in rosters) {
      final names = [for (final d in r.duties) ...d.people];
      if (r.day.month == 2) expect(names, isNot(contains('林佳穎')));
      for (final other in rosters.where((o) => o.day == r.day && o.id != r.id)) {
        final both = names.toSet().intersection({for (final d in other.duties) ...d.people});
        expect(both.difference({'黃俊傑'}), isEmpty, reason: '${r.day}: only 黃俊傑 twice a day');
      }
    }
  });

  test('黃俊傑 opens the same church himself, both of 1/24 among his first five', () {
    final b = demoScene('b2-huang')!;
    expect(b.auth.currentUser?.uid, 'huang');
    final mine = [
      for (final r in b.rosters['demo']!.values)
        for (final d in r.duties)
          if (d.people.contains('黃俊傑') && !r.day.isBefore(Day(2027, 1, 6))) (r.day, r.type, d.role),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    final first = mine.take(5).toList();
    expect(first, contains((Day(2027, 1, 24), 'sunday', '司琴')));
    expect(first, contains((Day(2027, 1, 24), 'youth', '鼓')));
  });

  test('February is arranged in full to share, nobody twice a day, and 許欣怡 can take 2/14 司琴', () {
    final b = demoScene('b3-admin')!;
    final rosters = b.rosters['demo']!.values;
    expect(rosters, hasLength(4));
    for (final r in rosters) {
      final names = [for (final d in r.duties) ...d.people];
      expect(names, hasLength(8));
      expect(names.toSet(), hasLength(8), reason: '${r.day}: nobody twice a day');
      if (r.day == Day(2027, 2, 14)) expect(names, isNot(contains('許欣怡')));
    }
    expect(b.members['demo']!.values.firstWhere((m) => m.name == '許欣怡').serves('sunday', '司琴'), isTrue);
    expect(demoSceneStart, isNull);
  });

  test('the photo to import is read as that February, with 雅亭 close to 林雅婷 alone', () {
    final b = demoScene('t2-import')!;
    expect(b.rosters['demo'], isEmpty);
    expect(b.recognized, hasLength(4));
    final members = b.members['demo']!.values;
    final unknown = {
      for (final row in b.recognized)
        for (final d in (row as Map)['duties'] as List)
          for (final name in (d as Map)['people'] as List)
            if (!members.any((m) => m.name == name)) name as String,
    };
    expect(unknown, {'雅亭'});
    expect(similarMembers('雅亭', members).map((m) => m.name), ['林雅婷']);
    expect(demoSceneStart, '/rosters/import/sunday');
  });

  test('no scene named, no church', () {
    expect(demoScene(null), isNull);
    expect(demoScene('other'), isNull);
  });
}
