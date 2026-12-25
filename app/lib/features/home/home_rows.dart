import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/family.dart';
import '../../domain/getting_started.dart';
import '../../domain/models.dart';
import '../../domain/offering.dart';
import '../../domain/swap.dart';
import '../../state/attendance.dart';
import '../../state/offering.dart';
import '../../state/providers.dart';
import '../../state/read.dart';
import '../calendar/calendar_prompt.dart';
import '../church/claims.dart';
import 'getting_started.dart';

/// One row of 首頁 above my days, what each says is in its own widget.
/// [homeRowsProvider] lists them in the order the page has them.
sealed class HomeRow {
  const HomeRow();
}

/// 首頁連結 (每日靈糧), the top of the page.
final class ChurchLinkRow extends HomeRow {
  const ChurchLinkRow({required this.title, required this.body, required this.url});

  final String title;
  final String body;
  final String url;
}

/// A 認領 asking to join the church.
final class PendingClaimsRow extends HomeRow {
  const PendingClaimsRow();
}

/// Just joined, in no service yet.
final class WelcomeWaitRow extends HomeRow {
  const WelcomeWaitRow();
}

/// For admins: a Google account is connected, its calendar not picked yet.
final class CalendarPickRow extends HomeRow {
  const CalendarPickRow();
}

final class AddToHomeRow extends HomeRow {
  const AddToHomeRow();
}

final class TurnOnNotificationsRow extends HomeRow {
  const TurnOnNotificationsRow();
}

/// 開啟通知's ask when the first roster of mine shows. Always in the list;
/// the screen leaves it out while it has no roster of mine.
final class FirstRosterAskRow extends HomeRow {
  const FirstRosterAskRow();
}

/// 找人代／交換 and 家人 asking me, 等你回覆.
final class AsksRow extends HomeRow {
  const AsksRow({required this.swaps, required this.families});

  final List<SwapRequest> swaps;
  final List<Household> families;
}

/// 找人代 nobody has taken, of what I lead (#267), 還沒有人接手.
final class OpenCoversRow extends HomeRow {
  const OpenCoversRow(this.covers);

  final List<OpenCover> covers;
}

/// 通知同工填 (#91) asking me, until I send mine.
final class UnavailableAskedRow extends HomeRow {
  const UnavailableAskedRow(this.asked);

  final UnavailableAsked asked;
}

final class AttendanceDueRow extends HomeRow {
  const AttendanceDueRow(this.due);

  final List<AttendanceDue> due;
}

final class OfferingDueRow extends HomeRow {
  const OfferingDueRow(this.due);

  final List<OfferingDue> due;
}

/// 回報人數 and 奉獻統計 of the week still to fill in, for admins and 行政;
/// one of them null with nothing to.
final class WeeksMissingRow extends HomeRow {
  const WeeksMissingRow({this.attendance, this.offering});

  final AttendanceWeek? attendance;
  final OfferingWeek? offering;
}

final class GettingStartedRow extends HomeRow {
  const GettingStartedRow(this.start);

  final GettingStarted start;
}

/// For admins: [count] members still a 同工 of no service.
final class WaitingForZoneRow extends HomeRow {
  const WaitingForZoneRow(this.count);

  final int count;
}

/// The rows of 首頁 above my days, in the order the page has them; null
/// until every one has what it is made of (each reads that from this
/// phone's copy, so not long to wait), so the page shows them together with
/// my days, not each a moment after the one before and pushing my days down.
/// One that cannot be read does not hold the page up. Not what is fetched
/// over the network each time (首頁連結's text, 認領), nor what is watched
/// when it comes ([gettingStartedProvider], the phone's permission).
///
/// A row that comes to 首頁 is a case here and reads its own data as
/// null while it is on its way; nothing else lists what the page waits for.
final homeRowsProvider = Provider.autoDispose<List<HomeRow>?>((ref) {
  var pending = false;
  // Everything is watched, so everything is read side by side.
  T? read<T>(AsyncValue<T> v) {
    if (!isRead(v)) pending = true;
    return v.value;
  }

  final me = read(ref.watch(meProvider));
  final services = read(ref.watch(servicesProvider));
  final swaps = read(ref.watch(swapRequestsToMeProvider)) ?? const [];
  final families = read(ref.watch(familyAskingProvider)) ?? const [];
  final asked = read(ref.watch(unavailableAskedProvider));
  read(ref.watch(churchLinkProvider));
  read(ref.watch(openCoversProvider));
  final openCovers = ref.watch(shownOpenCoversProvider);
  final members = (me?.isAdmin ?? false) ? read(ref.watch(membersProvider)) ?? const <Member>[] : const <Member>[];
  final link = ref.watch(shownChurchLinkProvider);
  final today = ref.watch(todayProvider);
  final attendanceDue = ref.watch(attendanceDueProvider);
  final offeringDue = ref.watch(offeringDueProvider);
  final attendance = ref.watch(attendanceHomeWeekProvider);
  final offering = ref.watch(offeringHomeWeekProvider);
  if (pending || attendanceDue == null || offeringDue == null || !attendance.hasValue || !offering.hasValue) {
    return null;
  }
  final attendanceWeek = switch (attendance.value) {
    final w? when w.missing > 0 || w.waiting => w,
    _ => null,
  };
  final offeringWeek = switch (offering.value) {
    final w? when w.missing > 0 || w.waiting => w,
    _ => null,
  };

  final serviceList = services?.services ?? const <Service>[];
  final gettingStarted = ref.watch(gettingStartedProvider);
  // 開始使用 putting 同工 in a service says the same.
  final waiting =
      gettingStarted.any((g) => g.steps.any((s) => s.step == StartStep.addStaff && s.state != StartState.done))
      ? 0
      : members.where((m) => m.waitsForZone(serviceList)).length;
  // Just joined, in no service yet: nothing of theirs to show until an
  // admin puts them in one, so the page says that instead.
  final welcome = me != null && !me.isAdmin && me.waitsForZone(serviceList);
  // Not of a deleted service's day.
  final swapsToMe = waitingOnMe(
    swaps,
    ref.watch(uidProvider),
    today,
  ).where((r) => services == null || services.byId(r.serviceId) != null).toList();
  return [
    if (ref.watch(calendarPromptProvider) == CalendarPrompt.pick) const CalendarPickRow(),
    if (link != null) ChurchLinkRow(title: link.title, body: link.body, url: link.url),
    if (ref.watch(pendingClaimsProvider).value?.isNotEmpty ?? false) const PendingClaimsRow(),
    if (welcome) const WelcomeWaitRow(),
    const AddToHomeRow(),
    const TurnOnNotificationsRow(),
    // The screen drops these three while they have nothing to show: it
    // watches what they depend on itself, and watching that here too marks
    // this stale in the middle of a build when the page comes back.
    const FirstRosterAskRow(),
    // 填寫人數 (#85): what a lead is asked, first among their own things.
    if (swapsToMe.isNotEmpty || families.isNotEmpty) AsksRow(swaps: swapsToMe, families: families),
    if (openCovers.isNotEmpty) OpenCoversRow(openCovers),
    if (asked != null && asked.waitingOn(today)) UnavailableAskedRow(asked),
    if (attendanceDue.isNotEmpty) AttendanceDueRow(attendanceDue),
    if (offeringDue.isNotEmpty) OfferingDueRow(offeringDue),
    if (attendanceWeek != null || offeringWeek != null)
      WeeksMissingRow(attendance: attendanceWeek, offering: offeringWeek),
    for (final start in gettingStarted) GettingStartedRow(start),
    if (waiting > 0) WaitingForZoneRow(waiting),
  ];
});
