import '../../data/backend.dart';
import '../../l10n/app_localizations.dart';

/// What to tell the user when a save failed with [error].
String saveErrorText(L10n l10n, Object error) => error is CloudException ? errorText(l10n, error) : l10n.saveFailed;

/// What to tell the user when giving someone [name] failed: someone in
/// the church has it already, or the save failed.
String nameErrorText(L10n l10n, Object error, String name) =>
    error is CloudException && error.code == CloudErrorCode.duplicateName
    ? l10n.nameTaken(name)
    : saveErrorText(l10n, error);

/// What to tell the user about [error]: how to fix it, no technical detail.
String errorText(L10n l10n, Object error) {
  if (error is AuthException) {
    return switch (error.code) {
      AuthErrorCode.cancelled => '',
      AuthErrorCode.invalidCredential => l10n.errInvalidCredential,
      AuthErrorCode.emailInUse => l10n.errEmailInUse,
      AuthErrorCode.weakPassword => l10n.errWeakPassword,
      AuthErrorCode.invalidEmail => l10n.errInvalidEmail,
      AuthErrorCode.needsLink => l10n.errNeedsLink,
      AuthErrorCode.credentialInUse => l10n.errCredentialInUse,
      AuthErrorCode.tooManyRequests => l10n.errTooMany,
      AuthErrorCode.network => l10n.errNetwork,
      AuthErrorCode.unknown => l10n.errUnknown,
    };
  }
  if (error is CloudException) {
    return switch (error.code) {
      CloudErrorCode.churchClosed => l10n.errChurchClosed,
      CloudErrorCode.unverifiedEmail => l10n.createChurchVerifyFirst,
      CloudErrorCode.duplicateName => l10n.errDuplicateName,
      CloudErrorCode.inviteInvalid => l10n.errInviteInvalid,
      CloudErrorCode.inviteExpired => l10n.errInviteExpired,
      CloudErrorCode.permissionDenied =>
        error.reason == CloudReason.dutyHasLead ? l10n.errDutyHasLead : l10n.noPermission,
      CloudErrorCode.conflict => l10n.errConflict,
      CloudErrorCode.unavailable =>
        error.reason == CloudReason.offlineReadOnly ? l10n.errOfflineReadOnly : l10n.errNetwork,
      CloudErrorCode.lastAdmin =>
        error.churches.isEmpty
            ? l10n.errLastAdmin
            : l10n.deleteAccountLastAdmin(error.churches.join(l10n.churchListSeparator)),
      CloudErrorCode.notFound => l10n.churchNotFound,
      CloudErrorCode.moveInvalid => l10n.errMoveInvalid,
      CloudErrorCode.moveTooLarge => l10n.errMoveTooLarge,
      CloudErrorCode.quotaExceeded => switch (error.reason) {
        CloudReason.platform => l10n.photoPlatformOff,
        CloudReason.tooManyChanges => l10n.errTooManyChanges,
        CloudReason.tooManyLedDuties => l10n.errTooManyLedDuties,
        _ => l10n.errUnknown,
      },
      CloudErrorCode.unknown => switch (error.reason) {
        CloudReason.requestsClosed => l10n.errRequestsClosed,
        CloudReason.requestGone => l10n.errRequestGone,
        CloudReason.swapClosed => l10n.errSwapClosed,
        CloudReason.googleOnly => l10n.calGoogleOnly,
        CloudReason.remindedToday => l10n.errRemindedToday,
        CloudReason.away => l10n.errCoverAway,
        CloudReason.nameIsUrl => l10n.errNameIsUrl,
        CloudReason.togetherFilled => l10n.errTogetherFilled,
        _ => l10n.errUnknown,
      },
    };
  }
  return l10n.errUnknown;
}
