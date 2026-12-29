import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/app_column.dart';
import 'core/design/theme.dart';
import 'core/fonts.dart';
import 'core/builtin_localizations.dart';
import 'core/languages.dart';
import 'core/reduce_motion.dart';
import 'deep_link.dart';
import 'deferred_pages.dart';
import 'domain/models.dart';
import 'features/common/update_required.dart';
import 'features/common/usage_consent.dart';
import 'features/home/home_widget.dart';
import 'l10n/app_localizations.dart';
import 'router.dart';
import 'state/fonts.dart';
import 'state/app_update.dart';
import 'state/calendar.dart';
import 'state/consent.dart';
import 'state/notifications.dart';
import 'state/providers.dart';
import 'state/push.dart';
import 'state/saved_read.dart';
import 'state/session.dart';
import 'state/original_file.dart';
import 'state/shared_import.dart';
import 'state/web_page.dart';
import 'state/whats_new.dart';

/// Lets app-wide events (a notification arriving) show a toast without a
/// screen's context.
final _messenger = GlobalKey<ScaffoldMessengerState>();

class MarthaApp extends ConsumerStatefulWidget {
  const MarthaApp({super.key});

  @override
  ConsumerState<MarthaApp> createState() => _MarthaAppState();
}

class _MarthaAppState extends ConsumerState<MarthaApp> with WidgetsBindingObserver {
  GoRouter? _router;
  bool _splashHidden = false;
  Future<void>? _fontsSettled;
  int _drawAttempt = 0;

  void _routeChanged() => unawaited(_hideSplashOnceDrawn());

  // Fonts and the current destination's code load together. A download
  // error is a usable page too: dismiss the splash so retry can be reached.
  Future<void> _hideSplashOnceDrawn() async {
    if (_splashHidden) return;
    final attempt = ++_drawAttempt;
    if (ref.read(appStageProvider) == AppStage.loading) return;
    await (_fontsSettled ??= ref.read(fontsReadyProvider).timeout(fontsWaitLimit, onTimeout: () {}));
    if (!mounted || attempt != _drawAttempt) return;
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || attempt != _drawAttempt) return;
    final router = _router!;
    final location = router.routerDelegate.currentConfiguration.uri;
    if (location.path == '/loading') return;
    final library = PageLibrary.forLocation(location);
    if (library != null) {
      try {
        await ref.read(pageLibraryProvider(library).future);
      } catch (_) {
        // DeferredPage shows the download error with a retry button.
      }
    }
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted ||
        attempt != _drawAttempt ||
        ref.read(appStageProvider) == AppStage.loading ||
        router.routerDelegate.currentConfiguration.uri != location) {
      return;
    }
    _splashHidden = true;
    ref.read(hideSplashProvider)();
    ref.read(onFirstPageDrawnProvider)();
  }

  // Added before the router's own observer, which is built below: the first
  // to take a URL is the last to hear of it.
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Left there if the app was killed with one open.
    unawaited(ref.read(originalFilesProvider).clear());
    // 新功能 not mine to use now gets no dot later (#317). Here, not on the
    // notification page: it may be opened only once I hold the 身分.
    ref.listenManual(whatsNewUsableProvider, (_, answer) {
      final usable = settledUsable(answer);
      // After the build this may be part of: it writes to providers.
      if (usable != null) {
        scheduleMicrotask(() {
          if (mounted) passOverWhatsNew(ref, usable);
        });
      }
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _router?.routerDelegate.removeListener(_routeChanged);
    super.dispose();
  }

  /// The iPhone's share extension, opening the app: not a page to go to,
  /// whatever follows its scheme. What it kept is looked for, as when coming
  /// to the front (which an app already there, side by side, does not), and
  /// brought up if there is any.
  @override
  Future<bool> didPushRouteInformation(RouteInformation routeInformation) async {
    if (routeInformation.uri.scheme != shareExtensionScheme) return false;
    unawaited(ref.read(sharedImportProvider.notifier).check());
    return true;
  }

  /// [version], found by a quiet check, offered at the foot (once). With no
  /// messenger yet (the app still starting), after the frame instead: the
  /// value stays the same, so nothing would ask again.
  void _offerUpdate(String? version) {
    if (version == null) return;
    final messenger = _messenger.currentState;
    if (messenger == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _offerUpdate(ref.read(updatePromptProvider));
      });
      return;
    }
    // Not during this rebuild: marking it changes what this listens to.
    scheduleMicrotask(() => ref.read(appUpdateProvider.notifier).prompted(version));
    final l10n = L10n.of(messenger.context);
    messenger.showSnackBar(
      SnackBar(
        content: Text(l10n.appUpdateReady),
        duration: const Duration(seconds: 8),
        persist: false,
        action: SnackBarAction(
          label: l10n.appUpdateApply,
          onPressed: () async {
            try {
              await ref.read(appUpdateProvider.notifier).refresh();
            } catch (error) {
              if (!messenger.mounted) return;
              final editing = error is UpdateRejected && error.reason == UpdateRejection.editing;
              messenger.showSnackBar(
                SnackBar(content: Text(editing ? l10n.appUpdateFinishEditing : l10n.appUpdateFailed)),
              );
            }
          },
        ),
      ),
    );
  }

  /// Images shared from another app come up on their page: over the page
  /// open, or once the app is past loading and signing in. A closed church
  /// takes none; one that has not come in (no connection yet) shows as closed
  /// too, and they wait for it.
  void _openShared(GoRouter router) {
    if (ref.read(sharedImportProvider) == null) return;
    final stage = ref.read(appStageProvider);
    if (stage == AppStage.churchClosed) {
      if (ref.read(churchKnownClosedProvider)) unawaited(ref.read(sharedImportProvider.notifier).leave());
      return;
    }
    final open = router.routerDelegate.currentConfiguration;
    if (screenName(open) == '/import') return;
    final inside = stage == AppStage.ready || stage == AppStage.noChurch;
    if (inside && !isStandInPage(open.uri)) {
      unawaited(router.push('/import'));
    } else {
      router.go('/import');
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(sessionEffectsProvider);
    ref.watch(calendarCacheLifecycleProvider);
    ref.watch(savedReadsProvider);
    final router = ref.watch(routerProvider);
    if (_router != router) {
      _router?.routerDelegate.removeListener(_routeChanged);
      _router = router;
      router.routerDelegate.addListener(_routeChanged);
    }
    ref.listen(appStageProvider, (_, stage) {
      _routeChanged();
      // Any set aside until now, unless signing in brings them up itself:
      // after the router has gone where this stage sends it.
      final inside = stage == AppStage.ready || stage == AppStage.noChurch;
      if (inside && ref.read(sharedImportProvider.notifier).stillWanted()) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _openShared(router);
        });
      }
    });
    ref.listen(churchKnownClosedProvider, (_, closed) {
      if (closed && ref.read(sharedImportProvider) != null) {
        unawaited(ref.read(sharedImportProvider.notifier).leave());
      }
    });
    ref.listen(sharedImportProvider, (_, _) => _openShared(router));
    _routeChanged();
    // A new web version, found by a quiet check: offered once, at the foot,
    // never while something is being edited; it applies only when tapped.
    ref.listen(updatePromptProvider, (_, version) => _offerUpdate(version));
    // A tapped notification opens the page it is about.
    ref.listen(pushLinksProvider, (_, opened) {
      final tap = opened.value;
      if (tap == null) return;
      countNotificationTap(ref.read(telemetryProvider), NotificationKind.values.asNameMap()[tap.kind], from: 'push');
      final l = appLocation(tap.link);
      if (l != null) router.go(l);
    });
    // In front, the system shows nothing: say it here, with a way to open it.
    ref.listen(pushNoticesProvider, (_, notice) {
      final n = notice.value;
      final messenger = _messenger.currentState;
      if (n == null || messenger == null) return;
      final link = appLocation(n.link);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(n.title.isEmpty ? n.body : L10n.of(messenger.context).labelValue(n.title, n.body)),
            duration: const Duration(seconds: 8),
            persist: false,
            action: link == null
                ? null
                : SnackBarAction(
                    label: L10n.of(messenger.context).pushView,
                    onPressed: () {
                      // The same push, tapped in the app: the system showed none.
                      countNotificationTap(
                        ref.read(telemetryProvider),
                        NotificationKind.values.asNameMap()[n.kind],
                        from: 'push',
                      );
                      router.go(link);
                    },
                  ),
          ),
        );
    });
    final locale = ref.watch(profileProvider.select((p) => p.value?.locale));
    return MaterialApp.router(
      onGenerateTitle: (context) => L10n.of(context).appName,
      debugShowCheckedModeBanner: false,
      // --dart-define=PERF_HUD=true shows frame timings (raster and UI threads).
      showPerformanceOverlay: const bool.fromEnvironment('PERF_HUD'),
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: ThemeMode.system,
      // The one chosen, else the device's (AppLanguage.resolve).
      locale: AppLanguage.fromTag(locale)?.locale,
      supportedLocales: [for (final l in AppLanguage.values) l.locale],
      localizationsDelegates: const [
        L10n.delegate,
        ...builtinLocalizationsDelegates,
      ],
      localeListResolutionCallback: (device, _) => AppLanguage.resolve(device ?? const []).locale,
      routerConfig: router,
      scaffoldMessengerKey: _messenger,
      // Over the Navigator: pages, sheets and dialogs are all below it.
      builder: (context, child) => StillForReducedMotion(
        child: _LanguageShown(
          child: _SeenToday(
            child: HomeWidgetUpdater(
              child: _RoomForConsent(
                child: AppColumn(
                  child: UpdateRequiredGate(
                    child: UsageConsentAsk(router: router, child: child!),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Writes on users/{uid} the day the app is open (`seenOn`, UTC+8, as the
/// platform's daily stats count days), once a day: the stats page's count
/// of who opened it in a week, which nothing else written tells.
class _SeenToday extends ConsumerStatefulWidget {
  const _SeenToday({required this.child});

  final Widget child;

  @override
  ConsumerState<_SeenToday> createState() => _SeenTodayState();
}

class _SeenTodayState extends ConsumerState<_SeenToday> with WidgetsBindingObserver {
  (String, String)? _sent;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Back to the app on another day: build again, to write that day.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider).value;
    final now = ref.read(clockProvider)().toUtc().add(const Duration(hours: 8));
    final day =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    if (profile != null && profile.seenOn != day && _sent != (profile.uid, day)) {
      _sent = (profile.uid, day);
      final profiles = ref.read(backendProvider).profiles;
      // Best effort: on failure (offline), the next build tries again.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => unawaited(profiles.markSeen(profile.uid, day).catchError((_) => _sent = null)),
      );
    }
    return widget.child;
  }
}

/// Keeps users/{uid}.appLocale on the language shown, chosen or the
/// device's, for the server's pushes; written only when it changes. Kept on
/// this device too ([shownLanguagePref]).
class _LanguageShown extends ConsumerStatefulWidget {
  const _LanguageShown({required this.child});

  final Widget child;

  @override
  ConsumerState<_LanguageShown> createState() => _LanguageShownState();
}

class _LanguageShownState extends ConsumerState<_LanguageShown> {
  (String, String)? _sent;

  @override
  Widget build(BuildContext context) {
    final tag = AppLanguage.shownIn(context).tag;
    final prefs = ref.read(prefsProvider);
    if (prefs.getString(shownLanguagePref) != tag) unawaited(prefs.setString(shownLanguagePref, tag));
    ref.watch(cookieConsentProvider)?.speak(tag);
    final profile = ref.watch(profileProvider).value;
    if (profile != null && profile.appLocale != tag && _sent != (profile.uid, tag)) {
      _sent = (profile.uid, tag);
      final profiles = ref.read(backendProvider).profiles;
      // Best effort: on failure (offline), the next change of profile or
      // language tries again.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => unawaited(profiles.setAppLocale(profile.uid, tag).catchError((_) => _sent = null)),
      );
    }
    return widget.child;
  }
}

/// While the cookie box first asks, pages keep clear of it at the bottom, so
/// what it covers can be scrolled to.
class _RoomForConsent extends ConsumerWidget {
  const _RoomForConsent({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final height = ref.watch(consentBoxProvider);
    final mq = MediaQuery.of(context);
    return MediaQuery(
      data: mq.copyWith(padding: mq.padding.copyWith(bottom: mq.padding.bottom + height)),
      child: child,
    );
  }
}
