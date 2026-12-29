import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../domain/day.dart';
import '../../domain/family.dart';
import '../../domain/models.dart';
import '../../env.dart';
import '../../l10n/app_localizations.dart';
import '../../state/home_widget.dart';
import '../../state/providers.dart';
import '../../state/read.dart';

/// How long what the home-screen widget has is good for, unless the app is
/// opened: after it, the widget asks for that instead. The native sides have
/// the same (HomeWidgetData.swift, HomeWidgetData.kt).
const homeWidgetGoodFor = 14;

/// The most days of serving the widget shows at once.
const homeWidgetRows = 3;

/// What the home-screen widget has once it is to show nothing of a church.
const _cleared = '';

/// Those of [list] (soonest first) the widget may show before its data goes
/// stale: every one until then, and a full widget's after. No more is put
/// outside the app than that.
Iterable<FamilyServing> _shownBeforeStale(Iterable<FamilyServing> list, Day today) {
  final stale = today.addDays(homeWidgetGoodFor);
  var after = 0;
  return list.takeWhile((s) => !s.service.roster.day.isAfter(stale) || after++ < homeWidgetRows);
}

/// What the widget is given for the days in [list], in the language of
/// [l10n]. Each part is on its own: how they are put together, how far off a
/// day is, and which are past are the native side's, as it draws them on
/// days the app is not open.
String _servicesData(
  L10n l10n, {
  required List<FamilyServing> list,
  required ServiceSettings? services,
  required Church church,
  required bool named,
  required Day today,
}) => jsonEncode({
  'state': 'services',
  'message': l10n.noUpcomingServices,
  'zone': church.timeZone.id,
  'updated': today.key,
  'stale': {
    'message': l10n.homeWidgetStale,
    'note': l10n.linkSourceUpdated(DateFormat.MMMd().format(today.midnight)),
  },
  'church': {'id': church.id, 'name': named ? church.name : null},
  'text': {
    'today': l10n.today,
    'tomorrow': l10n.tomorrow,
    'inDays': l10n.homeWidgetInDays('{days}'),
    'separator': l10n.listSeparator,
    'moreDuties': l10n.homeWidgetMoreDuties('{names}', '{count}', '{others}'),
    'otherDuties': l10n.homeWidgetOtherDuties('{count}'),
  },
  'services': [
    for (final (:service, :who) in _shownBeforeStale(
      list.where((s) => !s.service.roster.lastDay.isBefore(today)),
      today,
    ))
      {
        'title': service.roster.forEvent?.title ?? services?.byId(service.roster.type)?.name ?? '',
        'duties': service.duties,
        'who': who?.name,
        // As a notification's: opens the church too, should the app have
        // gone to another.
        'link':
            '${Env.current.webOrigin}/c/${church.id}?to=${Uri.encodeQueryComponent(switch (service.roster) {
              Roster(forEvent: final e?) => '/rosters/event/${e.eventId}',
              final r => '/rosters/${r.type}/${r.day.key}',
            })}',
        // An event over several days is on the first of them still ahead.
        'days': [
          for (
            var day = service.roster.day.isBefore(today) ? today : service.roster.day;
            !day.isAfter(service.roster.lastDay);
            day = day.addDays(1)
          )
            {
              'day': day.key,
              'month': DateFormat.MMM().format(day.midnight),
              'weekday': DateFormat.E().format(day.midnight),
              'date': DateFormat.MMMEd().format(day.midnight),
              'short': DateFormat.Md().format(day.midnight),
            },
        ],
      },
  ],
});

String _signedOutData(L10n l10n) => jsonEncode({'state': 'signedOut', 'message': l10n.homeWidgetSignedOut});

/// Keeps the phone's home-screen widget (#318) on my days ahead, the same as
/// 首頁's, in the church open and the language shown.
class HomeWidgetUpdater extends ConsumerStatefulWidget {
  const HomeWidgetUpdater({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<HomeWidgetUpdater> createState() => _HomeWidgetUpdaterState();
}

class _HomeWidgetUpdaterState extends ConsumerState<HomeWidgetUpdater> {
  late final AppLifecycleListener _lifecycle;

  /// In the language shown last, for when nothing is drawn.
  String _signedOut = _cleared;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => ref.read(homeWidgetWriterProvider).retry());
    // Signed out, or the account deleted: my days go at once, not with the
    // next frame, which is not drawn once the app has left the screen. On
    // the account's own stream: what is derived from it waits for a frame.
    ref.listenManual(authUserProvider, (before, next) {
      final was = before?.value?.uid;
      final uid = next.value?.uid;
      if (was != null && uid != was) ref.read(homeWidgetWriterProvider).write(uid == null ? _signedOut : _cleared);
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    _signedOut = _signedOutData(l10n);
    // None in this build: nothing is read for it.
    if (ref.watch(homeWidgetShownProvider).value == null) return widget.child;
    final writer = ref.watch(homeWidgetWriterProvider);
    if (_next(l10n, writer.holds) case final next?) writer.write(next);
    return widget.child;
  }

  /// What the widget is to have now that it has [has] (null: not known);
  /// null to leave it as it is, while what it should be is on its way.
  String? _next(L10n l10n, String? has) {
    switch (ref.watch(appStageProvider)) {
      case AppStage.loading:
        return null;
      case AppStage.signedOut || AppStage.unverified:
        return _signedOut;
      case AppStage.noChurch:
        // Also where the churches cannot be read.
        if (!ref.watch(membershipsProvider).hasValue) return null;
        return jsonEncode({'state': 'noChurch', 'message': l10n.homeWidgetNoChurch});
      case AppStage.churchClosed:
        // Also one that has not come in.
        return ref.watch(churchKnownClosedProvider) ? _cleared : null;
      case AppStage.ready:
        final church = ref.watch(churchProvider);
        final id = ref.watch(currentChurchIdProvider);
        // As saved: not what 安排服事 shows and may yet drop.
        final list = ref.watch(storedServingWithFamilyProvider).value;
        final services = ref.watch(servicesProvider);
        final read = [
          church,
          services,
          ref.watch(savedRostersProvider),
          ref.watch(meProvider),
          ref.watch(myHouseholdsProvider),
        ].every(isRead);
        final open = church.value;
        if (!read || list == null || open == null || open.id != id) {
          // Never another church's days meanwhile. Another person's went as
          // the account changed.
          return has != null && (_churchOf(has) ?? id) == id ? null : _cleared;
        }
        return _servicesData(
          l10n,
          list: list,
          services: services.value,
          church: open,
          named: (ref.watch(membershipsProvider).value?.length ?? 0) > 1,
          today: ref.watch(todayProvider),
        );
    }
  }

  /// The church whose days [data] is, if any.
  static String? _churchOf(String data) {
    try {
      return switch (jsonDecode(data)) {
        {'church': {'id': final String id}} => id,
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }
}
