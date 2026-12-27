import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/languages.dart';
import '../../state/support.dart';
import '../../env.dart';
import '../../domain/models.dart';
import '../../l10n/app_localizations.dart';
import '../../state/providers.dart';
import '../../state/offering.dart';
import '../../state/session.dart';
import '../common/labels.dart';
import '../common/site_pages.dart';
import 'groups_screen.dart';
import 'phone_calendar_screen.dart' show PhoneCalendarRow;
import 'social_icons.dart';
import 'service_settings.dart' show dutyPage;
import '../../core/links.dart';

/// The LINE OpenChat (馬大別忙 Martha, sit): help, and churches meeting each other.
final lineCommunity = Uri.parse('https://line.me/ti/g2/irPvG8tKHa9Iwf2hK7D9lcjdW5O-DUx4Coafcg');

/// The WhatsApp group, for the churches in Malaysia, Singapore and Hong
/// Kong, who use WhatsApp rather than LINE.
final whatsAppGroup = Uri.parse('https://chat.whatsapp.com/G0HElUfVXs52OvW2hkMVN6');

/// 設定: my account, my church, settings. The most used pages of an admin,
/// and a few for 行政, sit at the top under 管理教會, the rest in 教會資訊,
/// so staff see a short page.
/// What is rarely needed is a level down: signing in and out under my
/// name, the version and the fine print under 關於.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final profile = ref.watch(profileProvider).value;
    final church = ref.watch(churchProvider).value;
    final me = ref.watch(meProvider).value;
    final family = ref.watch(familyProvider);
    final isOperator = ref.watch(isOperatorProvider).value ?? false;
    final store = ref.watch(supportStoreProvider);
    // Our posts are in Chinese, so only Chinese readers are asked to follow.
    final chinese = const {AppLanguage.zhHant, AppLanguage.zhHans}.contains(AppLanguage.shownIn(context));
    // 身分 under the name, on one line: those that fit whole, 「+N」 for the
    // rest; nothing for a plain 同工.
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
      appBar: AppBar(title: Text(l10n.tabSettings)),
      body: ListView(
        children: [
          ListSection(
            children: [
              // The name in the church, as the rosters show it (data-model:
              // never users/{uid}'s, which is the sign-in's); the email is on
              // 帳號.
              _NameCard(
                name: me?.name ?? profile?.name ?? '',
                identity: identity,
                separator: l10n.listSeparator,
                onTap: () => context.push('/me/profile'),
              ),
            ],
          ),
          // Only the platform operator: near the top, one tap to each page.
          if (isOperator)
            ListSection(
              header: l10n.operatorConsole,
              children: [
                ListRow(
                  leading: const IconTile(Symbols.list_alt_rounded, color: TileColors.neutral),
                  title: l10n.adminChurches,
                  onTap: () => context.push('/admin'),
                ),
                ListRow(
                  leading: const IconTile(Symbols.insights_rounded, color: TileColors.neutral),
                  title: l10n.adminStats,
                  onTap: () => context.push('/admin/stats'),
                ),
                ListRow(
                  leading: const IconTile(Symbols.savings_rounded, color: TileColors.neutral),
                  title: l10n.fundingCosts,
                  onTap: () => context.push('/admin/funding'),
                ),
              ],
            ),
          // The pages an admin opens most, one tap away; the rest in 教會資訊.
          if (me?.isAdmin ?? false)
            ListSection(
              header: l10n.manageChurch,
              children: [
                ListRow(
                  leading: const IconTile(Symbols.group_rounded, color: TileColors.manage),
                  title: l10n.members,
                  onTap: () => context.push('/me/members'),
                ),
                ListRow(
                  leading: const IconTile(Symbols.person_add_rounded, color: TileColors.manage),
                  title: l10n.invites,
                  onTap: () => context.push('/me/invites'),
                ),
                ListRow(
                  leading: const IconTile(Symbols.diversity_3_rounded, color: TileColors.manage),
                  title: l10n.groupsTitle,
                  subtitle: l10n.groupsSub,
                  onTap: () => context.push('/me/groups'),
                ),
                // 人數統計 (#85): turned on or off on its page, which then
                // lists every group's 人數 (#93).
                if (church != null) _AttendanceRow(on: church.attendanceSince != null),
                // 奉獻統計 (#135), beside it: turned on or off on its page.
                if (church != null) _OfferingRow(on: church.offeringSince != null),
              ],
            )
          // 行政 arrange every roster and keep the 同工 (2026-12-13): the same
          // pages, but no invites, and 人數統計 and 奉獻統計 only once an admin
          // turned them on.
          else if (me != null && me.inGroup(Group.rosterEditors))
            ListSection(
              header: l10n.manageChurch,
              children: [
                ListRow(
                  leading: const IconTile(Symbols.group_rounded, color: TileColors.manage),
                  title: l10n.members,
                  onTap: () => context.push('/me/members'),
                ),
                ListRow(
                  leading: const IconTile(Symbols.diversity_3_rounded, color: TileColors.manage),
                  title: l10n.groupsTitle,
                  subtitle: l10n.groupsSub,
                  onTap: () => context.push('/me/groups'),
                ),
                if (church?.attendanceSince != null) const _AttendanceRow(on: true),
                if (church?.offeringSince != null) const _OfferingRow(on: true),
              ],
            ),
          // A lead's groups, one tap away (#82); admins have them all above.
          if (me != null && !me.isAdmin && me.leads(ref.watch(currentServiceIdsProvider))) _LedGroups(me: me),
          // Who sees the amounts, or fills them in, has 奉獻統計 here; an
          // admin and 行政 have it above.
          if (me != null &&
              !me.isAdmin &&
              !me.inGroup(Group.rosterEditors) &&
              church?.offeringSince != null &&
              ref.watch(_takesPartInOffering))
            const ListSection(children: [_OfferingRow(on: true)]),
          ListSection(
            children: [
              // Most used first: everyone's notifications; the church's
              // details are rarely looked at.
              ListRow(
                leading: const IconTile(Symbols.notifications_rounded, color: TileColors.church),
                title: l10n.notifications,
                onTap: () => context.push('/me/notifications'),
              ),
              ListRow(
                leading: const IconTile(Symbols.event_busy_rounded, color: TileColors.church),
                title: l10n.unavailableTitle,
                onTap: () => context.push('/me/unavailable'),
              ),
              const PhoneCalendarRow(),
              ListRow(
                leading: const IconTile(Symbols.family_restroom_rounded, color: TileColors.church),
                title: l10n.family,
                value: family.isEmpty ? null : l10n.familyCount(family.length),
                onTap: () => context.push('/me/family'),
              ),
              // The church I am in; 切換教會 is on its page (2026-11-19: one
              // row about the church, not two).
              ListRow(
                leading: const IconTile(Symbols.church_rounded, color: TileColors.church),
                title: l10n.churchInfo,
                value: church?.name,
                onTap: () => context.push('/me/church'),
              ),
            ],
          ),
          ListSection(
            children: [
              ListRow(
                leading: const IconTile(Symbols.language_rounded, color: TileColors.neutral),
                title: l10n.language,
                value: AppLanguage.fromTag(ref.watch(profileProvider).value?.locale)?.label ?? l10n.languageSystem,
                onTap: () => context.push('/me/language'),
              ),
              // My church's own icon, or the default: no subscription
              // needed. The store apps only; the web app has none.
              if (ref.watch(myChurchIconProvider) != null && !ref.watch(isWebProvider))
                ListRow(
                  leading: const IconTile(Symbols.apps_rounded, color: TileColors.neutral),
                  title: l10n.appIcon,
                  value: appIconName(l10n, ref.watch(currentAppIconProvider).value),
                  onTap: () => context.push('/me/icon'),
                ),
            ],
          ),
          // 馬大別忙's own, last as in most apps: supporting it, its guides,
          // asking, following, and 關於 at the very bottom.
          ListSection(
            children: [
              if (store.available)
                ListRow(
                  leading: const IconTile(Symbols.favorite_rounded, color: TileColors.support),
                  title: l10n.support,
                  onTap: () => context.push('/me/support'),
                )
              // The stores forbid sending people to pay outside them; the
              // web app is in no store.
              else if (ref.watch(isWebProvider) && ref.watch(sitePaymentsProvider))
                ListRow(
                  leading: const IconTile(Symbols.favorite_rounded, color: TileColors.support),
                  title: l10n.support,
                  onTap: () => openSitePage(context, ref, '/support'),
                ),
              ListRow(
                leading: const IconTile(Symbols.menu_book_rounded, color: TileColors.neutral),
                title: l10n.guides,
                onTap: () => openGuide(context, ref),
              ),
              // Where to ask.
              ListRow(
                leading: const IconTile(Symbols.forum_rounded, color: TileColors.line),
                title: l10n.lineCommunity,
                onTap: () => _openCommunity(context, ref, lineCommunity, 'line'),
              ),
              ListRow(
                leading: const IconTile(Symbols.forum_rounded, color: TileColors.whatsApp),
                title: l10n.whatsAppGroup,
                onTap: () => _openCommunity(context, ref, whatsAppGroup, 'whatsapp'),
              ),
              if (chinese)
                ListRow(
                  leading: const FollowTile(),
                  title: l10n.followUs,
                  onTap: () => _follow(context, ref),
                ),
              ListRow(
                leading: const IconTile(Symbols.info_rounded, color: TileColors.neutral),
                title: l10n.about,
                onTap: () => context.push('/me/about'),
              ),
            ],
          ),
          if (Env.current.isDevelopment)
            ListSection(
              header: l10n.developer,
              children: [
                ListRow(
                  leading: const IconTile(Symbols.widgets_rounded, color: TileColors.neutral),
                  title: l10n.components,
                  onTap: () => context.push('/dev/components'),
                ),
                // Crashlytics has no web SDK.
                if (!kIsWeb)
                  ListRow(
                    leading: const IconTile(Symbols.bug_report_rounded, color: TileColors.neutral),
                    title: l10n.testCrash,
                    onTap: () => ref.read(telemetryProvider).testCrash(),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// The LINE community or the WhatsApp group, counted with the language the
/// app is shown in (GA4's own is the device's). Opened first: counting
/// cannot hold it back.
void _openCommunity(BuildContext context, WidgetRef ref, Uri url, String network) {
  openLink(url, mode: LaunchMode.externalApplication);
  ref.read(telemetryProvider).logEvent('community_open', {
    'network': network,
    'app_language': AppLanguage.shownIn(context).tag,
  });
}

/// 追蹤我們: our accounts in a sheet, the picked one opened in its app or
/// the browser.
Future<void> _follow(BuildContext context, WidgetRef ref) async {
  final telemetry = ref.read(telemetryProvider);
  final network = await pickOne<SocialNetwork>(
    context,
    title: L10n.of(context).followUs,
    options: SocialNetwork.values,
    label: (n) => n.label,
    leading: SocialTile.new,
  );
  if (network == null) return;
  telemetry.logEvent('social_open', {'network': network.name});
  await openLink(Uri.parse(network.url), mode: LaunchMode.externalApplication);
}

/// 我負責的: the services, 事工, 小組 and 服事項目 [me] leads, each opening
/// its page (a 服事項目's from 2026-12-13).
class _LedGroups extends ConsumerWidget {
  const _LedGroups({required this.me});

  final Member me;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final led = ref.watch(churchGroupsProvider)?.ledBy(me) ?? const <NamedGroup>[];
    // The duties they lead, as the church has them now: one taken off the
    // service has no page to open.
    final services = ref.watch(servicesProvider).value;
    final duties = [
      for (final i in me.identities)
        if (i case DutyLead(:final service, :final duty))
          if (services?.byId(service) case final s? when s.duties.contains(duty)) (service: s, duty: duty),
    ];
    // A service's 負責人 and 牧者 put its 人數 and its 小組' together (#95).
    final attendance =
        !me.overseesAttendance &&
        me.seesAttendanceOverview &&
        ref.watch(churchProvider.select((c) => c.value?.attendanceSince != null));
    // Nothing to list (a church's list not read yet): no empty header and box.
    if (led.isEmpty && duties.isEmpty && !attendance) return const SizedBox.shrink();
    return ListSection(
      header: l10n.myGroups,
      children: [
        for (final g in led)
          ListRow(
            leading: const IconTile(Symbols.diversity_3_rounded, color: TileColors.manage),
            title: g.name,
            onTap: () => context.push(groupPage(g.group)),
          ),
        for (final d in duties)
          ListRow(
            leading: const IconTile(Symbols.diversity_3_rounded, color: TileColors.manage),
            title: l10n.dutyLeadName(d.service.name, d.duty),
            onTap: () => context.push(dutyPage(d.service.id, d.duty)),
          ),
        if (attendance) const _AttendanceRow(on: true),
      ],
    );
  }
}

/// 人數統計, for admins and 行政, and a service's 負責人 and 牧者: [on] or
/// 未開啟, opening its page.
/// Whether I see 奉獻統計's amounts or fill some in.
final _takesPartInOffering = Provider.autoDispose<bool>(
  (ref) => ref.watch(seesOfferingProvider) || ref.watch(offeringServicesProvider).isNotEmpty,
);

class _OfferingRow extends StatelessWidget {
  const _OfferingRow({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return ListRow(
      leading: const IconTile(Symbols.volunteer_activism_rounded, color: TileColors.manage),
      title: l10n.offering,
      value: on ? null : l10n.attendanceOff,
      onTap: () => context.push('/me/offering'),
    );
  }
}

class _AttendanceRow extends StatelessWidget {
  const _AttendanceRow({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return ListRow(
      leading: const IconTile(Symbols.groups_rounded, color: TileColors.manage),
      title: l10n.attendance,
      value: on ? null : l10n.attendanceOff,
      onTap: () => context.push('/me/attendance'),
    );
  }
}

/// The card on top of 設定: avatar, the name on one line and under it the
/// 身分 on one line, however long either is.
class _NameCard extends StatelessWidget {
  const _NameCard({required this.name, required this.identity, required this.separator, required this.onTap});

  final String name;
  final List<String> identity;
  final String separator;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final platform = Theme.of(context).platform;
    final subStyle = AppText.subheadline.copyWith(color: c.secondaryLabel);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: Space.minTap(platform)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: 11),
          child: Row(
            children: [
              Avatar(name),
              const SizedBox(width: Space.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.body.copyWith(color: c.label),
                    ),
                    if (identity.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: LayoutBuilder(
                          builder: (context, box) {
                            final line = _fit(context, box.maxWidth, subStyle);
                            return Semantics(
                              label: identity.join(separator),
                              child: ExcludeSemantics(
                                child: Text(
                                  line,
                                  key: const ValueKey('identity-line'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  softWrap: false,
                                  style: subStyle,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: Space.xs),
                child: Icon(Symbols.chevron_right_rounded, color: c.tertiaryLabel, size: 22),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The most 身分 that fit [width] whole, then 「 +N」 for the rest; the
  /// first with its 「 +N」, which the ellipsis may then cut, when not even
  /// that fits.
  String _fit(BuildContext context, double width, TextStyle style) {
    bool fits(String text) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: DefaultTextStyle.of(context).style.merge(style)),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout(maxWidth: width);
      try {
        return !painter.didExceedMaxLines;
      } finally {
        painter.dispose();
      }
    }

    String join(int n) {
      final shown = identity.take(n).join(separator);
      return n == identity.length ? shown : '$shown +${identity.length - n}';
    }

    for (var n = identity.length; n >= 1; n--) {
      if (fits(join(n))) return join(n);
    }
    return join(1);
  }
}
