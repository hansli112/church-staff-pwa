import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/languages.dart';
import '../../domain/apple_relay.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../l10n/app_localizations.dart';
import '../../state/calendar.dart' show shownCalendarSettingsProvider;
import '../../state/providers.dart';
import '../../state/session.dart';
import '../common/church_toast.dart';
import '../common/labels.dart';
import '../common/saving_indicator.dart';
import 'unread_page.dart';

/// 帳號, behind my name at the top of 設定: my name, my 身分, how I sign in, signing
/// out and deleting the account, which are rarely needed.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final profile = ref.watch(profileProvider).value;
    final me = ref.watch(meProvider).value;
    // An admin has it in 設定.
    final mine =
        me != null &&
        !me.isAdmin &&
        ref.watch(
          shownCalendarSettingsProvider.select((s) => s.value?.usable == true && s.value?.connectedBy == me.uid),
        );
    // 身分, by name only, one to a row; nothing for a plain 同工.
    final identity = me == null
        ? const <String>[]
        : identityLabels(
            l10n,
            me,
            services: ref.watch(servicesProvider).value,
            ministries: ref.watch(ministriesProvider).value,
            smallGroups: ref.watch(smallGroupsProvider).value,
          );
    return Scaffold(
      appBar: AppBar(title: Text(l10n.account), actions: const [SavingIndicator()]),
      body: ListView(
        children: [
          ListSection(
            children: [
              ListRow(
                title: l10n.name,
                value: profile?.name ?? me?.name,
                onTap: () => context.push('/me/profile/name'),
              ),
              if (profile != null && shownEmail(profile.email).isNotEmpty)
                ListRow(title: l10n.email, value: profile.email),
            ],
          ),
          if (identity.isNotEmpty)
            ListSection(
              header: l10n.role,
              children: [for (final label in identity) ListRow(title: label, chevron: false)],
            ),
          if (mine)
            ListSection(
              children: [
                ListRow(
                  title: l10n.googleCalendar,
                  subtitle: ref.watch(churchProvider).value?.name,
                  onTap: () => context.push('/me/profile/calendar'),
                ),
              ],
            ),
          ListSection(
            children: [
              ListRow(
                title: l10n.signInMethods,
                onTap: () => context.push('/account/sign-in'),
              ),
            ],
          ),
          ListSection(
            children: [
              ListRow(
                title: l10n.signOut,
                chevron: false,
                onTap: () => signOut(ref),
              ),
            ],
          ),
          ListSection(
            children: [
              ListRow(
                title: l10n.deleteAccount,
                destructive: true,
                onTap: () => context.push('/account'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// My name. Saving updates users/{uid}; a Cloud Function copies it to my
/// member doc in every church, which is the name others see.
class NameScreen extends ConsumerStatefulWidget {
  const NameScreen({super.key});

  @override
  ConsumerState<NameScreen> createState() => _NameScreenState();
}

class _NameScreenState extends ConsumerState<NameScreen> {
  TextEditingController? _name;

  @override
  void dispose() {
    _name?.dispose();
    super.dispose();
  }

  /// Back at once, the new name shown while saved; one that does not
  /// save is said on the page under this one, with 重試.
  void _save(UserProfile profile) {
    final l10n = L10n.of(context);
    final name = _name!.text.trim();
    if (name.isEmpty || name == profile.name) return;
    final feedback = Navigator.of(context).context;
    // Not this page's ref: 重試 comes once it is gone.
    final read = ProviderScope.containerOf(context, listen: false).read;
    bool mine() => read(uidProvider) == profile.uid;
    Future<void> save() async {
      try {
        // As it is now: the language may have changed before 重試.
        await saveProfile(read, read(profileProvider).value ?? profile, name: name);
        if (feedback.mounted) showToast(feedback, l10n.nameSaved);
      } catch (_) {
        if (feedback.mounted) showAccountRetryToast(feedback, l10n.saveFailed, live: mine, onRetry: save);
      }
    }

    unawaited(save());
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final profile = ref.watch(profileProvider).value;
    if (profile == null) return unreadPage(context, ref, [profileProvider]);
    _name ??= TextEditingController(text: profile.name);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.name), actions: const [SavingIndicator()]),
      body: ListView(
        padding: const EdgeInsets.all(Space.m),
        children: [
          TextField(
            controller: _name,
            autofocus: true,
            maxLength: TextLimits.profileName,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(labelText: l10n.name, counterText: ''),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _save(profile),
          ),
          if (shownEmail(profile.email).isNotEmpty) ...[
            const SizedBox(height: Space.s),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.m),
              child: Text(
                profile.email,
                style: AppText.subheadline.copyWith(color: c.secondaryLabel),
              ),
            ),
          ],
          const SizedBox(height: Space.l),
          PrimaryButton(
            label: l10n.save,
            onPressed: _name!.text.trim().isEmpty || _name!.text.trim() == profile.name ? null : () => _save(profile),
          ),
        ],
      ),
    );
  }
}

/// Interface language, each listed by its own name; the choice is stored
/// on the profile so it follows the account to other devices.
class LanguageScreen extends ConsumerWidget {
  const LanguageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final profile = ref.watch(profileProvider).value;
    Future<void> pick(String? locale) async {
      if (profile == null) return;
      // Ticked, and the app in it, at once; back if it does not save.
      try {
        await saveProfile(ref.read, profile, locale: () => locale);
      } catch (_) {
        // No connection, most often: the language stays as it was.
        if (context.mounted) showToast(context, l10n.saveFailed);
      }
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.language), actions: const [SavingIndicator()]),
      body: ListView(
        children: [
          ListSection(
            children: [
              ListRow(
                title: l10n.languageSystem,
                selected: profile?.locale == null,
                onTap: () => pick(null),
              ),
              for (final language in AppLanguage.values)
                ListRow(
                  title: language.label,
                  selected: profile?.locale == language.tag,
                  onTap: () => pick(language.tag),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
