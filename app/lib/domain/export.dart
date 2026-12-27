/// 匯出資料: everything a church's admin can take with them, built from a
/// snapshot of the church. Pure: no Firebase, no I/O. The format is
/// docs/export-format.md.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'day.dart';
import 'models.dart';
import 'name_order.dart';
import 'staff_order.dart';

/// What the export is made from: what an admin can already read.
class ChurchSnapshot {
  const ChurchSnapshot({
    required this.church,
    required this.services,
    this.members = const [],
    this.pendingMembers = const [],
    this.staffOrders = const {},
    this.rosters = const [],
    this.calendar,
    this.link,
    this.webhook,
    this.attendance,
  });

  final Church church;
  final ServiceSettings services;
  final List<Member> members;

  /// Moved from self-host, not signed in yet. Rosters may point at them.
  final List<PendingMember> pendingMembers;

  /// By service ID.
  final Map<String, StaffOrder> staffOrders;

  /// Every saved roster, past ones too.
  final List<Roster> rosters;
  final CalendarSettings? calendar;
  final ChurchLink? link;
  final WebhookSettings? webhook;

  /// 聚會人數.csv's meetings; null with 人數統計 off.
  final List<AttendanceLine>? attendance;
}

const exportFormat = 'martha-church-export';

/// 2: 活動的服事表 (serviceId null, eventId, title, endDate).
const exportVersion = 2;
const exportJsonName = 'martha-export.json';

/// The CSV in the exporting admin's language: its file name, its column
/// names, and what goes between the people in a cell.
class CsvWords {
  const CsvWords({
    required this.fileName,
    required this.date,
    required this.service,
    required this.role,
    required this.people,
    required this.separator,
  });

  final String fileName;
  final String date;

  /// The service's name, or the event's title.
  final String service;
  final String role;
  final String people;
  final String separator;
}

/// Rosters oldest first; on one day, in the order of the services, then
/// events'. Not an event's roster cancelled with its event, nor a deleted
/// service's: they stay saved for 復原, out of sight.
List<Roster> _ordered(ChurchSnapshot s) {
  final rank = {for (final (i, svc) in s.services.services.indexed) svc.id: i};
  return [
    for (final r in s.rosters)
      if (!(r.forEvent?.cancelled ?? false) && s.services.shows(r)) r,
  ]..sort((a, b) {
    final byDay = a.day.compareTo(b.day);
    int of(Roster r) => r.isEvent ? 1000 : rank[r.type] ?? 999;
    return byDay != 0 ? byDay : of(a).compareTo(of(b));
  });
}

/// The whole church as JSON. No push tokens, calendar grant, webhook
/// secret or invite codes: the snapshot never has them.
Map<String, Object?> exportJson(ChurchSnapshot s, DateTime exportedAt) => {
  'format': exportFormat,
  'version': exportVersion,
  'exportedAt': exportedAt.toUtc().toIso8601String(),
  'church': {
    'id': s.church.id,
    'name': s.church.name,
    'homeName': s.church.homeName,
    'logoUrl': s.church.logoUrl,
    'timeZone': s.church.timeZone.id,
  },
  'services': {
    'services': [
      for (final svc in s.services.services)
        {
          'id': svc.id,
          'name': svc.name,
          'weekday': svc.weekdays.first,
          if (svc.weekdays.length > 1) 'weekdays': svc.weekdays,
          if (svc.monthWeeks.isNotEmpty)
            'monthWeeks': svc.monthWeeks
          else if (svc.every == 2) ...{
            'every': 2,
            'startsOn': ?svc.startsOn?.key,
          },
          'duties': svc.duties,
          'events': [
            for (final e in svc.events) {'name': e.name, 'color': e.color},
          ],
          'manyDuties': ?svc.manyDuties,
        },
    ],
    'ids': s.services.ids,
  },
  'members': [
    for (final m in [...s.members]..sort((a, b) => compareNames(a.name, b.name)))
      {
        'uid': m.uid,
        'name': m.name,
        'email': m.email,
        'role': m.role.name,
        'groups': [
          for (final g in Group.values)
            if (m.groups.contains(g)) g.id,
        ],
        'zones': [
          for (final z in m.zones) {'serviceType': z.serviceType, 'duties': z.duties, 'smallGroups': z.smallGroups},
        ],
        'joinedAt': m.joinedAt?.toUtc().toIso8601String(),
      },
  ],
  'pendingMembers': [
    for (final p in [...s.pendingMembers]..sort((a, b) => compareNames(a.name, b.name)))
      {
        'id': p.id,
        'name': p.name,
        'email': p.email,
        'role': p.role.name,
        'groups': [
          for (final g in Group.values)
            if (p.groups.contains(g)) g.id,
        ],
        'zones': [
          for (final z in p.zones) {'serviceType': z.serviceType, 'duties': z.duties, 'smallGroups': z.smallGroups},
        ],
      },
  ],
  'staffOrders': {
    for (final e in s.staffOrders.entries)
      if (e.value.rankingsByRole.isNotEmpty) e.key: e.value.rankingsByRole,
  },
  'rosters': [
    for (final r in _ordered(s))
      {
        'id': r.id,
        'date': r.day.key,
        'endDate': r.lastDay.key,
        'serviceId': r.isEvent ? null : r.type,
        'eventId': r.forEvent?.eventId,
        'title': r.forEvent?.title,
        'duties': [
          for (final d in r.duties)
            {'duty': d.role, 'people': d.people, 'uids': d.uids, if (d.groups.isNotEmpty) 'groups': d.groups},
        ],
        'events': [
          for (final e in r.events) {'name': e.name, 'color': ?e.color},
        ],
      },
  ],
  'calendar': s.calendar == null || !s.calendar!.connected
      ? null
      : {'connected': true, 'calendarName': s.calendar!.calendarName},
  'churchLink': s.link == null
      ? null
      : {
          'title': s.link!.title,
          'body': s.link!.body,
          'url': s.link!.url,
          'source': s.link!.source,
          'fetchMinute': s.link!.fetchMinute,
        },
  'webhook': s.webhook == null
      ? null
      : {
          'url': s.webhook!.url,
          'events': {'calendar': s.webhook!.calendar, 'roster': s.webhook!.roster, 'weekly': s.webhook!.weekly.on},
          'digestHour': s.webhook!.digestHour,
          'calendarGroups': s.webhook!.calendarGroups,
          'weekly': {
            'weekday': s.webhook!.weekly.weekday,
            'hour': s.webhook!.weekly.hour,
            'skip': s.webhook!.weekly.skip,
          },
        },
};

String _csvField(String v) => v.contains(RegExp('[",\r\n]')) ? '"${v.replaceAll('"', '""')}"' : v;

/// [rows] as a CSV Excel opens: UTF-8 with a BOM, so it reads the
/// Chinese, and CRLF.
String csvOf(List<List<String>> rows) => '\uFEFF${rows.map((row) => row.map(_csvField).join(',')).join('\r\n')}\r\n';

/// A roster's 服事 column: the service's name, or the event's title.
String _name(ChurchSnapshot s, Roster r) => r.forEvent?.title ?? s.services.byId(r.type)?.name ?? r.type;

/// One row per duty on each saved day: the day, the service (or event),
/// the duty and its people, under [w]'s column names.
String exportCsv(ChurchSnapshot s, CsvWords w) => csvOf([
  [w.date, w.service, w.role, w.people],
  for (final r in _ordered(s))
    for (final d in r.duties) [r.day.key, _name(s, r), d.role, d.people.join(w.separator)],
]);

/// A meeting in 聚會人數.csv: its [day], its group's name, and what it has
/// (null: 未填); met with another 小組 (聯合小組), that one's name, [withName].
typedef AttendanceLine = ({Day day, String group, AttendanceDay? value, String? withName});

/// 聚會人數.csv in the language of whoever exports it: its file name, its
/// column names, and what a meeting with no number says.
class AttendanceCsvWords {
  const AttendanceCsvWords({
    required this.fileName,
    required this.date,
    required this.group,
    required this.count,
    required this.note,
    required this.none,
    required this.missing,
    required this.withGroup,
  });

  final String fileName;
  final String date;
  final String group;
  final String count;
  final String note;

  /// 沒聚會.
  final String none;

  /// 未填.
  final String missing;

  /// 和○○一起.
  final String Function(String name) withGroup;
}

/// 聚會人數.csv: a row a meeting of [lines], as listed: the day, the
/// group, how many came, as a number alone, so Excel adds them up; or
/// what it says in its place (沒聚會, 未填, 和○○一起); and the note as
/// written.
String attendanceCsv(List<AttendanceLine> lines, AttendanceCsvWords w) => csvOf([
  [w.date, w.group, w.count, w.note],
  for (final l in lines)
    [
      l.day.key,
      l.group,
      switch (l.value) {
        AttendanceDay(withGroup: _?) => w.withGroup(l.withName ?? ''),
        AttendanceDay(none: true) => w.none,
        AttendanceDay(:final count?) => '$count',
        _ => w.missing,
      },
      l.value?.note ?? '',
    ],
]);

/// A row of 奉獻.csv: a type's amount of a meeting, as a number alone; a
/// meeting that took none has no [type] and no [amount]. [by] is who
/// filled it in ('' when not known).
typedef OfferingLine = ({Day day, String group, String? type, String? amount, String by});

/// 奉獻.csv in the language of whoever exports it.
class OfferingCsvWords {
  const OfferingCsvWords({
    required this.fileName,
    required this.date,
    required this.group,
    required this.type,
    required this.amount,
    required this.by,
    required this.none,
  });

  final String fileName;
  final String date;
  final String group;
  final String type;
  final String amount;
  final String by;

  /// 沒收奉獻, in the type column of a meeting that took none.
  final String none;
}

/// 奉獻.csv (#135): a row a type counted at each meeting of [lines], as listed.
String offeringCsv(List<OfferingLine> lines, OfferingCsvWords w) => csvOf([
  [w.date, w.group, w.type, w.amount, w.by],
  for (final l in lines) [l.day.key, l.group, l.type ?? w.none, l.amount ?? '', l.by],
]);

/// The zip an admin downloads: [exportJsonName] and the CSV, in [csv]'s
/// words; with 人數統計 on, 聚會人數.csv too, in [attendance]'s.
Uint8List exportZip(ChurchSnapshot s, DateTime exportedAt, CsvWords csv, {required AttendanceCsvWords attendance}) {
  final json = utf8.encode(const JsonEncoder.withIndent('  ').convert(exportJson(s, exportedAt)));
  final archive = Archive()
    ..add(ArchiveFile.bytes(exportJsonName, json))
    ..add(ArchiveFile.bytes(csv.fileName, utf8.encode(exportCsv(s, csv))));
  if (s.attendance case final lines?) {
    archive.add(ArchiveFile.bytes(attendance.fileName, utf8.encode(attendanceCsv(lines, attendance))));
  }
  return ZipEncoder().encodeBytes(archive);
}

/// `martha-恩典堂-2026-10-04.zip`, dated the church's day at [at].
String exportFileName(Church church, DateTime at) {
  final safe = church.name.replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_');
  return 'martha-$safe-${church.timeZone.today(at).key}.zip';
}
