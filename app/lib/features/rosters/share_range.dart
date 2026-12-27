/// The 範圍 row of 分享服事表: what is picked, and a menu to change it.
library;

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/design/tokens.dart';
import '../../l10n/app_localizations.dart';

class ShareRange<T> extends StatelessWidget {
  const ShareRange({
    super.key,
    required this.value,
    required this.options,
    required this.label,
    required this.onChanged,
  });

  final T value;
  final List<T> options;
  final String Function(T) label;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.m, 0),
      child: LayoutBuilder(
        builder: (context, box) => PopupMenuButton<T>(
          tooltip: '',
          initialValue: value,
          onSelected: onChanged,
          position: PopupMenuPosition.under,
          // Under the value, at the row's end.
          offset: Offset(box.maxWidth, 0),
          itemBuilder: (_) => [
            for (final o in options)
              PopupMenuItem(
                value: o,
                child: Semantics(
                  selected: o == value,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(child: Text(label(o))),
                      const SizedBox(width: Space.m),
                      SizedBox(
                        width: 22,
                        child: o == value ? Icon(Symbols.check_rounded, size: 22, color: c.accent) : null,
                      ),
                    ],
                  ),
                ),
              ),
          ],
          child: Container(
            constraints: const BoxConstraints(minHeight: kMinInteractiveDimension),
            padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.s),
            decoration: BoxDecoration(
              border: Border.all(color: c.separator, width: 0.5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Text(L10n.of(context).shareRosterRange, style: AppText.body),
                const SizedBox(width: Space.m),
                Expanded(
                  child: Text(
                    label(value),
                    textAlign: TextAlign.end,
                    style: AppText.body.copyWith(color: c.secondaryLabel),
                  ),
                ),
                Icon(Symbols.expand_more_rounded, color: c.secondaryLabel),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
