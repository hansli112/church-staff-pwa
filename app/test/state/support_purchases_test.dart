import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:martha/core/telemetry.dart';
import 'package:martha/state/purchase_revenue.dart';
import 'package:martha/state/support.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeIap implements InAppPurchase {
  final stream = StreamController<List<PurchaseDetails>>();
  final completed = <String?>[];
  final order = <String>[];

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => stream.stream;

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {
    completed.add(purchase.purchaseID);
    order.add('complete ${purchase.purchaseID}');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class SlowTelemetry extends NoTelemetry {
  SlowTelemetry(this.onLog);
  final Future<void> Function(String id) onLog;

  @override
  Future<void> logTransaction(String id) => onLog(id);
}

PurchaseDetails paid(String id) => PurchaseDetails(
  purchaseID: id,
  productID: 'supporter_monthly',
  verificationData: PurchaseVerificationData(
    localVerificationData: '{"environment":"Production"}',
    serverVerificationData: '',
    source: 'app_store',
  ),
  transactionDate: '1765000000000',
  status: PurchaseStatus.purchased,
)..pendingCompletePurchase = true;

void main() {
  late FakeIap iap;
  late SharedPreferences prefs;

  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    iap = FakeIap();
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  Future<(List<String?>, List<PurchaseResult>)> deliver(Future<void> Function(String id) onLog) async {
    final store = StoreKitPlayStore(
      iap: iap,
      revenue: PurchaseRevenue(
        prefs: prefs,
        isIOS: true,
        telemetry: SlowTelemetry(onLog),
        wait: const Duration(milliseconds: 50),
      ),
    );
    final results = <PurchaseResult>[];
    store.results.listen(results.add);
    iap.stream.add([paid('100')]);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    store.dispose();
    return (iap.completed, results);
  }

  test('a revenue log that throws does not stop the purchase from finishing', () async {
    final (completed, results) = await deliver((_) async => throw StateError('boom'));
    expect(completed, ['100']);
    expect(results.single.outcome, PurchaseOutcome.thanks);
    expect(results.single.productId, 'supporter_monthly');
    expect(results.single.paidAt, DateTime.fromMillisecondsSinceEpoch(1765000000000));
  });

  test('a revenue log that never answers does not hold the purchase back past its wait', () async {
    final (completed, results) = await deliver((_) => Completer<void>().future);
    expect(completed, ['100']);
    expect(results.single.outcome, PurchaseOutcome.thanks);
  });

  test('a logged purchase is finished after the log, with the result as before', () async {
    final (completed, results) = await deliver((id) async => iap.order.add('log $id'));
    expect(iap.order, ['log 100', 'complete 100']);
    expect(completed, ['100']);
    expect(results, hasLength(1));
  });
}
