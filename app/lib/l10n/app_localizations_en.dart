// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class L10nEn extends L10n {
  L10nEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Martha, sit';

  @override
  String get tabHome => 'Home';

  @override
  String get tabRosters => 'Schedule';

  @override
  String get tabCalendar => 'Calendar';

  @override
  String get tabSettings => 'Settings';

  @override
  String get undo => 'Undo';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get done => 'Done';

  @override
  String get refresh => 'Refresh';

  @override
  String get retry => 'Try again';

  @override
  String get search => 'Search';

  @override
  String get clear => 'Clear';

  @override
  String get selected => 'Selected';

  @override
  String get close => 'Close';

  @override
  String get add => 'Add';

  @override
  String get delete => 'Delete';

  @override
  String get edit => 'Edit';

  @override
  String get deleted => 'Deleted';

  @override
  String deletedName(String name) {
    return 'Deleted $name';
  }

  @override
  String get loadFailed => 'Couldn’t load. Check your connection and try again.';

  @override
  String get saveFailed => 'Couldn’t save. Check your connection and try again.';

  @override
  String get noPermission => 'You don’t have permission to do this';

  @override
  String get comingSoon => 'Still working on this';

  @override
  String get signInWithGoogle => 'Sign in with Google';

  @override
  String get signInWithApple => 'Sign in with Apple';

  @override
  String get signInWithEmail => 'Sign in with email';

  @override
  String get copyPageUrl => 'Copy link';

  @override
  String get pageUrlCopied => 'Link copied. Paste it into Safari or Chrome to open.';

  @override
  String get openInSafariTitle => 'To use the web version, open this in Safari';

  @override
  String get openInChromeTitle => 'To use the web version, open this in Chrome';

  @override
  String get openOutsideMenu => 'Tap “⋯” at the top right';

  @override
  String get openOutsideChoose => 'Choose “Open in external browser”';

  @override
  String get openOutsideNotFound => 'Can’t find it?';

  @override
  String get openInChrome => 'Open in Chrome';

  @override
  String get signInWithEmailHere => 'Sign in with email here';

  @override
  String get getAppOnPhone => 'On a phone, use the app';

  @override
  String get orSignInOnWeb => 'Or sign in on the web';

  @override
  String get loginTagline =>
      '“Martha, Martha,” the Lord answered,\n“you are worried and upset about many things,\nbut few things are needed—or indeed only one.\nMary has chosen what is better,\nand it will not be taken away from her.”';

  @override
  String get loginTaglineSource => 'Luke 10:41–42 (NIV)';

  @override
  String loginInvitedTo(String church) {
    return 'You’re invited to join $church';
  }

  @override
  String getAppInvited(String church) {
    return 'You’re invited to join $church';
  }

  @override
  String getAppFrom(String store) {
    return 'Get it on $store';
  }

  @override
  String get getAppThenInvite => 'Once it’s installed, tap the invite link again';

  @override
  String get getAppThenChurch => 'Once it’s installed, tap the church URL again';

  @override
  String get useWebVersion => 'Use the web version';

  @override
  String get email => 'Email';

  @override
  String get password => 'Password';

  @override
  String get yourName => 'Your name';

  @override
  String get yourFullName => 'Full name';

  @override
  String get yourNameFooter => 'Shown on the schedule. Your full name is best.';

  @override
  String get signIn => 'Sign in';

  @override
  String get register => 'Sign up';

  @override
  String get createAccount => 'Create account';

  @override
  String get haveAccount => 'Already have an account? Sign in';

  @override
  String get forgotPassword => 'Forgot password';

  @override
  String resetSent(String email) {
    return 'Password reset email sent to $email';
  }

  @override
  String get errInvalidCredential => 'Wrong email or password';

  @override
  String get errEmailInUse => 'This email is already registered. Sign in, or sign in with Google.';

  @override
  String get errWeakPassword => 'Password must be at least 6 characters';

  @override
  String get errInvalidEmail => 'Enter a valid email';

  @override
  String get errNeedsLink =>
      'This email already has an account. Sign in the way you did before, and the accounts will be linked automatically.';

  @override
  String get errTooMany => 'Too many attempts. Try again later.';

  @override
  String get errLastAdmin => 'A church needs at least one admin';

  @override
  String get errNetwork => 'Can’t connect. Check your connection and try again.';

  @override
  String get errUnknown => 'Something went wrong. Try again.';

  @override
  String get nameRequired => 'Enter your name';

  @override
  String get emailRequired => 'Enter your email';

  @override
  String get verifyEmailTitle => 'Tap the link in your email';

  @override
  String verifyEmailBody(String email) {
    return 'We sent a verification email to $email. Tap the link in it, and this page goes on by itself.';
  }

  @override
  String get verifyEmailNoMail => 'Didn’t get it? Check your spam folder, or resend it.';

  @override
  String get verifyResend => 'Resend email';

  @override
  String get verifyResent => 'Sent again';

  @override
  String get welcomeTitle => 'Join your church';

  @override
  String get welcomeBody => 'Ask your church’s admin for an invite link';

  @override
  String signedInWith(String method) {
    return 'Signed in with $method';
  }

  @override
  String get switchAccount => 'Use another account';

  @override
  String get createChurch => 'Create a church';

  @override
  String get signOut => 'Sign out';

  @override
  String get churchName => 'Church name';

  @override
  String get createChurchVerifyFirst => 'Verify your email to create a church';

  @override
  String get create => 'Create';

  @override
  String get errDuplicateName => 'Someone here already has that name';

  @override
  String joinTitle(String church) {
    return 'Join $church';
  }

  @override
  String get join => 'Join';

  @override
  String get pasteInviteLink => 'Paste invite link';

  @override
  String get inviteLinkLabel => 'Invite link';

  @override
  String get pasteContinue => 'Continue';

  @override
  String get inviteLinkInName => 'This is an invite link. Join this church instead?';

  @override
  String get inviteLinkNo => 'Clear';

  @override
  String get notInviteLink => 'This isn’t an invite link';

  @override
  String get errNameIsUrl => 'A church name can’t be a web address';

  @override
  String joined(String church) {
    return 'Joined $church';
  }

  @override
  String alreadyMember(String church) {
    return 'You’re already a team member at $church';
  }

  @override
  String get errInviteInvalid => 'Couldn’t find this invite. Ask an admin for a new one.';

  @override
  String get errInviteExpired => 'This invite has expired. Ask an admin for a new one.';

  @override
  String get errChurchClosed => 'This church is no longer active';

  @override
  String churchSuspendedTitle(String church) {
    return '$church is suspended';
  }

  @override
  String get churchSuspendedBody => 'If you have questions, contact your church’s admin';

  @override
  String churchDeletedTitle(String church) {
    return '$church was deleted';
  }

  @override
  String churchDeletedBody(String date) {
    return 'An admin can restore it before $date';
  }

  @override
  String get churchDeletedExpired => 'It’s been more than 30 days, so it can’t be restored';

  @override
  String get closedJoinOther => 'To join another church, open the invite link its admin gave you';

  @override
  String get churchUnavailable => 'Can’t open this church';

  @override
  String get churchOfflineTitle => 'Offline';

  @override
  String get churchOfflineBody => 'This church opens once you’re online';

  @override
  String get restoreChurch => 'Restore church';

  @override
  String get churchRestored => 'Church restored';

  @override
  String get switchChurch => 'Switch church';

  @override
  String get myServicesTitle => 'When you’re serving';

  @override
  String get noUpcomingServices => 'You’re not scheduled to serve';

  @override
  String get viewRosters => 'View schedule';

  @override
  String get gettingStarted => 'Get started';

  @override
  String get inviteMembers => 'Invite team members';

  @override
  String get gettingStartedInviteBody => 'Create an invite link and send it to your team';

  @override
  String get gettingStartedServices => 'Set up services';

  @override
  String get gettingStartedServicesBody => 'Which days, and which roles to schedule';

  @override
  String get nobodyYet => 'TBD';

  @override
  String get noServicesConfigured => 'No services set up yet';

  @override
  String get setUpServices => 'Set up services';

  @override
  String get noRostersAhead => 'No upcoming services';

  @override
  String get rostersNobodyArranged => 'No one is scheduled yet';

  @override
  String get rostersStartArranging => 'Start scheduling';

  @override
  String get rostersImportPhoto => 'Import a schedule';

  @override
  String get today => 'Today';

  @override
  String get tomorrow => 'Tomorrow';

  @override
  String get offlineShowingCached => 'Offline. Showing what was last loaded.';

  @override
  String dutyCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count roles',
      one: '1 role',
    );
    return '$_temp0';
  }

  @override
  String get addDuty => 'Add role';

  @override
  String get addDutyFirst => 'Add one';

  @override
  String get dutyName => 'Role name';

  @override
  String get removeDuty => 'Not needed this day';

  @override
  String dutyRemoved(String duty) {
    return 'Removed $duty';
  }

  @override
  String get swipeToDelete => 'Swipe left to delete';

  @override
  String get holdToMoveSwipeToDelete => 'Hold and drag to reorder, swipe left to delete';

  @override
  String get rosterNote => 'Notes';

  @override
  String get addRosterNote => 'Add Notes';

  @override
  String get rosterHasNote => 'Has notes';

  @override
  String get noteAddFile => 'Add File';

  @override
  String get noteFilesFooter => 'Up to 5 files, 20 MB each\nDeleted 30 days after the day';

  @override
  String noteFileTooBig(String name) {
    return '“$name” is over 20 MB';
  }

  @override
  String noteFileFailed(String name) {
    return 'Couldn’t upload “$name”';
  }

  @override
  String noteRemoveFile(String name) {
    return 'Remove “$name”';
  }

  @override
  String get noteTooManyFiles => 'Up to 5 files';

  @override
  String dutyUpdated(String duty) {
    return 'Updated $duty';
  }

  @override
  String get pickerServes => 'Suggested';

  @override
  String get pickerOthers => 'Other team members';

  @override
  String pickerOthersCount(int count) {
    return 'Other team members ($count)';
  }

  @override
  String get pickerEveryone => 'All team members';

  @override
  String get pickerSwapDay => 'Swap with another week';

  @override
  String get pickerOne => 'One';

  @override
  String get pickerSeveral => 'Several';

  @override
  String get holdReplacePerson => 'Replace';

  @override
  String pickerOffList(String duty) {
    return 'Remove from $duty list';
  }

  @override
  String get pickerLeaveEmpty => 'Leave empty';

  @override
  String pickerAddStaff(String name) {
    return 'Add “$name” as a team member';
  }

  @override
  String get pickerAddStaffDetail => 'When they join, what’s arranged is theirs';

  @override
  String pickerOnce(String name) {
    return 'Fill in “$name” just this once';
  }

  @override
  String get pickerSearchHint => 'Search all team members';

  @override
  String get pickerSearchHintGroups => 'Search team members or small groups';

  @override
  String get pickerSearchAddHint => 'Search or add team members';

  @override
  String get pickerSearchAddHintGroups => 'Search team members or small groups, or add';

  @override
  String pickerTakeOff(String name, String duty) {
    return 'Remove $name from $duty list';
  }

  @override
  String dutyListRemoved(String duty, String names) {
    return 'Removed $names from $duty list';
  }

  @override
  String get orderSaved => 'Order updated';

  @override
  String get swap => 'Swap';

  @override
  String swapWith(String duty) {
    return 'Swap $duty with whom?';
  }

  @override
  String get swapWhich => 'Swap whom?';

  @override
  String get swapNone => 'No one on other dates to swap with';

  @override
  String swapped(String a, String b) {
    return 'Swapped $a and $b';
  }

  @override
  String moved(String name, String day) {
    return 'Moved $name to $day';
  }

  @override
  String get emptySlot => 'TBD';

  @override
  String removeFromDuty(String duty) {
    return 'Remove from $duty';
  }

  @override
  String get events => 'Occasions';

  @override
  String get eventsUpdated => 'Occasions updated';

  @override
  String get customEvent => 'Custom occasion';

  @override
  String get addEvent => 'Add occasion';

  @override
  String get eventName => 'Occasion name';

  @override
  String get eventColor => 'Color';

  @override
  String get colorName0 => 'Red';

  @override
  String get colorName1 => 'Orange';

  @override
  String get colorName2 => 'Yellow';

  @override
  String get colorName3 => 'Green';

  @override
  String get colorName4 => 'Blue';

  @override
  String get colorName5 => 'Purple';

  @override
  String get colorName6 => 'Teal';

  @override
  String get colorName7 => 'Pink';

  @override
  String get colorName8 => 'Lime';

  @override
  String get colorName9 => 'Brown';

  @override
  String get colorNameGrey => 'Grey';

  @override
  String get eventTheme => 'Theme';

  @override
  String themeOf(String date) {
    return 'Theme for $date';
  }

  @override
  String get themeHint => 'Sermon title, Bible passage…';

  @override
  String get deleteTheme => 'Delete theme';

  @override
  String get themeUpdated => 'Theme updated';

  @override
  String get themeDeleted => 'Theme deleted';

  @override
  String get name => 'Name';

  @override
  String get nameSaved => 'Name updated';

  @override
  String get language => 'Language';

  @override
  String get languageSystem => 'Use system language';

  @override
  String get churchInfo => 'Church info';

  @override
  String get manageChurch => 'Manage church';

  @override
  String get lineCommunity => 'LINE community';

  @override
  String get whatsAppGroup => 'WhatsApp group';

  @override
  String get followUs => 'Follow us';

  @override
  String get members => 'Team members';

  @override
  String get invites => 'Invites';

  @override
  String get notifications => 'Notifications';

  @override
  String get whatsNewTab => 'What\'s New';

  @override
  String get account => 'Account';

  @override
  String get about => 'About Martha, sit';

  @override
  String get deleteAccount => 'Delete account';

  @override
  String get privacyPolicy => 'Privacy policy';

  @override
  String get cookieSettings => 'Cookie settings';

  @override
  String get shareUsage => 'Share usage data';

  @override
  String get shareUsageTitle => 'Share usage data?';

  @override
  String get shareUsageBody =>
      'If you agree, we’ll use Google Analytics to measure how the app is used. You can change this anytime in About Martha, sit.';

  @override
  String get shareUsageDecline => 'Disagree';

  @override
  String get shareUsageAgree => 'Agree';

  @override
  String get termsOfService => 'Terms of service';

  @override
  String get developer => 'Developer';

  @override
  String get components => 'Components';

  @override
  String get testCrash => 'Test crash';

  @override
  String get operatorConsole => 'Platform console';

  @override
  String get leaveChurch => 'Leave church';

  @override
  String leaveChurchTitle(String church) {
    return 'Leave $church?';
  }

  @override
  String get leaveChurchBody => 'You’ll need a new invite to come back';

  @override
  String get leaveChurchCalendar => 'You connected the church’s Google Calendar. Leaving disconnects it.';

  @override
  String get leave => 'Leave church';

  @override
  String leftChurch(String church) {
    return 'Left $church';
  }

  @override
  String get adminCannotLeave => 'To leave, hand admin over to someone else first';

  @override
  String get churchLogo => 'Church logo';

  @override
  String get uploadLogo => 'Upload logo';

  @override
  String get changeLogo => 'Change logo';

  @override
  String get logoUploaded => 'Logo updated';

  @override
  String get logoTooLarge => 'This image is too large. Choose one under 1 MB.';

  @override
  String get logoNotImage => 'Choose an image';

  @override
  String memberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count team members',
      one: '1 team member',
    );
    return '$_temp0';
  }

  @override
  String get membersOnlyYou => 'No one else has joined yet';

  @override
  String get deleteChurch => 'Delete church';

  @override
  String deleteChurchTitle(String church) {
    return 'Delete $church?';
  }

  @override
  String get deleteChurchBody =>
      'No team members will be able to see this church. You can restore it within 30 days; after that, its data is deleted permanently.';

  @override
  String get roleAdmin => 'Admin';

  @override
  String get role => 'Church role';

  @override
  String get identityOffice => 'Office';

  @override
  String get identityPastor => 'Pastor';

  @override
  String identityLeadOf(String group) {
    return '$group lead';
  }

  @override
  String get identityLead => 'Lead';

  @override
  String get identityServiceLead => 'Service lead';

  @override
  String get canAdmin => 'Can manage everything';

  @override
  String get canOffice =>
      'Arranges every schedule, edits every event and team member, but not church roles or settings';

  @override
  String canServiceLead(String service) {
    return 'Arranges $service\'s schedules and adds or removes its team members';
  }

  @override
  String get canPastor =>
      'Arranges the schedules of their services, adds or removes their team members, and sees their attendance';

  @override
  String canMinistryLead(String ministry) {
    return 'Runs $ministry\'s events and arranges their schedules';
  }

  @override
  String get addIdentity => 'Add a church role';

  @override
  String pastorRemoved(String name, String service) {
    return 'Removed $name from the $service leads';
  }

  @override
  String pastorAddedBack(String name, String service) {
    return 'Added $name back to the $service leads';
  }

  @override
  String get notifRosterOversightLed => 'Schedule changes in your services';

  @override
  String identityRemoved(String identity) {
    return 'Removed “$identity”';
  }

  @override
  String identityAdded(String identity) {
    return 'Added “$identity”';
  }

  @override
  String get wholeChurch => 'Whole church';

  @override
  String get groupsTitle => 'Services & ministries';

  @override
  String get groupsSub => 'Roles, leads and team members';

  @override
  String get ministries => 'Ministries';

  @override
  String get addMinistry => 'Add a ministry';

  @override
  String get ministriesFooter => 'Teams whose events go on the calendar at no fixed time, such as media or decorating.';

  @override
  String get ministriesFooterReorder =>
      'Teams whose events go on the calendar at no fixed time, such as media or decorating. Hold and drag to reorder.';

  @override
  String get ministryName => 'Ministry name';

  @override
  String get dutyOthers => 'Everyone else';

  @override
  String get dutyTakesMany => 'Several people';

  @override
  String get deleteMinistry => 'Delete ministry';

  @override
  String ministryDeleted(String name) {
    return 'Deleted “$name”';
  }

  @override
  String get leads => 'Leads';

  @override
  String get noLeads => 'No lead yet';

  @override
  String get assignLead => 'Assign a lead';

  @override
  String get groupStaff => 'Team members';

  @override
  String groupStaffTitle(String group) {
    return '$group team';
  }

  @override
  String groupStaffCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$_temp0';
  }

  @override
  String get noGroupStaff => 'No team members yet';

  @override
  String removeFromGroup(String group) {
    return 'Remove from $group';
  }

  @override
  String addedToGroup(String name, String group) {
    return 'Added $name to $group';
  }

  @override
  String removedFromGroup(String name, String group) {
    return 'Removed $name from $group';
  }

  @override
  String get myGroups => 'I lead';

  @override
  String get eventGroup => 'Belongs to';

  @override
  String eventOfGroup(String group) {
    return '$group event';
  }

  @override
  String get calFilter => 'View and filter';

  @override
  String get calFilterMine => 'Related to me';

  @override
  String get calFilterAll => 'All';

  @override
  String calFilterSummary(String name, int count, int others) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '',
    );
    return '$name + $others more$_temp0';
  }

  @override
  String calFilterColorChanged(String name, String color) {
    return '$name changed to $color';
  }

  @override
  String calFilterSmallGroups(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count small groups',
      one: '1 small group',
    );
    return '$_temp0';
  }

  @override
  String get removeShort => 'Remove';

  @override
  String removeIdentityLabel(String identity) {
    return 'Remove “$identity”';
  }

  @override
  String get moveOutShort => 'Remove';

  @override
  String removeFromGroupLabel(String name, String group) {
    return 'Remove $name from $group';
  }

  @override
  String get addGroupStaff => 'Add team members';

  @override
  String get zones => 'Services and roles';

  @override
  String get removeMember => 'Remove team member';

  @override
  String removeMemberTitle(String name) {
    return 'Remove $name?';
  }

  @override
  String removeConnectorBody(String name) {
    return '$name connected Google Calendar, so removing them disconnects it. To keep it syncing, connect it yourself first.';
  }

  @override
  String get removeAndDisconnect => 'Remove and disconnect';

  @override
  String memberRemoved(String name) {
    return 'Removed $name';
  }

  @override
  String get memberSaved => 'Saved';

  @override
  String get searchMembers => 'Search team members';

  @override
  String get noMembersFound => 'No team member found';

  @override
  String get you => 'You';

  @override
  String get inviteCreate => 'Create invite link';

  @override
  String get inviteLinks => 'Invite links';

  @override
  String get inviteChurchOnly => 'Joins the church only';

  @override
  String get inviteCopy => 'Copy link';

  @override
  String get inviteCopied => 'Invite link copied';

  @override
  String get copyByHand => 'Couldn’t copy automatically. Select the text below and copy it yourself.';

  @override
  String get inviteShare => 'Share';

  @override
  String get inviteRevoke => 'Revoke';

  @override
  String get inviteRevoked => 'Revoked. This link no longer works';

  @override
  String inviteExpiresOn(String date) {
    return 'Expires $date';
  }

  @override
  String get inviteNone => 'No invite links yet';

  @override
  String inviteMessage(String church, String link) {
    return 'You’re invited to join $church\n$link';
  }

  @override
  String get servicesTitle => 'Services';

  @override
  String get serviceAdd => 'Add service';

  @override
  String get deleteService => 'Delete service';

  @override
  String deleteServiceTitle(String name) {
    return 'Delete “$name”?';
  }

  @override
  String deleteServiceArranged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The $count days already scheduled will be deleted with it',
      one: 'The 1 day already scheduled will be deleted with it',
    );
    return '$_temp0';
  }

  @override
  String get serviceName => 'Service name';

  @override
  String get weekday => 'Day';

  @override
  String dutyPeopleCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$_temp0';
  }

  @override
  String get templateDuties => 'Roles';

  @override
  String get commonEvents => 'Common occasions';

  @override
  String get rename => 'Rename';

  @override
  String get remove => 'Remove';

  @override
  String get saved => 'Saved';

  @override
  String get weekday1 => 'Mon';

  @override
  String get weekday2 => 'Tue';

  @override
  String get weekday3 => 'Wed';

  @override
  String get weekday4 => 'Thu';

  @override
  String get weekday5 => 'Fri';

  @override
  String get weekday6 => 'Sat';

  @override
  String get weekday7 => 'Sun';

  @override
  String weekdayRange(String from, String to) {
    return '$from–$to';
  }

  @override
  String get deleteAccountTitle => 'Delete your account?';

  @override
  String get deleteAccountBody =>
      'You’ll leave every church, and your account and personal info will be deleted for good. Your name stays on schedules.';

  @override
  String deleteAccountCalendar(String church) {
    return 'You connected Google Calendar for $church. Deleting your account disconnects it.';
  }

  @override
  String deleteAccountLastAdmin(String churches) {
    return 'You’re the only admin of $churches. Make another team member an admin first.';
  }

  @override
  String deleteAccountChurchesToo(String churches, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'they are',
      one: 'it is',
    );
    return 'No one else is in $churches, so $_temp0 deleted with your account.';
  }

  @override
  String get goToMembers => 'Go to Team members';

  @override
  String get accountDeleted => 'Account deleted';

  @override
  String get adminSearchHint => 'Church name or ID';

  @override
  String get adminNoChurches => 'No churches found';

  @override
  String adminChurchCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count churches',
      one: '1 church',
    );
    return '$_temp0';
  }

  @override
  String get adminShowMore => 'Show more';

  @override
  String get adminStats => 'Stats';

  @override
  String get adminChurches => 'Churches';

  @override
  String get adminRename => 'Rename';

  @override
  String get adminMakeAdmin => 'Make admin';

  @override
  String get adminRevokeAdmin => 'Remove admin';

  @override
  String adminRevokedAdmin(String name) {
    return '$name is no longer an admin';
  }

  @override
  String adminMadeAdmin(String name) {
    return '$name is now an admin';
  }

  @override
  String get adminSuspend => 'Suspend church';

  @override
  String get adminReopen => 'Reopen church';

  @override
  String adminSuspendTitle(String church) {
    return 'Suspend $church?';
  }

  @override
  String get adminSuspendBody => 'All team members will see the suspended screen right away';

  @override
  String get statusActive => 'Active';

  @override
  String get statusSuspended => 'Suspended';

  @override
  String get statusDeleted => 'Deleted';

  @override
  String get statsUsers => 'Users';

  @override
  String get statsChurches => 'Churches';

  @override
  String get statsMembers => 'Members';

  @override
  String get statsActiveUsers => 'Opened in 7 days';

  @override
  String get statsChurchesEditing => 'Churches editing in 7 days';

  @override
  String get statsNone => 'No stats yet';

  @override
  String get statsMoreInConsole => 'Usage and error details are in the Firebase console';

  @override
  String get notifReminder => 'Serving reminders';

  @override
  String get notifReminderWeeklySub => 'Mondays, a list of this week’s serving';

  @override
  String notifReminderDayBeforeSub(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days before you serve',
      one: 'The day before you serve',
    );
    return '$_temp0';
  }

  @override
  String notifReminderBothSub(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Mondays and $days days before you serve',
      one: 'Mondays and the day before you serve',
    );
    return '$_temp0';
  }

  @override
  String get notifReminderWeekly => 'Mondays';

  @override
  String get notifReminderDaysLead => '';

  @override
  String notifReminderDaysTrail(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'days before',
      one: 'day before',
    );
    return '$_temp0';
  }

  @override
  String notifReminderTimeFooter(int first, int last) {
    return 'You can pick both. $first to $last days.';
  }

  @override
  String get notifReminderHour => 'Reminder time';

  @override
  String hourMorning(int hour) {
    return '$hour a.m.';
  }

  @override
  String get hourMidnight => '12 midnight';

  @override
  String hourDawn(int hour) {
    return '$hour a.m.';
  }

  @override
  String get hourNoon => '12 noon';

  @override
  String hourAfternoon(int hour) {
    return '$hour p.m.';
  }

  @override
  String hourEvening(int hour) {
    return '$hour p.m.';
  }

  @override
  String get notifRosterChange => 'Schedule changes';

  @override
  String get notifRosterOversight => 'Schedule changes in every service';

  @override
  String get notifRosterChangeSub => 'When you’re added to or removed from serving';

  @override
  String get notifMemberJoined => 'Team member joined';

  @override
  String get notifMemberJoinedSub => 'When someone joins with an invite';

  @override
  String get notifMemberLeft => 'Team member left';

  @override
  String get notifMemberLeftSub => 'When someone leaves the church';

  @override
  String get notifThisChurch => 'Notifications for this church';

  @override
  String get notifPermissionOff => 'Notifications are off. Turn them on in Settings.';

  @override
  String get notifEnable => 'Turn on notifications';

  @override
  String get notifAskTitle => 'Know when you’re serving';

  @override
  String get notifAskBody =>
      'You’ll also hear when the schedule changes, plus a reminder of the week’s serving every Monday evening';

  @override
  String get notifNextTitle => 'Get reminded before you serve';

  @override
  String notifNextBody(String date) {
    return 'You’ll also hear when the schedule changes. You’re next serving on $date';
  }

  @override
  String get notifNextBodyToday => 'You’ll also hear when the schedule changes. You’re serving today';

  @override
  String get notifSeenByArrangers => 'Those who arrange serving can see whether you have notifications on';

  @override
  String notifRosterSeenByArrangers(String kind) {
    return 'Those who arrange serving can see whether you have “$kind” notifications on';
  }

  @override
  String get notifAskLater => 'Not now';

  @override
  String get notifCardHide => 'Don’t show again';

  @override
  String get notifOpenSettings => 'Turn on in system settings';

  @override
  String get notifNotAllowed => 'Notifications aren’t on yet. When asked, tap “Allow.”';

  @override
  String get notifRegisterFailed => 'Notifications aren’t set up yet. The app will try again next time you open it.';

  @override
  String get notifTroubleTitle => 'Notifications aren’t working yet';

  @override
  String get notifTroubleRetry => 'Try again';

  @override
  String get notifTroubleOther => 'This phone can’t turn on notifications right now. Update the app and try again.';

  @override
  String get pushView => 'View';

  @override
  String nameTaken(String name) {
    return 'Someone here is already called $name';
  }

  @override
  String get staffDuties => 'Roles';

  @override
  String get joinService => 'Add to a service';

  @override
  String leaveService(String service) {
    return 'Remove from $service';
  }

  @override
  String get noneChosen => 'None';

  @override
  String zoneSwitch(String service) {
    return 'Team member of $service';
  }

  @override
  String zoneLeft(String service) {
    return 'No longer in $service';
  }

  @override
  String renameNoAccount(String name) {
    return '$name is a team member without an account';
  }

  @override
  String get eventRosterGone => 'Can’t find this event’s schedule';

  @override
  String get eventRoster => 'Schedule';

  @override
  String eventRosterPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$_temp0';
  }

  @override
  String get arrangeEventRoster => 'Arrange serving';

  @override
  String get eventNameFirst => 'Enter a name first';

  @override
  String get eventRosterEmpty => 'No roles yet';

  @override
  String get addEventStaff => 'Add team members';

  @override
  String get copyDuties => 'Copy from another event';

  @override
  String get copyDutiesHeader => 'Copy roles from which event?';

  @override
  String get copyDutiesNone => 'No other event schedules yet';

  @override
  String dutiesCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Added $count roles',
      one: 'Added 1 role',
    );
    return '$_temp0';
  }

  @override
  String get noZoneYet => 'You’re not in any services yet. Ask an admin to add you.';

  @override
  String welcomeWaitTitle(String church) {
    return 'Welcome to $church';
  }

  @override
  String get welcomeWaitBody => 'Once an admin adds you to a service, you’ll see the schedule here.';

  @override
  String get waitsForZone => 'No services yet';

  @override
  String waitingForZone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count team members have no services yet',
      one: '1 team member has no services yet',
    );
    return '$_temp0';
  }

  @override
  String get inviteZones => 'Team member of these services';

  @override
  String get inviteZonesFooter => 'With none checked, they won’t see any schedules until you add them to a service.';

  @override
  String get photoImport => 'Import schedule';

  @override
  String get photoImportAction => 'Import schedule';

  @override
  String get photoIntro => 'AI reads photos, PDF, Word and Excel files';

  @override
  String photoRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count imports left this month',
      one: '1 import left this month',
    );
    return '$_temp0 · resets on the 1st';
  }

  @override
  String get photoTake => 'Take photo';

  @override
  String get photoPick => 'Choose photo';

  @override
  String get photoPickFile => 'Choose file';

  @override
  String get filePdfTooLarge => 'PDF is over 20 MB. Use screenshots instead.';

  @override
  String get fileOfficeTooLarge => 'Word or Excel file is over 10 MB. Save it as a PDF.';

  @override
  String get fileTooMuch => 'Too much in this file. Keep only the schedule and try again.';

  @override
  String get fileTooManyPages => 'File is over 10 pages. Keep only the schedule pages.';

  @override
  String get fileLocked => 'File has a password. Remove it or use screenshots.';

  @override
  String get fileUnreadable => 'Can’t open this file. Try another or use screenshots.';

  @override
  String get fileFailed => 'Couldn’t read this file. Try clear screenshots.';

  @override
  String get fileOfficeUnavailable => 'Can’t read Word or Excel right now. Save it as a PDF and try again.';

  @override
  String photoRecognizing(String elapsed) {
    return 'Reading · $elapsed so far';
  }

  @override
  String get photoRecognizingHint => 'Usually takes about a minute';

  @override
  String photoStillRecognizing(String elapsed) {
    return 'Still reading · $elapsed so far';
  }

  @override
  String get photoStillRecognizingHint => 'Taking longer than usual. Just a moment more.';

  @override
  String photoChurchLimit(int limit) {
    String _temp0 = intl.Intl.pluralLogic(
      limit,
      locale: localeName,
      other: 'This month’s $limit imports are used up',
      one: 'This month’s 1 import is used up',
    );
    return '$_temp0. More on the 1st of next month.';
  }

  @override
  String get photoPlatformOff => 'AI reading is paused this month and resumes next month';

  @override
  String get photoTooLarge => 'Photo is too large. Crop it to just the table and try again.';

  @override
  String get photoFailed => 'Couldn’t read this photo. Try a clearer one.';

  @override
  String get photoUnavailable => 'AI reading isn’t available right now. Try again later.';

  @override
  String get importPreview => 'Preview';

  @override
  String importFixFirst(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count things to fix',
      one: '1 thing to fix',
    );
    return '$_temp0';
  }

  @override
  String get importNoDay => 'Date unclear';

  @override
  String importWhoIs(String name) {
    return 'Who is “$name”?';
  }

  @override
  String get importAddAllStaff => 'Add those not found as team members';

  @override
  String importApplied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Imported $count days',
      one: 'Imported 1 day',
    );
    return '$_temp0';
  }

  @override
  String importEventsHeader(int count) {
    return 'Events · $count selected';
  }

  @override
  String get importEventOnCalendar => 'Already on the calendar';

  @override
  String get importEventNoDate => 'No date found';

  @override
  String get importSkipEvent => 'Don\'t import this event';

  @override
  String importApplyBoth(int days, int events) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    String _temp1 = intl.Intl.pluralLogic(
      events,
      locale: localeName,
      other: '$events events',
      one: '1 event',
    );
    return 'Import $_temp0, $_temp1';
  }

  @override
  String importApplyEvents(int events) {
    String _temp0 = intl.Intl.pluralLogic(
      events,
      locale: localeName,
      other: '$events events',
      one: '1 event',
    );
    return 'Import $_temp0';
  }

  @override
  String importAppliedBoth(int days, int events) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    String _temp1 = intl.Intl.pluralLogic(
      events,
      locale: localeName,
      other: '$events events',
      one: '1 event',
    );
    return 'Imported $_temp0, $_temp1';
  }

  @override
  String importAppliedEvents(int events) {
    String _temp0 = intl.Intl.pluralLogic(
      events,
      locale: localeName,
      other: '$events events',
      one: '1 event',
    );
    return 'Imported $_temp0';
  }

  @override
  String importEventsFailed(String names) {
    return 'Not imported: $names';
  }

  @override
  String get importNothing => 'No upcoming dates found in the schedule';

  @override
  String get importNotInList => 'Not on the team member list (added as written, not linked to an account)';

  @override
  String importNear(String names) {
    return 'Similar names on the list: $names';
  }

  @override
  String get importAmbiguous => 'Not sure who this is (not linked to an account)';

  @override
  String get importUnknownDuties => 'This service doesn’t have these roles';

  @override
  String get importPastDays => 'Past dates, not imported';

  @override
  String get importBadRows => 'Unreadable rows';

  @override
  String get jsonHint => 'Paste the AI\'s whole reply here';

  @override
  String get next2 => 'Preview';

  @override
  String get calConnect => 'Connect Google Calendar';

  @override
  String get calReconnect => 'Reconnect';

  @override
  String get calNeedsReconnectStaff => 'Can’t load the calendar right now. Ask an admin to reconnect it.';

  @override
  String get calPickCalendar => 'Choose a calendar';

  @override
  String get calDisconnect => 'Disconnect';

  @override
  String get calDisconnectTitle => 'Disconnect Google Calendar?';

  @override
  String get calDisconnectBody =>
      'Events added in the app or with a schedule stay. Other Google Calendar events are no longer shown.';

  @override
  String get calConnectNote => 'It only reads and writes the calendar you choose';

  @override
  String get calConnectScopes => 'On Google’s screen, leave every permission ticked';

  @override
  String get calConnectNoteCard => 'If your church already uses it, bring it in here';

  @override
  String get calReconnectGoogle => 'Reconnect Google Calendar';

  @override
  String get calReconnectNote => 'Access has expired. It syncs again once reconnected.';

  @override
  String get calConnectorLeft => 'The person who connected it is no longer an admin';

  @override
  String get calConnectorOut => 'The person who connected it has left the church';

  @override
  String get calConnectorWithdrew => 'The person who connected it disconnected it';

  @override
  String get calTakeOver => 'Connect it myself';

  @override
  String get calTakeOverTitle => 'Connect Google Calendar yourself';

  @override
  String calTakeOverAccountNote(String calendar) {
    return 'To use another account, first share “$calendar” with it in Google Calendar, with the permission “Make changes and see event details”';
  }

  @override
  String calTakeOverNote(String calendar) {
    return 'It only reads and writes “$calendar”';
  }

  @override
  String calTakeOverReadonly(String calendar) {
    return 'This account can’t edit “$calendar”';
  }

  @override
  String get calStillSyncing => 'The calendar is still syncing';

  @override
  String get calOtherAccount => 'Use another account';

  @override
  String get calTakenOver => 'Google Calendar is now connected by you';

  @override
  String calConnectedBy(String name) {
    return 'Connected by $name';
  }

  @override
  String get calConnectedByYou => 'Connected by you';

  @override
  String get calNotAdminNote => 'You’re no longer an admin. The church’s calendar still syncs with this account.';

  @override
  String get calPickNote => 'Events then sync with Google Calendar';

  @override
  String get calStepAccount => 'Sign in with the church’s Google account';

  @override
  String get calStepPermissions => 'Tick every permission';

  @override
  String get calStepCalendar => 'Choose the church’s calendar';

  @override
  String get calStepCalendarNote => 'Not a personal one: team members see all its events';

  @override
  String get calGoToGoogle => 'Continue to Google';

  @override
  String get calNotConnectedYet => 'Google Calendar isn’t connected yet';

  @override
  String get calTryAgain => 'Try again';

  @override
  String get calConnectLater => 'Not now';

  @override
  String get googleCalendar => 'Google Calendar';

  @override
  String get calPrimary => 'The account’s main calendar';

  @override
  String get calPickFooter => 'Team members see every event in this calendar';

  @override
  String get calPrimaryTitle => 'Use the account’s main calendar?';

  @override
  String get calPrimaryBody => 'Team members will see everything in it, including private events';

  @override
  String get calPrimaryUse => 'Use';

  @override
  String get calNoEvents => 'No events this month';

  @override
  String calNoEventsFiltered(String filter) {
    return 'No “$filter” events this month';
  }

  @override
  String get calShowAllEvents => 'Show all events';

  @override
  String get calNoEventsMine => 'No events related to me this month';

  @override
  String get calNoEventsThatDay => 'No events this day';

  @override
  String get calAllDay => 'All day';

  @override
  String get calGoogleOnly => 'Change this event in Google Calendar';

  @override
  String get calNewEvent => 'New event';

  @override
  String get calNewEventGroup => 'Add to which group?';

  @override
  String get calEditEvent => 'Edit event';

  @override
  String get calTitle => 'Event name';

  @override
  String get calLocation => 'Location';

  @override
  String get calStart => 'Starts';

  @override
  String get calEnd => 'Ends';

  @override
  String get calDelete => 'Delete event';

  @override
  String calDeleted(String title) {
    return 'Deleted $title';
  }

  @override
  String get calOutOfDate => 'That didn’t go through. The calendar just changed. Check it, then try again.';

  @override
  String get calSaved => 'Event saved';

  @override
  String get calRecurThis => 'This event';

  @override
  String get calRecurFollowing => 'This and following events';

  @override
  String get calRecurAll => 'All events';

  @override
  String get calRecurDeleteThis => 'Delete this event';

  @override
  String get calRecurDeleteFollowing => 'Delete this and following events';

  @override
  String get calRecurDeleteAll => 'Delete all events';

  @override
  String get calRecurSaveTitle => 'Save recurring event';

  @override
  String get calRecurDeleteTitle => 'Delete recurring event';

  @override
  String get calPrevMonth => 'Previous month';

  @override
  String get calNextMonth => 'Next month';

  @override
  String get prevMeetingDay => 'Previous meeting';

  @override
  String get nextMeetingDay => 'Next meeting';

  @override
  String get calMonthAndList => 'Month and list';

  @override
  String get calHideMonth => 'List only';

  @override
  String get calPickMonth => 'Choose month';

  @override
  String get calThisMonth => 'This month';

  @override
  String get calendarSetting => 'Calendar';

  @override
  String get support => 'Support Martha, sit';

  @override
  String get supportVerse =>
      'At the present time your plenty will supply what they need, so that in turn their plenty will supply what you need. The goal is equality, as it is written: “The one who gathered much did not have too much, and the one who gathered little did not have too little.”';

  @override
  String get supportVerseSource => '2 Corinthians 8:14–15 (NIV)';

  @override
  String get supportInvite =>
      'Every church can use it for free. If you have some to spare, you’re welcome to help share the server costs.';

  @override
  String get supportTips => 'One-time support';

  @override
  String get supportMonthly => 'Monthly support';

  @override
  String supportPerMonth(String price) {
    return '$price/month';
  }

  @override
  String get supportRestore => 'Restore purchases';

  @override
  String get supportRate => 'Support us with a rating';

  @override
  String supportMonthlyTerms(String store) {
    return 'Renews automatically every month. Cancel anytime in your $store subscriptions.';
  }

  @override
  String get manageSubscription => 'Manage subscription';

  @override
  String get supportThanks => 'Thank you for your support';

  @override
  String get supportThanksBody => 'Your support helps cover the server costs';

  @override
  String get supportPending => 'Processing payment';

  @override
  String get supportFailed => 'Payment didn’t go through. You weren’t charged.';

  @override
  String get supportUnavailable => 'Can’t reach the store right now. Try again later.';

  @override
  String get supportComingSoon => 'Support in the app is coming soon';

  @override
  String get supporterBadge => 'Supporter';

  @override
  String get appIcon => 'App icon';

  @override
  String get appIconSupporterOnly => 'Monthly supporters can change the app icon';

  @override
  String supportMonthlyTermsAndIcons(String store) {
    return 'Monthly supporters can change the app icon. Renews automatically every month. Cancel anytime in your $store subscriptions.';
  }

  @override
  String get appIconDefault => 'Default';

  @override
  String get appIconGreen => 'Green';

  @override
  String get appIconPurple => 'Purple';

  @override
  String get appIconNight => 'Night';

  @override
  String get goHome => 'Go home';

  @override
  String get churchNotFound => 'Can’t find this church';

  @override
  String get churchEntryNotMember => 'Ask an admin for an invite link';

  @override
  String get churchUrlCopy => 'Copy church URL';

  @override
  String get addToHome => 'Add to Home Screen';

  @override
  String get addToHomeIosNote =>
      'On iPhone, icons already added won’t update. After changing the name or logo, delete the icon and add it again.';

  @override
  String get addToHomeLater => 'Not now';

  @override
  String addToHomeDone(String name) {
    return 'Added. From now on, tap the “$name” icon on your phone to open it.';
  }

  @override
  String get addToHomeIntro => 'Next time, tap the icon on your Home Screen to open the schedule';

  @override
  String addToHomeBrowserGuide(String device, String browser) {
    return '$device · $browser guide';
  }

  @override
  String get addToHomeChooseBrowser => 'Looks different?';

  @override
  String get addToHomeChooseGuide => 'Choose a guide';

  @override
  String get addToHomeSafariLayoutTitle => 'Safari layout';

  @override
  String get addToHomeSafariLayoutHint => 'Pick based on the buttons in your toolbar';

  @override
  String get addToHomeSafariMoreChoice => 'I see “⋯”';

  @override
  String get addToHomeSafariShareChoice => 'I see the Share icon';

  @override
  String get addToHomeSafariMoreShare => 'Tap “⋯,” then “Share”';

  @override
  String get addToHomeSafariDirectShareHint =>
      'The address bar can be at the top or bottom. Look for the square with an up arrow.';

  @override
  String get addToHomeInApp => 'In-app browser';

  @override
  String get addToHomeOtherBrowser => 'Other browser';

  @override
  String get addToHomeScreenshotNote => 'Tap the circled button in your browser';

  @override
  String get addToHomeAddressBar => 'Address bar';

  @override
  String get addToHomeChromeShare => 'Tap the Share icon next to the address bar';

  @override
  String get addToHomeChromeShareHint => 'Not the “⋯” menu, and not “Share Chrome”';

  @override
  String get addToHomeChromeScroll => 'Don’t see it? Expand the share sheet, then scroll down.';

  @override
  String get addToHomeSafariShare => 'Tap the Share icon in Safari';

  @override
  String get addToHomeFirefoxShare => 'Tap the Share icon in the address bar';

  @override
  String get addToHomeIpadMore => 'On iPad, if you don’t see this option, tap “More” in the share sheet first';

  @override
  String get addToHomeSelectAdd => 'Tap “Add to Home Screen”';

  @override
  String get addToHomeShareMore =>
      'If you only see a row of icons, tap “View More” first. On older versions, scroll down.';

  @override
  String get addToHomeIosConfirm =>
      'If there’s an “Open as Web App” switch, leave it on. Then tap “Add” in the top right.';

  @override
  String get addToHomeOpenTitle => 'Go to your Home Screen and tap the new icon';

  @override
  String addToHomeMenu(String browser) {
    return 'Tap the $browser menu';
  }

  @override
  String get addToHomeChromeInstall => 'Install and create shortcut → Install';

  @override
  String get addToHomeChromeInstallHint =>
      'Older versions may say “Add to Home screen” or “Install app.” Choose Install, not Create shortcut.';

  @override
  String get addToHomeFirefoxInstallHint =>
      'Then follow your phone’s prompts. If you only see “Add to Home screen,” it may only create a browser shortcut.';

  @override
  String get addToHomeTrouble => 'Can’t find “Add to Home Screen”?';

  @override
  String get addToHomeSafariTrouble =>
      'Swipe the share sheet up to see more actions. Still can’t find it? Tap “Edit Actions” at the bottom.';

  @override
  String addToHomeExternalTitle(String browser) {
    return 'Open in $browser first';
  }

  @override
  String addToHomeExternalHint(String browser) {
    return 'Copy the church URL, paste it into the $browser address bar, then continue the guide';
  }

  @override
  String get addToHomeEmbeddedHint => 'You’re viewing this page inside an app. Switch to your phone’s browser first.';

  @override
  String get addToHomeUnknownHint => 'Try the steps below';

  @override
  String addToHomeCopiedForBrowser(String browser) {
    return 'Copied. Open $browser and paste it into the address bar.';
  }

  @override
  String get addToHomePhoneOnly => 'Open the church URL on your phone, then add it to your Home Screen';

  @override
  String get addToHomeNotificationsAfter =>
      'After opening it from your Home Screen, turn on notifications in Settings to get serving notifications';

  @override
  String get addToHomeIosShare => 'Share';

  @override
  String get addToHomeIosAdd => 'Add';

  @override
  String addToHomeIosOpen(String name) {
    return 'Tap the “$name” icon on your phone to open it, then sign in again';
  }

  @override
  String get addToHomeAndroidAdd => 'Add to Home screen';

  @override
  String get addToHomeAndroidInstall => 'Install';

  @override
  String addToHomeAndroidOpen(String name) {
    return 'Tap the “$name” icon on your phone to open it';
  }

  @override
  String get addToHomeCardBody => 'Open it in one tap and get serving notifications';

  @override
  String get addToHomeCardHide => 'Don’t show again';

  @override
  String get notifNeedsHomeScreen => 'Add to your Home Screen first to get notifications';

  @override
  String get churchLink => 'Home page link';

  @override
  String get churchLinkNone => 'Not set';

  @override
  String get churchLinkTitle => 'Title';

  @override
  String get churchLinkBody => 'Description (optional)';

  @override
  String get churchLinkUrl => 'Link';

  @override
  String get churchLinkNeedsTitle => 'Enter a title';

  @override
  String get churchLinkNeedsHttps => 'Enter a link that starts with https://';

  @override
  String get churchLinkRemove => 'Remove home page link';

  @override
  String get churchLinkRemoved => 'Home page link removed';

  @override
  String get churchLinkOpens => 'Opens in browser';

  @override
  String get linkSource => 'Update it daily (optional)';

  @override
  String get linkSourceUrl => 'Content URL (JSON)';

  @override
  String get linkFetchTime => 'Daily update time';

  @override
  String get linkSourceFooter => 'Replaced with that day’s once a day, at the time set.';

  @override
  String get linkSourceFormat => 'About the format';

  @override
  String linkSourceUpdated(String time) {
    return 'Last updated: $time';
  }

  @override
  String linkSourceFailed(String reason) {
    return 'Last fetch failed: $reason';
  }

  @override
  String linkSourceFetched(String title) {
    return 'Saved. Fetched “$title.”';
  }

  @override
  String get linkErrTimeout => 'The site didn’t respond within 30 seconds';

  @override
  String get linkErrTooLarge => 'Content is larger than 64 KB';

  @override
  String get linkErrBadFormat => 'Content isn’t complete JSON with date, title, body, and link';

  @override
  String get linkErrNotHttps => 'The URL or a redirect isn’t https';

  @override
  String linkErrHttp(String status) {
    return 'The site returned an error ($status)';
  }

  @override
  String get linkErrNetwork => 'Couldn’t reach the site';

  @override
  String get linkErrUnknown => 'Something went wrong. Try again.';

  @override
  String get webhook => 'Connect other systems';

  @override
  String get webhookRowSub => 'For example, pass changes on to a LINE group';

  @override
  String get webhookUrl => 'Webhook URL';

  @override
  String get webhookNeedsHttps => 'Enter a URL that starts with https://';

  @override
  String get webhookCalendar => 'Calendar changes';

  @override
  String get webhookCalendarHint => 'Events added, edited, or deleted';

  @override
  String get webhookRoster => 'Schedule changes';

  @override
  String get webhookRosterHint => 'Changes within a few minutes are sent together';

  @override
  String get webhookWhichEvents => 'Which events';

  @override
  String get webhookWhichEventsAll => 'All';

  @override
  String get webhookEventsAll => 'All events';

  @override
  String webhookWhichEventsCount(int count) {
    return '$count selected';
  }

  @override
  String get webhookWeekly => 'Weekly schedule';

  @override
  String get webhookWeeklyOff => 'Off';

  @override
  String get webhookWeeklyFooter => 'Sends the next 7 days\' schedules to the webhook URL every week';

  @override
  String get webhookWeeklySendNow => 'Send now';

  @override
  String get webhookWeeklySendNowFooter => 'Sends the next 7 days\' schedules once now; the weekly one still goes';

  @override
  String get webhookWeeklySendBusy => 'Already sending. Try again in a moment';

  @override
  String get webhookWeeklyDay => 'Day';

  @override
  String webhookWeeklyWeekday(String weekday) {
    return '$weekday';
  }

  @override
  String webhookWeeklyWhen(String day, String hour) {
    return '$day, $hour';
  }

  @override
  String get webhookWeeklyHour => 'Time';

  @override
  String get webhookWhen => 'When to send';

  @override
  String get webhookWhenNow => 'Right away';

  @override
  String webhookWhenDaily(String hour) {
    return 'Daily, $hour';
  }

  @override
  String get webhookWhenNowFooter => 'Changes are sent within a few minutes';

  @override
  String get webhookWhenDailyFooter => 'A day\'s changes are sent as one notice at this time';

  @override
  String get webhookWeeklyServices => 'Which services';

  @override
  String get webhookFooter =>
      'When the calendar or a schedule changes, Martha, sit sends what changed to this URL, and it can also send the schedules once a week. Receive it with a tool such as n8n or Make to pass it on to a LINE group or elsewhere.';

  @override
  String get webhookGuide => 'Setup guide';

  @override
  String get webhookTest => 'Send test';

  @override
  String webhookLast(String time, String result) {
    return 'Last sent: $time · $result';
  }

  @override
  String get webhookOk => 'Succeeded';

  @override
  String webhookHttp(String status) {
    return 'Responded $status';
  }

  @override
  String get webhookTimeout => 'Timed out';

  @override
  String get webhookNetwork => 'Couldn’t connect';

  @override
  String get webhookRotate => 'Replace secret';

  @override
  String get webhookRotateTitle => 'Replace secret?';

  @override
  String get webhookRotateMessage => 'The old secret stops working right away. The receiver needs to use the new one.';

  @override
  String get webhookRotateAction => 'Replace';

  @override
  String get webhookSecretTitle => 'Signing secret';

  @override
  String get webhookSecretShow => 'Show';

  @override
  String get webhookSecretHide => 'Hide';

  @override
  String get webhookSecretFooter => 'Use this secret to check that notifications come from Martha, sit.';

  @override
  String get webhookCopySecret => 'Copy';

  @override
  String get webhookSecretCopied => 'Secret copied';

  @override
  String get webhookSecretChanged => 'Secret replaced';

  @override
  String get webhookOff => 'Disconnect';

  @override
  String get webhookOffTitle => 'Disconnect?';

  @override
  String get webhookOffMessage => 'The URL and secret will be deleted. You’ll need to set it up again.';

  @override
  String get webhookOffAction => 'Disconnect';

  @override
  String get exportData => 'Export data';

  @override
  String get exported => 'Exported';

  @override
  String get exportCsvFile => 'Schedules.csv';

  @override
  String get exportCsvDate => 'Date';

  @override
  String get exportCsvService => 'Service or event';

  @override
  String get exportCsvRole => 'Role';

  @override
  String get exportCsvPeople => 'Team members';

  @override
  String get errMoveInvalid => 'This isn’t a move file. Make sure you chose the right file.';

  @override
  String get errMoveTooLarge =>
      'More than 2,000 team members or 20,000 schedules can’t be moved automatically. Open an issue for marthasit on GitHub.';

  @override
  String get moveFromSelfHost => 'Move from old version';

  @override
  String get moveIntro =>
      'Run the move command in the old version’s (church-staff-pwa) Cloud Shell, then upload the move file it makes. The church is created only after you confirm the preview.';

  @override
  String get movePickFile => 'Choose move file';

  @override
  String get moveHowTo => 'How to make the move file';

  @override
  String get moveReading => 'Reading move file…';

  @override
  String get moveContents => 'Move file contents';

  @override
  String get moveMembers => 'Team members';

  @override
  String moveMembersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$_temp0';
  }

  @override
  String get moveRosters => 'Schedules';

  @override
  String moveRostersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count schedules',
      one: '1 schedule',
    );
    return '$_temp0';
  }

  @override
  String get moveServices => 'Services';

  @override
  String get moveWhoAmI => 'Which one is you?';

  @override
  String get moveWhoAmIFooter =>
      'Pick yourself to bring your schedules and small groups from the old version to this account. Otherwise the old you becomes another person who hasn’t signed in yet.';

  @override
  String get moveCreate => 'Create church and move';

  @override
  String moveDone(String church) {
    return 'Created “$church”';
  }

  @override
  String get noAccount => 'No account';

  @override
  String noAccountCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people have no account',
      one: '1 person has no account',
    );
    return '$_temp0';
  }

  @override
  String claimTitle(String church) {
    return 'Join $church?';
  }

  @override
  String get claimBody => 'Your serving from before has moved to Martha, sit.';

  @override
  String claimByNameTitle(String name) {
    return 'Are you “$name” on the schedules?';
  }

  @override
  String claimByNameBody(String name) {
    return 'If so, what’s scheduled for “$name”, and their services, become yours';
  }

  @override
  String claimSmallGroups(String groups) {
    return 'Small groups: $groups';
  }

  @override
  String claimServe(String service, String duty) {
    return '$service: $duty';
  }

  @override
  String get claimByNameYes => 'That’s me';

  @override
  String get claimByNameNo => 'Not me';

  @override
  String claimByNameDone(String name) {
    return '“$name”’s schedules are yours now';
  }

  @override
  String get claimJoin => 'Join';

  @override
  String get claimDecline => 'Don’t join';

  @override
  String get movedPasswordNote =>
      'Moved from the old version? Sign up for a new account with the same email. If it’s a Google address, you can also sign in with Google.';

  @override
  String get pendingDelete => 'Delete this record';

  @override
  String pendingDeleteTitle(String name) {
    return 'Delete the record for “$name”?';
  }

  @override
  String get pendingDeleteBody => 'They won’t be able to claim it by email. Their name stays on schedules.';

  @override
  String get pendingDeleted => 'Deleted';

  @override
  String get pendingRenamed => 'Renamed';

  @override
  String get claimAskEntry => 'Already on the schedule?';

  @override
  String get claimAskPick => 'Which one is you?';

  @override
  String claimAskTitle(String name) {
    return 'Are you “$name”?';
  }

  @override
  String claimAskBody(String name) {
    return 'Once an admin confirms, what “$name” serves, and their services, become yours';
  }

  @override
  String get claimAskSend => 'Send';

  @override
  String claimAskWaiting(String name) {
    return 'Waiting for an admin to confirm you’re “$name”';
  }

  @override
  String claimAsksCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people say they’re on the schedule',
      one: '1 person says they’re on the schedule',
    );
    return '$_temp0';
  }

  @override
  String claimAskSays(String name) {
    return 'Says they’re “$name”';
  }

  @override
  String get claimAskConfirm => 'Confirm';

  @override
  String claimAskConfirmLabel(String name) {
    return 'Confirm $name';
  }

  @override
  String claimAskDenyLabel(String name) {
    return 'Decline $name';
  }

  @override
  String get claimAskDenied => 'Declined';

  @override
  String get mergePending => 'Merge with a team member without an account';

  @override
  String get mergePendingFooter => 'If they were already on the schedule, merging brings back what they serve';

  @override
  String get mergePendingPick => 'Choose a team member without an account';

  @override
  String mergePendingTitle(String pending, String member) {
    return 'Are $pending and $member the same person?';
  }

  @override
  String mergePendingSameName(String name) {
    return 'Are these two $name the same person?';
  }

  @override
  String get mergePendingBody => 'Once merged, they can’t be separated';

  @override
  String get presetIdentities => 'Church role once they join';

  @override
  String mergePendingIdentities(String name, String identities, String member) {
    return 'The church roles set for $name, $identities, will be added to $member';
  }

  @override
  String get mergePendingAction => 'Merge';

  @override
  String get merged => 'Merged';

  @override
  String get mergeSuggestion => 'Also listed by this name, without an account';

  @override
  String mergeSuggestionLabel(String name) {
    return 'Merge $name';
  }

  @override
  String get fundingTitle => 'This month’s support';

  @override
  String fundingProgress(String available, String target) {
    return '$available / $target';
  }

  @override
  String fundingBalanceShort(String amount) {
    return 'So far, $amount short';
  }

  @override
  String get fundingBalanceEven => 'So far, income and costs are even';

  @override
  String fundingBalanceOver(String amount) {
    return 'So far, $amount ahead';
  }

  @override
  String fundingBalanceOverMonths(String amount, int months) {
    String _temp0 = intl.Intl.pluralLogic(
      months,
      locale: localeName,
      other: '$months more months',
      one: '1 more month',
    );
    return 'So far, $amount ahead, enough for about $_temp0';
  }

  @override
  String fundingCarried(String amount) {
    return 'Includes $amount carried over from earlier months';
  }

  @override
  String get fundingCosts => 'Server costs';

  @override
  String fundingTarget(String amount) {
    return 'Monthly goal $amount';
  }

  @override
  String get fundingTargetUpdating => 'Updating the monthly goal…';

  @override
  String get fundingCostsHeader => 'Costs';

  @override
  String get fundingCostsFooter =>
      'Update when prices change. Enter what was actually paid. Yearly items are split evenly across the months; a one-time item counts only in the month it was paid, and one paid at the end of a month can be entered as the next month. Names and amounts are shown on the support page.';

  @override
  String get supportRecords => 'Support payments';

  @override
  String supportRecordsMonth(String month, int count) {
    return '$month: $count';
  }

  @override
  String get supportKindAll => 'All';

  @override
  String get supportKindOnce => 'One-time';

  @override
  String get supportKindMonthly => 'Monthly';

  @override
  String get paidOnWeb => 'Website';

  @override
  String get supportRefunded => 'Refunded';

  @override
  String supportMonthSplit(String once, String monthly) {
    return 'One-time $once · Monthly $monthly';
  }

  @override
  String get supportRecordsNone => 'No support payments yet';

  @override
  String get fundingMonthsHeader => 'Recent months';

  @override
  String fundingMonthValue(String received, String target) {
    return '$received / $target';
  }

  @override
  String get costAdd => 'Add item';

  @override
  String get costEdit => 'Cost item';

  @override
  String get costName => 'Name';

  @override
  String get costAmount => 'Amount';

  @override
  String get costPerMonth => 'Monthly';

  @override
  String get costPerYear => 'Yearly';

  @override
  String get costPerOnce => 'One-time';

  @override
  String get costPaidMonth => 'Month paid (for example 2026-10)';

  @override
  String get costStartMonth => 'Counts from month (for example 2026-11; empty is 2026-10)';

  @override
  String costValueOnce(String amount) {
    return '$amount · one-time';
  }

  @override
  String costValueMonth(String amount) {
    return '$amount · monthly';
  }

  @override
  String costValueYear(String amount) {
    return '$amount · yearly';
  }

  @override
  String moneyTwd(String amount) {
    return 'NT\$$amount';
  }

  @override
  String moneyUsd(String amount) {
    return 'US\$$amount';
  }

  @override
  String get currencyTwd => 'NT\$';

  @override
  String get currencyUsd => 'US\$';

  @override
  String get fundingWhereItGoes => 'Where it goes each month';

  @override
  String get fundingYearlySplit => 'Yearly costs are split across the months';

  @override
  String get fundingRatesBy => 'Exchange rates: Exchange Rate API';

  @override
  String get fundingSpent => 'Costs';

  @override
  String get fundingReceivedAll => 'Support received';

  @override
  String get fundingDetailShort => 'Short';

  @override
  String get fundingDetailOver => 'Ahead';

  @override
  String get importAdvanced => 'Advanced';

  @override
  String get importCopyPrompt => 'Copy AI prompt';

  @override
  String get importPromptCopied => 'Copied. Send it to an AI with the schedule, then paste the JSON it replies with';

  @override
  String get importPhotoFormatError =>
      'The recognized result isn’t in the right format. Recognize again or use advanced JSON.';

  @override
  String get importJsonSyntaxError => 'Invalid JSON. Paste the AI’s whole reply.';

  @override
  String get importJsonEdit => 'Edit JSON';

  @override
  String get importJsonArrayRequired => 'Enter a JSON array';

  @override
  String get importEditDate => 'Edit date';

  @override
  String get importEditDuty => 'Edit role';

  @override
  String get importDutyLabel => 'Role';

  @override
  String get importPeopleLines => 'Names';

  @override
  String get importAddEventAction => 'Add occasion';

  @override
  String get importEditEvent => 'Edit occasion';

  @override
  String get importConflict => 'The schedule has changed. Review the differences again before applying.';

  @override
  String get importScopeChanged => 'The church or account changed. Import again.';

  @override
  String importRow(int number) {
    return 'Row $number';
  }

  @override
  String get importDateLabel => 'Date';

  @override
  String get importDateMissing => 'Tap to pick';

  @override
  String get importFixDuty => 'Fix role';

  @override
  String get importPeopleArrayHint => 'people must be an array of names';

  @override
  String get importFixEvent => 'Fix occasion';

  @override
  String importChangeDuty(String role, String before, String after) {
    return '$role: $before → $after';
  }

  @override
  String importRemoveEvent(String name) {
    return 'Remove occasion: $name';
  }

  @override
  String importChangedColor(String before, String after) {
    return '$before → $after';
  }

  @override
  String get importNoChange => 'No changes to assignments';

  @override
  String get importNoCandidate => 'Not found';

  @override
  String importCandidates(String names) {
    return 'Suggested: $names';
  }

  @override
  String get importNamesNoMatch => 'Names not matched yet';

  @override
  String get importNamesMatched => 'Matched';

  @override
  String get importGuestsHeader => 'Not on the team, name only';

  @override
  String importFromPhoto(String name) {
    return 'Schedule says “$name”';
  }

  @override
  String importAddStaffTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Add $count team members',
      one: 'Add 1 team member',
    );
    return '$_temp0';
  }

  @override
  String get importRepairSettings => 'Fix church settings (optional)';

  @override
  String get importNoSettingsChange => 'This won’t change team members or church settings';

  @override
  String importAddConfiguredDuty(String role, String service) {
    return 'Add “$role” to $service roles';
  }

  @override
  String importAddCommonEvent(String name, String service) {
    return 'Add “$name” to $service common occasions';
  }

  @override
  String importNotCommonEvent(String name) {
    return 'Not a common occasion: $name';
  }

  @override
  String get importChangesHeader => 'Changes to apply';

  @override
  String importSummaryAdd(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count added',
      one: '1 added',
    );
    return '$_temp0';
  }

  @override
  String importSummaryChange(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changed',
      one: '1 changed',
    );
    return '$_temp0';
  }

  @override
  String importSummaryReplace(String names) {
    return 'Replaces $names';
  }

  @override
  String get importBlankHeader => 'Roles left blank in the schedule';

  @override
  String importBlankNone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count blank days, not scheduled',
      one: '1 blank day, not scheduled',
    );
    return '$_temp0';
  }

  @override
  String importBlankSome(int scheduled, int off) {
    return '$scheduled TBD, $off not scheduled';
  }

  @override
  String importBlankAll(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days TBD',
      one: '1 day TBD',
    );
    return '$_temp0';
  }

  @override
  String importBlankDays(String role) {
    return '$role: blank days';
  }

  @override
  String importBlankHint(String role) {
    return 'Check the days that need $role';
  }

  @override
  String get importBlankOff => 'Not scheduled';

  @override
  String importSummaryDrop(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count not scheduled',
      one: '1 not scheduled',
    );
    return '$_temp0';
  }

  @override
  String importOffMovedRow(String day) {
    return 'Service moved to $day';
  }

  @override
  String importOffRead(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Read $count names',
      one: 'Read 1 name',
    );
    return '$_temp0';
  }

  @override
  String get importKeepOriginal => 'Keep current';

  @override
  String importKeepToggleLabel(String name) {
    return 'Apply changes to $name';
  }

  @override
  String importRequiredField(String field) {
    return 'Enter $field';
  }

  @override
  String get importColor => 'Color';

  @override
  String get importIssueRowObject => 'Each row needs a date and duties';

  @override
  String get importIssueRowFields => 'A row can only have a date, duties, and occasions';

  @override
  String get importIssueDate => 'Enter a valid date, like 2026-12-06';

  @override
  String get importIssueDuplicateDate => 'Duplicate date. Combine them into one row.';

  @override
  String get importIssueDutiesArray => 'Duties must be a list, inside [ ]';

  @override
  String importIssueDutyFields(int index) {
    return 'Role $index: only a role name and people are allowed';
  }

  @override
  String importIssueRole(int index) {
    return 'Role $index: needs a name that no other role uses';
  }

  @override
  String importIssuePeopleArray(int index) {
    return 'Role $index: names must be a list with no blank names; use [] if no one is serving';
  }

  @override
  String importIssueDuplicatePeople(int index) {
    return 'Role $index: the same name appears twice';
  }

  @override
  String get importIssueEventsArray => 'Occasions must be a list, inside [ ]';

  @override
  String importIssueEventObject(int index) {
    return 'Occasion $index: needs a name and a color';
  }

  @override
  String importIssueEventName(int index) {
    return 'Occasion $index: needs a name that no other occasion uses';
  }

  @override
  String importIssueEventColor(int index) {
    return 'Pick a color for occasion $index';
  }

  @override
  String get appRunningVersion => 'Current version';

  @override
  String appVersionWithFix(String version, int patch) {
    return '$version · fix $patch';
  }

  @override
  String get appVersionDevelopment => 'Development build (no release yet)';

  @override
  String get updateRequiredTitle => 'Please update Martha, sit';

  @override
  String get updateRequiredBody => 'This version is too old. Update it to keep using the app.';

  @override
  String updateRequiredOpen(String store) {
    return 'Update in $store';
  }

  @override
  String get updateRequiredWebBody => 'This version is too old. Reload to keep using the app.';

  @override
  String get updateRequiredWebReload => 'Reload';

  @override
  String get appUpdateCheck => 'Check for updates';

  @override
  String get appUpdateChecking => 'Checking…';

  @override
  String get appUpdateApply => 'Reload';

  @override
  String get appUpdateApplying => 'Updating…';

  @override
  String get saving => 'Saving…';

  @override
  String get notSaved => 'Not saved yet';

  @override
  String get appUpdateCurrent => 'You’re on the latest version';

  @override
  String get appUpdateReady => 'A new version is available';

  @override
  String get appUpdateFinishEditing => 'You have unsaved changes. Save them, then update.';

  @override
  String get appUpdateFinishEditingNote => 'Save what you’re editing first';

  @override
  String get appUpdateFailed => 'Couldn’t update. Check your connection and try again.';

  @override
  String get appUpdateScopeChanged => 'The account or church changed. Check for updates again.';

  @override
  String get appUpdateCheckFirst => 'Check for updates first';

  @override
  String get rosterShowMore => 'Show more';

  @override
  String get rosterShowPrevious => 'Earlier schedules';

  @override
  String get rosterNoEarlier => 'No earlier schedules';

  @override
  String get pickerGuestNames => 'Filled in before';

  @override
  String get serviceSettingsSaved => 'Service updated';

  @override
  String get serviceSyncOriginalEvent => 'Original occasion';

  @override
  String get serviceSyncOriginalDuty => 'Original role';

  @override
  String serviceFutureSyncTitle(String from, String to) {
    return 'Sync “$from” to “$to”';
  }

  @override
  String serviceFutureSyncSaved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Synced $count future schedules',
      one: 'Synced 1 future schedule',
    );
    return '$_temp0';
  }

  @override
  String get serviceSyncFutureRosters => 'Sync future schedules';

  @override
  String get rosterFutureChangesNone => 'No future schedules need changes';

  @override
  String get rosterFutureChangesFooter => 'Only saved schedules from tomorrow on are changed';

  @override
  String get rosterFutureChangesConflict => 'An item with the same name already exists. Change it first.';

  @override
  String get rosterApplyFutureChanges => 'Apply changes';

  @override
  String get rosterRemoveFutureGuest => 'Not on later dates';

  @override
  String rosterRemoveFutureGuestTitle(String name) {
    return 'Take “$name” off later dates';
  }

  @override
  String rosterFutureGuestRemoved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Taken off $count dates',
      one: 'Taken off 1 date',
    );
    return '$_temp0';
  }

  @override
  String rosterFutureDutyChange(String role, String before, String after) {
    return '$role: $before → $after';
  }

  @override
  String rosterFutureEventChange(String before, String after) {
    return '$before → $after';
  }

  @override
  String get errConflict => 'Another team member just changed this. Reload and make your change again.';

  @override
  String get errOfflineReadOnly => 'You’re offline. Connect to save changes.';

  @override
  String get errTooManyChanges => 'You can change up to 500 schedules at a time. Make the changes in smaller batches.';

  @override
  String get errTooManyLedDuties => 'You’ve reached the limit of what you can lead, so you can’t add another duty.';

  @override
  String get errDutyHasLead => 'This duty already has someone leading it.';

  @override
  String get undoDone => 'Undone';

  @override
  String get undoFailed => 'Couldn’t undo. Try again.';

  @override
  String get offlineReadOnlyBanner => 'Offline. Showing what was last loaded. Connect to save changes.';

  @override
  String get calendarCached => 'Showing what was last loaded';

  @override
  String calendarReadAt(String time) {
    return 'Updated $time';
  }

  @override
  String get calDescription => 'Event details';

  @override
  String get calDuplicate => 'Duplicate event';

  @override
  String get calPastEvents => 'Past events';

  @override
  String get homeUpcomingEvents => 'Upcoming events';

  @override
  String get homeServicesViewAll => 'See All';

  @override
  String get allServicesTitle => 'All services';

  @override
  String get linkErrNotToday => 'The source hasn’t posted today’s content yet';

  @override
  String linkSourceToday(String reason) {
    return 'Today’s content didn’t update: $reason';
  }

  @override
  String get linkSourceRetry => 'Update now';

  @override
  String get listSeparator => ', ';

  @override
  String get listStretchSeparator => '; ';

  @override
  String labelValue(String label, String value) {
    return '$label: $value';
  }

  @override
  String nameIsYou(String name) {
    return '$name (you)';
  }

  @override
  String get churchListSeparator => ', ';

  @override
  String dayWithEvents(String day, String events) {
    return '$day, $events';
  }

  @override
  String get dotSeparator => ' · ';

  @override
  String get churchStatus => 'Status';

  @override
  String get timeZone => 'Time zone';

  @override
  String timeZoneChangeTitle(String city) {
    return 'Switch to $city time?';
  }

  @override
  String get timeZoneChangeBody => 'Event times will show in the new time zone. Schedule dates stay the same.';

  @override
  String timeZoneChange(String city) {
    return 'Switch to $city time';
  }

  @override
  String churchLocalTime(String city) {
    return 'Church local time ($city)';
  }

  @override
  String calendarTimeZoneDiffers(String zone, String city) {
    return 'This calendar is set to $zone, not the church’s time zone ($city). Calendar times follow the church’s time zone.';
  }

  @override
  String get cityAuckland => 'Auckland';

  @override
  String get citySydney => 'Sydney';

  @override
  String get cityMelbourne => 'Melbourne';

  @override
  String get cityTokyo => 'Tokyo';

  @override
  String get citySeoul => 'Seoul';

  @override
  String get cityTaipei => 'Taipei';

  @override
  String get cityHongKong => 'Hong Kong';

  @override
  String get citySingapore => 'Singapore';

  @override
  String get cityKualaLumpur => 'Kuala Lumpur';

  @override
  String get cityLondon => 'London';

  @override
  String get cityToronto => 'Toronto';

  @override
  String get cityNewYork => 'New York';

  @override
  String get cityChicago => 'Chicago';

  @override
  String get cityDenver => 'Denver';

  @override
  String get cityVancouver => 'Vancouver';

  @override
  String get cityLosAngeles => 'Los Angeles';

  @override
  String get cityBrisbane => 'Brisbane';

  @override
  String get cityBangkok => 'Bangkok';

  @override
  String get cityJakarta => 'Jakarta';

  @override
  String get cityBerlin => 'Berlin';

  @override
  String get cityParis => 'Paris';

  @override
  String get cityPhoenix => 'Phoenix';

  @override
  String get cityHonolulu => 'Honolulu';

  @override
  String get cityGuam => 'Guam';

  @override
  String get cityBeijing => 'Beijing';

  @override
  String get cityManila => 'Manila';

  @override
  String get cityPerth => 'Perth';

  @override
  String get citySaoPaulo => 'São Paulo';

  @override
  String get cityRome => 'Rome';

  @override
  String get cityMadrid => 'Madrid';

  @override
  String get cityLisbon => 'Lisbon';

  @override
  String get cityBuenosAires => 'Buenos Aires';

  @override
  String get signInMethods => 'Sign-In Methods';

  @override
  String get signInMethodPassword => 'Email and password';

  @override
  String get linkGoogle => 'Link a Google Account';

  @override
  String get linkedGoogle => 'Google account linked';

  @override
  String get linkApple => 'Link an Apple Account';

  @override
  String get linkedApple => 'Apple account linked';

  @override
  String get unlink => 'Unlink';

  @override
  String unlinkTitle(String method) {
    return 'Unlink $method?';
  }

  @override
  String unlinkBody(String email) {
    return 'You won’t be able to sign in to this account with $email anymore';
  }

  @override
  String get errCredentialInUse =>
      'That account already has its own Martha, sit account. To link it, sign in with it and delete that account first.';

  @override
  String get onlineRefundHeader => 'Online support refunds';

  @override
  String get onlineRefundFooter =>
      'After refunding a payment in ECPay’s back office, enter its merchant order number to take it off the server costs';

  @override
  String get onlineRefundAdd => 'Take off a refund';

  @override
  String get onlineRefundOrderNo => 'Merchant order number (MerchantTradeNo)';

  @override
  String get onlineRefundApply => 'Take it off';

  @override
  String onlineRefunded(String month, String amount) {
    return 'Took $amount off $month';
  }

  @override
  String get onlineRefundNotFound =>
      'No online support payment has that order number. Check it in ECPay’s back office.';

  @override
  String get photoAiTitle => 'Read schedules with AI';

  @override
  String get photoAiBody =>
      'Your schedule and your church’s team list go to Google’s Gemini to be read. Google doesn’t use them to train AI.';

  @override
  String get photoAiAgree => 'Agree and continue';

  @override
  String onlineRefundAlready(String month) {
    return 'This one was already taken off $month';
  }

  @override
  String get identitySmallGroupLead => 'Small group leader';

  @override
  String identitySmallGroupLeadOf(String group) {
    return '$group small group leader';
  }

  @override
  String canSmallGroupLead(String group) {
    return 'Runs $group\'s events, fills in its attendance and adds or removes its team members';
  }

  @override
  String get smallGroups => 'Small groups';

  @override
  String get addSmallGroup => 'Add a small group';

  @override
  String get smallGroupName => 'Small group name';

  @override
  String smallGroupOfService(String service) {
    return 'A small group of $service';
  }

  @override
  String get smallGroupMeets => 'Meets';

  @override
  String get meetsNotSet => 'Not set';

  @override
  String meetsWeekly(String weekday) {
    return 'Every $weekday';
  }

  @override
  String meetsBiweekly(String weekday) {
    return 'Every other $weekday';
  }

  @override
  String get meetsEveryWeek => 'Every week';

  @override
  String get meetsEveryOtherWeek => 'Every other week';

  @override
  String get meetsEveryMonth => 'Monthly';

  @override
  String meetsMonthly(String weeks, String weekday) {
    return 'Monthly: $weekday, weeks $weeks';
  }

  @override
  String meetsWeekOfMonth(int n, String weekday) {
    return '$weekday, week $n';
  }

  @override
  String get serviceStartWeek => 'Starting';

  @override
  String get thisWeek => 'This week';

  @override
  String get nextWeek => 'Next week';

  @override
  String get weekAfterNext => 'Week after next';

  @override
  String get nextMeeting => 'Next meeting';

  @override
  String get assignSmallGroupLead => 'Assign a leader';

  @override
  String get smallGroupLeadUnassigned => 'None';

  @override
  String get deleteSmallGroup => 'Delete small group';

  @override
  String deleteSmallGroupTitle(String name) {
    return 'Delete “$name”?';
  }

  @override
  String smallGroupDeleted(String name) {
    return 'Deleted “$name”';
  }

  @override
  String get attendance => 'Attendance';

  @override
  String get attendanceSub => 'Those who fill it in are reminded at 9 PM on the day';

  @override
  String get attendanceHeader => 'Attendance';

  @override
  String attendanceCount(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString people',
      one: '1 person',
    );
    return '$_temp0';
  }

  @override
  String get attendanceMissing => 'Not filled in';

  @override
  String get attendanceNone => 'No meeting';

  @override
  String get attendanceFill => 'Fill in attendance';

  @override
  String get attendanceCountField => 'How many came';

  @override
  String get attendanceNote => 'Note';

  @override
  String get attendanceNewcomersField => 'Newcomers';

  @override
  String get attendanceDecisionsField => 'Decisions';

  @override
  String attendanceNewcomers(int count) {
    return 'Newcomers $count';
  }

  @override
  String attendanceDecisions(int count) {
    return 'Decisions $count';
  }

  @override
  String get attendanceExtrasOver => 'Can\'t be more than how many came';

  @override
  String attendanceNoDuty(String duties) {
    return 'No one on $duties that day';
  }

  @override
  String get attendanceNoMeeting => 'We didn\'t meet';

  @override
  String get attendanceNoDays => 'No meetings to fill in yet';

  @override
  String get attendanceNoMeets => 'No meeting time set yet';

  @override
  String get attendanceOtherDay => 'Fill in another date';

  @override
  String get attendanceOff => 'Off';

  @override
  String get fill => 'Fill in';

  @override
  String get attendanceListedOnDay => 'Meetings show up here on the day';

  @override
  String get attendanceSetFillers => 'Set who reports';

  @override
  String attendanceOverviewMissing(int count) {
    return '$count not filled in yet';
  }

  @override
  String get attendanceOverviewDone => 'All filled in';

  @override
  String get attendanceTodayWaiting => 'Today’s not filled in yet';

  @override
  String get attendanceRemind => 'Remind';

  @override
  String get attendanceExport => 'Export';

  @override
  String get attendanceCsvFile => 'Attendance.csv';

  @override
  String get attendanceCsvGroup => 'Meeting';

  @override
  String get attendanceCsvCount => 'Attendance';

  @override
  String get attendanceCsvNote => 'Note';

  @override
  String get rosterTable => 'Table';

  @override
  String get planWholeTable => 'See whole schedule';

  @override
  String get serveCountsTitle => 'Times served';

  @override
  String serveCountsMonths(String from, String to) {
    return '$from–$to';
  }

  @override
  String get serveCountsAll => 'All services and events';

  @override
  String serveCountsDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String serveCountsWeeks(int weeks) {
    return '$weeks weeks in a row';
  }

  @override
  String serveCountsTwice(int duties, int days, String more) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    String _temp1 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    String _temp2 = intl.Intl.selectLogic(
      more,
      {
        'true': '$duties duties, 2 or more on $_temp0',
        'other': '$duties duties, 2 on $_temp1',
      },
    );
    return '$_temp2';
  }

  @override
  String serveCountsBoth(String weeks, String twice) {
    return '$weeks · $twice';
  }

  @override
  String get serveCountsNone => 'No one arranged yet';

  @override
  String get attendanceRemindSent => 'Reminded';

  @override
  String attendanceRemindNobody(String names) {
    return 'No one can receive the reminder for $names';
  }

  @override
  String get attendanceRemindNoOne => 'No one can receive the reminder';

  @override
  String attendanceRemindSomeNobody(String names) {
    return 'Reminded\nNo one can receive the reminder for $names';
  }

  @override
  String attendanceInfoLabel(String name) {
    return '$name reporting settings';
  }

  @override
  String get attendanceRemindSetup => 'Settings';

  @override
  String get attendanceTogether => 'Met together with';

  @override
  String attendanceWith(String name) {
    return 'With $name';
  }

  @override
  String attendanceOf(String name) {
    return '$name attendance';
  }

  @override
  String get attendanceFillers => 'Reported by';

  @override
  String get ministryAttendanceFillers => 'Who reports attendance';

  @override
  String get gatherings => 'Other gatherings';

  @override
  String get addGathering => 'Add a gathering';

  @override
  String get gatheringName => 'Name';

  @override
  String get deleteGathering => 'Delete this gathering';

  @override
  String gatheringDeleted(String name) {
    return 'Deleted “$name”';
  }

  @override
  String get attendancePrevWeek => 'Previous week';

  @override
  String get attendanceNextWeek => 'Next week';

  @override
  String get errRemindedToday => 'Already reminded today';

  @override
  String get errCoverAway => 'They can’t serve that day. Ask someone else.';

  @override
  String get errTogetherFilled => 'A group you picked already has that day’s attendance';

  @override
  String get notifAttendance => 'Attendance reminders';

  @override
  String get notifAttendanceSub => 'At 9 PM on a meeting day and the day after, when nobody has filled it in';

  @override
  String get churchEntryCanAsk => 'Ask to join, and you’re in once an admin accepts.';

  @override
  String get askToJoin => 'Ask to join';

  @override
  String askToJoinTitle(String church) {
    return 'Ask to join $church';
  }

  @override
  String get joinNoteLabel => 'Note to the admin (optional)';

  @override
  String get joinNoteHint => 'e.g. I’m Ming from the worship team';

  @override
  String get joinRequestSent => 'Request sent';

  @override
  String get joinRequestPending => 'Request sent. You’ll join once an admin accepts it.';

  @override
  String welcomeAskedToJoin(String church) {
    return 'Asked to join $church. Waiting for an admin.';
  }

  @override
  String get withdrawJoinRequest => 'Cancel request';

  @override
  String get joinRequestWithdrawn => 'Request canceled';

  @override
  String get joinRequestRejected => 'This request wasn’t accepted. Please contact the church directly.';

  @override
  String get askAgain => 'Ask again';

  @override
  String get joinVerifyFirst => 'Verify your email to ask to join';

  @override
  String joinRequestsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people asked to join',
      one: '1 person asked to join',
    );
    return '$_temp0';
  }

  @override
  String joinRequestAskedOn(String date) {
    return 'Asked $date';
  }

  @override
  String get allowJoin => 'Accept';

  @override
  String get declineJoin => 'Decline';

  @override
  String allowJoinLabel(String name) {
    return 'Accept $name';
  }

  @override
  String declineJoinLabel(String name) {
    return 'Decline $name’s request';
  }

  @override
  String joinAllowedToast(String name) {
    return '$name joined';
  }

  @override
  String joinDeclinedToast(String name) {
    return 'Declined $name’s request';
  }

  @override
  String get errRequestsClosed => 'This church isn’t taking requests to join. Ask an admin for an invite link.';

  @override
  String get errRequestGone => 'This request was canceled or has expired';

  @override
  String get takesJoinRequests => 'Requests to join';

  @override
  String get takesJoinRequestsFooter => 'Anyone with this link can ask, and joins once an admin accepts';

  @override
  String get joinRequestLink => 'Link to ask to join';

  @override
  String get joinRequestLinkCopied => 'Link copied';

  @override
  String get notifJoinRequest => 'Requests to join';

  @override
  String get notifJoinRequestSub => 'When someone asks to join the church';

  @override
  String get notifListEmpty => 'No notifications in the last 30 days';

  @override
  String get notifRead => 'Read';

  @override
  String get notifMarkAllRead => 'Mark all as read';

  @override
  String get notifDeleteAll => 'Delete all';

  @override
  String get notifSettings => 'Notification settings';

  @override
  String get notifUnread => 'Unread';

  @override
  String get notifUnreadLabel => 'Notifications, some unread';

  @override
  String get notifJustNow => 'Just now';

  @override
  String notifMinutesAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes ago',
      one: '1 minute ago',
    );
    return '$_temp0';
  }

  @override
  String notifHoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours ago',
      one: '1 hour ago',
    );
    return '$_temp0';
  }

  @override
  String get planWeeksAction => 'Edit';

  @override
  String get planWeeksTitle => 'Arrange serving';

  @override
  String get planShowPreviousMonth => 'Show previous month';

  @override
  String planWeeksTitleOne(String duty) {
    return 'Arrange $duty';
  }

  @override
  String planNotifyAsk(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Notify $count people?',
      one: 'Notify 1 person?',
    );
    return '$_temp0';
  }

  @override
  String planNotifyOff(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people have notifications off',
      one: '1 person has notifications off',
    );
    return '$_temp0';
  }

  @override
  String get planNotifyNow => 'Notify';

  @override
  String planNotifyAction(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Notify $count People',
      one: 'Notify 1 Person',
    );
    return '$_temp0';
  }

  @override
  String planUndoTip(String shortcut) {
    return 'Undo ($shortcut)';
  }

  @override
  String planNotified(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Notified $count people',
      one: 'Notified 1 person',
    );
    return '$_temp0';
  }

  @override
  String planNotifiedLater(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people will be notified at 7 AM',
      one: '1 person will be notified at 7 AM',
    );
    return '$_temp0';
  }

  @override
  String planOpenDay(String day) {
    return 'Open $day';
  }

  @override
  String pickerMonthCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Serving $count more times this month',
      one: 'Serving once more this month',
    );
    return '$_temp0';
  }

  @override
  String pickerWeeksRunning(int count) {
    return 'Served each of the last $count weeks';
  }

  @override
  String pickerNotFilled(String names) {
    return '$names haven\'t filled in days they can\'t serve';
  }

  @override
  String planEmptyCells(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count empty',
      one: '1 empty',
    );
    return '$_temp0';
  }

  @override
  String pickerSameDay(String what) {
    return 'Same day: $what';
  }

  @override
  String planDutiesThatDay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count duties this day',
      one: '1 duty this day',
    );
    return '$_temp0';
  }

  @override
  String pickerSameService(String duties) {
    return 'Also here: $duties';
  }

  @override
  String gettingStartedAs(String identity) {
    return 'Get started · $identity';
  }

  @override
  String get gettingStartedArrange => 'Arrange the schedule';

  @override
  String get gettingStartedArrangeBody => 'Arrange several weeks, then tell your team once';

  @override
  String get gettingStartedArrangeByName => 'Type names in, even before your team has joined';

  @override
  String gettingStartedAddStaff(String group) {
    return 'Add team members to $group';
  }

  @override
  String gettingStartedPlan(String service) {
    return 'Arrange $service\'s schedule';
  }

  @override
  String gettingStartedMeets(String group) {
    return 'Set when $group meets';
  }

  @override
  String get gettingStartedAddStaffAny => 'Add team members to a service';

  @override
  String get gettingStartedSmallGroups => 'Create small groups';

  @override
  String get gettingStartedSmallGroupsBody => 'Optional · leaders add their own members and report attendance';

  @override
  String get gettingStartedLogoBody => 'Optional · shown on the invite page and home';

  @override
  String get gettingStartedInviteWaiting => 'Invite sent, waiting for your team to join';

  @override
  String get gettingStartedDone => 'Done';

  @override
  String gettingStartedNext(String step) {
    return 'Next: $step';
  }

  @override
  String get gettingStartedHide => 'Don’t show again';

  @override
  String get guides => 'Guides';

  @override
  String get howToUse => 'How to use';

  @override
  String get discardChangesTitle => 'Discard changes?';

  @override
  String get discardChanges => 'Discard changes';

  @override
  String get keepEditing => 'Keep editing';

  @override
  String get ministryEvents => 'Events';

  @override
  String get addAnotherLead => 'Add another lead';

  @override
  String get unavailableTitle => 'Days I can\'t serve';

  @override
  String get phoneCalendar => 'Add my serving to my calendar';

  @override
  String get phoneCalendarIphone => 'Add to iPhone Calendar';

  @override
  String get phoneCalendarMac => 'Add to Mac Calendar';

  @override
  String get phoneCalendarGoogle => 'Use Google Calendar';

  @override
  String get phoneCalendarFooter => 'Changes to the schedule show up here too, but not right away';

  @override
  String get phoneCalendarReset => 'Reset link';

  @override
  String get phoneCalendarResetFooter => 'Anyone with the link can see when you serve, so don\'t share it';

  @override
  String get phoneCalendarResetTitle => 'Reset link?';

  @override
  String get phoneCalendarResetMessage => 'The old link will stop working, and you\'ll need to add the calendar again';

  @override
  String get phoneCalendarResetAction => 'Reset';

  @override
  String get phoneCalendarResetDone => 'Link reset';

  @override
  String get linkCopied => 'Link copied';

  @override
  String get phoneCalendarStepSend => 'Send the link to your computer';

  @override
  String get phoneCalendarStepOpen => 'Open Google Calendar on the computer';

  @override
  String get phoneCalendarStepAdd => 'Next to \"Other calendars\" on the left, click +, then \"From URL\"';

  @override
  String get phoneCalendarStepPaste => 'Paste the link and click \"Add calendar\"';

  @override
  String get phoneCalendarGoogleFooter =>
      'You can\'t add it in the Google Calendar app, only on a computer. Once added, it shows on your phone too. Changes to the schedule show up as well, but not right away.';

  @override
  String get memberUnavailable => 'Days they can\'t serve';

  @override
  String get unavailableHint =>
      'Tap a day to mark it, or drag across several. Only those who arrange serving see them.';

  @override
  String get unavailableMarked => 'Days I can\'t';

  @override
  String get unavailableNote => 'Reason';

  @override
  String get unavailableNoteHint => 'Optional, e.g. traveling';

  @override
  String get unavailableNoteFooter => 'Reasons are optional; those who arrange serving see them when picking people';

  @override
  String get unavailableAddNote => 'Add a reason';

  @override
  String get unavailableAddNoteAndCan => 'Add a reason or available roles';

  @override
  String get unavailableCanDay => 'Still available this day for';

  @override
  String get unavailableCanDays => 'Still available these days for';

  @override
  String unavailableCanDo(String duties) {
    return 'Still available for: $duties';
  }

  @override
  String unavailableNoteCanDo(String note, String duties) {
    return '$note · Still available for: $duties';
  }

  @override
  String get pickerCanDo => 'Available for this role';

  @override
  String pickerCanDoBecause(String note) {
    return '$note · Available for this role';
  }

  @override
  String unavailableOverviewCan(String duties) {
    return 'still available for $duties';
  }

  @override
  String unavailableOverviewCanOn(String day, String duties) {
    return '$day: still available for $duties';
  }

  @override
  String unavailableOverviewCanWrap(String text) {
    return ' ($text)';
  }

  @override
  String get unavailableServing => 'You\'re already serving on these days';

  @override
  String get unavailableServingFooter => 'Whoever arranges it will see you can\'t make it';

  @override
  String unavailableServedTitle(String day, String duties) {
    return 'You\'re serving on $day\n$duties';
  }

  @override
  String get unavailableServedMessage => 'If you can\'t make it, find a cover or swap first.';

  @override
  String unavailableDayServing(String day, String duties) {
    return '$day, you\'re serving: $duties';
  }

  @override
  String get pickerUnavailable => 'Can\'t serve this day';

  @override
  String pickerUnavailableBecause(String note) {
    return 'Can\'t serve this day: $note';
  }

  @override
  String swapAway(String name, String day) {
    return '$name can\'t serve $day';
  }

  @override
  String swapAwayBecause(String name, String day, String note) {
    return '$name can\'t serve $day: $note';
  }

  @override
  String swapNotDone(String why) {
    return '$why, can\'t swap';
  }

  @override
  String dutyUpdatedUnavailable(String duty, String names) {
    return 'Updated $duty · $names can\'t serve this day';
  }

  @override
  String get planAskUnavailable => 'Ask for days they can\'t serve';

  @override
  String rosterImageTitle(String service, String month) {
    return '$service · $month';
  }

  @override
  String rosterImageChanges(String date, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes',
      one: '1 change',
    );
    return '$_temp0 since shared on $date';
  }

  @override
  String rosterImageUpdated(String date) {
    return 'Updated since shared on $date';
  }

  @override
  String rosterImageMarkChanges(String date) {
    return 'Mark changes since $date';
  }

  @override
  String get share => 'Share';

  @override
  String get planAskWhich => 'Which months to ask about?';

  @override
  String get planAskPick => 'Tap the first and the last month';

  @override
  String get planMonthArranged => 'Arranged';

  @override
  String get planAskStart => 'Start';

  @override
  String get planAskEnd => 'End';

  @override
  String planAskNotifyMonths(String months) {
    return 'Ask about $months';
  }

  @override
  String planAskConfirm(int count, String months) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ask $count team members for the days they can\'t serve in $months?',
      one: 'Ask 1 team member for the days they can\'t serve in $months?',
    );
    return '$_temp0';
  }

  @override
  String planAskMonths(String from, String to) {
    return '$from–$to';
  }

  @override
  String get planAskSend => 'Ask';

  @override
  String get homeUnavailableAsked => 'Mark days you can\'t serve';

  @override
  String unavailableSendMonth(String month) {
    return 'Send $month';
  }

  @override
  String unavailableMonthAllFree(String month) {
    return 'I can serve all of $month';
  }

  @override
  String unavailableMonthSent(String month) {
    return '$month sent';
  }

  @override
  String unavailableMonthsLeft(String months) {
    return 'Still to send: $months';
  }

  @override
  String unavailableHomeLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count months left to send',
      one: '1 month left to send',
    );
    return '$_temp0';
  }

  @override
  String get unavailableSent => 'Sent';

  @override
  String unavailableAskedMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Fill in these $count months',
      one: 'Fill in this month',
    );
    return '$_temp0';
  }

  @override
  String get unavailableSendNote => 'Fill in what you know. You can change it after sending.';

  @override
  String planAskRound(String months, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$months · $count yet to reply',
      one: '$months · 1 yet to reply',
    );
    return '$_temp0';
  }

  @override
  String planAskRoundDone(String months) {
    return '$months · Everyone replied';
  }

  @override
  String planAskRoundTitle(String months) {
    return 'Days they can\'t serve, $months';
  }

  @override
  String planAskWaiting(int count) {
    return 'Yet to reply · $count';
  }

  @override
  String planAskFilledHeader(int count) {
    return 'Replied · $count';
  }

  @override
  String planAskDaysOff(String days) {
    return 'Can\'t serve $days';
  }

  @override
  String get unavailableOverviewTitle => 'Days people can\'t serve';

  @override
  String unavailableOverviewOff(int count) {
    return 'Can\'t serve some days · $count';
  }

  @override
  String unavailableOverviewNoAccount(int count) {
    return 'No account · $count';
  }

  @override
  String get unavailableChanged => 'Someone just changed these. Showing the latest.';

  @override
  String get unavailableHintFor => 'Tap a day to mark it, or drag across several.';

  @override
  String unavailableOverviewFree(int count) {
    return 'Free every day · $count';
  }

  @override
  String planAskDaysOffBecause(String days, String note) {
    return 'Can\'t serve $days: $note';
  }

  @override
  String planAskPartly(String month) {
    return 'Sent through $month';
  }

  @override
  String planAskPartlyDaysOff(String month, String days) {
    return 'Sent through $month · Can\'t serve $days';
  }

  @override
  String planAskDayWeekday(String date, String weekday) {
    return '$weekday, $date';
  }

  @override
  String get planAskAllFree => 'Free every day';

  @override
  String planAskRemind(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Remind these $count',
      one: 'Remind 1 person',
    );
    return '$_temp0';
  }

  @override
  String get notifSwap => 'Covers and swaps';

  @override
  String get notifSwapSub => 'Covering, swapping, and days you can’t serve';

  @override
  String get notifEvent => 'Events';

  @override
  String get notifEventSub => 'When an event is added or canceled';

  @override
  String get notifNightHold => 'Notifications after 10 p.m. are sent at 7 a.m. the next day';

  @override
  String get swapMenu => 'Find a cover or swap';

  @override
  String get myDutyHere => 'You\'re on';

  @override
  String get swapAskCover => 'I can\'t make it';

  @override
  String get swapAskCoverSub =>
      'Goes to the team members on the list who are free that day; the first to say “I\'ll do it” takes it';

  @override
  String get swapAskSwap => 'Swap with another week';

  @override
  String get swapAskSwapSub => 'Pick a day and the person on it; you swap once they accept';

  @override
  String get swapAskAnyone => 'Ask anyone free';

  @override
  String get swapAskOne => 'Ask one person';

  @override
  String get swapAskOneSub => 'Pick one person to ask; it’s theirs once they say I’ll do it';

  @override
  String swapSoon(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Only $days days left; please tell the lead yourself too',
      one: 'Only 1 day left; please tell the lead yourself too',
    );
    return '$_temp0';
  }

  @override
  String get swapSoonToday => 'You’re on today; please tell the lead yourself too';

  @override
  String swapPickCoverListed(String duty) {
    return '$duty team';
  }

  @override
  String get swapNoOne => 'Nobody else to ask';

  @override
  String swapAskedOne(String name) {
    return 'Asked $name; it’s theirs once they say I’ll do it';
  }

  @override
  String swapPendingOne(String name) {
    return 'Asked $name to cover; no answer yet';
  }

  @override
  String swapAskedCover(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Asked $count team members; you\'ll hear when someone takes it',
      one: 'Asked 1 team member; you\'ll hear when someone takes it',
    );
    return '$_temp0';
  }

  @override
  String swapAskedSwap(String name) {
    return 'Asked $name; you swap once they accept';
  }

  @override
  String swapPickTitle(String duty) {
    return 'Swap $duty with whom?';
  }

  @override
  String get swapNoDays => 'Nobody can swap with you later';

  @override
  String get swapPendingCover => 'Asked for a cover; nobody has taken it yet';

  @override
  String swapPendingSwap(String name) {
    return 'Asked $name to swap; no answer yet';
  }

  @override
  String get swapWithdraw => 'Take back';

  @override
  String get swapWithdrawn => 'Taken back';

  @override
  String get swapRequestTitle => 'Cover or swap';

  @override
  String get swapWaitingForYou => 'Waiting on you';

  @override
  String swapCoverAsks(String name) {
    return '$name asks you to cover';
  }

  @override
  String get homeOpenCovers => 'Not taken yet';

  @override
  String homeCoverLooking(String name) {
    return '$name is looking for a cover';
  }

  @override
  String swapSwapAsks(String name) {
    return '$name asks to swap with you';
  }

  @override
  String get swapYouGet => 'You take';

  @override
  String swapTheyGet(String name) {
    return '$name takes';
  }

  @override
  String get swapTake => 'I\'ll do it';

  @override
  String get swapAccept => 'Accept';

  @override
  String get swapDecline => 'Can\'t';

  @override
  String get swapTook => 'You\'re covering it';

  @override
  String get swapTraded => 'Swapped';

  @override
  String get swapDeclined => 'Replied that you can\'t';

  @override
  String swapStatusTaken(String name) {
    return '$name has taken it';
  }

  @override
  String get swapStatusMine => 'You took it';

  @override
  String swapStatusWithdrawn(String name) {
    return '$name took this request back';
  }

  @override
  String get swapStatusVoided => 'This request no longer stands: the schedule changed, or the day has passed';

  @override
  String get swapStatusDeclined => 'You said you can\'t';

  @override
  String get errSwapClosed => 'This request has closed';

  @override
  String get swapOutCover => 'Cover asked';

  @override
  String get swapOutTold => 'Can\'t make it';

  @override
  String get swapToldCover => 'Told the leads and team you can\'t make it';

  @override
  String get swapOutSwap => 'Swap asked';

  @override
  String get family => 'Family';

  @override
  String familyCount(int count) {
    return '$count';
  }

  @override
  String get familyAdd => 'Add Family';

  @override
  String familyMe(String name) {
    return '$name (You)';
  }

  @override
  String get familyWaiting => 'Waiting for them to accept';

  @override
  String get familyFooter =>
      'Your family\'s serving shows on your Home. When family without an account are scheduled, you\'re notified too.';

  @override
  String familyMoveOutLabel(String name) {
    return 'Remove $name from family';
  }

  @override
  String get familyWithdraw => 'Take back';

  @override
  String familyWithdrawLabel(String name) {
    return 'Withdraw the invite to $name';
  }

  @override
  String familyMovedOut(String name) {
    return 'Removed $name from family';
  }

  @override
  String familyMoveOutAsk(String name) {
    return 'Remove $name from family?';
  }

  @override
  String familyTakeOutLabel(String name, String family) {
    return 'Remove $name from the family of $family';
  }

  @override
  String familyTakeOutAsk(String name, String family) {
    return 'Remove $name from the family of $family?';
  }

  @override
  String familyAsksYou(String name) {
    return '$name wants to add you as family';
  }

  @override
  String get familyDecline => 'Decline';

  @override
  String familyDeclineLabel(String name) {
    return 'Decline $name\'s family invite';
  }

  @override
  String familyAcceptLabel(String name) {
    return 'Accept $name\'s family invite';
  }

  @override
  String get myFamilyServicesTitle => 'Upcoming for You and Family';

  @override
  String serviceDutyCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count roles',
      one: '1 role',
    );
    return '$_temp0';
  }

  @override
  String serviceItemCount(int count) {
    return '$count';
  }

  @override
  String get servicePartNone => 'None';

  @override
  String get noService => 'No service';

  @override
  String get noServiceDay => 'No service this day';

  @override
  String noServiceAsk(String day) {
    return 'No service on $day?';
  }

  @override
  String noServiceTold(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The $count people on it will be notified',
      one: 'The 1 person on it will be notified',
    );
    return '$_temp0';
  }

  @override
  String noServiceDone(String day) {
    return 'No service on $day';
  }

  @override
  String get restoreService => 'Restore service';

  @override
  String get noServiceReason => 'Reason';

  @override
  String get noServiceReasonTitle => 'Why there’s no service';

  @override
  String get noServiceReasonHint => 'Holiday break, joint service…';

  @override
  String noServiceBecause(String reason) {
    return 'No service · $reason';
  }

  @override
  String get moveDay => 'Move to another day';

  @override
  String moveDayAsk(String day) {
    return 'Move to $day?';
  }

  @override
  String moveTo(String day) {
    return 'Move to $day';
  }

  @override
  String movedTo(String day) {
    return 'Moved to $day';
  }

  @override
  String movedFrom(String day) {
    return 'Moved from $day';
  }

  @override
  String get moveBack => 'Move back';

  @override
  String movedBack(String day) {
    return 'Moved back to $day';
  }

  @override
  String get dutyOrderChanged => 'Reordered this day’s duties';

  @override
  String get dutyOrderReset => 'Restored this day’s order';

  @override
  String get dutyOrderResetAction => 'Restore the service’s order';

  @override
  String moveDayTaken(String day) {
    return 'There’s already a service on $day';
  }

  @override
  String moveDayPaused(String day) {
    return 'Attendance is paused on $day';
  }

  @override
  String get moveWhich => 'Which meeting?';

  @override
  String movedDays(String from, String to) {
    return '$from moved to $to';
  }

  @override
  String get holdToReorder => 'Hold and drag to reorder';

  @override
  String dutyLeadName(String service, String duty) {
    return '$service $duty';
  }

  @override
  String canDutyLead(String service, String duty) {
    return 'Arranges $duty in $service, and changes who is on its list';
  }

  @override
  String dutyLeadsCan(int count, String leads, String service, String duty) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$leads can each arrange $duty in $service, and change who is on its list',
      one: '$leads can arrange $duty in $service, and change who is on its list',
    );
    return '$_temp0';
  }

  @override
  String dutyOnceLeads(String service, String duty) {
    return 'Once assigned, its leads can arrange $duty in $service, and change who is on its list';
  }

  @override
  String dutyLeadsLine(String leads) {
    return 'Led by $leads';
  }

  @override
  String ministryLeadsCanEvents(int count, String leads) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$leads can each add and change these events, and arrange their schedules',
      one: '$leads can add and change these events, and arrange their schedules',
    );
    return '$_temp0';
  }

  @override
  String get ministryOnceLeadsEvents =>
      'Once assigned, its leads can add and change these events, and arrange their schedules';

  @override
  String get addAnotherSmallGroupLead => 'Add another leader';

  @override
  String get offering => 'Offerings';

  @override
  String get offeringSub => 'Record each meeting\'s total offering, not by person';

  @override
  String get offeringSettings => 'Offering settings';

  @override
  String get offeringTypes => 'Offering types';

  @override
  String get offeringAddType => 'Add type';

  @override
  String get offeringTypeName => 'Type name';

  @override
  String get offeringCurrency => 'Currency';

  @override
  String get offeringWho => 'Who can see';

  @override
  String get offeringWhoSub => 'Admins and pastors can see amounts; assign office and finance separately';

  @override
  String get offeringOfficeSees => 'Office staff can see amounts';

  @override
  String get offeringFinance => 'Finance';

  @override
  String get offeringNobody => 'None';

  @override
  String get offeringFilled => 'Filled';

  @override
  String get offeringUnfilled => 'Not filled';

  @override
  String get offeringNone => 'No offering';

  @override
  String get offeringThisNone => 'No offering this time';

  @override
  String get offeringConfirmedBy => 'Confirmed by';

  @override
  String get offeringTotal => 'Total';

  @override
  String get offeringNoTypes => 'Set up offering types first';

  @override
  String offeringCurrencyName(String code) {
    String _temp0 = intl.Intl.selectLogic(
      code,
      {
        'TWD': 'New Taiwan dollar',
        'CNY': 'Chinese yuan',
        'USD': 'US dollar',
        'JPY': 'Japanese yen',
        'KRW': 'Korean won',
        'EUR': 'Euro (€)',
        'BRL': 'Brazilian real',
        'HKD': 'Hong Kong dollar',
        'MYR': 'Malaysian ringgit',
        'other': '$code',
      },
    );
    return '$_temp0';
  }

  @override
  String get notifOffering => 'Offering reminders';

  @override
  String get notifOfferingSub => 'At 9 PM on a meeting day and the day after, when nobody has filled it in';

  @override
  String get offeringStats => 'Statistics';

  @override
  String get offeringRow => 'Offerings';

  @override
  String offeringOf(String name) {
    return '$name offerings';
  }

  @override
  String get statsAverage => 'Average per meeting';

  @override
  String get statsNoData => 'No data';

  @override
  String offeringRemindLate(String names, int days) {
    return 'No reminder for $names: the people reporting can only fill in the last $days days';
  }

  @override
  String get offeringFill => 'Fill in offerings';

  @override
  String get offeringExport => 'Export';

  @override
  String offeringStatsWeeks(int count) {
    return 'Last $count weeks';
  }

  @override
  String get offeringCsvFile => 'Offerings.csv';

  @override
  String get offeringCsvDate => 'Date';

  @override
  String get offeringCsvGroup => 'Meeting';

  @override
  String get offeringCsvType => 'Type';

  @override
  String get offeringCsvAmount => 'Amount';

  @override
  String get offeringCsvBy => 'Filled in by';

  @override
  String get offeringStatsMonths => 'By month';

  @override
  String get offeringStatsYears => 'By year';

  @override
  String get offeringDeletedService => 'Deleted service';

  @override
  String offeringTypesFull(int count) {
    return 'Up to $count offering types';
  }

  @override
  String get calNationalHolidays => 'Public Holidays';

  @override
  String get calNationalHoliday => 'Public holiday';

  @override
  String get calFeasts => 'Feasts of Israel';

  @override
  String get holidayObserved => 'Observed';

  @override
  String feastSunsets(String from, String to) {
    return 'Sunset $from – sunset $to';
  }

  @override
  String get feastPassover => 'Passover';

  @override
  String get feastUnleavenedBread => 'Unleavened Bread';

  @override
  String get feastFirstFruits => 'Firstfruits';

  @override
  String get feastPentecost => 'Pentecost';

  @override
  String get feastTrumpets => 'Trumpets';

  @override
  String get feastAtonement => 'Day of Atonement';

  @override
  String get feastTabernacles => 'Tabernacles';

  @override
  String get countryOrRegion => 'Country or Region';

  @override
  String get countryTW => 'Taiwan';

  @override
  String get countryHK => 'Hong Kong';

  @override
  String get countryMO => 'Macao';

  @override
  String get countryCN => 'China mainland';

  @override
  String get countrySG => 'Singapore';

  @override
  String get countryMY => 'Malaysia';

  @override
  String get countryUS => 'United States';

  @override
  String get countryCA => 'Canada';

  @override
  String get countryJP => 'Japan';

  @override
  String get countryKR => 'South Korea';

  @override
  String get countryDE => 'Germany';

  @override
  String get countryGB => 'United Kingdom';

  @override
  String get countryAU => 'Australia';

  @override
  String get countryOther => 'Other';

  @override
  String get holidaySources =>
      'Public holidays: Taiwan’s Directorate-General of Personnel Administration (CC BY 4.0), holidays (MIT). Feasts of Israel: Hebcal (CC BY 4.0).';

  @override
  String dutyRemoveTitle(String name) {
    return 'Delete “$name”';
  }

  @override
  String get dutyRemoveAhead => 'Also remove from future schedules';

  @override
  String get dutyRemoveAheadFooter => 'Today and earlier stay as they are. Those scheduled are notified';

  @override
  String dutyRemoveKeptFooter(String name) {
    return 'Schedules already made keep “$name”';
  }

  @override
  String dutyRemoveFromCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days from tomorrow',
      one: '1 day from tomorrow',
    );
    return '$_temp0';
  }

  @override
  String dutyRemovedFromDays(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Deleted $name and removed it from $count days',
      one: 'Deleted $name and removed it from 1 day',
    );
    return '$_temp0';
  }

  @override
  String get dutyRemoveUndoChanged => 'The schedule has changed since, so nothing was undone';

  @override
  String get planRemoveDuty => 'Remove a role';

  @override
  String get planRemoveDutyGone => 'Not in Settings, still on schedules';

  @override
  String planRemoveDutySet(String service) {
    return '$service roles';
  }

  @override
  String planRemoveDutyDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String planRemoveDutyTitle(String name) {
    return 'Remove “$name”';
  }

  @override
  String get selectAll => 'Select All';

  @override
  String get selectNone => 'Deselect All';

  @override
  String get planRemoveDutyHeader => 'Schedules from tomorrow on';

  @override
  String get planRemoveDutyFooter => 'Today’s and earlier schedules stay as they are';

  @override
  String planRemoveDutyFrom(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Remove from $count days',
      one: 'Remove from 1 day',
    );
    return '$_temp0';
  }

  @override
  String planRemovedFromDays(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Removed $name from $count days',
      one: 'Removed $name from 1 day',
    );
    return '$_temp0';
  }

  @override
  String get planRemoveDutyNone => 'No schedules from tomorrow on';

  @override
  String importDutyRenamed(int count, String from, String to) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Changed “$from” to “$to” on $count days',
      one: 'Changed “$from” to “$to” on 1 day',
    );
    return '$_temp0';
  }

  @override
  String sharedImages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count images',
      one: '1 image',
    );
    return '$_temp0';
  }

  @override
  String sharedImagesExtra(int max) {
    return 'Up to $max at a time. The rest weren’t sent.';
  }

  @override
  String sharedImagesUnreadable(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count images couldn’t be opened and weren’t sent',
      one: '1 image couldn’t be opened and wasn’t sent',
    );
    return '$_temp0';
  }

  @override
  String get sharedFileExtra => 'Only one file can be imported at a time. The rest weren’t sent.';

  @override
  String get sharedImportFor => 'Which service is this schedule for?';

  @override
  String get sharedImportRead => 'Read';

  @override
  String get sharedImportSignIn => 'Sign in to import your images';

  @override
  String get sharedImportSignInFile => 'Sign in to import your file';

  @override
  String get sharedImportCannot => 'Only people who arrange serving can import a schedule. Ask your church’s admin.';

  @override
  String get sharedImportNoChurch => 'Join a church first to import a schedule, then share the images again.';

  @override
  String get sharedImportNoChurchFile => 'Join a church first to import a schedule, then share the file again.';

  @override
  String get sharedImportJoin => 'Join a church';

  @override
  String get importDutiesNoMatch => 'Roles not matched yet';

  @override
  String importWhichDuty(String name) {
    return 'Which role is “$name”?';
  }

  @override
  String get importOtherDuties => 'Other roles';

  @override
  String importOnlyTheseDays(String name) {
    return 'Add “$name” on these days only';
  }

  @override
  String get importOnlyTheseNote => 'These days only';

  @override
  String importDutyAdded(String role, String service) {
    return 'Added “$role” to $service roles';
  }

  @override
  String get importReplaces => 'Replaces who was scheduled';

  @override
  String importMatchedCount(int count) {
    return '$count';
  }

  @override
  String get importAddedStaff => 'New team member';

  @override
  String get importOnceDetail => 'Just the name, no new team member';

  @override
  String importConfirmFirst(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items to confirm',
      one: '1 item to confirm',
    );
    return '$_temp0';
  }

  @override
  String get importPhoto => 'Photo';

  @override
  String get originalFile => 'Original';

  @override
  String get originalFileNoApp => 'No app found that can open this file';

  @override
  String get importUnfinished => 'Import isn’t finished';

  @override
  String get importContinue => 'Resume';

  @override
  String get importContinueLast => 'Resume last import';

  @override
  String importDateRange(String first, String last) {
    return '$first – $last';
  }

  @override
  String importApplyDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Import $days days',
      one: 'Import 1 day',
    );
    return '$_temp0';
  }

  @override
  String importSkipDuty(String name) {
    return 'Don’t import “$name”';
  }

  @override
  String importDutySkipped(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '“$name” won’t be imported on $count days',
      one: '“$name” won’t be imported on 1 day',
    );
    return '$_temp0';
  }

  @override
  String get importDutiesSkipped => 'Roles not imported';

  @override
  String importEventsRead(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count events found',
      one: '1 event found',
    );
    return '$_temp0';
  }

  @override
  String importPickName(String name) {
    return 'Pick $name';
  }

  @override
  String importPickFor(String from, String to) {
    return 'Pick $to for “$from”';
  }

  @override
  String importNameChanged(String from, String to) {
    return 'Changed “$from” to “$to”';
  }

  @override
  String get rosterCopyText => 'Copy as text';

  @override
  String copyTextTitle(String name) {
    return '$name schedule';
  }

  @override
  String copyTextLine(String label, String value) {
    return '$label: $value';
  }

  @override
  String copyTextTagged(String date, String tag) {
    return '$date · $tag';
  }

  @override
  String get copyTextNext => 'Next';

  @override
  String get copyTextPickDates => 'Custom';

  @override
  String get copyTextButton => 'Copy';

  @override
  String get copyTextDone => 'Schedule copied';

  @override
  String get copyTextNoneThisMonth => 'No schedule this month';

  @override
  String get copyTextNone => 'No upcoming schedule';

  @override
  String get copyTextNothingPicked => 'No dates picked';

  @override
  String get shareRosterTitle => 'Share schedule';

  @override
  String get shareRosterImage => 'Image';

  @override
  String get shareRosterText => 'Text';

  @override
  String get shareRosterTable => 'Table';

  @override
  String get shareRosterRange => 'Range';

  @override
  String shareRosterUntil(String month) {
    return 'Through $month';
  }

  @override
  String get shareRosterPasteHint => 'Paste into Excel or Google Sheets';

  @override
  String get shareRosterSaveCsv => 'Save as CSV';

  @override
  String get rosterTableDate => 'Date';

  @override
  String get rosterTableWeekday => 'Day';

  @override
  String get rosterTableTopic => 'Theme and occasions';

  @override
  String shareRosterFileRange(String from, String to) {
    return '$from to $to';
  }

  @override
  String shareRosterNext(String date) {
    return 'Next · $date';
  }

  @override
  String get shareRosterNext7Days => 'Next 7 days';

  @override
  String shareRosterMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count months',
      one: '1 month',
    );
    return '$_temp0';
  }

  @override
  String shareRosterPrevMonths(int count) {
    return 'Previous $count months';
  }

  @override
  String shareRosterNextMonths(int count) {
    return 'Next $count months';
  }

  @override
  String get shareRosterNone => 'No schedule in this period';

  @override
  String get shareRosterTooMany => 'Too many dates. Pick a shorter range.';

  @override
  String shareRosterShareCount(int count) {
    return 'Share $count images';
  }

  @override
  String rosterImagePart(String range, int part, int count) {
    return '$range ($part/$count)';
  }

  @override
  String rosterImageDates(String from, String to) {
    return '$from – $to';
  }

  @override
  String get shareRosterFullScreen => 'View in full screen';

  @override
  String get heardFromQuestion => 'How did you hear about Martha, sit?';

  @override
  String get heardFromFriend => 'A friend or another church';

  @override
  String get heardFromChatGroup => 'LINE or WhatsApp group';

  @override
  String get heardFromSearch => 'Google search';

  @override
  String heardFromStoreSearch(String store) {
    String _temp0 = intl.Intl.selectLogic(
      store,
      {
        'appStore': 'App Store search',
        'googlePlay': 'Google Play search',
        'other': 'App Store or Google Play search',
      },
    );
    return '$_temp0';
  }

  @override
  String get heardFromOther => 'Other';

  @override
  String get heardFromSkip => 'Skip';

  @override
  String get adminHeardFrom => 'Heard about us from';

  @override
  String homeWidgetInDays(String days) {
    return 'In $days days';
  }

  @override
  String homeWidgetMoreDuties(String names, String count, String others) {
    String _temp0 = intl.Intl.selectLogic(
      count,
      {
        'other': '',
      },
    );
    return '$names + $others more$_temp0';
  }

  @override
  String homeWidgetOtherDuties(String count) {
    return '+$count more';
  }

  @override
  String get homeWidgetSignedOut => 'Sign in to see when you’re serving';

  @override
  String get homeWidgetNoChurch => 'Open the app to join a church';

  @override
  String get homeWidgetStale => 'Open the app to refresh your schedule';
}
