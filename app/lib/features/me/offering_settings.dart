import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/design/components.dart';
import '../../core/languages.dart';
import '../../data/backend.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../domain/offering.dart';
import '../../l10n/app_localizations.dart';
import '../../state/church_writes.dart';
import '../../state/offering.dart';
import '../../state/providers.dart';
import '../rosters/future_changes.dart';
import 'service_staff.dart' show savedOrSaid;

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
          (read) => read(churchWritesProvider).removeOfferingType(t.id),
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
