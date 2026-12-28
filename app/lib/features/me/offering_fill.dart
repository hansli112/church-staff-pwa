import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../domain/day.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../domain/offering.dart';
import '../../l10n/app_localizations.dart';
import '../../state/offering.dart';
import '../../state/providers.dart';
import '../common/errors.dart';
import '../rosters/format.dart';
import 'fill_sheet.dart';
import 'service_staff.dart' show savedOrSaid;
import 'week_bar.dart';

/// 填寫奉獻: the sheet for [service]'s 奉獻 of [day], with what is there: who
/// see the amounts read it; a filler asks the backend for the week she may
/// change. A type taken away shows only where the day has an amount under it.
Future<void> fillOffering(
  BuildContext context,
  WidgetRef ref,
  Service service,
  Day day, {
  VoidCallback? onSaving,
  VoidCallback? onFailed,
  bool sayDay = false,
}) async {
  final l10n = L10n.of(context);
  final key = ServiceGroup(service.id).key;
  final settings = ref.read(offeringSettingsProvider).value;
  if (settings == null || settings.active.isEmpty) {
    showToast(context, l10n.offeringNoTypes);
    return;
  }
  final data = ref.churchData;
  final OfferingDay? was;
  try {
    if (ref.read(seesOfferingOfProvider(service.id))) {
      final read = day.isBefore(ref.read(offeringFromProvider(service.id)))
          ? null
          : ref.read(offeringAmountsProvider(service.id)).value;
      // Not on the page, further back than it lists: asked for by itself, not
      // to write over what is there with a blank.
      was = read == null ? await data.offering.day(key, day) : read[day];
    } else {
      was = (await data.offering.week(key))[day];
    }
  } catch (e) {
    if (context.mounted) showToast(context, errorText(l10n, e));
    return;
  }
  if (!context.mounted) return;
  final given = await showAppSheet<OfferingDay>(
    context,
    builder: (_) => _FillSheet(
      subtitle: [service.name, dayLabel(l10n, day, ref.read(todayProvider))].join(l10n.dotSeparator),
      types: [
        for (final t in settings.categories)
          if (!t.removed || (was?.amounts.containsKey(t.id) ?? false)) t,
      ],
      currency: settings.currency,
      was: was,
    ),
  );
  if (given == null || !context.mounted) return;
  final saved = savedText(l10n, day, ref.read(todayProvider), sayDay: sayDay);
  onSaving?.call();
  final kept = await savedOrSaid(context, data.offering.save(key, day, given));
  if (!context.mounted) return;
  if (kept) {
    showToast(context, saved);
  } else {
    onFailed?.call();
  }
}

/// 填寫奉獻 on 首頁: each meeting of the last week of a service that names
/// me, still waiting for its 奉獻.
class OfferingDueCard extends ConsumerWidget {
  const OfferingDueCard(this.due, {super.key});

  /// What is waiting, not empty.
  final List<OfferingDue> due;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final today = ref.watch(todayProvider);
    return ListSection(
      header: l10n.offeringFill,
      children: [
        for (final d in due)
          ListRow(
            leading: const Icon(Symbols.volunteer_activism_rounded),
            title: d.service.name,
            subtitle: dayLabel(l10n, d.day, today),
            onTap: () => fillOffering(context, ref, d.service, d.day),
          ),
      ],
    );
  }
}

/// One field per type, the total under them, and 確認的人.
class _FillSheet extends StatefulWidget {
  const _FillSheet({
    required this.subtitle,
    required this.types,
    required this.currency,
    required this.was,
  });

  final String subtitle;
  final List<OfferingCategory> types;
  final OfferingCurrency currency;
  final OfferingDay? was;

  @override
  State<_FillSheet> createState() => _FillSheetState();
}

class _FillSheetState extends State<_FillSheet> {
  late final Map<String, TextEditingController> _fields = {
    for (final t in widget.types)
      t.id: TextEditingController(
        text: switch (widget.was?.amounts[t.id]) {
          final minor? => widget.currency.format(minor),
          null => '',
        },
      ),
  };
  late final _confirmedBy = TextEditingController(text: widget.was?.confirmedBy ?? '');
  late final _formatter = _AmountFormatter(widget.currency);

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    _confirmedBy.dispose();
    super.dispose();
  }

  /// Each type's amount typed, a point with nothing after it yet too.
  Map<String, int> get _amounts => {
    for (final MapEntry(:key, :value) in _fields.entries)
      key: ?widget.currency.parse(value.text.replaceFirst(RegExp(r'\.$'), '')),
  };

  /// Whether saving would keep something else than it had: an amount typed
  /// another way (1,000.0 for 1,000) is the same.
  bool get _changed {
    final was = widget.was ?? const OfferingDay();
    final amounts = _amounts;
    return _confirmedBy.text.trim() != was.confirmedBy || _fields.keys.any((id) => amounts[id] != was.amounts[id]);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final amounts = _amounts;
    final total = amounts.values.fold<int>(0, (a, b) => a + b);
    return FillSheet(
      title: l10n.offeringFill,
      subtitle: widget.subtitle,
      changed: () => _changed,
      onSave: amounts.isEmpty
          ? null
          : () => Navigator.pop(context, OfferingDay(amounts: amounts, confirmedBy: _confirmedBy.text.trim())),
      noneLabel: l10n.offeringThisNone,
      onNone: () => Navigator.pop(context, const OfferingDay.none()),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, t) in widget.types.indexed) ...[
                if (i > 0) const SizedBox(height: Space.s),
                TextField(
                  controller: _fields[t.id],
                  autofocus: i == 0,
                  keyboardType: TextInputType.numberWithOptions(decimal: widget.currency.decimals > 0),
                  inputFormatters: [_formatter],
                  decoration: InputDecoration(labelText: t.name, prefixText: widget.currency.symbol),
                  onChanged: (_) => setState(() {}),
                ),
              ],
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.m),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: Space.s,
                  children: [
                    Text(l10n.offeringTotal, style: AppText.headline),
                    Text(widget.currency.format(total, symbol: true), style: AppText.headline),
                  ],
                ),
              ),
              TextField(
                controller: _confirmedBy,
                maxLength: TextLimits.offeringConfirmedBy,
                buildCounter: nearLimitCounter,
                decoration: InputDecoration(labelText: l10n.offeringConfirmedBy),
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// An amount as it is typed ([OfferingCurrency.typed]), the cursor kept by
/// the digit it was at.
class _AmountFormatter extends TextInputFormatter {
  _AmountFormatter(this.currency);

  final OfferingCurrency currency;

  /// 1.234,5 pasted: a comma for the point.
  static final _commaPoint = RegExp(r'^[\d.]*,\d{1,2}$');

  static bool _counts(String character) => RegExp('[0-9.]').hasMatch(character);

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final was = oldValue.text;
    var text = newValue.text;
    var at = newValue.selection.isValid ? newValue.selection.extentOffset : text.length;
    if (currency.decimals > 0) {
      if (text == '$was,' && !was.contains('.')) {
        // The key a German keyboard has for the point.
        text = '$was.';
      } else if (text.length > was.length + 1 && _commaPoint.hasMatch(text)) {
        text = text.replaceAll('.', '').replaceAll(',', '.');
        at = text.length;
      }
    }
    // A comma deleted would only come back: the digit before it goes.
    if (at > 0 && at < was.length && was[at] == ',' && text == was.replaceRange(at, at + 1, '')) {
      text = text.replaceRange(at - 1, at, '');
      at--;
    }
    final typed = currency.typed(text);
    if (typed == null) return oldValue;
    var after = text.substring(math.min(at, text.length)).split('').where(_counts).length;
    var cursor = typed.length;
    while (cursor > 0 && after > 0) {
      cursor--;
      if (_counts(typed[cursor])) after--;
    }
    return TextEditingValue(
      text: typed,
      selection: TextSelection.collapsed(offset: cursor),
    );
  }
}
