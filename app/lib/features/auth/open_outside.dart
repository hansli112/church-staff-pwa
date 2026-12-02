import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/design/tokens.dart';
import '../../core/links.dart';
import '../../core/where_it_opens.dart';
import '../../l10n/app_localizations.dart';
import '../../state/session.dart';
import '../../state/web_page.dart';
import '../church/links.dart';
import 'in_app_browser.dart';

/// This page is in an app's built-in browser ([isInAppBrowser]), where
/// Google's sign-in is turned away.
final inAppBrowserProvider = Provider<bool>(
  (ref) => isInAppBrowser(ref.watch(userAgentProvider), standalone: ref.watch(standaloneProvider)),
);

/// Counts (GA4 `in_app_browser`) that this page came up in a built-in
/// browser: once a page load, the first time the way out is shown.
final _inAppBrowserCounted = Provider<bool>((ref) {
  final ua = ref.read(userAgentProvider);
  ref.read(telemetryProvider).logEvent('in_app_browser', {
    'app': inAppBrowser(ua) ?? 'other',
    'os': isAndroidUserAgent(ua) ? 'android' : 'ios',
  });
  return true;
});

/// The way out of a built-in browser to the phone's own, to go on in the
/// web version there with [url]: on an iPhone, the app's ⋯ menu; on
/// Android, an intent straight to Chrome. Copying the link works in both.
class OpenOutside extends ConsumerStatefulWidget {
  const OpenOutside({super.key, required this.url});

  final String url;

  @override
  ConsumerState<OpenOutside> createState() => _OpenOutsideState();
}

class _OpenOutsideState extends ConsumerState<OpenOutside> {
  @override
  void initState() {
    super.initState();
    ref.read(_inAppBrowserCounted);
  }

  void _count(String method) => ref.read(telemetryProvider).logEvent('open_outside', {'method': method});

  void _copy() {
    _count('copy');
    final l10n = L10n.of(context);
    copyText(context, widget.url, copied: l10n.pageUrlCopied);
  }

  void _chrome() {
    _count('chrome');
    // Where the button was pressed: a new window from a built-in browser
    // would not reach Chrome.
    openLink(openInChrome(Uri.parse(widget.url)), webOnlyWindowName: '_self');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final android = isAndroidUserAgent(ref.watch(userAgentProvider));
    final copy = _PillButton(label: l10n.copyPageUrl, onPressed: _copy);
    return Container(
      padding: const EdgeInsets.all(Space.m),
      decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(Radii.m)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            android ? l10n.openInChromeTitle : l10n.openInSafariTitle,
            style: AppText.subheadline.copyWith(fontWeight: FontWeight.w600),
          ),
          if (android) ...[
            const SizedBox(height: Space.s),
            Wrap(
              spacing: Space.s,
              runSpacing: Space.s,
              alignment: WrapAlignment.spaceBetween,
              children: [
                _PillButton(label: l10n.openInChrome, icon: Symbols.open_in_new_rounded, onPressed: _chrome),
                copy,
              ],
            ),
          ] else ...[
            const SizedBox(height: Space.s),
            _Step(icon: Symbols.more_horiz_rounded, text: l10n.openOutsideMenu),
            const SizedBox(height: Space.s),
            _Step(icon: Symbols.open_in_new_rounded, text: l10n.openOutsideChoose),
            const SizedBox(height: Space.s),
            Wrap(
              spacing: Space.s,
              runSpacing: Space.xs,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(l10n.openOutsideNotFound, style: AppText.footnote.copyWith(color: c.secondaryLabel)),
                copy,
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, size: 22, color: c.label),
        ),
        const SizedBox(width: Space.s),
        Expanded(child: Text(text, style: AppText.subheadline)),
      ],
    );
  }
}

/// A small white button on the tinted box.
class _PillButton extends StatelessWidget {
  const _PillButton({required this.label, required this.onPressed, this.icon});

  final String label;
  final IconData? icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final style = TextButton.styleFrom(
      backgroundColor: c.surface,
      foregroundColor: c.accent,
      minimumSize: const Size(48, 40),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      textStyle: AppText.subheadline.copyWith(fontWeight: FontWeight.w600),
      shape: const StadiumBorder(),
    );
    final i = icon;
    return i == null
        ? TextButton(onPressed: onPressed, style: style, child: Text(label))
        : TextButton.icon(onPressed: onPressed, style: style, icon: Icon(i, size: 20), label: Text(label));
  }
}
