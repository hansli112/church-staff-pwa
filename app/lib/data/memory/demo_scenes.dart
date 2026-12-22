/// Small demo churches for the short videos (#207): each [demoScene] is one
/// moment a video shows, so a recording starts there instead of in the big
/// showcase church. Only built with DEMO_SCENES; picked by the `scene` query
/// parameter on the web, or by the `tmp/demo_scene` file in the native app.
/// Every name is made up.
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

/// Where [demoScene]'s scene opens, when not the home page: set by it, read
/// by the router.
String? demoSceneStart;

/// The church in [scene], or null for a scene there is none of. Its clock
/// starts at the scene's moment and runs on from there.
///
/// - `t1-admin`: a church just made, its admin alone in it.
/// - `t1-invited`: nobody signed in, opening 恩典之家's invite link.
/// - `t1-member`: 陳志明 just joined by the link; the admin had typed
///   陳志明 on 1/3's 司琴 before, so 首頁 asks whether that is them.
/// - `b1-ask`: twelve 同工 on 主日崇拜, nobody asked about February yet.
/// - `b1-results`: February asked; nine sent, 林雅婷 away on 2/14.
/// - `b1-staff`: 林雅婷, asked about February, not sent yet.
/// - `b2-admin`: 黃俊傑 on every Sunday for eight weeks, twice on 1/24
///   and 2/14 (主日崇拜 司琴, 青年崇拜 鼓); 林佳穎 free all February.
/// - `b2-huang`: the same church as 黃俊傑, whose 首頁 lists both of 1/24's.
/// - `b3-admin`: February's 主日崇拜 arranged in full ([_february]), its
///   picture not shared yet; 許欣怡 can take 2/14's 司琴.
/// - `t2-import`: the same February still blank, on 照片匯入: any photo
///   chosen is read as [_february], 2/21's 司琴 written 雅亭.
MemoryBackend? demoScene(String? scene) {
  demoSceneStart = switch (scene) {
    't1-invited' => '/c/demo/join/$_inviteCode',
    't2-import' => '/rosters/import/sunday',
    _ => null,
  };
  return switch (scene) {
    't1-admin' => _t1(member: false, at: _from(DateTime(2026, 12, 29, 10))),
    't1-invited' => _t1(member: false, invited: true, at: _from(DateTime(2026, 12, 29, 10))),
    't1-member' => _t1(member: true, at: _from(DateTime(2026, 12, 29, 10))),
    'b1-ask' => _b1(asked: false, at: _from(DateTime(2027, 1, 15, 10))),
    'b1-results' => _b1(asked: true, at: _from(DateTime(2027, 1, 15, 10))),
    'b1-staff' => _b1(asked: true, as: '林雅婷', at: _from(DateTime(2027, 1, 15, 10))),
    'b2-admin' => _b2(at: _from(DateTime(2027, 1, 6, 10))),
    'b2-huang' => _b2(as: '黃俊傑', at: _from(DateTime(2027, 1, 6, 10))),
    'b3-admin' => _month(arranged: true, at: _from(DateTime(2027, 2, 1, 10))),
    't2-import' => _month(arranged: false, at: _from(DateTime(2027, 2, 1, 10))),
    _ => null,
  };
}

/// A clock at [start] when the scene opens, running on from there.
DateTime Function() _from(DateTime start) {
  final since = Stopwatch()..start();
  return () => start.add(since.elapsed);
}

const _inviteCode = 'GRACE7';

List<Service> get _services => demoServices.take(2).toList();

MemoryBackend _t1({required bool member, bool invited = false, required DateTime Function() at}) {
  final b = MemoryBackend(clock: at);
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
  if (invited) {
    b.invites[_inviteCode] = Invite(
      code: _inviteCode,
      churchId: cid,
      churchName: _church,
      expiresAt: b.clock().add(const Duration(days: 30)),
      zoneTypes: const ['sunday'],
    );
  } else if (!member) {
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

MemoryBackend _b1({required bool asked, String? as, required DateTime Function() at}) {
  final b = MemoryBackend(clock: at);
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
  // January's Sundays, everyone taking turns, nobody twice a day; once
  // February's been asked about it's filled in too, bar 2/14's 司琴 left
  // for the video to fill. Before that February is still blank.
  final last = asked ? Day(2027, 2, 28) : Day(2027, 1, 31);
  for (var day = Day(2027, 1, 3), week = 0; !day.isAfter(last); day = day.addDays(7), week++) {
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

/// 主日崇拜 and, the same Sunday, 青年崇拜.
const _b2Services = [
  Service(
    id: 'sunday',
    name: '主日崇拜',
    weekdays: [DateTime.sunday],
    duties: ['司會', '敬拜主領', '司琴', '鼓', '音控', '投影', '招待', '奉獻'],
  ),
  Service(
    id: 'youth',
    name: '青年崇拜',
    weekdays: [DateTime.sunday],
    duties: ['敬拜主領', '吉他', '鼓', '投影'],
  ),
];

/// Everyone but 黃俊傑 and 林佳穎, serving every other week.
const _b2Staff = [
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
  '張家瑋',
  '李佩珊',
  '周柏翰',
  '徐子涵',
  '何承恩',
  '高詩涵',
  '羅文傑',
  '曾雅琪',
  '彭志豪',
  '蕭宇晴',
  '簡信宏',
  '賴佳慧',
  '江承翰',
];

/// The days 黃俊傑 also has 青年崇拜's 鼓.
final _b2Twice = {Day(2027, 1, 24), Day(2027, 2, 14)};

MemoryBackend _b2({String? as, required DateTime Function() at}) {
  final b = MemoryBackend(clock: at);
  final cid = b.addChurch(_church, id: 'demo');
  b.setServices(cid, _b2Services);
  b.addMember(
    cid,
    const Member(uid: 'pastor', name: _pastor, email: 'pastor@example.com', role: Role.admin),
  );
  final sunday = _b2Services[0], youth = _b2Services[1];
  Member member(String uid, String name, List<String> duties) => Member(
    uid: uid,
    name: name,
    email: '$uid@example.com',
    zones: [
      Zone(
        serviceType: 'sunday',
        duties: [
          for (final d in duties)
            if (sunday.duties.contains(d)) d,
        ],
      ),
      Zone(
        serviceType: 'youth',
        duties: [
          for (final d in duties)
            if (youth.duties.contains(d)) d,
        ],
      ),
    ],
  );
  final huang = member('huang', '黃俊傑', ['司琴', '鼓']);
  final lin = member('lin', '林佳穎', ['鼓', '投影']);
  final others = [
    for (final (i, name) in _b2Staff.indexed) member('s$i', name, const []),
  ];
  for (final m in [huang, lin, ...others]) {
    b.addMember(cid, m);
  }
  for (var day = Day(2027, 1, 3), week = 0; !day.isAfter(Day(2027, 2, 28)); day = day.addDays(7), week++) {
    final huangOn = !day.isBefore(Day(2027, 1, 10));
    // Every other week each, so nobody else runs on: half of them, in turn.
    final pool = [
      for (final (i, m) in others.indexed)
        if (i % 2 == week % 2) m,
      if (day == Day(2027, 1, 3)) lin,
    ];
    var next = week;
    Duty fill(String role, Member? m) =>
        m == null ? Duty(role: role) : Duty(role: role, people: [m.name], uids: {m.name: m.uid});
    Member take() => pool[next++ % pool.length];
    final main = Roster(
      type: 'sunday',
      day: day,
      duties: [for (final d in sunday.duties) fill(d, d == '司琴' && huangOn ? huang : take())],
    );
    final young = Roster(
      type: 'youth',
      day: day,
      duties: [for (final d in youth.duties) fill(d, d == '鼓' && _b2Twice.contains(day) ? huang : take())],
    );
    b.rosters[cid]![main.id] = main;
    b.rosters[cid]![young.id] = young;
  }
  if (as == null) {
    _signIn(b, 'pastor', _pastor);
  } else {
    final m = [huang, lin, ...others].firstWhere((m) => m.name == as);
    _signIn(b, m.uid, m.name);
  }
  b.notify();
  return b;
}

/// February 2027's 主日崇拜, a duty's four Sundays each: what the picture of
/// the 貼到群組 video shows, and the photo the 照片匯入 one reads.
const _february = {
  '司會': ['陳志明', '張家瑋', '陳志明', '羅文傑'],
  '敬拜主領': ['王美玲', '楊宗翰', '曾宛真', '王美玲'],
  '司琴': ['林雅婷', '林佳穎', '林雅婷', '許欣怡'],
  '鼓': ['黃俊傑', '吳家豪', '黃俊傑', '吳家豪'],
  '音控': ['鄭冠宇', '周柏翰', '鄭冠宇', '彭志豪'],
  '投影': ['謝思妤', '李佩珊', '高詩涵', '謝思妤'],
  '招待': ['劉淑芬', '何承恩', '李佩珊', '劉淑芬'],
  '奉獻': ['蔡怡君', '徐子涵', '蔡怡君', '賴佳慧'],
};

MemoryBackend _month({required bool arranged, required DateTime Function() at}) {
  final b = MemoryBackend(clock: at);
  final cid = b.addChurch(_church, id: 'demo');
  b.setServices(cid, [_services.first]);
  b.addMember(
    cid,
    const Member(uid: 'pastor', name: _pastor, email: 'pastor@example.com', role: Role.admin),
  );
  final uids = <String, String>{};
  for (final names in _february.values) {
    for (final name in names) {
      uids.putIfAbsent(name, () => 's${uids.length}');
    }
  }
  for (final MapEntry(key: name, value: uid) in uids.entries) {
    b.addMember(
      cid,
      Member(
        uid: uid,
        name: name,
        email: '$uid@example.com',
        zones: [
          Zone(
            serviceType: 'sunday',
            duties: [
              for (final MapEntry(key: duty, value: names) in _february.entries)
                if (names.contains(name)) duty,
            ],
          ),
        ],
      ),
    );
  }
  final sundays = [for (var i = 0; i < 4; i++) Day(2027, 2, 7).addDays(7 * i)];
  if (arranged) {
    for (final (i, day) in sundays.indexed) {
      final roster = Roster(
        type: 'sunday',
        day: day,
        duties: [
          for (final MapEntry(key: duty, value: names) in _february.entries)
            Duty(role: duty, people: [names[i]], uids: {names[i]: uids[names[i]]!}),
        ],
      );
      b.rosters[cid]![roster.id] = roster;
    }
  } else {
    b.recognized = [
      for (final (i, day) in sundays.indexed)
        {
          'date': day.key,
          'duties': [
            for (final MapEntry(key: duty, value: names) in _february.entries)
              {
                'role': duty,
                'people': [i == 2 && duty == '司琴' ? '雅亭' : names[i]],
              },
          ],
        },
    ];
    b.recognizeDelay = const Duration(seconds: 4);
  }
  _signIn(b, 'pastor', _pastor);
  // Asked once already, so the video goes straight to the photo.
  b.users['pastor'] = b.users['pastor']!.copyWith(photoAiConsent: true);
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
