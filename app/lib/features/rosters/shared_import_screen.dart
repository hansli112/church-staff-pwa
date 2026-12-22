import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/design/components.dart';
import '../../l10n/app_localizations.dart';
import '../../state/providers.dart';
import '../../state/shared_import.dart';
import '../common/home_when_first.dart';
import 'import_screen.dart';

/// Images shared from another app (#222): which service's roster they are,
/// then [ImportScreen] as with photos chosen there. Leaving it, imported or
/// not, deletes them.
class SharedImportScreen extends ConsumerStatefulWidget {
  const SharedImportScreen({super.key});

  @override
  ConsumerState<SharedImportScreen> createState() => _SharedImportScreenState();
}

class _SharedImportScreenState extends ConsumerState<SharedImportScreen> {
  late final SharedImport _shared;
  String? _picked;

  @override
  void initState() {
    super.initState();
    _shared = ref.read(sharedImportProvider.notifier)..opened();
  }

  @override
  void dispose() {
    // After this frame's teardown: it changes what the app root listens to.
    scheduleMicrotask(_shared.leave);
    super.dispose();
  }

  /// To the roster just imported, unless the images came up over a page
  /// someone was in the middle of: back to that.
  void _done() {
    if (!context.canPop()) return context.go('/rosters');
    final router = GoRouter.of(context)..pop();
    if (const {'/home', '/rosters', '/calendar', '/me'}.contains(router.state.uri.path)) router.go('/rosters');
  }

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
    if (batch == null) return instead(const SizedBox.shrink());
    if (ref.watch(appStageProvider) == AppStage.noChurch) {
      return instead(
        EmptyState(
          icon: Symbols.church_rounded,
          message: l10n.sharedImportNoChurch,
          actionLabel: l10n.sharedImportJoin,
          onAction: () => context.go('/welcome'),
        ),
      );
    }
    final services = ref.watch(servicesProvider).value;
    if (services == null || ref.watch(meProvider).value == null) return instead(const SizedBox.shrink());
    final mine = [
      for (final s in services.services)
        if (ref.watch(arrangesProvider(s.id)).any) s,
    ];
    if (mine.isEmpty) {
      return instead(EmptyState(icon: Symbols.view_agenda_rounded, message: l10n.sharedImportCannot));
    }
    final picked = mine.length == 1 ? mine.single : mine.where((s) => s.id == _picked).firstOrNull;
    return ImportScreen(
      serviceType: picked?.id ?? '',
      shared: SharedIntake(
        batch: batch,
        services: mine,
        onPick: (id) => setState(() => _picked = id),
        onDone: _done,
      ),
    );
  }
}
