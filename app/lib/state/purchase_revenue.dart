import 'dart:async';
import 'dart:convert';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 把 App Store 的付款記到 GA4（只有 iOS）。
///
/// StoreKit 2 的交易 Firebase 不會自己記，要呼叫 logTransaction。
/// 每個交易 id 只記一次（id 存在 prefs），只記 Production、沒被退款的。
/// Android 由 Firebase 主控台連 Google Play，這裡不送，免得重複。
class PurchaseRevenue {
  PurchaseRevenue({
    required this.prefs,
    required this.isIOS,
    Future<void> Function(String id)? logTransaction,
    this.wait = const Duration(seconds: 5),
    this.onError,
  }) : _log = logTransaction ?? ((id) => FirebaseAnalytics.instance.logTransaction(id));

  static const _key = 'revenue_logged_ids';

  final SharedPreferences prefs;
  final bool isIOS;
  final Duration wait;
  final void Function(Object error, StackTrace stack)? onError;
  final Future<void> Function(String id) _log;

  /// 不會丟例外；失敗的不標記，下次送來再試。
  Future<void> record(PurchaseDetails p) async {
    try {
      final id = p.purchaseID;
      if (!isIOS || p.status != PurchaseStatus.purchased) return;
      if (id == null || id.isEmpty) return;
      final seen = prefs.getStringList(_key) ?? const <String>[];
      if (seen.contains(id)) return;

      final info = _transaction(p.verificationData);
      final env = info?['environment'];
      if (env is! String) return; // 讀不到就不猜
      if (env.toLowerCase() != 'production' || info?['revocationDate'] != null) {
        await _markSeen(id);
        return;
      }
      await _log(id).timeout(wait);
      await _markSeen(id);
    } catch (e, s) {
      onError?.call(e, s);
    }
  }

  Future<void> _markSeen(String id) async {
    final seen = prefs.getStringList(_key) ?? const <String>[];
    await prefs.setStringList(_key, [...seen, id]);
  }

  Map<String, dynamic>? _transaction(PurchaseVerificationData v) {
    final local = _json(v.localVerificationData);
    if (local?['environment'] is String) return local;
    final parts = v.serverVerificationData.split('.');
    if (parts.length != 3) return local;
    try {
      return _json(utf8.decode(base64Url.decode(base64Url.normalize(parts[1])))) ?? local;
    } catch (_) {
      return local;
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
