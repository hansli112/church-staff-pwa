import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/event_writes.dart';
import 'package:martha/domain/models.dart';

/// The rows functions/test/eventWrites.test.ts runs too: both sides must agree.
final _rules = jsonDecode(File('../testdata/event_writes.json').readAsStringSync()) as Map<String, dynamic>;

List<Map<String, dynamic>> _rows(String name) => (_rules[name] as List).cast<Map<String, dynamic>>();

List<String> _strings(Object? v) => [for (final x in v as List) x as String];

/// A member with the fields of a row's `member`: role, groups and what they lead.
Member _member(Map<String, dynamic> f) => Member(
  uid: 'u',
  name: 'u',
  role: Role.values.byName(f['role'] as String? ?? 'staff'),
  groups: {for (final g in _strings(f['groups'] ?? const [])) ?Group.byId(g)},
  identities: [
    for (final m in _strings(f['leadMinistries'] ?? const [])) MinistryLead(m),
    for (final t in _strings(f['leadTypes'] ?? const [])) ServiceLead(t),
  ],
);

void main() {
  group('eventWrite', () {
    // Rows marked `wire` are what only the backend's untyped input can say.
    for (final r in _rows('eventWrite').where((r) => r['wire'] != true)) {
      test(r['why'] as String, () {
        final e = r['event'] as Map<String, dynamic>;
        final w = eventWriteOf(
          title: e['title'] as String,
          location: e['location'] as String?,
          description: e['description'] as String?,
          groups: (e['groups'] as List?)?.map((x) => x as String).toList(),
        );
        final out = r['out'] as Map<String, dynamic>?;
        if (out == null) {
          expect(w, isNull);
        } else {
          expect(w, isNotNull);
          expect(
            (w!.title, w.location, w.description, (w.groups ?? const []).join(',')),
            (
              out['title'],
              out['location'],
              out['description'],
              ((out['groups'] as List?) ?? const []).join(','),
            ),
          );
        }
      });
    }
  });

  group('recurScope', () {
    for (final r in _rows('recurScope')) {
      test(r['why'] as String, () {
        expect(
          recurScope(
            _member(r['member'] as Map<String, dynamic>),
            RecurScope.values.firstWhere((s) => s.wire == r['requested']),
            (r['seriesGroups'] as List?)?.map((x) => x as String).toList(),
            (r['after'] as List?)?.map((x) => x as String).toList(),
          ).wire,
          r['scope'],
        );
      });
    }
  });
}
