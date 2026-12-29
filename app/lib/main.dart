import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/consent.dart';
import 'domain/analytics_gate.dart';
import 'core/design/phrases.dart';
import 'core/design/tokens.dart';
import 'data/backend.dart';
import 'data/firebase/firebase_backend.dart';
import 'data/memory/demo_data.dart';
import 'data/memory/demo_scene_env.dart';
import 'data/memory/demo_scenes.dart';
import 'data/memory/memory_backend.dart';
import 'env.dart';
import 'core/fonts.dart';
import 'core/languages.dart';
import 'core/launch_screen.dart';
import 'core/orientation.dart';
import 'core/region.dart';
import 'core/telemetry.dart';
import 'data/firebase/permission_denied_report.dart';
import 'core/web_page.dart';
import 'data/firebase/push_firebase.dart';
import 'state/app_build.dart';
import 'state/app_consent.dart';
import 'state/consent.dart';
import 'state/fonts.dart';
import 'state/providers.dart';
import 'state/purchase_revenue.dart';
import 'state/push.dart';
import 'state/session.dart';
import 'state/start_link.dart';
import 'state/support.dart';

Future<void> main() async {
  // Real paths (/c/ID), not #/: church URLs and invite links must work as
  // plain URLs.
  usePathUrlStrategy();
  // Pages opened with push (a roster day, a settings page) show their own
  // URL, so a reload or a shared address lands on that page, not its tab.
  GoRouter.optionURLReflectsImperativeAPIs = true;
  WidgetsFlutterBinding.ensureInitialized();
  // Keep this before the first await: any later, links are lost, and no test
  // would catch it.
  final startLink = StartLink()..listen();
  lockPortraitOnPhones();
  // And this: what follows may take longer than iOS waits with a link.
  showLaunchScreenWhileStarting();
  // Start the entry page's fonts alongside Firebase, in the language last
  // shown here and the browser's (the profile may have another since, or
  // nobody be signed in); common names wait until a usable page is drawn.
  final firstPageDrawn = Completer<void>();
  final prefsRead = SharedPreferences.getInstance();
  final fontsReady = kIsWeb
      ? prefsRead.then(
          (prefs) => warmUpFonts(
            bundle: rootBundle,
            systemFonts: PaintingBinding.instance.systemFonts,
            languages: {
              ?AppLanguage.fromTag(prefs.getString(shownLanguagePref)),
              AppLanguage.resolve(PlatformDispatcher.instance.locales),
            },
            browserLanguage: PlatformDispatcher.instance.locale.toLanguageTag(),
            initialLocation: Uri.base,
            afterFirstFrame: firstPageDrawn.future,
          ),
        )
      : null;
  // Not waited for: BalancedText breaks by phrase once they arrive. On an
  // iPhone (the JS build) the part held up the first frame.
  unawaited(PhraseModel.load());
  final env = Env.current;
  final (prefs, backend, build, _) = await (
    prefsRead,
    env.usesFirebase
        ? _firebase(env)
        : Future<Backend>.value(
            // The short videos' churches (#207), one per moment shown.
            (const bool.fromEnvironment('DEMO_SCENES')
                    ? demoScene(Uri.base.queryParameters['scene'] ?? demoSceneFromEnvironment())
                    : null) ??
                demoBackend(
                  newUser: const bool.fromEnvironment('DEMO_NEW_USER'),
                  showcase: const bool.fromEnvironment('DEMO_SHOWCASE'),
                  language: AppLanguage.resolve(PlatformDispatcher.instance.locales),
                  clock: demoClock(const String.fromEnvironment('DEMO_TODAY')),
                ),
          ),
    env == Env.demo ? Future<AppBuild?>.value() : AppBuild.read(),
    loadAppFont(),
  ).wait;

  // The website's videos (tools/e2e/record.mjs): the showcase church's
  // names too, so none shows as boxes before its font arrives.
  if (const bool.fromEnvironment('DEMO_SHOWCASE') && kIsWeb) {
    unawaited(firstPageDrawn.future.then((_) => askForFonts(churchText(backend as MemoryBackend).join())));
  }

  // End-to-end tests drive the web build through the accessibility tree.
  if (const bool.fromEnvironment('E2E')) SemanticsBinding.instance.ensureSemantics();

  // Real projects report crashes and analytics. Against the emulators only
  // the web error log runs (to the logClientError emulator); FCM, Crashlytics
  // and GA4 have no emulator.
  final real = env == Env.dev || env == Env.prod;
  // The web build with ANALYTICS_CONSENT=on counts only as the page's
  // cookie consent script allows (#306).
  CookieConsent? consent;
  GatedAnalytics? gate;
  if (real && kIsWeb && const String.fromEnvironment('ANALYTICS_CONSENT') == 'on') {
    consent = pageConsent(measurementId: Firebase.app().options.measurementId);
    final firstOpen = WebFirstOpen(prefs);
    late final GatedAnalytics gated;
    gated = GatedAnalytics(
      // The cookie kept 180 days from each visit, as the website's.
      () => FirebaseSdkAnalytics(
        FirebaseAnalytics.instanceFor(
          app: Firebase.app(),
          webOptions: const {
            'config': {'cookie_expires': 15552000},
          },
        ),
      ),
      onAllowed: () => firstOpen.count(gated),
    );
    followConsent(consent, gated);
    gate = gated;
  }
  // The store apps, where the project has a region site: in Europe only once
  // agreed to (#311).
  AppConsent? appConsent;
  if (env.regionSite case final site? when real && !kIsWeb) {
    final gated = GatedAnalytics(
      () => FirebaseSdkAnalytics(FirebaseAnalytics.instance, inOrder: true),
      running: true,
    );
    appConsent = AppConsent(prefs: prefs, region: () => readRegion(site));
    followAppConsent(appConsent, gated);
    gate = gated;
  } else if (real && !kIsWeb) {
    unawaited(countAgain(prefs, () => FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(true)));
  }
  final Telemetry telemetry = real || (env == Env.emulator && kIsWeb)
      ? FirebaseTelemetry(
          cloud: backend.cloud,
          analytics: real && gate == null,
          gated: gate,
          version: kIsWeb ? webErrorVersion(bootRelease() ?? 'development') : null,
        )
      : const NoTelemetry();
  telemetry.setPatch(build?.patch);
  PermissionDeniedReporter.hook = (error, stack) => telemetry.recordError(error, stack, during: 'permission-denied');
  final PushService push = real ? FirebasePushService(prefs: prefs, onError: telemetry.recordError) : const NoPush();
  // Tips and the subscription exist only in the store apps; the web build
  // never shows them.
  final native = !kIsWeb && env != Env.demo;
  final SupportStore store = native
      ? StoreKitPlayStore(
          revenue: PurchaseRevenue(
            prefs: prefs,
            isIOS: defaultTargetPlatform == TargetPlatform.iOS,
            telemetry: telemetry,
          ),
        )
      : const NoStore();
  final AppIconSwitcher icons = native ? ChannelIconSwitcher() : const NoIconSwitcher();
  FlutterError.onError = flutterErrorReporter(telemetry);
  PlatformDispatcher.instance.onError = (error, stack) {
    telemetry.recordError(error, stack, fatal: true);
    return true;
  };

  runApp(
    fadingFromLaunchScreen(
      ProviderScope(
        overrides: [
          startLinkProvider.overrideWithValue(startLink),
          backendProvider.overrideWithValue(backend),
          prefsProvider.overrideWithValue(prefs),
          telemetryProvider.overrideWithValue(telemetry),
          cookieConsentProvider.overrideWithValue(consent),
          appConsentProvider.overrideWithValue(appConsent),
          pushServiceProvider.overrideWithValue(push),
          supportStoreProvider.overrideWithValue(store),
          appIconSwitcherProvider.overrideWithValue(icons),
          appBuildProvider.overrideWithValue(build),
          if (env == Env.demo && const bool.fromEnvironment('DEMO_NO_REFRESH'))
            hideRefreshProvider.overrideWithValue(true),
          if (fontsReady != null) ...[
            fontsReadyProvider.overrideWithValue(fontsReady),
            onFirstPageDrawnProvider.overrideWithValue(() {
              if (!firstPageDrawn.isCompleted) firstPageDrawn.complete();
            }),
          ],
        ],
        // Streams retry by reconnecting themselves; a provider retry would
        // only repeat a permission error.
        retry: (_, _) => null,
        child: const MarthaApp(),
      ),
    ),
  );
}

Future<Backend> _firebase(Env env) async {
  await Firebase.initializeApp(options: firebaseOptionsFor(env));
  if (env == Env.emulator) {
    // Auth first. Known limit: a release web build restores the saved
    // session during initializeApp, before this runs, so against the
    // emulators a page reload signs out (debug builds and real projects
    // are fine).
    await FirebaseAuth.instance.useAuthEmulator(emulatorHost, EmulatorPorts.auth);
  }
  final firestore = FirebaseFirestore.instance;
  // Offline cache: screens show the last data at once and update in the
  // background (docs/design.md, 效能).
  firestore.settings = const Settings(persistenceEnabled: true, cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED);
  final functions = FirebaseFunctions.instanceFor(region: functionsRegion);
  if (env == Env.emulator) {
    firestore.useFirestoreEmulator(emulatorHost, EmulatorPorts.firestore);
    functions.useFunctionsEmulator(emulatorHost, EmulatorPorts.functions);
    await FirebaseStorage.instance.useStorageEmulator(emulatorHost, EmulatorPorts.storage);
  }
  // Queries answered from that cache (every screen's first look, and all of
  // them offline) scan each document of the collection without an index;
  // with this the SDK builds the indexes it finds worth it, on this phone.
  // After the emulator settings: this starts Firestore.
  //
  // Not on Windows: cloud_firestore throws this synchronously when
  // defaultTargetPlatform is windows (6.10.0's firestore.dart), and on web
  // that platform comes from the browser's UA, so every Windows browser threw
  // before runApp and sat on the splash (#119). Nothing this line does is
  // worth the app not starting, so it is also wrapped.
  if (defaultTargetPlatform != TargetPlatform.windows) {
    try {
      unawaited(firestore.persistentCacheIndexManager()?.enableIndexAutoCreation().catchError((Object _) {}));
    } on UnimplementedError {
      // No index manager on this platform after all.
    }
  }
  return FirebaseBackend(functions: functions, authEmulator: env == Env.emulator);
}
