import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/firebase/codec.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';

void main() {
  test('what a church needs of its Google Calendar', () {
    CalendarPrompt? prompt(Map<String, dynamic>? data) => calendarSettingsFromJson(data).prompt;
    const picked = {'connected': true, 'calendarId': 'cal-1', 'calendarName': '教會行事曆'};
    expect(prompt(null), CalendarPrompt.connect);
    expect(prompt({'connected': false, 'connectorLeft': true}), CalendarPrompt.connectorLeft);
    expect(prompt({'connected': true}), CalendarPrompt.pick);
    expect(prompt(picked), null);
    expect(prompt({...picked, 'needsReconnect': true}), CalendarPrompt.reconnect);
  });

  test('who a church\'s Google Calendar is connected by, and why it went with them (#228p)', () {
    const picked = {'connected': true, 'calendarId': 'cal-1', 'calendarName': '教會行事曆', 'connectedBy': 'hao'};
    bool syncs(Map<String, dynamic> data) => calendarSettingsFromJson(data).syncsBy('hao');
    expect(syncs(picked), isTrue);
    expect(calendarSettingsFromJson(picked).syncsBy('mei'), isFalse);
    expect(syncs({...picked, 'needsReconnect': true}), isFalse, reason: 'syncs with no one');
    expect(syncs({'connected': true, 'connectedBy': 'hao'}), isFalse, reason: 'no calendar picked');
    // Connected before there was connectedBy.
    final old = calendarSettingsFromJson({...picked}..remove('connectedBy'));
    expect((old.connectedBy, old.syncsBy('hao'), old.prompt), (null, false, null));

    ConnectorGone? gone(Object? why) =>
        calendarSettingsFromJson({'connected': false, 'connectorLeft': true, 'connectorGone': ?why}).connectorGone;
    expect(gone('left'), ConnectorGone.left);
    expect(gone('withdrew'), ConnectorGone.withdrew);
    expect(gone(null), isNull, reason: 'before 2026-12');
    expect(gone('something new'), isNull);
  });

  test('an account refused as the church\'s next one', () {
    TakeOverRefused? refused(Object? takeOver) =>
        calendarSettingsFromJson({'connected': true, 'takeOver': ?takeOver}).takeOverRefused;
    final at = DateTime.utc(2026, 12, 23, 3);
    final stamp = Timestamp.fromDate(at);
    expect(refused(null), isNull);
    expect(refused({'uid': 'hao', 'result': 'readonly', 'at': stamp})?.uid, 'hao');
    expect(refused({'uid': 'hao', 'result': 'readonly', 'at': stamp})?.at.isAtSameMomentAs(at), isTrue);
    expect(refused({'uid': 'hao', 'result': 'something new', 'at': stamp}), isNull);
    // Written, the server's time not there yet.
    expect(refused({'uid': 'hao', 'result': 'readonly', 'at': null}), isNull);
  });

  // The web build (dart2wasm) reads every number Firestore sends as a double, 4 as 4.0.
  test('a whole number read as a double (web) reads as that int', () {
    final roster = rosterFromJson({
      'type': 'sunday',
      'dateKey': '2026-10-04',
      'duties': <Object>[],
      'events': [
        {'name': '聖餐', 'color': 4.0},
        {'name': '受洗', 'color': 4.5},
      ],
    })!;
    expect(roster.events, const [EventTag(name: '聖餐', color: 4), EventTag(name: '受洗', color: null)]);
    final service = serviceFromJson({
      'id': 's',
      'events': [
        {'name': '聖餐', 'color': 2.0},
      ],
    });
    expect(service.events.single.color, 2);

    final time = meetingTimeFromJson({
      'weekday': 3.0,
      'every': 2.0,
      'monthWeeks': [1.0, 2.0, 9.0, 1.5],
    });
    expect(time.weekday, 3);
    expect(time.monthWeeks, [1, 2]);
    expect(gatheringFromJson('g', {'name': '禱告會', 'order': 2.0}).order, 2);

    final ministries = ministrySettingsFromJson({
      'ministries': [
        {'id': 'a', 'name': '敬拜團', 'color': 3.0},
      ],
      'ids': ['a'],
    });
    expect(ministries.ministries.single.color, 3);

    final day = attendanceDayFromJson({'count': 12.0, 'newcomers': 2.0, 'decisions': 1.0})!;
    expect((day.count, day.newcomers, day.decisions), (12, 2, 1));

    final member = memberFromJson('u', {
      'notificationPrefs': {'reminderHour': 9.0, 'reminderDays': 2.0},
    });
    expect((member.reminderHour, member.reminderDays), (9, 2));
    final hook = webhookFromJson({
      'url': 'https://x.test',
      'weekly': {'weekday': 5.0, 'hour': 9.0},
      'digestHour': 8.0,
    })!;
    expect((hook.weekly.weekday, hook.weekly.hour, hook.digestHour), (5, 9, 8));
    expect(hook.calendarGroups, isNull);
    final some = webhookFromJson({
      'url': 'https://x.test',
      'calendarGroups': ['church', 'service:a', 7],
    })!;
    expect(some.calendarGroups, ['church', 'service:a']);
    expect(webhookSaveToJson(some)['calendarGroups'], ['church', 'service:a']);
    expect(webhookSaveToJson(hook).containsKey('calendarGroups'), isTrue);
    expect(webhookSaveToJson(hook)['calendarGroups'], isNull);
  });

  test('a 每週主題 is a 特別活動 with no colour: none is written, and one with none reads as a theme', () {
    final json = {
      'type': 'sunday',
      'dateKey': '2026-10-04',
      'duties': <Object>[],
      'events': [
        {'name': '恩典夠用'},
        {'name': '聖餐', 'color': 0},
      ],
    };
    final roster = rosterFromJson(json)!;
    expect(roster.events, const [EventTag(name: '恩典夠用', color: null), EventTag(name: '聖餐', color: 0)]);
    expect(roster.events.first.isTheme, isTrue);
    expect(rosterToJson(roster)['events'], json['events']);
  });

  test("a 事工's color goes and comes back; none, or one out of range, reads as none", () {
    const s = MinistrySettings(
      ministries: [
        Ministry(id: 'a', name: '敬拜團', color: 3),
        Ministry(id: 'b', name: '多媒體'),
      ],
      ids: ['a', 'b'],
    );
    final json = ministrySettingsToJson(s);
    expect((json['ministries']! as List)[1], {'id': 'b', 'name': '多媒體'});
    expect(ministrySettingsFromJson(json).ministries, s.ministries);
    final odd = ministrySettingsFromJson({
      'ministries': [
        {'id': 'a', 'name': '敬拜團', 'color': 10},
        {'id': 'b', 'name': '多媒體', 'color': '1'},
      ],
      'ids': ['a', 'b'],
    });
    expect(odd.ministries.map((m) => m.color), [null, null]);
  });

  test('沒有聚會的原因 goes and comes back with the day; none, or a day with a meeting, writes none', () {
    final off = Roster(type: 'sunday', day: Day(2026, 12, 27), noService: true, noServiceReason: '過年暫停');
    final json = rosterToJson(off);
    expect(json['noServiceReason'], '過年暫停');
    expect(rosterFromJson(json), off);
    expect(rosterToJson(off.copyWith(noServiceReason: '')).containsKey('noServiceReason'), isFalse);
    expect(rosterToJson(off.copyWith(noService: false)).containsKey('noServiceReason'), isFalse);
    expect(
      rosterFromJson({'type': 'sunday', 'dateKey': '2026-12-27', 'noServiceReason': '過年暫停'})!.noServiceReason,
      '',
      reason: 'only while the day has no meeting',
    );
  });

  test("a day's own duty order (dutyOrder) goes and comes back; none writes none, a wrong one reads as none", () {
    final day = Roster(
      type: 'sunday',
      day: Day(2026, 12, 27),
      duties: const [
        Duty(role: '司會'),
        Duty(role: '司琴'),
      ],
      dutyOrder: const ['司琴', '司會'],
    );
    final json = rosterToJson(day);
    expect(json['dutyOrder'], ['司琴', '司會']);
    expect(rosterFromJson(json), day);
    expect(rosterToJson(day.copyWith(dutyOrder: const [])).containsKey('dutyOrder'), isFalse);
    final base = {'type': 'sunday', 'dateKey': '2026-12-27'};
    expect(rosterFromJson(base)!.dutyOrder, isEmpty, reason: 'a day from an older version');
    expect(rosterFromJson({...base, 'dutyOrder': 'x'})!.dutyOrder, isEmpty);
    expect(
      rosterFromJson({
        ...base,
        'dutyOrder': ['司琴', 3, '司琴', '司會'],
      })!.dutyOrder,
      ['司琴', '司會'],
      reason: 'strings only, each once',
    );
    final event = Roster(
      type: '',
      day: Day(2026, 12, 27),
      dutyOrder: const ['司會'],
      forEvent: RosterEvent(eventId: 'e', title: 't', lastDay: Day(2026, 12, 27)),
    );
    expect(rosterToJson(event).containsKey('dutyOrder'), isFalse, reason: "an event's roster has none");
  });

  test('待定 (先空著) goes and comes back on its duty; a duty with people, or one not marked, writes none', () {
    final day = Roster(
      type: 'sunday',
      day: Day(2026, 12, 27),
      duties: const [
        Duty(role: '司琴', undecided: true),
        Duty(role: '招待'),
      ],
    );
    final json = rosterToJson(day);
    final duties = (json['duties'] as List).cast<Map<String, Object?>>();
    expect(duties[0]['undecided'], isTrue);
    expect(duties[1].containsKey('undecided'), isFalse);
    expect(rosterFromJson(json), day);
    final named = rosterFromJson({
      'type': 'sunday',
      'dateKey': '2026-12-27',
      'duties': [
        {
          'role': '司琴',
          'people': ['美玉'],
          'undecided': true,
        },
      ],
    })!;
    expect(named.duties.single.undecided, isFalse, reason: 'someone is on it');
  });

  test(
    "an open church with a logo keeps room for it before its URL is looked up; a closed one's is never looked up",
    () {
      expect(churchFromJson('zw', {'name': '竹圍', 'status': 'active', 'logoVersion': '3'}).hasLogo, isTrue);
      expect(churchFromJson('zw', {'name': '竹圍', 'status': 'active'}).hasLogo, isFalse);
      expect(churchFromJson('zw', {'name': '竹圍', 'status': 'active', 'logoVersion': ''}).hasLogo, isFalse);
      expect(churchFromJson('zw', {'name': '竹圍', 'status': 'suspended', 'logoVersion': '3'}).hasLogo, isFalse);
    },
  );

  test('多人服事 goes to Firestore and back; a service that never set it has none', () {
    final json = {
      'id': 'sunday',
      'name': '主日崇拜',
      'weekday': 7,
      'enabled': true,
      'duties': ['司會', '招待'],
      'events': <Object>[],
    };
    expect(serviceFromJson(json).manyDuties, isNull);
    expect(serviceToJson(serviceFromJson(json)), json);
    final many = {
      ...json,
      'manyDuties': ['招待'],
    };
    expect(serviceFromJson(many).manyDuties, ['招待']);
    expect(serviceToJson(serviceFromJson(many)), many);
  });

  test(
    "a service on several days keeps them; older apps read the first as its weekday, one day's has weekday alone",
    () {
      final json = {
        'id': 'morning',
        'name': '晨更',
        'weekday': 1,
        'weekdays': [1, 2, 3, 4, 5],
        'enabled': true,
        'duties': ['帶領'],
        'events': <Object>[],
      };
      expect(serviceFromJson(json).weekdays, [1, 2, 3, 4, 5]);
      expect(serviceToJson(serviceFromJson(json)), json);
      expect(serviceFromJson({...json, 'weekdays': null}).weekdays, [1]);
      expect(serviceToJson(serviceFromJson(json).copyWith(weekdays: [7])), {...json, 'weekday': 7}..remove('weekdays'));
    },
  );

  test('a service every other week or on some weeks of each month keeps it, as editService takes it', () {
    final json = {
      'id': 'prayer',
      'name': '禱告會',
      'weekday': 3,
      'every': 2,
      'startsOn': '2026-11-25',
      'enabled': true,
      'duties': ['帶領'],
      'events': <Object>[],
    };
    final biweekly = serviceFromJson(json);
    expect((biweekly.every, biweekly.startsOn), (2, Day(2026, 11, 25)));
    expect(serviceToJson(biweekly), json);
    final monthly =
        {
            ...json,
            'monthWeeks': [1, 3],
          }
          ..remove('every')
          ..remove('startsOn');
    expect(serviceFromJson(monthly).monthWeeks, [1, 3]);
    expect(serviceToJson(serviceFromJson(monthly)), monthly);
    // A day off its weekday counts nothing: every week.
    expect(serviceFromJson({...json, 'startsOn': '2026-11-26'}).every, 1);
    expect(repeats([biweekly]), isTrue);
    expect(
      repeats([
        serviceFromJson({...json}..remove('every')),
      ]),
      isFalse,
    );
  });

  test('a service turned off (停用) before 聚會 could be deleted reads as deleted; its ID stays taken', () {
    final settings = serviceSettingsFromJson({
      'services': [
        {'id': 'sunday', 'name': '主日崇拜', 'weekday': 7, 'enabled': true},
        {'id': 'trial', 'name': '試試看', 'weekday': 3, 'enabled': false},
      ],
      'ids': ['sunday', 'trial'],
    });
    expect(settings.services.map((s) => s.id), ['sunday']);
    expect(settings.ids, ['sunday', 'trial']);
  });
}
