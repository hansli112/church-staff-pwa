import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shorebird_code_push/shorebird_code_push.dart';

import '../data/backend.dart';
import 'providers.dart';

/// Where a store app came from, and so where it is updated.
enum AppStore {
  googlePlay('Google Play'),
  appStore('App Store');

  const AppStore(this.label);

  /// The store's own name, the same in every language.
  final String label;

  /// The app's page in the store.
  Uri get page => switch (this) {
    googlePlay => Uri.https('play.google.com', '/store/apps/details', {'id': 'app.marthasit'}),
    appStore => Uri.https('apps.apple.com', '/app/id$appleAppId'),
  };

  /// [page] as a button in the web app links to it, saying so to the
  /// store's reports, as the website's links do (scripts/build-site.mjs):
  /// the App Store's campaign, Google Play's referrer with where on the web
  /// app it was.
  Uri fromWeb(String from) => switch (this) {
    googlePlay => page.replace(
      queryParameters: {
        ...page.queryParameters,
        'referrer': Uri(
          queryParameters: {'utm_source': 'marthasit.com', 'utm_medium': 'web_app', 'utm_campaign': from},
        ).query,
      },
    ),
    appStore => Uri.https('apps.apple.com', '/app/apple-store/id$appleAppId', {
      'pt': '129631762',
      'ct': 'web_app',
      'mt': '8',
    }),
  };

  /// Where to rate the app: the App Store opens its review form; Google
  /// Play has none to link to, only the page with its ratings.
  Uri get review => switch (this) {
    googlePlay => page,
    appStore => page.replace(queryParameters: {'action': 'write-review'}),
  };

  /// This phone's store; null on the web and on desktops, which have none.
  static AppStore? get current => kIsWeb
      ? null
      : switch (defaultTargetPlatform) {
          TargetPlatform.android => googlePlay,
          TargetPlatform.iOS => appStore,
          _ => null,
        };

  /// The lowest build of this store's app that may still run.
  int lowestIn(MinimumBuilds min) => switch (this) {
    googlePlay => min.android,
    appStore => min.ios,
  };
}

/// Whether both stores list the app publicly, so its page opens for anyone
/// (支持頁's 評分支持我們). Both have since 2026-11-11 (1.0.1).
final storePagesPublicProvider = Provider<bool>((_) => true);

/// The app's Apple ID in the App Store (App Store Connect → App Information).
/// Its page only opens once the app is listed (#40), so raise `minBuild.ios`
/// after that.
const appleAppId = '6823826952';

/// The store app running: its store, its version (`1.0.0`), build number
/// (pubspec's `+12`) and the Shorebird patch it runs, if any
/// (docs/firebase-setup.md〈上架與熱更新（Shorebird）〉).
class AppBuild {
  const AppBuild({required this.store, required this.version, required this.number, this.patch});

  final AppStore store;
  final String version;
  final int number;

  /// The hot fix running, which the store build number does not show; null
  /// without one, or where Shorebird is not (`flutter run`).
  final int? patch;

  /// As 設定 shows it: `1.0.0 (12)`.
  String get label => '$version ($number)';

  /// This phone's, read once at start; null on the web, which updates itself,
  /// and if the phone will not say (then nothing is held back).
  static Future<AppBuild?> read() async {
    final store = AppStore.current;
    if (store == null) return null;
    try {
      final info = await PackageInfo.fromPlatform();
      final number = int.tryParse(info.buildNumber);
      if (number == null) return null;
      return AppBuild(store: store, version: info.version, number: number, patch: await _runningPatch());
    } catch (_) {
      return null;
    }
  }

  /// The patch this launch runs (one downloaded now runs from the next).
  static Future<int?> _runningPatch() async {
    final updater = ShorebirdUpdater();
    if (!updater.isAvailable) return null;
    try {
      return (await updater.readCurrentPatch())?.number;
    } catch (_) {
      return null;
    }
  }
}

/// The store app running, set at start ([AppBuild.read]); null on the web,
/// in the demo and in tests that do not say.
final appBuildProvider = Provider<AppBuild?>((ref) => null);

/// The oldest builds the backend still lets run, live: raising it reaches
/// an open app too.
final minimumBuildsProvider = StreamProvider<MinimumBuilds>(
  (ref) => ref.watch(backendProvider).platform.minimumBuilds(),
);

/// Whether who arranges sees which of those they are about to tell have
/// notifications off (#341), and everyone is told so. Off while not read.
final showNotificationsOffProvider = Provider<bool>(
  (ref) => ref.watch(minimumBuildsProvider.select((min) => min.value?.showNotificationsOff ?? false)),
);

/// When the web app running was built ([MinimumBuilds.web]): from
/// `--dart-define=APP_BUILT=…` (scripts/deploy.sh). Null off the web and in
/// web builds made otherwise (`flutter run`), which nothing holds back.
final webBuildProvider = Provider<int?>((ref) => kIsWeb && appBuilt > 0 ? appBuilt : null);

/// `yyyyMMddHHmm` (UTC+8) of the last commit that changed app/, as
/// [MinimumBuilds.web] compares; 0 when the build was not given one.
const appBuilt = int.fromEnvironment('APP_BUILT');

/// This app is older than the lowest build the backend allows (its store's,
/// or the web's), and must be updated before anything else.
final updateRequiredProvider = Provider<bool>((ref) {
  final web = ref.watch(webBuildProvider);
  if (web != null) {
    final min = ref.watch(minimumBuildsProvider).value;
    return min != null && web < min.web;
  }
  final build = ref.watch(appBuildProvider);
  // Not read at all without a build to compare: each listen is a read.
  if (build == null) return false;
  final min = ref.watch(minimumBuildsProvider).value;
  if (min == null) return false;
  return build.number < build.store.lowestIn(min);
});
