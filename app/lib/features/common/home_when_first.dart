import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/app_localizations.dart';

/// The app bar's button on a page opened with none before it (a link, the
/// app started on it): to 首頁. Null, for the usual back button, otherwise.
Widget? homeWhenFirst(BuildContext context) => context.canPop()
    ? null
    : IconButton(
        tooltip: L10n.of(context).goHome,
        icon: const Icon(Symbols.home_rounded),
        onPressed: () => context.go('/home'),
      );
