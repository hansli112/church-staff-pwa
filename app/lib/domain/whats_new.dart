/// 新功能, the second tab of 通知 (#317): what each release added, listed in
/// whats_new_list.dart. Everyone sees the whole list; a dot marks only what
/// is new to them and theirs to use.
library;

import 'day.dart';
import 'models.dart';
import 'offering.dart';

/// Who may use an item: [everyone], or those the permission named lets.
/// Everyone else reads it too, with the 身分 beside its name ([WhatsNewFor.roles]).
enum WhatsNewFor {
  everyone([]),

  /// Turns a service's 奉獻統計 off and on (Member.switchesOffering).
  offeringSwitch([WhatsNewRole.admin, WhatsNewRole.pastor]),

  /// Sees a service's 奉獻 amounts (Member.seesOffering), so fills in any
  /// day's: those who switch it and 財務.
  offeringAmounts([WhatsNewRole.admin, WhatsNewRole.pastor]),

  /// Opens 人數統計's charts (Member.seesAttendanceOverview).
  attendanceStats([WhatsNewRole.admin, WhatsNewRole.pastor, WhatsNewRole.office, WhatsNewRole.serviceLead]),

  /// Arranges some 服事表, so may import one.
  rosterImport([WhatsNewRole.admin, WhatsNewRole.pastor, WhatsNewRole.office, WhatsNewRole.lead]);

  const WhatsNewFor(this.roles);

  /// The main 身分 to tag it with; exceptions are left out.
  final List<WhatsNewRole> roles;
}

/// [serviceLead] is a 聚會's 負責人 alone: [lead] a 事工's or a duty's too.
enum WhatsNewRole { admin, pastor, office, lead, serviceLead }

/// An item's name and its one sentence in each language of the app: every
/// one required, so that none can be left out.
class WhatsNewText {
  const WhatsNewText({
    required this.zhHant,
    required this.zhHans,
    required this.en,
    required this.ja,
    required this.ko,
    required this.it,
    required this.de,
    required this.es,
    required this.pt,
  });

  final (String, String) zhHant, zhHans, en, ja, ko, it, de, es, pt;
}

class WhatsNew {
  const WhatsNew({
    required this.id,
    required this.date,
    required this.who,
    required this.text,
    this.page,
    this.effective,
    this.waits = false,
  });

  /// Its own for good: what this device remembers as seen, and what
  /// `scripts/deploy.sh prod` compares with the site's (scripts/whats-new.mjs).
  final String id;

  /// The day it came out.
  final Day date;

  /// Not listed before [date] in Taipei: in the app ahead of its day.
  final bool waits;
  final WhatsNewFor who;
  final WhatsNewText text;

  /// The website's page (/privacy) a tap on the item opens; null: none.
  final String? page;

  /// The day `{date}` in [text] stands for, written as the language does.
  final Day? effective;
}

/// [items] as they are on [today], Taipei's: those that wait for a later day
/// left out. [items] itself when none is.
List<WhatsNew> listedWhatsNew(List<WhatsNew> items, Day today) {
  bool early(WhatsNew i) => i.waits && i.date.isAfter(today);
  return items.any(early) ? [...items.where((i) => !early(i))] : items;
}

/// [items] by day, the newest first; on one day what everyone may use comes
/// before the rest, each in the order listed.
List<({Day date, List<WhatsNew> items})> whatsNewByDay(List<WhatsNew> items) {
  final days = {for (final i in items) i.date}.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final date in days)
      (
        date: date,
        items: [
          for (final everyone in [true, false])
            ...items.where((i) => i.date == date && (i.who == WhatsNewFor.everyone) == everyone),
        ],
      ),
  ];
}

/// Whether [me] may use what is for [who], the church's [services] (their
/// IDs) and [offering] settings as they are.
bool mayUse(
  Member me,
  WhatsNewFor who, {
  required Iterable<String> services,
  required OfferingAccess offering,
  required bool offeringOn,
  required bool attendanceOn,
}) => switch (who) {
  WhatsNewFor.everyone => true,
  // Off, only an admin is shown where to turn it on (me_screen.dart).
  WhatsNewFor.offeringSwitch => me.isAdmin || (offeringOn && services.any((s) => me.switchesOffering(offering, s))),
  WhatsNewFor.offeringAmounts => me.isAdmin || (offeringOn && services.any((s) => me.seesOffering(offering, s))),
  WhatsNewFor.attendanceStats => me.seesAttendanceOverview && (me.isAdmin || attendanceOn),
  WhatsNewFor.rosterImport =>
    me.inGroup(Group.rosterEditors) || me.leadsAnyService(services) || me.leadDuties.isNotEmpty,
};

/// The IDs of [items] with a dot: [usable], out after the day they [joined]
/// (null: long ago), not [viewed], and not [passedOver], one there while it
/// was not theirs to use, so a 身分 given later lights nothing old.
Set<String> unseenWhatsNew(
  List<WhatsNew> items, {
  required bool Function(WhatsNew) usable,
  required Set<String> viewed,
  required Set<String> passedOver,
  required Day? joined,
}) => {
  for (final i in items)
    if (usable(i) && (joined == null || i.date.isAfter(joined)) && !viewed.contains(i.id) && !passedOver.contains(i.id))
      i.id,
};
