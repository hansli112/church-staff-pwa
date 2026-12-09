import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/design/components.dart';
import '../../core/languages.dart';
import '../../core/design/tokens.dart';
import '../../core/links.dart';
import '../../data/backend.dart';
import '../../l10n/app_localizations.dart';
import '../../state/app_build.dart';
import '../../state/session.dart';
import '../../state/support.dart';
import '../common/labels.dart';
import '../common/site_pages.dart';

final _productsProvider = FutureProvider.autoDispose<List<SupportItem>>(
  (ref) => ref.watch(supportStoreProvider).products(),
);

/// 支持馬大別忙 (iOS and Android only). Tips and two monthly plans that
/// change nothing about the app; subscribers may pick an app icon.
/// Whatever gives the same carries one name, so only the amounts show, in
/// the app's own words rather than the store's names.
class SupportScreen extends ConsumerStatefulWidget {
  const SupportScreen({super.key});

  @override
  ConsumerState<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends ConsumerState<SupportScreen> {
  StreamSubscription<PurchaseResult>? _sub;

  /// What was just tapped to buy, until the store says how it went. Only
  /// that is new support, thanked on a sheet; a restore or a renewal gets
  /// the passing note.
  SupportItem? _buying;

  /// What was tapped, while the store's sheet is up: until any answer.
  /// No other amount starts meanwhile.
  String? _asking;

  @override
  void initState() {
    super.initState();
    _sub = ref.read(supportStoreProvider).results.listen((r) {
      if (!mounted) return;
      final l10n = L10n.of(context);
      final item = _buying;
      final bought = r.productId == item?.id && !r.restored;
      if (bought && r.outcome != PurchaseOutcome.pending) _buying = null;
      if (r.productId == _asking) setState(() => _asking = null);
      switch (r.outcome) {
        case PurchaseOutcome.thanks:
          if (bought) {
            ref.read(telemetryProvider).logEvent('support_paid', {
              'item_id': item!.id,
              'kind': item.subscription ? 'monthly' : 'tip',
              'value': item.amount,
              'currency': item.currency,
            });
            showAppSheet<void>(context, builder: (_) => const _Thanks());
          } else {
            showToast(context, l10n.supportThanks);
          }
        case PurchaseOutcome.pending:
          showToast(context, l10n.supportPending);
        case PurchaseOutcome.failed:
          showToast(context, l10n.supportFailed);
        case PurchaseOutcome.cancelled:
          break;
      }
    });
  }

  void _buy(SupportItem item) {
    if (_asking != null) return;
    _buying = item;
    setState(() => _asking = item.id);
    final telemetry = ref.read(telemetryProvider);
    // The store refused before showing anything: nothing was paid.
    unawaited(
      ref.read(supportStoreProvider).buy(item).catchError((Object e, StackTrace s) {
        telemetry.recordError(e, s);
        _buying = null;
        if (!mounted) return;
        setState(() => _asking = null);
        showToast(context, L10n.of(context).supportFailed);
      }),
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final store = ref.watch(supportStoreProvider);
    final products = ref.watch(_productsProvider);
    final supporter = ref.watch(supporterProvider);
    final plan = ref.watch(supporterPlanProvider);
    final icon = ref.watch(currentAppIconProvider).value;
    final funding = ref.watch(fundingProvider).value;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.support)),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.l, Space.s),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BalancedText(
                  l10n.supportVerse,
                  textAlign: TextAlign.start,
                  style: AppText.body.copyWith(color: c.label, height: 1.6),
                ),
                const SizedBox(height: Space.xs),
                Text(l10n.supportVerseSource, style: AppText.footnote.copyWith(color: c.secondaryLabel)),
                const SizedBox(height: Space.m),
                BalancedText(
                  l10n.supportInvite,
                  textAlign: TextAlign.start,
                  style: AppText.body.copyWith(color: c.label),
                ),
              ],
            ),
          ),
          if (funding != null && funding.target > 0) ...[
            _FundingSection(funding),
            if (funding.costs.isNotEmpty)
              ListSection(
                header: l10n.fundingWhereItGoes,
                footer: funding.costs.any((c) => c.yearly) ? l10n.fundingYearlySplit : null,
                children: [
                  for (final cost in funding.costs)
                    ListRow(
                      title: cost.nameIn(AppLanguage.shownIn(context)),
                      value: money(l10n, cost.perMonth),
                    ),
                ],
              ),
          ],
          products.when(
            loading: () => const SizedBox(
              height: 120,
              child: Center(child: CircularProgressIndicator.adaptive()),
            ),
            error: (_, _) =>
                ErrorRetry(message: l10n.supportUnavailable, onRetry: () => ref.invalidate(_productsProvider)),
            data: (items) {
              if (items.isEmpty) return EmptyState(message: l10n.supportComingSoon);
              final tips = items.where((i) => !i.subscription).toList();
              final monthly = items.where((i) => i.subscription).toList();
              return Column(
                children: [
                  if (tips.isNotEmpty)
                    ListSection(
                      header: l10n.supportTips,
                      children: [_Amounts(tips, label: (t) => t.price, asking: _asking, onPick: _buy)],
                    ),
                  // App Store 3.1.2: that it renews, how to cancel, and
                  // the terms and privacy policy, beside the subscription.
                  if (monthly.isNotEmpty)
                    ListSection(
                      header: l10n.supportMonthly,
                      footer: supporter
                          ? l10n.supportMonthlyTerms(store.name)
                          : l10n.supportMonthlyTermsAndIcons(store.name),
                      // In its small words, not two rows of their own: the
                      // About page has them too (2026-11-19).
                      footerLinks: [
                        (label: l10n.termsOfService, onPressed: () => openSitePage(context, ref, '/terms')),
                        (label: l10n.privacyPolicy, onPressed: () => openSitePage(context, ref, '/privacy')),
                      ],
                      children: [
                        // The other plan switches to it.
                        _Amounts(
                          monthly,
                          label: (m) => l10n.supportPerMonth(m.price),
                          paid: plan,
                          asking: _asking,
                          onPick: _buy,
                        ),
                        if (plan != null)
                          ListRow(
                            title: l10n.manageSubscription,
                            onTap: () => openLink(store.manageSubscription(plan), mode: LaunchMode.externalApplication),
                          ),
                      ],
                    ),
                ],
              );
            },
          ),
          // Only what a supporter can use: a choice nobody else may make
          // is not shown to them, only named under 每月支持.
          if (supporter)
            ListSection(
              children: [
                ListRow(
                  leading: _AppIconImage(icon, size: IconTile.size),
                  title: l10n.appIcon,
                  value: appIconName(l10n, icon),
                  onTap: () => context.push('/me/support/icon'),
                ),
              ],
            ),
          // A way to support without paying.
          if (AppStore.current case final appStore? when ref.watch(storePagesPublicProvider))
            ListSection(
              children: [
                ListRow(
                  title: l10n.supportRate,
                  value: appStore.label,
                  onTap: () => openLink(appStore.review, mode: LaunchMode.externalApplication),
                ),
              ],
            ),
          SecondaryButton(label: l10n.supportRestore, expand: true, onPressed: store.restore),
          const SizedBox(height: Space.xl),
        ],
      ),
    );
  }
}

/// The thanks for support just paid, and what it is for.
class _Thanks extends StatelessWidget {
  const _Thanks();

  static const _heartSize = 56.0;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final still = MediaQuery.disableAnimationsOf(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // The heart of 支持馬大別忙's row, growing in once.
            TweenAnimationBuilder<double>(
              tween: Tween(begin: still ? 1 : 0.6, end: 1),
              duration: still ? Duration.zero : const Duration(milliseconds: 400),
              curve: Curves.easeOutBack,
              builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
              child: const Icon(Symbols.favorite_rounded, fill: 1, size: _heartSize, color: TileColors.support),
            ),
            const SizedBox(height: Space.m),
            Text(
              l10n.supportThanks,
              textAlign: TextAlign.center,
              style: AppText.title2.copyWith(color: c.label),
            ),
            const SizedBox(height: Space.s),
            BalancedText(
              l10n.supportThanksBody,
              style: AppText.body.copyWith(color: c.secondaryLabel),
            ),
            const SizedBox(height: Space.l),
            SizedBox(
              width: double.infinity,
              child: PrimaryButton(label: l10n.done, onPressed: () => Navigator.pop(context)),
            ),
          ],
        ),
      ),
    );
  }
}

/// The amounts to give, side by side, one button each; stacked when large
/// text leaves them no room. [paid] (the plan paid for) is ticked and not
/// bought again.
class _Amounts extends StatelessWidget {
  const _Amounts(this.items, {required this.label, required this.onPick, this.paid, this.asking});

  final List<SupportItem> items;
  final String Function(SupportItem item) label;
  final void Function(SupportItem item) onPick;
  final String? paid;

  /// The one the store is asking about: a spinner, and every amount
  /// waits, looking as it did.
  final String? asking;

  static const _check = 18.0;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    // The button's text, in the app's font (its own style takes the place
    // of the theme's, family and all), and measured as it is drawn.
    final textStyle = AppText.headline.copyWith(fontFamily: appFontFamily);
    double widthOf(SupportItem item) {
      final text = TextPainter(
        text: TextSpan(text: label(item), style: textStyle),
        textScaler: scaler,
        textDirection: direction,
        maxLines: 1,
      )..layout();
      final width = text.width;
      text.dispose();
      return width + 2 * Space.s + (item.id == paid ? _check + Space.xs : 0);
    }

    return Padding(
      padding: const EdgeInsets.all(Space.m),
      child: LayoutBuilder(
        builder: (context, box) {
          const gap = Space.s;
          final each = (box.maxWidth - gap * (items.length - 1)) / items.length;
          final widest = items.map(widthOf).reduce(math.max);
          final width = widest <= each ? each : box.maxWidth;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final item in items)
                SizedBox(
                  width: width,
                  child: Semantics(
                    selected: item.id == paid,
                    child: FilledButton(
                      onPressed: item.id == paid
                          ? null
                          : asking != null
                          ? () {}
                          : () => onPick(item),
                      // Neutral: the accent marks only the plan paid for, a state.
                      style: FilledButton.styleFrom(
                        backgroundColor: c.fill,
                        foregroundColor: c.label,
                        disabledBackgroundColor: c.accentSoft,
                        disabledForegroundColor: c.accent,
                        minimumSize: const Size.fromHeight(50),
                        padding: const EdgeInsets.all(Space.s),
                        textStyle: textStyle,
                      ),
                      child: item.id == asking
                          ? Semantics(
                              label: label(item),
                              child: const SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator.adaptive(strokeWidth: 2),
                              ),
                            )
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (item.id == paid) ...[
                                  const Icon(Symbols.check_rounded, size: _check),
                                  const SizedBox(width: Space.xs),
                                ],
                                Flexible(child: Text(label(item), textAlign: TextAlign.center)),
                              ],
                            ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// The home screen's rounding of an icon, as a share of its side.
const _iconRounding = 0.225;

class _AppIconImage extends StatelessWidget {
  const _AppIconImage(this.id, {required this.size});

  final String? id;
  final double size;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(size * _iconRounding),
    child: Image.asset(
      'assets/icons/${id?.toLowerCase() ?? 'app'}.png',
      width: size,
      height: size,
      excludeFromSemantics: true,
    ),
  );
}

/// App 圖示, for supporters and the members of a church with its own icon:
/// every icon they may pick side by side, the one in use marked; tapping
/// one puts it on the home screen. Anyone with nothing to pick, or a
/// supporter whose plan lapses here, is back on [back] at once: nothing
/// shows that cannot be chosen.
class AppIconScreen extends ConsumerWidget {
  const AppIconScreen({super.key, this.back = '/me/support'});

  /// The page it opens from.
  final String back;

  static const _size = 64.0;

  /// The check on the icon in use.
  static const _badge = 24.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final choices = ref.watch(appIconChoicesProvider);
    final current = ref.watch(currentAppIconProvider).value;
    if (choices.length < 2) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go(back);
      });
      return const Scaffold();
    }
    return Scaffold(
      appBar: AppBar(title: Text(l10n.appIcon)),
      body: ListView(
        children: [
          ListSection(
            children: [
              Padding(
                padding: const EdgeInsets.all(Space.s),
                child: Wrap(
                  alignment: WrapAlignment.spaceAround,
                  runSpacing: Space.s,
                  children: [
                    for (final (id, selected) in [for (final id in choices) (id, id == current)])
                      Semantics(
                        button: true,
                        selected: selected,
                        label: appIconName(l10n, id),
                        excludeSemantics: true,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(Radii.m),
                          onTap: () async {
                            await ref.read(currentAppIconProvider.notifier).set(id);
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(Space.s),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    DecoratedBox(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(_size * _iconRounding + 4),
                                        border: Border.all(
                                          color: selected ? c.accent : Colors.transparent,
                                          width: 3,
                                        ),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.all(2),
                                        child: _AppIconImage(id, size: _size),
                                      ),
                                    ),
                                    // The border alone is lost on an icon in the accent's own blue.
                                    if (selected)
                                      Positioned(
                                        right: -Space.xs,
                                        bottom: -Space.xs,
                                        child: Container(
                                          width: _badge,
                                          height: _badge,
                                          decoration: BoxDecoration(
                                            color: c.accent,
                                            shape: BoxShape.circle,
                                            border: Border.all(color: c.surface, width: 2),
                                          ),
                                          child: Icon(Symbols.check_rounded, size: 16, color: c.onAccent),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: Space.xs),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: _size * 1.5),
                                  // 竹圍靈糧 / 福音中心, not one character on its own line.
                                  child: BalancedText(
                                    appIconName(l10n, id),
                                    style: AppText.footnote.copyWith(color: selected ? c.accent : c.label),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// This month's support: a bar of what is in against the target, and one
/// line for the balance since the start: short, even, or ahead and for
/// how many months. The line opens to show costs, support received and the gap.
class _FundingSection extends StatefulWidget {
  const _FundingSection(this.funding);

  final Funding funding;

  @override
  State<_FundingSection> createState() => _FundingSectionState();
}

class _FundingSectionState extends State<_FundingSection> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final f = widget.funding;
    final balance = f.balance;
    final months = f.balanceMonths ?? 0;
    final status = switch (balance) {
      null => null,
      0 => l10n.fundingBalanceEven,
      < 0 => l10n.fundingBalanceShort(money(l10n, -balance)),
      _ when months > 0 => l10n.fundingBalanceOverMonths(money(l10n, balance), months),
      _ => l10n.fundingBalanceOver(money(l10n, balance)),
    };
    return ListSection(
      header: l10n.fundingTitle,
      children: [
        Padding(
          padding: const EdgeInsets.all(Space.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.fundingProgress(money(l10n, f.available), money(l10n, f.target)), style: AppText.title3),
              const SizedBox(height: Space.s),
              ClipRRect(
                borderRadius: BorderRadius.circular(Radii.s),
                child: LinearProgressIndicator(
                  value: (f.available / f.target).clamp(0, 1).toDouble(),
                  minHeight: 8,
                  color: c.accent,
                  backgroundColor: c.accentSoft,
                  semanticsLabel: l10n.fundingTitle,
                ),
              ),
              if (status != null) _balanceLine(context, status),
              if (f.carried > 0)
                Padding(
                  padding: const EdgeInsets.only(top: Space.xs),
                  child: BalancedText(
                    l10n.fundingCarried(money(l10n, f.carried)),
                    textAlign: TextAlign.start,
                    style: AppText.footnote.copyWith(color: c.secondaryLabel),
                  ),
                ),
              // Exchange Rate API's terms ask for this credit where its rates are used.
              Semantics(
                link: true,
                child: InkWell(
                  onTap: () =>
                      openLink(Uri.parse('https://www.exchangerate-api.com'), mode: LaunchMode.externalApplication),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: Space.minTap(Theme.of(context).platform)),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(l10n.fundingRatesBy, style: AppText.caption.copyWith(color: c.secondaryLabel)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// The balance line; it opens to what was spent and received when the
  /// backend has the totals.
  Widget _balanceLine(BuildContext context, String status) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final f = widget.funding;
    final spent = f.spentSince;
    final received = f.receivedSince;
    final balance = f.balance ?? 0;
    final line = AppText.subheadline.copyWith(color: c.label);
    if (spent == null || received == null) {
      return Padding(
        padding: const EdgeInsets.only(top: Space.s),
        child: BalancedText(status, textAlign: TextAlign.start, style: line),
      );
    }
    Widget row(String label, String value, {bool bold = false}) => Padding(
      padding: const EdgeInsets.only(bottom: Space.xs),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: line.copyWith(color: c.secondaryLabel)),
          ),
          Text(value, style: bold ? line.copyWith(fontWeight: FontWeight.w600) : line),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: true,
          expanded: _open,
          child: InkWell(
            onTap: () => setState(() => _open = !_open),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: Space.minTap(Theme.of(context).platform)),
              child: Row(
                children: [
                  Expanded(child: Text(status, style: line)),
                  Icon(_open ? Symbols.expand_less_rounded : Symbols.expand_more_rounded, color: c.secondaryLabel),
                ],
              ),
            ),
          ),
        ),
        if (_open) ...[
          row(l10n.fundingSpent, money(l10n, spent)),
          row(l10n.fundingReceivedAll, money(l10n, received)),
          if (balance < 0) row(l10n.fundingDetailShort, money(l10n, -balance), bold: true),
          if (balance > 0) row(l10n.fundingDetailOver, money(l10n, balance), bold: true),
          Padding(
            padding: const EdgeInsets.only(bottom: Space.xs),
            child: Text(l10n.fundingCostNote, style: AppText.footnote.copyWith(color: c.secondaryLabel)),
          ),
        ],
      ],
    );
  }
}
