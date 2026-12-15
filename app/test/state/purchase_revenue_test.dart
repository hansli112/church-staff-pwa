import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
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

String jws(Map<String, Object?> payload) {
  String part(Object o) => base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  return '${part({'alg': 'ES256'})}.${part(payload)}.sig';
}

void main() {
  late SharedPreferences prefs;
  late List<String> logged;
  Object? failWith;

  PurchaseRevenue revenue({bool ios = true}) => PurchaseRevenue(
    prefs: prefs,
    isIOS: ios,
    logTransaction: (id) async {
      if (failWith != null) throw failWith!;
      logged.add(id);
    },
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    logged = [];
    failWith = null;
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

  test('the environment is read from the signed transaction when the JSON is missing', () async {
    final r = revenue();
    await r.record(purchase('1', local: 'not json', server: jws({'environment': 'Sandbox'})));
    await r.record(purchase('2', local: '', server: jws({'environment': 'Production'})));
    expect(logged, ['2']);
  });

  test('an environment that cannot be read is not guessed', () async {
    await revenue().record(purchase('1', local: 'not json', server: 'garbage'));
    await revenue().record(purchase('2', local: '{}'));
    expect(logged, isEmpty);
  });

  test('a failed log is tried again with the next delivery', () async {
    failWith = PlatformException(code: 'firebase_analytics', message: 'Transaction not found');
    final r = revenue();
    await r.record(purchase('100'));
    expect(logged, isEmpty);
    failWith = null;
    await r.record(purchase('100'));
    expect(logged, ['100']);
  });

  test('a missing plugin or an unimplemented call never throws and is tried again', () async {
    failWith = MissingPluginException();
    await revenue().record(purchase('100'));
    failWith = UnimplementedError();
    await revenue().record(purchase('100'));
    failWith = null;
    await revenue().record(purchase('100'));
    expect(logged, ['100']);
  });

  test('a call that never answers gives up so the purchase can finish', () async {
    final r = PurchaseRevenue(
      prefs: prefs,
      isIOS: true,
      logTransaction: (_) => Completer<void>().future,
      wait: const Duration(milliseconds: 20),
    );
    await r.record(purchase('100'));
    await revenue().record(purchase('100'));
    expect(logged, ['100']);
  });

  test('errors are handed to onError, not thrown', () async {
    final errors = <Object>[];
    final r = PurchaseRevenue(
      prefs: prefs,
      isIOS: true,
      logTransaction: (_) async => throw StateError('boom'),
      onError: (e, _) => errors.add(e),
    );
    await r.record(purchase('100'));
    expect(errors, hasLength(1));
  });
}
