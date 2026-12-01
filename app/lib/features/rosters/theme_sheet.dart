import 'package:flutter/material.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../domain/limits.dart';
import '../../l10n/app_localizations.dart';

/// A day's 每週主題, [title] over it: one line, at most
/// [TextLimits.dayTheme] characters. 完成 closes with what is typed (empty
/// for none); 刪除主題, there when it has one, with nothing.
class ThemeSheet extends StatefulWidget {
  const ThemeSheet({super.key, required this.title, required this.initial});

  final String title;
  final String initial;

  @override
  State<ThemeSheet> createState() => _ThemeSheetState();
}

class _ThemeSheetState extends State<ThemeSheet> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return UnsavedChanges(
      changed: () => _text.text.trim() != widget.initial,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SheetBar(
                title: widget.title,
                actions: [SecondaryButton(label: l10n.done, onPressed: () => Navigator.pop(context, _text.text))],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.m),
                child: TextField(
                  controller: _text,
                  autofocus: true,
                  maxLength: TextLimits.dayTheme,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(hintText: l10n.themeHint),
                  onSubmitted: (v) => Navigator.pop(context, v),
                ),
              ),
              if (widget.initial.isNotEmpty)
                ListSection(
                  children: [
                    ListRow(title: l10n.deleteTheme, destructive: true, onTap: () => Navigator.pop(context, '')),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
