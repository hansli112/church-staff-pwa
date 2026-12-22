import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/design/components.dart';
import '../../domain/models.dart';
import '../../l10n/app_localizations.dart';
import '../../state/church_writes.dart';
import '../../state/providers.dart';
import '../common/church_toast.dart';
import '../common/errors.dart';
import '../common/labels.dart';

/// A member's 身分 (#82), on their page, for an admin: each by its name,
/// which says what it is, one more added from a short list of names, one
/// taken away with 復原. Only the church-wide ones are added here: a 負責人
/// or 小組長 on the page of what they lead (2026-11-23), listed here too.
///
/// An admin cannot take away what makes themself an admin (the rules
/// refuse it too), so that row offers no removal on their own page.
///
/// For a 同工 without an account ([IdentitySection.pending], #107) the same,
/// as the 身分 they get once they join: the church-wide three only, nothing
/// held yet, so any can be taken back.
class IdentitySection extends ConsumerWidget {
  const IdentitySection({super.key, required Member this.member, required this.self}) : pending = null;

  const IdentitySection.pending({
    super.key,
    required PendingMember this.pending,
  }) : member = null,
       self = false;

  final Member? member;
  final PendingMember? pending;
  final bool self;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final services = ref.watch(servicesProvider).value;
    final ministries = ref.watch(ministriesProvider).value;
    final groups = ref.watch(smallGroupsProvider).value;
    final smallGroups = groups ?? const <SmallGroupDetails>[];
    final held = member?.identities ?? pending!.identities;
    String label(Identity i) =>
        identityLabel(l10n, i, services: services, ministries: ministries, smallGroups: smallGroups);
    return ListSection(
      header: pending == null ? l10n.role : l10n.presetIdentities,
      children: [
        // Not one of a deleted service: it comes back with 復原.
        for (final i in held)
          if (identityStands(i, services: services, smallGroups: groups))
            ListRow(
              title: label(i),
              subtitle: i is PastorIdentity ? _shepherds(l10n, services) : null,
              chevron: false,
              // Taken away at once, with 復原 (docs/design-principles.md).
              trailing: _removable(i)
                  ? RowButton(
                      label: l10n.removeShort,
                      semanticsLabel: l10n.removeIdentityLabel(label(i)),
                      onPressed: () => _set(context, ref, [...held]..remove(i), l10n.identityRemoved(label(i))),
                    )
                  : null,
            ),
        ListRow(
          title: l10n.addIdentity,
          leading: const Icon(Symbols.add_rounded),
          chevron: false,
          onTap: () async {
            final added = await _pick(context, held);
            if (added != null && context.mounted) {
              await _set(context, ref, [...held, added], l10n.identityAdded(label(added)));
            }
          },
        ),
      ],
    );
  }

  /// Whether [i] may be taken away here: not, on their own page, the last
  /// thing that makes them an admin.
  bool _removable(Identity i) =>
      member == null || !self || member!.withIdentities([...member!.identities]..remove(i)).isAdmin;

  /// The services this 牧者 is shown leading ([shownAsPastor], or as its
  /// 負責人): 全教會 when every one the church has; null for none, or while
  /// they are not read.
  String? _shepherds(L10n l10n, ServiceSettings? services) {
    if (services == null) return null;
    final held = member?.identities ?? pending!.identities;
    final off = member?.pastorOff ?? pending!.pastorOff;
    final led = [
      for (final s in services.services)
        if ((member?.leadTypes.contains(s.id) ?? false) || shownAsPastor(held, off, s.id)) s.name,
    ];
    if (led.isEmpty) return null;
    return led.length == services.services.length ? l10n.wholeChurch : led.join(l10n.listSeparator);
  }

  Future<void> _set(BuildContext context, WidgetRef ref, List<Identity> next, String done) async {
    final l10n = L10n.of(context);
    final scope = ref.read(churchWritesProvider).scope();
    final ChurchWrite write;
    if (member case final m?) {
      write = ref.read(churchWritesProvider).member(m, m.withIdentities(next));
    } else {
      final data = ref.churchData;
      final id = pending!.id;
      final before = pending!.identities;
      // A 牧者 anew leads every service again (Member.withIdentities); 復原
      // puts back what was taken off them.
      final off = pending!.pastorOff;
      final anew = off.isNotEmpty && next.any((i) => i is PastorIdentity) && !before.any((i) => i is PastorIdentity);
      write = (
        done: data.setPendingIdentities(id, next, pastorOff: anew ? const [] : null),
        undo: () => data.setPendingIdentities(id, before, pastorOff: anew ? off : null),
      );
    }
    try {
      await write.done;
    } catch (e) {
      if (context.mounted) showToast(context, saveErrorText(l10n, e));
      return;
    }
    if (context.mounted) showChurchToast(scope, context, done, onUndo: write.undo);
  }

  /// A 身分 to add: 管理員, 牧者 or 行政. One who is a 牧者 already, of given
  /// services as an older app wrote it too, is offered it no more: their
  /// services are given and taken on each service's page.
  Future<Identity?> _pick(BuildContext context, List<Identity> held) async {
    final l10n = L10n.of(context);
    // 牧者 before 行政, out of respect (2026-11-23).
    return _choose<Identity>(context, l10n.addIdentity, [
      if (!held.contains(const AdminIdentity())) (const AdminIdentity(), l10n.roleAdmin, null),
      if (!held.any((i) => i is PastorIdentity)) (const PastorIdentity(null), l10n.identityPastor, null),
      if (!held.contains(const OfficeIdentity())) (const OfficeIdentity(), l10n.identityOffice, null),
    ]);
  }

  /// One of [options] (value, title, what it means), picked in a sheet.
  static Future<T?> _choose<T>(BuildContext context, String header, List<(T, String, String?)> options) =>
      showAppSheet<T>(
        context,
        builder: (context) => SafeArea(
          child: SingleChildScrollView(
            child: ListSection(
              header: header,
              children: [
                for (final (value, title, subtitle) in options)
                  ListRow(title: title, subtitle: subtitle, onTap: () => Navigator.pop(context, value)),
              ],
            ),
          ),
        ),
      );
}
