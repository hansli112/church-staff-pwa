import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/languages.dart';
import '../../domain/day.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../domain/offering.dart';
import '../../l10n/app_localizations.dart';
import '../../state/offering.dart';
import '../../state/providers.dart';
import '../common/saving_indicator.dart';
import '../rosters/format.dart';
import 'fillers_sheet.dart';
import 'offering_fill.dart';
import 'service_staff.dart' show savedOrSaid;
import 'unread_page.dart';

/// What a meeting's row says of its 奉獻: the amount for who see it, else
/// only whether it is filled in; nothing while the amounts are being read.
String? offeringValue(
  L10n l10n,
  OfferingFilled? filled, {
  required AsyncValue<Map<Day, OfferingDay>>? amounts,
  required Day day,
  required OfferingCurrency currency,
}) {
  final amount = amounts?.value?[day];
  if (amount != null) return amount.none ? l10n.offeringNone : currency.format(amount.total, symbol: true);
  if (filled == null) return l10n.offeringUnfilled;
  if (filled.none) return l10n.offeringNone;
  return amounts != null && amounts.isLoading ? null : l10n.offeringFilled;
}

/// 主日崇拜的奉獻, from the ⓘ of 奉獻統計's row, for who see its amounts, as a
/// group's 人數 page is of its 人數: who fills it in, its meetings of the
/// last 12 weeks, newest first, and a day further back (補填).
class ServiceOfferingScreen extends ConsumerWidget {
  const ServiceOfferingScreen({super.key, required this.serviceId});

  final String serviceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final on = ref.watch(churchProvider.select((c) => c.value?.offeringSince != null));
    final service = ref.watch(servicesProvider).value?.byId(serviceId);
    if (!on || service == null || !ref.watch(seesOfferingOfProvider(serviceId))) {
      return unreadPage(context, ref, [churchProvider, meProvider, servicesProvider, offeringSettingsProvider]);
    }
    final key = ServiceGroup(serviceId).key;
    final from = ref.watch(offeringFromProvider(serviceId));
    final days = ref.watch(offeringMeetingsProvider(serviceId));
    if (days == null) {
      return unreadPage(
        context,
        ref,
        [offeringFilledProvider((key, from))],
        title: Text(l10n.offeringOf(service.name)),
      );
    }
    final today = ref.watch(todayProvider);
    final filled = ref.watch(offeringFilledDaysProvider(serviceId)).value ?? const {};
    final amounts = ref.watch(offeringAmountsProvider(serviceId));
    final currency =
        ref.watch(offeringSettingsProvider).value?.currency ??
        OfferingCurrency.forLanguage(AppLanguage.shownIn(context));
    // Who fills it in, and the 同工 they are named by: null until read, or
    // when they cannot be, 財務 not reading the 同工. Set only once both are,
    // not to save over whom it does not know of.
    final uids = _known(ref.watch(offeringFillersProvider(key)));
    final namesPeople = ref.watch(readsMembersProvider);
    final people = _known(ref.watch(membersProvider));
    final fillers = uids == null || people == null || !namesPeople
        ? null
        : [for (final uid in uids) ?people.where((m) => m.uid == uid).firstOrNull];
    final failed = failedRead(ref, [offeringFillersProvider(key), membersProvider]);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.offeringOf(service.name)), actions: const [SavingIndicator()]),
      body: ListView(
        padding: const EdgeInsets.only(bottom: Space.xl),
        children: [
          ListSection(
            children: [
              ListRow(
                title: l10n.attendanceFillers,
                value: switch ((uids, fillers)) {
                  ([], _) || (_, []) => l10n.meetsNotSet,
                  (_, final fillers?) => fillers.map((m) => m.name).join(l10n.listSeparator),
                  (final uids?, null) when !namesPeople => l10n.attendanceCount(uids.length),
                  _ => null,
                },
                chevron: fillers != null,
                onTap: fillers == null
                    ? null
                    : () => _pickFillers(context, ref, service, [for (final m in fillers) m.uid]),
              ),
            ],
          ),
          if (failed != null) ErrorRetry(message: l10n.loadFailed, onRetry: () => ref.invalidate(failed)),
          ListSection(
            children: [
              for (final day in days)
                ListRow(
                  title: dayLabel(l10n, day, today),
                  dimmed: filled[day]?.none ?? false,
                  value: offeringValue(l10n, filled[day], amounts: amounts, day: day, currency: currency),
                  onTap: () => fillOffering(context, ref, service, day),
                ),
              ListRow(
                title: l10n.attendanceOtherDay,
                leading: const Icon(Symbols.edit_calendar_rounded),
                onTap: () => _otherDay(context, ref, service, today),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// What [v] was read to be; null while it is not, or could not be.
  static T? _known<T extends Object>(AsyncValue<T> v) => v.hasError || v.isReloading ? null : v.value;

  /// 負責回報: only by name. Not by 服事項目, which would let the amounts be
  /// read by whoever the roster names.
  Future<void> _pickFillers(BuildContext context, WidgetRef ref, Service service, List<String> fillers) async {
    final picked = await showAppSheet<Fillers>(
      context,
      expand: true,
      builder: (_) => FillersSheet(
        group: ServiceGroup(service.id),
        name: service.name,
        picked: fillers,
        most: Limits.offeringFillers,
        accountsOnly: true,
      ),
    );
    if (picked == null || listEquals(picked.people, fillers) || !context.mounted) return;
    await savedOrSaid(context, ref.churchData.offering.saveFillers(ServiceGroup(service.id).key, picked.people));
  }

  /// 新增一次聚會: a day picked, back to a year ago, then 填寫奉獻 for it.
  Future<void> _otherDay(BuildContext context, WidgetRef ref, Service service, Day today) async {
    final picked = await pickDay(
      context,
      title: L10n.of(context).attendanceOtherDay,
      initial: today.midnight,
      first: today.addDays(-366).midnight,
      last: today.midnight,
    );
    if (picked == null || !context.mounted) return;
    await fillOffering(context, ref, service, Day(picked.year, picked.month, picked.day));
  }
}
