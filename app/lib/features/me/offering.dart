import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:go_router/go_router.dart';

import '../../core/design/components.dart';
import '../../core/design/swipe_pager.dart';
import '../../core/design/tokens.dart';
import '../../core/languages.dart';
import '../../data/backend.dart';
import '../../domain/day.dart';
import '../../domain/export.dart';
import '../../domain/models.dart';
import '../../domain/offering.dart';
import '../../l10n/app_localizations.dart';
import '../../state/export.dart';
import '../../state/offering.dart';
import '../../state/offering_actions.dart';
import '../../state/providers.dart';
import '../common/errors.dart';
import '../common/saving_indicator.dart';
import '../rosters/format.dart';
import 'offering_fill.dart';
import 'service_offering.dart';
import 'service_staff.dart' show savedOrSaid;
import 'unread_page.dart';
import 'week_bar.dart';

/// 奉獻統計 (#135), from 設定, a week at a time as 人數統計 is (2026-12-25):
/// what each service's meetings were given, 未填 first, with one 提醒 for
/// them all. Who sees a service's amounts (Member.seesOffering) sees them in
/// its row, and has the ⓘ to its own page, 統計, 奉獻設定 and 匯出; 行政 not
/// let to, only 已填 or 未填; a filler, only hers of the last 7 days. An
/// admin turns it on here.
class OfferingScreen extends ConsumerStatefulWidget {
  const OfferingScreen({super.key});

  @override
  ConsumerState<OfferingScreen> createState() => _OfferingScreenState();
}

class _OfferingScreenState extends ConsumerState<OfferingScreen> {
  /// The Sunday of the week turned to; null for the one it opens on.
  Day? _sunday;

  bool _exporting = false;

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

  /// 填寫其他日期, from the week [shown]: one of [services], a day, its
  /// 填寫奉獻; then that day's week.
  Future<void> _fillOtherDay(List<Service> services, Day shown) async {
    final l10n = L10n.of(context);
    final service = await pickIfMany(context, title: l10n.attendanceOtherDay, options: services, label: (s) => s.name);
    if (service == null || !mounted) return;
    final today = ref.read(todayProvider);
    final day = await pickPastDay(context, title: service.name, today: today);
    if (day == null || !mounted) return;
    final turning = turningTo(
      day,
      shown: shown,
      today: today,
      turned: () => _sunday,
      turn: (sunday) => setState(() => _sunday = sunday),
    );
    await fillOffering(
      context,
      ref,
      service,
      day,
      sayDay: turning.sayDay,
      onSaving: turning.onSaving,
      onFailed: turning.onFailed,
    );
  }

  /// What a service's rows are made of and could not be read, all of them.
  List<ProviderBase<AsyncValue<Object?>>> _failed() => [
    for (final s in ref.watch(offeringServicesProvider))
      if ((ServiceGroup(s.id).key, ref.watch(offeringFromProvider(s.id))) case final of) ...[
        ?failedRead(ref, [offeringFilledProvider(of)]),
        ?failedRead(ref, [offeringPausesProvider(of.$1)]),
        if (ref.watch(seesOfferingOfProvider(s.id))) ?failedRead(ref, [offeringDaysProvider(of)]),
      ],
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final church = ref.watch(churchProvider).value;
    final admin = ref.watch(meProvider).value?.isAdmin ?? false;
    final on = church?.offeringSince != null;
    final sees = ref.watch(seesOfferingProvider);
    final today = ref.watch(todayProvider);
    final range = ref.watch(offeringWeeksProvider);
    final sunday = _sunday ?? range?.opens;
    final failed = on ? _failed() : const <ProviderBase<AsyncValue<Object?>>>[];
    // Whose amounts I see: whose other days I fill in.
    final others = [
      for (final s in ref.watch(offeringServicesProvider))
        if (ref.watch(seesOfferingOfProvider(s.id))) s,
    ];
    final otherDay = others.isEmpty || sunday == null ? null : () => _fillOtherDay(others, sunday);
    final nothingYet =
        otherDay != null &&
        failed.isEmpty &&
        range != null &&
        justTurnedOn(
          range.first,
          range.last,
          nothingListed: ref.watch(offeringWeekProvider(range.last))?.rows.isEmpty,
        );
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.offering),
        actions: savingActions([
          if (on && sees)
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.5,
              child: TextButton(
                onPressed: _exporting ? null : _export,
                child: Text(l10n.offeringExport),
              ),
            ),
        ]),
      ),
      body: church == null
          ? switch (failedRead(ref, [churchProvider])) {
              final failed? => ErrorRetry(message: l10n.loadFailed, onRetry: () => ref.invalidate(failed)),
              null => const SizedBox.shrink(),
            }
          : ListView(
              padding: const EdgeInsets.only(bottom: Space.xl),
              children: [
                if (on && (admin || sees))
                  ListSection(
                    children: [
                      if (sees) ListRow(title: l10n.offeringStats, onTap: () => context.push('/me/offering/stats')),
                      ListRow(title: l10n.offeringSettings, onTap: () => context.push('/me/offering/settings')),
                    ],
                  ),
                if (range != null && sunday != null) ...[
                  WeekBar(
                    sunday: sunday,
                    today: today,
                    onShift: (by) => setState(() => _sunday = sunday.addDays(7 * by)),
                    earlier: sunday.isAfter(range.first),
                    later: sunday.isBefore(range.last),
                  ),
                  SwipePager<Day>(
                    page: sunday,
                    step: (sunday, by) {
                      final to = sunday.addDays(7 * by);
                      return to.isBefore(range.first) || to.isAfter(range.last) ? null : to;
                    },
                    onChanged: (sunday) => setState(() => _sunday = sunday),
                    // Its own Consumer: the week beside, as it turns, read here.
                    builder: (context, sunday) => Consumer(
                      builder: (context, ref, _) => switch (ref.watch(offeringWeekProvider(sunday))) {
                        final week? => _week(
                          context,
                          ref,
                          week,
                          whole: failed.isEmpty,
                          onNothingYet: nothingYet ? otherDay : null,
                        ),
                        null => const SizedBox.shrink(),
                      },
                    ),
                  ),
                ],
                if (failed.isNotEmpty)
                  ErrorRetry(message: l10n.loadFailed, onRetry: () => failed.forEach(ref.invalidate)),
                if (on && range != null && !nothingYet)
                  if (otherDay != null) OtherDayRow(onTap: otherDay),
                // Set once, so below the week: with it off, alone on the page.
                if (admin)
                  ListSection(
                    footer: l10n.offeringSub,
                    children: [
                      SwitchRow(
                        title: l10n.offering,
                        value: on,
                        onChanged: (on) async {
                          await savedOrSaid(
                            context,
                            ref.churchData.save(ChurchFields(offeringSince: (on ? weekOf(today) : null,))),
                          );
                        },
                      ),
                    ],
                  ),
              ],
            ),
    );
  }

  /// [week]'s part of the page, turned with ‹ › or a swipe: what is 未填 and
  /// 提醒, then its meetings. Not [whole] with a service that could not be
  /// read: not said to be 都填好了, nor to have none.
  Widget _week(
    BuildContext context,
    WidgetRef ref,
    OfferingWeek week, {
    required bool whole,
    required VoidCallback? onNothingYet,
  }) {
    final l10n = L10n.of(context);
    final unassigned = _unassigned(ref, week);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (week.rows.any((r) => r.oversees) && (whole || week.missing > 0))
          WeekMissing(
            missing: week.missing,
            waiting: week.waiting,
            setUp: unassigned.isEmpty
                ? null
                : () => setFillers(
                    context,
                    options: unassigned,
                    label: (s) => s.name,
                    page: (s) => '/me/offering/service/${s.id}',
                  ),
            remind: ref.watch(offeringRemindsProvider(week.sunday))
                ? () => ref.read(offeringActionsProvider).remind(week)
                : null,
            setupPage: (group) => switch (group) {
              // Not for one too far back: whoever is named could not fill it in.
              ServiceGroup(:final id)
                  when ref.read(seesOfferingOfProvider(id)) &&
                      week.rows.any(
                        (r) =>
                            r.service.id == id &&
                            r.filled == null &&
                            r.day != week.today &&
                            r.day.daysUntil(week.today) < offeringFillerDays,
                      ) =>
                '/me/offering/service/$id',
              _ => null,
            },
          ),
        if (week.rows.isNotEmpty)
          ListSection(children: [for (final r in week.rows) _row(context, ref, r, week)])
        else if (onNothingYet != null)
          NothingYet(onFill: onNothingYet)
        else if (whole)
          ListSection(children: [ListRow(title: l10n.attendanceNoDays, chevron: false)]),
      ],
    );
  }

  /// With nobody to report any of [week]'s 未填: those of them where I may
  /// set who does, and who is set could still fill the day in; else none.
  List<Service> _unassigned(WidgetRef ref, OfferingWeek week) {
    final missing = [
      for (final r in week.rows)
        if (r.filled == null && r.day != week.today) r,
    ];
    // Named, but gone from the church: nobody. Taken as here where the 同工
    // cannot be read.
    final members = ref.watch(membersProvider);
    final known = ref.watch(readsMembersProvider) && members.hasValue && !members.hasError;
    bool here(String uid) => !known || members.value!.any((m) => m.uid == uid);
    final nobody = missing.every(
      (r) => ref.watch(offeringFillersProvider(ServiceGroup(r.service.id).key)).value?.any(here) == false,
    );
    if (!nobody) return const [];
    return {
      for (final r in missing)
        if (ref.watch(seesOfferingOfProvider(r.service.id)) && r.day.daysUntil(week.today) < offeringFillerDays)
          r.service,
    }.toList();
  }

  Widget _row(BuildContext context, WidgetRef ref, OfferingRow r, OfferingWeek week) {
    final l10n = L10n.of(context);
    final sees = ref.watch(seesOfferingOfProvider(r.service.id));
    final changes = mayChangeOffering(
      sees: sees,
      today: week.today,
      day: r.day,
      wasBy: r.filled?.by,
      uid: ref.watch(uidProvider) ?? '',
    );
    final amounts = sees ? ref.watch(offeringAmountsProvider(r.service.id)) : null;
    void fillIn() {
      // Filled in, the week stays, though the page would open on another now.
      setState(() => _sunday = week.sunday);
      fillOffering(context, ref, r.service, r.day);
    }

    final button = changes && r.filled == null && amounts?.value?[r.day] == null
        ? FillButton(name: r.service.name, onPressed: fillIn)
        : null;
    return ListRow(
      title: r.service.name,
      subtitle: dayLabel(l10n, r.day, week.today),
      dimmed: r.filled?.none ?? false,
      tight: button != null,
      value: button != null
          ? null
          : offeringValue(
              l10n,
              r.filled,
              amounts: amounts,
              day: r.day,
              currency:
                  ref.watch(offeringSettingsProvider).value?.currency ??
                  OfferingCurrency.forLanguage(AppLanguage.shownIn(context)),
            ),
      // With ⓘ there is no ›, as on 人數統計: the row itself fills in.
      chevron: changes && !sees && button == null,
      action: button,
      trailing: sees
          ? RowInfoButton(
              label: l10n.attendanceInfoLabel(r.service.name),
              onPressed: () => context.push('/me/offering/service/${r.service.id}'),
            )
          : null,
      onTap: changes ? fillIn : null,
    );
  }
}
