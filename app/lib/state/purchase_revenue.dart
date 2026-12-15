import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/telemetry.dart';

/// Records App Store payments as GA4 revenue (iOS only).
///
/// Firebase logs only StoreKit 1 transactions by itself, so a StoreKit 2
/// transaction needs [Telemetry.logTransaction]. Android is left to the
/// Firebase link to Google Play, so nothing is sent from here.
///
/// Each transaction id is logged at most once, and only when it is a
/// Production transaction that is neither revoked nor family-shared. The id
/// is marked before the call, and a failure is given up, not retried: the
/// caller finishes the transaction right after, and StoreKit never delivers a
/// finished transaction again, so there is no next time. The same Apple ID on
/// several devices logs each payment once per device.
class PurchaseRevenue {
  PurchaseRevenue({
    required this.prefs,
    required this.isIOS,
    required this.telemetry,
    // The caller waits for this before it finishes the purchase.
    this.wait = const Duration(seconds: 3),
  });

  static const _key = 'revenue_logged_ids';

  final SharedPreferences prefs;
  final bool isIOS;
  final Telemetry telemetry;
  final Duration wait;

  /// Never throws, and returns within [wait].
  Future<void> record(PurchaseDetails p) async {
    try {
      final id = p.purchaseID;
      if (!isIOS || p.status != PurchaseStatus.purchased) return;
      if (id == null || id.isEmpty) return;
      final seen = prefs.getStringList(_key) ?? const <String>[];
      if (seen.contains(id)) return;
      // Marked first: a call that answers after the wait must not be counted
      // again by a later delivery.
      await prefs.setStringList(_key, [...seen, id]);

      final info = _json(p.verificationData.localVerificationData);
      final env = info?['environment'];
      if (env is! String) return; // Not guessed.
      if (env.toLowerCase() != 'production' || info?['revocationDate'] != null) return;
      // A missing field counts as own: only a shared one is known not to pay.
      final owner = info?['inAppOwnershipType'];
      if (owner is String && owner.toUpperCase() != 'PURCHASED') return;
      await telemetry.logTransaction(id).timeout(wait);
    } on TimeoutException {
      // Given up.
    } on PlatformException catch (e, s) {
      // An unverified transaction is not in the history: not a bug.
      if (e.message?.contains('Transaction not found') ?? false) return;
      telemetry.recordError(e, s);
    } catch (e, s) {
      telemetry.recordError(e, s);
    }
  }

  Map<String, dynamic>? _json(String s) {
    try {
      final v = jsonDecode(s);
      return v is Map<String, dynamic> ? v : null;
    } catch (_) {
      return null;
    }
  }
}
