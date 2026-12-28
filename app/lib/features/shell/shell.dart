import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design/balanced_text.dart';
import '../../core/design/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../state/connectivity.dart';
import '../../state/consent.dart';

enum AppTab { home, rosters, calendar, settings }

/// The bottom tab bar around the four top-level tabs. Each tab keeps its
/// own navigation stack. Android's back, at the top of another tab, goes to
/// 首頁 first, as apps with tabs there do; from 首頁 it leaves the app.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final online = ref.watch(onlineProvider);
    // Whether the shell is the page on top. A sheet or a pushed page may be
    // over it: then the back gesture is theirs, not the tab bar's — without
    // this an edge swipe over a sheet sent the tabs back to 首頁 while the
    // sheet stayed (#110).
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    // The cookie box goes above the tab bar; the room it takes is the
    // pages', not the bar's.
    final consentBox = ref.watch(consentBoxProvider);
    return PopScope(
      canPop: shell.currentIndex == 0 || !isCurrent,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && isCurrent) shell.goBranch(0);
      },
      child: Scaffold(
        body: SafeArea(
          top: !online,
          bottom: false,
          // The Scaffold keeps the bottom inset for the bar; the box's room
          // is the page's.
          minimum: EdgeInsets.only(bottom: consentBox),
          child: Column(
            children: [
              if (!online)
                Semantics(
                  liveRegion: true,
                  child: Container(
                    width: double.infinity,
                    color: AppColors.of(context).fill,
                    padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.s),
                    child: BalancedText(l10n.offlineReadOnlyBanner, textAlign: TextAlign.start, style: AppText.callout),
                  ),
                ),
              Expanded(child: shell),
            ],
          ),
        ),
        bottomNavigationBar: _ConsentAbove(
          height: NavigationBarTheme.of(context).height!,
          // The inset as the Scaffold gives it to its bar (no status bar in
          // it), without the box's room.
          child: Builder(
            builder: (context) {
              final mq = MediaQuery.of(context);
              return MediaQuery(
                data: mq.copyWith(
                  padding: mq.padding.copyWith(bottom: math.max(0, mq.padding.bottom - consentBox)),
                ),
                child: NavigationBar(
                  selectedIndex: shell.currentIndex,
                  labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                  onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
                  destinations: [
                    NavigationDestination(
                      icon: const Icon(Symbols.home_rounded),
                      selectedIcon: const Icon(Symbols.home_rounded, fill: 1),
                      label: l10n.tabHome,
                    ),
                    NavigationDestination(
                      icon: const Icon(Symbols.view_agenda_rounded),
                      selectedIcon: const Icon(Symbols.view_agenda_rounded, fill: 1),
                      label: l10n.tabRosters,
                    ),
                    NavigationDestination(
                      icon: const Icon(Symbols.calendar_month_rounded),
                      selectedIcon: const Icon(Symbols.calendar_month_rounded, fill: 1),
                      label: l10n.tabCalendar,
                    ),
                    NavigationDestination(
                      icon: const Icon(Symbols.settings_rounded),
                      selectedIcon: const Icon(Symbols.settings_rounded, fill: 1),
                      label: l10n.tabSettings,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Lifts the cookie box over the tab bar while the bar is there.
class _ConsentAbove extends ConsumerStatefulWidget {
  const _ConsentAbove({required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  ConsumerState<_ConsentAbove> createState() => _ConsentAboveState();
}

class _ConsentAboveState extends ConsumerState<_ConsentAbove> {
  late final _consent = ref.read(cookieConsentProvider);

  @override
  void initState() {
    super.initState();
    _consent?.place(widget.height);
  }

  @override
  void dispose() {
    _consent?.place(0);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

String tabLabel(L10n l10n, AppTab tab) => switch (tab) {
  AppTab.home => l10n.tabHome,
  AppTab.rosters => l10n.tabRosters,
  AppTab.calendar => l10n.tabCalendar,
  AppTab.settings => l10n.tabSettings,
};
