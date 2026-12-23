import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/event_writes.dart';
import 'package:martha/domain/models.dart';

import '../support/seed.dart';

CalendarEvent _event(String? id, String title, {List<String> groups = const []}) => CalendarEvent(
  id: id,
  title: title,
  start: DateTime.utc(2026, 10, 9, 19),
  end: DateTime.utc(2026, 10, 9, 21),
  groups: groups,
);

final _notFound = throwsA(isA<CloudException>().having((e) => e.code, 'code', CloudErrorCode.notFound));

Future<Set<String>> _titles(MemoryBackend b) async => {
  for (final e in await b.church('grace').calendar.events('2026-10')) e.title,
};

/// What the memory backend does with the events while Google cannot be used,
/// as functions/src does (calendarRevoked.test.ts, appEvents.test.ts).
void main() {
  test('the grant gone: what we have a copy of goes on, the rest is not found until connected again', () async {
    final b = seededChurch()..connectCalendar('grace', calendarName: '教會行事曆', calendarId: 'cal-1');
    b.calendarEvents['grace'] = [
      _event('team', '主日同工聚集', groups: const ['service:sunday']),
      _event('gone', '青年聚集', groups: const ['service:youth']),
      _event('google', '看牙醫'),
    ];
    final church = b.church('grace');
    b.breakCalendar('grace');
    final settings = await church.calendar.settings().first;
    expect((settings.connected, settings.needsReconnect, settings.calendarId), (true, true, 'cal-1'));
    await expectLater(
      church.calendar.choices(),
      throwsA(isA<CloudException>().having((e) => e.reason, 'reason', CloudReason.reconnect)),
    );
    expect(await _titles(b), {'主日同工聚集', '青年聚集'});

    await expectLater(church.calendarWrites.save(_event('google', '看醫生')), _notFound);
    await expectLater(church.calendarWrites.delete(_event('google', '看牙醫')), _notFound);
    await church.calendarWrites.save(_event(null, '禱告會'));
    await church.calendarWrites.delete(_event('gone', '青年聚集'));
    expect(await _titles(b), {'主日同工聚集', '禱告會'});

    // Consented again, no calendar picked: still ours; the same one picked,
    // both sides, less what was deleted.
    b.connectCalendar('grace', reachesPicked: false);
    expect(await _titles(b), {'主日同工聚集', '禱告會'});
    await church.calendarWrites.select('cal-1', '教會行事曆');
    expect(await _titles(b), {'主日同工聚集', '禱告會', '看牙醫'});
  });

  test('the grant gone and given again: the calendar picked before is picked again', () async {
    final b = seededChurch()..connectCalendar('grace', calendarName: '教會行事曆', calendarId: 'cal-1');
    b.calendarEvents['grace'] = [_event('google', '看牙醫')];
    b.breakCalendar('grace');
    b.connectCalendar('grace');
    final settings = await b.church('grace').calendar.settings().first;
    expect((settings.usable, settings.calendarId, settings.calendarName), (true, 'cal-1', '教會行事曆'));
    expect(await _titles(b), {'看牙醫'});
  });

  test('the one who connected it, no longer an admin: only their account, and the way off it (#228p)', () async {
    const wasAdmin = Member(uid: 'hao', name: '歐陽林豪佳');
    final b = seededChurch(as: wasAdmin)
      ..calendarChoices = const [
        (id: 'cal-1', name: '教會行事曆', timeZone: null, primary: false),
        (id: 'hao@example.com', name: 'hao@example.com', timeZone: null, primary: true),
      ]
      ..connectCalendar('grace', calendarName: '教會行事曆', calendarId: 'cal-1', by: 'hao');
    final denied = throwsA(isA<CloudException>().having((e) => e.code, 'code', CloudErrorCode.permissionDenied));
    final church = b.church('grace');
    expect([for (final c in await church.calendar.choices()) c.id], ['hao@example.com']);
    await expectLater(church.calendar.authUrl(takeOver: true), denied);
    await expectLater(church.calendarWrites.select('cal-2', '別本'), denied);
    await church.calendarWrites.disconnect();
    final now = await church.calendar.settings().first;
    expect((now.connected, now.connectorGone, now.connectedBy), (false, ConnectorGone.withdrew, null));
    await expectLater(church.calendar.choices(), denied);
    await expectLater(church.calendarWrites.disconnect(), denied);
  });

  test('the grant gone: a day of a series is changed alone, not the series with it', () async {
    final b = seededChurch()..connectCalendar('grace', calendarName: '教會行事曆', calendarId: 'cal-1');
    final day = CalendarEvent(
      id: 'd1',
      title: '禱告會',
      start: DateTime.utc(2026, 10, 9, 19),
      end: DateTime.utc(2026, 10, 9, 21),
      recurringEventId: 's1',
    );
    b.calendarEvents['grace'] = [day];
    b.calendarAdded['grace'] = {'d1'};
    b.breakCalendar('grace');
    final writes = b.church('grace').calendarWrites;
    final refused = throwsA(isA<CloudException>().having((e) => e.reason, 'reason', CloudReason.calendarChanged));
    await expectLater(
      writes.save(
        day.copyWith(title: '晨禱'),
        previous: day,
        scope: RecurScope.all,
      ),
      refused,
    );
    await expectLater(writes.delete(day, scope: RecurScope.all), refused);
    expect(await _titles(b), {'禱告會'});
    await writes.delete(day);
    expect(await _titles(b), isEmpty);
  });

  test('no calendar: one that is not there is neither changed nor deleted', () async {
    final church = seededChurch().church('grace');
    await expectLater(church.calendarWrites.save(_event('gone', '同工會')), _notFound);
    await expectLater(church.calendarWrites.delete(_event('gone', '同工會')), _notFound);
  });
}
