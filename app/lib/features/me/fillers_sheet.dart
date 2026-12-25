import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../domain/name_order.dart';
import '../../domain/text.dart' show matchesSearch;
import '../../l10n/app_localizations.dart';
import '../../state/providers.dart';

/// What 負責回報 holds: [people] by uid, a service's 服事項目 [duties], and
/// the 負責人 taken off it ([leadsOff]).
typedef Fillers = ({List<String> people, List<String> duties, List<String> leadsOff});

/// 負責回報: anyone in the church ticked, those without an account too,
/// besides [leads], who are ticked at first and can be taken off
/// ([leadsOff]): still seen and filled in by them, but not reminded.
/// A service's 服事項目 ([roles]) can be ticked too: whoever is on one that
/// day fills in that day's.
/// For 奉獻 there are neither [leads] nor [roles]: a 負責人 fills it in only
/// when named, and what may be filled in is no matter of a roster.
/// Who is asked comes first, the leads fixed in; then the group's 同工,
/// whom it asks most; anyone else by searching. With no 同工 to the group
/// (a 其他聚會), or too few people to search, everyone else is listed after.
class FillersSheet extends ConsumerStatefulWidget {
  const FillersSheet({
    super.key,
    required this.group,
    required this.name,
    required this.picked,
    this.leads = const [],
    this.leadsOff = const [],
    this.roles = const [],
    this.pickedRoles = const [],
    this.most = Limits.attendanceFillers,
    this.accountsOnly = false,
  });

  final ChurchGroup group;

  /// [group]'s.
  final String name;
  final List<Member> leads;
  final List<String> picked;
  final List<String> leadsOff;
  final List<String> roles;
  final List<String> pickedRoles;

  /// The most that may be ticked.
  final int most;

  /// Only those who can sign in.
  final bool accountsOnly;

  @override
  ConsumerState<FillersSheet> createState() => _FillersSheetState();
}

class _FillersSheetState extends ConsumerState<FillersSheet> {
  late final _picked = [...widget.picked];
  late final _pickedRoles = [...widget.pickedRoles];
  late final _leadsOff = [...widget.leadsOff];
  var _query = '';

  /// More than this many to pick from, and there is a search field.
  static const _searchFrom = 8;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final leads = {for (final m in widget.leads) m.uid};
    // Those without an account too (#112): asked once they join.
    final people = widget.accountsOnly ? ref.watch(membersProvider).value : ref.watch(staffProvider).value?.all;
    final everyone = [
      for (final m in people ?? const <Member>[])
        if (!leads.contains(m.uid)) m,
    ]..sort((a, b) => compareNames(a.name, b.name));
    final searches = everyone.length > _searchFrom;
    final staff = [
      for (final m in everyone)
        if (!widget.picked.contains(m.uid) && m.isIn(widget.group)) m,
    ];
    // Everyone else is listed too with too few to search, or no 同工 to list.
    final others = searches && staff.isNotEmpty
        ? const <Member>[]
        : [
            for (final m in everyone)
              if (!widget.picked.contains(m.uid) && !staff.contains(m)) m,
          ];
    // Asked when it opened, or ticked from a search: they stay, ticked or not.
    final asked = [
      for (final m in everyone)
        if (widget.picked.contains(m.uid) || _picked.contains(m.uid) && !staff.contains(m) && !others.contains(m)) m,
    ];
    final found = [
      for (final m in everyone)
        if (matchesSearch(m.name, _query)) m,
    ];
    final full = _picked.length >= widget.most;
    final rolesFull = _pickedRoles.length >= Limits.attendanceFillerDuties;
    Widget row(Member m) => ListRow(
      title: m.name,
      // A lead not ticked at first ([FillersSheet.leads]) is said to be one.
      value: m.remindedAttendance.contains(widget.group.key) ? _leadOf(l10n, m) : null,
      selected: _picked.contains(m.uid),
      onTap: !_picked.contains(m.uid) && full
          ? null
          : () => setState(() => _picked.contains(m.uid) ? _picked.remove(m.uid) : _picked.add(m.uid)),
    );
    return UnsavedChanges(
      changed: () =>
          !listEquals(_picked, widget.picked) ||
          !listEquals(_pickedRoles, widget.pickedRoles) ||
          !listEquals(_leadsOff, widget.leadsOff),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetBar(
              title: l10n.attendanceFillers,
              actions: [
                SecondaryButton(
                  label: l10n.done,
                  onPressed: () => Navigator.pop<Fillers>(context, (
                    people: _picked,
                    duties: _pickedRoles,
                    // Only of those who lead it now; with none listed (the member
                    // list not loaded yet) none can be told apart from gone: kept.
                    leadsOff: [
                      for (final u in _leadsOff)
                        if (leads.isEmpty || leads.contains(u)) u,
                    ],
                  )),
                ),
              ],
            ),
            if (searches)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.m),
                child: SearchField(hint: l10n.searchMembers, onChanged: (q) => setState(() => _query = q.trim())),
              ),
            Expanded(
              child: ListView(
                children: [
                  if (_query.isNotEmpty)
                    ListSection(children: [for (final m in found) row(m)])
                  else ...[
                    if (widget.leads.isNotEmpty || asked.isNotEmpty)
                      ListSection(
                        children: [
                          for (final m in widget.leads)
                            ListRow(
                              title: m.name,
                              value: _leadOf(l10n, m),
                              selected: !_leadsOff.contains(m.uid),
                              onTap: () => setState(
                                () => _leadsOff.contains(m.uid) ? _leadsOff.remove(m.uid) : _leadsOff.add(m.uid),
                              ),
                            ),
                          for (final m in asked) row(m),
                        ],
                      ),
                    if (widget.roles.isNotEmpty)
                      ListSection(
                        header: l10n.templateDuties,
                        children: [
                          for (final role in widget.roles)
                            ListRow(
                              title: role,
                              selected: _pickedRoles.contains(role),
                              onTap: !_pickedRoles.contains(role) && rolesFull
                                  ? null
                                  : () => setState(
                                      () => _pickedRoles.contains(role)
                                          ? _pickedRoles.remove(role)
                                          : _pickedRoles.add(role),
                                    ),
                            ),
                        ],
                      ),
                    if (staff.isNotEmpty)
                      ListSection(
                        header: l10n.groupStaffTitle(widget.name),
                        children: [for (final m in staff) row(m)],
                      ),
                    if (others.isNotEmpty) ListSection(children: [for (final m in others) row(m)]),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _leadOf(L10n l10n, Member m) =>
      m.identities.any((i) => i is SmallGroupLead) ? l10n.identitySmallGroupLead : l10n.identityLead;
}
