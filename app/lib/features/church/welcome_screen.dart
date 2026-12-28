import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/languages.dart';
import '../../data/backend.dart';
import '../../domain/invite_link.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../l10n/app_localizations.dart';
import '../../state/app_build.dart';
import '../../state/providers.dart';
import '../../state/session.dart';
import '../common/errors.dart';
import '../common/holidays.dart';
import '../common/time_zones.dart';
import 'account_menu.dart';
import 'add_to_home.dart';
import 'church_entry_screen.dart';
import 'church_logo.dart';
import 'claims.dart';
import 'your_name.dart';

/// For someone signed in who belongs to no church yet. Most people arrive
/// through an invite link and never see this; the rest either have a code
/// or are starting a church.
class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Also under the code and new-church pages opened from 切換教會, where
    // going back lands here: blank for someone in a church (a swipe back
    // shows it), and back to 設定 once it is the top page, since a pop is
    // not redirected.
    if (ref.watch(appStageProvider) == AppStage.ready) {
      if (ModalRoute.of(context)?.isCurrent ?? true) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) context.go('/me');
        });
      }
      return const Scaffold();
    }
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    // 加入 on moved data is the way in then; an invite link, the other one.
    final claiming = (ref.watch(pendingClaimsProvider).value ?? const []).isNotEmpty;
    final signedInWith = ref.watch(authUserProvider.select((u) => u.value?.signedInWith ?? ''));
    return Scaffold(
      // Centered on the whole screen, not the part under the bar.
      extendBodyBehindAppBar: true,
      // 登出 and 刪除帳號 behind 帳號, in a menu from it: the page is for
      // getting into a church, and in no church there is no 設定, where
      // they are otherwise.
      appBar: accountBar(),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(Space.l),
              children: [
                const VerifyEmailBanner(),
                // Moved data is the way in then: its question is the page,
                // the rest once it is answered.
                if (claiming)
                  const PendingClaimsCard(asPage: true)
                else ...[
                  const AskedToJoinRows(),
                  BalancedText(
                    l10n.welcomeTitle,
                    style: AppText.title,
                  ),
                  const SizedBox(height: Space.s),
                  BalancedText(l10n.welcomeBody, style: AppText.body.copyWith(color: c.secondaryLabel)),
                  const SizedBox(height: Space.xl),
                  // For one who has the link but did not open it from a tap
                  // (the app came from the store first).
                  PrimaryButton(
                    label: l10n.pasteInviteLink,
                    onPressed: () => context.push('/welcome/paste'),
                  ),
                  const SizedBox(height: Space.s),
                  SecondaryButton(
                    label: l10n.createChurch,
                    expand: true,
                    onPressed: () => context.push('/welcome/create'),
                  ),
                  // Signed in with Apple or Google by mistake, a new account
                  // where the person has one already: its way in, and out.
                  if (signedInWith.isNotEmpty) ...[
                    const SizedBox(height: Space.xl),
                    BalancedText(
                      l10n.signedInWith(signedInWith),
                      style: AppText.footnote.copyWith(color: c.secondaryLabel),
                    ),
                  ],
                  SecondaryButton(label: l10n.switchAccount, expand: true, onPressed: () => signOut(ref)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 「已申請加入〈希望堂〉，等管理員允許」 on the welcome page, one row a
/// church still waited on, opening its church URL (to take it back, say).
/// One turned down or taken back meanwhile is forgotten; back in the app,
/// each is asked again.
class AskedToJoinRows extends ConsumerStatefulWidget {
  const AskedToJoinRows({super.key});

  @override
  ConsumerState<AskedToJoinRows> createState() => _AskedToJoinRowsState();
}

class _AskedToJoinRowsState extends ConsumerState<AskedToJoinRows> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        for (final churchId in ref.read(askedToJoinProvider)) {
          ref.invalidate(churchPreviewProvider(churchId));
        }
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final waiting = <ChurchPreview>[];
    for (final churchId in ref.watch(askedToJoinProvider)) {
      ref.listen(churchPreviewProvider(churchId), (_, next) {
        if (next.hasValue && next.value!.joinRequest != JoinRequestState.pending) {
          ref.read(askedToJoinProvider.notifier).remove(churchId);
        }
      });
      // Not known while offline: kept, shown again once it is.
      final church = ref.watch(churchPreviewProvider(churchId)).value;
      if (church?.joinRequest == JoinRequestState.pending) waiting.add(church!);
    }
    if (waiting.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.xl),
      child: Material(
        color: c.surface,
        borderRadius: BorderRadius.circular(Radii.m),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (final church in waiting)
              ListRow(
                title: l10n.welcomeAskedToJoin(church.name),
                onTap: () => context.push('/c/${church.id}'),
              ),
          ],
        ),
      ),
    );
  }
}

/// Where an email sign-up waits until its email is verified (AppStage
/// .unverified): nothing else opens before then, so whoever has the account
/// is known to read that email.
class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> with _Verifying {
  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final email = ref.watch(authUserProvider.select((u) => u.value?.email ?? ''));
    return Scaffold(
      extendBodyBehindAppBar: true,
      // 登出 (to use another email) and 刪除帳號 under 帳號, as on the
      // welcome page.
      appBar: accountBar(),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(Space.l),
              children: [
                BalancedText(l10n.verifyEmailTitle, style: AppText.title),
                const SizedBox(height: Space.s),
                BalancedText(l10n.verifyEmailBody(email), style: AppText.body.copyWith(color: c.secondaryLabel)),
                const SizedBox(height: Space.xs),
                BalancedText(l10n.verifyEmailNoMail, style: AppText.footnote.copyWith(color: c.secondaryLabel)),
                const SizedBox(height: Space.xl),
                SecondaryButton(label: l10n.verifyResend, expand: true, onPressed: _resending ? null : resend),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Asks to click the link in the verification email, where a password
/// account a Google or Apple account vouches for (so not stopped at
/// [VerifyEmailScreen]) must still verify its own email: starting a church,
/// asking to join one. Shows nothing for anyone else, or once verified.
class VerifyEmailBanner extends ConsumerStatefulWidget {
  const VerifyEmailBanner({super.key});

  @override
  ConsumerState<VerifyEmailBanner> createState() => _VerifyEmailBannerState();
}

class _VerifyEmailBannerState extends ConsumerState<VerifyEmailBanner> with _Verifying {
  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authUserProvider).value;
    if (user == null || user.verified) return const SizedBox.shrink();
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: Space.xl),
      padding: const EdgeInsets.all(Space.m),
      decoration: BoxDecoration(
        color: c.accentSoft,
        borderRadius: BorderRadius.circular(Radii.m),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.verifyEmailTitle, style: AppText.headline),
          const SizedBox(height: Space.xs),
          BalancedText(l10n.verifyEmailBody(user.email), textAlign: TextAlign.start, style: AppText.subheadline),
          const SizedBox(height: Space.s),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: SecondaryButton(label: l10n.verifyResend, onPressed: _resending ? null : resend),
          ),
        ],
      ),
    );
  }
}

/// Looking for the email to be verified, so nobody has to say so: every
/// few seconds while the app is on screen, and on coming back to it (from
/// the email's link, say). And 重寄驗證信.
mixin _Verifying<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  static const _every = Duration(seconds: 4);

  Timer? _poll;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onShow: _watch, onHide: _rest);
    WidgetsBinding.instance.addPostFrameCallback((_) => _watch());
  }

  @override
  void dispose() {
    _rest();
    _lifecycle.dispose();
    super.dispose();
  }

  void _watch() {
    if (!mounted) return;
    _recheck();
    _poll ??= Timer.periodic(_every, (_) => _recheck());
  }

  void _rest() {
    _poll?.cancel();
    _poll = null;
  }

  void _recheck() {
    final user = ref.read(authUserProvider).value;
    if (user == null || user.verified) return _rest();
    // Offline, say: the next look will do.
    ref.read(backendProvider).auth.reload().catchError((_) {});
  }

  /// While 重寄驗證信 is on its way: its button waits, not sending twice.
  bool _resending = false;

  Future<void> resend() async {
    if (_resending) return;
    final l10n = L10n.of(context);
    setState(() => _resending = true);
    try {
      await ref.read(backendProvider).auth.sendEmailVerification(AppLanguage.shownIn(context));
      if (mounted) showToast(context, l10n.verifyResent);
    } catch (e) {
      if (mounted) showToast(context, errorText(l10n, e));
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }
}

/// The join page of an invite, as its link opens it.
void _openInvite(BuildContext context, String code) => context.push('/welcome/join/$code');

/// An invite link pasted by hand, for one who has it but did not open it from
/// a tap. It opens the same join page the link does.
class PasteInviteScreen extends StatefulWidget {
  const PasteInviteScreen({super.key});

  @override
  State<PasteInviteScreen> createState() => _PasteInviteScreenState();
}

class _PasteInviteScreenState extends State<PasteInviteScreen> {
  final _link = TextEditingController();
  bool _invalid = false;

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  void _next() {
    final code = inviteCodeInText(_link.text);
    if (code == null) return setState(() => _invalid = true);
    _openInvite(context, code);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.pasteInviteLink)),
      body: ListView(
        padding: const EdgeInsets.all(Space.m),
        children: [
          TextField(
            controller: _link,
            autofocus: true,
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.go,
            decoration: InputDecoration(
              labelText: l10n.inviteLinkLabel,
              errorText: _invalid ? l10n.notInviteLink : null,
              errorMaxLines: 3,
            ),
            onChanged: (_) => setState(() => _invalid = false),
            onSubmitted: (_) => _next(),
          ),
          const SizedBox(height: Space.l),
          PrimaryButton(
            label: l10n.pasteContinue,
            onPressed: _link.text.trim().isEmpty ? null : _next,
          ),
        ],
      ),
    );
  }
}

/// Starting a new church. The backend checks the name is not taken.
class CreateChurchScreen extends ConsumerStatefulWidget {
  const CreateChurchScreen({super.key});

  @override
  ConsumerState<CreateChurchScreen> createState() => _CreateChurchScreenState();
}

class _CreateChurchScreenState extends ConsumerState<CreateChurchScreen> {
  final _churchName = TextEditingController();
  String? _typedName;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _churchName.dispose();
    super.dispose();
  }

  /// Starts the church, its first admin named [myName].
  Future<void> _create(String myName) async {
    final name = _churchName.text.trim();
    if (_busy || name.isEmpty || myName.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final language = AppLanguage.shownIn(context);
      final timeZone = await ref.read(deviceTimeZoneProvider)();
      await saveJoiningName(ref, myName);
      // The phone's region's 國定假日, when the app has them.
      final country = await deviceHolidayCountry(ref);
      final cid = await ref
          .read(backendProvider)
          .cloud
          .createChurch(name, timeZone: timeZone, language: language, country: country);
      ref.read(telemetryProvider).logEvent('church_create', {'method': 'new'});
      ref.read(selectedChurchProvider.notifier).select(cid);
      if (!mounted) return;
      // Not read yet counts as off: nothing waits for it.
      if (ref.read(minimumBuildsProvider).value?.askHeardFrom ?? false) {
        context.go('/heard-from?church=$cid');
      } else {
        goAfterJoining(context, ref, cid);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = errorText(L10n.of(context), e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final verified = ref.watch(
      authUserProvider.select((u) => u.value?.verified ?? false),
    );
    final myName = joiningName(ref, _typedName);
    // Read while the name is typed, so that 建立 knows whether to ask
    // 從哪裡知道 without waiting (an app with no build number reads it
    // nowhere else).
    ref.watch(minimumBuildsProvider);
    // An invite link pasted as the name: offered joining, not creating.
    final inviteCode = inviteCodeInText(_churchName.text);
    final ready = verified && _churchName.text.trim().isNotEmpty && myName.isNotEmpty && inviteCode == null;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.createChurch)),
      body: ListView(
        padding: const EdgeInsets.all(Space.m),
        children: [
          const VerifyEmailBanner(),
          TextField(
            controller: _churchName,
            autofocus: verified,
            enabled: verified,
            maxLength: TextLimits.churchName,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: l10n.churchName,
              counterText: '',
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (inviteCode != null) ...[
            const SizedBox(height: Space.s),
            Container(
              padding: const EdgeInsets.all(Space.m),
              decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(Radii.m)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  BalancedText(l10n.inviteLinkInName, textAlign: TextAlign.start, style: AppText.subheadline),
                  const SizedBox(height: Space.s),
                  PrimaryButton(
                    label: l10n.join,
                    onPressed: () => _openInvite(context, inviteCode),
                  ),
                  SecondaryButton(label: l10n.inviteLinkNo, expand: true, onPressed: () => setState(_churchName.clear)),
                ],
              ),
            ),
          ],
          const SizedBox(height: Space.m),
          YourNameField(
            typed: _typedName,
            enabled: verified,
            onChanged: (v) => setState(() => _typedName = v),
            onSubmitted: ready && !_busy ? () => _create(myName) : null,
          ),
          if (_error != null) ...[
            const SizedBox(height: Space.s),
            BalancedText(
              _error!,
              textAlign: TextAlign.start,
              style: AppText.subheadline.copyWith(color: c.destructive),
            ),
          ],
          const SizedBox(height: Space.l),
          PrimaryButton(
            label: l10n.create,
            busy: _busy,
            onPressed: ready ? () => _create(myName) : null,
          ),
          const SizedBox(height: Space.xl),
          SecondaryButton(
            label: l10n.moveFromSelfHost,
            expand: true,
            onPressed: () => context.push('/welcome/move'),
          ),
        ],
      ),
    );
  }
}
