/// 分享服事表 (#283): a service's roster as a picture, as text or as a
/// table, one sheet as tall for each, so switching moves no button.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../domain/day.dart';
import '../../l10n/app_localizations.dart';
import '../../state/providers.dart';
import '../../state/session.dart';
import 'roster_image_pane.dart';
import 'roster_table_pane.dart';
import 'roster_text_pane.dart';
import 'share_format.dart';
import 'share_range.dart';

export 'share_format.dart';

/// Opens 分享服事表 for [serviceType] on the format last used on this phone,
/// 圖片 at first, showing [month] (its first day): the duties I arrange, or
/// with [everyDuty] (表格) all of them. 複製 closes it, then copies.
Future<void> showShareRoster(
  BuildContext context, {
  required String serviceType,
  required Day month,
  bool everyDuty = false,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final prefs = container.read(prefsProvider);
  final telemetry = container.read(telemetryProvider);
  final copy = await showAppSheet<CopiedRoster>(
    context,
    expand: true,
    builder: (_) => _ShareRosterSheet(serviceType: serviceType, month: month, everyDuty: everyDuty),
  );
  if (copy == null || !context.mounted) return;
  // Kept only once it is on the clipboard: not when the browser refuses.
  if (await copyRosterText(context, copy.text)) {
    final content = copy.format == ShareFormat.table ? 'roster_table' : 'roster_text';
    telemetry.logEvent('share', {'content_type': content, 'method': 'copy'});
    await keepShareFormat(prefs, copy.format, range: copy.range);
  }
}

class _ShareRosterSheet extends ConsumerStatefulWidget {
  const _ShareRosterSheet({required this.serviceType, required this.month, required this.everyDuty});

  final String serviceType;
  final Day month;
  final bool everyDuty;

  @override
  ConsumerState<_ShareRosterSheet> createState() => _ShareRosterSheetState();
}

class _ShareRosterSheetState extends ConsumerState<_ShareRosterSheet> {
  late var _format = lastShareFormat(ref.read(prefsProvider));

  /// Those looked at, which stay as they were left.
  late final _seen = {_format};

  /// 圖片's and 文字's, the same for both.
  late final _dates = ShareDates(widget.month);

  @override
  void dispose() {
    _dates.dispose();
    super.dispose();
  }

  Widget _pane(ShareFormat format) => switch (format) {
    ShareFormat.image => ListenableBuilder(
      listenable: _dates,
      builder: (_, _) => RosterImagePane(serviceType: widget.serviceType, dates: _dates, everyDuty: widget.everyDuty),
    ),
    ShareFormat.text => ListenableBuilder(
      listenable: _dates,
      builder: (_, _) => RosterTextPane(serviceType: widget.serviceType, dates: _dates, everyDuty: widget.everyDuty),
    ),
    ShareFormat.table => RosterTablePane(serviceType: widget.serviceType, everyDuty: widget.everyDuty),
  };

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetBar(
            title: l10n.shareRosterTitle,
            cancel: false,
            actions: [SecondaryButton(label: l10n.done, onPressed: () => Navigator.pop(context))],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.m),
            // 文字 turns the months of 圖片 too.
            child: HeldWhileSharing(
              dates: _dates,
              child: SegmentedButton<ShareFormat>(
                showSelectedIcon: false,
                segments: [
                  for (final (format, label) in [
                    (ShareFormat.image, l10n.shareRosterImage),
                    (ShareFormat.text, l10n.shareRosterText),
                    (ShareFormat.table, l10n.shareRosterTable),
                  ])
                    ButtonSegment(value: format, label: Text(label, maxLines: 1)),
                ],
                selected: {_format},
                onSelectionChanged: (v) => setState(() => _seen.add(_format = v.first)),
              ),
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _format.index,
              sizing: StackFit.expand,
              children: [
                for (final format in ShareFormat.values) _seen.contains(format) ? _pane(format) : const SizedBox(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
