import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/export.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/roster_import.dart';
import 'package:martha/domain/staff_order.dart';

void main() {
  const sunday = Service(id: 'sunday', name: '主日崇拜', weekdays: [7], duties: ['司會', '司琴']);
  const youth = Service(id: 'youth', name: '青年, "崇拜"', weekdays: [6]);
  final at = DateTime.utc(2026, 10, 4, 2, 30);
  const zh = CsvWords(fileName: '服事表.csv', date: '日期', service: '服事', role: '服事項目', people: '同工', separator: '、');
  const en = CsvWords(
    fileName: 'Schedules.csv',
    date: 'Date',
    service: 'Service or event',
    role: 'Role',
    people: 'Team members',
    separator: ', ',
  );

  final zhAttendance = AttendanceCsvWords(
    fileName: '聚會人數.csv',
    date: '日期',
    group: '聚會',
    count: '人數',
    note: '備註',
    none: '沒聚會',
    missing: '未填',
    withGroup: (name) => '和$name一起',
  );

  ChurchSnapshot snapshot({List<Roster>? rosters, List<AttendanceLine>? attendance}) => ChurchSnapshot(
    church: const Church(id: 'grace', name: '恩典堂', homeName: '恩典', logoUrl: 'https://x/logo.png'),
    services: const ServiceSettings(services: [sunday, youth], ids: ['sunday', 'youth', 'old']),
    members: [
      Member(
        uid: 'mei',
        name: '李美玉',
        email: 'mei@example.com',
        groups: const {Group.rosterEditors},
        zones: const [
          Zone(serviceType: 'sunday', duties: ['司琴']),
        ],
        joinedAt: DateTime.utc(2026, 9, 1),
      ),
      const Member(uid: 'pastor', name: '王牧師', role: Role.admin),
    ],
    pendingMembers: const [
      PendingMember(id: 'old-hao', name: '陳志豪', email: 'hao@example.com', groups: {Group.calendarEditors}),
    ],
    staffOrders: {
      'sunday': StaffOrder({
        '司琴': ['李美玉', '陳志豪'],
      }),
      'youth': StaffOrder(),
    },
    rosters:
        rosters ??
        [
          Roster(
            type: 'youth',
            day: Day(2026, 10, 3),
            duties: const [
              Duty(role: '司會', people: ['Amy "A"']),
            ],
          ),
          Roster(
            type: 'sunday',
            day: Day(2026, 10, 4),
            events: const [EventTag(name: '聖餐', color: 0)],
            duties: const [
              Duty(role: '司會', people: ['王牧師'], uids: {'王牧師': 'pastor'}),
              Duty(role: '招待', people: ['李美玉', '陳志豪']),
            ],
          ),
          Roster(
            type: 'sunday',
            day: Day(2025, 12, 28),
            duties: const [
              Duty(role: '司琴', people: []),
            ],
          ),
        ],
    calendar: const CalendarSettings(connected: true, calendarName: '教會行事曆'),
    link: const ChurchLink(title: '奉獻', url: 'https://grace.example/give', source: 'https://feed.example/a.json'),
    webhook: const WebhookSettings(
      url: 'https://n8n.example/hook',
      calendar: true,
      weekly: WeeklyRoster(on: true, weekday: DateTime.sunday, hour: 8, skip: ['youth']),
      digestHour: 21,
      calendarGroups: ['church', 'service:s1'],
    ),
    attendance: attendance,
  );

  group('CSV', () {
    test('starts with a BOM, so Excel reads Chinese', () {
      expect(exportCsv(snapshot(), zh).codeUnitAt(0), 0xFEFF);
    });

    test('one row per duty, oldest day first, people joined with 、', () {
      final lines = exportCsv(snapshot(), zh).substring(1).split('\r\n');
      expect(lines, [
        '日期,服事,服事項目,同工',
        '2025-12-28,主日崇拜,司琴,',
        '2026-10-03,"青年, ""崇拜""",司會,"Amy ""A"""',
        '2026-10-04,主日崇拜,司會,王牧師',
        '2026-10-04,主日崇拜,招待,李美玉、陳志豪',
        '',
      ]);
    });

    test("not a deleted service's days: they stay saved, out of sight (#121)", () {
      final csv = exportCsv(
        snapshot(
          rosters: [
            Roster(
              type: 'old',
              day: Day(2026, 12, 13),
              duties: const [
                Duty(role: '事由', people: ['生日']),
              ],
            ),
          ],
        ),
        zh,
      );
      expect(csv, '\uFEFF日期,服事,服事項目,同工\r\n');
    });

    test('a church without rosters has only the header', () {
      expect(exportCsv(snapshot(rosters: const []), zh), '\uFEFF日期,服事,服事項目,同工\r\n');
    });

    test("in the exporting admin's language; the church's own names as typed", () {
      final lines = exportCsv(snapshot(), en).substring(1).split('\r\n');
      expect(lines.first, 'Date,Service or event,Role,Team members');
      expect(lines, contains('2026-10-04,主日崇拜,招待,"李美玉, 陳志豪"'));
    });
  });

  group('JSON', () {
    test('format, version and time come first', () {
      final j = exportJson(snapshot(), at);
      expect(j.keys.take(3), ['format', 'version', 'exportedAt']);
      expect(j['format'], 'martha-church-export');
      expect(j['version'], 2);
      expect(j['exportedAt'], '2026-10-04T02:30:00.000Z');
    });

    test('carries the church, services, members, orders, rosters, calendar, link and webhook', () {
      final j = jsonDecode(jsonEncode(exportJson(snapshot(), at))) as Map<String, dynamic>;
      expect(j['church'], {
        'id': 'grace',
        'name': '恩典堂',
        'homeName': '恩典',
        'logoUrl': 'https://x/logo.png',
        'timeZone': 'Asia/Taipei',
      });
      expect(j['services']['ids'], ['sunday', 'youth', 'old']);
      expect(j['services']['services'][0]['duties'], ['司會', '司琴']);
      expect(j['members'][1], {
        'uid': 'pastor',
        'name': '王牧師',
        'email': '',
        'role': 'admin',
        'groups': <String>[],
        'zones': <Object>[],
        'joinedAt': null,
      });
      expect(j['members'][0]['groups'], ['roster-editors']);
      expect(j['members'][0]['joinedAt'], '2026-09-01T00:00:00.000Z');
      expect(j['members'][0]['zones'], [
        {
          'serviceType': 'sunday',
          'duties': ['司琴'],
          'smallGroups': <String>[],
        },
      ]);
      expect(j['pendingMembers'], [
        {
          'id': 'old-hao',
          'name': '陳志豪',
          'email': 'hao@example.com',
          'role': 'staff',
          'groups': ['calendar-editors'],
          'zones': <Object>[],
        },
      ]);
      expect(j['staffOrders'], {
        'sunday': {
          '司琴': ['李美玉', '陳志豪'],
        },
      });
      expect((j['rosters'] as List).map((r) => r['id']), [
        '2025-12-28_sunday',
        '2026-10-03_youth',
        '2026-10-04_sunday',
      ]);
      expect(j['rosters'][2]['duties'][0], {
        'duty': '司會',
        'people': ['王牧師'],
        'uids': {'王牧師': 'pastor'},
      });
      expect(j['rosters'][2]['events'], [
        {'name': '聖餐', 'color': 0},
      ]);
      expect(j['calendar'], {'connected': true, 'calendarName': '教會行事曆'});
      expect(j['churchLink']['source'], 'https://feed.example/a.json');
      expect(j['webhook'], {
        'url': 'https://n8n.example/hook',
        'events': {'calendar': true, 'roster': false, 'weekly': true},
        'digestHour': 21,
        'calendarGroups': ['church', 'service:s1'],
        'weekly': {
          'weekday': 7,
          'hour': 8,
          'skip': ['youth'],
        },
      });
    });

    test('an event’s roster: no service, its event and title, by the services on its first day', () {
      final rosters = [
        Roster(
          type: '',
          day: Day(2026, 10, 4),
          duties: const [
            Duty(role: '主持', people: ['李美玉'], uids: {'李美玉': 'mei'}),
          ],
          forEvent: RosterEvent(eventId: 'g1', title: '秋季退修會', lastDay: Day(2026, 10, 5)),
        ),
        Roster(
          type: 'sunday',
          day: Day(2026, 10, 4),
          duties: const [Duty(role: '司琴')],
        ),
        Roster(
          type: '',
          day: Day(2026, 10, 3),
          forEvent: RosterEvent(eventId: 'gone', title: '取消的活動', lastDay: Day(2026, 10, 3), cancelled: true),
        ),
      ];
      final j = jsonDecode(jsonEncode(exportJson(snapshot(rosters: rosters), at))) as Map<String, dynamic>;
      expect(j['rosters'], [
        {
          'id': '2026-10-04_sunday',
          'date': '2026-10-04',
          'endDate': '2026-10-04',
          'serviceId': 'sunday',
          'eventId': null,
          'title': null,
          'duties': [
            {'duty': '司琴', 'people': <String>[], 'uids': <String, String>{}},
          ],
          'events': <Object>[],
        },
        {
          'id': 'ev_g1',
          'date': '2026-10-04',
          'endDate': '2026-10-05',
          'serviceId': null,
          'eventId': 'g1',
          'title': '秋季退修會',
          'duties': [
            {
              'duty': '主持',
              'people': ['李美玉'],
              'uids': {'李美玉': 'mei'},
            },
          ],
          'events': <Object>[],
        },
      ]);
      expect(
        exportCsv(snapshot(rosters: rosters), zh),
        '\uFEFF日期,服事,服事項目,同工\r\n2026-10-04,主日崇拜,司琴,\r\n2026-10-04,秋季退修會,主持,李美玉\r\n',
      );
    });

    test('holds no secrets', () {
      final text = jsonEncode(exportJson(snapshot(), at));
      for (final secret in ['secret', 'token', 'fcm', 'invite', 'whsec', 'refresh']) {
        expect(text.toLowerCase(), isNot(contains(secret)));
      }
    });

    test('a church with nothing optional', () {
      const bare = ChurchSnapshot(
        church: Church(id: 'c', name: '新教會'),
        services: ServiceSettings(services: [sunday], ids: ['sunday']),
      );
      final j = exportJson(bare, at);
      expect(j['rosters'], isEmpty);
      expect(j['members'], isEmpty);
      expect(j['calendar'], isNull);
      expect(j['churchLink'], isNull);
      expect(j['webhook'], isNull);
    });
  });

  group('聚會人數.csv', () {
    final lines = <AttendanceLine>[
      (day: Day(2026, 11, 1), group: '主日崇拜', value: const AttendanceDay.count(118), withName: null),
      (day: Day(2026, 11, 8), group: '主日崇拜', value: const AttendanceDay.count(124, note: '有新朋友, 3 位'), withName: null),
      (day: Day(2026, 11, 13), group: '以馬內利小組', value: const AttendanceDay.joined('small:joy'), withName: '喜樂小組'),
      (day: Day(2026, 11, 14), group: '青年崇拜', value: const AttendanceDay.none(), withName: null),
      (day: Day(2026, 11, 15), group: '主日崇拜', value: null, withName: null),
    ];

    test('a row a meeting: its number alone, or 沒聚會, 未填, 和○○一起; the note as written', () {
      expect(
        attendanceCsv(lines, zhAttendance),
        '\uFEFF日期,聚會,人數,備註\r\n'
        '2026-11-01,主日崇拜,118,\r\n'
        '2026-11-08,主日崇拜,124,"有新朋友, 3 位"\r\n'
        '2026-11-13,以馬內利小組,和喜樂小組一起,\r\n'
        '2026-11-14,青年崇拜,沒聚會,\r\n'
        '2026-11-15,主日崇拜,未填,\r\n',
      );
    });

    test('in the zip with 回報人數 on, and not with it off', () {
      final on = ZipDecoder().decodeBytes(exportZip(snapshot(attendance: lines), at, zh, attendance: zhAttendance));
      expect(on.files.map((f) => f.name), ['martha-export.json', '服事表.csv', '聚會人數.csv']);
      expect(utf8.decode(on.findFile('聚會人數.csv')!.content), contains('2026-11-01,主日崇拜,118,'));
      final off = ZipDecoder().decodeBytes(exportZip(snapshot(), at, zh, attendance: zhAttendance));
      expect(off.files.map((f) => f.name), ['martha-export.json', '服事表.csv']);
    });
  });

  test('the zip holds the JSON and the CSV', () {
    expect(ZipDecoder().decodeBytes(exportZip(snapshot(), at, en, attendance: zhAttendance)).files.map((f) => f.name), [
      'martha-export.json',
      'Schedules.csv',
    ]);
    final zip = ZipDecoder().decodeBytes(exportZip(snapshot(), at, zh, attendance: zhAttendance));
    expect(zip.files.map((f) => f.name), ['martha-export.json', '服事表.csv']);
    final json = jsonDecode(utf8.decode(zip.findFile('martha-export.json')!.content)) as Map;
    expect(json['format'], 'martha-church-export');
    final csv = zip.findFile('服事表.csv')!.content;
    expect(csv.take(3), [0xEF, 0xBB, 0xBF], reason: 'the BOM survives');
    expect(utf8.decode(csv), contains('日期,服事,服事項目,同工'));
  });

  test("file name, dated the church's day", () {
    final at = DateTime.utc(2026, 10, 4, 3);
    expect(exportFileName(const Church(id: 'g', name: '恩典堂 台北/分堂'), at), 'martha-恩典堂_台北_分堂-2026-10-04.zip');
    expect(
      exportFileName(const Church(id: 'g', name: '恩典堂', timeZone: ChurchTimeZone.losAngeles), at),
      'martha-恩典堂-2026-10-03.zip',
    );
  });

  test('a 每週主題 goes out with no colour and comes back in from it the same: colourless, first', () {
    final rosters = [
      Roster(
        type: 'sunday',
        day: Day(2026, 10, 4),
        duties: const [
          Duty(role: '司琴', people: ['李美玉']),
        ],
        events: const [
          EventTag(name: '聖餐', color: 0),
          EventTag(name: '恩典夠用', color: null),
        ],
      ),
    ];
    final j = jsonDecode(jsonEncode(exportJson(snapshot(rosters: rosters), at))) as Map<String, dynamic>;
    final out = (j['rosters'] as List).single as Map<String, dynamic>;
    expect(out['events'], [
      {'name': '聖餐', 'color': 0},
      {'name': '恩典夠用'},
    ]);
    final plan = planImport(
      rows: ImportRows.parse([
        {
          'date': out['date'],
          'duties': [
            for (final d in out['duties'] as List) {'role': d['duty'], 'people': d['people']},
          ],
          'events': out['events'],
        },
      ]),
      service: sunday,
      members: snapshot().members,
      saved: const [],
      order: StaffOrder(),
      today: Day(2026, 10, 1),
      mode: ImportMode.replace,
    );
    expect(plan.report.errors, isEmpty);
    expect(plan.rosters.single.events, const [EventTag(name: '恩典夠用', color: null), EventTag(name: '聖餐', color: 0)]);
    expect(plan.report.unknownEvents.map((e) => e.name), ['聖餐'], reason: 'a theme is never a common one');
  });
}
