part of 'backend.dart';

/// A setting written as a value: what it changes, nothing compared
/// (the last one written stands). [ChurchData.save] writes it; each
/// adapter turns it into its documents or call in one place, and
/// EchoingChurchData shows it at once from the value alone.
///
/// A new field of one is its own field here, a line in what its
/// `applyTo` makes of what is shown, and the Firebase codec's line for it.
sealed class ChurchSetting {
  const ChurchSetting();
}

/// What member [uid] (only themself) sets on their notifications here:
/// each field given is written, the others left as they are.
final class NotificationPrefs extends ChurchSetting {
  const NotificationPrefs(this.uid, {this.muted, this.reminderTiming, this.reminderHour, this.reminderDays});

  final String uid;

  /// Which notifications they turned off.
  final Set<NotificationKind>? muted;

  /// When they are reminded of their duties.
  final ReminderTiming? reminderTiming;

  /// The hour they are reminded at ([ReminderHours]).
  final int? reminderHour;

  /// How many days before a duty they are reminded ([ReminderDays]).
  final int? reminderDays;

  /// [member] with these set.
  Member applyTo(Member member) => member.copyWith(
    mutedNotifications: muted,
    reminderTiming: reminderTiming,
    reminderHour: reminderHour,
    reminderDays: reminderDays,
  );
}

/// What an admin sets on the church itself: each field given (as a
/// one-value record, so that null can be written) is written, the others
/// left as they are.
final class ChurchFields extends ChurchSetting {
  const ChurchFields({this.homeName, this.attendanceSince, this.offeringSince, this.takesJoinRequests, this.country});

  /// The home-screen name, 1 to TextLimits.homeName characters; null
  /// goes back to the church name.
  final (String?,)? homeName;

  /// 回報人數 (#85, AttendanceData) on from this day, or with null off.
  final (Day?,)? attendanceSince;

  /// 奉獻統計 (#135, OfferingData) on from this day, or with null off.
  final (Day?,)? offeringSince;

  /// Whether someone with the church URL may ask to join (申請加入, #88).
  final bool? takesJoinRequests;

  /// 國家或地區 ([Church.country]): a HolidayCountry code or
  /// HolidayCountry.other.
  final String? country;

  /// [church] with these set.
  Church applyTo(Church church) => church.copyWith(
    homeName: switch (homeName) {
      (final v,) => () => v,
      null => null,
    },
    attendanceSince: switch (attendanceSince) {
      (final v,) => () => v,
      null => null,
    },
    offeringSince: switch (offeringSince) {
      (final v,) => () => v,
      null => null,
    },
    takesJoinRequests: takesJoinRequests,
    country: country,
  );

  /// Whether [church] has these already.
  bool isIn(Church? church) =>
      (homeName == null || church?.homeName == homeName!.$1) &&
      (attendanceSince == null || church?.attendanceSince == attendanceSince!.$1) &&
      (offeringSince == null || church?.offeringSince == offeringSince!.$1) &&
      (takesJoinRequests == null || church?.takesJoinRequests == takesJoinRequests) &&
      (country == null || church?.country == country);
}

/// The church's 外部通知 (webhook) as a whole: its URL and which events it
/// gets, 每週服事表 among them (admins); null turns it off. The first time,
/// the backend makes the secret. [WebhookSettings.lastDelivery] is the
/// backend's and is not written.
final class WebhookSetting extends ChurchSetting {
  const WebhookSetting(this.hook);

  final WebhookSettings? hook;
}
