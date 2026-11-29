import 'app_update_gateway_stub.dart' if (dart.library.js_interop) 'app_update_gateway_web.dart' as platform;

class AppUpdateCheck {
  const AppUpdateCheck({required this.available, required this.version});
  final bool available;
  final String version;
}

/// Activation and reload are deliberately separate so the Dart state layer
/// can recheck drafts, pending writes, route and identity after the SW replies.
abstract interface class AppUpdateGateway {
  String get runningVersion;
  bool get supported;

  /// [quiet]: one the app makes on its own (back in front, hourly), which
  /// finds nothing until the page has installed its own release.
  Future<AppUpdateCheck> check({bool quiet = false});
  Future<void> activate();
  void setEditing(bool editing);

  /// [force]: even with a field focused (the too-old page, over a hidden app).
  void reload({bool force = false});
}

AppUpdateGateway createAppUpdateGateway() => platform.createGateway();
