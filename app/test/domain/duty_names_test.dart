import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/roster_import.dart';

// The Cloud Functions compare duty names the same way (functions/test/dutyNames.test.ts).
final _table = jsonDecode(File('../testdata/duty_names.json').readAsStringSync()) as Map<String, dynamic>;

void main() {
  test('a duty as written is the one the service has (testdata/duty_names.json)', () {
    for (final [role as String, duties as List, taken as String] in (_table['asSet'] as List).cast<List<dynamic>>()) {
      expect(dutyAsSet(role, duties.cast<String>()), taken, reason: '$role in $duties');
    }
  });

  test('duty names near enough to ask about (testdata/duty_names.json)', () {
    for (final [a as String, b as String, near as bool] in (_table['nearly'] as List).cast<List<dynamic>>()) {
      expect(nearlyOneDuty(a, b), near, reason: '$a, $b');
      expect(nearlyOneDuty(b, a), near, reason: '$b, $a');
    }
  });
}
