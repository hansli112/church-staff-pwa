import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/han_fold_data.dart';

void main() {
  test('the Dart and the functions copy of the 簡繁 table are the same (generated together)', () {
    final ts = File('../functions/src/hanFoldData.ts').readAsStringSync();
    final m = RegExp(r"hanFoldGroups\s*=\s*((?:\s*'[^']*'\s*\+?)+)").firstMatch(ts);
    expect(m, isNotNull, reason: 'hanFoldGroups not found in hanFoldData.ts');
    final tsGroups = RegExp(r"'([^']*)'").allMatches(m!.group(1)!).map((x) => x.group(1)).join();
    expect(tsGroups, hanFoldGroups);
  });
}
