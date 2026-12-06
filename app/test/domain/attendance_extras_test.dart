import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/models.dart';

// 新朋友 and 決志 of a day's 人數 (2026-12-06), and 這天沒排招待.
void main() {
  group('attendanceExtrasFit', () {
    test('is for numbers within the count', () {
      expect(attendanceExtrasFit(10), isTrue);
      expect(attendanceExtrasFit(10, newcomers: 10, decisions: 0), isTrue);
      expect(attendanceExtrasFit(10, newcomers: 11), isFalse);
      expect(attendanceExtrasFit(10, decisions: 11), isFalse);
      expect(attendanceExtrasFit(10, newcomers: -1), isFalse);
      expect(attendanceExtrasFit(0, newcomers: 1), isFalse);
    });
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
