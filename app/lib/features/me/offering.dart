import 'dart:convert';

import 'package:flutter/foundation.dart' show listEquals;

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
import '../../domain/export.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../domain/offering.dart';
import '../../l10n/app_localizations.dart';
import '../../state/export.dart';
import '../../state/offering.dart';
import '../../state/providers.dart';
import '../common/errors.dart';
import '../rosters/format.dart';
import 'service_staff.dart' show savedOrSaid;

/// 奉獻統計 (#135), from 設定: what each service's meetings were given, the
/// last [offeringWeeks] weeks (a filler: the last week). Who sees the amounts (Member.seesOffering)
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
          if (on && sees)
            ListSection(
              children: [
                ListRow(
                  leading: const IconTile(Symbols.bar_chart_rounded, color: TileColors.manage),
                  title: l10n.offeringStats,
                  onTap: () => context.push('/me/offering/stats'),
                ),
              ],
            ),
          if (on)
            for (final service in services)
              ListSection(
                header: service.name,
                children: [
                  _Fillers(service: service, canSet: sees),
                  for (final day in ref.watch(offeringMeetingsProvider(service.id)) ?? const <Day>[])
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
    final key = ServiceGroup(service.id).key;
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
    final key = ServiceGroup(service.id).key;
    final from = ref.watch(todayProvider).addDays(-7 * offeringWeeks);
    final sees = ref.watch(seesOfferingProvider);
    final filled = ref.watch(offeringFilledProvider((key, from))).value?[day];
    final amounts = ref.watch(offeringDaysProvider((key, from))).value?[day];
    final currency = settings?.currency ?? OfferingCurrency.forLanguage(AppLanguage.shownIn(context));
    final value = switch ((filled, amounts)) {
      (null, null) => l10n.offeringUnfilled,
      (_, final a?) when sees => a.none ? l10n.offeringNone : currency.format(a.total, symbol: true),
      (final f?, _) => f.none ? l10n.offeringNone : l10n.offeringFilled,
      _ => l10n.offeringUnfilled,
    };
    return ListRow(
      title: DateFormat.MMMEd().format(day.midnight),
      value: value,
      onTap: () => fillOffering(context, ref, service, day, settings),
    );
  }
}

/// The sheet to fill in [service]'s 奉獻 of [day], with what is there: who see
/// the amounts read it; a filler asks the backend for the week she may
/// change. A type taken away shows only where the day has an amount under it.
Future<void> fillOffering(
  BuildContext context,
  WidgetRef ref,
  Service service,
  Day day,
  OfferingSettings? settings,
) async {
  final l10n = L10n.of(context);
  final key = ServiceGroup(service.id).key;
  if (settings == null || settings.active.isEmpty) {
    showToast(context, l10n.offeringNoTypes);
    return;
  }
  final data = ref.churchData;
  final sees = ref.read(seesOfferingProvider);
  final from = ref.read(todayProvider).addDays(-7 * offeringWeeks);
  OfferingDay? was;
  if (sees) {
    was = ref.read(offeringDaysProvider((key, from))).value?[day];
  } else {
    try {
      was = (await data.offering.week(key))[day];
    } catch (e) {
      if (context.mounted) showToast(context, errorText(l10n, e));
      return;
    }
  }
  if (!context.mounted) return;
  final types = [
    for (final t in settings.categories)
      if (!t.removed || (was?.amounts.containsKey(t.id) ?? false)) t,
  ];
  final given = await showAppSheet<OfferingDay?>(
    context,
    expand: true,
    builder: (_) => _FillSheet(
      title: DateFormat.MMMEd().format(day.midnight),
      subtitle: service.name,
      types: types,
      currency: settings.currency,
      was: was,
    ),
  );
  if (given == null || !context.mounted) return;
  await savedOrSaid(context, data.offering.save(key, day, given));
}

/// 填寫奉獻 on 首頁: each meeting of the last week of a service that names
/// me, still waiting for its 奉獻.
class OfferingDueCard extends ConsumerWidget {
  const OfferingDueCard({super.key});

  /// Whether it has anything to show.
  static bool shown(WidgetRef ref) => ref.watch(offeringDueProvider).isNotEmpty;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final due = ref.watch(offeringDueProvider);
    final today = ref.watch(todayProvider);
    final settings = ref.watch(offeringSettingsProvider).value;
    if (due.isEmpty) return const SizedBox.shrink();
    return ListSection(
      header: l10n.offeringFill,
      children: [
        for (final d in due)
          ListRow(
            leading: const Icon(Symbols.volunteer_activism_rounded),
            title: d.service.name,
            subtitle: dayLabel(l10n, d.day, today),
            onTap: () => fillOffering(context, ref, d.service, d.day, settings),
          ),
      ],
    );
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

    Widget typeRow(OfferingCategory t) => ListRow(
      title: t.name,
      onTap: () async {
        final name = await promptText(
          context,
          title: l10n.offeringTypeName,
          initial: t.name,
          maxLength: TextLimits.offeringCategoryName,
        );
        if (name == null || name == t.name) return;
        await save(
          settings.copyWith(
            categories: [for (final c in settings.categories) c.id == t.id ? c.copyWith(name: name) : c],
          ),
        );
      },
      trailing: IconButton(
        tooltip: l10n.delete,
        icon: const Icon(Symbols.delete_rounded),
        // Kept, as removed: what was counted under it still reads by its name.
        onPressed: () => save(
          settings.copyWith(
            categories: [for (final c in settings.categories) c.id == t.id ? c.copyWith(removed: true) : c],
          ),
        ),
      ),
    );
    final addRow = ListRow(
      leading: const IconTile(Symbols.add_rounded, color: TileColors.manage),
      title: l10n.offeringAddType,
      onTap: () async {
        // The most a church counts at once, and what it keeps (those taken away stay for what was counted).
        if (settings.active.length >= Limits.offeringCategories ||
            settings.categories.length >= Limits.offeringCategoriesKept) {
          showToast(
            context,
            l10n.offeringTypesFull(
              settings.active.length >= Limits.offeringCategories
                  ? Limits.offeringCategories
                  : Limits.offeringCategoriesKept,
            ),
          );
          return;
        }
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
              OfferingCategory(id: id, name: name, order: settings.active.length),
            ],
          ),
        );
      },
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.offeringSettings)),
      body: church == null
          ? const SizedBox.shrink()
          : CustomScrollView(
              slivers: [
                if (admin)
                  ReorderableSection<OfferingCategory>(
                    header: l10n.offeringTypes,
                    items: settings.active,
                    keyOf: (t) => t.id,
                    row: typeRow,
                    after: [addRow],
                    onReorder: (next) async {
                      if (listEquals([for (final t in next) t.id], [for (final t in settings.active) t.id])) return;
                      await save(
                        settings.copyWith(
                          categories: [
                            for (var i = 0; i < next.length; i++) next[i].copyWith(order: i),
                            ...settings.categories.where((t) => t.removed),
                          ],
                        ),
                      );
                    },
                  )
                else
                  SliverToBoxAdapter(
                    child: ListSection(
                      header: l10n.offeringTypes,
                      children: [for (final t in settings.active) ListRow(title: t.name)],
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Column(
                    children: [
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
                ),
              ],
            ),
    );
  }
}

/// 統計 (#135): the last weeks, months or years a bar each (the menu on top
/// picks), the total, and each type's amount and share. For who see the
/// amounts.
class OfferingStatsScreen extends ConsumerStatefulWidget {
  const OfferingStatsScreen({super.key});

  @override
  ConsumerState<OfferingStatsScreen> createState() => _OfferingStatsScreenState();
}

class _OfferingStatsScreenState extends ConsumerState<OfferingStatsScreen> {
  bool _exporting = false;
  OfferingPeriod _period = OfferingPeriod.weeks;

  /// 匯出: every meeting 奉獻統計 has, as 奉獻.csv, to keep or send on.
  Future<void> _export() async {
    final l10n = L10n.of(context);
    final saver = ref.read(fileSaverProvider);
    setState(() => _exporting = true);
    try {
      final lines = await loadOfferingLines(
        ref,
        deletedName: l10n.offeringDeletedService,
        fallbackCurrency: OfferingCurrency.forLanguage(AppLanguage.shownIn(context)),
      );
      if (!mounted) return;
      final words = OfferingCsvWords(
        fileName: l10n.offeringCsvFile,
        date: l10n.offeringCsvDate,
        group: l10n.offeringCsvGroup,
        type: l10n.offeringCsvType,
        amount: l10n.offeringCsvAmount,
        by: l10n.offeringCsvBy,
        none: l10n.offeringNone,
      );
      await saver.save(words.fileName, utf8.encode(offeringCsv(lines, words)), 'text/csv');
    } catch (e) {
      if (mounted) showToast(context, errorText(l10n, e));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final sees = ref.watch(seesOfferingProvider);
    final on = ref.watch(churchProvider.select((c) => c.value?.offeringSince != null));
    final stats = ref.watch(offeringStatsProvider(_period));
    final settings = ref.watch(offeringSettingsProvider).value;
    final currency = settings?.currency ?? OfferingCurrency.forLanguage(AppLanguage.shownIn(context));
    final shown = on && sees;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.offeringStats),
        actions: [
          if (shown)
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.5,
              child: TextButton(
                onPressed: _exporting ? null : _export,
                child: Text(l10n.offeringExport),
              ),
            ),
        ],
      ),
      body: !shown || stats == null
          ? const SizedBox.shrink()
          : ListView(
              padding: const EdgeInsets.only(bottom: Space.xl),
              children: [
                _PeriodMenu(period: _period, onChanged: (p) => setState(() => _period = p)),
                ListSection(
                  children: [_Bars(period: _period, buckets: stats.buckets, currency: currency)],
                ),
                ListSection(
                  children: [
                    ListRow(title: l10n.offeringTotal, value: currency.format(stats.total, symbol: true)),
                  ],
                ),
                ListSection(
                  header: l10n.offeringTypes,
                  children: [
                    for (final t in settings?.categories ?? const <OfferingCategory>[])
                      // A type taken away shows while it has something counted.
                      if (!t.removed || (stats.byType[t.id] ?? 0) > 0)
                        ListRow(
                          title: t.name,
                          value:
                              '${currency.format(stats.byType[t.id] ?? 0, symbol: true)} · '
                              '${NumberFormat.percentPattern(Localizations.localeOf(context).toString()).format(stats.share(t.id))}',
                        ),
                  ],
                ),
              ],
            ),
    );
  }
}

/// The title of the bars and the menu to change what they turn over: 近 6 週,
/// 依月, 依年 (the ▾ of the canvas).
class _PeriodMenu extends StatelessWidget {
  const _PeriodMenu({required this.period, required this.onChanged});

  final OfferingPeriod period;
  final ValueChanged<OfferingPeriod> onChanged;

  static String label(L10n l10n, OfferingPeriod p) => switch (p) {
    OfferingPeriod.weeks => l10n.offeringStatsWeeks(OfferingPeriod.weeks.count),
    OfferingPeriod.months => l10n.offeringStatsMonths,
    OfferingPeriod.years => l10n.offeringStatsYears,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.l, Space.m, Space.l, 0),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: PopupMenuButton<OfferingPeriod>(
          key: const ValueKey('offering-period'),
          initialValue: period,
          onSelected: onChanged,
          itemBuilder: (_) => [
            for (final p in OfferingPeriod.values) PopupMenuItem(value: p, child: Text(label(l10n, p))),
          ],
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.s),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label(l10n, period), style: AppText.headline),
                Icon(Symbols.expand_more_rounded, color: c.accent),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A bar a week, month or year, from its first day, as tall as its total against the biggest.
class _Bars extends StatelessWidget {
  const _Bars({required this.period, required this.buckets, required this.currency});

  final OfferingPeriod period;
  final List<OfferingBucket> buckets;
  final OfferingCurrency currency;

  static const _tallest = 120.0;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final biggest = buckets.fold<int>(0, (a, w) => w.total > a ? w.total : a);
    return Padding(
      padding: const EdgeInsets.all(Space.m),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final w in buckets)
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(w.total == 0 ? '' : currency.format(w.total), style: AppText.caption),
                  ),
                  const SizedBox(height: Space.xs),
                  Container(
                    key: ValueKey('offering-bar-${w.start.key}'),
                    height: biggest == 0 ? 2 : (_tallest * w.total / biggest).clamp(2, _tallest),
                    margin: const EdgeInsets.symmetric(horizontal: Space.xs),
                    decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(Radii.s)),
                  ),
                  const SizedBox(height: Space.xs),
                  Text(
                    switch (period) {
                      OfferingPeriod.weeks => DateFormat.Md().format(w.start.midnight),
                      OfferingPeriod.months => DateFormat.M().format(w.start.midnight),
                      OfferingPeriod.years => DateFormat.y().format(w.start.midnight),
                    },
                    style: AppText.caption.copyWith(color: c.secondaryLabel),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
