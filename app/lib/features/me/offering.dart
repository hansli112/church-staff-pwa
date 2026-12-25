import 'dart:convert';
import 'dart:math' as math;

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
import '../../state/church_writes.dart';
import '../../state/export.dart';
import '../../state/offering.dart';
import '../../state/providers.dart';
import '../common/errors.dart';
import '../rosters/format.dart';
import '../rosters/future_changes.dart';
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
                  if (ref.watch(seesOfferingOfProvider(service.id))) _Fillers(service: service),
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
  const _Fillers({required this.service});

  final Service service;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
    final sees = ref.watch(seesOfferingOfProvider(service.id));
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
  final sees = ref.read(seesOfferingOfProvider(service.id));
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
  const OfferingDueCard(this.due, {super.key});

  /// What is waiting, not empty.
  final List<OfferingDue> due;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final today = ref.watch(todayProvider);
    final settings = ref.watch(offeringSettingsProvider).value;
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

  /// Whether saving would keep something else than it had: an amount typed
  /// another way (1000 for 1,000) is the same.
  bool get _changed {
    final was = widget.was;
    return _none != (was?.none ?? false) ||
        _confirmedBy.text.trim() != (was?.confirmedBy ?? '') ||
        !_none &&
            _fields.entries.any((e) {
              final text = e.value.text.trim();
              final had = was?.amounts[e.key];
              return text.isEmpty ? had != null : widget.currency.parse(text) != had || had == null;
            });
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
    return UnsavedChanges(
      changed: () => _changed,
      child: SafeArea(
        // The list ends at the keyboard, so a field tapped scrolls out from under it.
        child: Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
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
                  padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.m),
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
                        buildCounter: nearLimitCounter,
                        decoration: InputDecoration(labelText: l10n.offeringConfirmedBy),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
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
        onPressed: () => saveWithUndo(
          context,
          l10n.deletedName(t.name),
          (read) =>
              read(churchWritesProvider).removeOfferingType(read(offeringSettingsProvider).value ?? settings, t.id),
          undoError: (e) => e is CloudException && e.code == CloudErrorCode.conflict
              ? l10n.offeringTypesFull(Limits.offeringCategories)
              : null,
        ),
      ),
    );
    final addRow = ListRow(
      leading: const Icon(Symbols.add_rounded),
      title: l10n.offeringAddType,
      chevron: false,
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
    final types = [
      for (final t in settings?.categories ?? const <OfferingCategory>[])
        // A type taken away shows while it has something counted.
        if (!t.removed || (stats?.byType[t.id] ?? 0) > 0) t,
    ];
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
                  children: [
                    _Bars(key: ValueKey(_period), period: _period, buckets: stats.buckets, currency: currency),
                  ],
                ),
                ListSection(
                  children: [
                    ListRow(title: l10n.offeringTotal, value: currency.format(stats.total, symbol: true)),
                  ],
                ),
                if (types.isNotEmpty)
                  ListSection(
                    header: l10n.offeringTypes,
                    children: [
                      for (final t in types)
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

/// A bar a week, month or year, as tall as its total against the biggest,
/// each with its amount over it. Where those do not all fit (twelve months,
/// large text), one bar's is written whole above them instead: the latest's,
/// or the one tapped or drawn across, as in 平台後台's daily bars.
class _Bars extends StatefulWidget {
  const _Bars({super.key, required this.period, required this.buckets, required this.currency});

  final OfferingPeriod period;
  final List<OfferingBucket> buckets;
  final OfferingCurrency currency;

  @override
  State<_Bars> createState() => _BarsState();
}

class _BarsState extends State<_Bars> {
  static const _tallest = 120.0;

  /// Between two labels side by side.
  static const _apart = 4.0;

  int? _picked;

  /// Under a bar: its first day, its month or its year.
  String _tick(OfferingBucket b) => switch (widget.period) {
    OfferingPeriod.weeks => DateFormat.Md().format(b.start.midnight),
    OfferingPeriod.months => DateFormat.M().format(b.start.midnight),
    OfferingPeriod.years => DateFormat.y().format(b.start.midnight),
  };

  /// All of when a bar is: 9月28日–10月4日, 2026年10月, 2026年.
  String _when(OfferingBucket b) => switch (widget.period) {
    OfferingPeriod.weeks =>
      '${DateFormat.MMMd().format(b.start.midnight)}–${DateFormat.MMMd().format(b.start.addDays(6).midnight)}',
    OfferingPeriod.months => DateFormat.yMMM().format(b.start.midnight),
    OfferingPeriod.years => DateFormat.y().format(b.start.midnight),
  };

  static Size _size(BuildContext context, String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: DefaultTextStyle.of(context).style.merge(style)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    try {
      return painter.size;
    } finally {
      painter.dispose();
    }
  }

  /// Where the ticks go, by bar: under its middle, or as far in as the edge
  /// has it; every one, or every second, third… back from the latest, as
  /// many as stand apart.
  static Map<int, double> _ticksAt(List<double> widths, double width) {
    final slot = width / widths.length;
    double left(int i) => math.max(0, math.min(slot * (i + 0.5) - widths[i] / 2, width - widths[i]));
    for (var step = 1; ; step++) {
      final at = {for (var i = widths.length - 1; i >= 0; i -= step) i: left(i)};
      final shown = at.keys.toList();
      final apart = [
        for (var k = 1; k < shown.length; k++) at[shown[k - 1]]! - at[shown[k]]! - widths[shown[k]],
      ].every((gap) => gap >= _apart);
      if (apart) return at;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final buckets = widget.buckets;
    final currency = widget.currency;
    final biggest = buckets.fold<int>(0, (a, w) => w.total > a ? w.total : a);
    final tallest = biggest == 0 ? 2.0 : _tallest;
    final tickStyle = AppText.caption.copyWith(color: c.secondaryLabel);
    return Padding(
      key: const ValueKey('offering-chart'),
      padding: const EdgeInsets.all(Space.m),
      child: LayoutBuilder(
        builder: (context, box) {
          final slot = box.maxWidth / buckets.length;
          final over = [for (final b in buckets) b.total == 0 ? '' : currency.format(b.total)];
          final each = over.every((text) => _size(context, text, AppText.caption).width + _apart <= slot);
          final shown = _picked ?? buckets.length - 1;
          final ticks = [for (final b in buckets) _tick(b)];
          final sizes = [for (final t in ticks) _size(context, t, tickStyle)];
          final ticksAt = _ticksAt([for (final s in sizes) s.width], box.maxWidth);
          final line = sizes.fold<double>(0, (a, s) => math.max(a, s.height));

          void pick(int i) => setState(() => _picked = i);
          void pickAt(Offset at) => pick((at.dx / slot).floor().clamp(0, buckets.length - 1));

          Widget bar(int i) => Semantics(
            container: true,
            label: _when(buckets[i]),
            value: currency.format(buckets[i].total, symbol: true),
            selected: each ? null : i == shown,
            onTap: each ? null : () => pick(i),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (each) ...[
                  ExcludeSemantics(child: Text(over[i], style: AppText.caption, maxLines: 1, softWrap: false)),
                  const SizedBox(height: Space.xs),
                ],
                Container(
                  key: ValueKey('offering-bar-${buckets[i].start.key}'),
                  height: biggest == 0 ? tallest : (tallest * buckets[i].total / biggest).clamp(2, tallest),
                  margin: const EdgeInsets.symmetric(horizontal: Space.xs),
                  decoration: BoxDecoration(
                    color: each || i == shown ? c.accent : c.accent.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(Radii.s),
                  ),
                ),
              ],
            ),
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!each) ...[
                // Each bar says the same of itself.
                ExcludeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (text, style) in [
                        (_when(buckets[shown]), AppText.footnote.copyWith(color: c.secondaryLabel)),
                        (currency.format(buckets[shown].total, symbol: true), AppText.headline),
                      ])
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(text, style: style, maxLines: 1),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: Space.m),
              ],
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTapDown: each ? null : (e) => pickAt(e.localPosition),
                onHorizontalDragStart: each ? null : (e) => pickAt(e.localPosition),
                onHorizontalDragUpdate: each ? null : (e) => pickAt(e.localPosition),
                child: SizedBox(
                  height: tallest + (each ? line + Space.xs : 0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [for (var i = 0; i < buckets.length; i++) Expanded(child: bar(i))],
                  ),
                ),
              ),
              const SizedBox(height: Space.xs),
              ExcludeSemantics(
                child: SizedBox(
                  height: line,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (final MapEntry(key: i, value: left) in ticksAt.entries)
                        Positioned(
                          left: left,
                          top: 0,
                          child: Text(ticks[i], style: tickStyle, maxLines: 1, softWrap: false),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
