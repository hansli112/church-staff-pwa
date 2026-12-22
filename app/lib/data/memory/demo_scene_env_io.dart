import 'dart:io';

import 'package:flutter/services.dart';

/// The scene a native demo build opens: the app's `tmp/demo_scene` file,
/// written from the Mac before launching (iOS hands the app no environment):
/// `echo t1-admin > "$(xcrun simctl get_app_container <sim> app.marthasit data)/tmp/demo_scene"`.
///
/// With a scene set, it also asks iOS to allow notifications (through the
/// messaging plugin's channel, Firebase is not set up in demo), so the
/// videos can show the ones `xcrun simctl push` sends.
String? demoSceneFromEnvironment() {
  final file = File('${Directory.systemTemp.path}/demo_scene');
  if (!file.existsSync()) return null;
  final scene = file.readAsStringSync().trim();
  if (scene.isEmpty) return null;
  const MethodChannel('plugins.flutter.io/firebase_messaging')
      .invokeMethod<void>('Messaging#requestPermission', {
        'appName': '[DEFAULT]',
        'permissions': {'alert': true, 'badge': true, 'sound': true},
      })
      .catchError((_) {});
  return scene;
}
