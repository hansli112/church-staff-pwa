import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../deep_link.dart';

/// The page the phone asks for while the app is still starting (#339), kept
/// for the router to open on.
///
/// Android ends the app's process but keeps its task in recents. A link
/// opened then (the home-screen widget's day, a church URL) brings that task
/// back with the intent it was first started with, and hands over the link
/// itself right after, as to an app already running: before there is a
/// router to hear it.
class StartLink with WidgetsBindingObserver {
  String? _asked;

  /// Before anything is waited for: what comes with nobody listening is gone.
  void listen() => WidgetsBinding.instance.addObserver(this);

  /// The last page asked for, if any. From here on the router hears of them.
  String? take() {
    WidgetsBinding.instance.removeObserver(this);
    final asked = _asked;
    _asked = null;
    return asked;
  }

  @override
  Future<bool> didPushRouteInformation(RouteInformation routeInformation) async {
    // Not a page: what it kept is looked for as the app starts.
    if (routeInformation.uri.scheme == shareExtensionScheme) return false;
    _asked = routeInformation.uri.toString();
    return true;
  }
}

/// Listening since main; none in a test that does not start the app so.
final startLinkProvider = Provider<StartLink?>((ref) => null);
