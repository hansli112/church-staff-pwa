// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class L10nDe extends L10n {
  L10nDe([String locale = 'de']) : super(locale);

  @override
  String get appName => 'Martha, sit';

  @override
  String get tabHome => 'Start';

  @override
  String get tabRosters => 'Dienstplan';

  @override
  String get tabCalendar => 'Kalender';

  @override
  String get tabSettings => 'Einstellungen';

  @override
  String get undo => 'Rückgängig';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get save => 'Speichern';

  @override
  String get done => 'Fertig';

  @override
  String get refresh => 'Aktualisieren';

  @override
  String get retry => 'Erneut versuchen';

  @override
  String get search => 'Suchen';

  @override
  String get clear => 'Löschen';

  @override
  String get selected => 'Ausgewählt';

  @override
  String get close => 'Schließen';

  @override
  String get add => 'Hinzufügen';

  @override
  String get delete => 'Löschen';

  @override
  String get edit => 'Bearbeiten';

  @override
  String get deleted => 'Gelöscht';

  @override
  String deletedName(String name) {
    return '$name gelöscht';
  }

  @override
  String get loadFailed => 'Laden nicht möglich. Prüfe deine Verbindung und versuche es erneut.';

  @override
  String get saveFailed => 'Speichern nicht möglich. Prüfe deine Verbindung und versuche es erneut.';

  @override
  String get noPermission => 'Dafür fehlt dir die Berechtigung';

  @override
  String get comingSoon => 'Daran arbeiten wir noch';

  @override
  String get signInWithGoogle => 'Mit Google anmelden';

  @override
  String get signInWithApple => 'Mit Apple anmelden';

  @override
  String get signInWithEmail => 'Mit E-Mail anmelden';

  @override
  String get copyPageUrl => 'Link kopieren';

  @override
  String get pageUrlCopied => 'Link kopiert. Füge ihn in Safari oder Chrome ein, um ihn zu öffnen.';

  @override
  String get openInSafariTitle => 'Öffne die Web-Version in Safari';

  @override
  String get openInChromeTitle => 'Öffne die Web-Version in Chrome';

  @override
  String get openOutsideMenu => 'Tippe oben rechts auf „⋯“';

  @override
  String get openOutsideChoose => 'Wähle „Im externen Browser öffnen“';

  @override
  String get openOutsideNotFound => 'Nicht zu finden?';

  @override
  String get openInChrome => 'In Chrome öffnen';

  @override
  String get signInWithEmailHere => 'Hier mit E-Mail anmelden';

  @override
  String get getAppOnPhone => 'Auf dem Handy nutzt du die App';

  @override
  String get orSignInOnWeb => 'Oder melde dich im Web an';

  @override
  String get loginTagline =>
      'Jesus aber antwortete und sprach zu ihr:\n„Martha, Martha, du hast viel Sorge und Mühe;\neins aber ist not.\nMaria hat das gute Teil erwählt;\ndas soll nicht von ihr genommen werden.“';

  @override
  String get loginTaglineSource => 'Lukas 10,41–42 (Lutherbibel 1912)';

  @override
  String loginInvitedTo(String church) {
    return 'Du bist eingeladen, $church beizutreten';
  }

  @override
  String getAppInvited(String church) {
    return 'Du bist eingeladen, $church beizutreten';
  }

  @override
  String getAppFrom(String store) {
    return 'Hol dir die App bei $store';
  }

  @override
  String get getAppThenInvite => 'Tippe nach der Installation noch einmal auf den Einladungslink';

  @override
  String get getAppThenChurch => 'Tippe nach der Installation noch einmal auf die Gemeinde-Adresse';

  @override
  String get useWebVersion => 'Web-Version nutzen';

  @override
  String get email => 'E-Mail';

  @override
  String get password => 'Passwort';

  @override
  String get yourName => 'Dein Name';

  @override
  String get yourFullName => 'Vor- und Nachname';

  @override
  String get yourNameFooter => 'Wird im Dienstplan angezeigt. Am besten mit vollem Namen.';

  @override
  String get signIn => 'Anmelden';

  @override
  String get register => 'Registrieren';

  @override
  String get createAccount => 'Konto erstellen';

  @override
  String get haveAccount => 'Schon ein Konto? Anmelden';

  @override
  String get forgotPassword => 'Passwort vergessen';

  @override
  String resetSent(String email) {
    return 'E-Mail zum Zurücksetzen des Passworts an $email gesendet';
  }

  @override
  String get errInvalidCredential => 'E-Mail oder Passwort falsch';

  @override
  String get errEmailInUse => 'Diese E-Mail ist schon registriert. Melde dich an oder nutze Google.';

  @override
  String get errWeakPassword => 'Das Passwort muss mindestens 6 Zeichen lang sein';

  @override
  String get errInvalidEmail => 'Gib eine gültige E-Mail-Adresse ein';

  @override
  String get errNeedsLink =>
      'Zu dieser E-Mail gibt es schon ein Konto. Melde dich so an wie bisher, dann werden die Konten automatisch verknüpft.';

  @override
  String get errTooMany => 'Zu viele Versuche. Versuche es später erneut.';

  @override
  String get errLastAdmin => 'Eine Gemeinde braucht mindestens einen Admin';

  @override
  String get errNetwork => 'Keine Verbindung. Prüfe deine Verbindung und versuche es erneut.';

  @override
  String get errUnknown => 'Etwas ist schiefgelaufen. Versuche es erneut.';

  @override
  String get nameRequired => 'Gib deinen Namen ein';

  @override
  String get emailRequired => 'Gib deine E-Mail-Adresse ein';

  @override
  String get verifyEmailTitle => 'Tippe auf den Link in deiner E-Mail';

  @override
  String verifyEmailBody(String email) {
    return 'Wir haben eine Bestätigungs-E-Mail an $email geschickt. Tippe auf den Link darin, dann geht es hier von allein weiter.';
  }

  @override
  String get verifyEmailNoMail => 'Nicht angekommen? Sieh im Spam-Ordner nach oder sende sie erneut.';

  @override
  String get verifyResend => 'E-Mail erneut senden';

  @override
  String get verifyResent => 'Erneut gesendet';

  @override
  String get welcomeTitle => 'Tritt deiner Gemeinde bei';

  @override
  String get welcomeBody => 'Bitte den Admin deiner Gemeinde um einen Einladungslink';

  @override
  String signedInWith(String method) {
    return 'Angemeldet mit $method';
  }

  @override
  String get switchAccount => 'Anderes Konto verwenden';

  @override
  String get createChurch => 'Neue Gemeinde anlegen';

  @override
  String get signOut => 'Abmelden';

  @override
  String get churchName => 'Name der Gemeinde';

  @override
  String get createChurchVerifyFirst => 'Bestätige deine E-Mail, um eine Gemeinde anzulegen';

  @override
  String get create => 'Anlegen';

  @override
  String get errDuplicateName => 'Hier gibt es schon jemanden mit diesem Namen';

  @override
  String joinTitle(String church) {
    return '$church beitreten';
  }

  @override
  String get join => 'Beitreten';

  @override
  String get pasteInviteLink => 'Einladungslink einfügen';

  @override
  String get inviteLinkLabel => 'Einladungslink';

  @override
  String get pasteContinue => 'Weiter';

  @override
  String get inviteLinkInName => 'Das ist ein Einladungslink. Dieser Gemeinde beitreten?';

  @override
  String get inviteLinkNo => 'Löschen';

  @override
  String get notInviteLink => 'Das ist kein Einladungslink';

  @override
  String get errNameIsUrl => 'Ein Gemeindename darf keine Webadresse sein';

  @override
  String joined(String church) {
    return '$church beigetreten';
  }

  @override
  String alreadyMember(String church) {
    return 'Du gehörst schon zum Team von $church';
  }

  @override
  String get errInviteInvalid => 'Diese Einladung wurde nicht gefunden. Bitte einen Admin um eine neue.';

  @override
  String get errInviteExpired => 'Diese Einladung ist abgelaufen. Bitte einen Admin um eine neue.';

  @override
  String get errChurchClosed => 'Diese Gemeinde ist nicht mehr aktiv';

  @override
  String churchSuspendedTitle(String church) {
    return '$church ist gesperrt';
  }

  @override
  String get churchSuspendedBody => 'Bei Fragen wende dich an den Admin deiner Gemeinde';

  @override
  String churchDeletedTitle(String church) {
    return '$church wurde gelöscht';
  }

  @override
  String churchDeletedBody(String date) {
    return 'Ein Admin kann sie bis zum $date wiederherstellen';
  }

  @override
  String get churchDeletedExpired => 'Es sind mehr als 30 Tage vergangen, sie lässt sich nicht mehr wiederherstellen';

  @override
  String get closedJoinOther => 'Um einer anderen Gemeinde beizutreten, öffne den Einladungslink von deren Admin';

  @override
  String get churchUnavailable => 'Diese Gemeinde lässt sich nicht öffnen';

  @override
  String get churchOfflineTitle => 'Offline';

  @override
  String get churchOfflineBody => 'Diese Gemeinde öffnet sich, sobald du online bist';

  @override
  String get restoreChurch => 'Gemeinde wiederherstellen';

  @override
  String get churchRestored => 'Gemeinde wiederhergestellt';

  @override
  String get switchChurch => 'Gemeinde wechseln';

  @override
  String get myServicesTitle => 'Meine nächsten Dienste';

  @override
  String get noUpcomingServices => 'Du bist nicht eingeteilt';

  @override
  String get viewRosters => 'Dienstplan ansehen';

  @override
  String get gettingStarted => 'Erste Schritte';

  @override
  String get inviteMembers => 'Mitarbeitende einladen';

  @override
  String get gettingStartedInviteBody => 'Erstelle einen Einladungslink und schick ihn an dein Team';

  @override
  String get gettingStartedServices => 'Gottesdienste einrichten';

  @override
  String get gettingStartedServicesBody => 'An welchen Tagen und für welche Dienste eingeteilt wird';

  @override
  String get nobodyYet => 'Offen';

  @override
  String get noServicesConfigured => 'Noch keine Gottesdienste eingerichtet';

  @override
  String get setUpServices => 'Gottesdienste einrichten';

  @override
  String get noRostersAhead => 'Keine kommenden Gottesdienste';

  @override
  String get rostersNobodyArranged => 'Noch niemand eingeteilt';

  @override
  String get rostersStartArranging => 'Einteilen';

  @override
  String get rostersImportPhoto => 'Dienstplan importieren';

  @override
  String get today => 'Heute';

  @override
  String get tomorrow => 'Morgen';

  @override
  String get offlineShowingCached => 'Offline. Zuletzt geladene Daten werden angezeigt.';

  @override
  String dutyCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Dienste',
      one: '1 Dienst',
    );
    return '$_temp0';
  }

  @override
  String get addDuty => 'Dienst hinzufügen';

  @override
  String get addDutyFirst => 'Einen hinzufügen';

  @override
  String get dutyName => 'Name des Dienstes';

  @override
  String get removeDuty => 'An diesem Tag nicht nötig';

  @override
  String dutyRemoved(String duty) {
    return '$duty entfernt';
  }

  @override
  String get swipeToDelete => 'Zum Löschen nach links wischen';

  @override
  String get holdToMoveSwipeToDelete => 'Halten und ziehen zum Umsortieren, nach links wischen zum Löschen';

  @override
  String get rosterNote => 'Hinweise';

  @override
  String get addRosterNote => 'Hinweise hinzufügen';

  @override
  String get rosterHasNote => 'Mit Hinweisen';

  @override
  String get noteAddFile => 'Datei hinzufügen';

  @override
  String get noteFilesFooter => 'Bis zu 5 Dateien, je 20 MB\n30 Tage nach dem Termin gelöscht';

  @override
  String noteFileTooBig(String name) {
    return '„$name“ ist größer als 20 MB';
  }

  @override
  String noteFileFailed(String name) {
    return '„$name“ konnte nicht hochgeladen werden';
  }

  @override
  String noteRemoveFile(String name) {
    return '„$name“ entfernen';
  }

  @override
  String get noteTooManyFiles => 'Bis zu 5 Dateien';

  @override
  String dutyUpdated(String duty) {
    return '$duty aktualisiert';
  }

  @override
  String get pickerServes => 'Vorschläge';

  @override
  String get pickerOthers => 'Weitere Mitarbeitende';

  @override
  String pickerOthersCount(int count) {
    return 'Weitere Mitarbeitende ($count)';
  }

  @override
  String get pickerEveryone => 'Alle Mitarbeitenden';

  @override
  String get pickerSwapDay => 'Mit anderer Woche tauschen';

  @override
  String get pickerOne => 'Eine Person';

  @override
  String get pickerSeveral => 'Mehrere';

  @override
  String get holdReplacePerson => 'Ersetzen';

  @override
  String pickerOffList(String duty) {
    return 'Aus der Liste „$duty“ entfernen';
  }

  @override
  String get pickerLeaveEmpty => 'Leer lassen';

  @override
  String pickerAddStaff(String name) {
    return '„$name“ zum Team hinzufügen';
  }

  @override
  String get pickerAddStaffDetail => 'Sobald die Person beitritt, gehört ihr, was eingeteilt ist';

  @override
  String pickerOnce(String name) {
    return '„$name“ nur dieses eine Mal eintragen';
  }

  @override
  String get pickerSearchHint => 'Alle Mitarbeitenden durchsuchen';

  @override
  String get pickerSearchHintGroups => 'Mitarbeitende oder Kleingruppen durchsuchen';

  @override
  String get pickerSearchAddHint => 'Mitarbeitende suchen oder hinzufügen';

  @override
  String get pickerSearchAddHintGroups => 'Mitarbeitende oder Kleingruppen suchen oder hinzufügen';

  @override
  String pickerTakeOff(String name, String duty) {
    return '$name aus der Liste „$duty“ entfernen';
  }

  @override
  String dutyListRemoved(String duty, String names) {
    return '$names aus der Liste „$duty“ entfernt';
  }

  @override
  String get orderSaved => 'Reihenfolge aktualisiert';

  @override
  String get swap => 'Tauschen';

  @override
  String swapWith(String duty) {
    return '$duty mit wem tauschen?';
  }

  @override
  String get swapWhich => 'Wen tauschen?';

  @override
  String get swapNone => 'An anderen Terminen gibt es niemanden zum Tauschen';

  @override
  String swapped(String a, String b) {
    return '$a und $b getauscht';
  }

  @override
  String moved(String name, String day) {
    return '$name auf $day verschoben';
  }

  @override
  String get emptySlot => 'Offen';

  @override
  String removeFromDuty(String duty) {
    return 'Aus $duty entfernen';
  }

  @override
  String get events => 'Anlässe';

  @override
  String get eventsUpdated => 'Anlässe aktualisiert';

  @override
  String get customEvent => 'Eigener Anlass';

  @override
  String get addEvent => 'Anlass hinzufügen';

  @override
  String get eventName => 'Name des Anlasses';

  @override
  String get eventColor => 'Farbe';

  @override
  String get colorName0 => 'Rot';

  @override
  String get colorName1 => 'Orange';

  @override
  String get colorName2 => 'Gelb';

  @override
  String get colorName3 => 'Grün';

  @override
  String get colorName4 => 'Blau';

  @override
  String get colorName5 => 'Lila';

  @override
  String get colorName6 => 'Türkis';

  @override
  String get colorName7 => 'Rosa';

  @override
  String get colorName8 => 'Hellgrün';

  @override
  String get colorName9 => 'Braun';

  @override
  String get colorNameGrey => 'Grau';

  @override
  String get eventTheme => 'Thema';

  @override
  String themeOf(String date) {
    return 'Thema für $date';
  }

  @override
  String get themeHint => 'Predigttitel, Bibeltext …';

  @override
  String get deleteTheme => 'Thema löschen';

  @override
  String get themeUpdated => 'Thema aktualisiert';

  @override
  String get themeDeleted => 'Thema gelöscht';

  @override
  String get name => 'Name';

  @override
  String get nameSaved => 'Name aktualisiert';

  @override
  String get language => 'Sprache';

  @override
  String get languageSystem => 'Systemsprache verwenden';

  @override
  String get churchInfo => 'Infos zur Gemeinde';

  @override
  String get manageChurch => 'Gemeinde verwalten';

  @override
  String get lineCommunity => 'LINE-Community';

  @override
  String get whatsAppGroup => 'WhatsApp-Gruppe';

  @override
  String get followUs => 'Folge uns';

  @override
  String get members => 'Mitarbeitende';

  @override
  String get invites => 'Einladungen';

  @override
  String get notifications => 'Benachrichtigungen';

  @override
  String get whatsNewTab => 'Neue Funktionen';

  @override
  String get account => 'Konto';

  @override
  String get about => 'Über Martha, sit';

  @override
  String get deleteAccount => 'Konto löschen';

  @override
  String get privacyPolicy => 'Datenschutzerklärung';

  @override
  String get cookieSettings => 'Cookie-Einstellungen';

  @override
  String get shareUsage => 'Nutzungsdaten teilen';

  @override
  String get shareUsageTitle => 'Nutzungsdaten teilen?';

  @override
  String get shareUsageBody =>
      'Wenn du zustimmst, messen wir mit Google Analytics, wie die App genutzt wird. Du kannst das jederzeit unter „Über Martha, sit“ ändern.';

  @override
  String get shareUsageDecline => 'Ablehnen';

  @override
  String get shareUsageAgree => 'Zustimmen';

  @override
  String get termsOfService => 'Nutzungsbedingungen';

  @override
  String get developer => 'Entwickler';

  @override
  String get components => 'Komponenten';

  @override
  String get testCrash => 'Absturz testen';

  @override
  String get operatorConsole => 'Plattform-Konsole';

  @override
  String get leaveChurch => 'Gemeinde verlassen';

  @override
  String leaveChurchTitle(String church) {
    return '$church verlassen?';
  }

  @override
  String get leaveChurchBody => 'Um zurückzukommen, brauchst du eine neue Einladung';

  @override
  String get leaveChurchCalendar =>
      'Du hast den Google Kalender der Gemeinde verbunden. Wenn du gehst, wird er getrennt.';

  @override
  String get leave => 'Gemeinde verlassen';

  @override
  String leftChurch(String church) {
    return '$church verlassen';
  }

  @override
  String get adminCannotLeave => 'Gib zuerst die Admin-Rolle an jemand anderen ab, bevor du gehst';

  @override
  String get churchLogo => 'Logo der Gemeinde';

  @override
  String get uploadLogo => 'Logo hochladen';

  @override
  String get changeLogo => 'Logo ändern';

  @override
  String get logoUploaded => 'Logo aktualisiert';

  @override
  String get logoTooLarge => 'Dieses Bild ist zu groß. Wähle eines unter 1 MB.';

  @override
  String get logoNotImage => 'Wähle ein Bild';

  @override
  String memberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Personen im Team',
      one: '1 Person im Team',
    );
    return '$_temp0';
  }

  @override
  String get membersOnlyYou => 'Sonst ist noch niemand beigetreten';

  @override
  String get deleteChurch => 'Gemeinde löschen';

  @override
  String deleteChurchTitle(String church) {
    return '$church löschen?';
  }

  @override
  String get deleteChurchBody =>
      'Niemand im Team kann diese Gemeinde mehr sehen. Du kannst sie innerhalb von 30 Tagen wiederherstellen, danach werden die Daten endgültig gelöscht.';

  @override
  String get roleAdmin => 'Admin';

  @override
  String get role => 'Rolle in der Gemeinde';

  @override
  String get identityOffice => 'Gemeindebüro';

  @override
  String get identityPastor => 'Pastor';

  @override
  String identityLeadOf(String group) {
    return 'Leitung $group';
  }

  @override
  String get identityLead => 'Leitung';

  @override
  String get identityServiceLead => 'Gottesdienstleitung';

  @override
  String get canAdmin => 'Kann alles verwalten';

  @override
  String get canOffice =>
      'Teilt alle Dienstpläne ein, bearbeitet alle Termine und Mitarbeitenden, aber keine Rollen in der Gemeinde und keine Einstellungen';

  @override
  String canServiceLead(String service) {
    return 'Teilt die Dienstpläne für $service ein und fügt dessen Mitarbeitende hinzu oder entfernt sie';
  }

  @override
  String get canPastor =>
      'Teilt die Dienstpläne der eigenen Gottesdienste ein, fügt deren Mitarbeitende hinzu oder entfernt sie und sieht deren Teilnehmerzahlen';

  @override
  String canMinistryLead(String ministry) {
    return 'Leitet die Termine von $ministry und teilt deren Dienste ein';
  }

  @override
  String get addIdentity => 'Rolle in der Gemeinde hinzufügen';

  @override
  String pastorRemoved(String name, String service) {
    return '$name aus der Leitung von $service entfernt';
  }

  @override
  String pastorAddedBack(String name, String service) {
    return '$name wieder zur Leitung von $service hinzugefügt';
  }

  @override
  String get notifRosterOversightLed => 'Änderungen im Dienstplan deiner Gottesdienste';

  @override
  String identityRemoved(String identity) {
    return '„$identity“ entfernt';
  }

  @override
  String identityAdded(String identity) {
    return '„$identity“ hinzugefügt';
  }

  @override
  String get wholeChurch => 'Ganze Gemeinde';

  @override
  String get groupsTitle => 'Gottesdienste und Bereiche';

  @override
  String get groupsSub => 'Dienste, Leitung und Mitarbeitende';

  @override
  String get ministries => 'Bereiche';

  @override
  String get addMinistry => 'Bereich hinzufügen';

  @override
  String get ministriesFooter =>
      'Teams, deren Termine ohne feste Uhrzeit im Kalender stehen, etwa Technik oder Dekoration.';

  @override
  String get ministriesFooterReorder =>
      'Teams, deren Termine ohne feste Uhrzeit im Kalender stehen, etwa Technik oder Dekoration. Gedrückt halten und ziehen zum Umsortieren.';

  @override
  String get ministryName => 'Name des Bereichs';

  @override
  String get dutyOthers => 'Alle anderen';

  @override
  String get dutyTakesMany => 'Mehrere Personen';

  @override
  String get deleteMinistry => 'Bereich löschen';

  @override
  String ministryDeleted(String name) {
    return '„$name“ gelöscht';
  }

  @override
  String get leads => 'Leitung';

  @override
  String get noLeads => 'Noch keine Leitung';

  @override
  String get assignLead => 'Leitung festlegen';

  @override
  String get groupStaff => 'Mitarbeitende';

  @override
  String groupStaffTitle(String group) {
    return 'Team $group';
  }

  @override
  String groupStaffCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Personen',
      one: '1 Person',
    );
    return '$_temp0';
  }

  @override
  String get noGroupStaff => 'Noch keine Mitarbeitenden';

  @override
  String removeFromGroup(String group) {
    return 'Aus $group entfernen';
  }

  @override
  String addedToGroup(String name, String group) {
    return '$name zu $group hinzugefügt';
  }

  @override
  String removedFromGroup(String name, String group) {
    return '$name aus $group entfernt';
  }

  @override
  String get myGroups => 'Ich leite';

  @override
  String get eventGroup => 'Gehört zu';

  @override
  String eventOfGroup(String group) {
    return 'Termin von $group';
  }

  @override
  String get calFilter => 'Ansicht und Filter';

  @override
  String get calFilterMine => 'Betrifft mich';

  @override
  String get calFilterAll => 'Alle';

  @override
  String calFilterSummary(String name, int count, int others) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '',
    );
    return '$name + $others weitere$_temp0';
  }

  @override
  String calFilterColorChanged(String name, String color) {
    return '$name ist jetzt $color';
  }

  @override
  String calFilterSmallGroups(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Kleingruppen',
      one: '1 Kleingruppe',
    );
    return '$_temp0';
  }

  @override
  String get removeShort => 'Entfernen';

  @override
  String removeIdentityLabel(String identity) {
    return '„$identity“ entfernen';
  }

  @override
  String get moveOutShort => 'Entfernen';

  @override
  String removeFromGroupLabel(String name, String group) {
    return '$name aus $group entfernen';
  }

  @override
  String get addGroupStaff => 'Mitarbeitende hinzufügen';

  @override
  String get zones => 'Gottesdienste und Dienste';

  @override
  String get removeMember => 'Aus dem Team entfernen';

  @override
  String removeMemberTitle(String name) {
    return '$name entfernen?';
  }

  @override
  String removeConnectorBody(String name) {
    return '$name hat Google Kalender verbunden. Beim Entfernen wird die Verbindung getrennt. Damit weiter synchronisiert wird, verbinde ihn zuerst selbst.';
  }

  @override
  String get removeAndDisconnect => 'Entfernen und trennen';

  @override
  String memberRemoved(String name) {
    return '$name entfernt';
  }

  @override
  String get memberSaved => 'Gespeichert';

  @override
  String get searchMembers => 'Mitarbeitende suchen';

  @override
  String get noMembersFound => 'Niemand gefunden';

  @override
  String get you => 'Du';

  @override
  String get inviteCreate => 'Einladungslink erstellen';

  @override
  String get inviteLinks => 'Einladungslinks';

  @override
  String get inviteChurchOnly => 'Nur Beitritt zur Gemeinde';

  @override
  String get inviteCopy => 'Link kopieren';

  @override
  String get inviteCopied => 'Einladungslink kopiert';

  @override
  String get copyByHand => 'Automatisches Kopieren hat nicht geklappt. Markiere den Text unten und kopiere ihn selbst.';

  @override
  String get inviteShare => 'Teilen';

  @override
  String get inviteRevoke => 'Widerrufen';

  @override
  String get inviteRevoked => 'Widerrufen. Dieser Link funktioniert nicht mehr';

  @override
  String inviteExpiresOn(String date) {
    return 'Läuft am $date ab';
  }

  @override
  String get inviteNone => 'Noch keine Einladungslinks';

  @override
  String inviteMessage(String church, String link) {
    return 'Du bist eingeladen, $church beizutreten\n$link';
  }

  @override
  String get servicesTitle => 'Gottesdienste';

  @override
  String get serviceAdd => 'Gottesdienst hinzufügen';

  @override
  String get deleteService => 'Gottesdienst löschen';

  @override
  String deleteServiceTitle(String name) {
    return '„$name“ löschen?';
  }

  @override
  String deleteServiceArranged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Die $count bereits eingeteilten Tage werden mitgelöscht',
      one: 'Der bereits eingeteilte Tag wird mitgelöscht',
    );
    return '$_temp0';
  }

  @override
  String get serviceName => 'Name des Gottesdienstes';

  @override
  String get weekday => 'Tag';

  @override
  String dutyPeopleCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Personen',
      one: '1 Person',
    );
    return '$_temp0';
  }

  @override
  String get templateDuties => 'Dienste';

  @override
  String get commonEvents => 'Häufige Anlässe';

  @override
  String get rename => 'Umbenennen';

  @override
  String get remove => 'Entfernen';

  @override
  String get saved => 'Gespeichert';

  @override
  String get weekday1 => 'Mo';

  @override
  String get weekday2 => 'Di';

  @override
  String get weekday3 => 'Mi';

  @override
  String get weekday4 => 'Do';

  @override
  String get weekday5 => 'Fr';

  @override
  String get weekday6 => 'Sa';

  @override
  String get weekday7 => 'So';

  @override
  String weekdayRange(String from, String to) {
    return '$from–$to';
  }

  @override
  String get deleteAccountTitle => 'Dein Konto löschen?';

  @override
  String get deleteAccountBody =>
      'Du verlässt alle Gemeinden, und dein Konto und deine persönlichen Daten werden endgültig gelöscht. Dein Name bleibt in den Dienstplänen stehen.';

  @override
  String deleteAccountCalendar(String church) {
    return 'Du hast Google Kalender für $church verbunden. Wenn du dein Konto löschst, wird er getrennt.';
  }

  @override
  String deleteAccountLastAdmin(String churches) {
    return 'Du bist der einzige Admin von $churches. Mach zuerst jemand anderen aus dem Team zum Admin.';
  }

  @override
  String deleteAccountChurchesToo(String churches, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'werden sie',
      one: 'wird sie',
    );
    return 'In $churches ist sonst niemand, deshalb $_temp0 mit deinem Konto gelöscht.';
  }

  @override
  String get goToMembers => 'Zu den Mitarbeitenden';

  @override
  String get accountDeleted => 'Konto gelöscht';

  @override
  String get adminSearchHint => 'Name oder ID der Gemeinde';

  @override
  String get adminNoChurches => 'Keine Gemeinden gefunden';

  @override
  String adminChurchCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Gemeinden',
      one: '1 Gemeinde',
    );
    return '$_temp0';
  }

  @override
  String get adminShowMore => 'Mehr anzeigen';

  @override
  String get adminStats => 'Statistik';

  @override
  String get adminChurches => 'Gemeinden';

  @override
  String get adminRename => 'Umbenennen';

  @override
  String get adminMakeAdmin => 'Zum Admin machen';

  @override
  String get adminRevokeAdmin => 'Als Admin entfernen';

  @override
  String adminRevokedAdmin(String name) {
    return '$name ist kein Admin mehr';
  }

  @override
  String adminMadeAdmin(String name) {
    return '$name ist jetzt Admin';
  }

  @override
  String get adminSuspend => 'Gemeinde sperren';

  @override
  String get adminReopen => 'Gemeinde wieder öffnen';

  @override
  String adminSuspendTitle(String church) {
    return '$church sperren?';
  }

  @override
  String get adminSuspendBody => 'Alle im Team sehen sofort den Sperrbildschirm';

  @override
  String get statusActive => 'Aktiv';

  @override
  String get statusSuspended => 'Gesperrt';

  @override
  String get statusDeleted => 'Gelöscht';

  @override
  String get statsUsers => 'Nutzer';

  @override
  String get statsChurches => 'Gemeinden';

  @override
  String get statsMembers => 'Mitglieder';

  @override
  String get statsActiveUsers => 'In 7 Tagen geöffnet';

  @override
  String get statsChurchesEditing => 'Gemeinden mit Änderungen in 7 Tagen';

  @override
  String get statsNone => 'Noch keine Statistik';

  @override
  String get statsMoreInConsole => 'Nutzung und Fehlerdetails findest du in der Firebase-Konsole';

  @override
  String get notifReminder => 'Dienst-Erinnerungen';

  @override
  String get notifReminderWeeklySub => 'Montags eine Liste der Dienste dieser Woche';

  @override
  String notifReminderDayBeforeSub(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days Tage vor deinem Dienst',
      one: 'Am Tag vor deinem Dienst',
    );
    return '$_temp0';
  }

  @override
  String notifReminderBothSub(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Montags und $days Tage vor deinem Dienst',
      one: 'Montags und am Tag vor deinem Dienst',
    );
    return '$_temp0';
  }

  @override
  String get notifReminderWeekly => 'Montags';

  @override
  String get notifReminderDaysLead => '';

  @override
  String notifReminderDaysTrail(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Tage vorher',
      one: 'Tag vorher',
    );
    return '$_temp0';
  }

  @override
  String notifReminderTimeFooter(int first, int last) {
    return 'Du kannst beides wählen. $first bis $last Tage.';
  }

  @override
  String get notifReminderHour => 'Uhrzeit der Erinnerung';

  @override
  String hourMorning(int hour) {
    return '$hour Uhr morgens';
  }

  @override
  String get hourMidnight => 'Mitternacht';

  @override
  String hourDawn(int hour) {
    return '$hour Uhr nachts';
  }

  @override
  String get hourNoon => '12 Uhr mittags';

  @override
  String hourAfternoon(int hour) {
    return '$hour Uhr nachmittags';
  }

  @override
  String hourEvening(int hour) {
    return '$hour Uhr abends';
  }

  @override
  String get notifRosterChange => 'Änderungen im Dienstplan';

  @override
  String get notifRosterOversight => 'Änderungen im Dienstplan aller Gottesdienste';

  @override
  String get notifRosterChangeSub => 'Wenn du für einen Dienst eingeteilt oder ausgetragen wirst';

  @override
  String get notifMemberJoined => 'Neues Teammitglied';

  @override
  String get notifMemberJoinedSub => 'Wenn jemand mit einer Einladung beitritt';

  @override
  String get notifMemberLeft => 'Mitarbeitende ausgetreten';

  @override
  String get notifMemberLeftSub => 'Wenn jemand die Gemeinde verlässt';

  @override
  String get notifThisChurch => 'Benachrichtigungen für diese Gemeinde';

  @override
  String get notifPermissionOff => 'Benachrichtigungen sind aus. Schalte sie in den Einstellungen ein.';

  @override
  String get notifEnable => 'Benachrichtigungen einschalten';

  @override
  String get notifAskTitle => 'Immer wissen, wann du dran bist';

  @override
  String get notifAskBody =>
      'Du erfährst auch, wenn sich der Dienstplan ändert, und bekommst jeden Montagabend eine Erinnerung an die Dienste der Woche';

  @override
  String get notifNextTitle => 'Erinnerung vor jedem Dienst';

  @override
  String notifNextBody(String date) {
    return 'Du erfährst auch, wenn sich der Dienstplan ändert. Dein nächster Dienst ist am $date';
  }

  @override
  String get notifNextBodyToday => 'Du erfährst auch, wenn sich der Dienstplan ändert. Dein nächster Dienst ist heute';

  @override
  String get notifSeenByArrangers => 'Wer den Dienstplan erstellt, sieht, ob du Benachrichtigungen eingeschaltet hast';

  @override
  String notifRosterSeenByArrangers(String kind) {
    return 'Wer den Dienstplan erstellt, sieht, ob du Benachrichtigungen für „$kind“ eingeschaltet hast';
  }

  @override
  String get notifAskLater => 'Jetzt nicht';

  @override
  String get notifCardHide => 'Nicht mehr anzeigen';

  @override
  String get notifOpenSettings => 'In den Systemeinstellungen einschalten';

  @override
  String get notifNotAllowed => 'Benachrichtigungen sind noch nicht aktiv. Tippe bei der Nachfrage auf „Erlauben“.';

  @override
  String get notifRegisterFailed =>
      'Benachrichtigungen sind noch nicht eingerichtet. Die App versucht es beim nächsten Öffnen erneut.';

  @override
  String get notifTroubleTitle => 'Benachrichtigungen funktionieren noch nicht';

  @override
  String get notifTroubleRetry => 'Erneut versuchen';

  @override
  String get notifTroubleOther =>
      'Auf diesem Telefon lassen sich Benachrichtigungen gerade nicht aktivieren. Aktualisiere die App und versuche es erneut.';

  @override
  String get pushView => 'Ansehen';

  @override
  String nameTaken(String name) {
    return 'Hier heißt schon jemand $name';
  }

  @override
  String get staffDuties => 'Dienste';

  @override
  String get joinService => 'Zu einem Gottesdienst hinzufügen';

  @override
  String leaveService(String service) {
    return 'Aus $service entfernen';
  }

  @override
  String get noneChosen => 'Keine';

  @override
  String zoneSwitch(String service) {
    return 'Im Team von $service';
  }

  @override
  String zoneLeft(String service) {
    return 'Nicht mehr in $service';
  }

  @override
  String renameNoAccount(String name) {
    return '$name gehört zum Team, hat aber kein Konto';
  }

  @override
  String get eventRosterGone => 'Der Dienstplan dieses Termins wurde nicht gefunden';

  @override
  String get eventRoster => 'Dienstplan';

  @override
  String eventRosterPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Personen',
      one: '1 Person',
    );
    return '$_temp0';
  }

  @override
  String get arrangeEventRoster => 'Dienste einteilen';

  @override
  String get eventNameFirst => 'Gib zuerst einen Namen ein';

  @override
  String get eventRosterEmpty => 'Noch keine Dienste';

  @override
  String get addEventStaff => 'Mitarbeitende hinzufügen';

  @override
  String get copyDuties => 'Von anderem Termin kopieren';

  @override
  String get copyDutiesHeader => 'Dienste von welchem Termin kopieren?';

  @override
  String get copyDutiesNone => 'Noch keine Dienstpläne anderer Termine';

  @override
  String dutiesCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Dienste hinzugefügt',
      one: '1 Dienst hinzugefügt',
    );
    return '$_temp0';
  }

  @override
  String get noZoneYet => 'Du bist noch keinem Gottesdienst zugeordnet. Bitte einen Admin, dich hinzuzufügen.';

  @override
  String welcomeWaitTitle(String church) {
    return 'Willkommen bei $church';
  }

  @override
  String get welcomeWaitBody => 'Sobald ein Admin dich einem Gottesdienst zuordnet, siehst du hier den Dienstplan.';

  @override
  String get waitsForZone => 'Noch keine Gottesdienste';

  @override
  String waitingForZone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Personen im Team haben noch keinen Gottesdienst',
      one: '1 Person im Team hat noch keinen Gottesdienst',
    );
    return '$_temp0';
  }

  @override
  String get inviteZones => 'Im Team dieser Gottesdienste';

  @override
  String get inviteZonesFooter => 'Ohne Auswahl sehen sie keinen Dienstplan, bis du sie einem Gottesdienst hinzufügst.';

  @override
  String get photoImport => 'Dienstplan importieren';

  @override
  String get photoImportAction => 'Dienstplan importieren';

  @override
  String get photoIntro => 'Die KI liest Fotos, PDF, Word und Excel aus';

  @override
  String photoRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Noch $count Importe in diesem Monat',
      one: 'Noch 1 Import in diesem Monat',
    );
    return '$_temp0 · wird am 1. zurückgesetzt';
  }

  @override
  String get photoTake => 'Foto aufnehmen';

  @override
  String get photoPick => 'Foto auswählen';

  @override
  String get photoPickFile => 'Datei auswählen';

  @override
  String get filePdfTooLarge => 'Die PDF ist größer als 20 MB. Nimm stattdessen Screenshots.';

  @override
  String get fileOfficeTooLarge => 'Die Word- oder Excel-Datei ist größer als 10 MB. Speichere sie als PDF.';

  @override
  String get fileTooMuch => 'Die Datei enthält zu viel. Behalte nur den Dienstplan und versuche es erneut.';

  @override
  String get fileTooManyPages => 'Die Datei hat mehr als 10 Seiten. Behalte nur die Seiten mit dem Dienstplan.';

  @override
  String get fileLocked => 'Die Datei hat ein Passwort. Entferne es oder nimm Screenshots.';

  @override
  String get fileUnreadable => 'Die Datei lässt sich nicht öffnen. Nimm eine andere oder Screenshots.';

  @override
  String get fileFailed => 'Die Datei ließ sich nicht lesen. Versuche es mit scharfen Screenshots.';

  @override
  String get fileOfficeUnavailable =>
      'Word und Excel lassen sich gerade nicht lesen. Speichere die Datei als PDF und versuche es erneut.';

  @override
  String photoRecognizing(String elapsed) {
    return 'Wird gelesen · seit $elapsed';
  }

  @override
  String get photoRecognizingHint => 'Dauert meist etwa eine Minute';

  @override
  String photoStillRecognizing(String elapsed) {
    return 'Wird noch gelesen · seit $elapsed';
  }

  @override
  String get photoStillRecognizingHint => 'Das dauert länger als sonst. Gleich geschafft.';

  @override
  String photoChurchLimit(int limit) {
    String _temp0 = intl.Intl.pluralLogic(
      limit,
      locale: localeName,
      other: 'Die $limit Importe dieses Monats sind aufgebraucht',
      one: 'Der Import dieses Monats ist aufgebraucht',
    );
    return '$_temp0. Am 1. des nächsten Monats gibt es neue.';
  }

  @override
  String get photoPlatformOff => 'Die KI-Erkennung pausiert in diesem Monat und startet im nächsten wieder';

  @override
  String get photoTooLarge => 'Das Foto ist zu groß. Schneide es auf die Tabelle zu und versuche es erneut.';

  @override
  String get photoFailed => 'Dieses Foto ließ sich nicht lesen. Versuche es mit einem schärferen.';

  @override
  String get photoUnavailable => 'Die KI-Erkennung ist gerade nicht verfügbar. Versuche es später erneut.';

  @override
  String get importPreview => 'Vorschau';

  @override
  String importFixFirst(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Punkte zu korrigieren',
      one: '1 Punkt zu korrigieren',
    );
    return '$_temp0';
  }

  @override
  String get importNoDay => 'Datum unklar';

  @override
  String importWhoIs(String name) {
    return 'Wer ist „$name“?';
  }

  @override
  String get importAddAllStaff => 'Nicht Gefundene zum Team hinzufügen';

  @override
  String importApplied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tage importiert',
      one: '1 Tag importiert',
    );
    return '$_temp0';
  }

  @override
  String importEventsHeader(int count) {
    return 'Termine · $count ausgewählt';
  }

  @override
  String get importEventOnCalendar => 'Schon im Kalender';

  @override
  String get importEventNoDate => 'Kein Datum gefunden';

  @override
  String get importSkipEvent => 'Diesen Termin nicht importieren';

  @override
  String importApplyBoth(int days, int events) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days Tage',
      one: '1 Tag',
    );
    String _temp1 = intl.Intl.pluralLogic(
      events,
      locale: localeName,
      other: '$events Termine',
      one: '1 Termin',
    );
    return '$_temp0, $_temp1 importieren';
  }

  @override
  String importApplyEvents(int events) {
    String _temp0 = intl.Intl.pluralLogic(
      events,
      locale: localeName,
      other: '$events Termine',
      one: '1 Termin',
    );
    return '$_temp0 importieren';
  }

  @override
  String importAppliedBoth(int days, int events) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days Tage',
      one: '1 Tag',
    );
    String _temp1 = intl.Intl.pluralLogic(
      events,
      locale: localeName,
      other: '$events Termine',
      one: '1 Termin',
    );
    return '$_temp0, $_temp1 importiert';
  }

  @override
  String importAppliedEvents(int events) {
    String _temp0 = intl.Intl.pluralLogic(
      events,
      locale: localeName,
      other: '$events Termine',
      one: '1 Termin',
    );
    return '$_temp0 importiert';
  }

  @override
  String importEventsFailed(String names) {
    return 'Nicht importiert: $names';
  }

  @override
  String get importNothing => 'Im Dienstplan wurden keine kommenden Termine gefunden';

  @override
  String get importNotInList =>
      'Nicht in der Mitarbeitendenliste (wie geschrieben hinzugefügt, nicht mit einem Konto verknüpft)';

  @override
  String importNear(String names) {
    return 'Ähnliche Namen in der Liste: $names';
  }

  @override
  String get importAmbiguous => 'Unklar, wer das ist (nicht mit einem Konto verknüpft)';

  @override
  String get importUnknownDuties => 'Dieser Gottesdienst hat diese Dienste nicht';

  @override
  String get importPastDays => 'Vergangene Termine, nicht importiert';

  @override
  String get importBadRows => 'Nicht lesbare Zeilen';

  @override
  String get jsonHint => 'Füge hier die ganze Antwort der KI ein';

  @override
  String get next2 => 'Vorschau';

  @override
  String get calConnect => 'Google Kalender verbinden';

  @override
  String get calReconnect => 'Neu verbinden';

  @override
  String get calNeedsReconnectStaff =>
      'Der Kalender lässt sich gerade nicht laden. Bitte einen Admin, ihn neu zu verbinden.';

  @override
  String get calPickCalendar => 'Kalender auswählen';

  @override
  String get calDisconnect => 'Trennen';

  @override
  String get calDisconnectTitle => 'Google Kalender trennen?';

  @override
  String get calDisconnectBody =>
      'In der App erstellte Termine und solche mit Dienstplan bleiben. Andere Termine aus Google Kalender werden nicht mehr angezeigt.';

  @override
  String get calConnectNote => 'Es wird nur der Kalender gelesen und geschrieben, den du auswählst';

  @override
  String get calConnectScopes => 'Lass auf dem Google-Bildschirm alle Berechtigungen angehakt';

  @override
  String get calConnectNoteCard => 'Falls deine Gemeinde ihn schon nutzt, kannst du ihn einbinden';

  @override
  String get calReconnectGoogle => 'Google Kalender neu verbinden';

  @override
  String get calReconnectNote => 'Der Zugriff ist abgelaufen. Nach dem Verbinden wird automatisch synchronisiert.';

  @override
  String get calConnectorLeft => 'Wer ihn verbunden hat, ist kein Admin mehr';

  @override
  String get calConnectorOut => 'Wer ihn verbunden hat, hat die Gemeinde verlassen';

  @override
  String get calConnectorWithdrew => 'Wer ihn verbunden hat, hat die Verbindung getrennt';

  @override
  String get calTakeOver => 'Selbst verbinden';

  @override
  String get calTakeOverTitle => 'Google Kalender selbst verbinden';

  @override
  String calTakeOverAccountNote(String calendar) {
    return 'Wenn du ein anderes Konto nutzt, gib „$calendar“ zuerst in Google Kalender für dieses Konto frei, mit der Berechtigung „Änderungen vornehmen und Termindetails ansehen“';
  }

  @override
  String calTakeOverNote(String calendar) {
    return 'Es wird nur „$calendar“ gelesen und geschrieben';
  }

  @override
  String calTakeOverReadonly(String calendar) {
    return 'Dieses Konto kann „$calendar“ nicht bearbeiten';
  }

  @override
  String get calStillSyncing => 'Der Kalender wird weiter synchronisiert';

  @override
  String get calOtherAccount => 'Anderes Konto verwenden';

  @override
  String get calTakenOver => 'Google Kalender ist jetzt über dich verbunden';

  @override
  String calConnectedBy(String name) {
    return 'Verbunden von $name';
  }

  @override
  String get calConnectedByYou => 'Von dir verbunden';

  @override
  String get calNotAdminNote =>
      'Du bist kein Admin mehr. Der Kalender der Gemeinde wird weiter mit diesem Konto synchronisiert.';

  @override
  String get calPickNote => 'Danach werden Termine mit Google Kalender synchronisiert';

  @override
  String get calStepAccount => 'Mit dem Google-Konto der Gemeinde anmelden';

  @override
  String get calStepPermissions => 'Alle Berechtigungen anhaken';

  @override
  String get calStepCalendar => 'Kalender der Gemeinde auswählen';

  @override
  String get calStepCalendarNote => 'Keinen privaten: Mitarbeitende sehen alle Termine';

  @override
  String get calGoToGoogle => 'Weiter zu Google';

  @override
  String get calNotConnectedYet => 'Google Kalender ist noch nicht verbunden';

  @override
  String get calTryAgain => 'Erneut versuchen';

  @override
  String get calConnectLater => 'Jetzt nicht';

  @override
  String get googleCalendar => 'Google Kalender';

  @override
  String get calPrimary => 'Hauptkalender des Kontos';

  @override
  String get calPickFooter => 'Mitarbeitende sehen alle Termine in diesem Kalender';

  @override
  String get calPrimaryTitle => 'Hauptkalender des Kontos verwenden?';

  @override
  String get calPrimaryBody => 'Mitarbeitende sehen alles darin, auch private Termine';

  @override
  String get calPrimaryUse => 'Verwenden';

  @override
  String get calNoEvents => 'Keine Termine in diesem Monat';

  @override
  String calNoEventsFiltered(String filter) {
    return 'Keine Termine „$filter“ in diesem Monat';
  }

  @override
  String get calShowAllEvents => 'Alle Termine anzeigen';

  @override
  String get calNoEventsMine => 'Keine Termine in diesem Monat, die mich betreffen';

  @override
  String get calNoEventsThatDay => 'Keine Termine an diesem Tag';

  @override
  String get calAllDay => 'Ganztägig';

  @override
  String get calGoogleOnly => 'Ändere diesen Termin im Google Kalender';

  @override
  String get calNewEvent => 'Neuer Termin';

  @override
  String get calNewEventGroup => 'Zu welcher Gruppe hinzufügen?';

  @override
  String get calEditEvent => 'Termin bearbeiten';

  @override
  String get calTitle => 'Name des Termins';

  @override
  String get calLocation => 'Ort';

  @override
  String get calStart => 'Beginn';

  @override
  String get calEnd => 'Ende';

  @override
  String get calDelete => 'Termin löschen';

  @override
  String calDeleted(String title) {
    return '$title gelöscht';
  }

  @override
  String get calOutOfDate =>
      'Das hat nicht geklappt. Der Kalender hat sich gerade geändert. Sieh nach und versuche es dann erneut.';

  @override
  String get calSaved => 'Termin gespeichert';

  @override
  String get calRecurThis => 'Dieser Termin';

  @override
  String get calRecurFollowing => 'Dieser und alle folgenden Termine';

  @override
  String get calRecurAll => 'Alle Termine';

  @override
  String get calRecurDeleteThis => 'Diesen Termin löschen';

  @override
  String get calRecurDeleteFollowing => 'Diesen und alle folgenden Termine löschen';

  @override
  String get calRecurDeleteAll => 'Alle Termine löschen';

  @override
  String get calRecurSaveTitle => 'Serientermin speichern';

  @override
  String get calRecurDeleteTitle => 'Serientermin löschen';

  @override
  String get calPrevMonth => 'Vorheriger Monat';

  @override
  String get calNextMonth => 'Nächster Monat';

  @override
  String get prevMeetingDay => 'Vorheriges Treffen';

  @override
  String get nextMeetingDay => 'Nächstes Treffen';

  @override
  String get calMonthAndList => 'Monat und Liste';

  @override
  String get calHideMonth => 'Nur Liste';

  @override
  String get calPickMonth => 'Monat auswählen';

  @override
  String get calThisMonth => 'Dieser Monat';

  @override
  String get calendarSetting => 'Kalender';

  @override
  String get support => 'Martha, sit unterstützen';

  @override
  String get supportVerse =>
      'So diene euer Überfluß ihrem Mangel diese teure Zeit lang, auf daß auch ihr Überfluß hernach diene eurem Mangel und ein Ausgleich geschehe; „Der viel sammelte, hatte nicht Überfluß, der wenig sammelte, hatte nicht Mangel.“';

  @override
  String get supportVerseSource => '2. Korinther 8,14–15 (Lutherbibel 1912)';

  @override
  String get supportInvite =>
      'Jede Gemeinde kann sie kostenlos nutzen. Wenn du etwas übrig hast, kannst du gern zu den Serverkosten beitragen.';

  @override
  String get supportTips => 'Einmalige Unterstützung';

  @override
  String get supportMonthly => 'Monatliche Unterstützung';

  @override
  String supportPerMonth(String price) {
    return '$price/Monat';
  }

  @override
  String get supportRestore => 'Käufe wiederherstellen';

  @override
  String get supportRate => 'Unterstütze uns mit einer Bewertung';

  @override
  String supportMonthlyTerms(String store) {
    return 'Verlängert sich jeden Monat automatisch. Jederzeit kündbar in deinen Abos bei $store.';
  }

  @override
  String get manageSubscription => 'Abo verwalten';

  @override
  String get supportThanks => 'Danke für deine Unterstützung';

  @override
  String get supportThanksBody => 'Deine Unterstützung hilft, die Serverkosten zu decken';

  @override
  String get supportPending => 'Zahlung wird verarbeitet';

  @override
  String get supportFailed => 'Die Zahlung ist nicht durchgegangen. Dir wurde nichts berechnet.';

  @override
  String get supportUnavailable => 'Der Store ist gerade nicht erreichbar. Versuche es später erneut.';

  @override
  String get supportComingSoon => 'Unterstützung in der App kommt bald';

  @override
  String get supporterBadge => 'Unterstützer';

  @override
  String get appIcon => 'App-Symbol';

  @override
  String get appIconSupporterOnly => 'Monatliche Unterstützer können das App-Symbol ändern';

  @override
  String supportMonthlyTermsAndIcons(String store) {
    return 'Monatliche Unterstützer können das App-Symbol ändern. Verlängert sich jeden Monat automatisch. Jederzeit kündbar in deinen Abos bei $store.';
  }

  @override
  String get appIconDefault => 'Standard';

  @override
  String get appIconGreen => 'Grün';

  @override
  String get appIconPurple => 'Lila';

  @override
  String get appIconNight => 'Nacht';

  @override
  String get goHome => 'Zur Startseite';

  @override
  String get churchNotFound => 'Diese Gemeinde wurde nicht gefunden';

  @override
  String get churchEntryNotMember => 'Bitte einen Admin um einen Einladungslink';

  @override
  String get churchUrlCopy => 'Gemeinde-Adresse kopieren';

  @override
  String get addToHome => 'Zum Home-Bildschirm';

  @override
  String get addToHomeIosNote =>
      'Auf dem iPhone werden bereits hinzugefügte Symbole nicht aktualisiert. Lösche das Symbol nach einer Änderung von Name oder Logo und füge es neu hinzu.';

  @override
  String get addToHomeLater => 'Jetzt nicht';

  @override
  String addToHomeDone(String name) {
    return 'Hinzugefügt. Tippe künftig auf dem Handy auf das Symbol „$name“, um sie zu öffnen.';
  }

  @override
  String get addToHomeIntro =>
      'Tippe beim nächsten Mal auf das Symbol auf deinem Home-Bildschirm, um den Dienstplan zu öffnen';

  @override
  String addToHomeBrowserGuide(String device, String browser) {
    return '$device · Anleitung für $browser';
  }

  @override
  String get addToHomeChooseBrowser => 'Sieht anders aus?';

  @override
  String get addToHomeChooseGuide => 'Anleitung auswählen';

  @override
  String get addToHomeSafariLayoutTitle => 'Safari-Ansicht';

  @override
  String get addToHomeSafariLayoutHint => 'Wähle nach den Symbolen in deiner Symbolleiste';

  @override
  String get addToHomeSafariMoreChoice => 'Ich sehe „⋯“';

  @override
  String get addToHomeSafariShareChoice => 'Ich sehe das Teilen-Symbol';

  @override
  String get addToHomeSafariMoreShare => 'Tippe auf „⋯“, dann auf „Teilen“';

  @override
  String get addToHomeSafariDirectShareHint =>
      'Die Adressleiste kann oben oder unten sein. Suche das Quadrat mit dem Pfeil nach oben.';

  @override
  String get addToHomeInApp => 'In-App-Browser';

  @override
  String get addToHomeOtherBrowser => 'Anderer Browser';

  @override
  String get addToHomeScreenshotNote => 'Tippe in deinem Browser auf die eingekreiste Taste';

  @override
  String get addToHomeAddressBar => 'Adressleiste';

  @override
  String get addToHomeChromeShare => 'Tippe neben der Adressleiste auf das Teilen-Symbol';

  @override
  String get addToHomeChromeShareHint => 'Nicht das Menü „⋯“ und nicht „Chrome teilen“';

  @override
  String get addToHomeChromeScroll => 'Nicht zu sehen? Erweitere das Teilen-Menü und scrolle nach unten.';

  @override
  String get addToHomeSafariShare => 'Tippe in Safari auf das Teilen-Symbol';

  @override
  String get addToHomeFirefoxShare => 'Tippe in der Adressleiste auf das Teilen-Symbol';

  @override
  String get addToHomeIpadMore =>
      'Falls du diese Option auf dem iPad nicht siehst, tippe im Teilen-Menü zuerst auf „Mehr“';

  @override
  String get addToHomeSelectAdd => 'Tippe auf „Zum Home-Bildschirm“';

  @override
  String get addToHomeShareMore =>
      'Wenn du nur eine Reihe von Symbolen siehst, tippe zuerst auf „Mehr anzeigen“. Bei älteren Versionen scrolle nach unten.';

  @override
  String get addToHomeIosConfirm =>
      'Wenn es den Schalter „Als Web-App öffnen“ gibt, lass ihn eingeschaltet. Tippe dann oben rechts auf „Hinzufügen“.';

  @override
  String get addToHomeOpenTitle => 'Gehe zu deinem Home-Bildschirm und tippe auf das neue Symbol';

  @override
  String addToHomeMenu(String browser) {
    return 'Tippe auf das Menü von $browser';
  }

  @override
  String get addToHomeChromeInstall => 'Installieren und Verknüpfung erstellen → Installieren';

  @override
  String get addToHomeChromeInstallHint =>
      'Bei älteren Versionen steht dort „Zum Startbildschirm hinzufügen“ oder „App installieren“. Wähle Installieren, nicht Verknüpfung erstellen.';

  @override
  String get addToHomeFirefoxInstallHint =>
      'Folge dann den Hinweisen deines Handys. Wenn nur „Zum Startbildschirm hinzufügen“ erscheint, wird womöglich nur eine Browser-Verknüpfung angelegt.';

  @override
  String get addToHomeTrouble => '„Zum Home-Bildschirm“ nicht zu finden?';

  @override
  String get addToHomeSafariTrouble =>
      'Wische das Teilen-Menü nach oben, um mehr Aktionen zu sehen. Immer noch nichts? Tippe unten auf „Aktionen bearbeiten“.';

  @override
  String addToHomeExternalTitle(String browser) {
    return 'Zuerst in $browser öffnen';
  }

  @override
  String addToHomeExternalHint(String browser) {
    return 'Kopiere die Adresse der Gemeinde, füge sie in die Adressleiste von $browser ein und mache dann mit der Anleitung weiter';
  }

  @override
  String get addToHomeEmbeddedHint => 'Du siehst diese Seite in einer App. Wechsle zuerst zum Browser deines Handys.';

  @override
  String get addToHomeUnknownHint => 'Probiere die Schritte unten';

  @override
  String addToHomeCopiedForBrowser(String browser) {
    return 'Kopiert. Öffne $browser und füge sie in die Adressleiste ein.';
  }

  @override
  String get addToHomePhoneOnly =>
      'Öffne die Adresse der Gemeinde auf deinem Handy und füge sie dann zum Home-Bildschirm hinzu';

  @override
  String get addToHomeNotificationsAfter =>
      'Schalte nach dem Öffnen vom Home-Bildschirm in den Einstellungen die Benachrichtigungen ein, um Dienst-Benachrichtigungen zu bekommen';

  @override
  String get addToHomeIosShare => 'Teilen';

  @override
  String get addToHomeIosAdd => 'Hinzufügen';

  @override
  String addToHomeIosOpen(String name) {
    return 'Tippe auf deinem Handy auf das Symbol „$name“, um sie zu öffnen, und melde dich dann erneut an';
  }

  @override
  String get addToHomeAndroidAdd => 'Zum Startbildschirm hinzufügen';

  @override
  String get addToHomeAndroidInstall => 'Installieren';

  @override
  String addToHomeAndroidOpen(String name) {
    return 'Tippe auf deinem Handy auf das Symbol „$name“, um sie zu öffnen';
  }

  @override
  String get addToHomeCardBody => 'Mit einem Tipp öffnen und Dienst-Benachrichtigungen bekommen';

  @override
  String get addToHomeCardHide => 'Nicht mehr anzeigen';

  @override
  String get notifNeedsHomeScreen => 'Füge sie zuerst zum Home-Bildschirm hinzu, um Benachrichtigungen zu bekommen';

  @override
  String get churchLink => 'Link der Startseite';

  @override
  String get churchLinkNone => 'Nicht festgelegt';

  @override
  String get churchLinkTitle => 'Titel';

  @override
  String get churchLinkBody => 'Beschreibung (optional)';

  @override
  String get churchLinkUrl => 'Link';

  @override
  String get churchLinkNeedsTitle => 'Gib einen Titel ein';

  @override
  String get churchLinkNeedsHttps => 'Gib einen Link ein, der mit https:// beginnt';

  @override
  String get churchLinkRemove => 'Link der Startseite entfernen';

  @override
  String get churchLinkRemoved => 'Link der Startseite entfernt';

  @override
  String get churchLinkOpens => 'Öffnet im Browser';

  @override
  String get linkSource => 'Täglich aktualisieren (optional)';

  @override
  String get linkSourceUrl => 'Inhalts-URL (JSON)';

  @override
  String get linkFetchTime => 'Uhrzeit der täglichen Aktualisierung';

  @override
  String get linkSourceFooter => 'Wird einmal am Tag zur eingestellten Uhrzeit durch den Inhalt des Tages ersetzt.';

  @override
  String get linkSourceFormat => 'Zum Format';

  @override
  String linkSourceUpdated(String time) {
    return 'Zuletzt aktualisiert: $time';
  }

  @override
  String linkSourceFailed(String reason) {
    return 'Letzter Abruf fehlgeschlagen: $reason';
  }

  @override
  String linkSourceFetched(String title) {
    return 'Gespeichert. „$title“ abgerufen.';
  }

  @override
  String get linkErrTimeout => 'Die Seite hat nicht innerhalb von 30 Sekunden geantwortet';

  @override
  String get linkErrTooLarge => 'Der Inhalt ist größer als 64 KB';

  @override
  String get linkErrBadFormat => 'Der Inhalt ist kein vollständiges JSON mit Datum, Titel, Text und Link';

  @override
  String get linkErrNotHttps => 'Die URL oder eine Weiterleitung ist nicht https';

  @override
  String linkErrHttp(String status) {
    return 'Die Seite hat einen Fehler zurückgegeben ($status)';
  }

  @override
  String get linkErrNetwork => 'Die Seite ist nicht erreichbar';

  @override
  String get linkErrUnknown => 'Etwas ist schiefgelaufen. Versuche es erneut.';

  @override
  String get webhook => 'Andere Systeme verbinden';

  @override
  String get webhookRowSub => 'Zum Beispiel, um Änderungen an eine LINE-Gruppe weiterzugeben';

  @override
  String get webhookUrl => 'Webhook-URL';

  @override
  String get webhookNeedsHttps => 'Gib eine URL ein, die mit https:// beginnt';

  @override
  String get webhookCalendar => 'Kalenderänderungen';

  @override
  String get webhookCalendarHint => 'Hinzugefügte, geänderte oder gelöschte Termine';

  @override
  String get webhookRoster => 'Dienstplanänderungen';

  @override
  String get webhookRosterHint => 'Änderungen innerhalb weniger Minuten werden zusammen gesendet';

  @override
  String get webhookWhichEvents => 'Welche Termine';

  @override
  String get webhookWhichEventsAll => 'Alle';

  @override
  String get webhookEventsAll => 'Alle Termine';

  @override
  String webhookWhichEventsCount(int count) {
    return '$count gewählt';
  }

  @override
  String get webhookWeekly => 'Wöchentlicher Dienstplan';

  @override
  String get webhookWeeklyOff => 'Aus';

  @override
  String get webhookWeeklyFooter => 'Sendet jede Woche die Dienstpläne der nächsten 7 Tage an die Webhook-URL';

  @override
  String get webhookWeeklySendNow => 'Jetzt senden';

  @override
  String get webhookWeeklySendNowFooter =>
      'Sendet die Dienstpläne der nächsten 7 Tage einmal sofort; der wöchentliche wird trotzdem gesendet';

  @override
  String get webhookWeeklySendBusy => 'Wird bereits gesendet. Versuche es gleich noch einmal';

  @override
  String get webhookWeeklyDay => 'Tag';

  @override
  String webhookWeeklyWeekday(String weekday) {
    return '$weekday';
  }

  @override
  String webhookWeeklyWhen(String day, String hour) {
    return '$day, $hour';
  }

  @override
  String get webhookWeeklyHour => 'Uhrzeit';

  @override
  String get webhookWhen => 'Wann senden';

  @override
  String get webhookWhenNow => 'Sofort';

  @override
  String webhookWhenDaily(String hour) {
    return 'Täglich, $hour';
  }

  @override
  String get webhookWhenNowFooter => 'Änderungen werden innerhalb weniger Minuten gesendet';

  @override
  String get webhookWhenDailyFooter =>
      'Die Änderungen eines Tages werden zu dieser Uhrzeit als eine Mitteilung gesendet';

  @override
  String get webhookWeeklyServices => 'Welche Gottesdienste';

  @override
  String get webhookFooter =>
      'Wenn sich der Kalender oder ein Dienstplan ändert, sendet Martha, sit die Änderung an diese URL und kann die Dienstpläne auch einmal pro Woche senden. Empfange sie mit einem Tool wie n8n oder Make, um sie an eine LINE-Gruppe oder anderswohin weiterzugeben.';

  @override
  String get webhookGuide => 'Einrichtungsanleitung';

  @override
  String get webhookTest => 'Test senden';

  @override
  String webhookLast(String time, String result) {
    return 'Zuletzt gesendet: $time · $result';
  }

  @override
  String get webhookOk => 'Erfolgreich';

  @override
  String webhookHttp(String status) {
    return 'Antwort $status';
  }

  @override
  String get webhookTimeout => 'Zeitüberschreitung';

  @override
  String get webhookNetwork => 'Verbindung fehlgeschlagen';

  @override
  String get webhookRotate => 'Geheimnis ersetzen';

  @override
  String get webhookRotateTitle => 'Geheimnis ersetzen?';

  @override
  String get webhookRotateMessage =>
      'Das alte Geheimnis funktioniert sofort nicht mehr. Der Empfänger muss das neue verwenden.';

  @override
  String get webhookRotateAction => 'Ersetzen';

  @override
  String get webhookSecretTitle => 'Signatur-Geheimnis';

  @override
  String get webhookSecretShow => 'Anzeigen';

  @override
  String get webhookSecretHide => 'Ausblenden';

  @override
  String get webhookSecretFooter => 'Mit diesem Geheimnis prüfst du, dass Benachrichtigungen von Martha, sit kommen.';

  @override
  String get webhookCopySecret => 'Kopieren';

  @override
  String get webhookSecretCopied => 'Geheimnis kopiert';

  @override
  String get webhookSecretChanged => 'Geheimnis ersetzt';

  @override
  String get webhookOff => 'Trennen';

  @override
  String get webhookOffTitle => 'Trennen?';

  @override
  String get webhookOffMessage => 'URL und Geheimnis werden gelöscht. Du musst alles neu einrichten.';

  @override
  String get webhookOffAction => 'Trennen';

  @override
  String get exportData => 'Daten exportieren';

  @override
  String get exported => 'Exportiert';

  @override
  String get exportCsvFile => 'Dienstplaene.csv';

  @override
  String get exportCsvDate => 'Datum';

  @override
  String get exportCsvService => 'Gottesdienst oder Termin';

  @override
  String get exportCsvRole => 'Dienst';

  @override
  String get exportCsvPeople => 'Mitarbeitende';

  @override
  String get errMoveInvalid => 'Das ist keine Umzugsdatei. Prüfe, ob du die richtige Datei gewählt hast.';

  @override
  String get errMoveTooLarge =>
      'Mehr als 2.000 Mitarbeitende oder 20.000 Dienste lassen sich nicht automatisch umziehen. Eröffne ein Issue für marthasit auf GitHub.';

  @override
  String get moveFromSelfHost => 'Von der alten Version umziehen';

  @override
  String get moveIntro =>
      'Führe den Umzugsbefehl in der Cloud Shell der alten Version (church-staff-pwa) aus und lade dann die erzeugte Umzugsdatei hoch. Die Gemeinde wird erst angelegt, nachdem du die Vorschau bestätigt hast.';

  @override
  String get movePickFile => 'Umzugsdatei wählen';

  @override
  String get moveHowTo => 'So erstellst du die Umzugsdatei';

  @override
  String get moveReading => 'Umzugsdatei wird gelesen …';

  @override
  String get moveContents => 'Inhalt der Umzugsdatei';

  @override
  String get moveMembers => 'Mitarbeitende';

  @override
  String moveMembersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Personen',
      one: '1 Person',
    );
    return '$_temp0';
  }

  @override
  String get moveRosters => 'Dienstpläne';

  @override
  String moveRostersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Dienstpläne',
      one: '1 Dienstplan',
    );
    return '$_temp0';
  }

  @override
  String get moveServices => 'Gottesdienste';

  @override
  String get moveWhoAmI => 'Welche Person bist du?';

  @override
  String get moveWhoAmIFooter =>
      'Wähle dich aus, um deine Dienste und Kleingruppen aus der alten Version in dieses Konto zu übernehmen. Sonst wird dein altes Ich zu einer anderen Person, die sich noch nicht angemeldet hat.';

  @override
  String get moveCreate => 'Gemeinde anlegen und umziehen';

  @override
  String moveDone(String church) {
    return '„$church“ angelegt';
  }

  @override
  String get noAccount => 'Kein Konto';

  @override
  String noAccountCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Personen ohne Konto',
      one: '1 Person ohne Konto',
    );
    return '$_temp0';
  }

  @override
  String claimTitle(String church) {
    return '$church beitreten?';
  }

  @override
  String get claimBody => 'Deine bisherigen Dienste sind zu Martha, sit umgezogen.';

  @override
  String claimByNameTitle(String name) {
    return 'Bist du „$name“ in den Dienstplänen?';
  }

  @override
  String claimByNameBody(String name) {
    return 'Wenn ja, werden die Dienste von „$name“ und die zugehörigen Gottesdienste zu deinen';
  }

  @override
  String claimSmallGroups(String groups) {
    return 'Kleingruppen: $groups';
  }

  @override
  String claimServe(String service, String duty) {
    return '$service: $duty';
  }

  @override
  String get claimByNameYes => 'Das bin ich';

  @override
  String get claimByNameNo => 'Das bin ich nicht';

  @override
  String claimByNameDone(String name) {
    return 'Die Dienste von „$name“ gehören jetzt dir';
  }

  @override
  String get claimJoin => 'Beitreten';

  @override
  String get claimDecline => 'Nicht beitreten';

  @override
  String get movedPasswordNote =>
      'Aus der alten Version umgezogen? Registriere dich mit derselben E-Mail-Adresse neu. Bei einer Google-Adresse kannst du dich auch mit Google anmelden.';

  @override
  String get pendingDelete => 'Diesen Eintrag löschen';

  @override
  String pendingDeleteTitle(String name) {
    return 'Eintrag von „$name“ löschen?';
  }

  @override
  String get pendingDeleteBody =>
      'Die Person kann ihn dann nicht mehr per E-Mail beanspruchen. Ihr Name bleibt in den Dienstplänen.';

  @override
  String get pendingDeleted => 'Gelöscht';

  @override
  String get pendingRenamed => 'Umbenannt';

  @override
  String get claimAskEntry => 'Schon im Dienstplan?';

  @override
  String get claimAskPick => 'Welche Person bist du?';

  @override
  String claimAskTitle(String name) {
    return 'Bist du „$name“?';
  }

  @override
  String claimAskBody(String name) {
    return 'Sobald ein Admin das bestätigt, werden die Dienste von „$name“ und die zugehörigen Gottesdienste zu deinen';
  }

  @override
  String get claimAskSend => 'Senden';

  @override
  String claimAskWaiting(String name) {
    return 'Wartet darauf, dass ein Admin bestätigt, dass du „$name“ bist';
  }

  @override
  String claimAsksCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Personen sagen, sie stehen im Dienstplan',
      one: '1 Person sagt, sie steht im Dienstplan',
    );
    return '$_temp0';
  }

  @override
  String claimAskSays(String name) {
    return 'Sagt, „$name“ zu sein';
  }

  @override
  String get claimAskConfirm => 'Bestätigen';

  @override
  String claimAskConfirmLabel(String name) {
    return '$name bestätigen';
  }

  @override
  String claimAskDenyLabel(String name) {
    return '$name ablehnen';
  }

  @override
  String get claimAskDenied => 'Abgelehnt';

  @override
  String get mergePending => 'Mit Mitarbeitenden ohne Konto zusammenführen';

  @override
  String get mergePendingFooter => 'War die Person schon im Dienstplan, kommen ihre Dienste beim Zusammenführen zurück';

  @override
  String get mergePendingPick => 'Mitarbeitende ohne Konto auswählen';

  @override
  String mergePendingTitle(String pending, String member) {
    return 'Sind $pending und $member dieselbe Person?';
  }

  @override
  String mergePendingSameName(String name) {
    return 'Sind diese beiden $name dieselbe Person?';
  }

  @override
  String get mergePendingBody => 'Nach dem Zusammenführen lassen sie sich nicht mehr trennen';

  @override
  String get presetIdentities => 'Rolle in der Gemeinde nach dem Beitritt';

  @override
  String mergePendingIdentities(String name, String identities, String member) {
    return 'Die für $name vorab gesetzten Rollen ($identities) werden $member hinzugefügt';
  }

  @override
  String get mergePendingAction => 'Zusammenführen';

  @override
  String get merged => 'Zusammengeführt';

  @override
  String get mergeSuggestion => 'Steht auch unter diesem Namen ohne Konto';

  @override
  String mergeSuggestionLabel(String name) {
    return '$name zusammenführen';
  }

  @override
  String get fundingTitle => 'Unterstützung in diesem Monat';

  @override
  String fundingProgress(String available, String target) {
    return '$available / $target';
  }

  @override
  String fundingBalanceShort(String amount) {
    return 'Bisher fehlen $amount';
  }

  @override
  String get fundingBalanceEven => 'Bisher halten sich Einnahmen und Kosten die Waage';

  @override
  String fundingBalanceOver(String amount) {
    return 'Bisher $amount im Plus';
  }

  @override
  String fundingBalanceOverMonths(String amount, int months) {
    String _temp0 = intl.Intl.pluralLogic(
      months,
      locale: localeName,
      other: '$months weitere Monate',
      one: '1 weiteren Monat',
    );
    return 'Bisher $amount im Plus, genug für etwa $_temp0';
  }

  @override
  String fundingCarried(String amount) {
    return 'Enthält $amount aus früheren Monaten';
  }

  @override
  String get fundingCosts => 'Serverkosten';

  @override
  String fundingTarget(String amount) {
    return 'Monatsziel $amount';
  }

  @override
  String get fundingTargetUpdating => 'Monatsziel wird aktualisiert …';

  @override
  String get fundingCostsHeader => 'Kosten';

  @override
  String get fundingCostsFooter =>
      'Aktualisiere sie, wenn sich Preise ändern. Trage ein, was tatsächlich bezahlt wurde. Jährliche Posten werden gleichmäßig auf die Monate verteilt; ein einmaliger Posten zählt nur im Monat der Zahlung, und wenn er am Monatsende bezahlt wird, kannst du den Folgemonat eintragen. Namen und Beträge sind auf der Unterstützungsseite öffentlich.';

  @override
  String get supportRecords => 'Unterstützungszahlungen';

  @override
  String supportRecordsMonth(String month, int count) {
    return '$month: $count';
  }

  @override
  String get supportKindAll => 'Alle';

  @override
  String get supportKindOnce => 'Einmalig';

  @override
  String get supportKindMonthly => 'Monatlich';

  @override
  String get paidOnWeb => 'Website';

  @override
  String get supportRefunded => 'Erstattet';

  @override
  String supportMonthSplit(String once, String monthly) {
    return 'Einmalig $once · Monatlich $monthly';
  }

  @override
  String get supportRecordsNone => 'Noch keine Unterstützungszahlungen';

  @override
  String get fundingMonthsHeader => 'Letzte Monate';

  @override
  String fundingMonthValue(String received, String target) {
    return '$received / $target';
  }

  @override
  String get costAdd => 'Posten hinzufügen';

  @override
  String get costEdit => 'Kostenposten';

  @override
  String get costName => 'Name';

  @override
  String get costAmount => 'Betrag';

  @override
  String get costPerMonth => 'Monatlich';

  @override
  String get costPerYear => 'Jährlich';

  @override
  String get costPerOnce => 'Einmalig';

  @override
  String get costPaidMonth => 'Zahlungsmonat (zum Beispiel 2026-10)';

  @override
  String get costStartMonth => 'Zählt ab Monat (zum Beispiel 2026-11; leer heißt 2026-10)';

  @override
  String costValueOnce(String amount) {
    return '$amount · einmalig';
  }

  @override
  String costValueMonth(String amount) {
    return '$amount · monatlich';
  }

  @override
  String costValueYear(String amount) {
    return '$amount · jährlich';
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
  String get fundingWhereItGoes => 'Wohin es jeden Monat geht';

  @override
  String get fundingYearlySplit => 'Jährliche Kosten werden auf die Monate verteilt';

  @override
  String get fundingRatesBy => 'Wechselkurse: Exchange Rate API';

  @override
  String get fundingSpent => 'Kosten';

  @override
  String get fundingReceivedAll => 'Erhaltene Unterstützung';

  @override
  String get fundingDetailShort => 'Es fehlen';

  @override
  String get fundingDetailOver => 'Im Plus';

  @override
  String get importAdvanced => 'Erweitert';

  @override
  String get importCopyPrompt => 'KI-Prompt kopieren';

  @override
  String get importPromptCopied =>
      'Kopiert. Schicke ihn zusammen mit dem Dienstplan an eine KI und füge dann das JSON ein, das sie antwortet';

  @override
  String get importPhotoFormatError =>
      'Das erkannte Ergebnis hat nicht das richtige Format. Erkenne es erneut oder nutze das erweiterte JSON.';

  @override
  String get importJsonSyntaxError => 'Ungültiges JSON. Füge die ganze Antwort der KI ein.';

  @override
  String get importJsonEdit => 'JSON bearbeiten';

  @override
  String get importJsonArrayRequired => 'Gib ein JSON-Array ein';

  @override
  String get importEditDate => 'Datum bearbeiten';

  @override
  String get importEditDuty => 'Dienst bearbeiten';

  @override
  String get importDutyLabel => 'Dienst';

  @override
  String get importPeopleLines => 'Namen';

  @override
  String get importAddEventAction => 'Anlass hinzufügen';

  @override
  String get importEditEvent => 'Anlass bearbeiten';

  @override
  String get importConflict =>
      'Der Dienstplan hat sich geändert. Prüfe die Unterschiede noch einmal, bevor du sie übernimmst.';

  @override
  String get importScopeChanged => 'Die Gemeinde oder das Konto hat sich geändert. Importiere erneut.';

  @override
  String importRow(int number) {
    return 'Zeile $number';
  }

  @override
  String get importDateLabel => 'Datum';

  @override
  String get importDateMissing => 'Zum Auswählen tippen';

  @override
  String get importFixDuty => 'Dienst korrigieren';

  @override
  String get importPeopleArrayHint => 'people muss ein Array von Namen sein';

  @override
  String get importFixEvent => 'Anlass korrigieren';

  @override
  String importChangeDuty(String role, String before, String after) {
    return '$role: $before → $after';
  }

  @override
  String importRemoveEvent(String name) {
    return 'Anlass entfernen: $name';
  }

  @override
  String importChangedColor(String before, String after) {
    return '$before → $after';
  }

  @override
  String get importNoChange => 'Keine Änderungen an den Einteilungen';

  @override
  String get importNoCandidate => 'Nicht gefunden';

  @override
  String importCandidates(String names) {
    return 'Vorschläge: $names';
  }

  @override
  String get importNamesNoMatch => 'Noch nicht zugeordnete Namen';

  @override
  String get importNamesMatched => 'Zugeordnet';

  @override
  String get importGuestsHeader => 'Nicht im Team, nur der Name';

  @override
  String importFromPhoto(String name) {
    return 'Im Dienstplan steht „$name“';
  }

  @override
  String importAddStaffTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Teammitglieder hinzufügen',
      one: '1 Teammitglied hinzufügen',
    );
    return '$_temp0';
  }

  @override
  String get importRepairSettings => 'Gemeinde-Einstellungen korrigieren (optional)';

  @override
  String get importNoSettingsChange => 'Das ändert weder Mitarbeitende noch Gemeinde-Einstellungen';

  @override
  String importAddConfiguredDuty(String role, String service) {
    return '„$role“ zu den Diensten von $service hinzufügen';
  }

  @override
  String importAddCommonEvent(String name, String service) {
    return '„$name“ zu den häufigen Anlässen von $service hinzufügen';
  }

  @override
  String importNotCommonEvent(String name) {
    return 'Kein häufiger Anlass: $name';
  }

  @override
  String get importChangesHeader => 'Änderungen zum Übernehmen';

  @override
  String importSummaryAdd(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count neu',
      one: '1 neu',
    );
    return '$_temp0';
  }

  @override
  String importSummaryChange(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count geändert',
      one: '1 geändert',
    );
    return '$_temp0';
  }

  @override
  String importSummaryReplace(String names) {
    return 'Ersetzt $names';
  }

  @override
  String get importBlankHeader => 'Im Dienstplan leere Dienste';

  @override
  String importBlankNone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count leere Tage, nicht eingeteilt',
      one: '1 leerer Tag, nicht eingeteilt',
    );
    return '$_temp0';
  }

  @override
  String importBlankSome(int scheduled, int off) {
    return '$scheduled offen, $off nicht eingeteilt';
  }

  @override
  String importBlankAll(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tage offen',
      one: '1 Tag offen',
    );
    return '$_temp0';
  }

  @override
  String importBlankDays(String role) {
    return '$role: leere Tage';
  }

  @override
  String importBlankHint(String role) {
    return 'Hake die Tage an, an denen $role gebraucht wird';
  }

  @override
  String get importBlankOff => 'Nicht eingeteilt';

  @override
  String importSummaryDrop(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nicht eingeteilt',
      one: '1 nicht eingeteilt',
    );
    return '$_temp0';
  }

  @override
  String importOffMovedRow(String day) {
    return 'Gottesdienst verschoben auf $day';
  }

  @override
  String importOffRead(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Namen gelesen',
      one: '1 Name gelesen',
    );
    return '$_temp0';
  }

  @override
  String get importKeepOriginal => 'Aktuelles beibehalten';

  @override
  String importKeepToggleLabel(String name) {
    return 'Änderungen auf $name anwenden';
  }

  @override
  String importRequiredField(String field) {
    return '$field eingeben';
  }

  @override
  String get importColor => 'Farbe';

  @override
  String get importIssueRowObject => 'Jede Zeile braucht ein Datum und Dienste';

  @override
  String get importIssueRowFields => 'Eine Zeile darf nur Datum, Dienste und Anlässe enthalten';

  @override
  String get importIssueDate => 'Gib ein gültiges Datum ein, z. B. 2026-12-06';

  @override
  String get importIssueDuplicateDate => 'Doppeltes Datum. Fasse sie in einer Zeile zusammen.';

  @override
  String get importIssueDutiesArray => 'Die Dienste müssen eine Liste in [ ] sein';

  @override
  String importIssueDutyFields(int index) {
    return 'Dienst $index: Erlaubt sind nur Dienstname und Namen der Personen';
  }

  @override
  String importIssueRole(int index) {
    return 'Dienst $index: Braucht einen Namen, den kein anderer Dienst hat';
  }

  @override
  String importIssuePeopleArray(int index) {
    return 'Dienst $index: Die Namen müssen eine Liste ohne leere Namen sein; nimm [], wenn niemand eingeteilt ist';
  }

  @override
  String importIssueDuplicatePeople(int index) {
    return 'Dienst $index: Ein Name kommt doppelt vor';
  }

  @override
  String get importIssueEventsArray => 'Die Anlässe müssen eine Liste in [ ] sein';

  @override
  String importIssueEventObject(int index) {
    return 'Anlass $index: Braucht einen Namen und eine Farbe';
  }

  @override
  String importIssueEventName(int index) {
    return 'Anlass $index: Braucht einen Namen, den kein anderer Anlass hat';
  }

  @override
  String importIssueEventColor(int index) {
    return 'Bitte eine Farbe für Anlass $index wählen';
  }

  @override
  String get appRunningVersion => 'Aktuelle Version';

  @override
  String appVersionWithFix(String version, int patch) {
    return '$version · Korrektur $patch';
  }

  @override
  String get appVersionDevelopment => 'Entwicklungs-Build (noch kein Release)';

  @override
  String get updateRequiredTitle => 'Bitte aktualisiere Martha, sit';

  @override
  String get updateRequiredBody => 'Diese Version ist zu alt. Aktualisiere sie, um die App weiter zu nutzen.';

  @override
  String updateRequiredOpen(String store) {
    return 'In $store aktualisieren';
  }

  @override
  String get updateRequiredWebBody => 'Diese Version ist zu alt. Lade neu, um die App weiter zu nutzen.';

  @override
  String get updateRequiredWebReload => 'Neu laden';

  @override
  String get appUpdateCheck => 'Nach Updates suchen';

  @override
  String get appUpdateChecking => 'Wird geprüft …';

  @override
  String get appUpdateApply => 'Neu laden';

  @override
  String get appUpdateApplying => 'Wird aktualisiert …';

  @override
  String get saving => 'Wird gespeichert …';

  @override
  String get notSaved => 'Nicht gespeichert';

  @override
  String get appUpdateCurrent => 'Du hast die neueste Version';

  @override
  String get appUpdateReady => 'Eine neue Version ist verfügbar';

  @override
  String get appUpdateFinishEditing => 'Du hast ungespeicherte Änderungen. Speichere sie und aktualisiere dann.';

  @override
  String get appUpdateFinishEditingNote => 'Speichere zuerst, was du gerade bearbeitest';

  @override
  String get appUpdateFailed => 'Aktualisierung nicht möglich. Prüfe deine Verbindung und versuche es erneut.';

  @override
  String get appUpdateScopeChanged => 'Das Konto oder die Gemeinde hat sich geändert. Suche erneut nach Updates.';

  @override
  String get appUpdateCheckFirst => 'Suche zuerst nach Updates';

  @override
  String get rosterShowMore => 'Mehr anzeigen';

  @override
  String get rosterShowPrevious => 'Frühere Dienstpläne';

  @override
  String get rosterNoEarlier => 'Keine früheren Dienstpläne';

  @override
  String get pickerGuestNames => 'Zuvor eingetragen';

  @override
  String get serviceSettingsSaved => 'Gottesdienst aktualisiert';

  @override
  String get serviceSyncOriginalEvent => 'Ursprünglicher Anlass';

  @override
  String get serviceSyncOriginalDuty => 'Ursprünglicher Dienst';

  @override
  String serviceFutureSyncTitle(String from, String to) {
    return '„$from“ mit „$to“ abgleichen';
  }

  @override
  String serviceFutureSyncSaved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count künftige Dienstpläne abgeglichen',
      one: '1 künftiger Dienstplan abgeglichen',
    );
    return '$_temp0';
  }

  @override
  String get serviceSyncFutureRosters => 'Künftige Dienstpläne abgleichen';

  @override
  String get rosterFutureChangesNone => 'Keine künftigen Dienstpläne müssen geändert werden';

  @override
  String get rosterFutureChangesFooter => 'Geändert werden nur gespeicherte Dienstpläne ab morgen';

  @override
  String get rosterFutureChangesConflict => 'Es gibt schon einen Eintrag mit demselben Namen. Ändere ihn zuerst.';

  @override
  String get rosterApplyFutureChanges => 'Änderungen anwenden';

  @override
  String get rosterRemoveFutureGuest => 'Nicht an späteren Terminen';

  @override
  String rosterRemoveFutureGuestTitle(String name) {
    return '„$name“ von späteren Terminen entfernen';
  }

  @override
  String rosterFutureGuestRemoved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Von $count Terminen entfernt',
      one: 'Von 1 Termin entfernt',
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
  String get errConflict =>
      'Jemand anderes im Team hat das gerade geändert. Lade neu und nimm deine Änderung noch einmal vor.';

  @override
  String get errOfflineReadOnly => 'Du bist offline. Verbinde dich, um Änderungen zu speichern.';

  @override
  String get errTooManyChanges =>
      'Du kannst höchstens 500 Dienstpläne auf einmal ändern. Nimm die Änderungen in kleineren Schritten vor.';

  @override
  String get errTooManyLedDuties =>
      'Du hast die Höchstzahl an Aufgaben erreicht, die du leiten kannst. Es kann keine weitere hinzugefügt werden.';

  @override
  String get errDutyHasLead => 'Diese Aufgabe hat bereits eine verantwortliche Person.';

  @override
  String get undoDone => 'Rückgängig gemacht';

  @override
  String get undoFailed => 'Rückgängig machen nicht möglich. Versuche es erneut.';

  @override
  String get offlineReadOnlyBanner =>
      'Offline. Du siehst den zuletzt geladenen Stand. Verbinde dich, um Änderungen zu speichern.';

  @override
  String get calendarCached => 'Du siehst den zuletzt geladenen Stand';

  @override
  String calendarReadAt(String time) {
    return 'Aktualisiert um $time';
  }

  @override
  String get calDescription => 'Termindetails';

  @override
  String get calDuplicate => 'Termin duplizieren';

  @override
  String get calPastEvents => 'Frühere Termine';

  @override
  String get homeUpcomingEvents => 'Kommende Termine';

  @override
  String get homeServicesViewAll => 'Alle anzeigen';

  @override
  String get allServicesTitle => 'Alle Gottesdienste';

  @override
  String get linkErrNotToday => 'Die Quelle hat den heutigen Inhalt noch nicht veröffentlicht';

  @override
  String linkSourceToday(String reason) {
    return 'Der heutige Inhalt wurde nicht aktualisiert: $reason';
  }

  @override
  String get linkSourceRetry => 'Jetzt aktualisieren';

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
    return '$name (du)';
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
  String get timeZone => 'Zeitzone';

  @override
  String timeZoneChangeTitle(String city) {
    return 'Zur Zeit von $city wechseln?';
  }

  @override
  String get timeZoneChangeBody =>
      'Terminzeiten werden in der neuen Zeitzone angezeigt. Die Daten der Dienstpläne bleiben gleich.';

  @override
  String timeZoneChange(String city) {
    return 'Zur Zeit von $city wechseln';
  }

  @override
  String churchLocalTime(String city) {
    return 'Ortszeit der Gemeinde ($city)';
  }

  @override
  String calendarTimeZoneDiffers(String zone, String city) {
    return 'Dieser Kalender ist auf $zone eingestellt, nicht auf die Zeitzone der Gemeinde ($city). Die Kalenderzeiten folgen der Zeitzone der Gemeinde.';
  }

  @override
  String get cityAuckland => 'Auckland';

  @override
  String get citySydney => 'Sydney';

  @override
  String get cityMelbourne => 'Melbourne';

  @override
  String get cityTokyo => 'Tokio';

  @override
  String get citySeoul => 'Seoul';

  @override
  String get cityTaipei => 'Taipeh';

  @override
  String get cityHongKong => 'Hongkong';

  @override
  String get citySingapore => 'Singapur';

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
  String get cityBeijing => 'Peking';

  @override
  String get cityManila => 'Manila';

  @override
  String get cityPerth => 'Perth';

  @override
  String get citySaoPaulo => 'São Paulo';

  @override
  String get cityRome => 'Rom';

  @override
  String get cityMadrid => 'Madrid';

  @override
  String get cityLisbon => 'Lissabon';

  @override
  String get cityBuenosAires => 'Buenos Aires';

  @override
  String get signInMethods => 'Anmeldemethoden';

  @override
  String get signInMethodPassword => 'E-Mail und Passwort';

  @override
  String get linkGoogle => 'Google-Konto verknüpfen';

  @override
  String get linkedGoogle => 'Google-Konto verknüpft';

  @override
  String get linkApple => 'Apple-Konto verknüpfen';

  @override
  String get linkedApple => 'Apple-Konto verknüpft';

  @override
  String get unlink => 'Trennen';

  @override
  String unlinkTitle(String method) {
    return 'Verknüpfung mit $method aufheben?';
  }

  @override
  String unlinkBody(String email) {
    return 'Du kannst dich dann nicht mehr mit $email in diesem Konto anmelden';
  }

  @override
  String get errCredentialInUse =>
      'Dieses Konto hat bereits ein eigenes Martha-, sit-Konto. Um es zu verknüpfen, melde dich damit an und lösche zuerst dieses Konto.';

  @override
  String get onlineRefundHeader => 'Rückerstattungen der Online-Unterstützung';

  @override
  String get onlineRefundFooter =>
      'Nachdem du eine Zahlung im ECPay-Backoffice erstattet hast, gib ihre Händler-Bestellnummer ein, um sie aus den Serverkosten herauszurechnen';

  @override
  String get onlineRefundAdd => 'Rückerstattung abziehen';

  @override
  String get onlineRefundOrderNo => 'Händler-Bestellnummer (MerchantTradeNo)';

  @override
  String get onlineRefundApply => 'Abziehen';

  @override
  String onlineRefunded(String month, String amount) {
    return '$amount von $month abgezogen';
  }

  @override
  String get onlineRefundNotFound => 'Keine Online-Zahlung hat diese Bestellnummer. Prüfe sie im ECPay-Backoffice.';

  @override
  String get photoAiTitle => 'Dienstpläne mit KI lesen';

  @override
  String get photoAiBody =>
      'Dein Dienstplan und die Mitarbeitendenliste deiner Gemeinde gehen zum Auslesen an Googles Gemini. Google nutzt sie nicht zum Training von KI.';

  @override
  String get photoAiAgree => 'Zustimmen und fortfahren';

  @override
  String onlineRefundAlready(String month) {
    return 'Das wurde bereits von $month abgezogen';
  }

  @override
  String get identitySmallGroupLead => 'Kleingruppenleitung';

  @override
  String identitySmallGroupLeadOf(String group) {
    return 'Leitung der Kleingruppe $group';
  }

  @override
  String canSmallGroupLead(String group) {
    return 'Leitet die Termine von $group, trägt die Anwesenheit ein und fügt Mitarbeitende hinzu oder entfernt sie';
  }

  @override
  String get smallGroups => 'Kleingruppen';

  @override
  String get addSmallGroup => 'Kleingruppe hinzufügen';

  @override
  String get smallGroupName => 'Name der Kleingruppe';

  @override
  String smallGroupOfService(String service) {
    return 'Eine Kleingruppe von $service';
  }

  @override
  String get smallGroupMeets => 'Trifft sich';

  @override
  String get meetsNotSet => 'Nicht festgelegt';

  @override
  String meetsWeekly(String weekday) {
    return '$weekday, jede Woche';
  }

  @override
  String meetsBiweekly(String weekday) {
    return '$weekday, alle zwei Wochen';
  }

  @override
  String get meetsEveryWeek => 'Jede Woche';

  @override
  String get meetsEveryOtherWeek => 'Alle zwei Wochen';

  @override
  String get meetsEveryMonth => 'Monatlich';

  @override
  String meetsMonthly(String weeks, String weekday) {
    return 'Monatlich: $weekday, Woche $weeks';
  }

  @override
  String meetsWeekOfMonth(int n, String weekday) {
    return '$weekday, Woche $n';
  }

  @override
  String get serviceStartWeek => 'Ab';

  @override
  String get thisWeek => 'Diese Woche';

  @override
  String get nextWeek => 'Nächste Woche';

  @override
  String get weekAfterNext => 'Übernächste Woche';

  @override
  String get nextMeeting => 'Nächstes Treffen';

  @override
  String get assignSmallGroupLead => 'Leitung festlegen';

  @override
  String get smallGroupLeadUnassigned => 'Keine';

  @override
  String get deleteSmallGroup => 'Kleingruppe löschen';

  @override
  String deleteSmallGroupTitle(String name) {
    return '„$name“ löschen?';
  }

  @override
  String smallGroupDeleted(String name) {
    return '„$name“ gelöscht';
  }

  @override
  String get attendance => 'Anwesenheit';

  @override
  String get attendanceSub => 'Wer sie einträgt, wird am Tag um 21 Uhr erinnert';

  @override
  String get attendanceHeader => 'Anwesenheit';

  @override
  String attendanceCount(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString Personen',
      one: '1 Person',
    );
    return '$_temp0';
  }

  @override
  String get attendanceMissing => 'Nicht eingetragen';

  @override
  String get attendanceNone => 'Kein Treffen';

  @override
  String get attendanceFill => 'Anwesenheit eintragen';

  @override
  String get attendanceCountField => 'Wie viele waren da';

  @override
  String get attendanceNote => 'Notiz';

  @override
  String get attendanceNewcomersField => 'Neue';

  @override
  String get attendanceDecisionsField => 'Entscheidungen';

  @override
  String attendanceNewcomers(int count) {
    return 'Neue $count';
  }

  @override
  String attendanceDecisions(int count) {
    return 'Entscheidungen $count';
  }

  @override
  String get attendanceExtrasOver => 'Darf nicht höher sein als die Zahl der Anwesenden';

  @override
  String attendanceNoDuty(String duties) {
    return 'An diesem Tag ist niemand bei $duties eingeteilt';
  }

  @override
  String get attendanceNoMeeting => 'Kein Treffen';

  @override
  String get attendanceNoDays => 'Noch keine Treffen zum Eintragen';

  @override
  String get attendanceNoMeets => 'Noch keine Treffzeit festgelegt';

  @override
  String get attendanceOtherDay => 'Anderes Datum eintragen';

  @override
  String get attendanceOff => 'Aus';

  @override
  String get fill => 'Eintragen';

  @override
  String get attendanceListedOnDay => 'Treffen erscheinen hier am selben Tag';

  @override
  String get attendanceSetFillers => 'Zuständige festlegen';

  @override
  String attendanceOverviewMissing(int count) {
    return '$count noch nicht eingetragen';
  }

  @override
  String get attendanceOverviewDone => 'Alles eingetragen';

  @override
  String get attendanceTodayWaiting => 'Die von heute ist noch nicht eingetragen';

  @override
  String get attendanceRemind => 'Erinnern';

  @override
  String get attendanceExport => 'Exportieren';

  @override
  String get attendanceCsvFile => 'Anwesenheit.csv';

  @override
  String get attendanceCsvGroup => 'Treffen';

  @override
  String get attendanceCsvCount => 'Anwesenheit';

  @override
  String get attendanceCsvNote => 'Notiz';

  @override
  String get rosterTable => 'Tabelle';

  @override
  String get planWholeTable => 'Gesamten Dienstplan ansehen';

  @override
  String get serveCountsTitle => 'Anzahl der Dienste';

  @override
  String serveCountsMonths(String from, String to) {
    return '$from–$to';
  }

  @override
  String get serveCountsAll => 'Alle Gottesdienste und Termine';

  @override
  String serveCountsDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days Tage',
      one: '1 Tag',
    );
    return '$_temp0';
  }

  @override
  String serveCountsWeeks(int weeks) {
    return '$weeks Wochen in Folge';
  }

  @override
  String serveCountsTwice(int duties, int days, String more) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days Tagen',
      one: '1 Tag',
    );
    String _temp1 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days Tagen',
      one: '1 Tag',
    );
    String _temp2 = intl.Intl.selectLogic(
      more,
      {
        'true': '$duties Dienste, 2 oder mehr an $_temp0',
        'other': '$duties Dienste, 2 an $_temp1',
      },
    );
    return '$_temp2';
  }

  @override
  String serveCountsBoth(String weeks, String twice) {
    return '$weeks · $twice';
  }

  @override
  String get serveCountsNone => 'Noch niemand eingeteilt';

  @override
  String get attendanceRemindSent => 'Erinnert';

  @override
  String attendanceRemindNobody(String names) {
    return 'Niemand kann die Erinnerung für $names erhalten';
  }

  @override
  String get attendanceRemindNoOne => 'Niemand kann die Erinnerung erhalten';

  @override
  String attendanceRemindSomeNobody(String names) {
    return 'Erinnert\nNiemand kann die Erinnerung für $names erhalten';
  }

  @override
  String attendanceInfoLabel(String name) {
    return 'Meldeeinstellungen von $name';
  }

  @override
  String get attendanceRemindSetup => 'Einstellungen';

  @override
  String get attendanceTogether => 'Gemeinsam getroffen mit';

  @override
  String attendanceWith(String name) {
    return 'Mit $name';
  }

  @override
  String attendanceOf(String name) {
    return 'Anwesenheit von $name';
  }

  @override
  String get attendanceFillers => 'Gemeldet von';

  @override
  String get ministryAttendanceFillers => 'Wer die Teilnehmerzahl meldet';

  @override
  String get gatherings => 'Weitere Treffen';

  @override
  String get addGathering => 'Treffen hinzufügen';

  @override
  String get gatheringName => 'Name';

  @override
  String get deleteGathering => 'Dieses Treffen löschen';

  @override
  String gatheringDeleted(String name) {
    return '„$name“ gelöscht';
  }

  @override
  String get attendancePrevWeek => 'Vorherige Woche';

  @override
  String get attendanceNextWeek => 'Nächste Woche';

  @override
  String get errRemindedToday => 'Heute schon erinnert';

  @override
  String get errCoverAway => 'Die Person kann an diesem Tag nicht dienen. Frage jemand anderen.';

  @override
  String get errTogetherFilled => 'Eine ausgewählte Gruppe hat die Anwesenheit dieses Tages schon eingetragen';

  @override
  String get notifAttendance => 'Anwesenheits-Erinnerungen';

  @override
  String get notifAttendanceSub => 'Am Tag des Treffens um 21 Uhr und am Tag danach, wenn sie niemand eingetragen hat';

  @override
  String get churchEntryCanAsk => 'Frage an, ob du beitreten darfst. Sobald ein Admin zustimmt, bist du dabei.';

  @override
  String get askToJoin => 'Beitritt anfragen';

  @override
  String askToJoinTitle(String church) {
    return 'Beitritt zu $church anfragen';
  }

  @override
  String get joinNoteLabel => 'Nachricht an den Admin (optional)';

  @override
  String get joinNoteHint => 'z. B. Ich bin Ming aus dem Lobpreisteam';

  @override
  String get joinRequestSent => 'Anfrage gesendet';

  @override
  String get joinRequestPending => 'Anfrage gesendet. Du trittst bei, sobald ein Admin zustimmt.';

  @override
  String welcomeAskedToJoin(String church) {
    return 'Beitritt zu $church angefragt. Wartet auf einen Admin.';
  }

  @override
  String get withdrawJoinRequest => 'Anfrage zurückziehen';

  @override
  String get joinRequestWithdrawn => 'Anfrage zurückgezogen';

  @override
  String get joinRequestRejected => 'Diese Anfrage wurde nicht angenommen. Bitte wende dich direkt an die Gemeinde.';

  @override
  String get askAgain => 'Erneut anfragen';

  @override
  String get joinVerifyFirst => 'Bestätige deine E-Mail-Adresse, um den Beitritt anzufragen';

  @override
  String joinRequestsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Personen möchten beitreten',
      one: '1 Person möchte beitreten',
    );
    return '$_temp0';
  }

  @override
  String joinRequestAskedOn(String date) {
    return 'Angefragt am $date';
  }

  @override
  String get allowJoin => 'Annehmen';

  @override
  String get declineJoin => 'Ablehnen';

  @override
  String allowJoinLabel(String name) {
    return '$name annehmen';
  }

  @override
  String declineJoinLabel(String name) {
    return 'Anfrage von $name ablehnen';
  }

  @override
  String joinAllowedToast(String name) {
    return '$name ist beigetreten';
  }

  @override
  String joinDeclinedToast(String name) {
    return 'Anfrage von $name abgelehnt';
  }

  @override
  String get errRequestsClosed =>
      'Diese Gemeinde nimmt keine Beitrittsanfragen an. Bitte einen Admin um einen Einladungslink.';

  @override
  String get errRequestGone => 'Diese Anfrage wurde zurückgezogen oder ist abgelaufen';

  @override
  String get takesJoinRequests => 'Beitrittsanfragen';

  @override
  String get takesJoinRequestsFooter =>
      'Alle mit diesem Link können anfragen und treten bei, sobald ein Admin zustimmt';

  @override
  String get joinRequestLink => 'Link für Beitrittsanfragen';

  @override
  String get joinRequestLinkCopied => 'Link kopiert';

  @override
  String get notifJoinRequest => 'Beitrittsanfragen';

  @override
  String get notifJoinRequestSub => 'Wenn jemand anfragt, der Gemeinde beizutreten';

  @override
  String get notifListEmpty => 'Keine Benachrichtigungen in den letzten 30 Tagen';

  @override
  String get notifRead => 'Gelesen';

  @override
  String get notifMarkAllRead => 'Alle als gelesen markieren';

  @override
  String get notifDeleteAll => 'Alle löschen';

  @override
  String get notifSettings => 'Benachrichtigungseinstellungen';

  @override
  String get notifUnread => 'Ungelesen';

  @override
  String get notifUnreadLabel => 'Benachrichtigungen, teils ungelesen';

  @override
  String get notifJustNow => 'Gerade eben';

  @override
  String notifMinutesAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'vor $count Minuten',
      one: 'vor 1 Minute',
    );
    return '$_temp0';
  }

  @override
  String notifHoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'vor $count Stunden',
      one: 'vor 1 Stunde',
    );
    return '$_temp0';
  }

  @override
  String get planWeeksAction => 'Bearbeiten';

  @override
  String get planWeeksTitle => 'Dienste einteilen';

  @override
  String get planShowPreviousMonth => 'Vorherigen Monat anzeigen';

  @override
  String planWeeksTitleOne(String duty) {
    return '$duty einteilen';
  }

  @override
  String planNotifyAsk(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Personen benachrichtigen?',
      one: '1 Person benachrichtigen?',
    );
    return '$_temp0';
  }

  @override
  String planNotifyOff(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Personen haben Benachrichtigungen nicht eingeschaltet',
      one: '1 Person hat Benachrichtigungen nicht eingeschaltet',
    );
    return '$_temp0';
  }

  @override
  String get planNotifyNow => 'Benachrichtigen';

  @override
  String planNotifyAction(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count informieren',
      one: '1 informieren',
    );
    return '$_temp0';
  }

  @override
  String planUndoTip(String shortcut) {
    return 'Rückgängig ($shortcut)';
  }

  @override
  String planNotified(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Personen benachrichtigt',
      one: '1 Person benachrichtigt',
    );
    return '$_temp0';
  }

  @override
  String planNotifiedLater(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Personen werden um 7 Uhr benachrichtigt',
      one: '1 Person wird um 7 Uhr benachrichtigt',
    );
    return '$_temp0';
  }

  @override
  String planOpenDay(String day) {
    return '$day öffnen';
  }

  @override
  String pickerMonthCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Noch $count Dienste in diesem Monat',
      one: 'Noch 1 Dienst in diesem Monat',
    );
    return '$_temp0';
  }

  @override
  String pickerWeeksRunning(int count) {
    return 'In jeder der letzten $count Wochen im Dienst';
  }

  @override
  String pickerNotFilled(String names) {
    return '$names haben noch nicht eingetragen, an welchen Tagen sie nicht können';
  }

  @override
  String planEmptyCells(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count leer',
      one: '1 leer',
    );
    return '$_temp0';
  }

  @override
  String pickerSameDay(String what) {
    return 'Am selben Tag: $what';
  }

  @override
  String planDutiesThatDay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Dienste an diesem Tag',
      one: '1 Dienst an diesem Tag',
    );
    return '$_temp0';
  }

  @override
  String pickerSameService(String duties) {
    return 'Auch hier: $duties';
  }

  @override
  String gettingStartedAs(String identity) {
    return 'Erste Schritte · $identity';
  }

  @override
  String get gettingStartedArrange => 'Dienstplan erstellen';

  @override
  String get gettingStartedArrangeBody => 'Plane mehrere Wochen und gib dem Team dann einmal Bescheid';

  @override
  String get gettingStartedArrangeByName => 'Trage Namen ein, auch bevor dein Team beigetreten ist';

  @override
  String gettingStartedAddStaff(String group) {
    return 'Mitarbeitende zu $group hinzufügen';
  }

  @override
  String gettingStartedPlan(String service) {
    return 'Dienstplan von $service erstellen';
  }

  @override
  String gettingStartedMeets(String group) {
    return 'Festlegen, wann sich $group trifft';
  }

  @override
  String get gettingStartedAddStaffAny => 'Mitarbeitende zu einem Gottesdienst hinzufügen';

  @override
  String get gettingStartedSmallGroups => 'Kleingruppen anlegen';

  @override
  String get gettingStartedSmallGroupsBody =>
      'Optional · Leitende fügen ihre eigenen Mitglieder hinzu und melden die Anwesenheit';

  @override
  String get gettingStartedLogoBody => 'Optional · erscheint auf der Einladungsseite und der Startseite';

  @override
  String get gettingStartedInviteWaiting => 'Einladung gesendet, warte darauf, dass dein Team beitritt';

  @override
  String get gettingStartedDone => 'Erledigt';

  @override
  String gettingStartedNext(String step) {
    return 'Als Nächstes: $step';
  }

  @override
  String get gettingStartedHide => 'Nicht mehr anzeigen';

  @override
  String get guides => 'Anleitungen';

  @override
  String get howToUse => 'So geht’s';

  @override
  String get discardChangesTitle => 'Änderungen verwerfen?';

  @override
  String get discardChanges => 'Änderungen verwerfen';

  @override
  String get keepEditing => 'Weiter bearbeiten';

  @override
  String get ministryEvents => 'Termine';

  @override
  String get addAnotherLead => 'Weitere Leitung hinzufügen';

  @override
  String get unavailableTitle => 'Tage, an denen ich nicht kann';

  @override
  String get phoneCalendar => 'Meine Dienste in den Kalender';

  @override
  String get phoneCalendarIphone => 'Zum iPhone-Kalender hinzufügen';

  @override
  String get phoneCalendarMac => 'Zum Mac-Kalender hinzufügen';

  @override
  String get phoneCalendarGoogle => 'Google Kalender verwenden';

  @override
  String get phoneCalendarFooter => 'Änderungen am Dienstplan erscheinen auch hier, aber nicht sofort';

  @override
  String get phoneCalendarReset => 'Link zurücksetzen';

  @override
  String get phoneCalendarResetFooter => 'Wer den Link hat, sieht deine Dienste. Gib ihn nicht weiter.';

  @override
  String get phoneCalendarResetTitle => 'Link zurücksetzen?';

  @override
  String get phoneCalendarResetMessage =>
      'Der alte Link funktioniert dann nicht mehr und du musst den Kalender neu hinzufügen';

  @override
  String get phoneCalendarResetAction => 'Zurücksetzen';

  @override
  String get phoneCalendarResetDone => 'Link zurückgesetzt';

  @override
  String get linkCopied => 'Link kopiert';

  @override
  String get phoneCalendarStepSend => 'Schick den Link an deinen Computer';

  @override
  String get phoneCalendarStepOpen => 'Öffne Google Kalender am Computer';

  @override
  String get phoneCalendarStepAdd => 'Klicke links neben „Weitere Kalender“ auf + und dann auf „Per URL“';

  @override
  String get phoneCalendarStepPaste => 'Füge den Link ein und klicke auf „Kalender hinzufügen“';

  @override
  String get phoneCalendarGoogleFooter =>
      'In der Google Kalender App geht das nicht, nur am Computer. Danach siehst du den Kalender auch auf dem Handy. Änderungen am Dienstplan erscheinen ebenfalls, aber nicht sofort.';

  @override
  String get memberUnavailable => 'Tage, an denen die Person nicht kann';

  @override
  String get unavailableHint =>
      'Tippe auf einen Tag, um ihn zu markieren, oder ziehe über mehrere. Nur wer den Dienstplan erstellt, sieht sie.';

  @override
  String get unavailableMarked => 'Tage, an denen ich nicht kann';

  @override
  String get unavailableNote => 'Grund';

  @override
  String get unavailableNoteHint => 'Optional, z. B. verreist';

  @override
  String get unavailableNoteFooter => 'Der Grund ist optional; wer den Dienstplan erstellt, sieht ihn bei der Auswahl';

  @override
  String get unavailableAddNote => 'Grund hinzufügen';

  @override
  String get unavailableAddNoteAndCan => 'Grund oder mögliche Dienste hinzufügen';

  @override
  String get unavailableCanDay => 'An diesem Tag noch möglich';

  @override
  String get unavailableCanDays => 'An diesen Tagen noch möglich';

  @override
  String unavailableCanDo(String duties) {
    return 'Noch möglich: $duties';
  }

  @override
  String unavailableNoteCanDo(String note, String duties) {
    return '$note · Noch möglich: $duties';
  }

  @override
  String get pickerCanDo => 'Kann diesen Dienst übernehmen';

  @override
  String pickerCanDoBecause(String note) {
    return '$note · Kann diesen Dienst übernehmen';
  }

  @override
  String unavailableOverviewCan(String duties) {
    return 'noch möglich: $duties';
  }

  @override
  String unavailableOverviewCanOn(String day, String duties) {
    return '$day noch möglich: $duties';
  }

  @override
  String unavailableOverviewCanWrap(String text) {
    return ' ($text)';
  }

  @override
  String get unavailableServing => 'An diesen Tagen bist du schon eingeteilt';

  @override
  String get unavailableServingFooter => 'Wer den Dienstplan erstellt, sieht, dass du nicht kannst';

  @override
  String unavailableServedTitle(String day, String duties) {
    return 'Du bist am $day eingeteilt\n$duties';
  }

  @override
  String get unavailableServedMessage => 'Wenn du nicht kannst, suche zuerst eine Vertretung oder einen Tausch.';

  @override
  String unavailableDayServing(String day, String duties) {
    return '$day, du bist eingeteilt: $duties';
  }

  @override
  String get pickerUnavailable => 'Kann an diesem Tag nicht';

  @override
  String pickerUnavailableBecause(String note) {
    return 'Kann an diesem Tag nicht: $note';
  }

  @override
  String swapAway(String name, String day) {
    return '$name kann am $day nicht';
  }

  @override
  String swapAwayBecause(String name, String day, String note) {
    return '$name kann am $day nicht: $note';
  }

  @override
  String swapNotDone(String why) {
    return '$why, Tausch nicht möglich';
  }

  @override
  String dutyUpdatedUnavailable(String duty, String names) {
    return '$duty aktualisiert · $names kann an diesem Tag nicht';
  }

  @override
  String get planAskUnavailable => 'Nach Tagen fragen, an denen sie nicht können';

  @override
  String rosterImageTitle(String service, String month) {
    return '$service · $month';
  }

  @override
  String rosterImageChanges(String date, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Änderungen',
      one: '1 Änderung',
    );
    return '$_temp0 seit dem Teilen am $date';
  }

  @override
  String rosterImageUpdated(String date) {
    return 'Aktualisiert seit dem Teilen am $date';
  }

  @override
  String rosterImageMarkChanges(String date) {
    return 'Änderungen seit $date markieren';
  }

  @override
  String get share => 'Teilen';

  @override
  String get planAskWhich => 'Für welche Monate fragen?';

  @override
  String get planAskPick => 'Tippe auf den ersten und den letzten Monat';

  @override
  String get planMonthArranged => 'Eingeteilt';

  @override
  String get planAskStart => 'Beginn';

  @override
  String get planAskEnd => 'Ende';

  @override
  String planAskNotifyMonths(String months) {
    return 'Für $months fragen';
  }

  @override
  String planAskConfirm(int count, String months) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Personen im Team nach den Tagen fragen, an denen sie in $months nicht können?',
      one: '1 Person im Team nach den Tagen fragen, an denen sie in $months nicht kann?',
    );
    return '$_temp0';
  }

  @override
  String planAskMonths(String from, String to) {
    return '$from–$to';
  }

  @override
  String get planAskSend => 'Fragen';

  @override
  String get homeUnavailableAsked => 'Markiere die Tage, an denen du nicht kannst';

  @override
  String unavailableSendMonth(String month) {
    return '$month senden';
  }

  @override
  String unavailableMonthAllFree(String month) {
    return 'Ich kann den ganzen $month';
  }

  @override
  String unavailableMonthSent(String month) {
    return '$month gesendet';
  }

  @override
  String unavailableMonthsLeft(String months) {
    return 'Noch zu senden: $months';
  }

  @override
  String unavailableHomeLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Noch $count Monate zu senden',
      one: 'Noch 1 Monat zu senden',
    );
    return '$_temp0';
  }

  @override
  String get unavailableSent => 'Gesendet';

  @override
  String unavailableAskedMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Diese $count Monate ausfüllen',
      one: 'Diesen Monat ausfüllen',
    );
    return '$_temp0';
  }

  @override
  String get unavailableSendNote => 'Trage ein, was du weißt. Du kannst es nach dem Senden ändern.';

  @override
  String planAskRound(String months, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$months · $count Antworten stehen noch aus',
      one: '$months · 1 Antwort steht noch aus',
    );
    return '$_temp0';
  }

  @override
  String planAskRoundDone(String months) {
    return '$months · Alle haben geantwortet';
  }

  @override
  String planAskRoundTitle(String months) {
    return 'Tage, an denen sie nicht können, $months';
  }

  @override
  String planAskWaiting(int count) {
    return 'Antwort steht aus · $count';
  }

  @override
  String planAskFilledHeader(int count) {
    return 'Geantwortet · $count';
  }

  @override
  String planAskDaysOff(String days) {
    return 'Kann $days nicht';
  }

  @override
  String get unavailableOverviewTitle => 'Tage, an denen Leute nicht können';

  @override
  String unavailableOverviewOff(int count) {
    return 'Können an manchen Tagen nicht · $count';
  }

  @override
  String unavailableOverviewNoAccount(int count) {
    return 'Kein Konto · $count';
  }

  @override
  String get unavailableChanged => 'Jemand hat das gerade geändert. Angezeigt wird der neueste Stand.';

  @override
  String get unavailableHintFor => 'Tippe auf einen Tag, um ihn zu markieren, oder ziehe über mehrere.';

  @override
  String unavailableOverviewFree(int count) {
    return 'Jeden Tag frei · $count';
  }

  @override
  String planAskDaysOffBecause(String days, String note) {
    return 'Kann $days nicht dienen: $note';
  }

  @override
  String planAskPartly(String month) {
    return 'Gesendet bis $month';
  }

  @override
  String planAskPartlyDaysOff(String month, String days) {
    return 'Gesendet bis $month · Kann $days nicht';
  }

  @override
  String planAskDayWeekday(String date, String weekday) {
    return '$weekday, $date';
  }

  @override
  String get planAskAllFree => 'Jeden Tag frei';

  @override
  String planAskRemind(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Diese $count erinnern',
      one: '1 Person erinnern',
    );
    return '$_temp0';
  }

  @override
  String get notifSwap => 'Vertretungen und Tausch';

  @override
  String get notifSwapSub => 'Vertretung, Tausch und Tage, an denen du nicht kannst';

  @override
  String get notifEvent => 'Termine';

  @override
  String get notifEventSub => 'Wenn ein Termin hinzugefügt oder abgesagt wird';

  @override
  String get notifNightHold => 'Benachrichtigungen nach 22 Uhr werden am nächsten Tag um 7 Uhr gesendet';

  @override
  String get swapMenu => 'Vertretung oder Tausch finden';

  @override
  String get myDutyHere => 'Du bist eingeteilt';

  @override
  String get swapAskCover => 'Ich kann nicht';

  @override
  String get swapAskCoverSub =>
      'Geht an die Mitarbeitenden auf der Liste, die an dem Tag frei sind; wer zuerst „Ich übernehme“ sagt, bekommt den Dienst';

  @override
  String get swapAskSwap => 'Mit einer anderen Woche tauschen';

  @override
  String get swapAskSwapSub =>
      'Wähle einen Tag und die Person, die dort eingeteilt ist; getauscht wird, sobald sie zustimmt';

  @override
  String get swapAskAnyone => 'Alle Freien fragen';

  @override
  String get swapAskOne => 'Eine Person fragen';

  @override
  String get swapAskOneSub => 'Wähle eine Person zum Fragen; der Dienst gehört ihr, sobald sie „Ich übernehme“ sagt';

  @override
  String swapSoon(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Nur noch $days Tage; sag bitte auch der Leitung direkt Bescheid',
      one: 'Nur noch 1 Tag; sag bitte auch der Leitung direkt Bescheid',
    );
    return '$_temp0';
  }

  @override
  String get swapSoonToday => 'Dein Dienst ist heute; sag bitte auch der Leitung direkt Bescheid';

  @override
  String swapPickCoverListed(String duty) {
    return 'Team $duty';
  }

  @override
  String get swapNoOne => 'Niemand sonst zum Fragen';

  @override
  String swapAskedOne(String name) {
    return '$name gefragt; der Dienst gehört der Person, sobald sie „Ich übernehme“ sagt';
  }

  @override
  String swapPendingOne(String name) {
    return '$name um Vertretung gebeten; noch keine Antwort';
  }

  @override
  String swapAskedCover(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Personen aus dem Team gefragt; du hörst von uns, sobald jemand übernimmt',
      one: '1 Person aus dem Team gefragt; du hörst von uns, sobald jemand übernimmt',
    );
    return '$_temp0';
  }

  @override
  String swapAskedSwap(String name) {
    return '$name gefragt; getauscht wird, sobald die Person zustimmt';
  }

  @override
  String swapPickTitle(String duty) {
    return '$duty mit wem tauschen?';
  }

  @override
  String get swapNoDays => 'Später kann niemand mit dir tauschen';

  @override
  String get swapPendingCover => 'Um Vertretung gebeten; noch niemand hat übernommen';

  @override
  String swapPendingSwap(String name) {
    return '$name um Tausch gebeten; noch keine Antwort';
  }

  @override
  String get swapWithdraw => 'Zurückziehen';

  @override
  String get swapWithdrawn => 'Zurückgezogen';

  @override
  String get swapRequestTitle => 'Vertretung oder Tausch';

  @override
  String get swapWaitingForYou => 'Wartet auf dich';

  @override
  String swapCoverAsks(String name) {
    return '$name bittet dich um eine Vertretung';
  }

  @override
  String get homeOpenCovers => 'Noch nicht übernommen';

  @override
  String homeCoverLooking(String name) {
    return '$name sucht eine Vertretung';
  }

  @override
  String swapSwapAsks(String name) {
    return '$name bittet dich um einen Tausch';
  }

  @override
  String get swapYouGet => 'Du übernimmst';

  @override
  String swapTheyGet(String name) {
    return '$name übernimmt';
  }

  @override
  String get swapTake => 'Ich übernehme';

  @override
  String get swapAccept => 'Annehmen';

  @override
  String get swapDecline => 'Kann nicht';

  @override
  String get swapTook => 'Du übernimmst es';

  @override
  String get swapTraded => 'Getauscht';

  @override
  String get swapDeclined => 'Du hast geantwortet, dass du nicht kannst';

  @override
  String swapStatusTaken(String name) {
    return '$name hat übernommen';
  }

  @override
  String get swapStatusMine => 'Du hast übernommen';

  @override
  String swapStatusWithdrawn(String name) {
    return '$name hat diese Anfrage zurückgezogen';
  }

  @override
  String get swapStatusVoided =>
      'Diese Anfrage gilt nicht mehr: Der Dienstplan hat sich geändert oder der Tag ist vorbei';

  @override
  String get swapStatusDeclined => 'Du hast gesagt, dass du nicht kannst';

  @override
  String get errSwapClosed => 'Diese Anfrage ist geschlossen';

  @override
  String get swapOutCover => 'Vertretung gesucht';

  @override
  String get swapOutTold => 'Kann nicht';

  @override
  String get swapToldCover => 'Leitung und Team wissen Bescheid, dass du nicht kannst';

  @override
  String get swapOutSwap => 'Tausch gesucht';

  @override
  String get family => 'Familie';

  @override
  String familyCount(int count) {
    return '$count';
  }

  @override
  String get familyAdd => 'Familienmitglied hinzufügen';

  @override
  String familyMe(String name) {
    return '$name (du)';
  }

  @override
  String get familyWaiting => 'Wartet auf die Zusage';

  @override
  String get familyFooter =>
      'Die Dienste deiner Familie erscheinen auf deiner Startseite. Wenn Familienmitglieder ohne Konto eingeteilt werden, wirst auch du benachrichtigt.';

  @override
  String familyMoveOutLabel(String name) {
    return '$name aus der Familie entfernen';
  }

  @override
  String get familyWithdraw => 'Zurückziehen';

  @override
  String familyWithdrawLabel(String name) {
    return 'Einladung an $name zurückziehen';
  }

  @override
  String familyMovedOut(String name) {
    return '$name aus der Familie entfernt';
  }

  @override
  String familyMoveOutAsk(String name) {
    return '$name aus der Familie entfernen?';
  }

  @override
  String familyTakeOutLabel(String name, String family) {
    return '$name aus der Familie von $family entfernen';
  }

  @override
  String familyTakeOutAsk(String name, String family) {
    return '$name aus der Familie von $family entfernen?';
  }

  @override
  String familyAsksYou(String name) {
    return '$name möchte dich als Familienmitglied hinzufügen';
  }

  @override
  String get familyDecline => 'Ablehnen';

  @override
  String familyDeclineLabel(String name) {
    return 'Familieneinladung von $name ablehnen';
  }

  @override
  String familyAcceptLabel(String name) {
    return 'Familieneinladung von $name annehmen';
  }

  @override
  String get myFamilyServicesTitle => 'Anstehend für dich und deine Familie';

  @override
  String serviceDutyCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Dienste',
      one: '1 Dienst',
    );
    return '$_temp0';
  }

  @override
  String serviceItemCount(int count) {
    return '$count';
  }

  @override
  String get servicePartNone => 'Keine';

  @override
  String get noService => 'Kein Gottesdienst';

  @override
  String get noServiceDay => 'An diesem Tag kein Gottesdienst';

  @override
  String noServiceAsk(String day) {
    return 'Am $day kein Gottesdienst?';
  }

  @override
  String noServiceTold(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Die $count eingeteilten Personen werden benachrichtigt',
      one: 'Die eingeteilte Person wird benachrichtigt',
    );
    return '$_temp0';
  }

  @override
  String noServiceDone(String day) {
    return 'Am $day kein Gottesdienst';
  }

  @override
  String get restoreService => 'Gottesdienst wiederherstellen';

  @override
  String get noServiceReason => 'Grund';

  @override
  String get noServiceReasonTitle => 'Warum es keinen Gottesdienst gibt';

  @override
  String get noServiceReasonHint => 'Ferienpause, gemeinsamer Gottesdienst …';

  @override
  String noServiceBecause(String reason) {
    return 'Kein Gottesdienst · $reason';
  }

  @override
  String get moveDay => 'Auf anderen Tag verlegen';

  @override
  String moveDayAsk(String day) {
    return 'Auf $day verlegen?';
  }

  @override
  String moveTo(String day) {
    return 'Auf $day verlegen';
  }

  @override
  String movedTo(String day) {
    return 'Verlegt auf $day';
  }

  @override
  String movedFrom(String day) {
    return 'Verlegt vom $day';
  }

  @override
  String get moveBack => 'Zurückverlegen';

  @override
  String movedBack(String day) {
    return 'Zurück auf $day verlegt';
  }

  @override
  String get dutyOrderChanged => 'Reihenfolge für diesen Tag geändert';

  @override
  String get dutyOrderReset => 'Reihenfolge für diesen Tag zurückgesetzt';

  @override
  String get dutyOrderResetAction => 'Auf die Reihenfolge des Gottesdienstes zurücksetzen';

  @override
  String moveDayTaken(String day) {
    return 'Am $day gibt es schon einen Gottesdienst';
  }

  @override
  String moveDayPaused(String day) {
    return 'Am $day ist die Anwesenheit pausiert';
  }

  @override
  String get moveWhich => 'Welches Treffen?';

  @override
  String movedDays(String from, String to) {
    return '$from → $to';
  }

  @override
  String get holdToReorder => 'Gedrückt halten und ziehen zum Umsortieren';

  @override
  String dutyLeadName(String service, String duty) {
    return '$service $duty';
  }

  @override
  String canDutyLead(String service, String duty) {
    return 'Teilt $duty in $service ein und ändert, wer auf der Liste steht';
  }

  @override
  String dutyLeadsCan(int count, String leads, String service, String duty) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$leads können jeweils $duty in $service einteilen und ändern, wer auf der Liste steht',
      one: '$leads kann $duty in $service einteilen und ändern, wer auf der Liste steht',
    );
    return '$_temp0';
  }

  @override
  String dutyOnceLeads(String service, String duty) {
    return 'Sobald jemand zugewiesen ist, kann die Leitung $duty in $service einteilen und ändern, wer auf der Liste steht';
  }

  @override
  String dutyLeadsLine(String leads) {
    return 'Geleitet von $leads';
  }

  @override
  String ministryLeadsCanEvents(int count, String leads) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$leads können jeweils diese Termine hinzufügen und ändern und ihre Dienstpläne erstellen',
      one: '$leads kann diese Termine hinzufügen und ändern und ihre Dienstpläne erstellen',
    );
    return '$_temp0';
  }

  @override
  String get ministryOnceLeadsEvents =>
      'Sobald jemand zugewiesen ist, kann die Leitung diese Termine hinzufügen und ändern und ihre Dienstpläne erstellen';

  @override
  String get addAnotherSmallGroupLead => 'Weitere Leitung hinzufügen';

  @override
  String get offering => 'Kollekten';

  @override
  String get offeringSub => 'Erfasst die Gesamtsumme je Treffen, nicht je Person';

  @override
  String get offeringSettings => 'Kollekten-Einstellungen';

  @override
  String get offeringTypes => 'Kollektenarten';

  @override
  String get offeringAddType => 'Art hinzufügen';

  @override
  String get offeringTypeName => 'Name der Art';

  @override
  String get offeringCurrency => 'Währung';

  @override
  String get offeringWho => 'Wer darf sehen';

  @override
  String get offeringWhoSub => 'Admins und Pastoren sehen Beträge; Verwaltung und Finanzen legst du extra fest';

  @override
  String get offeringOfficeSees => 'Verwaltung sieht Beträge';

  @override
  String get offeringFinance => 'Finanzen';

  @override
  String get offeringNobody => 'Niemand';

  @override
  String get offeringFilled => 'Eingetragen';

  @override
  String get offeringUnfilled => 'Offen';

  @override
  String get offeringNone => 'Keine Kollekte';

  @override
  String get offeringThisNone => 'Diesmal keine Kollekte';

  @override
  String get offeringConfirmedBy => 'Bestätigt von';

  @override
  String get offeringTotal => 'Summe';

  @override
  String get offeringNoTypes => 'Lege zuerst Kollektenarten fest';

  @override
  String offeringCurrencyName(String code) {
    String _temp0 = intl.Intl.selectLogic(
      code,
      {
        'TWD': 'Neuer Taiwan-Dollar',
        'CNY': 'Chinesischer Yuan',
        'USD': 'US-Dollar',
        'JPY': 'Japanischer Yen',
        'KRW': 'Südkoreanischer Won',
        'EUR': 'Euro (€)',
        'BRL': 'Brasilianischer Real',
        'HKD': 'Hongkong-Dollar',
        'MYR': 'Malaysischer Ringgit',
        'other': '$code',
      },
    );
    return '$_temp0';
  }

  @override
  String get notifOffering => 'Kollekten-Erinnerungen';

  @override
  String get notifOfferingSub => 'Am Tag des Treffens um 21 Uhr und am Tag danach, wenn sie niemand eingetragen hat';

  @override
  String get offeringStats => 'Statistik';

  @override
  String get offeringRow => 'Kollekten';

  @override
  String offeringOf(String name) {
    return 'Kollekten von $name';
  }

  @override
  String get statsAverage => 'Durchschnitt pro Treffen';

  @override
  String get statsNoData => 'Keine Daten';

  @override
  String offeringRemindLate(String names, int days) {
    return 'Keine Erinnerung für $names: Wer meldet, kann nur die letzten $days Tage eintragen';
  }

  @override
  String get offeringFill => 'Kollekte eintragen';

  @override
  String get offeringExport => 'Exportieren';

  @override
  String offeringStatsWeeks(int count) {
    return 'Letzte $count Wochen';
  }

  @override
  String get offeringCsvFile => 'Kollekten.csv';

  @override
  String get offeringCsvDate => 'Datum';

  @override
  String get offeringCsvGroup => 'Treffen';

  @override
  String get offeringCsvType => 'Art';

  @override
  String get offeringCsvAmount => 'Betrag';

  @override
  String get offeringCsvBy => 'Eingetragen von';

  @override
  String get offeringStatsMonths => 'Nach Monat';

  @override
  String get offeringStatsYears => 'Nach Jahr';

  @override
  String get offeringDeletedService => 'Gelöschter Gottesdienst';

  @override
  String offeringTypesFull(int count) {
    return 'Höchstens $count Opferarten';
  }

  @override
  String get calNationalHolidays => 'Feiertage';

  @override
  String get calNationalHoliday => 'Feiertag';

  @override
  String get calFeasts => 'Feste Israels';

  @override
  String get holidayObserved => 'Ersatztag';

  @override
  String feastSunsets(String from, String to) {
    return '$from abends – $to abends';
  }

  @override
  String get feastPassover => 'Passa';

  @override
  String get feastUnleavenedBread => 'Fest der ungesäuerten Brote';

  @override
  String get feastFirstFruits => 'Erstlingsfest';

  @override
  String get feastPentecost => 'Pfingsten';

  @override
  String get feastTrumpets => 'Posaunenfest';

  @override
  String get feastAtonement => 'Versöhnungstag';

  @override
  String get feastTabernacles => 'Laubhüttenfest';

  @override
  String get countryOrRegion => 'Land oder Region';

  @override
  String get countryTW => 'Taiwan';

  @override
  String get countryHK => 'Hongkong';

  @override
  String get countryMO => 'Macau';

  @override
  String get countryCN => 'China (Festland)';

  @override
  String get countrySG => 'Singapur';

  @override
  String get countryMY => 'Malaysia';

  @override
  String get countryUS => 'Vereinigte Staaten';

  @override
  String get countryCA => 'Kanada';

  @override
  String get countryJP => 'Japan';

  @override
  String get countryKR => 'Südkorea';

  @override
  String get countryDE => 'Deutschland';

  @override
  String get countryGB => 'Vereinigtes Königreich';

  @override
  String get countryAU => 'Australien';

  @override
  String get countryOther => 'Andere';

  @override
  String get holidaySources =>
      'Feiertage: Personalverwaltung Taiwans (CC BY 4.0), holidays (MIT). Feste Israels: Hebcal (CC BY 4.0).';

  @override
  String dutyRemoveTitle(String name) {
    return '„$name“ löschen';
  }

  @override
  String get dutyRemoveAhead => 'Auch aus künftigen Dienstplänen entfernen';

  @override
  String get dutyRemoveAheadFooter => 'Heute und früher bleibt alles. Eingeteilte werden benachrichtigt';

  @override
  String dutyRemoveKeptFooter(String name) {
    return 'Bereits erstellte Dienstpläne behalten „$name“';
  }

  @override
  String dutyRemoveFromCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tage ab morgen',
      one: '1 Tag ab morgen',
    );
    return '$_temp0';
  }

  @override
  String dutyRemovedFromDays(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name gelöscht und aus $count Tagen entfernt',
      one: '$name gelöscht und aus 1 Tag entfernt',
    );
    return '$_temp0';
  }

  @override
  String get dutyRemoveUndoChanged => 'Der Dienstplan wurde inzwischen geändert, nichts wurde rückgängig gemacht';

  @override
  String get planRemoveDuty => 'Dienst entfernen';

  @override
  String get planRemoveDutyGone => 'Nicht in den Einstellungen, noch in Dienstplänen';

  @override
  String planRemoveDutySet(String service) {
    return 'Dienste: $service';
  }

  @override
  String planRemoveDutyDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tage',
      one: '1 Tag',
    );
    return '$_temp0';
  }

  @override
  String planRemoveDutyTitle(String name) {
    return '„$name“ entfernen';
  }

  @override
  String get selectAll => 'Alle auswählen';

  @override
  String get selectNone => 'Alle abwählen';

  @override
  String get planRemoveDutyHeader => 'Dienstpläne ab morgen';

  @override
  String get planRemoveDutyFooter => 'Heutige und frühere Dienstpläne bleiben unverändert';

  @override
  String planRemoveDutyFrom(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Aus $count Tagen entfernen',
      one: 'Aus 1 Tag entfernen',
    );
    return '$_temp0';
  }

  @override
  String planRemovedFromDays(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name aus $count Tagen entfernt',
      one: '$name aus 1 Tag entfernt',
    );
    return '$_temp0';
  }

  @override
  String get planRemoveDutyNone => 'Noch keine Dienstpläne ab morgen';

  @override
  String importDutyRenamed(int count, String from, String to) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '„$from“ an $count Tagen in „$to“ geändert',
      one: '„$from“ an 1 Tag in „$to“ geändert',
    );
    return '$_temp0';
  }

  @override
  String sharedImages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Bilder',
      one: '1 Bild',
    );
    return '$_temp0';
  }

  @override
  String sharedImagesExtra(int max) {
    return 'Höchstens $max auf einmal. Die übrigen wurden nicht gesendet.';
  }

  @override
  String sharedImagesUnreadable(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Bilder lassen sich nicht öffnen und wurden nicht gesendet',
      one: '1 Bild lässt sich nicht öffnen und wurde nicht gesendet',
    );
    return '$_temp0';
  }

  @override
  String get sharedFileExtra =>
      'Es lässt sich nur eine Datei auf einmal importieren. Die übrigen wurden nicht gesendet.';

  @override
  String get sharedImportFor => 'Für welchen Gottesdienst ist der Dienstplan?';

  @override
  String get sharedImportRead => 'Auslesen';

  @override
  String get sharedImportSignIn => 'Melde dich an, um deine Bilder zu importieren';

  @override
  String get sharedImportSignInFile => 'Melde dich an, um deine Datei zu importieren';

  @override
  String get sharedImportCannot =>
      'Nur wer Dienste einteilt, kann einen Dienstplan importieren. Frag den Admin deiner Gemeinde.';

  @override
  String get sharedImportNoChurch =>
      'Tritt zuerst einer Gemeinde bei, um einen Dienstplan zu importieren. Teile die Bilder danach noch einmal.';

  @override
  String get sharedImportNoChurchFile =>
      'Tritt zuerst einer Gemeinde bei, um einen Dienstplan zu importieren. Teile die Datei danach noch einmal.';

  @override
  String get sharedImportJoin => 'Gemeinde beitreten';

  @override
  String get importDutiesNoMatch => 'Noch nicht zugeordnete Dienste';

  @override
  String importWhichDuty(String name) {
    return 'Welcher Dienst ist „$name“?';
  }

  @override
  String get importOtherDuties => 'Andere Dienste';

  @override
  String importOnlyTheseDays(String name) {
    return '„$name“ nur an diesen Tagen hinzufügen';
  }

  @override
  String get importOnlyTheseNote => 'Nur an diesen Tagen';

  @override
  String importDutyAdded(String role, String service) {
    return '„$role“ zu den Diensten von $service hinzugefügt';
  }

  @override
  String get importReplaces => 'Ersetzt bisher Eingeteilte';

  @override
  String importMatchedCount(int count) {
    return '$count';
  }

  @override
  String get importAddedStaff => 'Neu im Team';

  @override
  String get importOnceDetail => 'Nur der Name, niemand wird zum Team hinzugefügt';

  @override
  String importConfirmFirst(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Punkte zu bestätigen',
      one: '1 Punkt zu bestätigen',
    );
    return '$_temp0';
  }

  @override
  String get importPhoto => 'Foto';

  @override
  String get originalFile => 'Original';

  @override
  String get originalFileNoApp => 'Keine App gefunden, die diese Datei öffnen kann';

  @override
  String get importUnfinished => 'Import noch nicht abgeschlossen';

  @override
  String get importContinue => 'Fortsetzen';

  @override
  String get importContinueLast => 'Letzten Import fortsetzen';

  @override
  String importDateRange(String first, String last) {
    return '$first – $last';
  }

  @override
  String importApplyDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days Tage importieren',
      one: '1 Tag importieren',
    );
    return '$_temp0';
  }

  @override
  String importSkipDuty(String name) {
    return '„$name“ nicht importieren';
  }

  @override
  String importDutySkipped(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '„$name“ wird an $count Tagen nicht importiert',
      one: '„$name“ wird an 1 Tag nicht importiert',
    );
    return '$_temp0';
  }

  @override
  String get importDutiesSkipped => 'Nicht importierte Dienste';

  @override
  String importEventsRead(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Termine erkannt',
      one: '1 Termin erkannt',
    );
    return '$_temp0';
  }

  @override
  String importPickName(String name) {
    return '$name wählen';
  }

  @override
  String importPickFor(String from, String to) {
    return '$to für „$from“ wählen';
  }

  @override
  String importNameChanged(String from, String to) {
    return '„$from“ in „$to“ geändert';
  }

  @override
  String get rosterCopyText => 'Als Text kopieren';

  @override
  String copyTextTitle(String name) {
    return 'Dienstplan $name';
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
  String get copyTextNext => 'Nächstes Mal';

  @override
  String get copyTextPickDates => 'Angepasst';

  @override
  String get copyTextButton => 'Kopieren';

  @override
  String get copyTextDone => 'Dienstplan kopiert';

  @override
  String get copyTextNoneThisMonth => 'Kein Dienstplan in diesem Monat';

  @override
  String get copyTextNone => 'Kein kommender Dienstplan';

  @override
  String get copyTextNothingPicked => 'Noch kein Tag gewählt';

  @override
  String get shareRosterTitle => 'Dienstplan teilen';

  @override
  String get shareRosterImage => 'Bild';

  @override
  String get shareRosterText => 'Text';

  @override
  String get shareRosterTable => 'Tabelle';

  @override
  String get shareRosterRange => 'Zeitraum';

  @override
  String shareRosterUntil(String month) {
    return 'Bis $month';
  }

  @override
  String get shareRosterPasteHint => 'Lässt sich in Excel oder Google Tabellen einfügen';

  @override
  String get shareRosterSaveCsv => 'Als CSV speichern';

  @override
  String get rosterTableDate => 'Datum';

  @override
  String get rosterTableWeekday => 'Wochentag';

  @override
  String get rosterTableTopic => 'Thema und Anlässe';

  @override
  String shareRosterFileRange(String from, String to) {
    return '$from bis $to';
  }

  @override
  String shareRosterNext(String date) {
    return 'Nächstes Mal · $date';
  }

  @override
  String get shareRosterNext7Days => 'Nächste 7 Tage';

  @override
  String shareRosterMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Monate',
      one: '1 Monat',
    );
    return '$_temp0';
  }

  @override
  String shareRosterPrevMonths(int count) {
    return 'Vorherige $count Monate';
  }

  @override
  String shareRosterNextMonths(int count) {
    return 'Nächste $count Monate';
  }

  @override
  String get shareRosterNone => 'Kein Dienstplan in diesem Zeitraum';

  @override
  String get shareRosterTooMany => 'Zu viele Termine. Wähle einen kürzeren Zeitraum.';

  @override
  String shareRosterShareCount(int count) {
    return '$count Bilder teilen';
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
  String get shareRosterFullScreen => 'Im Vollbild anzeigen';

  @override
  String get heardFromQuestion => 'Wie hast du von Martha, sit erfahren?';

  @override
  String get heardFromFriend => 'Freunde oder eine andere Gemeinde';

  @override
  String get heardFromChatGroup => 'LINE- oder WhatsApp-Gruppe';

  @override
  String get heardFromSearch => 'Google-Suche';

  @override
  String heardFromStoreSearch(String store) {
    String _temp0 = intl.Intl.selectLogic(
      store,
      {
        'appStore': 'Suche im App Store',
        'googlePlay': 'Suche bei Google Play',
        'other': 'Suche im App Store oder Google Play',
      },
    );
    return '$_temp0';
  }

  @override
  String get heardFromOther => 'Sonstiges';

  @override
  String get heardFromSkip => 'Überspringen';

  @override
  String get adminHeardFrom => 'Erfahren über';

  @override
  String homeWidgetInDays(String days) {
    return 'In $days Tagen';
  }

  @override
  String homeWidgetMoreDuties(String names, String count, String others) {
    String _temp0 = intl.Intl.selectLogic(
      count,
      {
        'other': '',
      },
    );
    return '$names + $others weitere$_temp0';
  }

  @override
  String homeWidgetOtherDuties(String count) {
    return '+$count weitere';
  }

  @override
  String get homeWidgetSignedOut => 'Melde dich an, um deine Dienste zu sehen';

  @override
  String get homeWidgetNoChurch => 'Öffne die App, um einer Gemeinde beizutreten';

  @override
  String get homeWidgetStale => 'Öffne die App, um deine Dienste zu aktualisieren';
}
