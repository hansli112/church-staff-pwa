import 'dart:async';

import 'package:flutter/services.dart';
import 'package:martha/core/telemetry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:martha/state/purchase_revenue.dart';
import 'package:shared_preferences/shared_preferences.dart';

PurchaseDetails purchase(
  String? id, {
  PurchaseStatus status = PurchaseStatus.purchased,
  String local = '{"environment":"Production"}',
  String server = '',
}) => PurchaseDetails(
  purchaseID: id,
  productID: 'support_monthly',
  verificationData: PurchaseVerificationData(
    localVerificationData: local,
    serverVerificationData: server,
    source: 'app_store',
  ),
  transactionDate: '1765000000000',
  status: status,
);

class FakeTelemetry extends NoTelemetry {
  FakeTelemetry(this.onLog);
  final Future<void> Function(String id) onLog;
  final errors = <Object>[];

  @override
  Future<void> logTransaction(String id) => onLog(id);

  @override
  void recordError(Object error, StackTrace stack, {bool fatal = false, String? during, String? library}) =>
      errors.add(error);
}

void main() {
  late SharedPreferences prefs;
  late List<String> logged;
  Object? failWith;

  late FakeTelemetry telemetry;

  PurchaseRevenue revenue({bool ios = true, Duration wait = const Duration(seconds: 3)}) =>
      PurchaseRevenue(prefs: prefs, isIOS: ios, telemetry: telemetry, wait: wait);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    logged = [];
    failWith = null;
    telemetry = FakeTelemetry((id) async {
      if (failWith != null) throw failWith!;
      logged.add(id);
    });
  });

  test('a production purchase on iOS is logged once, by its transaction id', () async {
    final r = revenue();
    await r.record(purchase('100'));
    await r.record(purchase('100'));
    expect(logged, ['100']);
  });

  test('a renewal that comes with its own id is logged too', () async {
    final r = revenue();
    await r.record(purchase('100'));
    await r.record(purchase('101'));
    expect(logged, ['100', '101']);
  });

  test('an id seen before a relaunch is not logged again', () async {
    await revenue().record(purchase('100'));
    await revenue().record(purchase('100'));
    expect(logged, ['100']);
  });

  test('a restore is not a new payment', () async {
    await revenue().record(purchase('100', status: PurchaseStatus.restored));
    expect(logged, isEmpty);
  });

  test('pending, canceled and error purchases are not logged', () async {
    final r = revenue();
    for (final s in [PurchaseStatus.pending, PurchaseStatus.canceled, PurchaseStatus.error]) {
      await r.record(purchase('100', status: s));
    }
    expect(logged, isEmpty);
  });

  test('Android is left to the Play link in Firebase', () async {
    await revenue(ios: false).record(purchase('100'));
    expect(logged, isEmpty);
  });

  test('without an id there is nothing to log', () async {
    await revenue().record(purchase(null));
    await revenue().record(purchase(''));
    expect(logged, isEmpty);
  });

  test('sandbox (TestFlight, review) and Xcode transactions are not logged, and not retried', () async {
    for (final (id, env) in [('1', 'Sandbox'), ('2', 'Xcode'), ('3', 'LocalTesting')]) {
      await revenue().record(purchase(id, local: '{"environment":"$env"}'));
    }
    expect(logged, isEmpty);
    await revenue().record(purchase('1', local: '{"environment":"Production"}'));
    expect(logged, isEmpty, reason: 'a skipped id stays skipped');
  });

  test('a revoked transaction is not logged', () async {
    await revenue().record(purchase('1', local: '{"environment":"Production","revocationDate":1765000000000}'));
    expect(logged, isEmpty);
  });

  test('an environment that cannot be read is not guessed', () async {
    await revenue().record(purchase('1', local: 'not json', server: 'garbage'));
    await revenue().record(purchase('2', local: '{}'));
    expect(logged, isEmpty);
  });

  test('a family-shared purchase is not the family member\'s revenue', () async {
    await revenue().record(purchase('1', local: '{"environment":"Production","inAppOwnershipType":"FAMILY_SHARED"}'));
    expect(logged, isEmpty);
    await revenue().record(purchase('1'));
    expect(logged, isEmpty, reason: 'a skipped id stays skipped');
  });

  test('an own purchase is logged', () async {
    await revenue().record(purchase('1', local: '{"environment":"Production","inAppOwnershipType":"PURCHASED"}'));
    expect(logged, ['1']);
  });

  test('a failed log is given up: the transaction is finished and never comes again', () async {
    failWith = StateError('boom');
    final r = revenue();
    await r.record(purchase('100'));
    failWith = null;
    await r.record(purchase('100'));
    expect(logged, isEmpty);
  });

  test('a call that never answers is given up after the wait, and a late answer does not count twice', () async {
    final late = Completer<void>();
    telemetry = FakeTelemetry((id) {
      logged.add(id);
      return late.future;
    });
    final r = revenue(wait: const Duration(milliseconds: 20));
    await r.record(purchase('100'));
    late.complete();
    await r.record(purchase('100'));
    expect(logged, ['100']);
    expect(telemetry.errors, isEmpty, reason: 'a timeout is not worth a crash report');
  });

  test('"Transaction not found" (unverified transaction) is not sent to Crashlytics', () async {
    failWith = PlatformException(code: 'firebase_analytics', message: 'Transaction not found');
    await revenue().record(purchase('100'));
    expect(telemetry.errors, isEmpty);
  });

  test('other errors are handed to telemetry, never thrown', () async {
    failWith = StateError('boom');
    await revenue().record(purchase('100'));
    failWith = MissingPluginException();
    await revenue().record(purchase('101'));
    expect(telemetry.errors, hasLength(2));
  });
}
