import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/firebase/codec.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/identities.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/plan_weeks.dart';
import 'package:martha/domain/schedule.dart';
import 'package:martha/domain/share_changes.dart';
import 'package:martha/domain/shown_roster.dart';

/// The rows functions/test/weeklyDay.test.ts runs too (每週服事表): both
/// sides must agree, or say where they mean not to.
final _table = jsonDecode(File('../testdata/weekly_roster.json').readAsStringSync()) as Map<String, dynamic>;

void main() {
  group('weekly_roster.json', () {
    for (final r in (_table['days'] as List).cast<Map<String, dynamic>>()) {
      test(r['why'] as String, () {
        final service = serviceFromJson(r['service'] as Map<String, dynamic>);
        final day = Day.parse(r['day'] as String);
        final app = r['app'] as Map<String, dynamic>;
        expect(service.meetsOn(day), r['meets'], reason: 'meets');

        // A day nobody saved shows its draft, as upcomingRosters has it.
        final roster = switch (r['roster']) {
          final Map<String, dynamic> saved => rosterFromJson({...saved, 'type': service.id, 'dateKey': day.key})!,
          _ => draftRoster(service, day),
        };
        final shown = shownRoster(roster, on: RosterSurface.card, template: service.duties);
        expect(shown.noService, r['noService'], reason: 'noService');
        expect(shown.reason, r['reason'], reason: 'reason');
        expect([for (final d in shown.duties) d.role], app['duties'], reason: 'duties');
        expect(shown.theme, app['theme'], reason: 'theme');
        expect([for (final t in shown.tags) t.name], app['tags'], reason: 'tags');

        // 分享圖片 of the month, its rows as planDuties makes them.
        final shared = switch (r['shared']) {
          final Map<String, dynamic> s => ShareSnapshot(
            month: SharedMonth.fromJson({...s, 'type': service.id, 'month': day.key.substring(0, 7)})!,
            at: DateTime(2026),
            by: 'pastor',
          ),
          _ => null,
        };
        final rows = planDuties(service, [roster], const Arranges.all());
        final changes = shareChanges([?shared], [roster], rows);
        expect(changes?.tooMany ?? false, app['tooMany'], reason: 'tooMany');
        expect(
          [
            for (final role in rows)
              if (changes?.at(roster, role) != null) role,
          ],
          app['changed'],
          reason: 'changed',
        );
      });
    }
  });
}
