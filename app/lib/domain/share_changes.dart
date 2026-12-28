/// 分享成圖片's 異動 (2026-11-28): what changed on a month's picture since
/// it was last shared, a picture of a service's month kept for each.
library;

import 'package:flutter/foundation.dart';

import 'day.dart';
import 'models.dart';

/// A name in a shared picture's cell and who it is: a uid or a pending
/// member's ID, `group:<id>` for a 小組, null for a name typed.
@immutable
class SharedName {
  const SharedName(this.name, [this.id]);

  final String name;
  final String? id;

  /// Who it is: by [id], a renamed person staying the same; a name typed
  /// by its name.
  String get who => id ?? 'name:$name';

  /// [name] on [duty], as it is told apart there.
  factory SharedName.on(Duty duty, String name) {
    final group = duty.groupOf(name);
    return SharedName(name, group != null ? 'group:$group' : duty.uids[name]);
  }

  Map<String, Object?> toJson() => {'name': name, 'id': ?id};

  static SharedName? fromJson(Object? json) => switch (json) {
    {'name': final String name} => SharedName(name, json['id'] is String ? json['id'] as String : null),
    _ => null,
  };

  @override
  bool operator ==(Object other) => other is SharedName && other.name == name && other.id == id;

  @override
  int get hashCode => Object.hash(name, id);
}

/// A service's month as its picture showed it: the [duties] shown and, by
/// day, who was on each.
@immutable
class SharedMonth {
  const SharedMonth({
    required this.service,
    required this.month,
    required this.duties,
    required this.days,
    this.at = const {},
  });

  /// What the picture of [days] (one month of [service], from [month], its
  /// first day) showing [duties] shows.
  factory SharedMonth.of({
    required String service,
    required Day month,
    required List<String> duties,
    required List<Roster> days,
  }) => SharedMonth(
    service: service,
    month: month,
    duties: duties,
    days: {
      for (final day in days)
        day.day.key: {
          for (final duty in day.duties)
            if (duties.contains(duty.role) && duty.people.isNotEmpty)
              duty.role: [for (final name in duty.people) SharedName.on(duty, name)],
        },
    },
  );

  final String service;

  /// Its first day.
  final Day month;

  /// The duties the picture had a row for.
  final List<String> duties;

  /// By day's key, the people on each duty that had someone.
  final Map<String, Map<String, List<SharedName>>> days;

  /// By day's key, when a day was last shared, where that was before the
  /// month's last picture: 下次 or 自訂 shared only some of its days since
  /// (#320). The rest were shared with the last ([ShareSnapshot.atOf]).
  final Map<String, DateTime> at;

  /// What to keep once this picture is shared, [last] being the month's
  /// before it: of the [whole] month, in its place ([over]); of some of its
  /// days (下次, 自訂), only those, the others as they were, each with when
  /// it was shared.
  SharedMonth keptOver(ShareSnapshot? last, {required bool whole}) {
    final older = last?.month;
    if (older == null || older.service != service || older.month != month) return this;
    final timed = SharedMonth(
      service: service,
      month: month,
      duties: older.duties,
      days: older.days,
      at: {for (final date in older.days.keys) date: last!.atOf(date)},
    );
    final kept = over(timed);
    if (whole) return kept;
    return SharedMonth(
      service: service,
      month: month,
      duties: kept.duties,
      days: {
        ...older.days,
        for (final date in days.keys) date: kept.days[date]!,
      },
      at: {
        for (final MapEntry(:key, :value) in timed.at.entries)
          if (!days.containsKey(key)) key: value,
      },
    );
  }

  /// This picture kept over [older], the month's last: the duties this
  /// one did not show (a duty's 負責人 shares only theirs) as [older] had
  /// them, for the next picture of those to compare with.
  SharedMonth over(SharedMonth? older) {
    if (older == null || older.service != service || older.month != month) return this;
    final kept = [
      for (final d in older.duties)
        if (!duties.contains(d)) d,
    ];
    if (kept.isEmpty) return this;
    return SharedMonth(
      service: service,
      month: month,
      duties: [...duties, ...kept],
      days: {
        for (final date in {...days.keys, ...older.days.keys})
          date: {
            ...?days[date],
            for (final MapEntry(:key, :value)
                in older.days[date]?.entries ?? const <MapEntry<String, List<SharedName>>>[])
              if (kept.contains(key)) key: value,
          },
      },
      at: {
        for (final MapEntry(:key, :value) in older.at.entries)
          if (!days.containsKey(key)) key: value,
      },
    );
  }

  /// `YYYY-MM`.
  String get monthKey => month.key.substring(0, 7);

  /// Its document's ID: `<service>_<YYYY-MM>`.
  String get id => idFor(service, month);

  static String idFor(String service, Day month) => '${service}_${month.key.substring(0, 7)}';

  /// How many names the picture had.
  int get names => days.values.fold(0, (n, day) => n + day.values.fold(0, (m, people) => m + people.length));

  Map<String, Object?> toJson() => {
    'type': service,
    'month': monthKey,
    'duties': duties,
    'days': [
      for (final MapEntry(key: date, value: cells) in days.entries)
        {
          'date': date,
          'at': ?at[date]?.toUtc().toIso8601String(),
          'duties': [
            for (final MapEntry(key: role, value: people) in cells.entries)
              {
                'role': role,
                'people': [for (final p in people) p.toJson()],
              },
          ],
        },
    ],
  };

  static SharedMonth? fromJson(Map<String, Object?> json) {
    final month = Day.tryParse('${json['month']}-01');
    final service = json['type'];
    if (month == null || service is! String) return null;
    final days = json['days'] as List? ?? const [];
    return SharedMonth(
      service: service,
      month: month,
      duties: [for (final d in json['duties'] as List? ?? const []) ?(d is String ? d : null)],
      days: {
        for (final day in days)
          if (day case {'date': final String date})
            date: {
              for (final duty in day['duties'] as List? ?? const [])
                if (duty case {'role': final String role})
                  role: [for (final p in duty['people'] as List? ?? const []) ?SharedName.fromJson(p)],
            },
      },
      at: {
        for (final day in days)
          if (day case {'date': final String date, 'at': final String at}) date: ?DateTime.tryParse(at),
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SharedMonth &&
      other.service == service &&
      other.month == month &&
      listEquals(other.duties, duties) &&
      mapEquals(
        other.days.map((k, v) => MapEntry(k, _cellsKey(v))),
        days.map((k, v) => MapEntry(k, _cellsKey(v))),
      ) &&
      mapEquals(other.at, at);

  static String _cellsKey(Map<String, List<SharedName>> cells) => [
    for (final e in cells.entries) '${e.key}=${[for (final p in e.value) '${p.name}/${p.id}'].join(',')}',
  ].join(';');

  @override
  int get hashCode => Object.hash(service, month, Object.hashAll(duties), days.length);
}

/// The picture of a month last shared, [at] by [by] (a uid).
@immutable
class ShareSnapshot {
  const ShareSnapshot({required this.month, required this.at, required this.by});

  final SharedMonth month;
  final DateTime at;
  final String by;

  /// When the day of this key was last shared.
  DateTime atOf(String date) => month.at[date] ?? at;
}

/// What changed in one cell since it was shared: those now on it in place
/// of someone ([replaced]), and those taken off and put back on nobody
/// ([removed]), shown struck through.
@immutable
class CellChanges {
  const CellChanges({this.replaced = const {}, this.removed = const []});

  final Set<String> replaced;
  final List<String> removed;

  int get count => replaced.length + removed.length;
}

/// The changes to mark on a picture since its days were shared, the
/// earliest of those changed [since].
@immutable
class ShareChanges {
  const ShareChanges._(this.since, this._cells, this.count, this.tooMany);

  final DateTime since;
  final Map<String, CellChanges> _cells;

  /// How many to mark: those on in someone's place and those taken off.
  final int count;

  /// More changed than half the names shared: the picture marks none and
  /// says only it is an update.
  final bool tooMany;

  /// Whether the picture marks any.
  bool get marks => !tooMany && count > 0;

  /// What to mark on [duty] on [day]; null when nothing.
  CellChanges? at(Roster day, String duty) => marks ? _cells[_key(day.day.key, duty)] : null;

  static String _key(String date, String duty) => '$date\n$duty';
}

/// What changed on the picture of [days] showing [duties] since they were
/// shared: [last], the last picture of each month in it that has one; null
/// for none.
///
/// Only a cell the last picture had, on a day still meeting, is compared.
/// The same person is the same by who they are (renamed since) or by
/// name (a 同工 without an account who has claimed one since, a name typed
/// that is now a member's). Someone now on a cell who was not is 換人 only
/// in the place of someone on it then who is not now, in order: a cell
/// filled in, or someone put beside who was there, is no change. Those
/// taken off beyond those put on are shown taken off. Too many when more
/// changed than half the names the compared cells had.
ShareChanges? shareChanges(Iterable<ShareSnapshot> last, List<Roster> days, List<String> duties) {
  if (last.isEmpty) return null;
  final byMonth = {for (final s in last) s.month.month: s};
  final cells = <String, CellChanges>{};
  DateTime? since;
  var names = 0;
  for (final day in days) {
    final date = day.day.key;
    final snapshot = byMonth[day.day.firstOfMonth];
    final before = snapshot?.month.days[date];
    if (before == null || day.noService) continue;
    for (final role in duties) {
      if (!snapshot!.month.duties.contains(role)) continue;
      final then = before[role] ?? const <SharedName>[];
      names += then.length;
      final duty = day.duties.where((d) => d.role == role).firstOrNull;
      final now = [for (final name in duty?.people ?? const <String>[]) SharedName.on(duty!, name)];
      bool among(SharedName p, List<SharedName> list) => list.any((q) => q.who == p.who || q.name == p.name);
      final removed = [
        for (final p in then)
          if (!among(p, now)) p.name,
      ];
      if (removed.isEmpty) continue;
      final added = [
        for (final p in now)
          if (!among(p, then)) p.name,
      ];
      cells[ShareChanges._key(date, role)] = CellChanges(
        replaced: added.take(removed.length).toSet(),
        removed: removed.skip(added.length).toList(),
      );
      final at = snapshot.atOf(date);
      if (since == null || at.isBefore(since)) since = at;
    }
  }
  final count = cells.values.fold(0, (n, c) => n + c.count);
  return ShareChanges._(since ?? last.first.at, cells, count, count * 2 > names);
}
