import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/firebase/codec.dart';
import 'package:martha/domain/day.dart';

/// 通知同工填 (#91) as Firestore keeps it: what each unavailable/{uid} says
/// was asked, and how far they sent.
void main() {
  final at = DateTime.utc(2026, 11, 20, 9);

  test('what was asked of me, and how far I sent; nothing when never asked', () {
    final asked = unavailableAskedFromJson({
      'spans': [],
      'asked': {'at': Timestamp.fromDate(at), 'from': '2026-12', 'to': '2027-01'},
      'sentAt': Timestamp.fromDate(at.add(const Duration(hours: 1))),
      'sentThrough': '2027-01',
    })!;
    expect(
      (asked.from, asked.to, asked.sentThrough, asked.sent),
      (Day(2026, 12, 1), Day(2027, 1, 1), Day(2027, 1, 1), true),
    );
    expect(unavailableAskedFromJson({'spans': []}), isNull);
    expect(unavailableAskedFromJson(null), isNull);
  });

  test('sent through a month, or never', () {
    expect(sentThroughFromJson({'sentThrough': '2027-03'}), Day(2027, 3, 1));
    expect(sentThroughFromJson({'sentAt': Timestamp.fromDate(at)}), isNull, reason: 'sent before months were kept');
    expect(sentThroughFromJson({'sentThrough': '2027-03-01'}), isNull);
    expect(sentThroughFromJson(null), isNull);
  });
}
