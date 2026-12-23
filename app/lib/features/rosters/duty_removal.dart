/// Taking a 服事項目 off days already arranged (#126): the sheet asked on
/// deleting it in 設定, and 安排服事's 移除服事項目.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../domain/day.dart';
import '../../domain/models.dart';
import '../../domain/roster_edit.dart';
import '../../l10n/app_localizations.dart';
import '../../state/providers.dart';
import 'format.dart';

/// Who is on [duty] on [roster], as a row says it.
String _on(L10n l10n, Roster roster, String duty) {
  if (roster.noService) return l10n.noService;
  final people = roster.duties.where((d) => d.role == duty).firstOrNull?.people ?? const [];
  return people.isEmpty ? l10n.nobodyYet : people.join(l10n.listSeparator);
}

/// The red button under a sheet's list.
class _Confirm extends StatelessWidget {
  const _Confirm({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(Space.m),
    child: PrimaryButton(label: label, destructive: true, onPressed: onPressed),
  );
}

/// Deleting [duty], which [plan]'s days after today still have: whether to
/// take it off those too (the switch, on to begin with), or null for 取消.
Future<bool?> showDutyDeleteSheet(
  BuildContext context, {
  required String duty,
  required FutureRosterPlan plan,
  required Day today,
}) => showAppSheet<bool>(
  context,
  builder: (_) => _DutyDeleteSheet(duty: duty, plan: plan, today: today),
);

class _DutyDeleteSheet extends StatefulWidget {
  const _DutyDeleteSheet({required this.duty, required this.plan, required this.today});

  final String duty;
  final FutureRosterPlan plan;
  final Day today;

  @override
  State<_DutyDeleteSheet> createState() => _DutyDeleteSheetState();
}

class _DutyDeleteSheetState extends State<_DutyDeleteSheet> {
  bool _daysToo = true;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final days = widget.plan.before.values.nonNulls.toList();
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetBar(title: l10n.dutyRemoveTitle(widget.duty), actions: const []),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                ListSection(
                  footer: _daysToo ? l10n.dutyRemoveAheadFooter : l10n.dutyRemoveKeptFooter(widget.duty),
                  children: [
                    SwitchRow(
                      title: l10n.dutyRemoveAhead,
                      value: _daysToo,
                      onChanged: (on) => setState(() => _daysToo = on),
                    ),
                  ],
                ),
                if (_daysToo)
                  ListSection(
                    header: l10n.dutyRemoveFromCount(days.length),
                    children: [
                      for (final r in days)
                        ListRow(
                          title: dayLabel(l10n, r.day, widget.today),
                          value: _on(l10n, r, widget.duty),
                          chevron: false,
                        ),
                    ],
                  ),
              ],
            ),
          ),
          _Confirm(label: l10n.delete, onPressed: () => Navigator.pop(context, _daysToo)),
        ],
      ),
    );
  }
}

/// 移除服事項目 for [serviceType]: a duty on its saved days after today,
/// then which of those days; null for 取消.
Future<({String role, Set<String> ids})?> showRemoveDutySheet(
  BuildContext context, {
  required String serviceType,
}) => showAppSheet<({String role, Set<String> ids})>(
  context,
  expand: true,
  builder: (_) => _RemoveDutySheet(serviceType: serviceType),
);

class _RemoveDutySheet extends ConsumerStatefulWidget {
  const _RemoveDutySheet({required this.serviceType});

  final String serviceType;

  @override
  ConsumerState<_RemoveDutySheet> createState() => _RemoveDutySheetState();
}

class _RemoveDutySheetState extends ConsumerState<_RemoveDutySheet> {
  /// The duty picked; null while picking one.
  String? _role;

  /// The days unticked, by roster ID.
  final _kept = <String>{};

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(savedRostersProvider).value ?? const <Roster>[];
    final today = ref.watch(todayProvider);
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: switch (_role) {
          null => _duties(context, saved, today),
          final role => _days(context, role, saved, today),
        },
      ),
    );
  }

  List<Widget> _duties(BuildContext context, List<Roster> saved, Day today) {
    final l10n = L10n.of(context);
    final service = ref.watch(servicesProvider).value?.byId(widget.serviceType);
    final arranges = ref.watch(arrangesProvider(widget.serviceType));
    final ahead = service == null ? null : dutiesAhead(service: service, saved: saved, today: today);
    ListSection section(String header, List<({String role, int days})> duties) => ListSection(
      header: header,
      children: [
        for (final d in duties)
          ListRow(
            title: d.role,
            value: l10n.planRemoveDutyDays(d.days),
            chevron: true,
            onTap: () => setState(() {
              _role = d.role;
              _kept.clear();
            }),
          ),
      ],
    );
    final gone = [...?ahead?.gone.where((d) => arranges.has(d.role))];
    final set = [...?ahead?.set.where((d) => arranges.has(d.role))];
    return [
      SheetBar(title: l10n.planRemoveDuty, actions: const []),
      Expanded(
        child: gone.isEmpty && set.isEmpty
            ? EmptyState(message: l10n.planRemoveDutyNone)
            : ListView(
                children: [
                  if (gone.isNotEmpty) section(l10n.planRemoveDutyGone, gone),
                  if (set.isNotEmpty) section(l10n.planRemoveDutySet(service!.name), set),
                ],
              ),
      ),
    ];
  }

  List<Widget> _days(BuildContext context, String role, List<Roster> saved, Day today) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final days = planDutyRemoval(
      saved: saved,
      type: widget.serviceType,
      role: role,
      today: today,
    ).before.values.nonNulls.toList();
    final picked = {
      for (final r in days)
        if (!_kept.contains(r.id)) r.id,
    };
    final all = picked.length == days.length;
    return [
      SheetBar(
        title: l10n.planRemoveDutyTitle(role),
        leading: IconButton(
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          icon: const Icon(Symbols.chevron_left_rounded),
          onPressed: () => setState(() => _role = null),
        ),
        actions: [
          SecondaryButton(
            label: all ? l10n.selectNone : l10n.selectAll,
            onPressed: () => setState(() {
              _kept.clear();
              if (all) _kept.addAll([for (final r in days) r.id]);
            }),
          ),
        ],
      ),
      Expanded(
        child: ListView(
          children: [
            ListSection(
              header: l10n.planRemoveDutyHeader,
              footer: l10n.planRemoveDutyFooter,
              children: [
                for (final r in days)
                  Semantics(
                    selected: picked.contains(r.id),
                    child: ListRow(
                      title: dayLabel(l10n, r.day, today),
                      subtitle: _on(l10n, r, role),
                      leading: Icon(
                        picked.contains(r.id) ? Symbols.check_circle_rounded : Symbols.radio_button_unchecked_rounded,
                        fill: picked.contains(r.id) ? 1 : 0,
                        color: picked.contains(r.id) ? c.accent : c.tertiaryLabel,
                        size: 24,
                      ),
                      chevron: false,
                      onTap: () => setState(() => _kept.contains(r.id) ? _kept.remove(r.id) : _kept.add(r.id)),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      _Confirm(
        label: picked.isEmpty ? l10n.remove : l10n.planRemoveDutyFrom(picked.length),
        onPressed: picked.isEmpty ? null : () => Navigator.pop(context, (role: role, ids: picked)),
      ),
    ];
  }
}
