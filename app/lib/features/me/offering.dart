import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/design/components.dart';
import '../../core/languages.dart';
import '../../core/design/tokens.dart';
import '../../data/backend.dart';
import '../../domain/day.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../domain/offering.dart';
import '../../l10n/app_localizations.dart';
import '../../state/offering.dart';
import '../../state/providers.dart';
import '../common/errors.dart';
import 'service_staff.dart' show savedOrSaid;

/// 奉獻統計 (#135), from 設定: what each service's meetings were given, the
/// last [offeringWeeks] weeks. Who sees the amounts (Member.seesOffering)
/// sees them in the row; a filler sees only 已填 or 未填 and fills in her own.
/// An admin turns it on here, and opens 奉獻設定.
class OfferingScreen extends ConsumerWidget {
  const OfferingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final church = ref.watch(churchProvider).value;
    final me = ref.watch(meProvider).value;
    final admin = me?.isAdmin ?? false;
    final on = church?.offeringSince != null;
    final services = ref.watch(offeringServicesProvider);
    final settings = ref.watch(offeringSettingsProvider).value;
    final sees = ref.watch(seesOfferingProvider);
    final today = ref.watch(todayProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.offering)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: Space.xl),
        children: [
          if (on && (admin || sees))
            ListSection(
              children: [
                ListRow(
                  leading: const IconTile(Symbols.tune_rounded, color: TileColors.manage),
                  title: l10n.offeringSettings,
                  onTap: () => context.push('/me/offering/settings'),
                ),
              ],
            ),
          if (on)
            for (final service in services)
              ListSection(
                header: service.name,
                children: [
                  _Fillers(service: service, canSet: sees),
                  for (final day in offeringDaysOf(service, today))
                    _DayRow(service: service, day: day, settings: settings),
                ],
              ),
          if (admin)
            ListSection(
              footer: l10n.offeringSub,
              children: [
                SwitchRow(
                  title: l10n.offering,
                  value: on,
                  onChanged: (on) async {
                    try {
                      await ref.churchData.save(ChurchFields(offeringSince: (on ? today : null,)));
                    } catch (e) {
                      if (context.mounted) showToast(context, saveErrorText(l10n, e));
                    }
                  },
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Who fills in [service]'s, set by who see the amounts.
class _Fillers extends ConsumerWidget {
  const _Fillers({required this.service, required this.canSet});

  final Service service;
  final bool canSet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!canSet) return const SizedBox.shrink();
    final l10n = L10n.of(context);
    final key = 'service:${service.id}';
    final fillers = ref.watch(offeringFillersProvider(key)).value ?? const <String>[];
    final people = ref.watch(membersProvider).value ?? const <Member>[];
    String name(String uid) => people.where((m) => m.uid == uid).map((m) => m.name).firstOrNull ?? uid;
    return MultiSelectRow<String>(
      title: l10n.offeringFillers,
      options: [for (final m in people) m.uid],
      selected: fillers.toSet(),
      label: name,
      none: l10n.offeringNobody,
      onChanged: (uid, on) => savedOrSaid(
        context,
        ref.churchData.offering.saveFillers(key, [
          ...fillers.where((u) => u != uid),
          if (on) uid,
        ]),
      ),
    );
  }
}

/// One meeting: its amount for who see them, else whether it is filled in.
class _DayRow extends ConsumerWidget {
  const _DayRow({required this.service, required this.day, required this.settings});

  final Service service;
  final Day day;
  final OfferingSettings? settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final key = 'service:${service.id}';
    final from = ref.watch(todayProvider).addDays(-7 * offeringWeeks);
    final sees = ref.watch(seesOfferingProvider);
    final filled = ref.watch(offeringFilledProvider((key, from))).value?[day];
    final amounts = ref.watch(offeringDaysProvider((key, from))).value?[day];
    final currency = settings?.currency ?? OfferingCurrency.twd;
    final value = switch ((filled, amounts)) {
      (null, null) => l10n.offeringUnfilled,
      (_, final a?) when sees => a.none ? l10n.offeringNone : currency.format(a.total, symbol: true),
      (final f?, _) => f.none ? l10n.offeringNone : l10n.offeringFilled,
      _ => l10n.offeringUnfilled,
    };
    return ListRow(
      title: DateFormat.MMMEd().format(day.midnight),
      value: value,
      onTap: () => _fill(context, ref, key, amounts),
    );
  }

  Future<void> _fill(BuildContext context, WidgetRef ref, String key, OfferingDay? was) async {
    final l10n = L10n.of(context);
    final types = settings?.categories ?? const <OfferingCategory>[];
    if (types.isEmpty) {
      showToast(context, l10n.offeringNoTypes);
      return;
    }
    final given = await showAppSheet<OfferingDay?>(
      context,
      expand: true,
      builder: (_) => _FillSheet(
        title: DateFormat.MMMEd().format(day.midnight),
        subtitle: service.name,
        types: types,
        currency: settings!.currency,
        was: was,
      ),
    );
    if (given == null || !context.mounted) return;
    await savedOrSaid(context, ref.churchData.offering.save(key, day, given));
  }
}

/// One field per type, the total under them, 確認的人, and 這次沒收奉獻.
class _FillSheet extends StatefulWidget {
  const _FillSheet({
    required this.title,
    required this.subtitle,
    required this.types,
    required this.currency,
    required this.was,
  });

  final String title;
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
  late bool _none = widget.was?.none ?? false;

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    _confirmedBy.dispose();
    super.dispose();
  }

  /// Each type's amount typed; null when one is not an amount.
  Map<String, int>? get _amounts {
    final out = <String, int>{};
    for (final MapEntry(:key, :value) in _fields.entries) {
      final text = value.text.trim();
      if (text.isEmpty) continue;
      final minor = widget.currency.parse(text);
      if (minor == null) return null;
      out[key] = minor;
    }
    return out;
  }

  OfferingDay? get _day {
    final confirmedBy = _confirmedBy.text.trim();
    if (_none) return OfferingDay(none: true, confirmedBy: confirmedBy);
    final amounts = _amounts;
    if (amounts == null || amounts.isEmpty) return null;
    return OfferingDay(amounts: amounts, confirmedBy: confirmedBy);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final total = _none ? null : _amounts?.values.fold<int>(0, (a, b) => a + b);
    return SafeArea(
      child: Column(
        children: [
          SheetBar(
            title: widget.title,
            subtitle: widget.subtitle,
            actions: [
              SecondaryButton(
                label: l10n.save,
                onPressed: _day == null ? null : () => Navigator.pop(context, _day),
              ),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: Space.m),
              children: [
                SwitchRow(title: l10n.offeringThisNone, value: _none, onChanged: (v) => setState(() => _none = v)),
                if (!_none)
                  for (final t in widget.types)
                    Padding(
                      padding: const EdgeInsets.only(top: Space.s),
                      child: TextField(
                        controller: _fields[t.id],
                        keyboardType: TextInputType.numberWithOptions(decimal: widget.currency.decimals > 0),
                        decoration: InputDecoration(labelText: t.name, prefixText: widget.currency.symbol),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                if (total != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: Space.m),
                    child: Row(
                      children: [
                        Text(l10n.offeringTotal, style: AppText.headline),
                        const Spacer(),
                        Text(
                          widget.currency.format(total, symbol: true),
                          style: AppText.headline.copyWith(color: c.label),
                        ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: Space.s),
                  child: TextField(
                    controller: _confirmedBy,
                    maxLength: TextLimits.offeringConfirmedBy,
                    decoration: InputDecoration(labelText: l10n.offeringConfirmedBy),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 奉獻設定 (admins and who see the amounts): the types, the currency, and
/// who sees besides admins and 牧者.
class OfferingSettingsScreen extends ConsumerWidget {
  const OfferingSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final church = ref.watch(churchProvider).value;
    final admin = ref.watch(meProvider).value?.isAdmin ?? false;
    final language = AppLanguage.shownIn(context);
    final settings =
        ref.watch(offeringSettingsProvider).value ??
        OfferingSettings(categories: const [], currency: OfferingCurrency.forLanguage(language));
    final people = ref.watch(membersProvider).value ?? const <Member>[];
    Future<void> save(OfferingSettings next) async {
      await savedOrSaid(context, ref.churchData.offering.saveSettings(next));
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.offeringSettings)),
      body: church == null
          ? const SizedBox.shrink()
          : ListView(
              padding: const EdgeInsets.only(bottom: Space.xl),
              children: [
                ListSection(
                  header: l10n.offeringTypes,
                  children: [
                    for (final t in settings.categories)
                      ListRow(
                        title: t.name,
                        trailing: admin
                            ? IconButton(
                                tooltip: l10n.delete,
                                icon: const Icon(Symbols.delete_rounded),
                                onPressed: () => save(
                                  settings.copyWith(categories: [...settings.categories.where((c) => c.id != t.id)]),
                                ),
                              )
                            : null,
                      ),
                    if (admin)
                      ListRow(
                        leading: const IconTile(Symbols.add_rounded, color: TileColors.manage),
                        title: l10n.offeringAddType,
                        onTap: () async {
                          final name = await promptText(
                            context,
                            title: l10n.offeringAddType,
                            label: l10n.offeringTypeName,
                            maxLength: TextLimits.offeringCategoryName,
                          );
                          if (name == null) return;
                          final id = 'c${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
                          await save(
                            settings.copyWith(
                              categories: [
                                ...settings.categories,
                                OfferingCategory(id: id, name: name, order: settings.categories.length),
                              ],
                            ),
                          );
                        },
                      ),
                  ],
                ),
                ListSection(
                  children: [
                    ListRow(
                      title: l10n.offeringCurrency,
                      value: l10n.offeringCurrencyName(settings.currency.code),
                      onTap: admin
                          ? () async {
                              final picked = await pickOne<OfferingCurrency>(
                                context,
                                title: l10n.offeringCurrency,
                                options: OfferingCurrency.all,
                                label: (c) => l10n.offeringCurrencyName(c.code),
                              );
                              if (picked != null) await save(settings.copyWith(currency: picked));
                            }
                          : null,
                    ),
                  ],
                ),
                if (admin)
                  ListSection(
                    header: l10n.offeringWho,
                    footer: l10n.offeringWhoSub,
                    children: [
                      SwitchRow(
                        title: l10n.offeringOfficeSees,
                        value: settings.access.officeSees,
                        onChanged: (on) => save(
                          settings.copyWith(
                            access: OfferingAccess(finance: settings.access.finance, officeSees: on),
                          ),
                        ),
                      ),
                      MultiSelectRow<String>(
                        title: l10n.offeringFinance,
                        options: [for (final m in people) m.uid],
                        selected: settings.access.finance.toSet(),
                        label: (uid) => people.where((m) => m.uid == uid).map((m) => m.name).firstOrNull ?? uid,
                        none: l10n.offeringNobody,
                        onChanged: (uid, on) async {
                          final finance = [...settings.access.finance.where((u) => u != uid), if (on) uid];
                          return savedOrSaid(
                            context,
                            ref.churchData.offering.saveSettings(
                              settings.copyWith(
                                access: OfferingAccess(finance: finance, officeSees: settings.access.officeSees),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
              ],
            ),
    );
  }
}
