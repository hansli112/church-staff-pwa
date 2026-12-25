import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/design/components.dart';
import '../../deep_link.dart';
import '../../l10n/app_localizations.dart';
import '../../router.dart' show screenName;
import '../../state/providers.dart';
import '../../state/shared_import.dart';
import '../common/home_when_first.dart';
import 'import_screen.dart';

/// Images (#222) or a file (#270) shared from another app: which service's
/// roster they are, then [ImportScreen] as with photos chosen there. Leaving it, imported or
/// not, deletes them; the app taking it away while it loads does not.
class SharedImportScreen extends ConsumerStatefulWidget {
  const SharedImportScreen({super.key});

  @override
  ConsumerState<SharedImportScreen> createState() => _SharedImportScreenState();
}

class _SharedImportScreenState extends ConsumerState<SharedImportScreen> {
  late final SharedImport _shared;
  late final GoRouter _router;
  String? _picked;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _router = GoRouter.of(context);
    _shared = ref.read(sharedImportProvider.notifier)..opened();
  }

  @override
  void dispose() {
    // This comes only once the page has faded out: by then the app may be
    // back on another of it, which has the images now.
    final open = _router.routerDelegate.currentConfiguration;
    if (screenName(open) != '/import') {
      // After this frame's teardown: it changes what the app root listens to.
      // A closed church's images the app root deletes.
      scheduleMicrotask(isStandInPage(open.uri) ? _shared.setAside : _shared.leave);
    }
    super.dispose();
  }

  /// To the roster just imported, unless the images came up over a page
  /// someone was in the middle of: back to that.
  void _done() {
    if (!context.canPop()) return context.go('/rosters');
    final router = GoRouter.of(context)..pop();
    if (const {'/home', '/rosters', '/calendar', '/me'}.contains(router.state.uri.path)) router.go('/rosters');
  }

  /// The images gone with their page still up (another account signed in):
  /// back to the page under it, or home. After the frame, and only where the
  /// app is not already taking the page away: signed out, church closed.
  void _leaveEmpty() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || _leaving || ref.read(sharedImportProvider) != null) return;
    final stage = ref.read(appStageProvider);
    if (stage != AppStage.ready && stage != AppStage.noChurch) return;
    if (screenName(_router.routerDelegate.currentConfiguration) != '/import') return;
    if (ModalRoute.of(context)?.isCurrent != true) return;
    _leaving = true;
    _router.canPop() ? _router.pop() : _router.go('/home');
  });

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: context.canPop(),
    onPopInvokedWithResult: (popped, _) {
      if (!popped) context.go('/home');
    },
    child: _page(context),
  );

  Widget _page(BuildContext context) {
    final l10n = L10n.of(context);
    Widget instead(Widget body) => Scaffold(
      appBar: AppBar(title: Text(l10n.photoImport), leading: homeWhenFirst(context)),
      body: body,
    );
    final batch = ref.watch(sharedImportProvider);
    final stage = ref.watch(appStageProvider);
    if (batch == null) {
      _leaveEmpty();
      return instead(const SizedBox.shrink());
    }
    if (stage == AppStage.noChurch) {
      return instead(
        EmptyState(
          icon: Symbols.church_rounded,
          message: batch.file == null ? l10n.sharedImportNoChurch : l10n.sharedImportNoChurchFile,
          actionLabel: l10n.sharedImportJoin,
          onAction: () => context.go('/welcome'),
        ),
      );
    }
    final services = ref.watch(servicesProvider).value;
    if (services == null || ref.watch(meProvider).value == null) return instead(const DelayedSpinner());
    final mine = [
      for (final s in services.services)
        if (ref.watch(arrangesProvider(s.id)).any) s,
    ];
    if (mine.isEmpty) {
      return instead(EmptyState(icon: Symbols.view_agenda_rounded, message: l10n.sharedImportCannot));
    }
    final picked = mine.length == 1 ? mine.single : mine.where((s) => s.id == _picked).firstOrNull;
    // The app's toasts need a Scaffold of its messenger to show on.
    // [ImportScreen]'s has a messenger of its own, and there is no shell
    // around this page.
    return Scaffold(
      body: ImportScreen(
        serviceType: picked?.id ?? '',
        shared: SharedIntake(
          batch: batch,
          services: mine,
          onPick: (id) => setState(() => _picked = id),
          onDone: _done,
        ),
      ),
    );
  }
}
