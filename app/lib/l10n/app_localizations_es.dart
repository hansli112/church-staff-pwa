// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class L10nEs extends L10n {
  L10nEs([String locale = 'es']) : super(locale);

  @override
  String get appName => 'Martha, sit';

  @override
  String get tabHome => 'Inicio';

  @override
  String get tabRosters => 'Programación';

  @override
  String get tabCalendar => 'Calendario';

  @override
  String get tabSettings => 'Configuración';

  @override
  String get undo => 'Deshacer';

  @override
  String get cancel => 'Cancelar';

  @override
  String get save => 'Guardar';

  @override
  String get done => 'Listo';

  @override
  String get refresh => 'Actualizar';

  @override
  String get retry => 'Reintentar';

  @override
  String get search => 'Buscar';

  @override
  String get clear => 'Borrar';

  @override
  String get selected => 'Seleccionado';

  @override
  String get close => 'Cerrar';

  @override
  String get add => 'Añadir';

  @override
  String get delete => 'Eliminar';

  @override
  String get edit => 'Editar';

  @override
  String get deleted => 'Eliminado';

  @override
  String deletedName(String name) {
    return 'Se eliminó $name';
  }

  @override
  String get loadFailed => 'No se pudo cargar. Revisa tu conexión e inténtalo de nuevo.';

  @override
  String get saveFailed => 'No se pudo guardar. Revisa tu conexión e inténtalo de nuevo.';

  @override
  String get noPermission => 'No tienes permiso para hacer esto';

  @override
  String get comingSoon => 'Seguimos trabajando en esto';

  @override
  String get signInWithGoogle => 'Iniciar sesión con Google';

  @override
  String get signInWithApple => 'Iniciar sesión con Apple';

  @override
  String get signInWithEmail => 'Iniciar sesión con correo';

  @override
  String get copyPageUrl => 'Copiar enlace';

  @override
  String get pageUrlCopied => 'Enlace copiado. Pégalo en Safari o Chrome para abrirlo.';

  @override
  String get openInSafariTitle => 'Para usar la versión web, ábrela en Safari';

  @override
  String get openInChromeTitle => 'Para usar la versión web, ábrela en Chrome';

  @override
  String get openOutsideMenu => 'Toca «⋯» arriba a la derecha';

  @override
  String get openOutsideChoose => 'Elige «Abrir en el navegador externo»';

  @override
  String get openOutsideNotFound => '¿No lo encuentras?';

  @override
  String get openInChrome => 'Abrir en Chrome';

  @override
  String get signInWithEmailHere => 'Inicia sesión aquí con tu correo';

  @override
  String get getAppOnPhone => 'En el teléfono, usa la app';

  @override
  String get orSignInOnWeb => 'O inicia sesión en la web';

  @override
  String get loginTagline =>
      'Pero respondiendo Jesús, le dijo:\n«Marta, Marta, cuidadosa estás,\ny con las muchas cosas estás turbada;\nempero una cosa es necesaria;\ny María escogió la buena parte,\nla cual no le será quitada.»';

  @override
  String get loginTaglineSource => 'Lucas 10:41–42 (Reina-Valera 1909)';

  @override
  String loginInvitedTo(String church) {
    return 'Te invitaron a unirte a $church';
  }

  @override
  String getAppInvited(String church) {
    return 'Te invitaron a unirte a $church';
  }

  @override
  String getAppFrom(String store) {
    return 'Consíguela en $store';
  }

  @override
  String get getAppThenInvite => 'Cuando esté instalada, toca otra vez el enlace de invitación';

  @override
  String get getAppThenChurch => 'Cuando esté instalada, toca otra vez la dirección de la iglesia';

  @override
  String get useWebVersion => 'Usar la versión web';

  @override
  String get email => 'Correo electrónico';

  @override
  String get password => 'Contraseña';

  @override
  String get yourName => 'Tu nombre';

  @override
  String get yourFullName => 'Nombre completo';

  @override
  String get yourNameFooter => 'Se muestra en la programación. Mejor con tu nombre completo.';

  @override
  String get signIn => 'Iniciar sesión';

  @override
  String get register => 'Registrarse';

  @override
  String get createAccount => 'Crear cuenta';

  @override
  String get haveAccount => '¿Ya tienes cuenta? Inicia sesión';

  @override
  String get forgotPassword => 'Olvidé mi contraseña';

  @override
  String resetSent(String email) {
    return 'Enviamos un correo para restablecer la contraseña a $email';
  }

  @override
  String get errInvalidCredential => 'Correo o contraseña incorrectos';

  @override
  String get errEmailInUse => 'Este correo ya está registrado. Inicia sesión o entra con Google.';

  @override
  String get errWeakPassword => 'La contraseña debe tener al menos 6 caracteres';

  @override
  String get errInvalidEmail => 'Escribe un correo válido';

  @override
  String get errNeedsLink =>
      'Este correo ya tiene una cuenta. Inicia sesión como lo hiciste antes y las cuentas se vincularán solas.';

  @override
  String get errTooMany => 'Demasiados intentos. Inténtalo más tarde.';

  @override
  String get errLastAdmin => 'Una iglesia necesita al menos un administrador';

  @override
  String get errNetwork => 'No hay conexión. Revisa tu conexión e inténtalo de nuevo.';

  @override
  String get errUnknown => 'Algo salió mal. Inténtalo de nuevo.';

  @override
  String get nameRequired => 'Escribe tu nombre';

  @override
  String get emailRequired => 'Escribe tu correo';

  @override
  String get verifyEmailTitle => 'Toca el enlace de tu correo';

  @override
  String verifyEmailBody(String email) {
    return 'Enviamos un correo de verificación a $email. Toca el enlace que trae y esta página seguirá sola.';
  }

  @override
  String get verifyEmailNoMail => '¿No llegó? Mira en la carpeta de spam o vuelve a enviarlo.';

  @override
  String get verifyResend => 'Reenviar correo';

  @override
  String get verifyResent => 'Enviado de nuevo';

  @override
  String get welcomeTitle => 'Únete a tu iglesia';

  @override
  String get welcomeBody => 'Pide un enlace de invitación al administrador de tu iglesia';

  @override
  String signedInWith(String method) {
    return 'Sesión iniciada con $method';
  }

  @override
  String get switchAccount => 'Usar otra cuenta';

  @override
  String get createChurch => 'Crear una iglesia';

  @override
  String get signOut => 'Cerrar sesión';

  @override
  String get churchName => 'Nombre de la iglesia';

  @override
  String get createChurchVerifyFirst => 'Verifica tu correo para crear una iglesia';

  @override
  String get create => 'Crear';

  @override
  String get errDuplicateName => 'Aquí ya hay alguien con ese nombre';

  @override
  String joinTitle(String church) {
    return 'Unirte a $church';
  }

  @override
  String get join => 'Unirme';

  @override
  String get pasteInviteLink => 'Pegar enlace de invitación';

  @override
  String get inviteLinkLabel => 'Enlace de invitación';

  @override
  String get pasteContinue => 'Continuar';

  @override
  String get inviteLinkInName => 'Esto es un enlace de invitación. ¿Unirte a esta iglesia?';

  @override
  String get inviteLinkNo => 'Borrar';

  @override
  String get notInviteLink => 'Esto no es un enlace de invitación';

  @override
  String get errNameIsUrl => 'El nombre de la iglesia no puede ser una dirección web';

  @override
  String joined(String church) {
    return 'Te uniste a $church';
  }

  @override
  String alreadyMember(String church) {
    return 'Ya eres parte del equipo de $church';
  }

  @override
  String get errInviteInvalid => 'No se encontró esta invitación. Pide una nueva a un administrador.';

  @override
  String get errInviteExpired => 'Esta invitación caducó. Pide una nueva a un administrador.';

  @override
  String get errChurchClosed => 'Esta iglesia ya no está activa';

  @override
  String churchSuspendedTitle(String church) {
    return '$church está suspendida';
  }

  @override
  String get churchSuspendedBody => 'Si tienes dudas, contacta al administrador de tu iglesia';

  @override
  String churchDeletedTitle(String church) {
    return '$church fue eliminada';
  }

  @override
  String churchDeletedBody(String date) {
    return 'Un administrador puede restaurarla antes del $date';
  }

  @override
  String get churchDeletedExpired => 'Pasaron más de 30 días, así que ya no se puede restaurar';

  @override
  String get closedJoinOther => 'Para unirte a otra iglesia, abre el enlace de invitación que te dio su administrador';

  @override
  String get churchUnavailable => 'No se puede abrir esta iglesia';

  @override
  String get churchOfflineTitle => 'Sin conexión';

  @override
  String get churchOfflineBody => 'Esta iglesia se abre cuando tengas conexión';

  @override
  String get restoreChurch => 'Restaurar iglesia';

  @override
  String get churchRestored => 'Iglesia restaurada';

  @override
  String get switchChurch => 'Cambiar de iglesia';

  @override
  String get myServicesTitle => 'Cuándo sirves';

  @override
  String get noUpcomingServices => 'No tienes servicios programados';

  @override
  String get viewRosters => 'Ver programación';

  @override
  String get gettingStarted => 'Primeros pasos';

  @override
  String get inviteMembers => 'Invitar al equipo';

  @override
  String get gettingStartedInviteBody => 'Crea un enlace de invitación y envíaselo a tu equipo';

  @override
  String get gettingStartedServices => 'Configurar los cultos';

  @override
  String get gettingStartedServicesBody => 'Qué días y qué servicios programar';

  @override
  String get nobodyYet => 'Por definir';

  @override
  String get noServicesConfigured => 'Todavía no hay cultos configurados';

  @override
  String get setUpServices => 'Configurar los cultos';

  @override
  String get noRostersAhead => 'No hay cultos próximos';

  @override
  String get rostersNobodyArranged => 'Todavía no hay nadie programado';

  @override
  String get rostersStartArranging => 'Empezar a programar';

  @override
  String get rostersImportPhoto => 'Importar una programación';

  @override
  String get today => 'Hoy';

  @override
  String get tomorrow => 'Mañana';

  @override
  String get offlineShowingCached => 'Sin conexión. Se muestra lo último que se cargó.';

  @override
  String dutyCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count funciones',
      one: '1 función',
    );
    return '$_temp0';
  }

  @override
  String get addDuty => 'Añadir función';

  @override
  String get addDutyFirst => 'Añade una';

  @override
  String get dutyName => 'Nombre de la función';

  @override
  String get removeDuty => 'No hace falta este día';

  @override
  String dutyRemoved(String duty) {
    return 'Se quitó $duty';
  }

  @override
  String get swipeToDelete => 'Desliza a la izquierda para eliminar';

  @override
  String get holdToMoveSwipeToDelete =>
      'Mantén pulsado y arrastra para reordenar, desliza a la izquierda para eliminar';

  @override
  String get rosterNote => 'Notas';

  @override
  String get addRosterNote => 'Añadir notas';

  @override
  String get rosterHasNote => 'Con notas';

  @override
  String get noteAddFile => 'Añadir archivo';

  @override
  String get noteFilesFooter => 'Hasta 5 archivos, de 20 MB cada uno\nSe eliminan 30 días después de la fecha';

  @override
  String noteFileTooBig(String name) {
    return '«$name» pesa más de 20 MB';
  }

  @override
  String noteFileFailed(String name) {
    return 'No se pudo subir «$name»';
  }

  @override
  String noteRemoveFile(String name) {
    return 'Quitar «$name»';
  }

  @override
  String get noteTooManyFiles => 'Hasta 5 archivos';

  @override
  String dutyUpdated(String duty) {
    return 'Se actualizó $duty';
  }

  @override
  String get pickerServes => 'Sugeridos';

  @override
  String get pickerOthers => 'Otras personas del equipo';

  @override
  String pickerOthersCount(int count) {
    return 'Otras personas del equipo ($count)';
  }

  @override
  String get pickerEveryone => 'Todo el equipo';

  @override
  String get pickerSwapDay => 'Cambiar con otra semana';

  @override
  String get pickerOne => 'Una';

  @override
  String get pickerSeveral => 'Varias';

  @override
  String get holdReplacePerson => 'Reemplazar';

  @override
  String pickerOffList(String duty) {
    return 'Quitar de la lista de $duty';
  }

  @override
  String get pickerLeaveEmpty => 'Dejar vacío';

  @override
  String pickerAddStaff(String name) {
    return 'Añadir a «$name» al equipo';
  }

  @override
  String get pickerAddStaffDetail => 'Cuando se una, lo programado será suyo';

  @override
  String pickerOnce(String name) {
    return 'Poner a «$name» solo esta vez';
  }

  @override
  String get pickerSearchHint => 'Buscar en todo el equipo';

  @override
  String get pickerSearchHintGroups => 'Buscar personas del equipo o grupos pequeños';

  @override
  String get pickerSearchAddHint => 'Buscar o añadir personas al equipo';

  @override
  String get pickerSearchAddHintGroups => 'Buscar personas del equipo o grupos pequeños, o añadir';

  @override
  String pickerTakeOff(String name, String duty) {
    return 'Quitar a $name de la lista de $duty';
  }

  @override
  String dutyListRemoved(String duty, String names) {
    return 'Se quitó a $names de la lista de $duty';
  }

  @override
  String get orderSaved => 'Orden actualizado';

  @override
  String get swap => 'Intercambiar';

  @override
  String swapWith(String duty) {
    return '¿Con quién intercambiar $duty?';
  }

  @override
  String get swapWhich => '¿A quién intercambiar?';

  @override
  String get swapNone => 'No hay nadie en otras fechas con quien intercambiar';

  @override
  String swapped(String a, String b) {
    return 'Se intercambiaron $a y $b';
  }

  @override
  String moved(String name, String day) {
    return 'Se movió a $name al $day';
  }

  @override
  String get emptySlot => 'Por definir';

  @override
  String removeFromDuty(String duty) {
    return 'Quitar de $duty';
  }

  @override
  String get events => 'Ocasiones especiales';

  @override
  String get eventsUpdated => 'Ocasiones especiales actualizadas';

  @override
  String get customEvent => 'Ocasión personalizada';

  @override
  String get addEvent => 'Añadir ocasión';

  @override
  String get eventName => 'Nombre de la ocasión';

  @override
  String get eventColor => 'Color';

  @override
  String get colorName0 => 'Rojo';

  @override
  String get colorName1 => 'Naranja';

  @override
  String get colorName2 => 'Amarillo';

  @override
  String get colorName3 => 'Verde';

  @override
  String get colorName4 => 'Azul';

  @override
  String get colorName5 => 'Morado';

  @override
  String get colorName6 => 'Turquesa';

  @override
  String get colorName7 => 'Rosa';

  @override
  String get colorName8 => 'Lima';

  @override
  String get colorName9 => 'Marrón';

  @override
  String get colorNameGrey => 'Gris';

  @override
  String get eventTheme => 'Tema';

  @override
  String themeOf(String date) {
    return 'Tema del $date';
  }

  @override
  String get themeHint => 'Título del mensaje, texto bíblico…';

  @override
  String get deleteTheme => 'Eliminar tema';

  @override
  String get themeUpdated => 'Tema actualizado';

  @override
  String get themeDeleted => 'Tema eliminado';

  @override
  String get name => 'Nombre';

  @override
  String get nameSaved => 'Nombre actualizado';

  @override
  String get language => 'Idioma';

  @override
  String get languageSystem => 'Usar el idioma del sistema';

  @override
  String get churchInfo => 'Información de la iglesia';

  @override
  String get manageChurch => 'Administrar la iglesia';

  @override
  String get lineCommunity => 'Comunidad de LINE';

  @override
  String get whatsAppGroup => 'Grupo de WhatsApp';

  @override
  String get followUs => 'Síguenos';

  @override
  String get members => 'Equipo';

  @override
  String get invites => 'Invitaciones';

  @override
  String get notifications => 'Notificaciones';

  @override
  String get whatsNewTab => 'Novedades';

  @override
  String get account => 'Cuenta';

  @override
  String get about => 'Acerca de Martha, sit';

  @override
  String get deleteAccount => 'Eliminar cuenta';

  @override
  String get privacyPolicy => 'Política de privacidad';

  @override
  String get cookieSettings => 'Configuración de cookies';

  @override
  String get shareUsage => 'Compartir datos de uso';

  @override
  String get shareUsageTitle => '¿Compartir datos de uso?';

  @override
  String get shareUsageBody =>
      'Si aceptas, usaremos Google Analytics para medir el uso de la app. Puedes cambiarlo cuando quieras en «Acerca de Martha, sit».';

  @override
  String get shareUsageDecline => 'Rechazar';

  @override
  String get shareUsageAgree => 'Aceptar';

  @override
  String get termsOfService => 'Términos del servicio';

  @override
  String get developer => 'Desarrollador';

  @override
  String get components => 'Componentes';

  @override
  String get testCrash => 'Probar cierre inesperado';

  @override
  String get operatorConsole => 'Consola de la plataforma';

  @override
  String get leaveChurch => 'Salir de la iglesia';

  @override
  String leaveChurchTitle(String church) {
    return '¿Salir de $church?';
  }

  @override
  String get leaveChurchBody => 'Necesitarás una invitación nueva para volver';

  @override
  String get leaveChurchCalendar => 'Conectaste el Google Calendar de la iglesia. Si sales, se desconecta.';

  @override
  String get leave => 'Salir de la iglesia';

  @override
  String leftChurch(String church) {
    return 'Saliste de $church';
  }

  @override
  String get adminCannotLeave => 'Para salir, primero pasa el rol de administrador a otra persona';

  @override
  String get churchLogo => 'Logotipo de la iglesia';

  @override
  String get uploadLogo => 'Subir logotipo';

  @override
  String get changeLogo => 'Cambiar logotipo';

  @override
  String get logoUploaded => 'Logotipo actualizado';

  @override
  String get logoTooLarge => 'Esta imagen es demasiado grande. Elige una de menos de 1 MB.';

  @override
  String get logoNotImage => 'Elige una imagen';

  @override
  String memberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas en el equipo',
      one: '1 persona en el equipo',
    );
    return '$_temp0';
  }

  @override
  String get membersOnlyYou => 'Todavía no se ha unido nadie más';

  @override
  String get deleteChurch => 'Eliminar iglesia';

  @override
  String deleteChurchTitle(String church) {
    return '¿Eliminar $church?';
  }

  @override
  String get deleteChurchBody =>
      'Nadie del equipo podrá ver esta iglesia. Puedes restaurarla en un plazo de 30 días; después, sus datos se eliminan para siempre.';

  @override
  String get roleAdmin => 'Administrador';

  @override
  String get role => 'Rol en la iglesia';

  @override
  String get identityOffice => 'Secretaría';

  @override
  String get identityPastor => 'Pastor';

  @override
  String identityLeadOf(String group) {
    return 'Responsable de $group';
  }

  @override
  String get identityLead => 'Responsable';

  @override
  String get identityServiceLead => 'Responsable del culto';

  @override
  String get canAdmin => 'Puede administrar todo';

  @override
  String get canOffice =>
      'Organiza toda la programación, edita todos los eventos y personas del equipo, pero no los roles de la iglesia ni los ajustes';

  @override
  String canServiceLead(String service) {
    return 'Organiza la programación de $service y añade o quita a su equipo';
  }

  @override
  String get canPastor => 'Organiza la programación de sus cultos, añade o quita a su equipo y ve su asistencia';

  @override
  String canMinistryLead(String ministry) {
    return 'Dirige los eventos de $ministry y organiza su programación';
  }

  @override
  String get addIdentity => 'Añadir un rol en la iglesia';

  @override
  String pastorRemoved(String name, String service) {
    return 'Se quitó a $name de los responsables de $service';
  }

  @override
  String pastorAddedBack(String name, String service) {
    return 'Se volvió a añadir a $name a los responsables de $service';
  }

  @override
  String get notifRosterOversightLed => 'Cambios en la programación de tus cultos';

  @override
  String identityRemoved(String identity) {
    return 'Se quitó «$identity»';
  }

  @override
  String identityAdded(String identity) {
    return 'Se añadió «$identity»';
  }

  @override
  String get wholeChurch => 'Toda la iglesia';

  @override
  String get groupsTitle => 'Cultos y ministerios';

  @override
  String get groupsSub => 'Servicios, responsables y equipo';

  @override
  String get ministries => 'Ministerios';

  @override
  String get addMinistry => 'Añadir un ministerio';

  @override
  String get ministriesFooter =>
      'Equipos cuyos eventos van al calendario sin una hora fija, como multimedia o decoración.';

  @override
  String get ministriesFooterReorder =>
      'Equipos cuyos eventos van al calendario sin una hora fija, como multimedia o decoración. Mantén pulsado y arrastra para reordenar.';

  @override
  String get ministryName => 'Nombre del ministerio';

  @override
  String get dutyOthers => 'Todos los demás';

  @override
  String get dutyTakesMany => 'Varias personas';

  @override
  String get deleteMinistry => 'Eliminar ministerio';

  @override
  String ministryDeleted(String name) {
    return 'Se eliminó «$name»';
  }

  @override
  String get leads => 'Responsables';

  @override
  String get noLeads => 'Todavía no hay responsable';

  @override
  String get assignLead => 'Asignar un responsable';

  @override
  String get groupStaff => 'Equipo';

  @override
  String groupStaffTitle(String group) {
    return 'Equipo de $group';
  }

  @override
  String groupStaffCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas',
      one: '1 persona',
    );
    return '$_temp0';
  }

  @override
  String get noGroupStaff => 'Todavía no hay nadie en el equipo';

  @override
  String removeFromGroup(String group) {
    return 'Quitar de $group';
  }

  @override
  String addedToGroup(String name, String group) {
    return 'Se añadió a $name a $group';
  }

  @override
  String removedFromGroup(String name, String group) {
    return 'Se quitó a $name de $group';
  }

  @override
  String get myGroups => 'Dirijo';

  @override
  String get eventGroup => 'Pertenece a';

  @override
  String eventOfGroup(String group) {
    return 'Evento de $group';
  }

  @override
  String get calFilter => 'Ver y filtrar';

  @override
  String get calFilterMine => 'Relacionados conmigo';

  @override
  String get calFilterAll => 'Todos';

  @override
  String calFilterSummary(String name, int count, int others) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '',
    );
    return '$name y $others más$_temp0';
  }

  @override
  String calFilterColorChanged(String name, String color) {
    return '$name cambió a $color';
  }

  @override
  String calFilterSmallGroups(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count grupos pequeños',
      one: '1 grupo pequeño',
    );
    return '$_temp0';
  }

  @override
  String get removeShort => 'Quitar';

  @override
  String removeIdentityLabel(String identity) {
    return 'Quitar «$identity»';
  }

  @override
  String get moveOutShort => 'Quitar';

  @override
  String removeFromGroupLabel(String name, String group) {
    return 'Quitar a $name de $group';
  }

  @override
  String get addGroupStaff => 'Añadir al equipo';

  @override
  String get zones => 'Cultos y funciones';

  @override
  String get removeMember => 'Quitar del equipo';

  @override
  String removeMemberTitle(String name) {
    return '¿Quitar a $name?';
  }

  @override
  String removeConnectorBody(String name) {
    return '$name conectó Google Calendar y, al quitarle del equipo, se desconecta. Para que se siga sincronizando, conéctalo tú primero.';
  }

  @override
  String get removeAndDisconnect => 'Quitar y desconectar';

  @override
  String memberRemoved(String name) {
    return 'Se quitó a $name';
  }

  @override
  String get memberSaved => 'Guardado';

  @override
  String get searchMembers => 'Buscar en el equipo';

  @override
  String get noMembersFound => 'No se encontró a nadie del equipo';

  @override
  String get you => 'Tú';

  @override
  String get inviteCreate => 'Crear enlace de invitación';

  @override
  String get inviteLinks => 'Enlaces de invitación';

  @override
  String get inviteChurchOnly => 'Solo para unirse a la iglesia';

  @override
  String get inviteCopy => 'Copiar enlace';

  @override
  String get inviteCopied => 'Enlace de invitación copiado';

  @override
  String get copyByHand => 'No se pudo copiar automáticamente. Selecciona el texto de abajo y cópialo tú.';

  @override
  String get inviteShare => 'Compartir';

  @override
  String get inviteRevoke => 'Revocar';

  @override
  String get inviteRevoked => 'Revocado. Este enlace ya no funciona';

  @override
  String inviteExpiresOn(String date) {
    return 'Caduca el $date';
  }

  @override
  String get inviteNone => 'Todavía no hay enlaces de invitación';

  @override
  String inviteMessage(String church, String link) {
    return 'Te invitaron a unirte a $church\n$link';
  }

  @override
  String get servicesTitle => 'Cultos';

  @override
  String get serviceAdd => 'Añadir culto';

  @override
  String get deleteService => 'Eliminar culto';

  @override
  String deleteServiceTitle(String name) {
    return '¿Eliminar «$name»?';
  }

  @override
  String deleteServiceArranged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Los $count días que ya están programados se eliminarán con él',
      one: 'El día que ya está programado se eliminará con él',
    );
    return '$_temp0';
  }

  @override
  String get serviceName => 'Nombre del culto';

  @override
  String get weekday => 'Día';

  @override
  String dutyPeopleCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas',
      one: '1 persona',
    );
    return '$_temp0';
  }

  @override
  String get templateDuties => 'Funciones';

  @override
  String get commonEvents => 'Ocasiones frecuentes';

  @override
  String get rename => 'Cambiar nombre';

  @override
  String get remove => 'Quitar';

  @override
  String get saved => 'Guardado';

  @override
  String get weekday1 => 'Lun';

  @override
  String get weekday2 => 'Mar';

  @override
  String get weekday3 => 'Mié';

  @override
  String get weekday4 => 'Jue';

  @override
  String get weekday5 => 'Vie';

  @override
  String get weekday6 => 'Sáb';

  @override
  String get weekday7 => 'Dom';

  @override
  String weekdayRange(String from, String to) {
    return '$from–$to';
  }

  @override
  String get deleteAccountTitle => '¿Eliminar tu cuenta?';

  @override
  String get deleteAccountBody =>
      'Saldrás de todas las iglesias, y tu cuenta y tus datos personales se eliminarán para siempre. Tu nombre se queda en la programación.';

  @override
  String deleteAccountCalendar(String church) {
    return 'Conectaste Google Calendar en $church. Si eliminas tu cuenta, se desconecta.';
  }

  @override
  String deleteAccountLastAdmin(String churches) {
    return 'Eres el único administrador de $churches. Primero nombra administrador a otra persona del equipo.';
  }

  @override
  String deleteAccountChurchesToo(String churches, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'se eliminan',
      one: 'se elimina',
    );
    return 'En $churches no hay nadie más, así que $_temp0 junto con tu cuenta.';
  }

  @override
  String get goToMembers => 'Ir al equipo';

  @override
  String get accountDeleted => 'Cuenta eliminada';

  @override
  String get adminSearchHint => 'Nombre o ID de la iglesia';

  @override
  String get adminNoChurches => 'No se encontraron iglesias';

  @override
  String adminChurchCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count iglesias',
      one: '1 iglesia',
    );
    return '$_temp0';
  }

  @override
  String get adminShowMore => 'Mostrar más';

  @override
  String get adminStats => 'Estadísticas';

  @override
  String get adminChurches => 'Iglesias';

  @override
  String get adminRename => 'Cambiar nombre';

  @override
  String get adminMakeAdmin => 'Hacer administrador';

  @override
  String get adminRevokeAdmin => 'Quitar como administrador';

  @override
  String adminRevokedAdmin(String name) {
    return '$name ya no es administrador';
  }

  @override
  String adminMadeAdmin(String name) {
    return '$name ahora es administrador';
  }

  @override
  String get adminSuspend => 'Suspender iglesia';

  @override
  String get adminReopen => 'Reabrir iglesia';

  @override
  String adminSuspendTitle(String church) {
    return '¿Suspender $church?';
  }

  @override
  String get adminSuspendBody => 'Todo el equipo verá enseguida la pantalla de suspensión';

  @override
  String get statusActive => 'Activa';

  @override
  String get statusSuspended => 'Suspendida';

  @override
  String get statusDeleted => 'Eliminada';

  @override
  String get statsUsers => 'Usuarios';

  @override
  String get statsChurches => 'Iglesias';

  @override
  String get statsMembers => 'Miembros';

  @override
  String get statsActiveUsers => 'Abierto en 7 días';

  @override
  String get statsChurchesEditing => 'Iglesias con cambios en 7 días';

  @override
  String get statsNone => 'Todavía no hay estadísticas';

  @override
  String get statsMoreInConsole => 'El uso y los detalles de los errores están en la consola de Firebase';

  @override
  String get notifReminder => 'Recordatorios de servicio';

  @override
  String get notifReminderWeeklySub => 'Los lunes, una lista de lo que sirves esa semana';

  @override
  String notifReminderDayBeforeSub(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days días antes de que sirvas',
      one: 'El día antes de que sirvas',
    );
    return '$_temp0';
  }

  @override
  String notifReminderBothSub(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Los lunes y $days días antes de que sirvas',
      one: 'Los lunes y el día antes de que sirvas',
    );
    return '$_temp0';
  }

  @override
  String get notifReminderWeekly => 'Los lunes';

  @override
  String get notifReminderDaysLead => '';

  @override
  String notifReminderDaysTrail(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'días antes',
      one: 'día antes',
    );
    return '$_temp0';
  }

  @override
  String notifReminderTimeFooter(int first, int last) {
    return 'Puedes elegir los dos. De $first a $last días.';
  }

  @override
  String get notifReminderHour => 'Hora del recordatorio';

  @override
  String hourMorning(int hour) {
    return '$hour de la mañana';
  }

  @override
  String get hourMidnight => 'Medianoche';

  @override
  String hourDawn(int hour) {
    return '$hour de la madrugada';
  }

  @override
  String get hourNoon => 'Mediodía';

  @override
  String hourAfternoon(int hour) {
    return '$hour de la tarde';
  }

  @override
  String hourEvening(int hour) {
    return '$hour de la noche';
  }

  @override
  String get notifRosterChange => 'Cambios en la programación';

  @override
  String get notifRosterOversight => 'Cambios en la programación de todos los cultos';

  @override
  String get notifRosterChangeSub => 'Cuando te añaden o te quitan de un servicio';

  @override
  String get notifMemberJoined => 'Se unió alguien al equipo';

  @override
  String get notifMemberJoinedSub => 'Cuando alguien se une con una invitación';

  @override
  String get notifMemberLeft => 'Salió alguien del equipo';

  @override
  String get notifMemberLeftSub => 'Cuando alguien sale de la iglesia';

  @override
  String get notifThisChurch => 'Notificaciones de esta iglesia';

  @override
  String get notifPermissionOff => 'Las notificaciones están desactivadas. Actívalas en Configuración.';

  @override
  String get notifEnable => 'Activar notificaciones';

  @override
  String get notifAskTitle => 'Entérate de cuándo sirves';

  @override
  String get notifAskBody =>
      'También sabrás cuándo cambia la programación y recibirás cada lunes por la noche un recordatorio de lo que sirves esa semana';

  @override
  String get notifNextTitle => 'Un recordatorio antes de cada servicio';

  @override
  String notifNextBody(String date) {
    return 'También sabrás cuándo cambia la programación. Tu próximo servicio es el $date';
  }

  @override
  String get notifNextBodyToday => 'También sabrás cuándo cambia la programación. Tu próximo servicio es hoy';

  @override
  String get notifSeenByArrangers =>
      'Quienes organizan la programación pueden ver si tienes activadas las notificaciones';

  @override
  String notifRosterSeenByArrangers(String kind) {
    return 'Quienes organizan la programación pueden ver si tienes activadas las notificaciones de «$kind»';
  }

  @override
  String get notifAskLater => 'Ahora no';

  @override
  String get notifCardHide => 'No volver a mostrar';

  @override
  String get notifOpenSettings => 'Activar en los ajustes del sistema';

  @override
  String get notifNotAllowed => 'Las notificaciones aún no están activadas. Cuando te lo pida, toca «Permitir».';

  @override
  String get notifRegisterFailed =>
      'Las notificaciones aún no están configuradas. La app lo intentará de nuevo la próxima vez que la abras.';

  @override
  String get notifTroubleTitle => 'Las notificaciones aún no funcionan';

  @override
  String get notifTroubleRetry => 'Reintentar';

  @override
  String get notifTroubleOther =>
      'Este teléfono no puede activar las notificaciones ahora. Actualiza la app y vuelve a probar.';

  @override
  String get pushView => 'Ver';

  @override
  String nameTaken(String name) {
    return 'Aquí ya hay alguien que se llama $name';
  }

  @override
  String get staffDuties => 'Funciones';

  @override
  String get joinService => 'Añadir a un culto';

  @override
  String leaveService(String service) {
    return 'Quitar de $service';
  }

  @override
  String get noneChosen => 'Ninguno';

  @override
  String zoneSwitch(String service) {
    return 'Equipo de $service';
  }

  @override
  String zoneLeft(String service) {
    return 'Ya no está en $service';
  }

  @override
  String renameNoAccount(String name) {
    return '$name es parte del equipo y no tiene cuenta';
  }

  @override
  String get eventRosterGone => 'No se encontró la programación de este evento';

  @override
  String get eventRoster => 'Programación';

  @override
  String eventRosterPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas',
      one: '1 persona',
    );
    return '$_temp0';
  }

  @override
  String get arrangeEventRoster => 'Organizar la programación';

  @override
  String get eventNameFirst => 'Escribe primero un nombre';

  @override
  String get eventRosterEmpty => 'Todavía no hay funciones';

  @override
  String get addEventStaff => 'Añadir al equipo';

  @override
  String get copyDuties => 'Copiar de otro evento';

  @override
  String get copyDutiesHeader => '¿De qué evento copiar las funciones?';

  @override
  String get copyDutiesNone => 'Todavía no hay programación de otros eventos';

  @override
  String dutiesCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se añadieron $count funciones',
      one: 'Se añadió 1 función',
    );
    return '$_temp0';
  }

  @override
  String get noZoneYet => 'Todavía no estás en ningún culto. Pide a un administrador que te añada.';

  @override
  String welcomeWaitTitle(String church) {
    return 'Te damos la bienvenida a $church';
  }

  @override
  String get welcomeWaitBody => 'Cuando un administrador te añada a un culto, verás aquí la programación.';

  @override
  String get waitsForZone => 'Todavía no hay cultos';

  @override
  String waitingForZone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas del equipo aún no tienen cultos',
      one: '1 persona del equipo aún no tiene cultos',
    );
    return '$_temp0';
  }

  @override
  String get inviteZones => 'Equipo de estos cultos';

  @override
  String get inviteZonesFooter => 'Sin ninguno marcado, no verán ninguna programación hasta que los añadas a un culto.';

  @override
  String get photoImport => 'Importar programación';

  @override
  String get photoImportAction => 'Importar programación';

  @override
  String get photoIntro => 'La IA lee fotos, PDF, Word y Excel';

  @override
  String photoRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Quedan $count importaciones este mes',
      one: 'Queda 1 importación este mes',
    );
    return '$_temp0 · se restablece el día 1';
  }

  @override
  String get photoTake => 'Hacer foto';

  @override
  String get photoPick => 'Elegir foto';

  @override
  String get photoPickFile => 'Elegir archivo';

  @override
  String get filePdfTooLarge => 'El PDF supera los 20 MB. Usa capturas de pantalla.';

  @override
  String get fileOfficeTooLarge => 'El archivo de Word o Excel supera los 10 MB. Guárdalo como PDF.';

  @override
  String get fileTooMuch => 'El archivo tiene demasiado contenido. Deja solo la programación e inténtalo de nuevo.';

  @override
  String get fileTooManyPages => 'El archivo supera las 10 páginas. Deja solo las de la programación.';

  @override
  String get fileLocked => 'El archivo tiene contraseña. Quítala o usa capturas de pantalla.';

  @override
  String get fileUnreadable => 'No se puede abrir el archivo. Prueba con otro o usa capturas de pantalla.';

  @override
  String get fileFailed => 'No se pudo leer el archivo. Prueba con capturas de pantalla nítidas.';

  @override
  String get fileOfficeUnavailable =>
      'Ahora no se pueden leer archivos de Word o Excel. Guárdalo como PDF e inténtalo de nuevo.';

  @override
  String photoRecognizing(String elapsed) {
    return 'Leyendo · $elapsed';
  }

  @override
  String get photoRecognizingHint => 'Suele tardar cerca de un minuto';

  @override
  String photoStillRecognizing(String elapsed) {
    return 'Sigo leyendo · $elapsed';
  }

  @override
  String get photoStillRecognizingHint => 'Está tardando más de lo normal. Un momento más.';

  @override
  String photoChurchLimit(int limit) {
    String _temp0 = intl.Intl.pluralLogic(
      limit,
      locale: localeName,
      other: 'Ya se usaron las $limit importaciones de este mes',
      one: 'Ya se usó la importación de este mes',
    );
    return '$_temp0. Habrá más el día 1 del mes que viene.';
  }

  @override
  String get photoPlatformOff => 'La lectura con IA está en pausa este mes y vuelve el mes que viene';

  @override
  String get photoTooLarge => 'La foto es demasiado grande. Recórtala solo a la tabla e inténtalo de nuevo.';

  @override
  String get photoFailed => 'No se pudo leer esta foto. Prueba con una más nítida.';

  @override
  String get photoUnavailable => 'La lectura con IA no está disponible ahora. Inténtalo más tarde.';

  @override
  String get importPreview => 'Vista previa';

  @override
  String importFixFirst(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cosas por corregir',
      one: '1 cosa por corregir',
    );
    return '$_temp0';
  }

  @override
  String get importNoDay => 'Fecha poco clara';

  @override
  String importWhoIs(String name) {
    return '¿Quién es «$name»?';
  }

  @override
  String get importAddAllStaff => 'Añadir al equipo a quienes no aparecen';

  @override
  String importApplied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se importaron $count días',
      one: 'Se importó 1 día',
    );
    return '$_temp0';
  }

  @override
  String importEventsHeader(int count) {
    return 'Eventos · $count seleccionados';
  }

  @override
  String get importEventOnCalendar => 'Ya está en el calendario';

  @override
  String get importEventNoDate => 'No se encontró fecha';

  @override
  String get importSkipEvent => 'No importar este evento';

  @override
  String importApplyBoth(int days, int events) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days días',
      one: '1 día',
    );
    String _temp1 = intl.Intl.pluralLogic(
      events,
      locale: localeName,
      other: '$events eventos',
      one: '1 evento',
    );
    return 'Importar $_temp0, $_temp1';
  }

  @override
  String importApplyEvents(int events) {
    String _temp0 = intl.Intl.pluralLogic(
      events,
      locale: localeName,
      other: '$events eventos',
      one: '1 evento',
    );
    return 'Importar $_temp0';
  }

  @override
  String importAppliedBoth(int days, int events) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days días',
      one: '1 día',
    );
    String _temp1 = intl.Intl.pluralLogic(
      events,
      locale: localeName,
      other: '$events eventos',
      one: '1 evento',
    );
    return 'Se importaron $_temp0, $_temp1';
  }

  @override
  String importAppliedEvents(int events) {
    String _temp0 = intl.Intl.pluralLogic(
      events,
      locale: localeName,
      other: '$events eventos',
      one: '1 evento',
    );
    return 'Se importaron $_temp0';
  }

  @override
  String importEventsFailed(String names) {
    return 'No se importaron: $names';
  }

  @override
  String get importNothing => 'No se encontraron fechas próximas en la programación';

  @override
  String get importNotInList =>
      'No está en la lista del equipo (añadido tal como está escrito, sin vincular a una cuenta)';

  @override
  String importNear(String names) {
    return 'Nombres parecidos en la lista: $names';
  }

  @override
  String get importAmbiguous => 'No se sabe quién es (sin vincular a una cuenta)';

  @override
  String get importUnknownDuties => 'Este culto no tiene estas funciones';

  @override
  String get importPastDays => 'Fechas pasadas, no importadas';

  @override
  String get importBadRows => 'Filas ilegibles';

  @override
  String get jsonHint => 'Pega aquí la respuesta completa de la IA';

  @override
  String get next2 => 'Vista previa';

  @override
  String get calConnect => 'Conectar Google Calendar';

  @override
  String get calReconnect => 'Reconectar';

  @override
  String get calNeedsReconnectStaff =>
      'No se puede cargar el calendario ahora. Pide a un administrador que lo reconecte.';

  @override
  String get calPickCalendar => 'Elegir un calendario';

  @override
  String get calDisconnect => 'Desconectar';

  @override
  String get calDisconnectTitle => '¿Desconectar Google Calendar?';

  @override
  String get calDisconnectBody =>
      'Los eventos añadidos en la app o con turnos asignados se quedan. Los demás de Google Calendar dejan de mostrarse.';

  @override
  String get calConnectNote => 'Solo lee y escribe en el calendario que elijas';

  @override
  String get calConnectScopes => 'En la pantalla de Google, deja marcados todos los permisos';

  @override
  String get calConnectNoteCard => 'Si tu iglesia ya lo usa, puedes traerlo aquí';

  @override
  String get calReconnectGoogle => 'Reconectar Google Calendar';

  @override
  String get calReconnectNote => 'El acceso ha caducado. Al reconectar se sincroniza solo.';

  @override
  String get calConnectorLeft => 'Quien lo conectó ya no es administrador';

  @override
  String get calConnectorOut => 'Quien lo conectó salió de la iglesia';

  @override
  String get calConnectorWithdrew => 'Quien lo conectó lo desconectó';

  @override
  String get calTakeOver => 'Conectarlo yo';

  @override
  String get calTakeOverTitle => 'Conecta tú Google Calendar';

  @override
  String calTakeOverAccountNote(String calendar) {
    return 'Si usas otra cuenta, primero comparte “$calendar” con ella en Google Calendar, con el permiso “Hacer cambios y ver todos los detalles de los eventos”';
  }

  @override
  String calTakeOverNote(String calendar) {
    return 'Solo lee y escribe en “$calendar”';
  }

  @override
  String calTakeOverReadonly(String calendar) {
    return 'Esta cuenta no puede editar “$calendar”';
  }

  @override
  String get calStillSyncing => 'El calendario se sigue sincronizando';

  @override
  String get calOtherAccount => 'Usar otra cuenta';

  @override
  String get calTakenOver => 'Ahora Google Calendar está conectado por ti';

  @override
  String calConnectedBy(String name) {
    return 'Conectado por $name';
  }

  @override
  String get calConnectedByYou => 'Conectado por ti';

  @override
  String get calNotAdminNote =>
      'Ya no eres administrador. El calendario de la iglesia se sigue sincronizando con esta cuenta.';

  @override
  String get calPickNote => 'Después, los eventos se sincronizan con Google Calendar';

  @override
  String get calStepAccount => 'Inicia sesión con la cuenta de Google de la iglesia';

  @override
  String get calStepPermissions => 'Marca todos los permisos';

  @override
  String get calStepCalendar => 'Elige el calendario de la iglesia';

  @override
  String get calStepCalendarNote => 'No uno personal: el equipo ve todos sus eventos';

  @override
  String get calGoToGoogle => 'Continuar en Google';

  @override
  String get calNotConnectedYet => 'Google Calendar aún no está conectado';

  @override
  String get calTryAgain => 'Reintentar';

  @override
  String get calConnectLater => 'Ahora no';

  @override
  String get googleCalendar => 'Google Calendar';

  @override
  String get calPrimary => 'Calendario principal de la cuenta';

  @override
  String get calPickFooter => 'El equipo ve todos los eventos de este calendario';

  @override
  String get calPrimaryTitle => '¿Usar el calendario principal de la cuenta?';

  @override
  String get calPrimaryBody => 'El equipo verá todo lo que contiene, incluidos los eventos privados';

  @override
  String get calPrimaryUse => 'Usar';

  @override
  String get calNoEvents => 'No hay eventos este mes';

  @override
  String calNoEventsFiltered(String filter) {
    return 'No hay eventos «$filter» este mes';
  }

  @override
  String get calShowAllEvents => 'Mostrar todos los eventos';

  @override
  String get calNoEventsMine => 'No hay eventos relacionados conmigo este mes';

  @override
  String get calNoEventsThatDay => 'No hay eventos este día';

  @override
  String get calAllDay => 'Todo el día';

  @override
  String get calGoogleOnly => 'Cambia este evento en Google Calendar';

  @override
  String get calNewEvent => 'Nuevo evento';

  @override
  String get calNewEventGroup => '¿A qué grupo añadirlo?';

  @override
  String get calEditEvent => 'Editar evento';

  @override
  String get calTitle => 'Nombre del evento';

  @override
  String get calLocation => 'Lugar';

  @override
  String get calStart => 'Comienza';

  @override
  String get calEnd => 'Termina';

  @override
  String get calDelete => 'Eliminar evento';

  @override
  String calDeleted(String title) {
    return 'Se eliminó $title';
  }

  @override
  String get calOutOfDate => 'No se pudo hacer. El calendario acaba de cambiar. Revísalo e inténtalo de nuevo.';

  @override
  String get calSaved => 'Evento guardado';

  @override
  String get calRecurThis => 'Este evento';

  @override
  String get calRecurFollowing => 'Este evento y los siguientes';

  @override
  String get calRecurAll => 'Todos los eventos';

  @override
  String get calRecurDeleteThis => 'Eliminar este evento';

  @override
  String get calRecurDeleteFollowing => 'Eliminar este evento y los siguientes';

  @override
  String get calRecurDeleteAll => 'Eliminar todos los eventos';

  @override
  String get calRecurSaveTitle => 'Guardar evento recurrente';

  @override
  String get calRecurDeleteTitle => 'Eliminar evento recurrente';

  @override
  String get calPrevMonth => 'Mes anterior';

  @override
  String get calNextMonth => 'Mes siguiente';

  @override
  String get prevMeetingDay => 'Reunión anterior';

  @override
  String get nextMeetingDay => 'Reunión siguiente';

  @override
  String get calMonthAndList => 'Mes y lista';

  @override
  String get calHideMonth => 'Solo lista';

  @override
  String get calPickMonth => 'Elegir mes';

  @override
  String get calThisMonth => 'Este mes';

  @override
  String get calendarSetting => 'Calendario';

  @override
  String get support => 'Apoya Martha, sit';

  @override
  String get supportVerse =>
      'Sino para que en este tiempo, con igualdad, vuestra abundancia supla la falta de ellos, para que también la abundancia de ellos supla vuestra falta, porque haya igualdad; como está escrito: «El que recogió mucho, no tuvo más; y el que poco, no tuvo menos.»';

  @override
  String get supportVerseSource => '2 Corintios 8:14–15 (Reina-Valera 1909)';

  @override
  String get supportInvite =>
      'Cada iglesia puede usarla gratis. Si te sobra algo, puedes ayudar a compartir los gastos del servidor.';

  @override
  String get supportTips => 'Apoyo único';

  @override
  String get supportMonthly => 'Apoyo mensual';

  @override
  String supportPerMonth(String price) {
    return '$price/mes';
  }

  @override
  String get supportRestore => 'Restaurar compras';

  @override
  String get supportRate => 'Apóyanos con una valoración';

  @override
  String supportMonthlyTerms(String store) {
    return 'Se renueva automáticamente cada mes. Cancela cuando quieras en tus suscripciones de $store.';
  }

  @override
  String get manageSubscription => 'Administrar suscripción';

  @override
  String get supportThanks => 'Gracias por tu apoyo';

  @override
  String get supportThanksBody => 'Tu apoyo ayuda a cubrir los gastos del servidor';

  @override
  String get supportPending => 'Procesando el pago';

  @override
  String get supportFailed => 'El pago no se completó. No se te cobró nada.';

  @override
  String get supportUnavailable => 'No se puede conectar con la tienda ahora. Inténtalo más tarde.';

  @override
  String get supportComingSoon => 'El apoyo desde la app llegará pronto';

  @override
  String get supporterBadge => 'Colaborador';

  @override
  String get appIcon => 'Icono de la app';

  @override
  String get appIconSupporterOnly => 'Quienes apoyan cada mes pueden cambiar el icono de la app';

  @override
  String supportMonthlyTermsAndIcons(String store) {
    return 'Quienes apoyan cada mes pueden cambiar el icono de la app. Se renueva automáticamente cada mes. Cancela cuando quieras en tus suscripciones de $store.';
  }

  @override
  String get appIconDefault => 'Predeterminado';

  @override
  String get appIconGreen => 'Verde';

  @override
  String get appIconPurple => 'Morado';

  @override
  String get appIconNight => 'Noche';

  @override
  String get goHome => 'Ir al inicio';

  @override
  String get churchNotFound => 'No se encontró esta iglesia';

  @override
  String get churchEntryNotMember => 'Pide un enlace de invitación a un administrador';

  @override
  String get churchUrlCopy => 'Copiar dirección de la iglesia';

  @override
  String get addToHome => 'Añadir a la pantalla de inicio';

  @override
  String get addToHomeIosNote =>
      'En iPhone, los iconos ya añadidos no se actualizan. Tras cambiar el nombre o el logotipo, elimina el icono y añádelo de nuevo.';

  @override
  String get addToHomeLater => 'Ahora no';

  @override
  String addToHomeDone(String name) {
    return 'Añadido. De ahora en adelante, toca el icono «$name» del teléfono para abrirla.';
  }

  @override
  String get addToHomeIntro => 'La próxima vez, toca el icono de tu pantalla de inicio para abrir la programación';

  @override
  String addToHomeBrowserGuide(String device, String browser) {
    return '$device · guía de $browser';
  }

  @override
  String get addToHomeChooseBrowser => '¿Se ve distinto?';

  @override
  String get addToHomeChooseGuide => 'Elige una guía';

  @override
  String get addToHomeSafariLayoutTitle => 'Diseño de Safari';

  @override
  String get addToHomeSafariLayoutHint => 'Elige según los botones de tu barra de herramientas';

  @override
  String get addToHomeSafariMoreChoice => 'Veo «⋯»';

  @override
  String get addToHomeSafariShareChoice => 'Veo el icono de compartir';

  @override
  String get addToHomeSafariMoreShare => 'Toca «⋯» y luego «Compartir»';

  @override
  String get addToHomeSafariDirectShareHint =>
      'La barra de direcciones puede estar arriba o abajo. Busca el cuadrado con una flecha hacia arriba.';

  @override
  String get addToHomeInApp => 'Navegador integrado en la app';

  @override
  String get addToHomeOtherBrowser => 'Otro navegador';

  @override
  String get addToHomeScreenshotNote => 'Toca el botón marcado con un círculo en tu navegador';

  @override
  String get addToHomeAddressBar => 'Barra de direcciones';

  @override
  String get addToHomeChromeShare => 'Toca el icono de compartir junto a la barra de direcciones';

  @override
  String get addToHomeChromeShareHint => 'No el menú «⋯» ni «Compartir Chrome»';

  @override
  String get addToHomeChromeScroll => '¿No lo ves? Expande la hoja para compartir y desplázate hacia abajo.';

  @override
  String get addToHomeSafariShare => 'Toca el icono de compartir en Safari';

  @override
  String get addToHomeFirefoxShare => 'Toca el icono de compartir en la barra de direcciones';

  @override
  String get addToHomeIpadMore => 'En iPad, si no ves esta opción, toca primero «Más» en la hoja para compartir';

  @override
  String get addToHomeSelectAdd => 'Toca «Añadir a la pantalla de inicio»';

  @override
  String get addToHomeShareMore =>
      'Si solo ves una fila de iconos, toca primero «Ver más». En versiones anteriores, desplázate hacia abajo.';

  @override
  String get addToHomeIosConfirm =>
      'Si hay un interruptor «Abrir como app web», déjalo activado. Luego toca «Añadir» arriba a la derecha.';

  @override
  String get addToHomeOpenTitle => 'Ve a tu pantalla de inicio y toca el icono nuevo';

  @override
  String addToHomeMenu(String browser) {
    return 'Toca el menú de $browser';
  }

  @override
  String get addToHomeChromeInstall => 'Instalar y crear acceso directo → Instalar';

  @override
  String get addToHomeChromeInstallHint =>
      'En versiones anteriores puede decir «Añadir a pantalla de inicio» o «Instalar aplicación». Elige Instalar, no Crear acceso directo.';

  @override
  String get addToHomeFirefoxInstallHint =>
      'Después sigue las indicaciones del teléfono. Si solo ves «Añadir a la pantalla de inicio», puede que solo cree un acceso directo del navegador.';

  @override
  String get addToHomeTrouble => '¿No encuentras «Añadir a la pantalla de inicio»?';

  @override
  String get addToHomeSafariTrouble =>
      'Desliza hacia arriba la hoja para compartir para ver más acciones. ¿Sigues sin verla? Toca «Editar acciones» al final.';

  @override
  String addToHomeExternalTitle(String browser) {
    return 'Ábrela primero en $browser';
  }

  @override
  String addToHomeExternalHint(String browser) {
    return 'Copia la dirección de la iglesia, pégala en la barra de direcciones de $browser y sigue con la guía';
  }

  @override
  String get addToHomeEmbeddedHint =>
      'Estás viendo esta página dentro de una app. Cambia primero al navegador del teléfono.';

  @override
  String get addToHomeUnknownHint => 'Prueba los pasos de abajo';

  @override
  String addToHomeCopiedForBrowser(String browser) {
    return 'Copiado. Abre $browser y pégalo en la barra de direcciones.';
  }

  @override
  String get addToHomePhoneOnly =>
      'Abre la dirección de la iglesia en el teléfono y luego añádela a la pantalla de inicio';

  @override
  String get addToHomeNotificationsAfter =>
      'Después de abrirla desde la pantalla de inicio, activa las notificaciones en Configuración para recibir avisos de tus servicios';

  @override
  String get addToHomeIosShare => 'Compartir';

  @override
  String get addToHomeIosAdd => 'Añadir';

  @override
  String addToHomeIosOpen(String name) {
    return 'Toca el icono «$name» del teléfono para abrirla y vuelve a iniciar sesión';
  }

  @override
  String get addToHomeAndroidAdd => 'Añadir a la pantalla de inicio';

  @override
  String get addToHomeAndroidInstall => 'Instalar';

  @override
  String addToHomeAndroidOpen(String name) {
    return 'Toca el icono «$name» del teléfono para abrirla';
  }

  @override
  String get addToHomeCardBody => 'Ábrela con un toque y recibe avisos de tus servicios';

  @override
  String get addToHomeCardHide => 'No volver a mostrar';

  @override
  String get notifNeedsHomeScreen => 'Para recibir notificaciones, primero añádela a la pantalla de inicio';

  @override
  String get churchLink => 'Enlace de la página de inicio';

  @override
  String get churchLinkNone => 'Sin definir';

  @override
  String get churchLinkTitle => 'Título';

  @override
  String get churchLinkBody => 'Descripción (opcional)';

  @override
  String get churchLinkUrl => 'Enlace';

  @override
  String get churchLinkNeedsTitle => 'Escribe un título';

  @override
  String get churchLinkNeedsHttps => 'Escribe un enlace que empiece por https://';

  @override
  String get churchLinkRemove => 'Quitar el enlace de la página de inicio';

  @override
  String get churchLinkRemoved => 'Enlace de la página de inicio quitado';

  @override
  String get churchLinkOpens => 'Se abre en el navegador';

  @override
  String get linkSource => 'Actualizar cada día (opcional)';

  @override
  String get linkSourceUrl => 'URL del contenido (JSON)';

  @override
  String get linkFetchTime => 'Hora de la actualización diaria';

  @override
  String get linkSourceFooter => 'Una vez al día, a la hora indicada, se sustituye por el del día.';

  @override
  String get linkSourceFormat => 'Sobre el formato';

  @override
  String linkSourceUpdated(String time) {
    return 'Última actualización: $time';
  }

  @override
  String linkSourceFailed(String reason) {
    return 'Falló la última descarga: $reason';
  }

  @override
  String linkSourceFetched(String title) {
    return 'Guardado. Se obtuvo «$title».';
  }

  @override
  String get linkErrTimeout => 'El sitio no respondió en 30 segundos';

  @override
  String get linkErrTooLarge => 'El contenido supera los 64 KB';

  @override
  String get linkErrBadFormat => 'El contenido no es un JSON completo con fecha, título, texto y enlace';

  @override
  String get linkErrNotHttps => 'La URL o una redirección no es https';

  @override
  String linkErrHttp(String status) {
    return 'El sitio devolvió un error ($status)';
  }

  @override
  String get linkErrNetwork => 'No se pudo acceder al sitio';

  @override
  String get linkErrUnknown => 'Algo salió mal. Inténtalo de nuevo.';

  @override
  String get webhook => 'Conectar otros sistemas';

  @override
  String get webhookRowSub => 'Por ejemplo, para pasar los cambios a un grupo de LINE';

  @override
  String get webhookUrl => 'URL del webhook';

  @override
  String get webhookNeedsHttps => 'Escribe una URL que empiece por https://';

  @override
  String get webhookCalendar => 'Cambios en el calendario';

  @override
  String get webhookCalendarHint => 'Eventos añadidos, editados o eliminados';

  @override
  String get webhookRoster => 'Cambios en la programación';

  @override
  String get webhookRosterHint => 'Los cambios hechos en pocos minutos se envían juntos';

  @override
  String get webhookWhichEvents => 'Qué eventos';

  @override
  String get webhookWhichEventsAll => 'Todos';

  @override
  String get webhookEventsAll => 'Todos los eventos';

  @override
  String webhookWhichEventsCount(int count) {
    return '$count elegidos';
  }

  @override
  String get webhookWeekly => 'Programación semanal';

  @override
  String get webhookWeeklyOff => 'Desactivado';

  @override
  String get webhookWeeklyFooter => 'Cada semana envía a la URL del webhook la programación de los próximos 7 días';

  @override
  String get webhookWeeklySendNow => 'Enviar ahora';

  @override
  String get webhookWeeklySendNowFooter =>
      'Envía ahora una vez la programación de los próximos 7 días; la semanal se sigue enviando';

  @override
  String get webhookWeeklySendBusy => 'Ya se está enviando. Inténtalo de nuevo en un momento';

  @override
  String get webhookWeeklyDay => 'Día';

  @override
  String webhookWeeklyWeekday(String weekday) {
    return '$weekday';
  }

  @override
  String webhookWeeklyWhen(String day, String hour) {
    return '$day, $hour';
  }

  @override
  String get webhookWeeklyHour => 'Hora';

  @override
  String get webhookWhen => 'Cuándo enviar';

  @override
  String get webhookWhenNow => 'Enseguida';

  @override
  String webhookWhenDaily(String hour) {
    return 'Cada día, $hour';
  }

  @override
  String get webhookWhenNowFooter => 'Los cambios se envían en pocos minutos';

  @override
  String get webhookWhenDailyFooter => 'Los cambios de un día se envían en un solo aviso a esta hora';

  @override
  String get webhookWeeklyServices => 'Qué cultos';

  @override
  String get webhookFooter =>
      'Cuando cambia el calendario o la programación, Martha, sit envía lo que cambió a esta URL y también puede enviar la programación una vez por semana. Recíbelo con una herramienta como n8n o Make para pasarlo a un grupo de LINE o a otro sitio.';

  @override
  String get webhookGuide => 'Guía de configuración';

  @override
  String get webhookTest => 'Enviar prueba';

  @override
  String webhookLast(String time, String result) {
    return 'Último envío: $time · $result';
  }

  @override
  String get webhookOk => 'Correcto';

  @override
  String webhookHttp(String status) {
    return 'Respondió $status';
  }

  @override
  String get webhookTimeout => 'Se agotó el tiempo';

  @override
  String get webhookNetwork => 'No se pudo conectar';

  @override
  String get webhookRotate => 'Cambiar el secreto';

  @override
  String get webhookRotateTitle => '¿Cambiar el secreto?';

  @override
  String get webhookRotateMessage =>
      'El secreto anterior deja de funcionar enseguida. Quien lo reciba tendrá que usar el nuevo.';

  @override
  String get webhookRotateAction => 'Cambiar';

  @override
  String get webhookSecretTitle => 'Secreto de firma';

  @override
  String get webhookSecretShow => 'Mostrar';

  @override
  String get webhookSecretHide => 'Ocultar';

  @override
  String get webhookSecretFooter => 'Usa este secreto para comprobar que las notificaciones vienen de Martha, sit.';

  @override
  String get webhookCopySecret => 'Copiar';

  @override
  String get webhookSecretCopied => 'Secreto copiado';

  @override
  String get webhookSecretChanged => 'Secreto cambiado';

  @override
  String get webhookOff => 'Desconectar';

  @override
  String get webhookOffTitle => '¿Desconectar?';

  @override
  String get webhookOffMessage => 'Se eliminarán la URL y el secreto. Tendrás que configurarlo de nuevo.';

  @override
  String get webhookOffAction => 'Desconectar';

  @override
  String get exportData => 'Exportar datos';

  @override
  String get exported => 'Exportado';

  @override
  String get exportCsvFile => 'Programacion.csv';

  @override
  String get exportCsvDate => 'Fecha';

  @override
  String get exportCsvService => 'Culto o evento';

  @override
  String get exportCsvRole => 'Función';

  @override
  String get exportCsvPeople => 'Equipo';

  @override
  String get errMoveInvalid => 'Este no es un archivo de traslado. Comprueba que elegiste el archivo correcto.';

  @override
  String get errMoveTooLarge =>
      'Más de 2000 personas del equipo o 20 000 programaciones no se pueden trasladar automáticamente. Abre una incidencia de marthasit en GitHub.';

  @override
  String get moveFromSelfHost => 'Trasladar desde la versión anterior';

  @override
  String get moveIntro =>
      'Ejecuta el comando de traslado en la Cloud Shell de la versión anterior (church-staff-pwa) y sube el archivo de traslado que genera. La iglesia solo se crea cuando confirmes la vista previa.';

  @override
  String get movePickFile => 'Elegir archivo de traslado';

  @override
  String get moveHowTo => 'Cómo crear el archivo de traslado';

  @override
  String get moveReading => 'Leyendo el archivo de traslado…';

  @override
  String get moveContents => 'Contenido del archivo de traslado';

  @override
  String get moveMembers => 'Equipo';

  @override
  String moveMembersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas',
      one: '1 persona',
    );
    return '$_temp0';
  }

  @override
  String get moveRosters => 'Programación';

  @override
  String moveRostersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count programaciones',
      one: '1 programación',
    );
    return '$_temp0';
  }

  @override
  String get moveServices => 'Cultos';

  @override
  String get moveWhoAmI => '¿Cuál eres tú?';

  @override
  String get moveWhoAmIFooter =>
      'Elígete para llevar tus servicios y pequeños grupos de la versión anterior a esta cuenta. Si no, el tú anterior pasa a ser otra persona que aún no ha iniciado sesión.';

  @override
  String get moveCreate => 'Crear iglesia y trasladar';

  @override
  String moveDone(String church) {
    return 'Se creó «$church»';
  }

  @override
  String get noAccount => 'Sin cuenta';

  @override
  String noAccountCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas sin cuenta',
      one: '1 persona sin cuenta',
    );
    return '$_temp0';
  }

  @override
  String claimTitle(String church) {
    return '¿Unirte a $church?';
  }

  @override
  String get claimBody => 'Tus servicios anteriores se han trasladado a Martha, sit.';

  @override
  String claimByNameTitle(String name) {
    return '¿Eres «$name» en la programación?';
  }

  @override
  String claimByNameBody(String name) {
    return 'Si es así, lo que tiene programado «$name» y sus cultos pasan a ser tuyos';
  }

  @override
  String claimSmallGroups(String groups) {
    return 'Pequeños grupos: $groups';
  }

  @override
  String claimServe(String service, String duty) {
    return '$service: $duty';
  }

  @override
  String get claimByNameYes => 'Soy yo';

  @override
  String get claimByNameNo => 'No soy yo';

  @override
  String claimByNameDone(String name) {
    return 'La programación de «$name» ahora es tuya';
  }

  @override
  String get claimJoin => 'Unirme';

  @override
  String get claimDecline => 'No unirme';

  @override
  String get movedPasswordNote =>
      '¿Trasladaste desde la versión anterior? Regístrate con una cuenta nueva y el mismo correo. Si es una dirección de Google, también puedes iniciar sesión con Google.';

  @override
  String get pendingDelete => 'Eliminar este registro';

  @override
  String pendingDeleteTitle(String name) {
    return '¿Eliminar el registro de «$name»?';
  }

  @override
  String get pendingDeleteBody => 'Ya no podrá reclamarlo con su correo. Su nombre se queda en la programación.';

  @override
  String get pendingDeleted => 'Eliminado';

  @override
  String get pendingRenamed => 'Nombre cambiado';

  @override
  String get claimAskEntry => '¿Ya estás en la programación?';

  @override
  String get claimAskPick => '¿Cuál eres tú?';

  @override
  String claimAskTitle(String name) {
    return '¿Eres «$name»?';
  }

  @override
  String claimAskBody(String name) {
    return 'Cuando un administrador lo confirme, lo que tiene programado «$name» y sus cultos pasan a ser tuyos';
  }

  @override
  String get claimAskSend => 'Enviar';

  @override
  String claimAskWaiting(String name) {
    return 'Esperando a que un administrador confirme que eres «$name»';
  }

  @override
  String claimAsksCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas dicen que están en la programación',
      one: '1 persona dice que está en la programación',
    );
    return '$_temp0';
  }

  @override
  String claimAskSays(String name) {
    return 'Dice que es «$name»';
  }

  @override
  String get claimAskConfirm => 'Confirmar';

  @override
  String claimAskConfirmLabel(String name) {
    return 'Confirmar a $name';
  }

  @override
  String claimAskDenyLabel(String name) {
    return 'Rechazar a $name';
  }

  @override
  String get claimAskDenied => 'Rechazado';

  @override
  String get mergePending => 'Combinar con alguien del equipo sin cuenta';

  @override
  String get mergePendingFooter => 'Si ya estaba en la programación, al combinar se recupera lo que sirve';

  @override
  String get mergePendingPick => 'Elige a alguien del equipo sin cuenta';

  @override
  String mergePendingTitle(String pending, String member) {
    return '¿$pending y $member son la misma persona?';
  }

  @override
  String mergePendingSameName(String name) {
    return '¿Estos dos $name son la misma persona?';
  }

  @override
  String get mergePendingBody => 'Una vez combinados, no se pueden separar';

  @override
  String get presetIdentities => 'Rol en la iglesia al unirse';

  @override
  String mergePendingIdentities(String name, String identities, String member) {
    return 'Los roles fijados de antemano para $name ($identities) se añadirán a $member';
  }

  @override
  String get mergePendingAction => 'Combinar';

  @override
  String get merged => 'Combinados';

  @override
  String get mergeSuggestion => 'También aparece con este nombre, sin cuenta';

  @override
  String mergeSuggestionLabel(String name) {
    return 'Combinar a $name';
  }

  @override
  String get fundingTitle => 'El apoyo de este mes';

  @override
  String fundingProgress(String available, String target) {
    return '$available / $target';
  }

  @override
  String fundingBalanceShort(String amount) {
    return 'Hasta ahora faltan $amount';
  }

  @override
  String get fundingBalanceEven => 'Hasta ahora, ingresos y gastos están igualados';

  @override
  String fundingBalanceOver(String amount) {
    return 'Hasta ahora hay $amount de más';
  }

  @override
  String fundingBalanceOverMonths(String amount, int months) {
    String _temp0 = intl.Intl.pluralLogic(
      months,
      locale: localeName,
      other: '$months meses más',
      one: '1 mes más',
    );
    return 'Hasta ahora hay $amount de más, suficiente para cerca de $_temp0';
  }

  @override
  String fundingCarried(String amount) {
    return 'Incluye $amount que vienen de meses anteriores';
  }

  @override
  String get fundingCosts => 'Gastos del servidor';

  @override
  String fundingTarget(String amount) {
    return 'Meta mensual $amount';
  }

  @override
  String get fundingTargetUpdating => 'Actualizando la meta mensual…';

  @override
  String get fundingCostsHeader => 'Gastos';

  @override
  String get fundingCostsFooter =>
      'Actualízalos cuando cambien los precios. Escribe lo que se pagó de verdad. Los conceptos anuales se reparten por igual entre los meses; uno único cuenta solo en el mes en que se pagó, y si se paga a final de mes puedes poner el mes siguiente. Los nombres e importes se publican en la página de apoyo.';

  @override
  String get supportRecords => 'Pagos de apoyo';

  @override
  String supportRecordsMonth(String month, int count) {
    return '$month: $count';
  }

  @override
  String get supportKindAll => 'Todos';

  @override
  String get supportKindOnce => 'Único';

  @override
  String get supportKindMonthly => 'Mensual';

  @override
  String get paidOnWeb => 'Sitio web';

  @override
  String get supportRefunded => 'Reembolsado';

  @override
  String supportMonthSplit(String once, String monthly) {
    return 'Único $once · Mensual $monthly';
  }

  @override
  String get supportRecordsNone => 'Todavía no hay pagos de apoyo';

  @override
  String get fundingMonthsHeader => 'Últimos meses';

  @override
  String fundingMonthValue(String received, String target) {
    return '$received / $target';
  }

  @override
  String get costAdd => 'Añadir concepto';

  @override
  String get costEdit => 'Concepto de gasto';

  @override
  String get costName => 'Nombre';

  @override
  String get costAmount => 'Importe';

  @override
  String get costPerMonth => 'Mensual';

  @override
  String get costPerYear => 'Anual';

  @override
  String get costPerOnce => 'Único';

  @override
  String get costPaidMonth => 'Mes de pago (por ejemplo 2026-10)';

  @override
  String get costStartMonth => 'Cuenta desde el mes (por ejemplo 2026-11; vacío es 2026-10)';

  @override
  String costValueOnce(String amount) {
    return '$amount · único';
  }

  @override
  String costValueMonth(String amount) {
    return '$amount · mensual';
  }

  @override
  String costValueYear(String amount) {
    return '$amount · anual';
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
  String get fundingWhereItGoes => 'En qué se usa cada mes';

  @override
  String get fundingYearlySplit => 'Los gastos anuales se reparten entre los meses';

  @override
  String get fundingRatesBy => 'Tipos de cambio: Exchange Rate API';

  @override
  String get fundingSpent => 'Gastos';

  @override
  String get fundingReceivedAll => 'Apoyo recibido';

  @override
  String get fundingDetailShort => 'Faltan';

  @override
  String get fundingDetailOver => 'De más';

  @override
  String get importAdvanced => 'Avanzado';

  @override
  String get importCopyPrompt => 'Copiar el prompt para la IA';

  @override
  String get importPromptCopied =>
      'Copiado. Envíalo a una IA junto con la programación y pega aquí el JSON que te responda';

  @override
  String get importPhotoFormatError =>
      'El resultado reconocido no tiene el formato correcto. Vuelve a reconocerlo o usa el JSON avanzado.';

  @override
  String get importJsonSyntaxError => 'JSON no válido. Pega la respuesta completa de la IA.';

  @override
  String get importJsonEdit => 'Editar JSON';

  @override
  String get importJsonArrayRequired => 'Escribe un array JSON';

  @override
  String get importEditDate => 'Editar fecha';

  @override
  String get importEditDuty => 'Editar función';

  @override
  String get importDutyLabel => 'Función';

  @override
  String get importPeopleLines => 'Nombres';

  @override
  String get importAddEventAction => 'Añadir ocasión';

  @override
  String get importEditEvent => 'Editar ocasión';

  @override
  String get importConflict => 'La programación ha cambiado. Revisa de nuevo las diferencias antes de aplicar.';

  @override
  String get importScopeChanged => 'La iglesia o la cuenta cambió. Vuelve a importar.';

  @override
  String importRow(int number) {
    return 'Fila $number';
  }

  @override
  String get importDateLabel => 'Fecha';

  @override
  String get importDateMissing => 'Toca para elegir';

  @override
  String get importFixDuty => 'Corregir función';

  @override
  String get importPeopleArrayHint => 'people debe ser un array de nombres';

  @override
  String get importFixEvent => 'Corregir ocasión';

  @override
  String importChangeDuty(String role, String before, String after) {
    return '$role: $before → $after';
  }

  @override
  String importRemoveEvent(String name) {
    return 'Quitar ocasión: $name';
  }

  @override
  String importChangedColor(String before, String after) {
    return '$before → $after';
  }

  @override
  String get importNoChange => 'No hay cambios en las asignaciones';

  @override
  String get importNoCandidate => 'No se encontró';

  @override
  String importCandidates(String names) {
    return 'Sugeridos: $names';
  }

  @override
  String get importNamesNoMatch => 'Nombres sin asignar';

  @override
  String get importNamesMatched => 'Asignados';

  @override
  String get importGuestsHeader => 'No son del equipo, solo el nombre';

  @override
  String importFromPhoto(String name) {
    return 'En la programación pone «$name»';
  }

  @override
  String importAddStaffTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Añadir $count miembros del equipo',
      one: 'Añadir 1 miembro del equipo',
    );
    return '$_temp0';
  }

  @override
  String get importRepairSettings => 'Corregir la configuración de la iglesia (opcional)';

  @override
  String get importNoSettingsChange => 'Esto no cambia al equipo ni la configuración de la iglesia';

  @override
  String importAddConfiguredDuty(String role, String service) {
    return 'Añadir «$role» a las funciones de $service';
  }

  @override
  String importAddCommonEvent(String name, String service) {
    return 'Añadir «$name» a las ocasiones frecuentes de $service';
  }

  @override
  String importNotCommonEvent(String name) {
    return 'No es una ocasión frecuente: $name';
  }

  @override
  String get importChangesHeader => 'Cambios que se aplicarán';

  @override
  String importSummaryAdd(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nuevas',
      one: '1 nueva',
    );
    return '$_temp0';
  }

  @override
  String importSummaryChange(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cambios',
      one: '1 cambio',
    );
    return '$_temp0';
  }

  @override
  String importSummaryReplace(String names) {
    return 'Reemplaza $names';
  }

  @override
  String get importBlankHeader => 'Funciones en blanco en la programación';

  @override
  String importBlankNone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count días en blanco, sin programar',
      one: '1 día en blanco, sin programar',
    );
    return '$_temp0';
  }

  @override
  String importBlankSome(int scheduled, int off) {
    return '$scheduled por definir, $off sin programar';
  }

  @override
  String importBlankAll(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count días por definir',
      one: '1 día por definir',
    );
    return '$_temp0';
  }

  @override
  String importBlankDays(String role) {
    return '$role: días en blanco';
  }

  @override
  String importBlankHint(String role) {
    return 'Marca los días en que hace falta $role';
  }

  @override
  String get importBlankOff => 'Sin programar';

  @override
  String importSummaryDrop(int count) {
    return '$count sin programar';
  }

  @override
  String importOffMovedRow(String day) {
    return 'Reunión movida al $day';
  }

  @override
  String importOffRead(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se leyeron $count nombres',
      one: 'Se leyó 1 nombre',
    );
    return '$_temp0';
  }

  @override
  String get importKeepOriginal => 'Mantener el actual';

  @override
  String importKeepToggleLabel(String name) {
    return 'Aplicar los cambios a $name';
  }

  @override
  String importRequiredField(String field) {
    return 'Escribe $field';
  }

  @override
  String get importColor => 'Color';

  @override
  String get importIssueRowObject => 'Cada fila necesita una fecha y funciones';

  @override
  String get importIssueRowFields => 'Una fila solo puede tener fecha, funciones y ocasiones';

  @override
  String get importIssueDate => 'Escribe una fecha válida, como 2026-12-06';

  @override
  String get importIssueDuplicateDate => 'Fecha duplicada. Únelas en una sola fila.';

  @override
  String get importIssueDutiesArray => 'Las funciones deben ser una lista entre [ ]';

  @override
  String importIssueDutyFields(int index) {
    return 'Función $index: solo puede tener el nombre de la función y las personas';
  }

  @override
  String importIssueRole(int index) {
    return 'Función $index: necesita un nombre que no use otra función';
  }

  @override
  String importIssuePeopleArray(int index) {
    return 'Función $index: los nombres deben ser una lista sin nombres vacíos; usa [] si nadie sirve';
  }

  @override
  String importIssueDuplicatePeople(int index) {
    return 'Función $index: hay un nombre repetido';
  }

  @override
  String get importIssueEventsArray => 'Las ocasiones deben ser una lista entre [ ]';

  @override
  String importIssueEventObject(int index) {
    return 'Ocasión $index: necesita un nombre y un color';
  }

  @override
  String importIssueEventName(int index) {
    return 'Ocasión $index: necesita un nombre que no use otra ocasión';
  }

  @override
  String importIssueEventColor(int index) {
    return 'Elige un color para la ocasión $index';
  }

  @override
  String get appRunningVersion => 'Versión actual';

  @override
  String appVersionWithFix(String version, int patch) {
    return '$version · corrección $patch';
  }

  @override
  String get appVersionDevelopment => 'Compilación de desarrollo (aún sin versión publicada)';

  @override
  String get updateRequiredTitle => 'Actualiza Martha, sit';

  @override
  String get updateRequiredBody => 'Esta versión es demasiado antigua. Actualízala para seguir usando la app.';

  @override
  String updateRequiredOpen(String store) {
    return 'Actualizar en $store';
  }

  @override
  String get updateRequiredWebBody => 'Esta versión es demasiado antigua. Recarga para seguir usando la app.';

  @override
  String get updateRequiredWebReload => 'Recargar';

  @override
  String get appUpdateCheck => 'Buscar actualizaciones';

  @override
  String get appUpdateChecking => 'Comprobando…';

  @override
  String get appUpdateApply => 'Recargar';

  @override
  String get appUpdateApplying => 'Actualizando…';

  @override
  String get saving => 'Guardando…';

  @override
  String get notSaved => 'Sin guardar';

  @override
  String get appUpdateCurrent => 'Tienes la última versión';

  @override
  String get appUpdateReady => 'Hay una versión nueva disponible';

  @override
  String get appUpdateFinishEditing => 'Tienes cambios sin guardar. Guárdalos y luego actualiza.';

  @override
  String get appUpdateFinishEditingNote => 'Primero guarda lo que estás editando';

  @override
  String get appUpdateFailed => 'No se pudo actualizar. Revisa tu conexión e inténtalo de nuevo.';

  @override
  String get appUpdateScopeChanged => 'La cuenta o la iglesia cambió. Busca actualizaciones de nuevo.';

  @override
  String get appUpdateCheckFirst => 'Primero busca actualizaciones';

  @override
  String get rosterShowMore => 'Mostrar más';

  @override
  String get rosterShowPrevious => 'Programaciones anteriores';

  @override
  String get rosterNoEarlier => 'No hay programaciones anteriores';

  @override
  String get pickerGuestNames => 'Escritos antes';

  @override
  String get serviceSettingsSaved => 'Culto actualizado';

  @override
  String get serviceSyncOriginalEvent => 'Ocasión original';

  @override
  String get serviceSyncOriginalDuty => 'Función original';

  @override
  String serviceFutureSyncTitle(String from, String to) {
    return 'Sincronizar «$from» con «$to»';
  }

  @override
  String serviceFutureSyncSaved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se sincronizaron $count programaciones futuras',
      one: 'Se sincronizó 1 programación futura',
    );
    return '$_temp0';
  }

  @override
  String get serviceSyncFutureRosters => 'Sincronizar programaciones futuras';

  @override
  String get rosterFutureChangesNone => 'Ninguna programación futura necesita cambios';

  @override
  String get rosterFutureChangesFooter => 'Solo se cambian las programaciones guardadas a partir de mañana';

  @override
  String get rosterFutureChangesConflict => 'Ya hay un elemento con el mismo nombre. Cámbialo primero.';

  @override
  String get rosterApplyFutureChanges => 'Aplicar cambios';

  @override
  String get rosterRemoveFutureGuest => 'No en fechas posteriores';

  @override
  String rosterRemoveFutureGuestTitle(String name) {
    return 'Quitar a «$name» de fechas posteriores';
  }

  @override
  String rosterFutureGuestRemoved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se quitó de $count fechas',
      one: 'Se quitó de 1 fecha',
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
  String get errConflict => 'Alguien del equipo acaba de cambiar esto. Recarga y vuelve a hacer tu cambio.';

  @override
  String get errOfflineReadOnly => 'Estás sin conexión. Conéctate para guardar los cambios.';

  @override
  String get errTooManyChanges =>
      'Puedes cambiar hasta 500 programaciones a la vez. Haz los cambios en lotes más pequeños.';

  @override
  String get errTooManyLedDuties => 'Has llegado al límite de lo que puedes dirigir. No se puede añadir otro servicio.';

  @override
  String get errDutyHasLead => 'Este servicio ya tiene un responsable.';

  @override
  String get undoDone => 'Deshecho';

  @override
  String get undoFailed => 'No se pudo deshacer. Inténtalo de nuevo.';

  @override
  String get offlineReadOnlyBanner => 'Sin conexión. Se muestra lo último cargado. Conéctate para guardar los cambios.';

  @override
  String get calendarCached => 'Se muestra lo último cargado';

  @override
  String calendarReadAt(String time) {
    return 'Actualizado a las $time';
  }

  @override
  String get calDescription => 'Detalles del evento';

  @override
  String get calDuplicate => 'Duplicar evento';

  @override
  String get calPastEvents => 'Eventos anteriores';

  @override
  String get homeUpcomingEvents => 'Próximos eventos';

  @override
  String get homeServicesViewAll => 'Ver todo';

  @override
  String get allServicesTitle => 'Todos los cultos';

  @override
  String get linkErrNotToday => 'La fuente aún no ha publicado el contenido de hoy';

  @override
  String linkSourceToday(String reason) {
    return 'El contenido de hoy no se actualizó: $reason';
  }

  @override
  String get linkSourceRetry => 'Actualizar ahora';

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
    return '$name (tú)';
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
  String get churchStatus => 'Estado';

  @override
  String get timeZone => 'Zona horaria';

  @override
  String timeZoneChangeTitle(String city) {
    return '¿Cambiar a la hora de $city?';
  }

  @override
  String get timeZoneChangeBody =>
      'Las horas de los eventos se mostrarán en la nueva zona horaria. Las fechas de la programación no cambian.';

  @override
  String timeZoneChange(String city) {
    return 'Cambiar a la hora de $city';
  }

  @override
  String churchLocalTime(String city) {
    return 'Hora local de la iglesia ($city)';
  }

  @override
  String calendarTimeZoneDiffers(String zone, String city) {
    return 'Este calendario está en $zone, no en la zona horaria de la iglesia ($city). Las horas del calendario siguen la zona horaria de la iglesia.';
  }

  @override
  String get cityAuckland => 'Auckland';

  @override
  String get citySydney => 'Sídney';

  @override
  String get cityMelbourne => 'Melbourne';

  @override
  String get cityTokyo => 'Tokio';

  @override
  String get citySeoul => 'Seúl';

  @override
  String get cityTaipei => 'Taipéi';

  @override
  String get cityHongKong => 'Hong Kong';

  @override
  String get citySingapore => 'Singapur';

  @override
  String get cityKualaLumpur => 'Kuala Lumpur';

  @override
  String get cityLondon => 'Londres';

  @override
  String get cityToronto => 'Toronto';

  @override
  String get cityNewYork => 'Nueva York';

  @override
  String get cityChicago => 'Chicago';

  @override
  String get cityDenver => 'Denver';

  @override
  String get cityVancouver => 'Vancouver';

  @override
  String get cityLosAngeles => 'Los Ángeles';

  @override
  String get cityBrisbane => 'Brisbane';

  @override
  String get cityBangkok => 'Bangkok';

  @override
  String get cityJakarta => 'Yakarta';

  @override
  String get cityBerlin => 'Berlín';

  @override
  String get cityParis => 'París';

  @override
  String get cityPhoenix => 'Phoenix';

  @override
  String get cityHonolulu => 'Honolulu';

  @override
  String get cityGuam => 'Guam';

  @override
  String get cityBeijing => 'Pekín';

  @override
  String get cityManila => 'Manila';

  @override
  String get cityPerth => 'Perth';

  @override
  String get citySaoPaulo => 'São Paulo';

  @override
  String get cityRome => 'Roma';

  @override
  String get cityMadrid => 'Madrid';

  @override
  String get cityLisbon => 'Lisboa';

  @override
  String get cityBuenosAires => 'Buenos Aires';

  @override
  String get signInMethods => 'Métodos de inicio de sesión';

  @override
  String get signInMethodPassword => 'Correo y contraseña';

  @override
  String get linkGoogle => 'Vincular una cuenta de Google';

  @override
  String get linkedGoogle => 'Cuenta de Google vinculada';

  @override
  String get linkApple => 'Vincular una cuenta de Apple';

  @override
  String get linkedApple => 'Cuenta de Apple vinculada';

  @override
  String get unlink => 'Desvincular';

  @override
  String unlinkTitle(String method) {
    return '¿Desvincular $method?';
  }

  @override
  String unlinkBody(String email) {
    return 'Ya no podrás iniciar sesión en esta cuenta con $email';
  }

  @override
  String get errCredentialInUse =>
      'Esa cuenta ya tiene su propia cuenta de Martha, sit. Para vincularla, inicia sesión con ella y elimina primero esa cuenta.';

  @override
  String get onlineRefundHeader => 'Reembolsos del apoyo en línea';

  @override
  String get onlineRefundFooter =>
      'Después de reembolsar un pago en el back office de ECPay, escribe su número de pedido del comercio para descontarlo de los gastos del servidor';

  @override
  String get onlineRefundAdd => 'Descontar un reembolso';

  @override
  String get onlineRefundOrderNo => 'Número de pedido del comercio (MerchantTradeNo)';

  @override
  String get onlineRefundApply => 'Descontar';

  @override
  String onlineRefunded(String month, String amount) {
    return 'Se descontaron $amount de $month';
  }

  @override
  String get onlineRefundNotFound =>
      'Ningún pago de apoyo en línea tiene ese número de pedido. Compruébalo en el back office de ECPay.';

  @override
  String get photoAiTitle => 'Leer programaciones con IA';

  @override
  String get photoAiBody =>
      'La programación y la lista del equipo de tu iglesia se envían a Gemini de Google para leerlas. Google no las usa para entrenar IA.';

  @override
  String get photoAiAgree => 'Aceptar y continuar';

  @override
  String onlineRefundAlready(String month) {
    return 'Este ya se descontó de $month';
  }

  @override
  String get identitySmallGroupLead => 'Líder de pequeño grupo';

  @override
  String identitySmallGroupLeadOf(String group) {
    return 'Líder del pequeño grupo $group';
  }

  @override
  String canSmallGroupLead(String group) {
    return 'Dirige los eventos de $group, anota su asistencia y añade o quita a su equipo';
  }

  @override
  String get smallGroups => 'Pequeños grupos';

  @override
  String get addSmallGroup => 'Añadir un pequeño grupo';

  @override
  String get smallGroupName => 'Nombre del pequeño grupo';

  @override
  String smallGroupOfService(String service) {
    return 'Un pequeño grupo de $service';
  }

  @override
  String get smallGroupMeets => 'Se reúne';

  @override
  String get meetsNotSet => 'Sin definir';

  @override
  String meetsWeekly(String weekday) {
    return '$weekday, cada semana';
  }

  @override
  String meetsBiweekly(String weekday) {
    return '$weekday, cada dos semanas';
  }

  @override
  String get meetsEveryWeek => 'Cada semana';

  @override
  String get meetsEveryOtherWeek => 'Cada dos semanas';

  @override
  String get meetsEveryMonth => 'Cada mes';

  @override
  String meetsMonthly(String weeks, String weekday) {
    return 'Cada mes: $weekday, semanas $weeks';
  }

  @override
  String meetsWeekOfMonth(int n, String weekday) {
    return '$weekday, semana $n';
  }

  @override
  String get serviceStartWeek => 'Desde';

  @override
  String get thisWeek => 'Esta semana';

  @override
  String get nextWeek => 'La semana que viene';

  @override
  String get weekAfterNext => 'En dos semanas';

  @override
  String get nextMeeting => 'Próxima reunión';

  @override
  String get assignSmallGroupLead => 'Asignar un líder';

  @override
  String get smallGroupLeadUnassigned => 'Ninguno';

  @override
  String get deleteSmallGroup => 'Eliminar pequeño grupo';

  @override
  String deleteSmallGroupTitle(String name) {
    return '¿Eliminar «$name»?';
  }

  @override
  String smallGroupDeleted(String name) {
    return 'Se eliminó «$name»';
  }

  @override
  String get attendance => 'Asistencia';

  @override
  String get attendanceSub => 'A quien la anota se le recuerda a las 21:00 del mismo día';

  @override
  String get attendanceHeader => 'Asistencia';

  @override
  String attendanceCount(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString personas',
      one: '1 persona',
    );
    return '$_temp0';
  }

  @override
  String get attendanceMissing => 'Sin anotar';

  @override
  String get attendanceNone => 'Sin reunión';

  @override
  String get attendanceFill => 'Anotar asistencia';

  @override
  String get attendanceCountField => 'Cuántos vinieron';

  @override
  String get attendanceNote => 'Nota';

  @override
  String get attendanceNewcomersField => 'Nuevos';

  @override
  String get attendanceDecisionsField => 'Decisiones';

  @override
  String attendanceNewcomers(int count) {
    return 'Nuevos $count';
  }

  @override
  String attendanceDecisions(int count) {
    return 'Decisiones $count';
  }

  @override
  String get attendanceExtrasOver => 'No puede ser más que los que vinieron';

  @override
  String attendanceNoDuty(String duties) {
    return 'Nadie en $duties ese día';
  }

  @override
  String get attendanceNoMeeting => 'No nos reunimos';

  @override
  String get attendanceNoDays => 'Todavía no hay reuniones que anotar';

  @override
  String get attendanceNoMeets => 'Todavía no hay horario de reunión';

  @override
  String get attendanceOtherDay => 'Anotar otra fecha';

  @override
  String get attendanceOff => 'Desactivada';

  @override
  String get fill => 'Anotar';

  @override
  String get attendanceListedOnDay => 'Las reuniones aparecen aquí el mismo día';

  @override
  String get attendanceSetFillers => 'Elegir quién informa';

  @override
  String attendanceOverviewMissing(int count) {
    return '$count sin anotar todavía';
  }

  @override
  String get attendanceOverviewDone => 'Todo anotado';

  @override
  String get attendanceTodayWaiting => 'La de hoy aún no está anotada';

  @override
  String get attendanceRemind => 'Recordar';

  @override
  String get attendanceExport => 'Exportar';

  @override
  String get attendanceCsvFile => 'Asistencia.csv';

  @override
  String get attendanceCsvGroup => 'Reunión';

  @override
  String get attendanceCsvCount => 'Asistencia';

  @override
  String get attendanceCsvNote => 'Nota';

  @override
  String get rosterTable => 'Tabla';

  @override
  String get planWholeTable => 'Ver toda la programación';

  @override
  String get serveCountsTitle => 'Veces que se ha servido';

  @override
  String serveCountsMonths(String from, String to) {
    return '$from–$to';
  }

  @override
  String get serveCountsAll => 'Todos los cultos y eventos';

  @override
  String serveCountsDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days días',
      one: '1 día',
    );
    return '$_temp0';
  }

  @override
  String serveCountsWeeks(int weeks) {
    return '$weeks semanas seguidas';
  }

  @override
  String serveCountsTwice(int duties, int days, String more) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days días',
      one: '1 día',
    );
    String _temp1 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days días',
      one: '1 día',
    );
    String _temp2 = intl.Intl.selectLogic(
      more,
      {
        'true': '$duties funciones, 2 o más en $_temp0',
        'other': '$duties funciones, 2 en $_temp1',
      },
    );
    return '$_temp2';
  }

  @override
  String serveCountsBoth(String weeks, String twice) {
    return '$weeks · $twice';
  }

  @override
  String get serveCountsNone => 'Todavía no hay nadie programado';

  @override
  String get attendanceRemindSent => 'Recordatorio enviado';

  @override
  String attendanceRemindNobody(String names) {
    return 'Nadie puede recibir el recordatorio de $names';
  }

  @override
  String get attendanceRemindNoOne => 'Nadie puede recibir el recordatorio';

  @override
  String attendanceRemindSomeNobody(String names) {
    return 'Recordatorio enviado\nNadie puede recibir el recordatorio de $names';
  }

  @override
  String attendanceInfoLabel(String name) {
    return 'Configuración de informe de $name';
  }

  @override
  String get attendanceRemindSetup => 'Configuración';

  @override
  String get attendanceTogether => 'Se reunió junto con';

  @override
  String attendanceWith(String name) {
    return 'Con $name';
  }

  @override
  String attendanceOf(String name) {
    return 'Asistencia de $name';
  }

  @override
  String get attendanceFillers => 'Informado por';

  @override
  String get ministryAttendanceFillers => 'Quién informa la asistencia';

  @override
  String get gatherings => 'Otras reuniones';

  @override
  String get addGathering => 'Añadir una reunión';

  @override
  String get gatheringName => 'Nombre';

  @override
  String get deleteGathering => 'Eliminar esta reunión';

  @override
  String gatheringDeleted(String name) {
    return 'Se eliminó «$name»';
  }

  @override
  String get attendancePrevWeek => 'Semana anterior';

  @override
  String get attendanceNextWeek => 'Semana siguiente';

  @override
  String get errRemindedToday => 'Ya se recordó hoy';

  @override
  String get errCoverAway => 'Esa persona no puede servir ese día. Pide a otra.';

  @override
  String get errTogetherFilled => 'Un grupo que elegiste ya anotó la asistencia de ese día';

  @override
  String get notifAttendance => 'Recordatorios de asistencia';

  @override
  String get notifAttendanceSub => 'A las 21:00 del día de la reunión y al día siguiente, si nadie la ha anotado';

  @override
  String get churchEntryCanAsk => 'Pide unirte y entrarás cuando un administrador lo acepte.';

  @override
  String get askToJoin => 'Pedir unirme';

  @override
  String askToJoinTitle(String church) {
    return 'Pedir unirme a $church';
  }

  @override
  String get joinNoteLabel => 'Nota para el administrador (opcional)';

  @override
  String get joinNoteHint => 'p. ej. Soy Ming, del equipo de alabanza';

  @override
  String get joinRequestSent => 'Solicitud enviada';

  @override
  String get joinRequestPending => 'Solicitud enviada. Te unirás cuando un administrador la acepte.';

  @override
  String welcomeAskedToJoin(String church) {
    return 'Pediste unirte a $church. Esperando a un administrador.';
  }

  @override
  String get withdrawJoinRequest => 'Cancelar solicitud';

  @override
  String get joinRequestWithdrawn => 'Solicitud cancelada';

  @override
  String get joinRequestRejected => 'Esta solicitud no fue aceptada. Ponte en contacto directamente con la iglesia.';

  @override
  String get askAgain => 'Pedir de nuevo';

  @override
  String get joinVerifyFirst => 'Verifica tu correo para pedir unirte';

  @override
  String joinRequestsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas pidieron unirse',
      one: '1 persona pidió unirse',
    );
    return '$_temp0';
  }

  @override
  String joinRequestAskedOn(String date) {
    return 'Solicitado el $date';
  }

  @override
  String get allowJoin => 'Aceptar';

  @override
  String get declineJoin => 'Rechazar';

  @override
  String allowJoinLabel(String name) {
    return 'Aceptar a $name';
  }

  @override
  String declineJoinLabel(String name) {
    return 'Rechazar la solicitud de $name';
  }

  @override
  String joinAllowedToast(String name) {
    return '$name se unió';
  }

  @override
  String joinDeclinedToast(String name) {
    return 'Se rechazó la solicitud de $name';
  }

  @override
  String get errRequestsClosed =>
      'Esta iglesia no acepta solicitudes para unirse. Pide un enlace de invitación a un administrador.';

  @override
  String get errRequestGone => 'Esta solicitud se canceló o ha caducado';

  @override
  String get takesJoinRequests => 'Solicitudes para unirse';

  @override
  String get takesJoinRequestsFooter =>
      'Cualquiera con este enlace puede pedirlo y se une cuando un administrador lo acepta';

  @override
  String get joinRequestLink => 'Enlace para pedir unirse';

  @override
  String get joinRequestLinkCopied => 'Enlace copiado';

  @override
  String get notifJoinRequest => 'Solicitudes para unirse';

  @override
  String get notifJoinRequestSub => 'Cuando alguien pide unirse a la iglesia';

  @override
  String get notifListEmpty => 'No hay notificaciones en los últimos 30 días';

  @override
  String get notifRead => 'Leído';

  @override
  String get notifMarkAllRead => 'Marcar todo como leído';

  @override
  String get notifDeleteAll => 'Eliminar todo';

  @override
  String get notifSettings => 'Configuración de notificaciones';

  @override
  String get notifUnread => 'Sin leer';

  @override
  String get notifUnreadLabel => 'Notificaciones, algunas sin leer';

  @override
  String get notifJustNow => 'Ahora mismo';

  @override
  String notifMinutesAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'hace $count minutos',
      one: 'hace 1 minuto',
    );
    return '$_temp0';
  }

  @override
  String notifHoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'hace $count horas',
      one: 'hace 1 hora',
    );
    return '$_temp0';
  }

  @override
  String get planWeeksAction => 'Editar';

  @override
  String get planWeeksTitle => 'Organizar la programación';

  @override
  String get planShowPreviousMonth => 'Mostrar el mes anterior';

  @override
  String planWeeksTitleOne(String duty) {
    return 'Organizar $duty';
  }

  @override
  String planNotifyAsk(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '¿Avisar a $count personas?',
      one: '¿Avisar a 1 persona?',
    );
    return '$_temp0';
  }

  @override
  String planNotifyOff(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas no tienen activadas las notificaciones',
      one: '1 persona no tiene activadas las notificaciones',
    );
    return '$_temp0';
  }

  @override
  String get planNotifyNow => 'Avisar';

  @override
  String planNotifyAction(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Avisar a $count',
      one: 'Avisar a 1 persona',
    );
    return '$_temp0';
  }

  @override
  String planUndoTip(String shortcut) {
    return 'Deshacer ($shortcut)';
  }

  @override
  String planNotified(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se avisó a $count personas',
      one: 'Se avisó a 1 persona',
    );
    return '$_temp0';
  }

  @override
  String planNotifiedLater(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se avisará a $count personas a las 7:00',
      one: 'Se avisará a 1 persona a las 7:00',
    );
    return '$_temp0';
  }

  @override
  String planOpenDay(String day) {
    return 'Abrir $day';
  }

  @override
  String pickerMonthCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Sirve $count veces más este mes',
      one: 'Sirve 1 vez más este mes',
    );
    return '$_temp0';
  }

  @override
  String pickerWeeksRunning(int count) {
    return 'Sirvió en cada una de las últimas $count semanas';
  }

  @override
  String pickerNotFilled(String names) {
    return '$names aún no han indicado los días en que no pueden servir';
  }

  @override
  String planEmptyCells(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count vacías',
      one: '1 vacía',
    );
    return '$_temp0';
  }

  @override
  String pickerSameDay(String what) {
    return 'El mismo día: $what';
  }

  @override
  String planDutiesThatDay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count funciones este día',
      one: '1 función este día',
    );
    return '$_temp0';
  }

  @override
  String pickerSameService(String duties) {
    return 'También aquí: $duties';
  }

  @override
  String gettingStartedAs(String identity) {
    return 'Primeros pasos · $identity';
  }

  @override
  String get gettingStartedArrange => 'Organizar la programación';

  @override
  String get gettingStartedArrangeBody => 'Organiza varias semanas y avisa al equipo una sola vez';

  @override
  String get gettingStartedArrangeByName => 'Escribe los nombres, aunque tu equipo aún no se haya unido';

  @override
  String gettingStartedAddStaff(String group) {
    return 'Añadir al equipo de $group';
  }

  @override
  String gettingStartedPlan(String service) {
    return 'Organizar la programación de $service';
  }

  @override
  String gettingStartedMeets(String group) {
    return 'Definir cuándo se reúne $group';
  }

  @override
  String get gettingStartedAddStaffAny => 'Añadir al equipo de un culto';

  @override
  String get gettingStartedSmallGroups => 'Crear pequeños grupos';

  @override
  String get gettingStartedSmallGroupsBody =>
      'Opcional · los líderes añaden a sus propios miembros e informan de la asistencia';

  @override
  String get gettingStartedLogoBody => 'Opcional · aparece en la página de invitación y en el inicio';

  @override
  String get gettingStartedInviteWaiting => 'Invitación enviada, esperando a que se una tu equipo';

  @override
  String get gettingStartedDone => 'Hecho';

  @override
  String gettingStartedNext(String step) {
    return 'Siguiente: $step';
  }

  @override
  String get gettingStartedHide => 'No volver a mostrar';

  @override
  String get guides => 'Guías';

  @override
  String get howToUse => 'Cómo se usa';

  @override
  String get discardChangesTitle => '¿Descartar los cambios?';

  @override
  String get discardChanges => 'Descartar cambios';

  @override
  String get keepEditing => 'Seguir editando';

  @override
  String get ministryEvents => 'Eventos';

  @override
  String get addAnotherLead => 'Añadir otro líder';

  @override
  String get unavailableTitle => 'Días en que no puedo servir';

  @override
  String get phoneCalendar => 'Añadir mis servicios al calendario';

  @override
  String get phoneCalendarIphone => 'Añadir al Calendario del iPhone';

  @override
  String get phoneCalendarMac => 'Añadir al Calendario del Mac';

  @override
  String get phoneCalendarGoogle => 'Usar Google Calendar';

  @override
  String get phoneCalendarFooter => 'Los cambios también aparecen aquí, pero no de inmediato';

  @override
  String get phoneCalendarReset => 'Restablecer enlace';

  @override
  String get phoneCalendarResetFooter => 'Quien tenga el enlace puede ver cuándo sirves: no lo compartas';

  @override
  String get phoneCalendarResetTitle => '¿Restablecer el enlace?';

  @override
  String get phoneCalendarResetMessage =>
      'El enlace anterior dejará de funcionar y tendrás que añadir el calendario otra vez';

  @override
  String get phoneCalendarResetAction => 'Restablecer';

  @override
  String get phoneCalendarResetDone => 'Enlace restablecido';

  @override
  String get linkCopied => 'Enlace copiado';

  @override
  String get phoneCalendarStepSend => 'Envía el enlace a tu computadora';

  @override
  String get phoneCalendarStepOpen => 'Abre Google Calendar en la computadora';

  @override
  String get phoneCalendarStepAdd => 'A la izquierda, junto a «Otros calendarios», haz clic en + y elige «Desde URL»';

  @override
  String get phoneCalendarStepPaste => 'Pega el enlace y haz clic en «Añadir calendario»';

  @override
  String get phoneCalendarGoogleFooter =>
      'No se puede añadir desde la app de Google Calendar, solo desde una computadora. Después también lo verás en el teléfono. Los cambios también aparecen, pero no de inmediato.';

  @override
  String get memberUnavailable => 'Días en que no puede servir';

  @override
  String get unavailableHint =>
      'Toca un día para marcarlo o arrastra sobre varios. Solo lo ven quienes organizan la programación.';

  @override
  String get unavailableMarked => 'Días en que no puedo';

  @override
  String get unavailableNote => 'Motivo';

  @override
  String get unavailableNoteHint => 'Opcional, p. ej. de viaje';

  @override
  String get unavailableNoteFooter =>
      'El motivo es opcional; quienes organizan la programación lo ven al elegir a las personas';

  @override
  String get unavailableAddNote => 'Añadir un motivo';

  @override
  String get unavailableAddNoteAndCan => 'Añadir motivo o funciones disponibles';

  @override
  String get unavailableCanDay => 'Aún disponible este día para';

  @override
  String get unavailableCanDays => 'Aún disponible estos días para';

  @override
  String unavailableCanDo(String duties) {
    return 'Aún disponible para: $duties';
  }

  @override
  String unavailableNoteCanDo(String note, String duties) {
    return '$note · Aún disponible para: $duties';
  }

  @override
  String get pickerCanDo => 'Disponible para esta función';

  @override
  String pickerCanDoBecause(String note) {
    return '$note · Disponible para esta función';
  }

  @override
  String unavailableOverviewCan(String duties) {
    return 'aún disponible para $duties';
  }

  @override
  String unavailableOverviewCanOn(String day, String duties) {
    return '$day: aún disponible para $duties';
  }

  @override
  String unavailableOverviewCanWrap(String text) {
    return ' ($text)';
  }

  @override
  String get unavailableServing => 'Ya sirves en estos días';

  @override
  String get unavailableServingFooter => 'Quien organiza verá que no puedes';

  @override
  String unavailableServedTitle(String day, String duties) {
    return 'Sirves el $day\n$duties';
  }

  @override
  String get unavailableServedMessage => 'Si no puedes, busca antes a alguien que te sustituya o un cambio.';

  @override
  String unavailableDayServing(String day, String duties) {
    return '$day, sirves en: $duties';
  }

  @override
  String get pickerUnavailable => 'No puede servir este día';

  @override
  String pickerUnavailableBecause(String note) {
    return 'No puede servir este día: $note';
  }

  @override
  String swapAway(String name, String day) {
    return '$name no puede servir el $day';
  }

  @override
  String swapAwayBecause(String name, String day, String note) {
    return '$name no puede servir el $day: $note';
  }

  @override
  String swapNotDone(String why) {
    return '$why, no se puede cambiar';
  }

  @override
  String dutyUpdatedUnavailable(String duty, String names) {
    return '$duty actualizada · $names no puede servir este día';
  }

  @override
  String get planAskUnavailable => 'Preguntar por los días en que no pueden servir';

  @override
  String rosterImageTitle(String service, String month) {
    return '$service · $month';
  }

  @override
  String rosterImageChanges(String date, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cambios',
      one: '1 cambio',
    );
    return '$_temp0 desde que se compartió el $date';
  }

  @override
  String rosterImageUpdated(String date) {
    return 'Actualizado desde que se compartió el $date';
  }

  @override
  String rosterImageMarkChanges(String date) {
    return 'Marcar los cambios desde el $date';
  }

  @override
  String get share => 'Compartir';

  @override
  String get planAskWhich => '¿De qué meses preguntar?';

  @override
  String get planAskPick => 'Toca el primer y el último mes';

  @override
  String get planMonthArranged => 'Programado';

  @override
  String get planAskStart => 'Inicio';

  @override
  String get planAskEnd => 'Fin';

  @override
  String planAskNotifyMonths(String months) {
    return 'Preguntar por $months';
  }

  @override
  String planAskConfirm(int count, String months) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '¿Preguntar a $count personas del equipo por los días en que no pueden servir en $months?',
      one: '¿Preguntar a 1 persona del equipo por los días en que no puede servir en $months?',
    );
    return '$_temp0';
  }

  @override
  String planAskMonths(String from, String to) {
    return '$from–$to';
  }

  @override
  String get planAskSend => 'Preguntar';

  @override
  String get homeUnavailableAsked => 'Marca los días en que no puedes servir';

  @override
  String unavailableSendMonth(String month) {
    return 'Enviar $month';
  }

  @override
  String unavailableMonthAllFree(String month) {
    return 'Puedo servir todo $month';
  }

  @override
  String unavailableMonthSent(String month) {
    return '$month enviado';
  }

  @override
  String unavailableMonthsLeft(String months) {
    return 'Falta enviar: $months';
  }

  @override
  String unavailableHomeLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Faltan enviar $count meses',
      one: 'Falta enviar 1 mes',
    );
    return '$_temp0';
  }

  @override
  String get unavailableSent => 'Enviado';

  @override
  String unavailableAskedMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Completa estos $count meses',
      one: 'Completa este mes',
    );
    return '$_temp0';
  }

  @override
  String get unavailableSendNote => 'Completa lo que sepas. Podrás cambiarlo después de enviar.';

  @override
  String planAskRound(String months, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$months · faltan $count por responder',
      one: '$months · falta 1 por responder',
    );
    return '$_temp0';
  }

  @override
  String planAskRoundDone(String months) {
    return '$months · Todos respondieron';
  }

  @override
  String planAskRoundTitle(String months) {
    return 'Días en que no pueden servir, $months';
  }

  @override
  String planAskWaiting(int count) {
    return 'Por responder · $count';
  }

  @override
  String planAskFilledHeader(int count) {
    return 'Respondieron · $count';
  }

  @override
  String planAskDaysOff(String days) {
    return 'No puede servir $days';
  }

  @override
  String get unavailableOverviewTitle => 'Días en que no pueden servir';

  @override
  String unavailableOverviewOff(int count) {
    return 'No pueden algunos días · $count';
  }

  @override
  String unavailableOverviewNoAccount(int count) {
    return 'Sin cuenta · $count';
  }

  @override
  String get unavailableChanged => 'Alguien acaba de cambiarlos. Se muestra lo más reciente.';

  @override
  String get unavailableHintFor => 'Toca un día para marcarlo o arrastra sobre varios.';

  @override
  String unavailableOverviewFree(int count) {
    return 'Libres todos los días · $count';
  }

  @override
  String planAskDaysOffBecause(String days, String note) {
    return 'No puede servir $days: $note';
  }

  @override
  String planAskPartly(String month) {
    return 'Enviado hasta $month';
  }

  @override
  String planAskPartlyDaysOff(String month, String days) {
    return 'Enviado hasta $month · No puede servir $days';
  }

  @override
  String planAskDayWeekday(String date, String weekday) {
    return '$weekday, $date';
  }

  @override
  String get planAskAllFree => 'Libre todos los días';

  @override
  String planAskRemind(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Recordar a estas $count',
      one: 'Recordar a 1 persona',
    );
    return '$_temp0';
  }

  @override
  String get notifSwap => 'Sustituciones y cambios';

  @override
  String get notifSwapSub => 'Sustituciones, cambios y días en que no puedes servir';

  @override
  String get notifEvent => 'Eventos';

  @override
  String get notifEventSub => 'Cuando se añade o se cancela un evento';

  @override
  String get notifNightHold => 'Las notificaciones después de las 22:00 se envían a las 7:00 del día siguiente';

  @override
  String get swapMenu => 'Buscar sustituto o cambio';

  @override
  String get myDutyHere => 'Sirves en';

  @override
  String get swapAskCover => 'No puedo';

  @override
  String get swapAskCoverSub =>
      'Llega a las personas del equipo de la lista que están libres ese día; la primera que diga «Yo me encargo» se queda con la función';

  @override
  String get swapAskSwap => 'Cambiar con otra semana';

  @override
  String get swapAskSwapSub => 'Elige un día y a quien sirve en él; el cambio se hace cuando acepte';

  @override
  String get swapAskAnyone => 'Preguntar a quien esté libre';

  @override
  String get swapAskOne => 'Preguntar a una persona';

  @override
  String get swapAskOneSub => 'Elige a una persona a quien preguntar; es suya cuando diga «Yo me encargo»';

  @override
  String swapSoon(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Solo quedan $days días; avisa también directamente al responsable',
      one: 'Solo queda 1 día; avisa también directamente al responsable',
    );
    return '$_temp0';
  }

  @override
  String get swapSoonToday => 'Te toca servir hoy; avisa también directamente al responsable';

  @override
  String swapPickCoverListed(String duty) {
    return 'Equipo de $duty';
  }

  @override
  String get swapNoOne => 'No hay nadie más a quien preguntar';

  @override
  String swapAskedOne(String name) {
    return 'Preguntaste a $name; es suya cuando diga «Yo me encargo»';
  }

  @override
  String swapPendingOne(String name) {
    return 'Pediste a $name que te sustituya; sin respuesta aún';
  }

  @override
  String swapAskedCover(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Preguntaste a $count personas del equipo; te avisaremos cuando alguien la tome',
      one: 'Preguntaste a 1 persona del equipo; te avisaremos cuando alguien la tome',
    );
    return '$_temp0';
  }

  @override
  String swapAskedSwap(String name) {
    return 'Preguntaste a $name; el cambio se hace cuando acepte';
  }

  @override
  String swapPickTitle(String duty) {
    return '¿Con quién cambiar $duty?';
  }

  @override
  String get swapNoDays => 'Nadie puede cambiar contigo más adelante';

  @override
  String get swapPendingCover => 'Pediste un sustituto; nadie lo ha tomado aún';

  @override
  String swapPendingSwap(String name) {
    return 'Pediste a $name un cambio; sin respuesta aún';
  }

  @override
  String get swapWithdraw => 'Retirar';

  @override
  String get swapWithdrawn => 'Retirada';

  @override
  String get swapRequestTitle => 'Sustitución o cambio';

  @override
  String get swapWaitingForYou => 'Esperando tu respuesta';

  @override
  String swapCoverAsks(String name) {
    return '$name te pide que lo sustituyas';
  }

  @override
  String get homeOpenCovers => 'Aún sin sustituto';

  @override
  String homeCoverLooking(String name) {
    return '$name busca sustituto';
  }

  @override
  String swapSwapAsks(String name) {
    return '$name te pide cambiar';
  }

  @override
  String get swapYouGet => 'Te quedas con';

  @override
  String swapTheyGet(String name) {
    return 'Se queda $name';
  }

  @override
  String get swapTake => 'Yo me encargo';

  @override
  String get swapAccept => 'Aceptar';

  @override
  String get swapDecline => 'No puedo';

  @override
  String get swapTook => 'Lo cubres tú';

  @override
  String get swapTraded => 'Intercambiado';

  @override
  String get swapDeclined => 'Respondiste que no puedes';

  @override
  String swapStatusTaken(String name) {
    return '$name la ha tomado';
  }

  @override
  String get swapStatusMine => 'La tomaste tú';

  @override
  String swapStatusWithdrawn(String name) {
    return '$name retiró esta solicitud';
  }

  @override
  String get swapStatusVoided => 'Esta solicitud ya no es válida: la programación cambió o el día ya pasó';

  @override
  String get swapStatusDeclined => 'Dijiste que no puedes';

  @override
  String get errSwapClosed => 'Esta solicitud está cerrada';

  @override
  String get swapOutCover => 'Sustitución solicitada';

  @override
  String get swapOutTold => 'No puede';

  @override
  String get swapToldCover => 'Avisaste a los líderes y al equipo de que no puedes';

  @override
  String get swapOutSwap => 'Cambio pedido';

  @override
  String get family => 'Familia';

  @override
  String familyCount(int count) {
    return '$count';
  }

  @override
  String get familyAdd => 'Añadir familiar';

  @override
  String familyMe(String name) {
    return '$name (tú)';
  }

  @override
  String get familyWaiting => 'Esperando a que acepte';

  @override
  String get familyFooter =>
      'Lo que sirve tu familia aparece en tu inicio. Cuando se programa a familiares sin cuenta, a ti también te llega la notificación.';

  @override
  String familyMoveOutLabel(String name) {
    return 'Quitar a $name de la familia';
  }

  @override
  String get familyWithdraw => 'Retirar';

  @override
  String familyWithdrawLabel(String name) {
    return 'Retirar la invitación a $name';
  }

  @override
  String familyMovedOut(String name) {
    return 'Se quitó a $name de la familia';
  }

  @override
  String familyMoveOutAsk(String name) {
    return '¿Quitar a $name de la familia?';
  }

  @override
  String familyTakeOutLabel(String name, String family) {
    return 'Quitar a $name de la familia de $family';
  }

  @override
  String familyTakeOutAsk(String name, String family) {
    return '¿Quitar a $name de la familia de $family?';
  }

  @override
  String familyAsksYou(String name) {
    return '$name quiere añadirte como familiar';
  }

  @override
  String get familyDecline => 'Rechazar';

  @override
  String familyDeclineLabel(String name) {
    return 'Rechazar la invitación de familia de $name';
  }

  @override
  String familyAcceptLabel(String name) {
    return 'Aceptar la invitación de familia de $name';
  }

  @override
  String get myFamilyServicesTitle => 'Próximamente para ti y tu familia';

  @override
  String serviceDutyCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count funciones',
      one: '1 función',
    );
    return '$_temp0';
  }

  @override
  String serviceItemCount(int count) {
    return '$count';
  }

  @override
  String get servicePartNone => 'Ninguna';

  @override
  String get noService => 'Sin culto';

  @override
  String get noServiceDay => 'No hay culto este día';

  @override
  String noServiceAsk(String day) {
    return '¿No hay culto el $day?';
  }

  @override
  String noServiceTold(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se avisará a las $count personas programadas',
      one: 'Se avisará a la persona programada',
    );
    return '$_temp0';
  }

  @override
  String noServiceDone(String day) {
    return 'No hay culto el $day';
  }

  @override
  String get restoreService => 'Restaurar culto';

  @override
  String get noServiceReason => 'Motivo';

  @override
  String get noServiceReasonTitle => 'Por qué no hay culto';

  @override
  String get noServiceReasonHint => 'Descanso de vacaciones, culto conjunto…';

  @override
  String noServiceBecause(String reason) {
    return 'Sin culto · $reason';
  }

  @override
  String get moveDay => 'Cambiar a otro día';

  @override
  String moveDayAsk(String day) {
    return '¿Cambiar al $day?';
  }

  @override
  String moveTo(String day) {
    return 'Cambiar al $day';
  }

  @override
  String movedTo(String day) {
    return 'Cambiado al $day';
  }

  @override
  String movedFrom(String day) {
    return 'Cambiado desde el $day';
  }

  @override
  String get moveBack => 'Devolver a su día';

  @override
  String movedBack(String day) {
    return 'Devuelto al $day';
  }

  @override
  String get dutyOrderChanged => 'Orden de este día cambiado';

  @override
  String get dutyOrderReset => 'Orden de este día restaurado';

  @override
  String get dutyOrderResetAction => 'Restaurar el orden del culto';

  @override
  String moveDayTaken(String day) {
    return 'Ya hay un culto el $day';
  }

  @override
  String moveDayPaused(String day) {
    return 'La asistencia está en pausa el $day';
  }

  @override
  String get moveWhich => '¿Qué reunión?';

  @override
  String movedDays(String from, String to) {
    return '$from → $to';
  }

  @override
  String get holdToReorder => 'Mantén pulsado y arrastra para reordenar';

  @override
  String dutyLeadName(String service, String duty) {
    return '$service $duty';
  }

  @override
  String canDutyLead(String service, String duty) {
    return 'Organiza $duty en $service y cambia quién está en su lista';
  }

  @override
  String dutyLeadsCan(int count, String leads, String service, String duty) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$leads pueden organizar cada uno $duty en $service y cambiar quién está en su lista',
      one: '$leads puede organizar $duty en $service y cambiar quién está en su lista',
    );
    return '$_temp0';
  }

  @override
  String dutyOnceLeads(String service, String duty) {
    return 'Una vez asignados, sus líderes podrán organizar $duty en $service y cambiar quién está en su lista';
  }

  @override
  String dutyLeadsLine(String leads) {
    return 'Dirigido por $leads';
  }

  @override
  String ministryLeadsCanEvents(int count, String leads) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$leads pueden cada uno añadir y cambiar estos eventos y organizar su programación',
      one: '$leads puede añadir y cambiar estos eventos y organizar su programación',
    );
    return '$_temp0';
  }

  @override
  String get ministryOnceLeadsEvents =>
      'Una vez asignados, sus líderes podrán añadir y cambiar estos eventos y organizar su programación';

  @override
  String get addAnotherSmallGroupLead => 'Añadir otro líder';

  @override
  String get offering => 'Ofrendas';

  @override
  String get offeringSub => 'Registra el total de la ofrenda de cada reunión, no por persona';

  @override
  String get offeringSettings => 'Ajustes de ofrendas';

  @override
  String get offeringTypes => 'Tipos de ofrenda';

  @override
  String get offeringAddType => 'Añadir tipo';

  @override
  String get offeringTypeName => 'Nombre del tipo';

  @override
  String get offeringCurrency => 'Moneda';

  @override
  String get offeringWho => 'Quién puede verlo';

  @override
  String get offeringWhoSub =>
      'Administradores y pastores ven los importes; administración y finanzas se asignan aparte';

  @override
  String get offeringOfficeSees => 'Administración también ve los importes';

  @override
  String get offeringFinance => 'Finanzas';

  @override
  String get offeringNobody => 'Nadie';

  @override
  String get offeringFilled => 'Registrada';

  @override
  String get offeringUnfilled => 'Sin registrar';

  @override
  String get offeringNone => 'Sin ofrenda';

  @override
  String get offeringThisNone => 'Sin ofrenda esta vez';

  @override
  String get offeringConfirmedBy => 'Confirmado por';

  @override
  String get offeringTotal => 'Total';

  @override
  String get offeringNoTypes => 'Primero configura los tipos de ofrenda';

  @override
  String offeringCurrencyName(String code) {
    String _temp0 = intl.Intl.selectLogic(
      code,
      {
        'TWD': 'Nuevo dólar taiwanés',
        'CNY': 'Yuan chino',
        'USD': 'Dólar estadounidense',
        'JPY': 'Yen japonés',
        'KRW': 'Won surcoreano',
        'EUR': 'Euro (€)',
        'BRL': 'Real brasileño',
        'HKD': 'Dólar de Hong Kong',
        'MYR': 'Ringgit malayo',
        'other': '$code',
      },
    );
    return '$_temp0';
  }

  @override
  String get notifOffering => 'Recordatorios de ofrenda';

  @override
  String get notifOfferingSub => 'A las 21:00 del día de la reunión y al día siguiente, si nadie la ha registrado';

  @override
  String get offeringStats => 'Estadísticas';

  @override
  String get offeringRow => 'Ofrendas';

  @override
  String offeringOf(String name) {
    return 'Ofrendas de $name';
  }

  @override
  String get statsAverage => 'Media por reunión';

  @override
  String get statsNoData => 'Sin datos';

  @override
  String offeringRemindLate(String names, int days) {
    return 'Sin recordatorio para $names: quien informa solo puede registrar los últimos $days días';
  }

  @override
  String get offeringFill => 'Anotar ofrenda';

  @override
  String get offeringExport => 'Exportar';

  @override
  String offeringStatsWeeks(int count) {
    return 'Últimas $count semanas';
  }

  @override
  String get offeringCsvFile => 'Ofrendas.csv';

  @override
  String get offeringCsvDate => 'Fecha';

  @override
  String get offeringCsvGroup => 'Reunión';

  @override
  String get offeringCsvType => 'Tipo';

  @override
  String get offeringCsvAmount => 'Importe';

  @override
  String get offeringCsvBy => 'Registrada por';

  @override
  String get offeringStatsMonths => 'Por mes';

  @override
  String get offeringStatsYears => 'Por año';

  @override
  String get offeringDeletedService => 'Reunión eliminada';

  @override
  String offeringTypesFull(int count) {
    return 'Hasta $count tipos de ofrenda';
  }

  @override
  String get calNationalHolidays => 'Festivos';

  @override
  String get calNationalHoliday => 'Festivo';

  @override
  String get calFeasts => 'Fiestas de Israel';

  @override
  String get holidayObserved => 'Trasladado';

  @override
  String feastSunsets(String from, String to) {
    return '$from al atardecer – $to al atardecer';
  }

  @override
  String get feastPassover => 'Pascua';

  @override
  String get feastUnleavenedBread => 'Panes sin levadura';

  @override
  String get feastFirstFruits => 'Primicias';

  @override
  String get feastPentecost => 'Pentecostés';

  @override
  String get feastTrumpets => 'Trompetas';

  @override
  String get feastAtonement => 'Día de la Expiación';

  @override
  String get feastTabernacles => 'Tabernáculos';

  @override
  String get countryOrRegion => 'País o región';

  @override
  String get countryTW => 'Taiwán';

  @override
  String get countryHK => 'Hong Kong';

  @override
  String get countryMO => 'Macao';

  @override
  String get countryCN => 'China continental';

  @override
  String get countrySG => 'Singapur';

  @override
  String get countryMY => 'Malasia';

  @override
  String get countryUS => 'Estados Unidos';

  @override
  String get countryCA => 'Canadá';

  @override
  String get countryJP => 'Japón';

  @override
  String get countryKR => 'Corea del Sur';

  @override
  String get countryDE => 'Alemania';

  @override
  String get countryGB => 'Reino Unido';

  @override
  String get countryAU => 'Australia';

  @override
  String get countryOther => 'Otro';

  @override
  String get holidaySources =>
      'Festivos: administración de personal de Taiwán (CC BY 4.0), holidays (MIT). Fiestas de Israel: Hebcal (CC BY 4.0).';

  @override
  String dutyRemoveTitle(String name) {
    return 'Eliminar “$name”';
  }

  @override
  String get dutyRemoveAhead => 'Quitar también de las programaciones futuras';

  @override
  String get dutyRemoveAheadFooter => 'Lo de hoy y antes no cambia. Se avisa a quienes estaban asignados';

  @override
  String dutyRemoveKeptFooter(String name) {
    return 'Las programaciones ya hechas conservan “$name”';
  }

  @override
  String dutyRemoveFromCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count días a partir de mañana',
      one: '1 día a partir de mañana',
    );
    return '$_temp0';
  }

  @override
  String dutyRemovedFromDays(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se eliminó $name y se quitó de $count días',
      one: 'Se eliminó $name y se quitó de 1 día',
    );
    return '$_temp0';
  }

  @override
  String get dutyRemoveUndoChanged => 'La programación cambió después, así que no se deshizo nada';

  @override
  String get planRemoveDuty => 'Quitar una función';

  @override
  String get planRemoveDutyGone => 'No están en Ajustes, aún en programaciones';

  @override
  String planRemoveDutySet(String service) {
    return 'Funciones de $service';
  }

  @override
  String planRemoveDutyDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count días',
      one: '1 día',
    );
    return '$_temp0';
  }

  @override
  String planRemoveDutyTitle(String name) {
    return 'Quitar “$name”';
  }

  @override
  String get selectAll => 'Seleccionar todo';

  @override
  String get selectNone => 'Deseleccionar todo';

  @override
  String get planRemoveDutyHeader => 'Programaciones a partir de mañana';

  @override
  String get planRemoveDutyFooter => 'Las de hoy y anteriores no cambian';

  @override
  String planRemoveDutyFrom(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Quitar de $count días',
      one: 'Quitar de 1 día',
    );
    return '$_temp0';
  }

  @override
  String planRemovedFromDays(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se quitó $name de $count días',
      one: 'Se quitó $name de 1 día',
    );
    return '$_temp0';
  }

  @override
  String get planRemoveDutyNone => 'Aún no hay programaciones a partir de mañana';

  @override
  String importDutyRenamed(int count, String from, String to) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se cambió “$from” por “$to” en $count días',
      one: 'Se cambió “$from” por “$to” en 1 día',
    );
    return '$_temp0';
  }

  @override
  String sharedImages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count imágenes',
      one: '1 imagen',
    );
    return '$_temp0';
  }

  @override
  String sharedImagesExtra(int max) {
    return 'Máximo $max a la vez. Las demás no se han enviado.';
  }

  @override
  String sharedImagesUnreadable(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count imágenes no se pueden abrir y no se han enviado',
      one: '1 imagen no se puede abrir y no se ha enviado',
    );
    return '$_temp0';
  }

  @override
  String get sharedFileExtra => 'Solo se puede importar un archivo a la vez. Los demás no se han enviado.';

  @override
  String get sharedImportFor => '¿De qué culto es la programación?';

  @override
  String get sharedImportRead => 'Leer';

  @override
  String get sharedImportSignIn => 'Inicia sesión para importar tus imágenes';

  @override
  String get sharedImportSignInFile => 'Inicia sesión para importar tu archivo';

  @override
  String get sharedImportCannot =>
      'Solo quien organiza los servicios puede importar una programación. Pregunta al administrador de tu iglesia.';

  @override
  String get sharedImportNoChurch =>
      'Para importar una programación, primero únete a una iglesia. Después vuelve a compartir las imágenes.';

  @override
  String get sharedImportNoChurchFile =>
      'Para importar una programación, primero únete a una iglesia. Después vuelve a compartir el archivo.';

  @override
  String get sharedImportJoin => 'Unirme a una iglesia';

  @override
  String get importDutiesNoMatch => 'Funciones sin asignar';

  @override
  String importWhichDuty(String name) {
    return '¿Qué función es «$name»?';
  }

  @override
  String get importOtherDuties => 'Otras funciones';

  @override
  String importOnlyTheseDays(String name) {
    return 'Añadir «$name» solo estos días';
  }

  @override
  String get importOnlyTheseNote => 'Solo estos días';

  @override
  String importDutyAdded(String role, String service) {
    return '«$role» añadida a las funciones de $service';
  }

  @override
  String get importReplaces => 'Sustituye a quien estaba asignado';

  @override
  String importMatchedCount(int count) {
    return '$count';
  }

  @override
  String get importAddedStaff => 'Nuevo en el equipo';

  @override
  String get importOnceDetail => 'Solo el nombre, no se añade al equipo';

  @override
  String importConfirmFirst(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos por confirmar',
      one: '1 elemento por confirmar',
    );
    return '$_temp0';
  }

  @override
  String get importPhoto => 'Foto';

  @override
  String get originalFile => 'Original';

  @override
  String get originalFileNoApp => 'No se ha encontrado ninguna app que pueda abrir este archivo';

  @override
  String get importUnfinished => 'La importación está sin terminar';

  @override
  String get importContinue => 'Continuar';

  @override
  String get importContinueLast => 'Continuar la última importación';

  @override
  String importDateRange(String first, String last) {
    return '$first – $last';
  }

  @override
  String importApplyDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Importar $days días',
      one: 'Importar 1 día',
    );
    return '$_temp0';
  }

  @override
  String importSkipDuty(String name) {
    return 'No importar «$name»';
  }

  @override
  String importDutySkipped(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '«$name» no se importará en $count días',
      one: '«$name» no se importará en 1 día',
    );
    return '$_temp0';
  }

  @override
  String get importDutiesSkipped => 'Funciones que no se importan';

  @override
  String importEventsRead(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count eventos encontrados',
      one: '1 evento encontrado',
    );
    return '$_temp0';
  }

  @override
  String importPickName(String name) {
    return 'Elegir $name';
  }

  @override
  String importPickFor(String from, String to) {
    return 'Elegir $to para «$from»';
  }

  @override
  String importNameChanged(String from, String to) {
    return 'Se cambió “$from” por “$to”';
  }

  @override
  String get rosterCopyText => 'Copiar como texto';

  @override
  String copyTextTitle(String name) {
    return 'Programación de $name';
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
  String get copyTextNext => 'Próximo';

  @override
  String get copyTextPickDates => 'Personalizado';

  @override
  String get copyTextButton => 'Copiar';

  @override
  String get copyTextDone => 'Programación copiada';

  @override
  String get copyTextNoneThisMonth => 'No hay programación este mes';

  @override
  String get copyTextNone => 'No hay programación próxima';

  @override
  String get copyTextNothingPicked => 'Aún no has elegido fechas';

  @override
  String get shareRosterTitle => 'Compartir programación';

  @override
  String get shareRosterImage => 'Imagen';

  @override
  String get shareRosterText => 'Texto';

  @override
  String get shareRosterTable => 'Tabla';

  @override
  String get shareRosterRange => 'Periodo';

  @override
  String shareRosterUntil(String month) {
    return 'Hasta $month';
  }

  @override
  String get shareRosterPasteHint => 'Se puede pegar en Excel o Hojas de cálculo de Google';

  @override
  String get shareRosterSaveCsv => 'Guardar como CSV';

  @override
  String get rosterTableDate => 'Fecha';

  @override
  String get rosterTableWeekday => 'Día';

  @override
  String get rosterTableTopic => 'Tema y ocasiones especiales';

  @override
  String shareRosterFileRange(String from, String to) {
    return '$from a $to';
  }

  @override
  String shareRosterNext(String date) {
    return 'Próximo · $date';
  }

  @override
  String get shareRosterNext7Days => 'Próximos 7 días';

  @override
  String shareRosterMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count meses',
      one: '1 mes',
    );
    return '$_temp0';
  }

  @override
  String shareRosterPrevMonths(int count) {
    return '$count meses anteriores';
  }

  @override
  String shareRosterNextMonths(int count) {
    return '$count meses siguientes';
  }

  @override
  String get shareRosterNone => 'No hay programación en este periodo';

  @override
  String get shareRosterTooMany => 'Demasiadas fechas. Elige un periodo más corto.';

  @override
  String shareRosterShareCount(int count) {
    return 'Compartir $count imágenes';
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
  String get shareRosterFullScreen => 'Ver en pantalla completa';

  @override
  String get heardFromQuestion => '¿Cómo conociste Martha, sit?';

  @override
  String get heardFromFriend => 'Un amigo u otra iglesia';

  @override
  String get heardFromChatGroup => 'Grupo de LINE o WhatsApp';

  @override
  String get heardFromSearch => 'Búsqueda en Google';

  @override
  String heardFromStoreSearch(String store) {
    String _temp0 = intl.Intl.selectLogic(
      store,
      {
        'appStore': 'Búsqueda en App Store',
        'googlePlay': 'Búsqueda en Google Play',
        'other': 'Búsqueda en App Store o Google Play',
      },
    );
    return '$_temp0';
  }

  @override
  String get heardFromOther => 'Otro';

  @override
  String get heardFromSkip => 'Omitir';

  @override
  String get adminHeardFrom => 'Cómo nos conoció';

  @override
  String homeWidgetInDays(String days) {
    return 'En $days días';
  }

  @override
  String homeWidgetMoreDuties(String names, String count, String others) {
    String _temp0 = intl.Intl.selectLogic(
      count,
      {
        'other': '',
      },
    );
    return '$names y $others más$_temp0';
  }

  @override
  String homeWidgetOtherDuties(String count) {
    return 'y $count más';
  }

  @override
  String get homeWidgetSignedOut => 'Inicia sesión para ver cuándo sirves';

  @override
  String get homeWidgetNoChurch => 'Abre la app para unirte a una iglesia';

  @override
  String get homeWidgetStale => 'Abre la app para actualizar tus servicios';
}
