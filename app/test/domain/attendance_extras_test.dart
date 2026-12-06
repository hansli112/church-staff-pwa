import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/firebase/codec.dart';
import 'package:martha/domain/models.dart';

/// The rows functions/test/attendance.test.ts and firestore-tests/rules.test.js run too.
final _days =
    (jsonDecode(File('../testdata/attendance_day.json').readAsStringSync()) as Map<String, dynamic>)['days']
        as List<dynamic>;

/// A row's day as the app holds it.
AttendanceDay _dayOf(Map<String, dynamic> d) {
  if (d['none'] == true) return const AttendanceDay.none();
  final note = switch (d['note']) {
    {'repeat': final String text, 'times': final int times} => text * times,
    final String text => text,
    _ => '',
  };
  return AttendanceDay.count(
    d['count'] as int,
    note: note,
    newcomers: d['newcomers'] as int?,
    decisions: d['decisions'] as int?,
  );
}

// 新朋友 and 決志 of a day's 人數 (2026-12-06), and 這天沒排招待.
void main() {
  group('validAttendanceDay (testdata/attendance_day.json)', () {
    for (final r in _days.cast<Map<String, dynamic>>()) {
      if (r['app'] == false) continue;
      test(r['why'] as String, () {
        final day = _dayOf(r['day'] as Map<String, dynamic>);
        expect(validAttendanceDay(day), r['valid']);
        // What a callable is sent reads back as the same day.
        expect(attendanceDayFromJson(attendanceDayToCall(day)), day);
      });
    }

    test('a 小組 that met with another holds no 人數 of its own to save', () {
      expect(validAttendanceDay(const AttendanceDay.joined('small:g1')), isFalse);
    });
  });

  test('a callable is sent the note as typed, empty too, and no 新朋友 or 決志 not told', () {
    expect(attendanceDayToCall(const AttendanceDay.count(30)), {'count': 30, 'note': ''});
    expect(attendanceDayToCall(const AttendanceDay.count(30, note: ' 多 ', newcomers: 3, decisions: 0)), {
      'count': 30,
      'note': ' 多 ',
      'newcomers': 3,
      'decisions': 0,
    });
    expect(attendanceDayToCall(const AttendanceDay.none(together: ['small:g2'])), {'none': true});
  });

  group('dutiesWithNobody', () {
    const record = AttendanceRecord(fillerDuties: ['招待', '司事']);
    const staffed = Duty(role: '招待', people: ['小美']);
    const empty = Duty(role: '招待');

    test('names every duty it asks when none has anyone', () {
      expect(dutiesWithNobody(record, const []), ['招待', '司事']);
      expect(
        dutiesWithNobody(record, const [
          empty,
          Duty(role: '司琴', people: ['A']),
        ]),
        ['招待', '司事'],
      );
      expect(dutiesWithNobody(record, const [Duty(role: '招待', undecided: true)]), ['招待', '司事']);
    });

    test('names nothing when one has someone', () {
      expect(dutiesWithNobody(record, const [staffed]), isEmpty);
      expect(
        dutiesWithNobody(record, const [
          empty,
          Duty(role: '司事', people: ['A']),
        ]),
        isEmpty,
      );
    });

    test('names nothing when others were asked by name, or no duty is asked', () {
      expect(dutiesWithNobody(const AttendanceRecord(fillerDuties: ['招待'], fillers: ['mei']), const []), isEmpty);
      expect(dutiesWithNobody(const AttendanceRecord(), const []), isEmpty);
    });
  });

  test('a day keeps its 新朋友 and 決志 in its equality', () {
    expect(const AttendanceDay.count(5, newcomers: 1), isNot(const AttendanceDay.count(5)));
    expect(const AttendanceDay.count(5, decisions: 1), isNot(const AttendanceDay.count(5, newcomers: 1)));
    expect(
      const AttendanceDay.count(5, newcomers: 1, decisions: 1),
      const AttendanceDay.count(5, newcomers: 1, decisions: 1),
    );
  });
}
