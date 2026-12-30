// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Italian (`it`).
class L10nIt extends L10n {
  L10nIt([String locale = 'it']) : super(locale);

  @override
  String get appName => 'Martha, sit';

  @override
  String get tabHome => 'Home';

  @override
  String get tabRosters => 'Turni';

  @override
  String get tabCalendar => 'Calendario';

  @override
  String get tabSettings => 'Impostazioni';

  @override
  String get undo => 'Annulla';

  @override
  String get cancel => 'Annulla';

  @override
  String get save => 'Salva';

  @override
  String get done => 'Fine';

  @override
  String get refresh => 'Aggiorna';

  @override
  String get retry => 'Riprova';

  @override
  String get search => 'Cerca';

  @override
  String get clear => 'Cancella';

  @override
  String get selected => 'Selezionato';

  @override
  String get close => 'Chiudi';

  @override
  String get add => 'Aggiungi';

  @override
  String get delete => 'Elimina';

  @override
  String get edit => 'Modifica';

  @override
  String get deleted => 'Eliminato';

  @override
  String deletedName(String name) {
    return 'Eliminato: $name';
  }

  @override
  String get loadFailed => 'Impossibile caricare. Controlla la connessione e riprova.';

  @override
  String get saveFailed => 'Impossibile salvare. Controlla la connessione e riprova.';

  @override
  String get noPermission => 'Non hai il permesso per farlo';

  @override
  String get comingSoon => 'Ci stiamo lavorando';

  @override
  String get signInWithGoogle => 'Accedi con Google';

  @override
  String get signInWithApple => 'Accedi con Apple';

  @override
  String get signInWithEmail => 'Accedi con l’email';

  @override
  String get copyPageUrl => 'Copia link';

  @override
  String get pageUrlCopied => 'Link copiato. Incollalo in Safari o Chrome per aprirlo.';

  @override
  String get openInSafariTitle => 'Per usare la versione web, aprila in Safari';

  @override
  String get openInChromeTitle => 'Per usare la versione web, aprila in Chrome';

  @override
  String get openOutsideMenu => 'Tocca “⋯” in alto a destra';

  @override
  String get openOutsideChoose => 'Scegli “Apri nel browser esterno”';

  @override
  String get openOutsideNotFound => 'Non lo trovi?';

  @override
  String get openInChrome => 'Apri in Chrome';

  @override
  String get signInWithEmailHere => 'Accedi qui con l’email';

  @override
  String get getAppOnPhone => 'Sul telefono, usa l’app';

  @override
  String get orSignInOnWeb => 'Oppure accedi dal web';

  @override
  String get loginTagline =>
      'Ma il Signore, rispondendo, le disse:\n“Marta, Marta, tu ti affanni e t’inquieti di molte cose,\nma di una cosa sola fa bisogno.\nE Maria ha scelto la buona parte\nche non le sarà tolta.”';

  @override
  String get loginTaglineSource => 'Luca 10:41–42 (Riveduta 1927)';

  @override
  String loginInvitedTo(String church) {
    return 'Ti hanno invitato a unirti a $church';
  }

  @override
  String getAppInvited(String church) {
    return 'Ti hanno invitato a unirti a $church';
  }

  @override
  String getAppFrom(String store) {
    return 'Scaricala da $store';
  }

  @override
  String get getAppThenInvite => 'Dopo l’installazione, tocca di nuovo il link d’invito';

  @override
  String get getAppThenChurch => 'Dopo l’installazione, tocca di nuovo l’indirizzo della chiesa';

  @override
  String get useWebVersion => 'Usa la versione web';

  @override
  String get email => 'Email';

  @override
  String get password => 'Password';

  @override
  String get yourName => 'Il tuo nome';

  @override
  String get yourFullName => 'Nome e cognome';

  @override
  String get yourNameFooter => 'Appare nei turni. Meglio il nome e cognome.';

  @override
  String get signIn => 'Accedi';

  @override
  String get register => 'Registrati';

  @override
  String get createAccount => 'Crea account';

  @override
  String get haveAccount => 'Hai già un account? Accedi';

  @override
  String get forgotPassword => 'Password dimenticata';

  @override
  String resetSent(String email) {
    return 'Email per reimpostare la password inviata a $email';
  }

  @override
  String get errInvalidCredential => 'Email o password errata';

  @override
  String get errEmailInUse => 'Questa email è già registrata. Accedi, oppure accedi con Google.';

  @override
  String get errWeakPassword => 'La password deve avere almeno 6 caratteri';

  @override
  String get errInvalidEmail => 'Inserisci un’email valida';

  @override
  String get errNeedsLink =>
      'Questa email ha già un account. Accedi come hai fatto prima e gli account verranno collegati in automatico.';

  @override
  String get errTooMany => 'Troppi tentativi. Riprova più tardi.';

  @override
  String get errLastAdmin => 'Una chiesa ha bisogno di almeno un admin';

  @override
  String get errNetwork => 'Impossibile connettersi. Controlla la connessione e riprova.';

  @override
  String get errUnknown => 'Qualcosa è andato storto. Riprova.';

  @override
  String get nameRequired => 'Inserisci il tuo nome';

  @override
  String get emailRequired => 'Inserisci la tua email';

  @override
  String get verifyEmailTitle => 'Tocca il link nell’email';

  @override
  String verifyEmailBody(String email) {
    return 'Abbiamo inviato un’email di verifica a $email. Tocca il link al suo interno e questa pagina proseguirà da sola.';
  }

  @override
  String get verifyEmailNoMail => 'Non è arrivata? Controlla nella posta indesiderata, oppure invia di nuovo.';

  @override
  String get verifyResend => 'Invia di nuovo l’email';

  @override
  String get verifyResent => 'Inviata di nuovo';

  @override
  String get welcomeTitle => 'Unisciti alla tua chiesa';

  @override
  String get welcomeBody => 'Chiedi un link d’invito all’admin della tua chiesa';

  @override
  String signedInWith(String method) {
    return 'Accesso effettuato con $method';
  }

  @override
  String get switchAccount => 'Usa un altro account';

  @override
  String get createChurch => 'Crea una nuova chiesa';

  @override
  String get signOut => 'Esci';

  @override
  String get churchName => 'Nome della chiesa';

  @override
  String get createChurchVerifyFirst => 'Verifica la tua email per creare una chiesa';

  @override
  String get create => 'Crea';

  @override
  String get errDuplicateName => 'Qui c’è già qualcuno con questo nome';

  @override
  String joinTitle(String church) {
    return 'Unisciti a $church';
  }

  @override
  String get join => 'Unisciti';

  @override
  String get pasteInviteLink => 'Incolla il link d’invito';

  @override
  String get inviteLinkLabel => 'Link d’invito';

  @override
  String get pasteContinue => 'Continua';

  @override
  String get inviteLinkInName => 'Questo è un link d’invito. Vuoi unirti a questa chiesa?';

  @override
  String get inviteLinkNo => 'Cancella';

  @override
  String get notInviteLink => 'Questo non è un link d’invito';

  @override
  String get errNameIsUrl => 'Il nome della chiesa non può essere un indirizzo web';

  @override
  String joined(String church) {
    return 'Ora fai parte di $church';
  }

  @override
  String alreadyMember(String church) {
    return 'Fai già parte del team di $church';
  }

  @override
  String get errInviteInvalid => 'Invito non trovato. Chiedi un nuovo invito a un admin.';

  @override
  String get errInviteExpired => 'Questo invito è scaduto. Chiedi un nuovo invito a un admin.';

  @override
  String get errChurchClosed => 'Questa chiesa non è più attiva';

  @override
  String churchSuspendedTitle(String church) {
    return '$church è sospesa';
  }

  @override
  String get churchSuspendedBody => 'Per qualsiasi domanda, contatta l’admin della tua chiesa';

  @override
  String churchDeletedTitle(String church) {
    return '$church è stata eliminata';
  }

  @override
  String churchDeletedBody(String date) {
    return 'Un admin può ripristinarla entro il $date';
  }

  @override
  String get churchDeletedExpired => 'Sono passati più di 30 giorni, quindi non si può ripristinare';

  @override
  String get closedJoinOther => 'Per unirti a un’altra chiesa, apri il link d’invito che ti ha dato il suo admin';

  @override
  String get churchUnavailable => 'Impossibile aprire questa chiesa';

  @override
  String get churchOfflineTitle => 'Offline';

  @override
  String get churchOfflineBody => 'Questa chiesa si apre quando sei online';

  @override
  String get restoreChurch => 'Ripristina la chiesa';

  @override
  String get churchRestored => 'Chiesa ripristinata';

  @override
  String get switchChurch => 'Cambia chiesa';

  @override
  String get myServicesTitle => 'I miei prossimi turni';

  @override
  String get noUpcomingServices => 'Non hai turni in programma';

  @override
  String get viewRosters => 'Vedi i turni';

  @override
  String get gettingStarted => 'Per iniziare';

  @override
  String get inviteMembers => 'Invita i membri del team';

  @override
  String get gettingStartedInviteBody => 'Crea un link d’invito e mandalo al tuo team';

  @override
  String get gettingStartedServices => 'Imposta i culti';

  @override
  String get gettingStartedServicesBody => 'In quali giorni e per quali ruoli fare i turni';

  @override
  String get nobodyYet => 'Da definire';

  @override
  String get noServicesConfigured => 'Nessun culto impostato';

  @override
  String get setUpServices => 'Imposta i culti';

  @override
  String get noRostersAhead => 'Nessun culto in programma';

  @override
  String get rostersNobodyArranged => 'Nessuno è ancora in turno';

  @override
  String get rostersStartArranging => 'Inizia a pianificare';

  @override
  String get rostersImportPhoto => 'Importa i turni';

  @override
  String get today => 'Oggi';

  @override
  String get tomorrow => 'Domani';

  @override
  String get offlineShowingCached => 'Offline. Mostro gli ultimi dati caricati.';

  @override
  String dutyCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ruoli',
      one: '1 ruolo',
    );
    return '$_temp0';
  }

  @override
  String get addDuty => 'Aggiungi un ruolo';

  @override
  String get addDutyFirst => 'Aggiungine uno';

  @override
  String get dutyName => 'Nome del ruolo';

  @override
  String get removeDuty => 'Non serve questo giorno';

  @override
  String dutyRemoved(String duty) {
    return 'Rimosso: $duty';
  }

  @override
  String get swipeToDelete => 'Scorri a sinistra per eliminare';

  @override
  String get holdToMoveSwipeToDelete => 'Tieni premuto e trascina per riordinare, scorri a sinistra per eliminare';

  @override
  String get rosterNote => 'Note';

  @override
  String get addRosterNote => 'Aggiungi note';

  @override
  String get rosterHasNote => 'Con note';

  @override
  String get noteAddFile => 'Aggiungi file';

  @override
  String get noteFilesFooter => 'Fino a 5 file, 20 MB ciascuno\nEliminati 30 giorni dopo la data';

  @override
  String noteFileTooBig(String name) {
    return '“$name” supera i 20 MB';
  }

  @override
  String noteFileFailed(String name) {
    return 'Impossibile caricare “$name”';
  }

  @override
  String noteRemoveFile(String name) {
    return 'Rimuovi “$name”';
  }

  @override
  String get noteTooManyFiles => 'Fino a 5 file';

  @override
  String dutyUpdated(String duty) {
    return 'Aggiornato: $duty';
  }

  @override
  String get pickerServes => 'Suggeriti';

  @override
  String get pickerOthers => 'Altri membri del team';

  @override
  String pickerOthersCount(int count) {
    return 'Altri membri del team ($count)';
  }

  @override
  String get pickerEveryone => 'Tutto il team';

  @override
  String get pickerSwapDay => 'Scambia con un’altra settimana';

  @override
  String get pickerOne => 'Una';

  @override
  String get pickerSeveral => 'Più';

  @override
  String get holdReplacePerson => 'Sostituisci';

  @override
  String pickerOffList(String duty) {
    return 'Rimuovi dall’elenco $duty';
  }

  @override
  String get pickerLeaveEmpty => 'Lascia vuoto';

  @override
  String pickerAddStaff(String name) {
    return 'Aggiungi “$name” al team';
  }

  @override
  String get pickerAddStaffDetail => 'Quando si unirà, avrà già i suoi turni';

  @override
  String pickerOnce(String name) {
    return 'Inserisci “$name” solo per questa volta';
  }

  @override
  String get pickerSearchHint => 'Cerca tra tutto il team';

  @override
  String get pickerSearchHintGroups => 'Cerca membri del team o gruppi';

  @override
  String get pickerSearchAddHint => 'Cerca o aggiungi membri del team';

  @override
  String get pickerSearchAddHintGroups => 'Cerca membri del team o gruppi, oppure aggiungi';

  @override
  String pickerTakeOff(String name, String duty) {
    return 'Rimuovi $name dall’elenco $duty';
  }

  @override
  String dutyListRemoved(String duty, String names) {
    return '$names rimossi dall’elenco $duty';
  }

  @override
  String get orderSaved => 'Ordine aggiornato';

  @override
  String get swap => 'Scambia';

  @override
  String swapWith(String duty) {
    return 'Scambiare $duty con chi?';
  }

  @override
  String get swapWhich => 'Scambiare chi?';

  @override
  String get swapNone => 'Nessuno con cui scambiare nelle altre date';

  @override
  String swapped(String a, String b) {
    return 'Scambiati $a e $b';
  }

  @override
  String moved(String name, String day) {
    return 'Spostato $name al $day';
  }

  @override
  String get emptySlot => 'Da definire';

  @override
  String removeFromDuty(String duty) {
    return 'Rimuovi da $duty';
  }

  @override
  String get events => 'Occasioni speciali';

  @override
  String get eventsUpdated => 'Occasioni speciali aggiornate';

  @override
  String get customEvent => 'Occasione personalizzata';

  @override
  String get addEvent => 'Aggiungi un’occasione';

  @override
  String get eventName => 'Nome dell’occasione';

  @override
  String get eventColor => 'Colore';

  @override
  String get colorName0 => 'Rosso';

  @override
  String get colorName1 => 'Arancione';

  @override
  String get colorName2 => 'Giallo';

  @override
  String get colorName3 => 'Verde';

  @override
  String get colorName4 => 'Blu';

  @override
  String get colorName5 => 'Viola';

  @override
  String get colorName6 => 'Turchese';

  @override
  String get colorName7 => 'Rosa';

  @override
  String get colorName8 => 'Lime';

  @override
  String get colorName9 => 'Marrone';

  @override
  String get colorNameGrey => 'Grigio';

  @override
  String get eventTheme => 'Tema';

  @override
  String themeOf(String date) {
    return 'Tema del $date';
  }

  @override
  String get themeHint => 'Titolo del sermone, testo biblico…';

  @override
  String get deleteTheme => 'Elimina il tema';

  @override
  String get themeUpdated => 'Tema aggiornato';

  @override
  String get themeDeleted => 'Tema eliminato';

  @override
  String get name => 'Nome';

  @override
  String get nameSaved => 'Nome aggiornato';

  @override
  String get language => 'Lingua';

  @override
  String get languageSystem => 'Usa la lingua di sistema';

  @override
  String get churchInfo => 'Info sulla chiesa';

  @override
  String get manageChurch => 'Gestisci la chiesa';

  @override
  String get lineCommunity => 'Community LINE';

  @override
  String get whatsAppGroup => 'Gruppo WhatsApp';

  @override
  String get followUs => 'Seguici';

  @override
  String get members => 'Membri del team';

  @override
  String get invites => 'Inviti';

  @override
  String get notifications => 'Notifiche';

  @override
  String get whatsNewTab => 'Novità';

  @override
  String get account => 'Account';

  @override
  String get about => 'Info su Martha, sit';

  @override
  String get deleteAccount => 'Elimina account';

  @override
  String get privacyPolicy => 'Informativa sulla privacy';

  @override
  String get cookieSettings => 'Impostazioni cookie';

  @override
  String get shareUsage => 'Condividi dati di utilizzo';

  @override
  String get shareUsageTitle => 'Condividere i dati di utilizzo?';

  @override
  String get shareUsageBody =>
      'Se accetti, useremo Google Analytics per misurare l’utilizzo dell’app. Puoi cambiare scelta in qualsiasi momento in «Info su Martha, sit».';

  @override
  String get shareUsageDecline => 'Rifiuta';

  @override
  String get shareUsageAgree => 'Accetta';

  @override
  String get termsOfService => 'Termini di servizio';

  @override
  String get developer => 'Sviluppatore';

  @override
  String get components => 'Componenti';

  @override
  String get testCrash => 'Prova di arresto anomalo';

  @override
  String get operatorConsole => 'Console della piattaforma';

  @override
  String get leaveChurch => 'Lascia la chiesa';

  @override
  String leaveChurchTitle(String church) {
    return 'Lasciare $church?';
  }

  @override
  String get leaveChurchBody => 'Ti servirà un nuovo invito per tornare';

  @override
  String get leaveChurchCalendar => 'Hai collegato tu il Google Calendar della chiesa. Se esci, viene scollegato.';

  @override
  String get leave => 'Lascia la chiesa';

  @override
  String leftChurch(String church) {
    return 'Hai lasciato $church';
  }

  @override
  String get adminCannotLeave => 'Per andartene, passa prima il ruolo di admin a qualcun altro';

  @override
  String get churchLogo => 'Logo della chiesa';

  @override
  String get uploadLogo => 'Carica il logo';

  @override
  String get changeLogo => 'Cambia il logo';

  @override
  String get logoUploaded => 'Logo aggiornato';

  @override
  String get logoTooLarge => 'Questa immagine è troppo grande. Scegline una sotto 1 MB.';

  @override
  String get logoNotImage => 'Scegli un’immagine';

  @override
  String memberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count membri del team',
      one: '1 membro del team',
    );
    return '$_temp0';
  }

  @override
  String get membersOnlyYou => 'Nessun altro si è ancora unito';

  @override
  String get deleteChurch => 'Elimina la chiesa';

  @override
  String deleteChurchTitle(String church) {
    return 'Eliminare $church?';
  }

  @override
  String get deleteChurchBody =>
      'Nessun membro del team potrà vedere questa chiesa. Puoi ripristinarla entro 30 giorni; dopo, i suoi dati vengono eliminati definitivamente.';

  @override
  String get roleAdmin => 'Admin';

  @override
  String get role => 'Ruolo nella chiesa';

  @override
  String get identityOffice => 'Segreteria';

  @override
  String get identityPastor => 'Pastore';

  @override
  String identityLeadOf(String group) {
    return 'Responsabile di $group';
  }

  @override
  String get identityLead => 'Responsabile';

  @override
  String get identityServiceLead => 'Responsabile del culto';

  @override
  String get canAdmin => 'Può gestire tutto';

  @override
  String get canOffice =>
      'Pianifica tutti i turni, modifica tutti gli eventi e i membri del team, ma non i ruoli nella chiesa né le impostazioni';

  @override
  String canServiceLead(String service) {
    return 'Pianifica i turni di $service e aggiunge o rimuove i suoi membri del team';
  }

  @override
  String get canPastor =>
      'Pianifica i turni dei suoi culti, aggiunge o rimuove i loro membri del team e ne vede le presenze';

  @override
  String canMinistryLead(String ministry) {
    return 'Gestisce gli eventi di $ministry e ne pianifica i turni';
  }

  @override
  String get addIdentity => 'Aggiungi un ruolo nella chiesa';

  @override
  String pastorRemoved(String name, String service) {
    return 'Rimosso $name dai responsabili di $service';
  }

  @override
  String pastorAddedBack(String name, String service) {
    return 'Aggiunto di nuovo $name ai responsabili di $service';
  }

  @override
  String get notifRosterOversightLed => 'Modifiche ai turni dei tuoi culti';

  @override
  String identityRemoved(String identity) {
    return 'Rimosso: “$identity”';
  }

  @override
  String identityAdded(String identity) {
    return 'Aggiunto: “$identity”';
  }

  @override
  String get wholeChurch => 'Tutta la chiesa';

  @override
  String get groupsTitle => 'Culti e ministeri';

  @override
  String get groupsSub => 'Ruoli, responsabili e membri del team';

  @override
  String get ministries => 'Ministeri';

  @override
  String get addMinistry => 'Aggiungi un ministero';

  @override
  String get ministriesFooter =>
      'Team i cui eventi vanno nel calendario senza un orario fisso, come audiovisivi o allestimenti.';

  @override
  String get ministriesFooterReorder =>
      'Team i cui eventi vanno nel calendario senza un orario fisso, come audiovisivi o allestimenti. Tieni premuto e trascina per riordinare.';

  @override
  String get ministryName => 'Nome del ministero';

  @override
  String get dutyOthers => 'Tutti gli altri';

  @override
  String get dutyTakesMany => 'Più persone';

  @override
  String get deleteMinistry => 'Elimina il ministero';

  @override
  String ministryDeleted(String name) {
    return 'Eliminato: “$name”';
  }

  @override
  String get leads => 'Responsabili';

  @override
  String get noLeads => 'Nessun responsabile';

  @override
  String get assignLead => 'Assegna un responsabile';

  @override
  String get groupStaff => 'Membri del team';

  @override
  String groupStaffTitle(String group) {
    return 'Team di $group';
  }

  @override
  String groupStaffCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count persone',
      one: '1 persona',
    );
    return '$_temp0';
  }

  @override
  String get noGroupStaff => 'Ancora nessun membro del team';

  @override
  String removeFromGroup(String group) {
    return 'Rimuovi da $group';
  }

  @override
  String addedToGroup(String name, String group) {
    return 'Aggiunto a $group: $name';
  }

  @override
  String removedFromGroup(String name, String group) {
    return 'Rimosso da $group: $name';
  }

  @override
  String get myGroups => 'Di cui sono responsabile';

  @override
  String get eventGroup => 'Appartiene a';

  @override
  String eventOfGroup(String group) {
    return 'Evento di $group';
  }

  @override
  String get calFilter => 'Vedi e filtra';

  @override
  String get calFilterMine => 'Che mi riguardano';

  @override
  String get calFilterAll => 'Tutti';

  @override
  String calFilterSummary(String name, int count, int others) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '',
    );
    return '$name e altri $others$_temp0';
  }

  @override
  String calFilterColorChanged(String name, String color) {
    return '$name ora è $color';
  }

  @override
  String calFilterSmallGroups(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count piccoli gruppi',
      one: '1 piccolo gruppo',
    );
    return '$_temp0';
  }

  @override
  String get removeShort => 'Rimuovi';

  @override
  String removeIdentityLabel(String identity) {
    return 'Rimuovi “$identity”';
  }

  @override
  String get moveOutShort => 'Rimuovi';

  @override
  String removeFromGroupLabel(String name, String group) {
    return 'Rimuovi $name da $group';
  }

  @override
  String get addGroupStaff => 'Aggiungi membri del team';

  @override
  String get zones => 'Culti e ruoli';

  @override
  String get removeMember => 'Rimuovi dal team';

  @override
  String removeMemberTitle(String name) {
    return 'Rimuovere $name?';
  }

  @override
  String removeConnectorBody(String name) {
    return 'Google Calendar è stato collegato da $name: con la rimozione viene scollegato. Per continuare a sincronizzarlo, prima collegalo tu.';
  }

  @override
  String get removeAndDisconnect => 'Rimuovi e scollega';

  @override
  String memberRemoved(String name) {
    return 'Rimosso: $name';
  }

  @override
  String get memberSaved => 'Salvato';

  @override
  String get searchMembers => 'Cerca membri del team';

  @override
  String get noMembersFound => 'Nessun membro del team trovato';

  @override
  String get you => 'Tu';

  @override
  String get inviteCreate => 'Crea link d’invito';

  @override
  String get inviteLinks => 'Link d’invito';

  @override
  String get inviteChurchOnly => 'Solo ingresso nella chiesa';

  @override
  String get inviteCopy => 'Copia link';

  @override
  String get inviteCopied => 'Link d’invito copiato';

  @override
  String get copyByHand => 'Impossibile copiare in automatico. Seleziona il testo qui sotto e copialo a mano.';

  @override
  String get inviteShare => 'Condividi';

  @override
  String get inviteRevoke => 'Revoca';

  @override
  String get inviteRevoked => 'Revocato. Questo link non funziona più';

  @override
  String inviteExpiresOn(String date) {
    return 'Scade il $date';
  }

  @override
  String get inviteNone => 'Ancora nessun link d’invito';

  @override
  String inviteMessage(String church, String link) {
    return 'Ti hanno invitato a unirti a $church\n$link';
  }

  @override
  String get servicesTitle => 'Culti';

  @override
  String get serviceAdd => 'Aggiungi un culto';

  @override
  String get deleteService => 'Elimina il culto';

  @override
  String deleteServiceTitle(String name) {
    return 'Eliminare “$name”?';
  }

  @override
  String deleteServiceArranged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Verranno eliminati anche i $count giorni già pianificati',
      one: 'Verrà eliminato anche il giorno già pianificato',
    );
    return '$_temp0';
  }

  @override
  String get serviceName => 'Nome del culto';

  @override
  String get weekday => 'Giorno';

  @override
  String dutyPeopleCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count persone',
      one: '1 persona',
    );
    return '$_temp0';
  }

  @override
  String get templateDuties => 'Ruoli';

  @override
  String get commonEvents => 'Occasioni frequenti';

  @override
  String get rename => 'Rinomina';

  @override
  String get remove => 'Rimuovi';

  @override
  String get saved => 'Salvato';

  @override
  String get weekday1 => 'Lun';

  @override
  String get weekday2 => 'Mar';

  @override
  String get weekday3 => 'Mer';

  @override
  String get weekday4 => 'Gio';

  @override
  String get weekday5 => 'Ven';

  @override
  String get weekday6 => 'Sab';

  @override
  String get weekday7 => 'Dom';

  @override
  String weekdayRange(String from, String to) {
    return '$from–$to';
  }

  @override
  String get deleteAccountTitle => 'Eliminare il tuo account?';

  @override
  String get deleteAccountBody =>
      'Lascerai tutte le chiese e il tuo account e i tuoi dati personali verranno eliminati per sempre. Il tuo nome resta nei turni.';

  @override
  String deleteAccountCalendar(String church) {
    return 'Hai collegato tu Google Calendar per $church. Se elimini l’account, viene scollegato.';
  }

  @override
  String deleteAccountLastAdmin(String churches) {
    return 'Sei l’unico admin di $churches. Prima nomina admin un altro membro del team.';
  }

  @override
  String deleteAccountChurchesToo(String churches, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'vengono eliminate',
      one: 'viene eliminata',
    );
    return 'In $churches non c’è nessun altro, quindi $_temp0 insieme al tuo account.';
  }

  @override
  String get goToMembers => 'Vai ai membri del team';

  @override
  String get accountDeleted => 'Account eliminato';

  @override
  String get adminSearchHint => 'Nome o ID della chiesa';

  @override
  String get adminNoChurches => 'Nessuna chiesa trovata';

  @override
  String adminChurchCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chiese',
      one: '1 chiesa',
    );
    return '$_temp0';
  }

  @override
  String get adminShowMore => 'Mostra altro';

  @override
  String get adminStats => 'Statistiche';

  @override
  String get adminChurches => 'Chiese';

  @override
  String get adminRename => 'Rinomina';

  @override
  String get adminMakeAdmin => 'Nomina admin';

  @override
  String get adminRevokeAdmin => 'Rimuovi admin';

  @override
  String adminRevokedAdmin(String name) {
    return '$name non è più admin';
  }

  @override
  String adminMadeAdmin(String name) {
    return '$name ora è admin';
  }

  @override
  String get adminSuspend => 'Sospendi la chiesa';

  @override
  String get adminReopen => 'Riapri la chiesa';

  @override
  String adminSuspendTitle(String church) {
    return 'Sospendere $church?';
  }

  @override
  String get adminSuspendBody => 'Tutti i membri del team vedranno subito la schermata di sospensione';

  @override
  String get statusActive => 'Attiva';

  @override
  String get statusSuspended => 'Sospesa';

  @override
  String get statusDeleted => 'Eliminata';

  @override
  String get statsUsers => 'Utenti';

  @override
  String get statsChurches => 'Chiese';

  @override
  String get statsMembers => 'Membri';

  @override
  String get statsActiveUsers => 'Aperto negli ultimi 7 giorni';

  @override
  String get statsChurchesEditing => 'Chiese attive negli ultimi 7 giorni';

  @override
  String get statsNone => 'Ancora nessuna statistica';

  @override
  String get statsMoreInConsole => 'Uso ed errori in dettaglio sono nella console di Firebase';

  @override
  String get notifReminder => 'Promemoria dei turni';

  @override
  String get notifReminderWeeklySub => 'Il lunedì, l’elenco dei turni della settimana';

  @override
  String notifReminderDayBeforeSub(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days giorni prima del tuo turno',
      one: 'Il giorno prima del tuo turno',
    );
    return '$_temp0';
  }

  @override
  String notifReminderBothSub(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Il lunedì e $days giorni prima del tuo turno',
      one: 'Il lunedì e il giorno prima del tuo turno',
    );
    return '$_temp0';
  }

  @override
  String get notifReminderWeekly => 'Il lunedì';

  @override
  String get notifReminderDaysLead => '';

  @override
  String notifReminderDaysTrail(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'giorni prima',
      one: 'giorno prima',
    );
    return '$_temp0';
  }

  @override
  String notifReminderTimeFooter(int first, int last) {
    return 'Puoi sceglierli entrambi. Da $first a $last giorni.';
  }

  @override
  String get notifReminderHour => 'Orario del promemoria';

  @override
  String hourMorning(int hour) {
    return '$hour del mattino';
  }

  @override
  String get hourMidnight => 'Mezzanotte';

  @override
  String hourDawn(int hour) {
    return '$hour di notte';
  }

  @override
  String get hourNoon => 'Mezzogiorno';

  @override
  String hourAfternoon(int hour) {
    return '$hour del pomeriggio';
  }

  @override
  String hourEvening(int hour) {
    return '$hour di sera';
  }

  @override
  String get notifRosterChange => 'Modifiche ai turni';

  @override
  String get notifRosterOversight => 'Modifiche ai turni di ogni culto';

  @override
  String get notifRosterChangeSub => 'Quando vieni aggiunto o tolto da un turno';

  @override
  String get notifMemberJoined => 'Un membro si è unito al team';

  @override
  String get notifMemberJoinedSub => 'Quando qualcuno si unisce con un invito';

  @override
  String get notifMemberLeft => 'Un membro ha lasciato il team';

  @override
  String get notifMemberLeftSub => 'Quando qualcuno lascia la chiesa';

  @override
  String get notifThisChurch => 'Notifiche di questa chiesa';

  @override
  String get notifPermissionOff => 'Le notifiche sono disattivate. Attivale in Impostazioni.';

  @override
  String get notifEnable => 'Attiva le notifiche';

  @override
  String get notifAskTitle => 'Sapere quando sei in turno';

  @override
  String get notifAskBody =>
      'Saprai anche quando cambiano i turni e riceverai ogni lunedì sera un promemoria dei turni della settimana';

  @override
  String get notifNextTitle => 'Un promemoria prima di ogni turno';

  @override
  String notifNextBody(String date) {
    return 'Saprai anche quando cambiano i turni. Il tuo prossimo turno: $date';
  }

  @override
  String get notifNextBodyToday => 'Saprai anche quando cambiano i turni. Il tuo prossimo turno è oggi';

  @override
  String get notifSeenByArrangers => 'Chi pianifica i turni può vedere se hai attivato le notifiche';

  @override
  String notifRosterSeenByArrangers(String kind) {
    return 'Chi pianifica i turni può vedere se hai attivato le notifiche “$kind”';
  }

  @override
  String get notifAskLater => 'Non ora';

  @override
  String get notifCardHide => 'Non mostrare più';

  @override
  String get notifOpenSettings => 'Attiva nelle impostazioni di sistema';

  @override
  String get notifNotAllowed => 'Le notifiche non sono ancora attive. Quando te lo chiede, tocca “Consenti”.';

  @override
  String get notifRegisterFailed => 'Le notifiche non sono ancora configurate. L’app riproverà alla prossima apertura.';

  @override
  String get notifTroubleTitle => 'Le notifiche non funzionano ancora';

  @override
  String get notifTroubleRetry => 'Riprova';

  @override
  String get notifTroubleOther => 'Questo telefono non può attivare le notifiche al momento. Aggiorna l’app e riprova.';

  @override
  String get pushView => 'Vedi';

  @override
  String nameTaken(String name) {
    return 'Qui c’è già qualcuno che si chiama $name';
  }

  @override
  String get staffDuties => 'Ruoli';

  @override
  String get joinService => 'Aggiungi a un culto';

  @override
  String leaveService(String service) {
    return 'Rimuovi da $service';
  }

  @override
  String get noneChosen => 'Nessuno';

  @override
  String zoneSwitch(String service) {
    return 'Membro del team di $service';
  }

  @override
  String zoneLeft(String service) {
    return 'Non più in $service';
  }

  @override
  String renameNoAccount(String name) {
    return '$name è un membro del team senza account';
  }

  @override
  String get eventRosterGone => 'Impossibile trovare i turni di questo evento';

  @override
  String get eventRoster => 'Turni';

  @override
  String eventRosterPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count persone',
      one: '1 persona',
    );
    return '$_temp0';
  }

  @override
  String get arrangeEventRoster => 'Pianifica i turni';

  @override
  String get eventNameFirst => 'Inserisci prima un nome';

  @override
  String get eventRosterEmpty => 'Ancora nessun ruolo';

  @override
  String get addEventStaff => 'Aggiungi membri del team';

  @override
  String get copyDuties => 'Copia da un altro evento';

  @override
  String get copyDutiesHeader => 'Copiare i ruoli da quale evento?';

  @override
  String get copyDutiesNone => 'Ancora nessun turno di altri eventi';

  @override
  String dutiesCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Aggiunti $count ruoli',
      one: 'Aggiunto 1 ruolo',
    );
    return '$_temp0';
  }

  @override
  String get noZoneYet => 'Non fai ancora parte di nessun culto. Chiedi a un admin di aggiungerti.';

  @override
  String welcomeWaitTitle(String church) {
    return 'Benvenuto in $church';
  }

  @override
  String get welcomeWaitBody => 'Quando un admin ti aggiungerà a un culto, qui vedrai i turni.';

  @override
  String get waitsForZone => 'Ancora nessun culto';

  @override
  String waitingForZone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count membri del team non hanno ancora culti',
      one: '1 membro del team non ha ancora culti',
    );
    return '$_temp0';
  }

  @override
  String get inviteZones => 'Membro del team di questi culti';

  @override
  String get inviteZonesFooter =>
      'Senza nessuna selezione, non vedranno alcun turno finché non li aggiungi a un culto.';

  @override
  String get photoImport => 'Importa turni';

  @override
  String get photoImportAction => 'Importa turni';

  @override
  String get photoIntro => 'L’IA legge foto, PDF, Word ed Excel';

  @override
  String photoRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count importazioni rimaste questo mese',
      one: '1 importazione rimasta questo mese',
    );
    return '$_temp0 · si azzerano il 1° del mese';
  }

  @override
  String get photoTake => 'Scatta una foto';

  @override
  String get photoPick => 'Scegli una foto';

  @override
  String get photoPickFile => 'Scegli un file';

  @override
  String get filePdfTooLarge => 'Il PDF supera i 20 MB. Usa degli screenshot.';

  @override
  String get fileOfficeTooLarge => 'Il file Word o Excel supera i 10 MB. Salvalo come PDF.';

  @override
  String get fileTooMuch => 'Il file contiene troppo. Lascia solo i turni e riprova.';

  @override
  String get fileTooManyPages => 'Il file supera le 10 pagine. Lascia solo quelle con i turni.';

  @override
  String get fileLocked => 'Il file è protetto da password. Rimuovila o usa degli screenshot.';

  @override
  String get fileUnreadable => 'Impossibile aprire il file. Provane un altro o usa degli screenshot.';

  @override
  String get fileFailed => 'Impossibile leggere il file. Prova con screenshot nitidi.';

  @override
  String get fileOfficeUnavailable =>
      'Al momento non si possono leggere file Word o Excel. Salvalo come PDF e riprova.';

  @override
  String photoRecognizing(String elapsed) {
    return 'Lettura in corso · $elapsed';
  }

  @override
  String get photoRecognizingHint => 'Di solito ci vuole circa un minuto';

  @override
  String photoStillRecognizing(String elapsed) {
    return 'Sto ancora leggendo · $elapsed';
  }

  @override
  String get photoStillRecognizingHint => 'Ci vuole più del solito. Ancora un momento.';

  @override
  String photoChurchLimit(int limit) {
    String _temp0 = intl.Intl.pluralLogic(
      limit,
      locale: localeName,
      other: 'Le $limit importazioni di questo mese sono già state usate',
      one: 'L’importazione di questo mese è già stata usata',
    );
    return '$_temp0. Altre il 1° del mese prossimo.';
  }

  @override
  String get photoPlatformOff => 'La lettura con l’IA è sospesa questo mese e riprende il mese prossimo';

  @override
  String get photoTooLarge => 'La foto è troppo grande. Ritagliala sulla sola tabella e riprova.';

  @override
  String get photoFailed => 'Impossibile leggere questa foto. Prova con una più nitida.';

  @override
  String get photoUnavailable => 'La lettura con l’IA non è disponibile al momento. Riprova più tardi.';

  @override
  String get importPreview => 'Anteprima';

  @override
  String importFixFirst(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cose da correggere',
      one: '1 cosa da correggere',
    );
    return '$_temp0';
  }

  @override
  String get importNoDay => 'Data poco chiara';

  @override
  String importWhoIs(String name) {
    return 'Chi è “$name”?';
  }

  @override
  String get importAddAllStaff => 'Aggiungi al team chi non è stato trovato';

  @override
  String importApplied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Importati $count giorni',
      one: 'Importato 1 giorno',
    );
    return '$_temp0';
  }

  @override
  String importEventsHeader(int count) {
    return 'Eventi · $count selezionati';
  }

  @override
  String get importEventOnCalendar => 'Già nel calendario';

  @override
  String get importEventNoDate => 'Nessuna data trovata';

  @override
  String get importSkipEvent => 'Non importare questo evento';

  @override
  String importApplyBoth(int days, int events) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days giorni',
      one: '1 giorno',
    );
    String _temp1 = intl.Intl.pluralLogic(
      events,
      locale: localeName,
      other: '$events eventi',
      one: '1 evento',
    );
    return 'Importa $_temp0, $_temp1';
  }

  @override
  String importApplyEvents(int events) {
    String _temp0 = intl.Intl.pluralLogic(
      events,
      locale: localeName,
      other: '$events eventi',
      one: '1 evento',
    );
    return 'Importa $_temp0';
  }

  @override
  String importAppliedBoth(int days, int events) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days giorni',
      one: '1 giorno',
    );
    String _temp1 = intl.Intl.pluralLogic(
      events,
      locale: localeName,
      other: '$events eventi',
      one: '1 evento',
    );
    return 'Importati $_temp0, $_temp1';
  }

  @override
  String importAppliedEvents(int events) {
    String _temp0 = intl.Intl.pluralLogic(
      events,
      locale: localeName,
      other: '$events eventi',
      one: '1 evento',
    );
    return 'Importati $_temp0';
  }

  @override
  String importEventsFailed(String names) {
    return 'Non importati: $names';
  }

  @override
  String get importNothing => 'Nessuna data futura trovata nei turni';

  @override
  String get importNotInList => 'Non è nell’elenco del team (aggiunto come scritto, senza collegamento a un account)';

  @override
  String importNear(String names) {
    return 'Nomi simili nell’elenco: $names';
  }

  @override
  String get importAmbiguous => 'Non è chiaro chi sia (senza collegamento a un account)';

  @override
  String get importUnknownDuties => 'Questo culto non ha questi ruoli';

  @override
  String get importPastDays => 'Date passate, non importate';

  @override
  String get importBadRows => 'Righe illeggibili';

  @override
  String get jsonHint => 'Incolla qui l’intera risposta dell’IA';

  @override
  String get next2 => 'Anteprima';

  @override
  String get calConnect => 'Collega Google Calendar';

  @override
  String get calReconnect => 'Ricollega';

  @override
  String get calNeedsReconnectStaff =>
      'Impossibile caricare il calendario al momento. Chiedi a un admin di ricollegarlo.';

  @override
  String get calPickCalendar => 'Scegli un calendario';

  @override
  String get calDisconnect => 'Scollega';

  @override
  String get calDisconnectTitle => 'Scollegare Google Calendar?';

  @override
  String get calDisconnectBody =>
      'Gli eventi aggiunti nell’app o con turni assegnati restano. Gli altri di Google Calendar non saranno più mostrati.';

  @override
  String get calConnectNote => 'Legge e scrive solo il calendario che scegli';

  @override
  String get calConnectScopes => 'Nella schermata di Google, lascia selezionati tutti i permessi';

  @override
  String get calConnectNoteCard => 'Se la tua chiesa lo usa già, puoi portarlo qui';

  @override
  String get calReconnectGoogle => 'Ricollega Google Calendar';

  @override
  String get calReconnectNote => 'L’accesso è scaduto. Dopo il collegamento si sincronizza da solo.';

  @override
  String get calConnectorLeft => 'Chi lo aveva collegato non è più admin';

  @override
  String get calConnectorOut => 'Chi lo aveva collegato ha lasciato la chiesa';

  @override
  String get calConnectorWithdrew => 'Chi lo aveva collegato lo ha scollegato';

  @override
  String get calTakeOver => 'Collegalo con il mio account';

  @override
  String get calTakeOverTitle => 'Collega tu Google Calendar';

  @override
  String calTakeOverAccountNote(String calendar) {
    return 'Per usare un altro account, prima condividi con quell’account “$calendar” in Google Calendar, con il permesso “Apporta modifiche e visualizza i dettagli degli eventi”';
  }

  @override
  String calTakeOverNote(String calendar) {
    return 'Legge e scrive solo “$calendar”';
  }

  @override
  String calTakeOverReadonly(String calendar) {
    return 'Questo account non può modificare “$calendar”';
  }

  @override
  String get calStillSyncing => 'Il calendario continua a sincronizzarsi';

  @override
  String get calOtherAccount => 'Usa un altro account';

  @override
  String get calTakenOver => 'Ora Google Calendar è collegato da te';

  @override
  String calConnectedBy(String name) {
    return 'Collegato da $name';
  }

  @override
  String get calConnectedByYou => 'Collegato da te';

  @override
  String get calNotAdminNote =>
      'Non sei più admin. Il calendario della chiesa si sincronizza ancora con questo account.';

  @override
  String get calPickNote => 'Poi gli eventi si sincronizzano con Google Calendar';

  @override
  String get calStepAccount => 'Accedi con l’account Google della chiesa';

  @override
  String get calStepPermissions => 'Seleziona tutti i permessi';

  @override
  String get calStepCalendar => 'Scegli il calendario della chiesa';

  @override
  String get calStepCalendarNote => 'Non uno personale: il team vede tutti gli eventi';

  @override
  String get calGoToGoogle => 'Continua su Google';

  @override
  String get calNotConnectedYet => 'Google Calendar non è ancora collegato';

  @override
  String get calTryAgain => 'Riprova';

  @override
  String get calConnectLater => 'Non ora';

  @override
  String get googleCalendar => 'Google Calendar';

  @override
  String get calPrimary => 'Calendario principale dell’account';

  @override
  String get calPickFooter => 'Il team vede tutti gli eventi di questo calendario';

  @override
  String get calPrimaryTitle => 'Usare il calendario principale dell’account?';

  @override
  String get calPrimaryBody => 'Il team vedrà tutto, anche gli impegni privati';

  @override
  String get calPrimaryUse => 'Usa';

  @override
  String get calNoEvents => 'Nessun evento questo mese';

  @override
  String calNoEventsFiltered(String filter) {
    return 'Nessun evento “$filter” questo mese';
  }

  @override
  String get calShowAllEvents => 'Mostra tutti gli eventi';

  @override
  String get calNoEventsMine => 'Nessun evento che mi riguardi questo mese';

  @override
  String get calNoEventsThatDay => 'Nessun evento questo giorno';

  @override
  String get calAllDay => 'Tutto il giorno';

  @override
  String get calGoogleOnly => 'Modifica questo evento in Google Calendar';

  @override
  String get calNewEvent => 'Nuovo evento';

  @override
  String get calNewEventGroup => 'Aggiungere a quale gruppo?';

  @override
  String get calEditEvent => 'Modifica evento';

  @override
  String get calTitle => 'Nome dell’evento';

  @override
  String get calLocation => 'Luogo';

  @override
  String get calStart => 'Inizio';

  @override
  String get calEnd => 'Fine';

  @override
  String get calDelete => 'Elimina evento';

  @override
  String calDeleted(String title) {
    return 'Eliminato: $title';
  }

  @override
  String get calOutOfDate => 'Operazione non riuscita. Il calendario è appena cambiato. Controlla e riprova.';

  @override
  String get calSaved => 'Evento salvato';

  @override
  String get calRecurThis => 'Questo evento';

  @override
  String get calRecurFollowing => 'Questo evento e quelli successivi';

  @override
  String get calRecurAll => 'Tutti gli eventi';

  @override
  String get calRecurDeleteThis => 'Elimina questo evento';

  @override
  String get calRecurDeleteFollowing => 'Elimina questo evento e quelli successivi';

  @override
  String get calRecurDeleteAll => 'Elimina tutti gli eventi';

  @override
  String get calRecurSaveTitle => 'Salva evento ricorrente';

  @override
  String get calRecurDeleteTitle => 'Elimina evento ricorrente';

  @override
  String get calPrevMonth => 'Mese precedente';

  @override
  String get calNextMonth => 'Mese successivo';

  @override
  String get prevMeetingDay => 'Incontro precedente';

  @override
  String get nextMeetingDay => 'Incontro successivo';

  @override
  String get calMonthAndList => 'Mese ed elenco';

  @override
  String get calHideMonth => 'Solo elenco';

  @override
  String get calPickMonth => 'Scegli il mese';

  @override
  String get calThisMonth => 'Questo mese';

  @override
  String get calendarSetting => 'Calendario';

  @override
  String get support => 'Sostieni Martha, sit';

  @override
  String get supportVerse =>
      'nelle attuali circostanze, la vostra abbondanza serve a supplire al loro bisogno, onde la loro abbondanza supplisca altresì al bisogno vostro, affinché ci sia uguaglianza, secondo che è scritto: “Chi avea raccolto molto non n’ebbe di soverchio, e chi avea raccolto poco, non n’ebbe mancanza.”';

  @override
  String get supportVerseSource => '2 Corinzi 8:14–15 (Riveduta 1927)';

  @override
  String get supportInvite =>
      'Ogni chiesa può usarla gratis. Se hai qualcosa da parte, puoi contribuire ai costi del server.';

  @override
  String get supportTips => 'Sostegno una tantum';

  @override
  String get supportMonthly => 'Sostegno mensile';

  @override
  String supportPerMonth(String price) {
    return '$price/mese';
  }

  @override
  String get supportRestore => 'Ripristina acquisti';

  @override
  String get supportRate => 'Sostienici con una valutazione';

  @override
  String supportMonthlyTerms(String store) {
    return 'Si rinnova automaticamente ogni mese. Puoi annullare in qualsiasi momento negli abbonamenti di $store.';
  }

  @override
  String get manageSubscription => 'Gestisci abbonamento';

  @override
  String get supportThanks => 'Grazie per il tuo sostegno';

  @override
  String get supportThanksBody => 'Il tuo sostegno aiuta a coprire i costi del server';

  @override
  String get supportPending => 'Pagamento in elaborazione';

  @override
  String get supportFailed => 'Il pagamento non è andato a buon fine. Non ti è stato addebitato nulla.';

  @override
  String get supportUnavailable => 'Impossibile raggiungere lo store al momento. Riprova più tardi.';

  @override
  String get supportComingSoon => 'Il sostegno nell’app arriverà presto';

  @override
  String get supporterBadge => 'Sostenitore';

  @override
  String get appIcon => 'Icona dell’app';

  @override
  String get appIconSupporterOnly => 'Chi sostiene ogni mese può cambiare l’icona dell’app';

  @override
  String supportMonthlyTermsAndIcons(String store) {
    return 'Chi sostiene ogni mese può cambiare l’icona dell’app. Si rinnova automaticamente ogni mese. Puoi annullare in qualsiasi momento negli abbonamenti di $store.';
  }

  @override
  String get appIconDefault => 'Predefinita';

  @override
  String get appIconGreen => 'Verde';

  @override
  String get appIconPurple => 'Viola';

  @override
  String get appIconNight => 'Notte';

  @override
  String get goHome => 'Vai alla home';

  @override
  String get churchNotFound => 'Impossibile trovare questa chiesa';

  @override
  String get churchEntryNotMember => 'Chiedi un link d’invito a un admin';

  @override
  String get churchUrlCopy => 'Copia l’indirizzo della chiesa';

  @override
  String get addToHome => 'Aggiungi alla schermata Home';

  @override
  String get addToHomeIosNote =>
      'Su iPhone, le icone già aggiunte non si aggiornano. Dopo aver cambiato nome o logo, elimina l’icona e aggiungila di nuovo.';

  @override
  String get addToHomeLater => 'Non ora';

  @override
  String addToHomeDone(String name) {
    return 'Aggiunta. D’ora in poi, tocca l’icona “$name” sul telefono per aprirla.';
  }

  @override
  String get addToHomeIntro => 'La prossima volta, tocca l’icona nella schermata Home per aprire i turni';

  @override
  String addToHomeBrowserGuide(String device, String browser) {
    return '$device · guida per $browser';
  }

  @override
  String get addToHomeChooseBrowser => 'Ha un aspetto diverso?';

  @override
  String get addToHomeChooseGuide => 'Scegli una guida';

  @override
  String get addToHomeSafariLayoutTitle => 'Aspetto di Safari';

  @override
  String get addToHomeSafariLayoutHint => 'Scegli in base ai pulsanti della barra degli strumenti';

  @override
  String get addToHomeSafariMoreChoice => 'Vedo “⋯”';

  @override
  String get addToHomeSafariShareChoice => 'Vedo l’icona Condividi';

  @override
  String get addToHomeSafariMoreShare => 'Tocca “⋯”, poi “Condividi”';

  @override
  String get addToHomeSafariDirectShareHint =>
      'La barra degli indirizzi può essere in alto o in basso. Cerca il quadrato con una freccia verso l’alto.';

  @override
  String get addToHomeInApp => 'Browser integrato nell’app';

  @override
  String get addToHomeOtherBrowser => 'Altro browser';

  @override
  String get addToHomeScreenshotNote => 'Tocca il pulsante cerchiato nel tuo browser';

  @override
  String get addToHomeAddressBar => 'Barra degli indirizzi';

  @override
  String get addToHomeChromeShare => 'Tocca l’icona Condividi accanto alla barra degli indirizzi';

  @override
  String get addToHomeChromeShareHint => 'Non il menu “⋯” e non “Condividi Chrome”';

  @override
  String get addToHomeChromeScroll => 'Non la vedi? Espandi il foglio di condivisione e scorri verso il basso.';

  @override
  String get addToHomeSafariShare => 'Tocca l’icona Condividi in Safari';

  @override
  String get addToHomeFirefoxShare => 'Tocca l’icona Condividi nella barra degli indirizzi';

  @override
  String get addToHomeIpadMore => 'Su iPad, se non vedi questa opzione, tocca prima “Altro” nel foglio di condivisione';

  @override
  String get addToHomeSelectAdd => 'Tocca “Aggiungi alla schermata Home”';

  @override
  String get addToHomeShareMore =>
      'Se vedi solo una riga di icone, tocca prima “Mostra altro”. Nelle versioni meno recenti, scorri verso il basso.';

  @override
  String get addToHomeIosConfirm =>
      'Se c’è l’interruttore “Apri come app web”, lascialo attivo. Poi tocca “Aggiungi” in alto a destra.';

  @override
  String get addToHomeOpenTitle => 'Vai alla schermata Home e tocca la nuova icona';

  @override
  String addToHomeMenu(String browser) {
    return 'Tocca il menu di $browser';
  }

  @override
  String get addToHomeChromeInstall => 'Installa e crea scorciatoia → Installa';

  @override
  String get addToHomeChromeInstallHint =>
      'Nelle versioni meno recenti può esserci scritto “Aggiungi a schermata Home” o “Installa app”. Scegli Installa, non Crea scorciatoia.';

  @override
  String get addToHomeFirefoxInstallHint =>
      'Poi segui le indicazioni sul telefono. Se vedi solo “Aggiungi alla schermata Home”, potrebbe creare solo una scorciatoia del browser.';

  @override
  String get addToHomeTrouble => 'Non trovi “Aggiungi alla schermata Home”?';

  @override
  String get addToHomeSafariTrouble =>
      'Scorri verso l’alto il foglio di condivisione per vedere altre azioni. Ancora niente? Tocca “Modifica azioni” in fondo.';

  @override
  String addToHomeExternalTitle(String browser) {
    return 'Prima aprila in $browser';
  }

  @override
  String addToHomeExternalHint(String browser) {
    return 'Copia l’indirizzo della chiesa, incollalo nella barra degli indirizzi di $browser, poi continua con la guida';
  }

  @override
  String get addToHomeEmbeddedHint => 'Stai vedendo questa pagina dentro un’app. Passa prima al browser del telefono.';

  @override
  String get addToHomeUnknownHint => 'Prova i passaggi qui sotto';

  @override
  String addToHomeCopiedForBrowser(String browser) {
    return 'Copiato. Apri $browser e incollalo nella barra degli indirizzi.';
  }

  @override
  String get addToHomePhoneOnly => 'Apri l’indirizzo della chiesa sul telefono, poi aggiungilo alla schermata Home';

  @override
  String get addToHomeNotificationsAfter =>
      'Dopo averla aperta dalla schermata Home, attiva le notifiche in Impostazioni per ricevere gli avvisi dei turni';

  @override
  String get addToHomeIosShare => 'Condividi';

  @override
  String get addToHomeIosAdd => 'Aggiungi';

  @override
  String addToHomeIosOpen(String name) {
    return 'Tocca l’icona “$name” sul telefono per aprirla, poi accedi di nuovo';
  }

  @override
  String get addToHomeAndroidAdd => 'Aggiungi alla schermata Home';

  @override
  String get addToHomeAndroidInstall => 'Installa';

  @override
  String addToHomeAndroidOpen(String name) {
    return 'Tocca l’icona “$name” sul telefono per aprirla';
  }

  @override
  String get addToHomeCardBody => 'Aprila con un tocco e ricevi gli avvisi dei turni';

  @override
  String get addToHomeCardHide => 'Non mostrare più';

  @override
  String get notifNeedsHomeScreen => 'Per ricevere le notifiche, prima aggiungila alla schermata Home';

  @override
  String get churchLink => 'Link della home';

  @override
  String get churchLinkNone => 'Non impostato';

  @override
  String get churchLinkTitle => 'Titolo';

  @override
  String get churchLinkBody => 'Descrizione (facoltativa)';

  @override
  String get churchLinkUrl => 'Link';

  @override
  String get churchLinkNeedsTitle => 'Inserisci un titolo';

  @override
  String get churchLinkNeedsHttps => 'Inserisci un link che inizi con https://';

  @override
  String get churchLinkRemove => 'Rimuovi il link della home';

  @override
  String get churchLinkRemoved => 'Link della home rimosso';

  @override
  String get churchLinkOpens => 'Si apre nel browser';

  @override
  String get linkSource => 'Aggiorna ogni giorno (facoltativo)';

  @override
  String get linkSourceUrl => 'URL del contenuto (JSON)';

  @override
  String get linkFetchTime => 'Orario dell’aggiornamento giornaliero';

  @override
  String get linkSourceFooter => 'Una volta al giorno, all’orario impostato, viene sostituito con quello del giorno.';

  @override
  String get linkSourceFormat => 'Sul formato';

  @override
  String linkSourceUpdated(String time) {
    return 'Ultimo aggiornamento: $time';
  }

  @override
  String linkSourceFailed(String reason) {
    return 'Ultimo recupero non riuscito: $reason';
  }

  @override
  String linkSourceFetched(String title) {
    return 'Salvato. Recuperato “$title”.';
  }

  @override
  String get linkErrTimeout => 'Il sito non ha risposto entro 30 secondi';

  @override
  String get linkErrTooLarge => 'Il contenuto supera i 64 KB';

  @override
  String get linkErrBadFormat => 'Il contenuto non è un JSON completo con data, titolo, testo e link';

  @override
  String get linkErrNotHttps => 'L’URL o un reindirizzamento non è https';

  @override
  String linkErrHttp(String status) {
    return 'Il sito ha restituito un errore ($status)';
  }

  @override
  String get linkErrNetwork => 'Impossibile raggiungere il sito';

  @override
  String get linkErrUnknown => 'Qualcosa è andato storto. Riprova.';

  @override
  String get webhook => 'Collega altri sistemi';

  @override
  String get webhookRowSub => 'Per esempio, per inoltrare le modifiche a un gruppo LINE';

  @override
  String get webhookUrl => 'URL del webhook';

  @override
  String get webhookNeedsHttps => 'Inserisci un URL che inizi con https://';

  @override
  String get webhookCalendar => 'Modifiche al calendario';

  @override
  String get webhookCalendarHint => 'Eventi aggiunti, modificati o eliminati';

  @override
  String get webhookRoster => 'Modifiche ai turni';

  @override
  String get webhookRosterHint => 'Le modifiche fatte nel giro di pochi minuti vengono inviate insieme';

  @override
  String get webhookWhichEvents => 'Quali eventi';

  @override
  String get webhookWhichEventsAll => 'Tutti';

  @override
  String get webhookEventsAll => 'Tutti gli eventi';

  @override
  String webhookWhichEventsCount(int count) {
    return '$count scelti';
  }

  @override
  String get webhookWeekly => 'Turni settimanali';

  @override
  String get webhookWeeklyOff => 'Disattivato';

  @override
  String get webhookWeeklyFooter => 'Ogni settimana invia all’URL del webhook i turni dei prossimi 7 giorni';

  @override
  String get webhookWeeklySendNow => 'Invia ora';

  @override
  String get webhookWeeklySendNowFooter =>
      'Invia subito una volta i turni dei prossimi 7 giorni; quello settimanale parte comunque';

  @override
  String get webhookWeeklySendBusy => 'Invio già in corso. Riprova tra un attimo';

  @override
  String get webhookWeeklyDay => 'Giorno';

  @override
  String webhookWeeklyWeekday(String weekday) {
    return '$weekday';
  }

  @override
  String webhookWeeklyWhen(String day, String hour) {
    return '$day, $hour';
  }

  @override
  String get webhookWeeklyHour => 'Orario';

  @override
  String get webhookWhen => 'Quando inviare';

  @override
  String get webhookWhenNow => 'Subito';

  @override
  String webhookWhenDaily(String hour) {
    return 'Ogni giorno, $hour';
  }

  @override
  String get webhookWhenNowFooter => 'Le modifiche vengono inviate nel giro di pochi minuti';

  @override
  String get webhookWhenDailyFooter => 'Le modifiche di una giornata vengono inviate in un unico avviso a quest’ora';

  @override
  String get webhookWeeklyServices => 'Quali culti';

  @override
  String get webhookFooter =>
      'Quando cambia il calendario o un turno, Martha, sit invia le modifiche a questo URL e può anche inviare i turni una volta a settimana. Ricevili con uno strumento come n8n o Make per inoltrarli a un gruppo LINE o altrove.';

  @override
  String get webhookGuide => 'Guida alla configurazione';

  @override
  String get webhookTest => 'Invia un test';

  @override
  String webhookLast(String time, String result) {
    return 'Ultimo invio: $time · $result';
  }

  @override
  String get webhookOk => 'Riuscito';

  @override
  String webhookHttp(String status) {
    return 'Risposta $status';
  }

  @override
  String get webhookTimeout => 'Tempo scaduto';

  @override
  String get webhookNetwork => 'Connessione non riuscita';

  @override
  String get webhookRotate => 'Sostituisci il segreto';

  @override
  String get webhookRotateTitle => 'Sostituire il segreto?';

  @override
  String get webhookRotateMessage =>
      'Il vecchio segreto smette subito di funzionare. Chi riceve deve usare quello nuovo.';

  @override
  String get webhookRotateAction => 'Sostituisci';

  @override
  String get webhookSecretTitle => 'Segreto di firma';

  @override
  String get webhookSecretShow => 'Mostra';

  @override
  String get webhookSecretHide => 'Nascondi';

  @override
  String get webhookSecretFooter => 'Usa questo segreto per verificare che le notifiche arrivino da Martha, sit.';

  @override
  String get webhookCopySecret => 'Copia';

  @override
  String get webhookSecretCopied => 'Segreto copiato';

  @override
  String get webhookSecretChanged => 'Segreto sostituito';

  @override
  String get webhookOff => 'Scollega';

  @override
  String get webhookOffTitle => 'Scollegare?';

  @override
  String get webhookOffMessage => 'L’URL e il segreto verranno eliminati. Dovrai configurarlo di nuovo.';

  @override
  String get webhookOffAction => 'Scollega';

  @override
  String get exportData => 'Esporta i dati';

  @override
  String get exported => 'Esportato';

  @override
  String get exportCsvFile => 'Turni.csv';

  @override
  String get exportCsvDate => 'Data';

  @override
  String get exportCsvService => 'Culto o evento';

  @override
  String get exportCsvRole => 'Ruolo';

  @override
  String get exportCsvPeople => 'Membri del team';

  @override
  String get errMoveInvalid => 'Questo non è un file di trasferimento. Controlla di aver scelto il file giusto.';

  @override
  String get errMoveTooLarge =>
      'Oltre 2.000 membri del team o 20.000 turni non si possono trasferire in automatico. Apri una segnalazione per marthasit su GitHub.';

  @override
  String get moveFromSelfHost => 'Trasferisci dalla vecchia versione';

  @override
  String get moveIntro =>
      'Esegui il comando di trasferimento nella Cloud Shell della vecchia versione (church-staff-pwa), poi carica il file di trasferimento che crea. La chiesa viene creata solo dopo che hai confermato l’anteprima.';

  @override
  String get movePickFile => 'Scegli il file di trasferimento';

  @override
  String get moveHowTo => 'Come creare il file di trasferimento';

  @override
  String get moveReading => 'Lettura del file di trasferimento…';

  @override
  String get moveContents => 'Contenuto del file di trasferimento';

  @override
  String get moveMembers => 'Membri del team';

  @override
  String moveMembersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count persone',
      one: '1 persona',
    );
    return '$_temp0';
  }

  @override
  String get moveRosters => 'Turni';

  @override
  String moveRostersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count turni',
      one: '1 turno',
    );
    return '$_temp0';
  }

  @override
  String get moveServices => 'Culti';

  @override
  String get moveWhoAmI => 'Quale sei tu?';

  @override
  String get moveWhoAmIFooter =>
      'Scegli te stesso per portare i tuoi turni e i tuoi piccoli gruppi dalla vecchia versione a questo account. Altrimenti il vecchio te diventa un’altra persona che non ha ancora effettuato l’accesso.';

  @override
  String get moveCreate => 'Crea la chiesa e trasferisci';

  @override
  String moveDone(String church) {
    return '“$church” creata';
  }

  @override
  String get noAccount => 'Senza account';

  @override
  String noAccountCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count persone senza account',
      one: '1 persona senza account',
    );
    return '$_temp0';
  }

  @override
  String claimTitle(String church) {
    return 'Unirti a $church?';
  }

  @override
  String get claimBody => 'I tuoi turni di prima sono stati trasferiti in Martha, sit.';

  @override
  String claimByNameTitle(String name) {
    return 'Sei “$name” nei turni?';
  }

  @override
  String claimByNameBody(String name) {
    return 'Se sì, i turni di “$name” e i suoi culti diventano tuoi';
  }

  @override
  String claimSmallGroups(String groups) {
    return 'Piccoli gruppi: $groups';
  }

  @override
  String claimServe(String service, String duty) {
    return '$service: $duty';
  }

  @override
  String get claimByNameYes => 'Sono io';

  @override
  String get claimByNameNo => 'Non sono io';

  @override
  String claimByNameDone(String name) {
    return 'I turni di “$name” ora sono tuoi';
  }

  @override
  String get claimJoin => 'Unisciti';

  @override
  String get claimDecline => 'Non unirti';

  @override
  String get movedPasswordNote =>
      'Hai trasferito dalla vecchia versione? Crea un nuovo account con la stessa email. Se è un indirizzo Google, puoi anche accedere con Google.';

  @override
  String get pendingDelete => 'Elimina questa scheda';

  @override
  String pendingDeleteTitle(String name) {
    return 'Eliminare la scheda di “$name”?';
  }

  @override
  String get pendingDeleteBody => 'Non potrà più rivendicarla con l’email. Il suo nome resta nei turni.';

  @override
  String get pendingDeleted => 'Eliminata';

  @override
  String get pendingRenamed => 'Rinominata';

  @override
  String get claimAskEntry => 'Sei già nei turni?';

  @override
  String get claimAskPick => 'Quale sei tu?';

  @override
  String claimAskTitle(String name) {
    return 'Sei “$name”?';
  }

  @override
  String claimAskBody(String name) {
    return 'Quando un admin conferma, i turni di “$name” e i suoi culti diventano tuoi';
  }

  @override
  String get claimAskSend => 'Invia';

  @override
  String claimAskWaiting(String name) {
    return 'In attesa che un admin confermi che sei “$name”';
  }

  @override
  String claimAsksCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count persone dicono di essere nei turni',
      one: '1 persona dice di essere nei turni',
    );
    return '$_temp0';
  }

  @override
  String claimAskSays(String name) {
    return 'Dice di essere “$name”';
  }

  @override
  String get claimAskConfirm => 'Conferma';

  @override
  String claimAskConfirmLabel(String name) {
    return 'Conferma $name';
  }

  @override
  String claimAskDenyLabel(String name) {
    return 'Rifiuta $name';
  }

  @override
  String get claimAskDenied => 'Rifiutata';

  @override
  String get mergePending => 'Unisci a un membro del team senza account';

  @override
  String get mergePendingFooter => 'Se era già nei turni, unendo si recupera ciò che svolge';

  @override
  String get mergePendingPick => 'Scegli un membro del team senza account';

  @override
  String mergePendingTitle(String pending, String member) {
    return '$pending e $member sono la stessa persona?';
  }

  @override
  String mergePendingSameName(String name) {
    return 'Questi due $name sono la stessa persona?';
  }

  @override
  String get mergePendingBody => 'Una volta uniti, non si possono più separare';

  @override
  String get presetIdentities => 'Ruolo nella chiesa dopo l’ingresso';

  @override
  String mergePendingIdentities(String name, String identities, String member) {
    return 'I ruoli impostati in anticipo per $name ($identities) saranno aggiunti a $member';
  }

  @override
  String get mergePendingAction => 'Unisci';

  @override
  String get merged => 'Uniti';

  @override
  String get mergeSuggestion => 'Compare anche con questo nome, senza account';

  @override
  String mergeSuggestionLabel(String name) {
    return 'Unisci $name';
  }

  @override
  String get fundingTitle => 'Il sostegno di questo mese';

  @override
  String fundingProgress(String available, String target) {
    return '$available / $target';
  }

  @override
  String fundingBalanceShort(String amount) {
    return 'Finora mancano $amount';
  }

  @override
  String get fundingBalanceEven => 'Finora entrate e costi sono in pari';

  @override
  String fundingBalanceOver(String amount) {
    return 'Finora $amount in più';
  }

  @override
  String fundingBalanceOverMonths(String amount, int months) {
    String _temp0 = intl.Intl.pluralLogic(
      months,
      locale: localeName,
      other: 'altri $months mesi',
      one: '1 altro mese',
    );
    return 'Finora $amount in più, abbastanza per circa $_temp0';
  }

  @override
  String fundingCarried(String amount) {
    return 'Include $amount riportati dai mesi precedenti';
  }

  @override
  String get fundingCosts => 'Costi del server';

  @override
  String fundingTarget(String amount) {
    return 'Obiettivo mensile $amount';
  }

  @override
  String get fundingTargetUpdating => 'Aggiornamento dell’obiettivo mensile…';

  @override
  String get fundingCostsHeader => 'Costi';

  @override
  String get fundingCostsFooter =>
      'Aggiorna quando i prezzi cambiano. Inserisci quanto è stato pagato davvero. Le voci annuali sono ripartite in parti uguali sui mesi; una voce una tantum conta solo nel mese in cui è stata pagata, e se è pagata a fine mese puoi indicare il mese dopo. Nomi e importi sono pubblici nella pagina del sostegno.';

  @override
  String get supportRecords => 'Pagamenti di sostegno';

  @override
  String supportRecordsMonth(String month, int count) {
    return '$month: $count';
  }

  @override
  String get supportKindAll => 'Tutti';

  @override
  String get supportKindOnce => 'Una tantum';

  @override
  String get supportKindMonthly => 'Mensile';

  @override
  String get paidOnWeb => 'Sito web';

  @override
  String get supportRefunded => 'Rimborsato';

  @override
  String supportMonthSplit(String once, String monthly) {
    return 'Una tantum $once · Mensile $monthly';
  }

  @override
  String get supportRecordsNone => 'Ancora nessun pagamento di sostegno';

  @override
  String get fundingMonthsHeader => 'Ultimi mesi';

  @override
  String fundingMonthValue(String received, String target) {
    return '$received / $target';
  }

  @override
  String get costAdd => 'Aggiungi voce';

  @override
  String get costEdit => 'Voce di costo';

  @override
  String get costName => 'Nome';

  @override
  String get costAmount => 'Importo';

  @override
  String get costPerMonth => 'Mensile';

  @override
  String get costPerYear => 'Annuale';

  @override
  String get costPerOnce => 'Una tantum';

  @override
  String get costPaidMonth => 'Mese del pagamento (per esempio 2026-10)';

  @override
  String get costStartMonth => 'Conta dal mese (per esempio 2026-11; se vuoto è 2026-10)';

  @override
  String costValueOnce(String amount) {
    return '$amount · una tantum';
  }

  @override
  String costValueMonth(String amount) {
    return '$amount · al mese';
  }

  @override
  String costValueYear(String amount) {
    return '$amount · all’anno';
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
  String get fundingWhereItGoes => 'Dove va ogni mese';

  @override
  String get fundingYearlySplit => 'I costi annuali sono ripartiti sui mesi';

  @override
  String get fundingRatesBy => 'Tassi di cambio: Exchange Rate API';

  @override
  String get fundingSpent => 'Costi';

  @override
  String get fundingReceivedAll => 'Sostegno ricevuto';

  @override
  String get fundingDetailShort => 'Mancano';

  @override
  String get fundingDetailOver => 'In più';

  @override
  String get importAdvanced => 'Avanzate';

  @override
  String get importCopyPrompt => 'Copia il prompt per l’IA';

  @override
  String get importPromptCopied => 'Copiato. Invialo a un’IA insieme ai turni, poi incolla il JSON che ti risponde';

  @override
  String get importPhotoFormatError =>
      'Il risultato riconosciuto non è nel formato giusto. Riconosci di nuovo o usa il JSON avanzato.';

  @override
  String get importJsonSyntaxError => 'JSON non valido. Incolla l’intera risposta dell’IA.';

  @override
  String get importJsonEdit => 'Modifica JSON';

  @override
  String get importJsonArrayRequired => 'Inserisci un array JSON';

  @override
  String get importEditDate => 'Modifica la data';

  @override
  String get importEditDuty => 'Modifica il ruolo';

  @override
  String get importDutyLabel => 'Ruolo';

  @override
  String get importPeopleLines => 'Nomi';

  @override
  String get importAddEventAction => 'Aggiungi occasione';

  @override
  String get importEditEvent => 'Modifica occasione';

  @override
  String get importConflict => 'I turni sono cambiati. Controlla di nuovo le differenze prima di applicare.';

  @override
  String get importScopeChanged => 'La chiesa o l’account sono cambiati. Importa di nuovo.';

  @override
  String importRow(int number) {
    return 'Riga $number';
  }

  @override
  String get importDateLabel => 'Data';

  @override
  String get importDateMissing => 'Tocca per scegliere';

  @override
  String get importFixDuty => 'Correggi il ruolo';

  @override
  String get importPeopleArrayHint => 'people deve essere un array di nomi';

  @override
  String get importFixEvent => 'Correggi l’occasione';

  @override
  String importChangeDuty(String role, String before, String after) {
    return '$role: $before → $after';
  }

  @override
  String importRemoveEvent(String name) {
    return 'Rimuovi occasione: $name';
  }

  @override
  String importChangedColor(String before, String after) {
    return '$before → $after';
  }

  @override
  String get importNoChange => 'Nessuna modifica ai turni';

  @override
  String get importNoCandidate => 'Non trovato';

  @override
  String importCandidates(String names) {
    return 'Suggeriti: $names';
  }

  @override
  String get importNamesNoMatch => 'Nomi non ancora abbinati';

  @override
  String get importNamesMatched => 'Abbinati';

  @override
  String get importGuestsHeader => 'Non sono del team, solo il nome';

  @override
  String importFromPhoto(String name) {
    return 'Nei turni: “$name”';
  }

  @override
  String importAddStaffTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Aggiungi $count membri del team',
      one: 'Aggiungi 1 membro del team',
    );
    return '$_temp0';
  }

  @override
  String get importRepairSettings => 'Correggi le impostazioni della chiesa (facoltativo)';

  @override
  String get importNoSettingsChange => 'Questo non cambia i membri del team né le impostazioni della chiesa';

  @override
  String importAddConfiguredDuty(String role, String service) {
    return 'Aggiungi «$role» ai ruoli di $service';
  }

  @override
  String importAddCommonEvent(String name, String service) {
    return 'Aggiungi «$name» alle occasioni frequenti di $service';
  }

  @override
  String importNotCommonEvent(String name) {
    return 'Non è un’occasione frequente: $name';
  }

  @override
  String get importChangesHeader => 'Modifiche da applicare';

  @override
  String importSummaryAdd(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nuovi',
      one: '1 nuovo',
    );
    return '$_temp0';
  }

  @override
  String importSummaryChange(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count modificati',
      one: '1 modificato',
    );
    return '$_temp0';
  }

  @override
  String importSummaryReplace(String names) {
    return 'Sostituisce $names';
  }

  @override
  String get importBlankHeader => 'Ruoli vuoti nei turni';

  @override
  String importBlankNone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count giorni vuoti, non previsti',
      one: '1 giorno vuoto, non previsto',
    );
    return '$_temp0';
  }

  @override
  String importBlankSome(int scheduled, int off) {
    return '$scheduled da definire, $off non previsti';
  }

  @override
  String importBlankAll(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count giorni da definire',
      one: '1 giorno da definire',
    );
    return '$_temp0';
  }

  @override
  String importBlankDays(String role) {
    return '$role: giorni vuoti';
  }

  @override
  String importBlankHint(String role) {
    return 'Seleziona i giorni in cui serve $role';
  }

  @override
  String get importBlankOff => 'Non previsto';

  @override
  String importSummaryDrop(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count non previsti',
      one: '1 non previsto',
    );
    return '$_temp0';
  }

  @override
  String importOffMovedRow(String day) {
    return 'Incontro spostato al $day';
  }

  @override
  String importOffRead(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Letti $count nomi',
      one: 'Letto 1 nome',
    );
    return '$_temp0';
  }

  @override
  String get importKeepOriginal => 'Mantieni l’attuale';

  @override
  String importKeepToggleLabel(String name) {
    return 'Applica le modifiche a $name';
  }

  @override
  String importRequiredField(String field) {
    return 'Inserisci $field';
  }

  @override
  String get importColor => 'Colore';

  @override
  String get importIssueRowObject => 'Ogni riga deve avere una data e dei ruoli';

  @override
  String get importIssueRowFields => 'Una riga può contenere solo data, ruoli e occasioni';

  @override
  String get importIssueDate => 'Inserisci una data valida, ad esempio 2026-12-06';

  @override
  String get importIssueDuplicateDate => 'Data duplicata. Uniscile in una sola riga.';

  @override
  String get importIssueDutiesArray => 'I ruoli devono essere un elenco tra [ ]';

  @override
  String importIssueDutyFields(int index) {
    return 'Ruolo $index: sono ammessi solo il nome del ruolo e le persone';
  }

  @override
  String importIssueRole(int index) {
    return 'Ruolo $index: serve un nome che nessun altro ruolo usa';
  }

  @override
  String importIssuePeopleArray(int index) {
    return 'Ruolo $index: i nomi devono essere un elenco senza nomi vuoti; usa [] se nessuno è di turno';
  }

  @override
  String importIssueDuplicatePeople(int index) {
    return 'Ruolo $index: c’è un nome ripetuto';
  }

  @override
  String get importIssueEventsArray => 'Le occasioni devono essere un elenco tra [ ]';

  @override
  String importIssueEventObject(int index) {
    return 'Occasione $index: servono un nome e un colore';
  }

  @override
  String importIssueEventName(int index) {
    return 'Occasione $index: serve un nome che nessun’altra occasione usa';
  }

  @override
  String importIssueEventColor(int index) {
    return 'Scegli un colore per l’occasione $index';
  }

  @override
  String get appRunningVersion => 'Versione attuale';

  @override
  String appVersionWithFix(String version, int patch) {
    return '$version · correzione $patch';
  }

  @override
  String get appVersionDevelopment => 'Build di sviluppo (nessuna release)';

  @override
  String get updateRequiredTitle => 'Aggiorna Martha, sit';

  @override
  String get updateRequiredBody => 'Questa versione è troppo vecchia. Aggiornala per continuare a usare l’app.';

  @override
  String updateRequiredOpen(String store) {
    return 'Aggiorna su $store';
  }

  @override
  String get updateRequiredWebBody => 'Questa versione è troppo vecchia. Ricarica per continuare a usare l’app.';

  @override
  String get updateRequiredWebReload => 'Ricarica';

  @override
  String get appUpdateCheck => 'Cerca aggiornamenti';

  @override
  String get appUpdateChecking => 'Controllo in corso…';

  @override
  String get appUpdateApply => 'Ricarica';

  @override
  String get appUpdateApplying => 'Aggiornamento in corso…';

  @override
  String get saving => 'Salvataggio in corso…';

  @override
  String get notSaved => 'Non salvato';

  @override
  String get appUpdateCurrent => 'Hai l’ultima versione';

  @override
  String get appUpdateReady => 'È disponibile una nuova versione';

  @override
  String get appUpdateFinishEditing => 'Hai modifiche non salvate. Salvale, poi aggiorna.';

  @override
  String get appUpdateFinishEditingNote => 'Prima salva ciò che stai modificando';

  @override
  String get appUpdateFailed => 'Impossibile aggiornare. Controlla la connessione e riprova.';

  @override
  String get appUpdateScopeChanged => 'L’account o la chiesa sono cambiati. Cerca di nuovo gli aggiornamenti.';

  @override
  String get appUpdateCheckFirst => 'Prima cerca gli aggiornamenti';

  @override
  String get rosterShowMore => 'Mostra altro';

  @override
  String get rosterShowPrevious => 'Turni precedenti';

  @override
  String get rosterNoEarlier => 'Nessun turno precedente';

  @override
  String get pickerGuestNames => 'Inseriti in precedenza';

  @override
  String get serviceSettingsSaved => 'Culto aggiornato';

  @override
  String get serviceSyncOriginalEvent => 'Occasione originale';

  @override
  String get serviceSyncOriginalDuty => 'Ruolo originale';

  @override
  String serviceFutureSyncTitle(String from, String to) {
    return 'Sincronizza “$from” con “$to”';
  }

  @override
  String serviceFutureSyncSaved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Sincronizzati $count turni futuri',
      one: 'Sincronizzato 1 turno futuro',
    );
    return '$_temp0';
  }

  @override
  String get serviceSyncFutureRosters => 'Sincronizza i turni futuri';

  @override
  String get rosterFutureChangesNone => 'Nessun turno futuro da modificare';

  @override
  String get rosterFutureChangesFooter => 'Vengono modificati solo i turni salvati da domani in poi';

  @override
  String get rosterFutureChangesConflict => 'Esiste già una voce con lo stesso nome. Modificala prima.';

  @override
  String get rosterApplyFutureChanges => 'Applica le modifiche';

  @override
  String get rosterRemoveFutureGuest => 'Non nelle date successive';

  @override
  String rosterRemoveFutureGuestTitle(String name) {
    return 'Togli “$name” dalle date successive';
  }

  @override
  String rosterFutureGuestRemoved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tolto da $count date',
      one: 'Tolto da 1 data',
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
  String get errConflict => 'Un altro membro del team ha appena cambiato questo. Ricarica e rifai la modifica.';

  @override
  String get errOfflineReadOnly => 'Sei offline. Connettiti per salvare le modifiche.';

  @override
  String get errTooManyChanges =>
      'Puoi modificare al massimo 500 turni alla volta. Fai le modifiche a gruppi più piccoli.';

  @override
  String get errTooManyLedDuties =>
      'Hai raggiunto il limite di ciò che puoi guidare. Non puoi aggiungere un altro servizio.';

  @override
  String get errDutyHasLead => 'Questo servizio ha già un responsabile.';

  @override
  String get undoDone => 'Annullato';

  @override
  String get undoFailed => 'Impossibile annullare. Riprova.';

  @override
  String get offlineReadOnlyBanner => 'Offline. Vedi l’ultimo contenuto caricato. Connettiti per salvare le modifiche.';

  @override
  String get calendarCached => 'Vedi l’ultimo contenuto caricato';

  @override
  String calendarReadAt(String time) {
    return 'Aggiornato alle $time';
  }

  @override
  String get calDescription => 'Dettagli dell’evento';

  @override
  String get calDuplicate => 'Duplica evento';

  @override
  String get calPastEvents => 'Eventi passati';

  @override
  String get homeUpcomingEvents => 'Prossimi eventi';

  @override
  String get homeServicesViewAll => 'Mostra tutti';

  @override
  String get allServicesTitle => 'Tutti i culti';

  @override
  String get linkErrNotToday => 'La fonte non ha ancora pubblicato il contenuto di oggi';

  @override
  String linkSourceToday(String reason) {
    return 'Il contenuto di oggi non è stato aggiornato: $reason';
  }

  @override
  String get linkSourceRetry => 'Aggiorna ora';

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
    return '$name (tu)';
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
  String get churchStatus => 'Stato';

  @override
  String get timeZone => 'Fuso orario';

  @override
  String timeZoneChangeTitle(String city) {
    return 'Passare all’ora di $city?';
  }

  @override
  String get timeZoneChangeBody =>
      'Gli orari degli eventi verranno mostrati nel nuovo fuso orario. Le date dei turni restano le stesse.';

  @override
  String timeZoneChange(String city) {
    return 'Passa all’ora di $city';
  }

  @override
  String churchLocalTime(String city) {
    return 'Ora locale della chiesa ($city)';
  }

  @override
  String calendarTimeZoneDiffers(String zone, String city) {
    return 'Questo calendario è impostato su $zone, non sul fuso orario della chiesa ($city). Gli orari del calendario seguono il fuso orario della chiesa.';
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
  String get citySeoul => 'Seul';

  @override
  String get cityTaipei => 'Taipei';

  @override
  String get cityHongKong => 'Hong Kong';

  @override
  String get citySingapore => 'Singapore';

  @override
  String get cityKualaLumpur => 'Kuala Lumpur';

  @override
  String get cityLondon => 'Londra';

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
  String get cityJakarta => 'Giacarta';

  @override
  String get cityBerlin => 'Berlino';

  @override
  String get cityParis => 'Parigi';

  @override
  String get cityPhoenix => 'Phoenix';

  @override
  String get cityHonolulu => 'Honolulu';

  @override
  String get cityGuam => 'Guam';

  @override
  String get cityBeijing => 'Pechino';

  @override
  String get cityManila => 'Manila';

  @override
  String get cityPerth => 'Perth';

  @override
  String get citySaoPaulo => 'San Paolo';

  @override
  String get cityRome => 'Roma';

  @override
  String get cityMadrid => 'Madrid';

  @override
  String get cityLisbon => 'Lisbona';

  @override
  String get cityBuenosAires => 'Buenos Aires';

  @override
  String get signInMethods => 'Metodi di accesso';

  @override
  String get signInMethodPassword => 'Email e password';

  @override
  String get linkGoogle => 'Collega un account Google';

  @override
  String get linkedGoogle => 'Account Google collegato';

  @override
  String get linkApple => 'Collega un account Apple';

  @override
  String get linkedApple => 'Account Apple collegato';

  @override
  String get unlink => 'Scollega';

  @override
  String unlinkTitle(String method) {
    return 'Scollegare $method?';
  }

  @override
  String unlinkBody(String email) {
    return 'Non potrai più accedere a questo account con $email';
  }

  @override
  String get errCredentialInUse =>
      'Quell’account ha già un suo account Martha, sit. Per collegarlo, accedi con quell’account ed elimina prima quello.';

  @override
  String get onlineRefundHeader => 'Rimborsi del sostegno online';

  @override
  String get onlineRefundFooter =>
      'Dopo aver rimborsato un pagamento nel back office di ECPay, inserisci il suo numero d’ordine del commerciante per toglierlo dai costi del server';

  @override
  String get onlineRefundAdd => 'Togli un rimborso';

  @override
  String get onlineRefundOrderNo => 'Numero d’ordine del commerciante (MerchantTradeNo)';

  @override
  String get onlineRefundApply => 'Togli';

  @override
  String onlineRefunded(String month, String amount) {
    return 'Tolti $amount da $month';
  }

  @override
  String get onlineRefundNotFound =>
      'Nessun pagamento di sostegno online ha questo numero d’ordine. Controllalo nel back office di ECPay.';

  @override
  String get photoAiTitle => 'Leggi i turni con l’IA';

  @override
  String get photoAiBody =>
      'I turni e l’elenco del team della tua chiesa vengono inviati a Gemini di Google per essere letti. Google non li usa per addestrare l’IA.';

  @override
  String get photoAiAgree => 'Accetta e continua';

  @override
  String onlineRefundAlready(String month) {
    return 'Questo è già stato tolto da $month';
  }

  @override
  String get identitySmallGroupLead => 'Responsabile del piccolo gruppo';

  @override
  String identitySmallGroupLeadOf(String group) {
    return 'Responsabile del piccolo gruppo $group';
  }

  @override
  String canSmallGroupLead(String group) {
    return 'Gestisce gli eventi di $group, compila le presenze e aggiunge o rimuove i membri del suo team';
  }

  @override
  String get smallGroups => 'Piccoli gruppi';

  @override
  String get addSmallGroup => 'Aggiungi un piccolo gruppo';

  @override
  String get smallGroupName => 'Nome del piccolo gruppo';

  @override
  String smallGroupOfService(String service) {
    return 'Un piccolo gruppo di $service';
  }

  @override
  String get smallGroupMeets => 'Si incontra';

  @override
  String get meetsNotSet => 'Non impostato';

  @override
  String meetsWeekly(String weekday) {
    return '$weekday, ogni settimana';
  }

  @override
  String meetsBiweekly(String weekday) {
    return '$weekday, a settimane alterne';
  }

  @override
  String get meetsEveryWeek => 'Ogni settimana';

  @override
  String get meetsEveryOtherWeek => 'Ogni due settimane';

  @override
  String get meetsEveryMonth => 'Ogni mese';

  @override
  String meetsMonthly(String weeks, String weekday) {
    return 'Ogni mese: $weekday, settimane $weeks';
  }

  @override
  String meetsWeekOfMonth(int n, String weekday) {
    return '$weekday, settimana $n';
  }

  @override
  String get serviceStartWeek => 'A partire da';

  @override
  String get thisWeek => 'Questa settimana';

  @override
  String get nextWeek => 'Settimana prossima';

  @override
  String get weekAfterNext => 'Fra due settimane';

  @override
  String get nextMeeting => 'Prossimo incontro';

  @override
  String get assignSmallGroupLead => 'Assegna un responsabile';

  @override
  String get smallGroupLeadUnassigned => 'Nessuno';

  @override
  String get deleteSmallGroup => 'Elimina il piccolo gruppo';

  @override
  String deleteSmallGroupTitle(String name) {
    return 'Eliminare “$name”?';
  }

  @override
  String smallGroupDeleted(String name) {
    return 'Eliminato “$name”';
  }

  @override
  String get attendance => 'Presenze';

  @override
  String get attendanceSub => 'A chi le compila arriva un promemoria alle 21 del giorno stesso';

  @override
  String get attendanceHeader => 'Presenze';

  @override
  String attendanceCount(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString persone',
      one: '1 persona',
    );
    return '$_temp0';
  }

  @override
  String get attendanceMissing => 'Non compilate';

  @override
  String get attendanceNone => 'Nessun incontro';

  @override
  String get attendanceFill => 'Compila le presenze';

  @override
  String get attendanceCountField => 'Quanti sono venuti';

  @override
  String get attendanceNote => 'Nota';

  @override
  String get attendanceNewcomersField => 'Nuovi arrivati';

  @override
  String get attendanceDecisionsField => 'Decisioni';

  @override
  String attendanceNewcomers(int count) {
    return 'Nuovi arrivati $count';
  }

  @override
  String attendanceDecisions(int count) {
    return 'Decisioni $count';
  }

  @override
  String get attendanceExtrasOver => 'Non può superare il numero dei presenti';

  @override
  String attendanceNoDuty(String duties) {
    return 'Nessuno in $duties quel giorno';
  }

  @override
  String get attendanceNoMeeting => 'Nessun incontro';

  @override
  String get attendanceNoDays => 'Ancora nessun incontro da compilare';

  @override
  String get attendanceNoMeets => 'Ancora nessun orario di incontro impostato';

  @override
  String get attendanceOtherDay => 'Compila un’altra data';

  @override
  String get attendanceOff => 'Disattivate';

  @override
  String get fill => 'Compila';

  @override
  String get attendanceListedOnDay => 'Gli incontri compaiono qui il giorno stesso';

  @override
  String get attendanceSetFillers => 'Scegli chi segnala';

  @override
  String attendanceOverviewMissing(int count) {
    return '$count ancora da compilare';
  }

  @override
  String get attendanceOverviewDone => 'Tutte compilate';

  @override
  String get attendanceTodayWaiting => 'Quelle di oggi non sono ancora compilate';

  @override
  String get attendanceRemind => 'Ricorda';

  @override
  String get attendanceExport => 'Esporta';

  @override
  String get attendanceCsvFile => 'Presenze.csv';

  @override
  String get attendanceCsvGroup => 'Incontro';

  @override
  String get attendanceCsvCount => 'Presenze';

  @override
  String get attendanceCsvNote => 'Nota';

  @override
  String get rosterTable => 'Tabella';

  @override
  String get planWholeTable => 'Vedi tutti i turni';

  @override
  String get serveCountsTitle => 'Volte di servizio';

  @override
  String serveCountsMonths(String from, String to) {
    return '$from–$to';
  }

  @override
  String get serveCountsAll => 'Tutti i culti e gli eventi';

  @override
  String serveCountsDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days giorni',
      one: '1 giorno',
    );
    return '$_temp0';
  }

  @override
  String serveCountsWeeks(int weeks) {
    return '$weeks settimane di fila';
  }

  @override
  String serveCountsTwice(int duties, int days, String more) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days giorni',
      one: '1 giorno',
    );
    String _temp1 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days giorni',
      one: '1 giorno',
    );
    String _temp2 = intl.Intl.selectLogic(
      more,
      {
        'true': '$duties ruoli, 2 o più in $_temp0',
        'other': '$duties ruoli, 2 in $_temp1',
      },
    );
    return '$_temp2';
  }

  @override
  String serveCountsBoth(String weeks, String twice) {
    return '$weeks · $twice';
  }

  @override
  String get serveCountsNone => 'Ancora nessuno assegnato';

  @override
  String get attendanceRemindSent => 'Promemoria inviato';

  @override
  String attendanceRemindNobody(String names) {
    return 'Nessuno può ricevere il promemoria per $names';
  }

  @override
  String get attendanceRemindNoOne => 'Nessuno può ricevere il promemoria';

  @override
  String attendanceRemindSomeNobody(String names) {
    return 'Promemoria inviato\nNessuno può ricevere il promemoria per $names';
  }

  @override
  String attendanceInfoLabel(String name) {
    return 'Impostazioni di segnalazione di $name';
  }

  @override
  String get attendanceRemindSetup => 'Impostazioni';

  @override
  String get attendanceTogether => 'Si è incontrato insieme a';

  @override
  String attendanceWith(String name) {
    return 'Con $name';
  }

  @override
  String attendanceOf(String name) {
    return 'Presenze di $name';
  }

  @override
  String get attendanceFillers => 'Segnalate da';

  @override
  String get ministryAttendanceFillers => 'Chi segnala le presenze';

  @override
  String get gatherings => 'Altri incontri';

  @override
  String get addGathering => 'Aggiungi un incontro';

  @override
  String get gatheringName => 'Nome';

  @override
  String get deleteGathering => 'Elimina questo incontro';

  @override
  String gatheringDeleted(String name) {
    return 'Eliminato “$name”';
  }

  @override
  String get attendancePrevWeek => 'Settimana precedente';

  @override
  String get attendanceNextWeek => 'Settimana successiva';

  @override
  String get errRemindedToday => 'Promemoria già inviato oggi';

  @override
  String get errCoverAway => 'Quella persona non può essere di turno quel giorno. Chiedi a qualcun altro.';

  @override
  String get errTogetherFilled => 'Un gruppo che hai scelto ha già compilato le presenze di quel giorno';

  @override
  String get notifAttendance => 'Promemoria delle presenze';

  @override
  String get notifAttendanceSub => 'Alle 21 del giorno dell’incontro e il giorno dopo, se nessuno le ha compilate';

  @override
  String get churchEntryCanAsk => 'Chiedi di unirti e, quando un admin accetta, sei dentro.';

  @override
  String get askToJoin => 'Chiedi di unirti';

  @override
  String askToJoinTitle(String church) {
    return 'Chiedi di unirti a $church';
  }

  @override
  String get joinNoteLabel => 'Nota per l’admin (facoltativa)';

  @override
  String get joinNoteHint => 'ad es. Sono Marco, del gruppo di lode';

  @override
  String get joinRequestSent => 'Richiesta inviata';

  @override
  String get joinRequestPending => 'Richiesta inviata. Ti unirai quando un admin la accetta.';

  @override
  String welcomeAskedToJoin(String church) {
    return 'Hai chiesto di unirti a $church. In attesa di un admin.';
  }

  @override
  String get withdrawJoinRequest => 'Annulla la richiesta';

  @override
  String get joinRequestWithdrawn => 'Richiesta annullata';

  @override
  String get joinRequestRejected => 'Questa richiesta non è stata accettata. Contatta direttamente la chiesa.';

  @override
  String get askAgain => 'Chiedi di nuovo';

  @override
  String get joinVerifyFirst => 'Verifica la tua email per chiedere di unirti';

  @override
  String joinRequestsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count persone hanno chiesto di unirsi',
      one: '1 persona ha chiesto di unirsi',
    );
    return '$_temp0';
  }

  @override
  String joinRequestAskedOn(String date) {
    return 'Richiesta il $date';
  }

  @override
  String get allowJoin => 'Accetta';

  @override
  String get declineJoin => 'Rifiuta';

  @override
  String allowJoinLabel(String name) {
    return 'Accetta $name';
  }

  @override
  String declineJoinLabel(String name) {
    return 'Rifiuta la richiesta di $name';
  }

  @override
  String joinAllowedToast(String name) {
    return '$name si è unito';
  }

  @override
  String joinDeclinedToast(String name) {
    return 'Richiesta di $name rifiutata';
  }

  @override
  String get errRequestsClosed =>
      'Questa chiesa non accetta richieste di adesione. Chiedi un link d’invito a un admin.';

  @override
  String get errRequestGone => 'Questa richiesta è stata annullata o è scaduta';

  @override
  String get takesJoinRequests => 'Richieste di adesione';

  @override
  String get takesJoinRequestsFooter => 'Chiunque abbia questo link può chiedere e si unisce quando un admin accetta';

  @override
  String get joinRequestLink => 'Link per chiedere di unirsi';

  @override
  String get joinRequestLinkCopied => 'Link copiato';

  @override
  String get notifJoinRequest => 'Richieste di adesione';

  @override
  String get notifJoinRequestSub => 'Quando qualcuno chiede di unirsi alla chiesa';

  @override
  String get notifListEmpty => 'Nessuna notifica negli ultimi 30 giorni';

  @override
  String get notifRead => 'Letto';

  @override
  String get notifMarkAllRead => 'Segna tutto come letto';

  @override
  String get notifDeleteAll => 'Elimina tutto';

  @override
  String get notifSettings => 'Impostazioni delle notifiche';

  @override
  String get notifUnread => 'Da leggere';

  @override
  String get notifUnreadLabel => 'Notifiche, alcune da leggere';

  @override
  String get notifJustNow => 'Adesso';

  @override
  String notifMinutesAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minuti fa',
      one: '1 minuto fa',
    );
    return '$_temp0';
  }

  @override
  String notifHoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ore fa',
      one: '1 ora fa',
    );
    return '$_temp0';
  }

  @override
  String get planWeeksAction => 'Modifica';

  @override
  String get planWeeksTitle => 'Pianifica i turni';

  @override
  String get planShowPreviousMonth => 'Mostra il mese precedente';

  @override
  String planWeeksTitleOne(String duty) {
    return 'Pianifica $duty';
  }

  @override
  String planNotifyAsk(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Avvisare $count persone?',
      one: 'Avvisare 1 persona?',
    );
    return '$_temp0';
  }

  @override
  String planNotifyOff(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count persone non hanno attivato le notifiche',
      one: '1 persona non ha attivato le notifiche',
    );
    return '$_temp0';
  }

  @override
  String get planNotifyNow => 'Avvisa';

  @override
  String planNotifyAction(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Avvisa $count persone',
      one: 'Avvisa 1 persona',
    );
    return '$_temp0';
  }

  @override
  String planUndoTip(String shortcut) {
    return 'Annulla ($shortcut)';
  }

  @override
  String planNotified(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Avvisate $count persone',
      one: 'Avvisata 1 persona',
    );
    return '$_temp0';
  }

  @override
  String planNotifiedLater(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count persone verranno avvisate alle 7',
      one: '1 persona verrà avvisata alle 7',
    );
    return '$_temp0';
  }

  @override
  String planOpenDay(String day) {
    return 'Apri $day';
  }

  @override
  String pickerMonthCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Di turno ancora $count volte questo mese',
      one: 'Di turno ancora 1 volta questo mese',
    );
    return '$_temp0';
  }

  @override
  String pickerWeeksRunning(int count) {
    return 'Di turno in ognuna delle ultime $count settimane';
  }

  @override
  String pickerNotFilled(String names) {
    return '$names non hanno ancora indicato i giorni in cui non possono';
  }

  @override
  String planEmptyCells(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count vuoti',
      one: '1 vuoto',
    );
    return '$_temp0';
  }

  @override
  String pickerSameDay(String what) {
    return 'Stesso giorno: $what';
  }

  @override
  String planDutiesThatDay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ruoli in questo giorno',
      one: '1 ruolo in questo giorno',
    );
    return '$_temp0';
  }

  @override
  String pickerSameService(String duties) {
    return 'Anche qui: $duties';
  }

  @override
  String gettingStartedAs(String identity) {
    return 'Per iniziare · $identity';
  }

  @override
  String get gettingStartedArrange => 'Pianifica i turni';

  @override
  String get gettingStartedArrangeBody => 'Pianifica più settimane, poi avvisa il team una volta sola';

  @override
  String get gettingStartedArrangeByName => 'Scrivi i nomi, anche prima che il tuo team si sia unito';

  @override
  String gettingStartedAddStaff(String group) {
    return 'Aggiungi membri del team a $group';
  }

  @override
  String gettingStartedPlan(String service) {
    return 'Pianifica i turni di $service';
  }

  @override
  String gettingStartedMeets(String group) {
    return 'Imposta quando si incontra $group';
  }

  @override
  String get gettingStartedAddStaffAny => 'Aggiungi membri del team a un culto';

  @override
  String get gettingStartedSmallGroups => 'Crea i piccoli gruppi';

  @override
  String get gettingStartedSmallGroupsBody =>
      'Facoltativo · i responsabili aggiungono i propri membri e segnalano le presenze';

  @override
  String get gettingStartedLogoBody => 'Facoltativo · compare nella pagina d’invito e nella home';

  @override
  String get gettingStartedInviteWaiting => 'Invito inviato, in attesa che il tuo team si unisca';

  @override
  String get gettingStartedDone => 'Fatto';

  @override
  String gettingStartedNext(String step) {
    return 'Prossimo passo: $step';
  }

  @override
  String get gettingStartedHide => 'Non mostrare più';

  @override
  String get guides => 'Guide';

  @override
  String get howToUse => 'Come si usa';

  @override
  String get discardChangesTitle => 'Scartare le modifiche?';

  @override
  String get discardChanges => 'Scarta le modifiche';

  @override
  String get keepEditing => 'Continua a modificare';

  @override
  String get ministryEvents => 'Eventi';

  @override
  String get addAnotherLead => 'Aggiungi un altro responsabile';

  @override
  String get unavailableTitle => 'Giorni in cui non posso';

  @override
  String get phoneCalendar => 'Aggiungi i miei turni al calendario';

  @override
  String get phoneCalendarIphone => 'Aggiungi al Calendario di iPhone';

  @override
  String get phoneCalendarMac => 'Aggiungi al Calendario del Mac';

  @override
  String get phoneCalendarGoogle => 'Usa Google Calendar';

  @override
  String get phoneCalendarFooter => 'Le modifiche ai turni compaiono anche qui, ma non subito';

  @override
  String get phoneCalendarReset => 'Reimposta link';

  @override
  String get phoneCalendarResetFooter => 'Chi ha il link può vedere i tuoi turni: non condividerlo';

  @override
  String get phoneCalendarResetTitle => 'Reimpostare il link?';

  @override
  String get phoneCalendarResetMessage =>
      'Il vecchio link non funzionerà più e dovrai aggiungere di nuovo il calendario';

  @override
  String get phoneCalendarResetAction => 'Reimposta';

  @override
  String get phoneCalendarResetDone => 'Link reimpostato';

  @override
  String get linkCopied => 'Link copiato';

  @override
  String get phoneCalendarStepSend => 'Invia il link al computer';

  @override
  String get phoneCalendarStepOpen => 'Apri Google Calendar sul computer';

  @override
  String get phoneCalendarStepAdd => 'A sinistra, accanto ad «Altri calendari», fai clic su +, poi su «Da URL»';

  @override
  String get phoneCalendarStepPaste => 'Incolla il link e fai clic su «Aggiungi calendario»';

  @override
  String get phoneCalendarGoogleFooter =>
      'Non si può aggiungere dall\'app Google Calendar: serve un computer. Una volta aggiunto, lo vedi anche sul telefono. Anche le modifiche ai turni compaiono, ma non subito.';

  @override
  String get memberUnavailable => 'Giorni in cui non può';

  @override
  String get unavailableHint =>
      'Tocca un giorno per segnarlo, oppure trascina su più giorni. Li vede solo chi pianifica i turni.';

  @override
  String get unavailableMarked => 'Giorni in cui non posso';

  @override
  String get unavailableNote => 'Motivo';

  @override
  String get unavailableNoteHint => 'Facoltativo, ad es. in viaggio';

  @override
  String get unavailableNoteFooter =>
      'Il motivo è facoltativo; chi pianifica i turni lo vede quando sceglie le persone';

  @override
  String get unavailableAddNote => 'Aggiungi un motivo';

  @override
  String get unavailableAddNoteAndCan => 'Aggiungi motivo o ruoli possibili';

  @override
  String get unavailableCanDay => 'Ancora disponibile quel giorno per';

  @override
  String get unavailableCanDays => 'Ancora disponibile quei giorni per';

  @override
  String unavailableCanDo(String duties) {
    return 'Ancora disponibile per: $duties';
  }

  @override
  String unavailableNoteCanDo(String note, String duties) {
    return '$note · Ancora disponibile per: $duties';
  }

  @override
  String get pickerCanDo => 'Disponibile per questo ruolo';

  @override
  String pickerCanDoBecause(String note) {
    return '$note · Disponibile per questo ruolo';
  }

  @override
  String unavailableOverviewCan(String duties) {
    return 'ancora disponibile per $duties';
  }

  @override
  String unavailableOverviewCanOn(String day, String duties) {
    return '$day: ancora disponibile per $duties';
  }

  @override
  String unavailableOverviewCanWrap(String text) {
    return ' ($text)';
  }

  @override
  String get unavailableServing => 'Sei già di turno in questi giorni';

  @override
  String get unavailableServingFooter => 'Chi pianifica vedrà che non puoi esserci';

  @override
  String unavailableServedTitle(String day, String duties) {
    return 'Sei di turno $day\n$duties';
  }

  @override
  String get unavailableServedMessage => 'Se non puoi esserci, trova prima un sostituto o uno scambio.';

  @override
  String unavailableDayServing(String day, String duties) {
    return '$day, sei di turno: $duties';
  }

  @override
  String get pickerUnavailable => 'Non può quel giorno';

  @override
  String pickerUnavailableBecause(String note) {
    return 'Non può quel giorno: $note';
  }

  @override
  String swapAway(String name, String day) {
    return '$name non può $day';
  }

  @override
  String swapAwayBecause(String name, String day, String note) {
    return '$name non può $day: $note';
  }

  @override
  String swapNotDone(String why) {
    return '$why, impossibile scambiare';
  }

  @override
  String dutyUpdatedUnavailable(String duty, String names) {
    return 'Aggiornato $duty · $names non può quel giorno';
  }

  @override
  String get planAskUnavailable => 'Chiedi i giorni in cui non possono';

  @override
  String rosterImageTitle(String service, String month) {
    return '$service · $month';
  }

  @override
  String rosterImageChanges(String date, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count modifiche',
      one: '1 modifica',
    );
    return '$_temp0 dalla condivisione del $date';
  }

  @override
  String rosterImageUpdated(String date) {
    return 'Aggiornato dalla condivisione del $date';
  }

  @override
  String rosterImageMarkChanges(String date) {
    return 'Evidenzia le modifiche dal $date';
  }

  @override
  String get share => 'Condividi';

  @override
  String get planAskWhich => 'Per quali mesi chiedere?';

  @override
  String get planAskPick => 'Tocca il primo e l’ultimo mese';

  @override
  String get planMonthArranged => 'Pianificato';

  @override
  String get planAskStart => 'Inizio';

  @override
  String get planAskEnd => 'Fine';

  @override
  String planAskNotifyMonths(String months) {
    return 'Chiedi per $months';
  }

  @override
  String planAskConfirm(int count, String months) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Chiedere a $count membri del team i giorni in cui non possono, per $months?',
      one: 'Chiedere a 1 membro del team i giorni in cui non può, per $months?',
    );
    return '$_temp0';
  }

  @override
  String planAskMonths(String from, String to) {
    return '$from–$to';
  }

  @override
  String get planAskSend => 'Chiedi';

  @override
  String get homeUnavailableAsked => 'Segna i giorni in cui non puoi';

  @override
  String unavailableSendMonth(String month) {
    return 'Invia $month';
  }

  @override
  String unavailableMonthAllFree(String month) {
    return 'Posso servire tutto $month';
  }

  @override
  String unavailableMonthSent(String month) {
    return '$month inviato';
  }

  @override
  String unavailableMonthsLeft(String months) {
    return 'Ancora da inviare: $months';
  }

  @override
  String unavailableHomeLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ancora $count mesi da inviare',
      one: 'Ancora 1 mese da inviare',
    );
    return '$_temp0';
  }

  @override
  String get unavailableSent => 'Inviato';

  @override
  String unavailableAskedMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Compila questi $count mesi',
      one: 'Compila questo mese',
    );
    return '$_temp0';
  }

  @override
  String get unavailableSendNote => 'Compila ciò che sai. Potrai cambiarlo dopo l’invio.';

  @override
  String planAskRound(String months, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$months · $count devono ancora rispondere',
      one: '$months · 1 deve ancora rispondere',
    );
    return '$_temp0';
  }

  @override
  String planAskRoundDone(String months) {
    return '$months · Hanno risposto tutti';
  }

  @override
  String planAskRoundTitle(String months) {
    return 'Giorni in cui non possono, $months';
  }

  @override
  String planAskWaiting(int count) {
    return 'Da rispondere · $count';
  }

  @override
  String planAskFilledHeader(int count) {
    return 'Hanno risposto · $count';
  }

  @override
  String planAskDaysOff(String days) {
    return 'Non può $days';
  }

  @override
  String get unavailableOverviewTitle => 'Giorni in cui le persone non possono';

  @override
  String unavailableOverviewOff(int count) {
    return 'Non possono in certi giorni · $count';
  }

  @override
  String unavailableOverviewNoAccount(int count) {
    return 'Senza account · $count';
  }

  @override
  String get unavailableChanged => 'Qualcuno li ha appena cambiati. Mostro i più recenti.';

  @override
  String get unavailableHintFor => 'Tocca un giorno per segnarlo, oppure trascina su più giorni.';

  @override
  String unavailableOverviewFree(int count) {
    return 'Liberi ogni giorno · $count';
  }

  @override
  String planAskDaysOffBecause(String days, String note) {
    return 'Non può servire $days: $note';
  }

  @override
  String planAskPartly(String month) {
    return 'Inviato fino a $month';
  }

  @override
  String planAskPartlyDaysOff(String month, String days) {
    return 'Inviato fino a $month · Non può $days';
  }

  @override
  String planAskDayWeekday(String date, String weekday) {
    return '$weekday, $date';
  }

  @override
  String get planAskAllFree => 'Libero ogni giorno';

  @override
  String planAskRemind(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ricorda a queste $count',
      one: 'Ricorda a 1 persona',
    );
    return '$_temp0';
  }

  @override
  String get notifSwap => 'Sostituzioni e scambi';

  @override
  String get notifSwapSub => 'Sostituzioni, scambi e giorni in cui non puoi';

  @override
  String get notifEvent => 'Eventi';

  @override
  String get notifEventSub => 'Quando un evento viene aggiunto o annullato';

  @override
  String get notifNightHold => 'Le notifiche dopo le 22 vengono inviate alle 7 del giorno dopo';

  @override
  String get swapMenu => 'Trova un sostituto o uno scambio';

  @override
  String get myDutyHere => 'Sei di turno';

  @override
  String get swapAskCover => 'Non posso esserci';

  @override
  String get swapAskCoverSub =>
      'Arriva ai membri del team in elenco che sono liberi quel giorno; il primo che dice “Ci penso io” lo prende';

  @override
  String get swapAskSwap => 'Scambia con un’altra settimana';

  @override
  String get swapAskSwapSub => 'Scegli un giorno e la persona di turno; lo scambio avviene quando accetta';

  @override
  String get swapAskAnyone => 'Chiedi a chiunque sia libero';

  @override
  String get swapAskOne => 'Chiedi a una persona';

  @override
  String get swapAskOneSub => 'Scegli una persona a cui chiedere; è suo quando dice “Ci penso io”';

  @override
  String swapSoon(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Mancano solo $days giorni; avvisa anche tu il responsabile',
      one: 'Manca solo 1 giorno; avvisa anche tu il responsabile',
    );
    return '$_temp0';
  }

  @override
  String get swapSoonToday => 'Sei di turno oggi; avvisa anche tu il responsabile';

  @override
  String swapPickCoverListed(String duty) {
    return 'Team $duty';
  }

  @override
  String get swapNoOne => 'Nessun altro a cui chiedere';

  @override
  String swapAskedOne(String name) {
    return 'Hai chiesto a $name; è suo quando dice “Ci penso io”';
  }

  @override
  String swapPendingOne(String name) {
    return 'Hai chiesto a $name di sostituirti; nessuna risposta';
  }

  @override
  String swapAskedCover(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Hai chiesto a $count membri del team; ti avviseremo quando qualcuno lo prende',
      one: 'Hai chiesto a 1 membro del team; ti avviseremo quando qualcuno lo prende',
    );
    return '$_temp0';
  }

  @override
  String swapAskedSwap(String name) {
    return 'Hai chiesto a $name; lo scambio avviene quando accetta';
  }

  @override
  String swapPickTitle(String duty) {
    return 'Scambiare $duty con chi?';
  }

  @override
  String get swapNoDays => 'Nessuno può scambiare con te più avanti';

  @override
  String get swapPendingCover => 'Hai chiesto un sostituto; nessuno l’ha ancora preso';

  @override
  String swapPendingSwap(String name) {
    return 'Hai chiesto a $name di scambiare; nessuna risposta';
  }

  @override
  String get swapWithdraw => 'Ritira';

  @override
  String get swapWithdrawn => 'Ritirata';

  @override
  String get swapRequestTitle => 'Sostituzione o scambio';

  @override
  String get swapWaitingForYou => 'In attesa di te';

  @override
  String swapCoverAsks(String name) {
    return '$name ti chiede di sostituirlo';
  }

  @override
  String get homeOpenCovers => 'Ancora senza sostituto';

  @override
  String homeCoverLooking(String name) {
    return '$name cerca un sostituto';
  }

  @override
  String swapSwapAsks(String name) {
    return '$name ti chiede di scambiare';
  }

  @override
  String get swapYouGet => 'Prendi tu';

  @override
  String swapTheyGet(String name) {
    return 'Prende $name';
  }

  @override
  String get swapTake => 'Ci penso io';

  @override
  String get swapAccept => 'Accetta';

  @override
  String get swapDecline => 'Non posso';

  @override
  String get swapTook => 'Lo fai tu';

  @override
  String get swapTraded => 'Scambiato';

  @override
  String get swapDeclined => 'Hai risposto che non puoi';

  @override
  String swapStatusTaken(String name) {
    return '$name l’ha preso';
  }

  @override
  String get swapStatusMine => 'L’hai preso tu';

  @override
  String swapStatusWithdrawn(String name) {
    return '$name ha ritirato la richiesta';
  }

  @override
  String get swapStatusVoided => 'Questa richiesta non è più valida: i turni sono cambiati o il giorno è passato';

  @override
  String get swapStatusDeclined => 'Hai detto che non puoi';

  @override
  String get errSwapClosed => 'Questa richiesta è chiusa';

  @override
  String get swapOutCover => 'Sostituzione richiesta';

  @override
  String get swapOutTold => 'Non può esserci';

  @override
  String get swapToldCover => 'Hai avvisato i responsabili e il team che non puoi esserci';

  @override
  String get swapOutSwap => 'Scambio richiesto';

  @override
  String get family => 'Famiglia';

  @override
  String familyCount(int count) {
    return '$count';
  }

  @override
  String get familyAdd => 'Aggiungi un familiare';

  @override
  String familyMe(String name) {
    return '$name (tu)';
  }

  @override
  String get familyWaiting => 'In attesa che accetti';

  @override
  String get familyFooter =>
      'I turni della tua famiglia compaiono nella tua home. Quando familiari senza account vengono messi di turno, ricevi anche tu la notifica.';

  @override
  String familyMoveOutLabel(String name) {
    return 'Rimuovi $name dalla famiglia';
  }

  @override
  String get familyWithdraw => 'Ritira';

  @override
  String familyWithdrawLabel(String name) {
    return 'Ritira l’invito a $name';
  }

  @override
  String familyMovedOut(String name) {
    return '$name rimosso dalla famiglia';
  }

  @override
  String familyMoveOutAsk(String name) {
    return 'Rimuovere $name dalla famiglia?';
  }

  @override
  String familyTakeOutLabel(String name, String family) {
    return 'Rimuovi $name dalla famiglia di $family';
  }

  @override
  String familyTakeOutAsk(String name, String family) {
    return 'Rimuovere $name dalla famiglia di $family?';
  }

  @override
  String familyAsksYou(String name) {
    return '$name vuole aggiungerti come familiare';
  }

  @override
  String get familyDecline => 'Rifiuta';

  @override
  String familyDeclineLabel(String name) {
    return 'Rifiuta l’invito di famiglia di $name';
  }

  @override
  String familyAcceptLabel(String name) {
    return 'Accetta l’invito di famiglia di $name';
  }

  @override
  String get myFamilyServicesTitle => 'Prossimi turni tuoi e della famiglia';

  @override
  String serviceDutyCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ruoli',
      one: '1 ruolo',
    );
    return '$_temp0';
  }

  @override
  String serviceItemCount(int count) {
    return '$count';
  }

  @override
  String get servicePartNone => 'Nessuno';

  @override
  String get noService => 'Nessun culto';

  @override
  String get noServiceDay => 'Nessun culto in questo giorno';

  @override
  String noServiceAsk(String day) {
    return 'Nessun culto $day?';
  }

  @override
  String noServiceTold(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Le $count persone di turno verranno avvisate',
      one: 'La persona di turno verrà avvisata',
    );
    return '$_temp0';
  }

  @override
  String noServiceDone(String day) {
    return 'Nessun culto $day';
  }

  @override
  String get restoreService => 'Ripristina il culto';

  @override
  String get noServiceReason => 'Motivo';

  @override
  String get noServiceReasonTitle => 'Perché non c’è il culto';

  @override
  String get noServiceReasonHint => 'Pausa festiva, culto unito…';

  @override
  String noServiceBecause(String reason) {
    return 'Nessun culto · $reason';
  }

  @override
  String get moveDay => 'Sposta a un altro giorno';

  @override
  String moveDayAsk(String day) {
    return 'Spostare a $day?';
  }

  @override
  String moveTo(String day) {
    return 'Sposta a $day';
  }

  @override
  String movedTo(String day) {
    return 'Spostato a $day';
  }

  @override
  String movedFrom(String day) {
    return 'Spostato da $day';
  }

  @override
  String get moveBack => 'Riporta al suo giorno';

  @override
  String movedBack(String day) {
    return 'Riportato a $day';
  }

  @override
  String get dutyOrderChanged => 'Ordine di questo giorno modificato';

  @override
  String get dutyOrderReset => 'Ordine di questo giorno ripristinato';

  @override
  String get dutyOrderResetAction => 'Ripristina l’ordine del culto';

  @override
  String moveDayTaken(String day) {
    return 'C’è già un culto il $day';
  }

  @override
  String moveDayPaused(String day) {
    return 'Le presenze sono in pausa il $day';
  }

  @override
  String get moveWhich => 'Quale incontro?';

  @override
  String movedDays(String from, String to) {
    return '$from → $to';
  }

  @override
  String get holdToReorder => 'Tieni premuto e trascina per riordinare';

  @override
  String dutyLeadName(String service, String duty) {
    return '$service $duty';
  }

  @override
  String canDutyLead(String service, String duty) {
    return 'Pianifica $duty in $service e cambia chi è nel suo elenco';
  }

  @override
  String dutyLeadsCan(int count, String leads, String service, String duty) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$leads possono ciascuno pianificare $duty in $service e cambiare chi è nel suo elenco',
      one: '$leads può pianificare $duty in $service e cambiare chi è nel suo elenco',
    );
    return '$_temp0';
  }

  @override
  String dutyOnceLeads(String service, String duty) {
    return 'Una volta assegnati, i suoi responsabili potranno pianificare $duty in $service e cambiare chi è nel suo elenco';
  }

  @override
  String dutyLeadsLine(String leads) {
    return 'Guidato da $leads';
  }

  @override
  String ministryLeadsCanEvents(int count, String leads) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$leads possono ciascuno aggiungere e modificare questi eventi e pianificarne i turni',
      one: '$leads può aggiungere e modificare questi eventi e pianificarne i turni',
    );
    return '$_temp0';
  }

  @override
  String get ministryOnceLeadsEvents =>
      'Una volta assegnati, i suoi responsabili potranno aggiungere e modificare questi eventi e pianificarne i turni';

  @override
  String get addAnotherSmallGroupLead => 'Aggiungi un altro responsabile';

  @override
  String get offering => 'Offerte';

  @override
  String get offeringSub => 'Registra il totale dell\'offerta di ogni incontro, non per persona';

  @override
  String get offeringSettings => 'Impostazioni offerte';

  @override
  String get offeringTypes => 'Tipi di offerta';

  @override
  String get offeringAddType => 'Aggiungi tipo';

  @override
  String get offeringTypeName => 'Nome del tipo';

  @override
  String get offeringCurrency => 'Valuta';

  @override
  String get offeringWho => 'Chi può vedere';

  @override
  String get offeringWhoSub => 'Amministratori e pastori vedono gli importi; segreteria e finanze si assegnano a parte';

  @override
  String get offeringOfficeSees => 'Anche la segreteria vede gli importi';

  @override
  String get offeringFinance => 'Finanze';

  @override
  String get offeringNobody => 'Nessuno';

  @override
  String get offeringFilled => 'Inserita';

  @override
  String get offeringUnfilled => 'Non inserita';

  @override
  String get offeringNone => 'Nessuna offerta';

  @override
  String get offeringThisNone => 'Nessuna offerta stavolta';

  @override
  String get offeringConfirmedBy => 'Confermato da';

  @override
  String get offeringTotal => 'Totale';

  @override
  String get offeringNoTypes => 'Prima imposta i tipi di offerta';

  @override
  String offeringCurrencyName(String code) {
    String _temp0 = intl.Intl.selectLogic(
      code,
      {
        'TWD': 'Nuovo dollaro taiwanese',
        'CNY': 'Yuan cinese',
        'USD': 'Dollaro statunitense',
        'JPY': 'Yen giapponese',
        'KRW': 'Won sudcoreano',
        'EUR': 'Euro (€)',
        'BRL': 'Real brasiliano',
        'HKD': 'Dollaro di Hong Kong',
        'MYR': 'Ringgit malese',
        'other': '$code',
      },
    );
    return '$_temp0';
  }

  @override
  String get notifOffering => 'Promemoria delle offerte';

  @override
  String get notifOfferingSub => 'Alle 21 del giorno dell’incontro e il giorno dopo, se nessuno l’ha inserita';

  @override
  String get offeringStats => 'Statistiche';

  @override
  String get offeringRow => 'Offerte';

  @override
  String offeringOf(String name) {
    return 'Offerte di $name';
  }

  @override
  String get statsAverage => 'Media per incontro';

  @override
  String get statsNoData => 'Nessun dato';

  @override
  String offeringRemindLate(String names, int days) {
    return 'Nessun promemoria per $names: chi segnala può inserire solo gli ultimi $days giorni';
  }

  @override
  String get offeringFill => 'Compila l’offerta';

  @override
  String get offeringExport => 'Esporta';

  @override
  String offeringStatsWeeks(int count) {
    return 'Ultime $count settimane';
  }

  @override
  String get offeringCsvFile => 'Offerte.csv';

  @override
  String get offeringCsvDate => 'Data';

  @override
  String get offeringCsvGroup => 'Incontro';

  @override
  String get offeringCsvType => 'Tipo';

  @override
  String get offeringCsvAmount => 'Importo';

  @override
  String get offeringCsvBy => 'Inserita da';

  @override
  String get offeringStatsMonths => 'Per mese';

  @override
  String get offeringStatsYears => 'Per anno';

  @override
  String get offeringDeletedService => 'Incontro eliminato';

  @override
  String offeringTypesFull(int count) {
    return 'Al massimo $count tipi di offerta';
  }

  @override
  String get calNationalHolidays => 'Festività';

  @override
  String get calNationalHoliday => 'Festività';

  @override
  String get calFeasts => 'Feste d’Israele';

  @override
  String get holidayObserved => 'Recupero';

  @override
  String feastSunsets(String from, String to) {
    return '$from al tramonto – $to al tramonto';
  }

  @override
  String get feastPassover => 'Pasqua ebraica';

  @override
  String get feastUnleavenedBread => 'Festa degli Azzimi';

  @override
  String get feastFirstFruits => 'Primizie';

  @override
  String get feastPentecost => 'Pentecoste';

  @override
  String get feastTrumpets => 'Festa delle Trombe';

  @override
  String get feastAtonement => 'Giorno dell’Espiazione';

  @override
  String get feastTabernacles => 'Festa delle Capanne';

  @override
  String get countryOrRegion => 'Paese o regione';

  @override
  String get countryTW => 'Taiwan';

  @override
  String get countryHK => 'Hong Kong';

  @override
  String get countryMO => 'Macao';

  @override
  String get countryCN => 'Cina continentale';

  @override
  String get countrySG => 'Singapore';

  @override
  String get countryMY => 'Malaysia';

  @override
  String get countryUS => 'Stati Uniti';

  @override
  String get countryCA => 'Canada';

  @override
  String get countryJP => 'Giappone';

  @override
  String get countryKR => 'Corea del Sud';

  @override
  String get countryDE => 'Germania';

  @override
  String get countryGB => 'Regno Unito';

  @override
  String get countryAU => 'Australia';

  @override
  String get countryOther => 'Altro';

  @override
  String get holidaySources =>
      'Festività: amministrazione del personale di Taiwan (CC BY 4.0), holidays (MIT). Feste d’Israele: Hebcal (CC BY 4.0).';

  @override
  String dutyRemoveTitle(String name) {
    return 'Elimina “$name”';
  }

  @override
  String get dutyRemoveAhead => 'Rimuovi anche dai turni futuri';

  @override
  String get dutyRemoveAheadFooter => 'Oggi e prima resta tutto uguale. Chi era assegnato riceve una notifica';

  @override
  String dutyRemoveKeptFooter(String name) {
    return 'I turni già fatti mantengono “$name”';
  }

  @override
  String dutyRemoveFromCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count giorni da domani',
      one: '1 giorno da domani',
    );
    return '$_temp0';
  }

  @override
  String dutyRemovedFromDays(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Eliminato $name e rimosso da $count giorni',
      one: 'Eliminato $name e rimosso da 1 giorno',
    );
    return '$_temp0';
  }

  @override
  String get dutyRemoveUndoChanged => 'Il turno è cambiato nel frattempo, nulla è stato annullato';

  @override
  String get planRemoveDuty => 'Rimuovi un ruolo';

  @override
  String get planRemoveDutyGone => 'Non nelle impostazioni, ancora nei turni';

  @override
  String planRemoveDutySet(String service) {
    return 'Ruoli di $service';
  }

  @override
  String planRemoveDutyDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count giorni',
      one: '1 giorno',
    );
    return '$_temp0';
  }

  @override
  String planRemoveDutyTitle(String name) {
    return 'Rimuovi “$name”';
  }

  @override
  String get selectAll => 'Seleziona tutto';

  @override
  String get selectNone => 'Deseleziona tutto';

  @override
  String get planRemoveDutyHeader => 'Turni da domani in poi';

  @override
  String get planRemoveDutyFooter => 'I turni di oggi e precedenti non cambiano';

  @override
  String planRemoveDutyFrom(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Rimuovi da $count giorni',
      one: 'Rimuovi da 1 giorno',
    );
    return '$_temp0';
  }

  @override
  String planRemovedFromDays(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name rimosso da $count giorni',
      one: '$name rimosso da 1 giorno',
    );
    return '$_temp0';
  }

  @override
  String get planRemoveDutyNone => 'Ancora nessun turno da domani';

  @override
  String importDutyRenamed(int count, String from, String to) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '“$from” cambiato in “$to” in $count giorni',
      one: '“$from” cambiato in “$to” in 1 giorno',
    );
    return '$_temp0';
  }

  @override
  String sharedImages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count immagini',
      one: '1 immagine',
    );
    return '$_temp0';
  }

  @override
  String sharedImagesExtra(int max) {
    return 'Massimo $max alla volta. Le altre non sono state inviate.';
  }

  @override
  String sharedImagesUnreadable(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count immagini non si aprono e non sono state inviate',
      one: '1 immagine non si apre e non è stata inviata',
    );
    return '$_temp0';
  }

  @override
  String get sharedFileExtra => 'Si può importare un solo file alla volta. Gli altri non sono stati inviati.';

  @override
  String get sharedImportFor => 'Di quale culto sono i turni?';

  @override
  String get sharedImportRead => 'Leggi';

  @override
  String get sharedImportSignIn => 'Accedi per importare le tue immagini';

  @override
  String get sharedImportSignInFile => 'Accedi per importare il tuo file';

  @override
  String get sharedImportCannot => 'Solo chi organizza i turni può importarli. Chiedi all’admin della tua chiesa.';

  @override
  String get sharedImportNoChurch =>
      'Per importare i turni devi prima unirti a una chiesa. Poi condividi di nuovo le immagini.';

  @override
  String get sharedImportNoChurchFile =>
      'Per importare i turni devi prima unirti a una chiesa. Poi condividi di nuovo il file.';

  @override
  String get sharedImportJoin => 'Unisciti a una chiesa';

  @override
  String get importDutiesNoMatch => 'Ruoli non ancora abbinati';

  @override
  String importWhichDuty(String name) {
    return 'Quale ruolo è «$name»?';
  }

  @override
  String get importOtherDuties => 'Altri ruoli';

  @override
  String importOnlyTheseDays(String name) {
    return 'Aggiungi «$name» solo in questi giorni';
  }

  @override
  String get importOnlyTheseNote => 'Solo in questi giorni';

  @override
  String importDutyAdded(String role, String service) {
    return '«$role» aggiunto ai ruoli di $service';
  }

  @override
  String get importReplaces => 'Sostituisce chi era assegnato';

  @override
  String importMatchedCount(int count) {
    return '$count';
  }

  @override
  String get importAddedStaff => 'Nuovo nel team';

  @override
  String get importOnceDetail => 'Solo il nome, nessuno viene aggiunto al team';

  @override
  String importConfirmFirst(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count voci da confermare',
      one: '1 voce da confermare',
    );
    return '$_temp0';
  }

  @override
  String get importPhoto => 'Foto';

  @override
  String get originalFile => 'Originale';

  @override
  String get originalFileNoApp => 'Nessuna app trovata per aprire questo file';

  @override
  String get importUnfinished => 'Importazione non completata';

  @override
  String get importContinue => 'Continua';

  @override
  String get importContinueLast => 'Continua l’ultima importazione';

  @override
  String importDateRange(String first, String last) {
    return '$first – $last';
  }

  @override
  String importApplyDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Importa $days giorni',
      one: 'Importa 1 giorno',
    );
    return '$_temp0';
  }

  @override
  String importSkipDuty(String name) {
    return 'Non importare «$name»';
  }

  @override
  String importDutySkipped(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '«$name» non verrà importato in $count giorni',
      one: '«$name» non verrà importato in 1 giorno',
    );
    return '$_temp0';
  }

  @override
  String get importDutiesSkipped => 'Ruoli non importati';

  @override
  String importEventsRead(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count eventi trovati',
      one: '1 evento trovato',
    );
    return '$_temp0';
  }

  @override
  String importPickName(String name) {
    return 'Scegli $name';
  }

  @override
  String importPickFor(String from, String to) {
    return 'Scegli $to per “$from”';
  }

  @override
  String importNameChanged(String from, String to) {
    return '“$from” cambiato in “$to”';
  }

  @override
  String get rosterCopyText => 'Copia come testo';

  @override
  String copyTextTitle(String name) {
    return 'Turni di $name';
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
  String get copyTextNext => 'Prossimo';

  @override
  String get copyTextPickDates => 'Personalizzata';

  @override
  String get copyTextButton => 'Copia';

  @override
  String get copyTextDone => 'Turni copiati';

  @override
  String get copyTextNoneThisMonth => 'Nessun turno questo mese';

  @override
  String get copyTextNone => 'Nessun turno in programma';

  @override
  String get copyTextNothingPicked => 'Nessuna data scelta';

  @override
  String get shareRosterTitle => 'Condividi turni';

  @override
  String get shareRosterImage => 'Immagine';

  @override
  String get shareRosterText => 'Testo';

  @override
  String get shareRosterTable => 'Tabella';

  @override
  String get shareRosterRange => 'Periodo';

  @override
  String shareRosterUntil(String month) {
    return 'Fino a $month';
  }

  @override
  String get shareRosterPasteHint => 'Si può incollare in Excel o Fogli Google';

  @override
  String get shareRosterSaveCsv => 'Salva come CSV';

  @override
  String get rosterTableDate => 'Data';

  @override
  String get rosterTableWeekday => 'Giorno';

  @override
  String get rosterTableTopic => 'Tema e occasioni speciali';

  @override
  String shareRosterFileRange(String from, String to) {
    return '$from - $to';
  }

  @override
  String shareRosterNext(String date) {
    return 'Prossimo · $date';
  }

  @override
  String get shareRosterNext7Days => 'Prossimi 7 giorni';

  @override
  String shareRosterMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mesi',
      one: '1 mese',
    );
    return '$_temp0';
  }

  @override
  String shareRosterPrevMonths(int count) {
    return '$count mesi precedenti';
  }

  @override
  String shareRosterNextMonths(int count) {
    return '$count mesi successivi';
  }

  @override
  String get shareRosterNone => 'Nessun turno in questo periodo';

  @override
  String get shareRosterTooMany => 'Troppe date. Scegli un periodo più breve.';

  @override
  String shareRosterShareCount(int count) {
    return 'Condividi $count immagini';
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
  String get shareRosterFullScreen => 'Visualizza a schermo intero';

  @override
  String get heardFromQuestion => 'Come hai conosciuto Martha, sit?';

  @override
  String get heardFromFriend => 'Un amico o un’altra chiesa';

  @override
  String get heardFromChatGroup => 'Gruppo LINE o WhatsApp';

  @override
  String get heardFromSearch => 'Ricerca su Google';

  @override
  String heardFromStoreSearch(String store) {
    String _temp0 = intl.Intl.selectLogic(
      store,
      {
        'appStore': 'Ricerca su App Store',
        'googlePlay': 'Ricerca su Google Play',
        'other': 'Ricerca su App Store o Google Play',
      },
    );
    return '$_temp0';
  }

  @override
  String get heardFromOther => 'Altro';

  @override
  String get heardFromSkip => 'Salta';

  @override
  String get adminHeardFrom => 'Come ci ha conosciuto';

  @override
  String homeWidgetInDays(String days) {
    return 'Tra $days giorni';
  }

  @override
  String homeWidgetMoreDuties(String names, String count, String others) {
    String _temp0 = intl.Intl.selectLogic(
      count,
      {
        'other': '',
      },
    );
    return '$names +$others$_temp0';
  }

  @override
  String homeWidgetOtherDuties(String count) {
    return '+$count';
  }

  @override
  String get homeWidgetSignedOut => 'Accedi per vedere i tuoi turni';

  @override
  String get homeWidgetNoChurch => 'Apri l’app per unirti a una chiesa';

  @override
  String get homeWidgetStale => 'Apri l’app per aggiornare i turni';
}
