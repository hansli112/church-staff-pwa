import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/admin_codec.dart';

/// Kept on the device as JSON text, read back as the reply was.
Map<Object?, Object?> _stored(Map<String, Object?> json) => jsonDecode(jsonEncode(json)) as Map;

void main() {
  test('every back-office reply reads back from its kept copy unchanged', () {
    final churches = {
      'churches': [
        {
          'id': 'grace',
          'name': '恩典堂',
          'status': 'suspended',
          'memberCount': 12,
          'admins': [
            {'uid': 'pastor', 'name': '王牧師', 'email': 'pastor@example.com', 'role': 'admin'},
          ],
        },
      ],
    };
    expect(churchSummariesToJson(churchSummariesFromJson(_stored(churches))), churches);

    final members = {
      'members': [
        {'uid': 'pastor', 'name': '王牧師', 'email': 'pastor@example.com', 'role': 'admin'},
        {'uid': 'mary', 'name': '馬利亞', 'email': 'mary@example.com', 'role': 'staff'},
      ],
    };
    expect(churchMembersToJson(churchMembersFromJson(_stored(members))), members);

    final stats = {
      'days': [
        {'date': '2026-10-18', 'users': 40, 'cost_usd': 0.42},
      ],
    };
    expect(dailyStatsToJson(dailyStatsFromJson(_stored(stats))), stats);

    final funding = {
      'costs': [
        {
          'name': 'Apple 開發者',
          'amount': 99,
          'currency': 'USD',
          'per': 'year',
        },
        {'name': '網域', 'amount': 30.5, 'currency': 'TWD', 'per': 'month', 'paidMonth': '2026-11'},
        {'name': 'Play 註冊費', 'amount': 800, 'currency': 'TWD', 'per': 'once', 'paidMonth': '2026-10'},
      ],
      'months': [
        {'month': '2026-10', 'received': 300, 'target': 800},
      ],
      'funding': {
        'month': '2026-10',
        'target': 800,
        'received': 300,
        'carried': 0,
        'monthsLeft': 2,
        'balance': -1230,
        'balanceMonths': 0,
        'spentSince': 1530,
        'receivedSince': 300,
        'costs': [
          {
            'name': 'Apple 開發者',
            'names': {'en': 'Apple Developer'},
            'perMonth': 260,
            'per': 'year',
          },
          {'name': '網域', 'perMonth': 31, 'per': 'month'},
          {'name': 'Google 雲端', 'perMonth': 240, 'per': 'month', 'cloud': true},
        ],
      },
      'payments': [
        {
          'store': 'apple',
          'productId': 'tip_small',
          'amount': 7.79,
          'currency': 'MYR',
          'amountTwd': 62,
          'refundedTwd': 0,
          'month': '2026-10',
          'at': 1793600100000,
        },
      ],
    };
    expect(fundingOverviewToJson(fundingOverviewFromJson(_stored(funding))), funding);

    // A backend without the balance yet: none, not an even one.
    final old = fundingFromJson({'month': '2026-10', 'target': 500, 'received': 1, 'carried': 0, 'monthsLeft': 0});
    expect(old.balance, isNull);
    expect(old.balanceMonths, isNull);
    expect(old.spentSince, isNull);
    expect(old.receivedSince, isNull);
    expect(fundingToJson(old).containsKey('balance'), isFalse);
    expect(fundingToJson(old).containsKey('spentSince'), isFalse);
  });

  test('a cost list from a backend that still sends names saves none back', () {
    final read = fundingOverviewFromJson({
      'costs': [
        {
          'name': '網域',
          'names': {'en': 'My domain'},
          'amount': 600,
          'currency': 'TWD',
          'per': 'year',
        },
      ],
    });
    expect(costItemToJson(read.costs.single), {'name': '網域', 'amount': 600, 'currency': 'TWD', 'per': 'year'});
  });

  test('a one-time line stays one-time in the kept copy', () {
    final line = {'name': '註冊費', 'perMonth': 828, 'per': 'once'};
    final read = fundingFromJson({
      'month': '2026-10',
      'target': 828,
      'costs': [line],
    });
    expect(read.costs.single.once, isTrue);
    expect(fundingToJson(read)['costs'], [line]);
  });
}
