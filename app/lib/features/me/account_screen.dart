import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../domain/models.dart';
import '../../l10n/app_localizations.dart';
import '../../state/providers.dart';
import '../common/errors.dart';

/// The churches I am the only admin of (not counting deleted ones): those
/// others are in block deleting my account ([blocking]); those no one else
/// is in are deleted with it ([alone]). The same rule the backend enforces.
/// A church whose members cannot be read (closed) is left to the backend.
final soleAdminChurchesProvider = FutureProvider.autoDispose<({List<Church> blocking, List<Church> alone})>((
  ref,
) async {
  final memberships = await ref.watch(membershipsProvider.future);
  final backend = ref.watch(backendProvider);
  final blocking = <Church>[];
  final alone = <Church>[];
  for (final m in memberships) {
    if (!m.member.isAdmin) continue;
    try {
      final data = backend.church(m.churchId);
      final church = await data.church().first;
      if (church == null || church.status == ChurchStatus.deleted) continue;
      final members = await data.members().first;
      if (members.where((x) => x.isAdmin).length > 1) continue;
      (members.length > 1 ? blocking : alone).add(church);
    } catch (_) {
      continue;
    }
  }
  return (blocking: blocking, alone: alone);
});

/// The churches whose Google Calendar syncs with my account, which deleting
/// it ends. One whose settings cannot be read is not named.
final _syncingChurchesProvider = FutureProvider.autoDispose<List<Church>>((ref) async {
  final memberships = await ref.watch(membershipsProvider.future);
  final backend = ref.watch(backendProvider);
  final churches = await Future.wait([
    for (final m in memberships)
      () async {
        try {
          final data = backend.church(m.churchId);
          final settings = await data.calendar.settings().first;
          if (!settings.syncsBy(m.member.uid)) return null;
          final church = await data.church().first;
          return church?.status == ChurchStatus.deleted ? null : church;
        } catch (_) {
          return null;
        }
      }(),
  ]);
  return [...churches.nonNulls];
});

/// Deleting my account (App Store 5.1.1(v)). The page says what deleting
/// does; the confirmation only asks. The only admin of a church others are
/// in is told so on arrival, with the way to hand it over, and cannot delete
/// yet; a church no one else is in is named, as it goes too.
class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _delete() async {
    final l10n = L10n.of(context);
    final ok = await confirmDestructive(
      context,
      title: l10n.deleteAccountTitle,
      action: l10n.deleteAccount,
    );
    if (!ok || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final backend = ref.read(backendProvider);
    try {
      // Apple first: revoking needs the account to still exist. Should the
      // backend then refuse (an admin's church changed meanwhile), Apple
      // is revoked but the account stays, and Apple asks again next time.
      await backend.auth.prepareToDelete();
      await backend.cloud.deleteAccount();
      await backend.auth.signOut();
    } catch (e) {
      // Closing Apple's sheet has nothing to say.
      final text = errorText(l10n, e);
      if (mounted) setState(() => _error = text.isEmpty ? null : text);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// To the members of the first church to hand over, switching to it.
  void _toMembers(Church church) {
    if (ref.read(currentChurchIdProvider) != church.id) {
      ref.read(selectedChurchProvider.notifier).select(church.id);
    }
    context.go('/me/members');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final check = ref.watch(soleAdminChurchesProvider);
    final blocking = check.value?.blocking ?? const <Church>[];
    final alone = check.value?.alone ?? const <Church>[];
    final syncing = ref.watch(_syncingChurchesProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.deleteAccount)),
      body: ListView(
        padding: const EdgeInsets.all(Space.m),
        children: [
          if (blocking.isEmpty) ...[
            BalancedText(
              l10n.deleteAccountBody,
              textAlign: TextAlign.start,
              style: AppText.body.copyWith(color: c.secondaryLabel),
            ),
            if (alone.isNotEmpty) ...[
              const SizedBox(height: Space.m),
              BalancedText(
                l10n.deleteAccountChurchesToo(alone.map((ch) => ch.name).join(l10n.churchListSeparator), alone.length),
                textAlign: TextAlign.start,
                style: AppText.body.copyWith(color: c.label),
              ),
            ],
            // Not of one deleted with the account.
            for (final church in syncing.value ?? const <Church>[])
              if (alone.every((a) => a.id != church.id)) ...[
                const SizedBox(height: Space.m),
                BalancedText(
                  l10n.deleteAccountCalendar(church.name),
                  textAlign: TextAlign.start,
                  style: AppText.body.copyWith(color: c.label),
                ),
              ],
          ] else ...[
            BalancedText(
              l10n.deleteAccountLastAdmin(blocking.map((ch) => ch.name).join(l10n.churchListSeparator)),
              textAlign: TextAlign.start,
              style: AppText.body.copyWith(color: c.label),
            ),
            const SizedBox(height: Space.m),
            PrimaryButton(label: l10n.goToMembers, onPressed: () => _toMembers(blocking.first)),
          ],
          const SizedBox(height: Space.l),
          if (_error != null) ...[
            BalancedText(
              _error!,
              textAlign: TextAlign.start,
              style: AppText.subheadline.copyWith(color: c.destructive),
            ),
            const SizedBox(height: Space.m),
          ],
          SecondaryButton(
            label: l10n.deleteAccount,
            destructive: true,
            expand: true,
            // Waits for the checks, so the only admin never gets as far as
            // the confirmation to be refused, and all that goes is said.
            busy: _busy,
            onPressed: _busy || check.isLoading || syncing.isLoading || blocking.isNotEmpty ? null : _delete,
          ),
        ],
      ),
    );
  }
}
