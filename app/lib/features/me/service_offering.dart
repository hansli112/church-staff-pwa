import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/languages.dart';
import '../../domain/attendance_week.dart' show pausesTurned;
import '../../domain/day.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../domain/offering.dart';
import '../../l10n/app_localizations.dart';
import '../../state/offering.dart';
import '../../state/providers.dart';
import '../../state/read.dart';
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

/// Whether a service's own 奉獻統計, off for [pauses], is on [today].
bool _on(List<AttendancePause> pauses, Day today) => !pauses.any((p) => p.covers(today));

/// 奉獻 on a 聚會's page (#282), for who see its amounts: its latest
/// meeting's (today's once filled in), or 未開啟 while its own 奉獻統計 is
/// off, opening its page, where it is turned on again. None with 奉獻統計
/// off, or until read.
ListRow? serviceOfferingRow(BuildContext context, WidgetRef ref, Service service) {
  final l10n = L10n.of(context);
  final on = ref.watch(churchProvider.select((c) => c.value?.offeringSince != null));
  if (!on || !ref.watch(seesOfferingOfProvider(service.id))) return null;
  final pauses = ref.watch(offeringPausesProvider(ServiceGroup(service.id).key)).value;
  final days = ref.watch(offeringMeetingsProvider(service.id));
  if (pauses == null || days == null) return null;
  final today = ref.watch(todayProvider);
  final filled = ref.watch(offeringFilledDaysProvider(service.id)).value ?? const {};
  final asked = _on(pauses, today);
  final latest = asked ? days.where((d) => d != today || filled.containsKey(d)).firstOrNull : null;
  return ListRow(
    title: l10n.offeringRow,
    value: !asked
        ? l10n.attendanceOff
        : latest == null
        ? null
        : offeringValue(
            l10n,
            filled[latest],
            amounts: ref.watch(offeringAmountsProvider(service.id)),
            day: latest,
            currency:
                ref.watch(offeringSettingsProvider).value?.currency ??
                OfferingCurrency.forLanguage(AppLanguage.shownIn(context)),
          ),
    subtitle: latest == null ? null : dayLabel(l10n, latest, today),
    onTap: () => context.push('/me/offering/service/${service.id}'),
  );
}

/// Opens 填寫奉獻 for [fill]'s meeting on [day], from a reminder's link
/// (`/me/offering?fill=service:sunday&day=2026-11-01`, functions/src/offering.ts
/// offeringLink), once it is read; for who may fill that day in.
class OfferingFillFromLink extends ConsumerStatefulWidget {
  const OfferingFillFromLink({super.key, required this.fill, required this.day, required this.child});

  final String? fill;
  final String? day;
  final Widget child;

  @override
  ConsumerState<OfferingFillFromLink> createState() => _OfferingFillFromLinkState();
}

class _OfferingFillFromLinkState extends ConsumerState<OfferingFillFromLink> {
  /// The link last opened, so a rebuild opens it once.
  String? _opened;

  @override
  Widget build(BuildContext context) {
    final group = ChurchGroup.parse(widget.fill ?? '');
    final day = Day.tryParse(widget.day);
    final link = '${widget.fill} ${widget.day}';
    if (group is! ServiceGroup || day == null) {
      _opened = null;
    } else if (_opened != link) {
      if (_mayFill(group.id, day) case (:final service)) {
        _opened = link;
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!mounted) return;
          if (service != null) await fillOffering(context, ref, service, day);
          // Off the address once done with: the same link again, from another
          // reminder, opens it again, and one I may not fill in never comes
          // up by itself later.
          if (context.mounted) context.go('/me/offering');
        });
      }
    }
    return widget.child;
  }

  /// Null until all 填寫奉獻 takes is read; then service [id] if I may fill
  /// [day] in, else no service. Read, not merely there: just switched church,
  /// each still holds the last one's, under the same service ids.
  ({Service? service})? _mayFill(String id, Day day) {
    T? read<T>(AsyncValue<T> v) => isRead(v) ? v.value : null;
    const no = (service: null);
    final church = ref.watch(churchProvider);
    final services = ref.watch(servicesProvider);
    final settings = ref.watch(offeringSettingsProvider);
    final me = ref.watch(meProvider);
    final fillers = ref.watch(offeringFillersProvider(ServiceGroup(id).key));
    if (![church, services, settings, me, fillers].every(isRead)) return null;
    final service = read(services)?.byId(id);
    final access = read(settings)?.access;
    final member = read(me);
    if (read(church)?.offeringSince == null || service == null || access == null || member == null) return no;
    if (ref.watch(seesOfferingOfProvider(id))) {
      // What is there for the day is filled in from it.
      return isRead(ref.watch(offeringAmountsProvider(id))) ? (service: service) : null;
    }
    if (!member.writesOffering(access, id, read(fillers) ?? const [])) return no;
    final filled = ref.watch(offeringFilledDaysProvider(id));
    if (!isRead(filled)) return null;
    final done = filled.value;
    final may =
        done != null &&
        mayChangeOffering(
          sees: false,
          today: ref.watch(todayProvider),
          day: day,
          wasBy: done[day]?.by,
          uid: member.uid,
        );
    return may ? (service: service) : no;
  }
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
        [offeringFilledProvider((key, from)), offeringPausesProvider(key)],
        title: Text(l10n.offeringOf(service.name)),
      );
    }
    final today = ref.watch(todayProvider);
    // Read, or [days] would be null.
    final pauses = ref.watch(offeringPausesProvider(key)).value!;
    final filled = ref.watch(offeringFilledDaysProvider(serviceId)).value ?? const {};
    final amounts = ref.watch(offeringAmountsProvider(serviceId));
    final currency =
        ref.watch(offeringSettingsProvider).value?.currency ??
        OfferingCurrency.forLanguage(AppLanguage.shownIn(context));
    // Who fills it in, and the 同工 they are named by: null until read, or
    // when they cannot be, 財務 not reading the 同工. Set only once both are.
    // One no 同工 is found for is not named, but saved as it was.
    final uids = _known(ref.watch(offeringFillersProvider(key)));
    final namesPeople = ref.watch(readsMembersProvider);
    final people = _known(ref.watch(membersProvider));
    final fillers = uids == null || people == null || !namesPeople
        ? null
        : [for (final uid in uids) ?people.where((m) => m.uid == uid).firstOrNull];
    final failed = failedRead(ref, [offeringFillersProvider(key), membersProvider], evenIfRead: true);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.offeringOf(service.name)), actions: const [SavingIndicator()]),
      body: ListView(
        padding: const EdgeInsets.only(bottom: Space.xl),
        children: [
          ListSection(
            children: [
              // This meeting's own (#282), as a group's 人數統計 is turned:
              // off, it asks for nothing; its days can still be filled in.
              if (ref.watch(switchesOfferingProvider(serviceId)))
                SwitchRow(
                  title: l10n.offering,
                  value: _on(pauses, today),
                  onChanged: (on) => savedOrSaid(
                    context,
                    ref.churchData.offering.savePauses(
                      key,
                      pausesTurned(
                        pauses,
                        on: on,
                        today: today,
                      ),
                    ),
                  ),
                ),
              ListRow(
                title: l10n.attendanceFillers,
                value: switch ((uids, fillers)) {
                  ([], _) || (_, []) => l10n.meetsNotSet,
                  (_, final fillers?) => fillers.map((m) => m.name).join(l10n.listSeparator),
                  (final uids?, null) when !namesPeople => l10n.attendanceCount(uids.length),
                  _ => null,
                },
                chevron: fillers != null,
                onTap: uids == null || fillers == null ? null : () => _pickFillers(context, ref, service, uids),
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
