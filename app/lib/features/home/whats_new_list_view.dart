import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/dates.dart';
import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/languages.dart';
import '../../domain/day.dart';
import '../../domain/whats_new.dart';
import '../../l10n/app_localizations.dart';
import '../../state/providers.dart';
import '../../state/whats_new.dart';
import '../common/site_pages.dart';

/// 新功能 (#317): every item by the day it came out, the same for everyone;
/// one not for all says who it is for beside its name. One with a page of
/// the website opens it.
class WhatsNewListView extends ConsumerWidget {
  const WhatsNewListView({super.key, required this.fresh});

  /// Those with a dot.
  final Set<String> fresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final language = AppLanguage.shownIn(context);
    final today = ref.watch(todayProvider);
    String header(Day day) => day.year == today.year
        ? shortMonthDay(l10n).format(day.midnight)
        : (language.monthByName ? DateFormat.yMMMd() : DateFormat.yMd()).format(day.midnight);
    return ListView(
      key: const ValueKey('whats-new-list'),
      children: [
        for (final group in whatsNewByDay(ref.watch(listedWhatsNewProvider)))
          ListSection(
            header: header(group.date),
            children: [for (final item in group.items) _row(context, ref, l10n, language, item)],
          ),
      ],
    );
  }

  ListRow _row(BuildContext context, WidgetRef ref, L10n l10n, AppLanguage language, WhatsNew item) {
    final (name, body) = switch (language) {
      AppLanguage.zhHant => item.text.zhHant,
      AppLanguage.zhHans => item.text.zhHans,
      AppLanguage.en => item.text.en,
      AppLanguage.ja => item.text.ja,
      AppLanguage.ko => item.text.ko,
      AppLanguage.it => item.text.it,
      AppLanguage.de => item.text.de,
      AppLanguage.es => item.text.es,
      AppLanguage.ptPt => item.text.pt,
    };
    final roles = [
      for (final role in item.who.roles)
        switch (role) {
          WhatsNewRole.admin => l10n.roleAdmin,
          WhatsNewRole.pastor => l10n.identityPastor,
          WhatsNewRole.office => l10n.identityOffice,
          WhatsNewRole.lead => l10n.identityLead,
          WhatsNewRole.serviceLead => l10n.identityServiceLead,
        },
    ].join(l10n.listSeparator);
    final c = AppColors.of(context);
    return ListRow(
      title: roles.isEmpty ? name : [name, roles].join(l10n.listSeparator),
      // The tag goes under a name it does not fit beside.
      titleParts: roles.isEmpty
          ? null
          : Wrap(
              spacing: Space.s,
              runSpacing: 2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(name),
                Tag(label: roles, background: c.fill, foreground: c.secondaryLabel),
              ],
            ),
      subtitle: item.effective == null
          ? body
          : body.replaceAll('{date}', DateFormat.MMMMd().format(item.effective!.midnight)),
      onTap: item.page == null ? null : () => openSitePage(context, ref, item.page!),
      // The dot takes the trailing side, where › would not show by itself.
      chevron: item.page != null,
      trailing: fresh.contains(item.id)
          ? UnreadDot(key: ValueKey('whats-new-dot-${item.id}'), label: l10n.notifUnread)
          : null,
    );
  }
}
