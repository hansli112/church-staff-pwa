import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/models.dart';
import '../domain/offering.dart';
import 'attendance_actions.dart';
import 'providers.dart';

/// 奉獻統計's 提醒.
class OfferingActions {
  OfferingActions(this._ref);

  final Ref _ref;

  /// Asks whoever fills in each service 未填 in [week] (not today's) for its
  /// latest, a service once a day, as [AttendanceActions.remind] does. Only
  /// services I oversee.
  Future<RemindOutcome> remind(OfferingWeek week) => remindEach([
    for (final r in week.rows)
      if (r.oversees && r.filled == null && r.day != week.today)
        (who: (group: ServiceGroup(r.service.id), name: r.service.name), day: r.day),
  ], _ref.churchData.offering.remind);
}

final offeringActionsProvider = Provider<OfferingActions>(OfferingActions.new);
