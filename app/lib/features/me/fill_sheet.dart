import 'package:flutter/material.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../l10n/app_localizations.dart';

/// 填寫人數 and 填寫奉獻: [title], the meeting under it ([subtitle]), 儲存,
/// and at the top of what scrolls [noneLabel] (這次沒聚會), saved as it is
/// tapped. As tall as its fields; with the keyboard up they scroll above it.
class FillSheet extends StatelessWidget {
  const FillSheet({
    super.key,
    required this.title,
    required this.subtitle,
    required this.changed,
    required this.onSave,
    required this.noneLabel,
    required this.onNone,
    required this.children,
  });

  final String title;
  final String subtitle;

  /// Whether closing it now would lose something typed.
  final bool Function() changed;

  /// Null while there is nothing to save, or something that cannot be.
  final VoidCallback? onSave;
  final String noneLabel;
  final VoidCallback onNone;

  /// The fields, as wide as the sheet.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => UnsavedChanges(
    changed: changed,
    child: SafeArea(
      child: Padding(
        // The fields end at the keyboard, so one tapped scrolls out from
        // under it.
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetBar(
              title: title,
              subtitle: subtitle,
              actions: [SecondaryButton(label: L10n.of(context).save, onPressed: onSave)],
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: Space.m),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // At the top: below, the keyboard the first field opens
                    // with covers it (2026-11-23).
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Space.s),
                      child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: SecondaryButton(label: noneLabel, onPressed: onNone),
                      ),
                    ),
                    const SizedBox(height: Space.xs),
                    ...children,
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
