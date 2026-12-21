/// Small demo churches for the short videos (#207): each [demoScene] is one
/// moment a video shows, so a recording starts there instead of in the big
/// showcase church. Only built with DEMO_SCENES; picked by the `scene` query
/// parameter. Every name is made up.
library;

import '../../domain/day.dart';
import '../../domain/models.dart';
import 'demo_data.dart';
import 'memory_backend.dart';

const _church = '恩典之家';
const _pastor = '張傳道';

/// The 主日崇拜 同工 of the 不能服事的日子 video, the third 林雅婷.
const _staff = [
  '林佳穎',
  '黃俊傑',
  '林雅婷',
  '陳志明',
  '王美玲',
  '吳家豪',
  '劉淑芬',
  '蔡怡君',
  '楊宗翰',
  '許欣怡',
  '鄭冠宇',
  '謝思妤',
];

/// Those of [_staff] who have not sent February's days.
const _notSent = {'許欣怡', '鄭冠宇', '謝思妤'};

/// The days those who sent February cannot serve, left off those days.
final _away = {
  '林雅婷': UnavailableSpan(Day(2027, 2, 14), Day(2027, 2, 14), note: '出國'),
  '王美玲': UnavailableSpan(Day(2027, 2, 21), Day(2027, 2, 21), note: '家裡有事'),
  '楊宗翰': UnavailableSpan(Day(2027, 2, 7), Day(2027, 2, 7)),
};

/// The church in [scene], or null for a scene there is none of.
///
/// - `t1-admin`: a church just made, its admin alone in it.
/// - `t1-member`: 陳志明 just joined by the link; the admin had typed
///   陳志明 on 1/3's 司琴 before, so 首頁 asks whether that is them.
/// - `b1-ask`: twelve 同工 on 主日崇拜, nobody asked about February yet.
/// - `b1-results`: February asked; nine sent, 林雅婷 away on 2/14.
/// - `b1-staff`: 林雅婷, asked about February, not sent yet.
MemoryBackend? demoScene(String? scene) => switch (scene) {
  't1-admin' => _t1(member: false),
  't1-member' => _t1(member: true),
  'b1-ask' => _b1(asked: false),
  'b1-results' => _b1(asked: true),
  'b1-staff' => _b1(asked: true, as: '林雅婷'),
  _ => null,
};

List<Service> get _services => demoServices.take(2).toList();

MemoryBackend _t1({required bool member}) {
  final b = MemoryBackend();
  final cid = b.addChurch(_church, id: 'demo');
  // No 申請加入 row: on a recording its link would show the local server.
  b.churches[cid] = b.churches[cid]!.copyWith(takesJoinRequests: false);
  b.setServices(cid, _services);
  b.addMember(
    cid,
    const Member(
      uid: 'pastor',
      name: _pastor,
      email: 'pastor@example.com',
      role: Role.admin,
    ),
  );
  if (!member) {
    _signIn(b, 'pastor', _pastor);
  } else {
    final sunday = Day(2027, 1, 3);
    final roster = Roster(
      type: 'sunday',
      day: sunday,
      duties: [
        for (final duty in _services.first.duties)
          duty == '司琴' ? const Duty(role: '司琴', people: ['陳志明'], uids: {'陳志明': 'p-chen'}) : Duty(role: duty),
      ],
    );
    b.rosters[cid]![roster.id] = roster;
    b.addPending(
      cid,
      const PendingMember(
        id: 'p-chen',
        name: '陳志明',
        zones: [
          Zone(serviceType: 'sunday', duties: ['司琴']),
        ],
      ),
      rosterIds: [roster.id],
    );
    b.addMember(
      cid,
      Member(
        uid: 'chen',
        name: '陳志明',
        email: 'chen@example.com',
        joinedAt: b.clock(),
        zones: const [Zone(serviceType: 'sunday')],
      ),
    );
    _signIn(b, 'chen', '陳志明');
  }
  b.notify();
  return b;
}

MemoryBackend _b1({required bool asked, String? as}) {
  final b = MemoryBackend();
  final cid = b.addChurch(_church, id: 'demo');
  final services = _services;
  final duties = services.first.duties;
  b.setServices(cid, services);
  b.addMember(
    cid,
    const Member(
      uid: 'pastor',
      name: _pastor,
      email: 'pastor@example.com',
      role: Role.admin,
    ),
  );
  final people = [
    for (final (i, name) in _staff.indexed)
      Member(
        uid: 's$i',
        name: name,
        email: 's$i@example.com',
        zones: [
          Zone(
            serviceType: 'sunday',
            duties: [duties[i % 8], duties[(i + 3) % 8]],
          ),
        ],
      ),
  ];
  for (final m in people) {
    b.addMember(cid, m);
  }
  // January and February's Sundays, everyone taking turns, nobody twice a
  // day; 2/14's 司琴 is left for the video to fill.
  for (var day = Day(2027, 1, 3), week = 0; !day.isAfter(Day(2027, 2, 28)); day = day.addDays(7), week++) {
    final open = day == Day(2027, 2, 14) ? duties.indexOf('司琴') : -1;
    final off = {
      for (final MapEntry(key: name, value: span) in _away.entries)
        if (span.from == day) name,
    };
    final free = [
      for (final m in people)
        if (!off.contains(m.name)) m,
    ];
    final picked = _oncePerDay(free, duties, week, skip: open)!;
    final roster = Roster(
      type: 'sunday',
      day: day,
      duties: [
        for (final (k, duty) in duties.indexed)
          if (picked[k] case final p?) Duty(role: duty, people: [p.name], uids: {p.name: p.uid}) else Duty(role: duty),
      ],
    );
    b.rosters[cid]![roster.id] = roster;
  }
  if (asked) {
    final now = b.clock();
    final feb = Day(2027, 2, 1);
    final at = now.subtract(const Duration(days: 3));
    b.unavailableAsked[cid] = {
      for (final m in people) m.uid: (at: at, from: feb, to: feb),
    };
    for (final m in people) {
      if (as == m.name || _notSent.contains(m.name)) continue;
      // January too: 不能服事的日子's overview counts this month as sent.
      (b.unavailableSent[cid] ??= {})[m.uid] = const SentMonths().add(Day(2027, 1, 1), feb);
      if (_away[m.name] case final span?) {
        (b.unavailable[cid] ??= {})[m.uid] = UnavailableDays([span], at);
      }
    }
  }
  if (as == null) {
    _signIn(b, 'pastor', _pastor);
  } else {
    final m = people.firstWhere((m) => m.name == as);
    _signIn(b, m.uid, m.name);
  }
  b.notify();
  return b;
}

/// One of [people] for each of [duties] but [skip], nobody twice, each
/// duty's turn starting [week] along its pool; null when there is none.
List<Member?>? _oncePerDay(List<Member> people, List<String> duties, int week, {int skip = -1}) {
  final picked = List<Member?>.filled(duties.length, null);
  bool fill(int k, Set<String> taken) {
    if (k == duties.length) return true;
    if (k == skip) return fill(k + 1, taken);
    final pool = [
      for (final m in people)
        if (m.serves('sunday', duties[k])) m,
    ];
    for (var n = 0; n < pool.length; n++) {
      final m = pool[(week + k + n) % pool.length];
      if (taken.contains(m.uid)) continue;
      picked[k] = m;
      if (fill(k + 1, {...taken, m.uid})) return true;
    }
    picked[k] = null;
    return false;
  }

  return fill(0, {}) ? picked : null;
}

void _signIn(MemoryBackend b, String uid, String name) {
  b.auth.signInAs('$uid@example.com', uid: uid, name: name);
  b.users[uid] = UserProfile(uid: uid, name: name, email: '$uid@example.com');
}
