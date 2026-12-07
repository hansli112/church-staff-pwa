import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/firebase/codec.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/unavailable.dart';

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
      (asked.from, asked.to, asked.sentMonths, asked.sent),
      (Day(2026, 12, 1), Day(2027, 1, 1), SentMonths.through(Day(2027, 1, 1)), true),
    );
    expect(unavailableAskedFromJson({'spans': []}), isNull);
    expect(unavailableAskedFromJson(null), isNull);
  });

  test('sent months: the stretches, or every month through sentThrough for a doc from before them, or none', () {
    expect(
      sentMonthsFromJson({
        'sentMonths': [
          {'from': '2027-03', 'to': '2027-04'},
          {'from': '2026-12', 'to': '2027-01'},
        ],
        'sentThrough': '2027-04',
      }),
      SentMonths([(from: Day(2026, 12, 1), to: Day(2027, 1, 1)), (from: Day(2027, 3, 1), to: Day(2027, 4, 1))]),
      reason: 'February was never asked',
    );
    expect(sentMonthsFromJson({'sentThrough': '2027-03'}), SentMonths.through(Day(2027, 3, 1)));
    expect(
      sentMonthsFromJson({'sentAt': Timestamp.fromDate(at)}).isEmpty,
      isTrue,
      reason: 'sent before months were kept',
    );
    expect(sentMonthsFromJson({'sentThrough': '2027-03-01'}).isEmpty, isTrue);
    expect(sentMonthsFromJson(null).isEmpty, isTrue);
  });
}
