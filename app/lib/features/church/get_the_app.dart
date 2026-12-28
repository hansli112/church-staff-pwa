import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../deep_link.dart';
import '../../env.dart';
import '../../l10n/app_localizations.dart';
import '../../state/consent.dart';
import '../../state/app_build.dart';
import '../../state/device_flag.dart';
import '../../state/providers.dart';
import '../../state/session.dart';
import '../auth/open_outside.dart';
import 'add_to_home.dart';
import 'church_logo.dart';
import 'links.dart';
import '../../core/links.dart';

/// 用網頁版 was chosen in this browser: its links go on here from now on.
final webChosenProvider = NotifierProvider<DeviceFlag, bool>(() => DeviceFlag('web_chosen'));

/// The store to offer the app from: on a phone's browser that has not
/// chosen the web version. Null in the app itself, on a computer, and on the
/// page added to the home screen.
final storeToOfferProvider = Provider<AppStore?>((ref) {
  if (ref.watch(webChosenProvider)) return null;
  return switch (ref.watch(addToHomeProvider)) {
    AddToHome.ios => AppStore.appStore,
    AddToHome.android => AppStore.googlePlay,
    null => null,
  };
});

/// Opens [store]'s page for the app, counted (GA4 `get_app`) with the
/// [page] it was opened from.
void openStore(WidgetRef ref, AppStore store, String page) {
  ref.read(telemetryProvider).logEvent('get_app', {'store': store.name, 'page': page});
  // Only with cookie consent on, which only the web app has.
  final web = ref.read(cookieConsentProvider) != null;
  openLink(web ? store.fromWeb(page) : store.page, mode: LaunchMode.externalApplication);
}

/// A church's link opened in a phone's browser (an invite link, a church
/// URL) offers the app first: the web version is hard to use on a phone.
/// The link opens the app once it is installed. [link] is the page opened,
/// a path; any other page goes straight to [child].
///
/// [signingIn]: shown before signing in (`/get-app`), where 用網頁版 goes on
/// to sign in. In an app's built-in browser, which Google's sign-in turns
/// away, it shows the way out to the phone's browser instead, and email.
class GetTheAppFirst extends ConsumerWidget {
  const GetTheAppFirst({super.key, required this.link, required this.child, this.signingIn = false});

  final String? link;
  final Widget child;
  final bool signingIn;

  /// 用網頁版 on this phone from now on, counted (GA4 `use_web`); before
  /// signing in, on to sign in, with email when [email].
  void _useWeb(BuildContext context, WidgetRef ref, String location, {bool email = false}) {
    ref.read(telemetryProvider).logEvent('use_web', {'via': email ? 'email' : 'button'});
    ref.read(webChosenProvider.notifier).mark();
    if (signingIn) {
      context.go(Uri(path: '/login', queryParameters: {'from': location, if (email) 'email': '1'}).toString());
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(storeToOfferProvider);
    final location = appLocation(link);
    if (store == null || location == null) return child;
    final code = inviteCodeIn(location);
    final churchId = churchUrlId(Uri.parse(location));
    final String? name;
    if (code != null) {
      final invited = ref.watch(invitedChurchProvider(code));
      // An invite that does not work says so where it is opened.
      if (invited.hasError) return child;
      name = invited.value;
    } else if (churchId != null) {
      final preview = ref.watch(churchPreviewProvider(churchId));
      if (preview.hasError) return child;
      name = preview.value?.name;
    } else {
      return child;
    }
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    // The way out of a built-in browser takes room: a smaller icon.
    final outside = signingIn && ref.watch(inAppBrowserProvider);
    final icon = outside ? 72.0 : 88.0;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(Space.l),
              children: [
                Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(outside ? 16 : 20),
                    child: Image.asset('assets/icons/app.png', width: icon, height: icon, excludeFromSemantics: true),
                  ),
                ),
                SizedBox(height: outside ? Space.m : Space.l),
                // Room for the name while it loads, so the buttons stay put.
                Opacity(
                  opacity: name == null ? 0 : 1,
                  child: BalancedText(
                    name == null ? ' ' : (code != null ? l10n.getAppInvited(name) : name),
                    style: AppText.title2,
                  ),
                ),
                const SizedBox(height: Space.xl),
                PrimaryButton(
                  label: l10n.getAppFrom(store.label),
                  onPressed: () => openStore(ref, store, 'get_app'),
                ),
                const SizedBox(height: Space.s),
                BalancedText(
                  code != null ? l10n.getAppThenInvite : l10n.getAppThenChurch,
                  style: AppText.footnote.copyWith(color: c.secondaryLabel),
                ),
                if (outside) ...[
                  const SizedBox(height: Space.xl),
                  OpenOutside(url: '${Env.current.webOrigin}$location'),
                  const SizedBox(height: Space.s),
                  SecondaryButton(
                    label: l10n.signInWithEmailHere,
                    expand: true,
                    onPressed: () => _useWeb(context, ref, location, email: true),
                  ),
                ] else ...[
                  const SizedBox(height: Space.xl),
                  Center(
                    child: TextButton(
                      onPressed: () => _useWeb(context, ref, location),
                      child: Text(l10n.useWebVersion),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
