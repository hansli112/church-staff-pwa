import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

import '../data/backend.dart';
import '../domain/analytics_gate.dart';
import 'web_page.dart';

/// Crash and error reporting plus product analytics.
///
/// Native apps: Crashlytics and GA4. Web: GA4, and errors go to the
/// logClientError function (Crashlytics has no web SDK). Only uid, church
/// ID and the error are reported, never names, emails or roster content
/// (docs/design.md, 數據與監控).
abstract interface class Telemetry {
  /// [fatal]: uncaught (PlatformDispatcher.onError), not reported by the
  /// framework. [during] and [library]: where the framework caught it
  /// ([errorPhase], [FlutterErrorDetails.library]).
  void recordError(Object error, StackTrace stack, {bool fatal = false, String? during, String? library});

  /// Sets the GA4 user property `church_id` and the Crashlytics key.
  void setChurch(String? churchId);
  void setUser(String? uid);

  /// Sets the GA4 user property `role`: mine in the church open now.
  void setRole(String? role);

  /// Tags native crash reports with the Shorebird patch running (0: none),
  /// which the build number Crashlytics records does not show.
  void setPatch(int? patch);
  void logEvent(String name, [Map<String, Object>? parameters]);

  /// Records an App Store transaction as GA4 revenue (iOS only). The native
  /// side looks the id up in the transaction history and throws when it is
  /// not there.
  Future<void> logTransaction(String id);

  /// A page coming up, by its route's pattern.
  void logScreen(String name);

  /// Crashes the native app, to check that Crashlytics receives crashes.
  /// Development builds only.
  void testCrash();
}

/// Which web errors are reported: at most 20 per page load, and each kind
/// once, so a render loop cannot flood the log or the inbox.
///
/// Errors that name a render object differ only in its name and hash
/// (`RenderBox was not laid out: minified:Class746#20b19`); one failed
/// layout leaves a dozen of them, so they count as one kind.
class WebErrorFilter {
  static const _cap = 20;
  static final _renderObject = RegExp(r'(minified:Class\d+|\b\w+)#[0-9a-f]{5}\b');
  final _sent = <String>{};

  /// The message to report for [error], or null when it is not reported.
  String? admit(Object error) {
    final message = error.toString().replaceAll(_renderObject, 'a render object');
    if (_sent.length >= _cap || !_sent.add(message)) return null;
    return message;
  }
}

/// The last pages up before a web error, oldest first, each with how long
/// before the error it came up: `/rosters 41s → /rosters/event/:id 0.3s`.
/// Pages by their route's pattern ([Telemetry.logScreen]), so no IDs or
/// names. What led to an error the stack cannot show: one of the engine's,
/// a page left a moment ago.
class ScreenTrail {
  static const _kept = 5;
  static const _max = 200;
  final _pages = <({String name, Duration at})>[];

  /// [name] came up at [at], from any fixed starting point.
  void add(String name, Duration at) {
    _pages.add((name: name, at: at));
    if (_pages.length > _kept) _pages.removeAt(0);
  }

  /// The trail for an error at [now]; null before any page. Within the
  /// log's 200 characters, the latest pages kept.
  String? describe(Duration now) {
    final steps = [
      for (final p in _pages) '${p.name} ${_seconds(now - p.at)}',
    ];
    while (steps.length > 1 && steps.join(' → ').length > _max) {
      steps.removeAt(0);
    }
    if (steps.isEmpty) return null;
    final trail = steps.join(' → ');
    return trail.length > _max ? trail.substring(trail.length - _max) : trail;
  }

  static String _seconds(Duration d) {
    final s = d.inMilliseconds / 1000;
    return '${s.toStringAsFixed(s < 10 ? 1 : 0)}s';
  }
}

/// What the framework was doing when it caught [details]' error, in a few
/// words: 「while dispatching a pointer event」, 「during performLayout()」,
/// 「building Text」. Cut before the first `(` (but an empty `()`), `[`, `#`,
/// `:`, `"`, `'` or line break, where a widget or render object would go on
/// with its arguments, keys and state, which can be names or roster text.
String? errorPhase(FlutterErrorDetails details) {
  final context = details.context?.toDescription();
  if (context == null) return null;
  final cut = context.indexOf(_phaseEnd);
  final phase = (cut < 0 ? context : context.substring(0, cut)).trim();
  if (phase.isEmpty) return null;
  return phase.length > 100 ? phase.substring(0, 100) : phase;
}

final _phaseEnd = RegExp('\\((?!\\))|[\\[#:"\'\\n]');

/// [stack] as text; empty when it cannot be read, as a browser error whose
/// JavaScript stack is gone throws when printed.
String stackText(StackTrace stack) {
  try {
    return stack.toString();
  } catch (_) {
    return '';
  }
}

/// The commit the web build was made from: the last that changed app/,
/// from `--dart-define=APP_COMMIT=…` (scripts/deploy.sh). Empty in builds
/// made otherwise.
const appCommit = String.fromEnvironment('APP_COMMIT');

/// Which build a web error came from, as Error Reporting shows and filters
/// it (logClientError's serviceContext.version): the commit, then the
/// release 關於 shows (`3e4cdab-0123456789abcdef0123`); the release alone
/// when the build has no commit (`development` outside a deployed page).
/// Each build numbers its wasm functions anew, so the same error comes back
/// as a new one in each build; this tells them apart.
String webErrorVersion(String release, {String commit = appCommit}) => commit.isEmpty ? release : '$commit-$release';

/// FlutterError.onError: reports the error to [telemetry] first, then
/// prints it ([present], FlutterError.presentError). Printing can throw
/// (a JavaScript stack that is gone), and the error it was about would
/// then never be reported: on the web only what it broke afterwards was.
FlutterExceptionHandler flutterErrorReporter(
  Telemetry telemetry, {
  void Function(FlutterErrorDetails)? present,
}) => (details) {
  telemetry.recordError(
    details.exception,
    details.stack ?? StackTrace.empty,
    during: errorPhase(details),
    library: details.library,
  );
  try {
    (present ?? FlutterError.presentError)(details);
  } catch (_) {
    // Reported above; the console only misses it.
  }
};

class NoTelemetry implements Telemetry {
  const NoTelemetry();

  @override
  void recordError(Object error, StackTrace stack, {bool fatal = false, String? during, String? library}) {}

  @override
  void setChurch(String? churchId) {}

  @override
  void setUser(String? uid) {}

  @override
  void setRole(String? role) {}

  @override
  void setPatch(int? patch) {}

  @override
  void logEvent(String name, [Map<String, Object>? parameters]) {}

  @override
  Future<void> logTransaction(String id) async {}

  @override
  void logScreen(String name) {}

  @override
  void testCrash() {}
}

class FirebaseTelemetry implements Telemetry {
  /// [version]: the build web errors say they came from ([webErrorVersion]);
  /// native crashes carry the app's version and build number already, and
  /// the patch ([setPatch]). [web]: report as the web build does, in tests.
  /// [gated]: analytics behind the cookie consent, in place of the SDK's.
  FirebaseTelemetry({
    required this._cloud,
    bool analytics = true,
    Analytics? gated,
    this._version,
    @visibleForTesting this._web = kIsWeb,
  }) : _analytics = gated ?? (analytics ? FirebaseSdkAnalytics(FirebaseAnalytics.instance) : null);

  final CloudApi _cloud;
  final Analytics? _analytics;
  final String? _version;
  final bool _web;
  String? _churchId;

  /// The page up now, by its route's pattern ([logScreen]).
  String? _screen;

  final _webErrors = WebErrorFilter();
  final _trail = ScreenTrail();
  final _sinceStart = Stopwatch()..start();

  @override
  void recordError(Object error, StackTrace stack, {bool fatal = false, String? during, String? library}) {
    if (_web) {
      final message = _webErrors.admit(error);
      if (message == null) return;
      _cloud.logError(
        message: message.length > 1000 ? message.substring(0, 1000) : message,
        // The start kept, where it was thrown; logClientError takes 16000.
        stack: _trim(stackText(stack), 16000),
        agent: _trim(userAgent(), 300),
        churchId: _churchId,
        screen: _screen,
        during: during,
        library: library,
        fatal: fatal,
        trail: _trail.describe(_sinceStart.elapsed),
        memory: pageMemory(),
        version: _version,
      );
      return;
    }
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: fatal);
  }

  static String _trim(String s, int max) => s.length > max ? s.substring(0, max) : s;

  @override
  void setChurch(String? churchId) {
    _churchId = churchId;
    _analytics?.setUserProperty(churchIdKey, churchId);
    if (!_web) FirebaseCrashlytics.instance.setCustomKey('church_id', churchId ?? '');
  }

  @override
  void setUser(String? uid) {
    _analytics?.setUserId(uid);
    if (!_web) FirebaseCrashlytics.instance.setUserIdentifier(uid ?? '');
  }

  @override
  void setRole(String? role) {
    _analytics?.setUserProperty('role', role);
  }

  @override
  void setPatch(int? patch) {
    if (!_web) FirebaseCrashlytics.instance.setCustomKey('shorebird_patch_number', patch ?? 0);
  }

  @override
  void logEvent(String name, [Map<String, Object>? parameters]) {
    _analytics?.logEvent(name, parameters);
  }

  @override
  Future<void> logTransaction(String id) async => await _analytics?.logTransaction(id);

  @override
  void logScreen(String name) {
    _screen = name;
    _trail.add(name, _sinceStart.elapsed);
    _analytics?.logScreenView(name);
  }

  @override
  void testCrash() {
    if (!_web) FirebaseCrashlytics.instance.crash();
  }
}

/// [Analytics] as the Firebase SDK has it.
class FirebaseSdkAnalytics implements Analytics {
  /// [inOrder]: each call waits for the one before. Android's plugin runs
  /// every call on a thread of its own, so an event could overtake turning
  /// collection off, or come before it is on.
  FirebaseSdkAnalytics(this._sdk, {this._inOrder = false});

  final FirebaseAnalytics _sdk;
  final bool _inOrder;
  Future<void> _last = Future.value();

  Future<void> _send(Future<void> Function() call) {
    if (!_inOrder) return call();
    final done = _last.then((_) => call());
    _last = done.catchError((Object _) {});
    // Its error is told apart from the queue's, which goes on.
    return done.then((_) {});
  }

  @override
  void setUserId(String? id) => _send(() => _sdk.setUserId(id: id));

  @override
  void setUserProperty(String name, String? value) => _send(() => _sdk.setUserProperty(name: name, value: value));

  @override
  void logEvent(String name, [Map<String, Object>? parameters]) =>
      _send(() => _sdk.logEvent(name: name, parameters: parameters));

  @override
  void logScreenView(String name) => _send(() => _sdk.logScreenView(screenName: name, screenClass: name));

  @override
  Future<void> logTransaction(String id) => _send(() => _sdk.logTransaction(id));

  @override
  void setCollectionEnabled(bool enabled) => _send(() => _sdk.setAnalyticsCollectionEnabled(enabled));

  /// Off once more after it: neither SDK says that the reset keeps it off.
  @override
  void forget() {
    _send(_sdk.resetAnalyticsData);
    setCollectionEnabled(false);
  }
}
