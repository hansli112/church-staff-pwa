import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/consent_types.dart';
import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../state/app_build.dart';
import '../../state/app_consent.dart';
import '../../state/providers.dart';
import 'site_pages.dart';

/// Asks a store app's user in Europe, once a launch, whether how the app is
/// used may be counted ([AppConsent]): over the first page, whichever it is.
/// Not over something being typed, another sheet or a page opened from the
/// first; then the next page change, or coming back to the app, brings it.
class UsageConsentAsk extends ConsumerStatefulWidget {
  const UsageConsentAsk({super.key, required this.router, required this.child});

  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<UsageConsentAsk> createState() => _UsageConsentAskState();
}

class _UsageConsentAskState extends ConsumerState<UsageConsentAsk> with WidgetsBindingObserver {
  late final AppConsent? _consent = ref.read(appConsentProvider);
  bool _asked = false;

  @override
  void initState() {
    super.initState();
    if (_consent == null) return;
    WidgetsBinding.instance.addObserver(this);
    _consent.addListener(_soon);
    widget.router.routerDelegate.addListener(_soon);
    _soon();
  }

  @override
  void didUpdateWidget(UsageConsentAsk old) {
    super.didUpdateWidget(old);
    if (_consent == null || old.router == widget.router) return;
    old.router.routerDelegate.removeListener(_soon);
    widget.router.routerDelegate.addListener(_soon);
  }

  @override
  void dispose() {
    if (_consent != null) {
      WidgetsBinding.instance.removeObserver(this);
      _consent.removeListener(_soon);
      widget.router.routerDelegate.removeListener(_soon);
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    _consent?.resumed();
    _soon();
  }

  /// Once the page that comes up is there.
  void _soon() {
    if (_asked || _consent?.state != ConsentState.ask) return;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _ask())
      ..ensureVisualUpdate();
  }

  void _ask() {
    if (!mounted || _asked || _consent?.state != ConsentState.ask) return;
    if (ref.read(appStageProvider) == AppStage.loading || ref.read(updateRequiredProvider)) return;
    final delegate = widget.router.routerDelegate;
    final path = delegate.currentConfiguration.uri.path;
    final navigator = delegate.navigatorKey.currentState;
    if (path == '/loading' || path == '/import' || path.startsWith('/rosters/import/')) return;
    // The delegate's own looks inside the tabs too: their pages and menus.
    if (navigator == null || delegate.canPop()) return;
    final typing = FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<EditableText>() != null;
    if (typing) return;
    _asked = true;
    unawaited(showAppSheet<void>(navigator.context, builder: (_) => _UsageConsentSheet(_consent!)));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// 要分享使用狀況嗎？ Closed without choosing is not a yes: the next launch
/// asks again.
class _UsageConsentSheet extends ConsumerWidget {
  const _UsageConsentSheet(this.consent);

  final AppConsent consent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    // Alike, so neither is the one to press.
    Widget choice(String label, bool agreed) => FilledButton(
      style: FilledButton.styleFrom(backgroundColor: c.accentSoft, foregroundColor: c.accent),
      onPressed: () {
        Navigator.pop(context);
        consent.choose(agreed);
      },
      child: Text(label, textAlign: TextAlign.center),
    );
    final no = choice(l10n.shareUsageDecline, false), yes = choice(l10n.shareUsageAgree, true);
    // Side by side, large text would break a word.
    final stacked = MediaQuery.textScalerOf(context).scale(17) > 17 * 1.4;
    // In large text, even lines can cost a long word its end
    // (「Nutzungsd／aten teilen?」): only Chinese and Japanese get them.
    final even = !stacked || const {'zh', 'ja'}.contains(Localizations.localeOf(context).languageCode);
    Widget centered(String text, TextStyle style) =>
        even ? BalancedText(text, style: style) : Text(text, style: style, textAlign: TextAlign.center);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    Semantics(
                      header: true,
                      child: centered(l10n.shareUsageTitle, AppText.title2),
                    ),
                    const SizedBox(height: Space.s),
                    centered(l10n.shareUsageBody, AppText.subheadline.copyWith(color: c.secondaryLabel)),
                    // Smaller rather than split: 「Datenschutzerklärung」 in
                    // large text is wider than the sheet.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SecondaryButton(
                        label: l10n.privacyPolicy,
                        onPressed: () => openSitePage(context, ref, '/privacy'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: Space.s),
            if (stacked) ...[
              no,
              const SizedBox(height: Space.s),
              yes,
            ] else
              Row(
                children: [
                  Expanded(child: no),
                  const SizedBox(width: Space.s),
                  Expanded(child: yes),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// 分享使用狀況 in 關於: where the question is asked, and wherever it was
/// answered.
class UsageConsentRow extends StatelessWidget {
  const UsageConsentRow(this.consent, {super.key});

  final AppConsent consent;

  @override
  Widget build(BuildContext context) => SwitchRow(
    title: L10n.of(context).shareUsage,
    value: consent.state == ConsentState.allowed,
    onChanged: consent.choose,
  );
}
