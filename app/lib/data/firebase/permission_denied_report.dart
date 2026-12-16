// Diagnostics for #175: when a call ends as permissionDenied, say where the
// refusal came from and what the sign-in looked like. Carries no uid, email
// or name, only the sign-in state, provider ids and platform.

class PermissionDeniedReport implements Exception {
  PermissionDeniedReport._(this._message, this.signedIn);

  /// The app's own uid check in `_onlineTransaction` refused.
  factory PermissionDeniedReport.uidCheck({
    required bool signedIn,
    required bool uidChanged,
    required List<String> providers,
    required String platform,
  }) => PermissionDeniedReport._(
    _format('uid-check', signedIn, '$uidChanged', providers, platform),
    signedIn,
  );

  /// The SDK answered with a raw `permission-denied` / `unauthenticated`.
  factory PermissionDeniedReport.sdk({
    required String code,
    required bool signedIn,
    required List<String> providers,
    required String platform,
  }) => PermissionDeniedReport._(
    _format('sdk:$code', signedIn, 'n/a', providers, platform),
    signedIn,
  );

  final String _message;

  /// A refusal after sign-out is expected, not a diagnosis; it is dropped.
  final bool signedIn;

  static String _format(
    String source,
    bool signedIn,
    String uidChanged,
    List<String> providers,
    String platform,
  ) =>
      'permission-denied source=$source signedIn=$signedIn '
      'uidChanged=$uidChanged '
      'provider=${providers.isEmpty ? 'none' : providers.join(',')} '
      'platform=$platform';

  @override
  String toString() => _message;
}

class PermissionDeniedReporter {
  PermissionDeniedReporter._();

  /// Set by main.dart to the telemetry; null means nothing is sent.
  static void Function(Object error, StackTrace stack)? hook;

  static bool _reporting = false;

  /// Fire and forget: never throws, never loops.
  static void report(PermissionDeniedReport report) {
    final h = hook;
    if (h == null || _reporting || !report.signedIn) return;
    _reporting = true;
    try {
      h(report, StackTrace.current);
    } catch (_) {
      // Diagnostics must never break the call being diagnosed.
    } finally {
      _reporting = false;
    }
  }
}
