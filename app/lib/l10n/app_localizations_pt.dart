// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class L10nPt extends L10n {
  L10nPt([String locale = 'pt']) : super(locale);

  @override
  String get appName => 'Martha, sit';

  @override
  String get tabHome => 'Início';

  @override
  String get tabRosters => 'Escala';

  @override
  String get tabCalendar => 'Calendário';

  @override
  String get tabSettings => 'Definições';

  @override
  String get undo => 'Anular';

  @override
  String get cancel => 'Cancelar';

  @override
  String get save => 'Guardar';

  @override
  String get done => 'Concluído';

  @override
  String get refresh => 'Atualizar';

  @override
  String get retry => 'Tentar novamente';

  @override
  String get search => 'Pesquisar';

  @override
  String get clear => 'Limpar';

  @override
  String get selected => 'Selecionado';

  @override
  String get close => 'Fechar';

  @override
  String get add => 'Adicionar';

  @override
  String get delete => 'Eliminar';

  @override
  String get edit => 'Editar';

  @override
  String get deleted => 'Eliminado';

  @override
  String deletedName(String name) {
    return 'Eliminado: $name';
  }

  @override
  String get loadFailed => 'Não foi possível carregar. Verifique a ligação e tente novamente.';

  @override
  String get saveFailed => 'Não foi possível guardar. Verifique a ligação e tente novamente.';

  @override
  String get noPermission => 'Não tem permissão para fazer isto';

  @override
  String get comingSoon => 'Ainda estamos a trabalhar nisto';

  @override
  String get signInWithGoogle => 'Iniciar sessão com o Google';

  @override
  String get signInWithApple => 'Iniciar sessão com a Apple';

  @override
  String get signInWithEmail => 'Iniciar sessão com e-mail';

  @override
  String get copyPageUrl => 'Copiar ligação';

  @override
  String get pageUrlCopied => 'Ligação copiada. Cole-a no Safari ou no Chrome para abrir.';

  @override
  String get openInSafariTitle => 'Para usar a versão web, abra no Safari';

  @override
  String get openInChromeTitle => 'Para usar a versão web, abra no Chrome';

  @override
  String get openOutsideMenu => 'Toque em «⋯» no canto superior direito';

  @override
  String get openOutsideChoose => 'Escolha «Abrir no navegador externo»';

  @override
  String get openOutsideNotFound => 'Não encontra?';

  @override
  String get openInChrome => 'Abrir no Chrome';

  @override
  String get signInWithEmailHere => 'Iniciar sessão aqui com e-mail';

  @override
  String get getAppOnPhone => 'No telemóvel, use a app';

  @override
  String get orSignInOnWeb => 'Ou inicie sessão na web';

  @override
  String get loginTagline =>
      'E, respondendo Jesus, disse-lhe:\n«Martha, Martha, andas cuidadosa e afadigada com muitas coisas,\nmas uma só é necessaria;\ne Maria escolheu a boa parte,\na qual não lhe será tirada.»';

  @override
  String get loginTaglineSource => 'Lucas 10:41–42 (Almeida Revista e Corrigida, 1911)';

  @override
  String loginInvitedTo(String church) {
    return 'Recebeu um convite para se juntar a $church';
  }

  @override
  String getAppInvited(String church) {
    return 'Recebeu um convite para se juntar a $church';
  }

  @override
  String getAppFrom(String store) {
    return 'Obtenha-a na $store';
  }

  @override
  String get getAppThenInvite => 'Depois de instalar, toque novamente na ligação de convite';

  @override
  String get getAppThenChurch => 'Depois de instalar, toque novamente no endereço da igreja';

  @override
  String get useWebVersion => 'Usar a versão web';

  @override
  String get email => 'E-mail';

  @override
  String get password => 'Palavra-passe';

  @override
  String get yourName => 'O seu nome';

  @override
  String get yourFullName => 'Nome completo';

  @override
  String get yourNameFooter => 'Aparece na escala. O melhor é o nome completo.';

  @override
  String get signIn => 'Iniciar sessão';

  @override
  String get register => 'Registar';

  @override
  String get createAccount => 'Criar conta';

  @override
  String get haveAccount => 'Já tem conta? Inicie sessão';

  @override
  String get forgotPassword => 'Esqueci-me da palavra-passe';

  @override
  String resetSent(String email) {
    return 'E-mail para repor a palavra-passe enviado para $email';
  }

  @override
  String get errInvalidCredential => 'E-mail ou palavra-passe incorretos';

  @override
  String get errEmailInUse => 'Este e-mail já está registado. Inicie sessão ou entre com o Google.';

  @override
  String get errWeakPassword => 'A palavra-passe tem de ter pelo menos 6 caracteres';

  @override
  String get errInvalidEmail => 'Introduza um e-mail válido';

  @override
  String get errNeedsLink =>
      'Este e-mail já tem uma conta. Inicie sessão da forma que usou antes e as contas ficam associadas automaticamente.';

  @override
  String get errTooMany => 'Demasiadas tentativas. Tente mais tarde.';

  @override
  String get errLastAdmin => 'Uma igreja precisa de pelo menos um administrador';

  @override
  String get errNetwork => 'Sem ligação. Verifique a ligação e tente novamente.';

  @override
  String get errUnknown => 'Algo correu mal. Tente novamente.';

  @override
  String get nameRequired => 'Introduza o seu nome';

  @override
  String get emailRequired => 'Introduza o seu e-mail';

  @override
  String get verifyEmailTitle => 'Toque na ligação do e-mail';

  @override
  String verifyEmailBody(String email) {
    return 'Enviámos um e-mail de verificação para $email. Toque na ligação que lá está e esta página continua sozinha.';
  }

  @override
  String get verifyEmailNoMail => 'Não chegou? Veja na pasta de spam ou volte a enviar.';

  @override
  String get verifyResend => 'Reenviar e-mail';

  @override
  String get verifyResent => 'Enviado de novo';

  @override
  String get welcomeTitle => 'Junte-se à sua igreja';

  @override
  String get welcomeBody => 'Peça uma ligação de convite ao administrador da sua igreja';

  @override
  String signedInWith(String method) {
    return 'Sessão iniciada com $method';
  }

  @override
  String get switchAccount => 'Usar outra conta';

  @override
  String get createChurch => 'Criar uma igreja';

  @override
  String get signOut => 'Terminar sessão';

  @override
  String get churchName => 'Nome da igreja';

  @override
  String get createChurchVerifyFirst => 'Verifique o seu e-mail para criar uma igreja';

  @override
  String get create => 'Criar';

  @override
  String get errDuplicateName => 'Aqui já há alguém com esse nome';

  @override
  String joinTitle(String church) {
    return 'Juntar-se a $church';
  }

  @override
  String get join => 'Juntar-se';

  @override
  String get pasteInviteLink => 'Colar link de convite';

  @override
  String get inviteLinkLabel => 'Link de convite';

  @override
  String get pasteContinue => 'Continuar';

  @override
  String get inviteLinkInName => 'Este é um link de convite. Entrar nesta igreja?';

  @override
  String get inviteLinkNo => 'Limpar';

  @override
  String get notInviteLink => 'Isto não é um link de convite';

  @override
  String get errNameIsUrl => 'O nome da igreja não pode ser um endereço da web';

  @override
  String joined(String church) {
    return 'Juntou-se a $church';
  }

  @override
  String alreadyMember(String church) {
    return 'Já faz parte da equipa de $church';
  }

  @override
  String get errInviteInvalid => 'Não foi possível encontrar este convite. Peça um novo a um administrador.';

  @override
  String get errInviteExpired => 'Este convite expirou. Peça um novo a um administrador.';

  @override
  String get errChurchClosed => 'Esta igreja já não está ativa';

  @override
  String churchSuspendedTitle(String church) {
    return '$church está suspensa';
  }

  @override
  String get churchSuspendedBody => 'Se tiver dúvidas, contacte o administrador da sua igreja';

  @override
  String churchDeletedTitle(String church) {
    return '$church foi eliminada';
  }

  @override
  String churchDeletedBody(String date) {
    return 'Um administrador pode restaurá-la até $date';
  }

  @override
  String get churchDeletedExpired => 'Passaram mais de 30 dias, por isso já não pode ser restaurada';

  @override
  String get closedJoinOther => 'Para se juntar a outra igreja, abra a ligação de convite que o administrador lhe deu';

  @override
  String get churchUnavailable => 'Não é possível abrir esta igreja';

  @override
  String get churchOfflineTitle => 'Sem ligação';

  @override
  String get churchOfflineBody => 'Esta igreja abre quando estiver online';

  @override
  String get restoreChurch => 'Restaurar igreja';

  @override
  String get churchRestored => 'Igreja restaurada';

  @override
  String get switchChurch => 'Mudar de igreja';

  @override
  String get myServicesTitle => 'Quando está de serviço';

  @override
  String get noUpcomingServices => 'Não tem escalas marcadas';

  @override
  String get viewRosters => 'Ver escala';

  @override
  String get gettingStarted => 'Primeiros passos';

  @override
  String get inviteMembers => 'Convidar colaboradores';

  @override
  String get gettingStartedInviteBody => 'Crie uma ligação de convite e envie-a à equipa';

  @override
  String get gettingStartedServices => 'Configurar os cultos';

  @override
  String get gettingStartedServicesBody => 'Em que dias e para que funções fazer a escala';

  @override
  String get nobodyYet => 'Por definir';

  @override
  String get noServicesConfigured => 'Ainda não há cultos configurados';

  @override
  String get setUpServices => 'Configurar os cultos';

  @override
  String get noRostersAhead => 'Não há cultos próximos';

  @override
  String get rostersNobodyArranged => 'Ainda ninguém foi escalado';

  @override
  String get rostersStartArranging => 'Começar a organizar a escala';

  @override
  String get rostersImportPhoto => 'Importar uma escala';

  @override
  String get today => 'Hoje';

  @override
  String get tomorrow => 'Amanhã';

  @override
  String get offlineShowingCached => 'Sem ligação. A mostrar o que foi carregado por último.';

  @override
  String dutyCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count funções',
      one: '1 função',
    );
    return '$_temp0';
  }

  @override
  String get addDuty => 'Adicionar função';

  @override
  String get addDutyFirst => 'Adicionar uma';

  @override
  String get dutyName => 'Nome da função';

  @override
  String get removeDuty => 'Não é preciso neste dia';

  @override
  String dutyRemoved(String duty) {
    return 'Removido: $duty';
  }

  @override
  String get swipeToDelete => 'Deslize para a esquerda para eliminar';

  @override
  String get holdToMoveSwipeToDelete =>
      'Mantenha premido e arraste para reordenar, deslize para a esquerda para eliminar';

  @override
  String get rosterNote => 'Notas';

  @override
  String get addRosterNote => 'Adicionar notas';

  @override
  String get rosterHasNote => 'Com notas';

  @override
  String get noteAddFile => 'Adicionar ficheiro';

  @override
  String get noteFilesFooter => 'Até 5 ficheiros, de 20 MB cada\nEliminados 30 dias depois da data';

  @override
  String noteFileTooBig(String name) {
    return '«$name» tem mais de 20 MB';
  }

  @override
  String noteFileFailed(String name) {
    return 'Não foi possível carregar «$name»';
  }

  @override
  String noteRemoveFile(String name) {
    return 'Remover «$name»';
  }

  @override
  String get noteTooManyFiles => 'Até 5 ficheiros';

  @override
  String dutyUpdated(String duty) {
    return 'Atualizado: $duty';
  }

  @override
  String get pickerServes => 'Sugeridos';

  @override
  String get pickerOthers => 'Outros colaboradores';

  @override
  String pickerOthersCount(int count) {
    return 'Outros colaboradores ($count)';
  }

  @override
  String get pickerEveryone => 'Todos os colaboradores';

  @override
  String get pickerSwapDay => 'Trocar com outra semana';

  @override
  String get pickerOne => 'Uma';

  @override
  String get pickerSeveral => 'Várias';

  @override
  String get holdReplacePerson => 'Substituir';

  @override
  String pickerOffList(String duty) {
    return 'Remover da lista de $duty';
  }

  @override
  String get pickerLeaveEmpty => 'Deixar vazio';

  @override
  String pickerAddStaff(String name) {
    return 'Adicionar «$name» como colaborador';
  }

  @override
  String get pickerAddStaffDetail => 'Quando se juntar, o que estiver escalado passa a ser seu';

  @override
  String pickerOnce(String name) {
    return 'Colocar «$name» só desta vez';
  }

  @override
  String get pickerSearchHint => 'Pesquisar em todos os colaboradores';

  @override
  String get pickerSearchHintGroups => 'Pesquisar colaboradores ou pequenos grupos';

  @override
  String get pickerSearchAddHint => 'Pesquisar ou adicionar colaboradores';

  @override
  String get pickerSearchAddHintGroups => 'Pesquisar colaboradores ou pequenos grupos, ou adicionar';

  @override
  String pickerTakeOff(String name, String duty) {
    return 'Remover $name da lista de $duty';
  }

  @override
  String dutyListRemoved(String duty, String names) {
    return 'Removido da lista de $duty: $names';
  }

  @override
  String get orderSaved => 'Ordem atualizada';

  @override
  String get swap => 'Trocar';

  @override
  String swapWith(String duty) {
    return 'Trocar $duty com quem?';
  }

  @override
  String get swapWhich => 'Trocar quem?';

  @override
  String get swapNone => 'Não há ninguém noutras datas com quem trocar';

  @override
  String swapped(String a, String b) {
    return '$a e $b trocados';
  }

  @override
  String moved(String name, String day) {
    return 'Movido $name para $day';
  }

  @override
  String get emptySlot => 'Por definir';

  @override
  String removeFromDuty(String duty) {
    return 'Remover de $duty';
  }

  @override
  String get events => 'Ocasiões especiais';

  @override
  String get eventsUpdated => 'Ocasiões especiais atualizadas';

  @override
  String get customEvent => 'Ocasião personalizada';

  @override
  String get addEvent => 'Adicionar ocasião';

  @override
  String get eventName => 'Nome da ocasião';

  @override
  String get eventColor => 'Cor';

  @override
  String get colorName0 => 'Vermelho';

  @override
  String get colorName1 => 'Laranja';

  @override
  String get colorName2 => 'Amarelo';

  @override
  String get colorName3 => 'Verde';

  @override
  String get colorName4 => 'Azul';

  @override
  String get colorName5 => 'Roxo';

  @override
  String get colorName6 => 'Turquesa';

  @override
  String get colorName7 => 'Rosa';

  @override
  String get colorName8 => 'Lima';

  @override
  String get colorName9 => 'Marrom';

  @override
  String get colorNameGrey => 'Cinzento';

  @override
  String get eventTheme => 'Tema';

  @override
  String themeOf(String date) {
    return 'Tema de $date';
  }

  @override
  String get themeHint => 'Título da mensagem, texto bíblico…';

  @override
  String get deleteTheme => 'Eliminar tema';

  @override
  String get themeUpdated => 'Tema atualizado';

  @override
  String get themeDeleted => 'Tema eliminado';

  @override
  String get name => 'Nome';

  @override
  String get nameSaved => 'Nome atualizado';

  @override
  String get language => 'Idioma';

  @override
  String get languageSystem => 'Usar o idioma do sistema';

  @override
  String get churchInfo => 'Informação da igreja';

  @override
  String get manageChurch => 'Gerir a igreja';

  @override
  String get lineCommunity => 'Comunidade LINE';

  @override
  String get whatsAppGroup => 'Grupo do WhatsApp';

  @override
  String get followUs => 'Siga-nos';

  @override
  String get members => 'Colaboradores';

  @override
  String get invites => 'Convites';

  @override
  String get notifications => 'Notificações';

  @override
  String get whatsNewTab => 'Novidades';

  @override
  String get account => 'Conta';

  @override
  String get about => 'Sobre o Martha, sit';

  @override
  String get deleteAccount => 'Eliminar conta';

  @override
  String get privacyPolicy => 'Política de privacidade';

  @override
  String get cookieSettings => 'Definições de cookies';

  @override
  String get shareUsage => 'Partilhar dados de utilização';

  @override
  String get shareUsageTitle => 'Partilhar dados de utilização?';

  @override
  String get shareUsageBody =>
      'Se aceitar, usaremos o Google Analytics para medir a utilização da app. Pode alterar a sua escolha a qualquer momento em “Sobre o Martha, sit”.';

  @override
  String get shareUsageDecline => 'Rejeitar';

  @override
  String get shareUsageAgree => 'Aceitar';

  @override
  String get termsOfService => 'Termos de utilização';

  @override
  String get developer => 'Programador';

  @override
  String get components => 'Componentes';

  @override
  String get testCrash => 'Testar falha';

  @override
  String get operatorConsole => 'Consola da plataforma';

  @override
  String get leaveChurch => 'Sair da igreja';

  @override
  String leaveChurchTitle(String church) {
    return 'Sair de $church?';
  }

  @override
  String get leaveChurchBody => 'Vai precisar de um novo convite para voltar';

  @override
  String get leaveChurchCalendar => 'O Google Agenda da igreja foi ligado por si. Se sair, é desligado.';

  @override
  String get leave => 'Sair da igreja';

  @override
  String leftChurch(String church) {
    return 'Saiu de $church';
  }

  @override
  String get adminCannotLeave => 'Para sair, passe primeiro a função de administrador a outra pessoa';

  @override
  String get churchLogo => 'Logótipo da igreja';

  @override
  String get uploadLogo => 'Carregar logótipo';

  @override
  String get changeLogo => 'Alterar logótipo';

  @override
  String get logoUploaded => 'Logótipo atualizado';

  @override
  String get logoTooLarge => 'Esta imagem é demasiado grande. Escolha uma com menos de 1 MB.';

  @override
  String get logoNotImage => 'Escolha uma imagem';

  @override
  String memberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count colaboradores',
      one: '1 colaborador',
    );
    return '$_temp0';
  }

  @override
  String get membersOnlyYou => 'Mais ninguém se juntou ainda';

  @override
  String get deleteChurch => 'Eliminar igreja';

  @override
  String deleteChurchTitle(String church) {
    return 'Eliminar $church?';
  }

  @override
  String get deleteChurchBody =>
      'Nenhum colaborador poderá ver esta igreja. Pode restaurá-la em 30 dias; depois disso, os dados são eliminados definitivamente.';

  @override
  String get roleAdmin => 'Administrador';

  @override
  String get role => 'Função na igreja';

  @override
  String get identityOffice => 'Secretaria';

  @override
  String get identityPastor => 'Pastor';

  @override
  String identityLeadOf(String group) {
    return 'Responsável de $group';
  }

  @override
  String get identityLead => 'Responsável';

  @override
  String get identityServiceLead => 'Responsável do culto';

  @override
  String get canAdmin => 'Pode gerir tudo';

  @override
  String get canOffice =>
      'Organiza todas as escalas, edita todos os eventos e colaboradores, mas não as funções na igreja nem as definições';

  @override
  String canServiceLead(String service) {
    return 'Organiza as escalas de $service e adiciona ou remove os seus colaboradores';
  }

  @override
  String get canPastor =>
      'Organiza as escalas dos seus cultos, adiciona ou remove os colaboradores e vê as presenças desses cultos';

  @override
  String canMinistryLead(String ministry) {
    return 'Dirige os eventos de $ministry e organiza as suas escalas';
  }

  @override
  String get addIdentity => 'Adicionar uma função na igreja';

  @override
  String pastorRemoved(String name, String service) {
    return '$name saiu dos responsáveis de $service';
  }

  @override
  String pastorAddedBack(String name, String service) {
    return '$name voltou aos responsáveis de $service';
  }

  @override
  String get notifRosterOversightLed => 'Alterações na escala dos seus cultos';

  @override
  String identityRemoved(String identity) {
    return 'Removida: «$identity»';
  }

  @override
  String identityAdded(String identity) {
    return 'Adicionada: «$identity»';
  }

  @override
  String get wholeChurch => 'Toda a igreja';

  @override
  String get groupsTitle => 'Cultos e ministérios';

  @override
  String get groupsSub => 'Funções, responsáveis e colaboradores';

  @override
  String get ministries => 'Ministérios';

  @override
  String get addMinistry => 'Adicionar um ministério';

  @override
  String get ministriesFooter =>
      'Equipas cujos eventos vão para o calendário sem hora fixa, como a multimédia ou a decoração.';

  @override
  String get ministriesFooterReorder =>
      'Equipas cujos eventos vão para o calendário sem hora fixa, como a multimédia ou a decoração. Mantenha premido e arraste para reordenar.';

  @override
  String get ministryName => 'Nome do ministério';

  @override
  String get dutyOthers => 'Todos os outros';

  @override
  String get dutyTakesMany => 'Várias pessoas';

  @override
  String get deleteMinistry => 'Eliminar ministério';

  @override
  String ministryDeleted(String name) {
    return '«$name» eliminado';
  }

  @override
  String get leads => 'Responsáveis';

  @override
  String get noLeads => 'Ainda sem responsável';

  @override
  String get assignLead => 'Atribuir um responsável';

  @override
  String get groupStaff => 'Colaboradores';

  @override
  String groupStaffTitle(String group) {
    return 'Equipa de $group';
  }

  @override
  String groupStaffCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pessoas',
      one: '1 pessoa',
    );
    return '$_temp0';
  }

  @override
  String get noGroupStaff => 'Ainda sem colaboradores';

  @override
  String removeFromGroup(String group) {
    return 'Remover de $group';
  }

  @override
  String addedToGroup(String name, String group) {
    return 'Adicionado a $group: $name';
  }

  @override
  String removedFromGroup(String name, String group) {
    return 'Removido de $group: $name';
  }

  @override
  String get myGroups => 'Eu dirijo';

  @override
  String get eventGroup => 'Pertence a';

  @override
  String eventOfGroup(String group) {
    return 'Evento de $group';
  }

  @override
  String get calFilter => 'Ver e filtrar';

  @override
  String get calFilterMine => 'Relacionados comigo';

  @override
  String get calFilterAll => 'Todos';

  @override
  String calFilterSummary(String name, int count, int others) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '',
    );
    return '$name e mais $others$_temp0';
  }

  @override
  String calFilterColorChanged(String name, String color) {
    return '$name mudou para $color';
  }

  @override
  String calFilterSmallGroups(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count grupos pequenos',
      one: '1 grupo pequeno',
    );
    return '$_temp0';
  }

  @override
  String get removeShort => 'Remover';

  @override
  String removeIdentityLabel(String identity) {
    return 'Remover «$identity»';
  }

  @override
  String get moveOutShort => 'Remover';

  @override
  String removeFromGroupLabel(String name, String group) {
    return 'Remover $name de $group';
  }

  @override
  String get addGroupStaff => 'Adicionar colaboradores';

  @override
  String get zones => 'Cultos e funções';

  @override
  String get removeMember => 'Remover colaborador';

  @override
  String removeMemberTitle(String name) {
    return 'Remover $name?';
  }

  @override
  String removeConnectorBody(String name) {
    return 'O Google Agenda foi ligado por $name e, ao remover, é desligado. Para continuar a sincronizar, ligue-o primeiro com a sua conta.';
  }

  @override
  String get removeAndDisconnect => 'Remover e desligar';

  @override
  String memberRemoved(String name) {
    return 'Removido: $name';
  }

  @override
  String get memberSaved => 'Guardado';

  @override
  String get searchMembers => 'Pesquisar colaboradores';

  @override
  String get noMembersFound => 'Nenhum colaborador encontrado';

  @override
  String get you => 'Eu';

  @override
  String get inviteCreate => 'Criar ligação de convite';

  @override
  String get inviteLinks => 'Ligações de convite';

  @override
  String get inviteChurchOnly => 'Só para entrar na igreja';

  @override
  String get inviteCopy => 'Copiar ligação';

  @override
  String get inviteCopied => 'Ligação de convite copiada';

  @override
  String get copyByHand => 'Não foi possível copiar automaticamente. Selecione o texto abaixo e copie-o manualmente.';

  @override
  String get inviteShare => 'Partilhar';

  @override
  String get inviteRevoke => 'Revogar';

  @override
  String get inviteRevoked => 'Revogada. Esta ligação deixou de funcionar';

  @override
  String inviteExpiresOn(String date) {
    return 'Expira a $date';
  }

  @override
  String get inviteNone => 'Ainda não há ligações de convite';

  @override
  String inviteMessage(String church, String link) {
    return 'Recebeu um convite para se juntar a $church\n$link';
  }

  @override
  String get servicesTitle => 'Cultos';

  @override
  String get serviceAdd => 'Adicionar culto';

  @override
  String get deleteService => 'Eliminar culto';

  @override
  String deleteServiceTitle(String name) {
    return 'Eliminar «$name»?';
  }

  @override
  String deleteServiceArranged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Os $count dias já escalados serão eliminados com ele',
      one: 'O dia já escalado será eliminado com ele',
    );
    return '$_temp0';
  }

  @override
  String get serviceName => 'Nome do culto';

  @override
  String get weekday => 'Dia';

  @override
  String dutyPeopleCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pessoas',
      one: '1 pessoa',
    );
    return '$_temp0';
  }

  @override
  String get templateDuties => 'Funções';

  @override
  String get commonEvents => 'Ocasiões frequentes';

  @override
  String get rename => 'Mudar o nome';

  @override
  String get remove => 'Remover';

  @override
  String get saved => 'Guardado';

  @override
  String get weekday1 => 'Seg';

  @override
  String get weekday2 => 'Ter';

  @override
  String get weekday3 => 'Qua';

  @override
  String get weekday4 => 'Qui';

  @override
  String get weekday5 => 'Sex';

  @override
  String get weekday6 => 'Sáb';

  @override
  String get weekday7 => 'Dom';

  @override
  String weekdayRange(String from, String to) {
    return '$from–$to';
  }

  @override
  String get deleteAccountTitle => 'Eliminar a sua conta?';

  @override
  String get deleteAccountBody =>
      'Vai sair de todas as igrejas, e a sua conta e os seus dados pessoais serão eliminados definitivamente. O seu nome fica nas escalas.';

  @override
  String deleteAccountCalendar(String church) {
    return 'O Google Agenda de $church foi ligado por si. Se eliminar a conta, é desligado.';
  }

  @override
  String deleteAccountLastAdmin(String churches) {
    return 'É o único administrador de $churches. Primeiro, torne outro colaborador administrador.';
  }

  @override
  String deleteAccountChurchesToo(String churches, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'são eliminadas',
      one: 'é eliminada',
    );
    return 'Em $churches não há mais ninguém, por isso $_temp0 com a sua conta.';
  }

  @override
  String get goToMembers => 'Ir para os colaboradores';

  @override
  String get accountDeleted => 'Conta eliminada';

  @override
  String get adminSearchHint => 'Nome ou ID da igreja';

  @override
  String get adminNoChurches => 'Nenhuma igreja encontrada';

  @override
  String adminChurchCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count igrejas',
      one: '1 igreja',
    );
    return '$_temp0';
  }

  @override
  String get adminShowMore => 'Mostrar mais';

  @override
  String get adminStats => 'Estatísticas';

  @override
  String get adminChurches => 'Igrejas';

  @override
  String get adminRename => 'Mudar o nome';

  @override
  String get adminMakeAdmin => 'Tornar administrador';

  @override
  String get adminRevokeAdmin => 'Remover administrador';

  @override
  String adminRevokedAdmin(String name) {
    return '$name já não é administrador';
  }

  @override
  String adminMadeAdmin(String name) {
    return '$name é agora administrador';
  }

  @override
  String get adminSuspend => 'Suspender igreja';

  @override
  String get adminReopen => 'Reabrir igreja';

  @override
  String adminSuspendTitle(String church) {
    return 'Suspender $church?';
  }

  @override
  String get adminSuspendBody => 'Todos os colaboradores veem logo o ecrã de suspensão';

  @override
  String get statusActive => 'Ativa';

  @override
  String get statusSuspended => 'Suspensa';

  @override
  String get statusDeleted => 'Eliminada';

  @override
  String get statsUsers => 'Utilizadores';

  @override
  String get statsChurches => 'Igrejas';

  @override
  String get statsMembers => 'Membros';

  @override
  String get statsActiveUsers => 'Abriram em 7 dias';

  @override
  String get statsChurchesEditing => 'Igrejas com alterações em 7 dias';

  @override
  String get statsNone => 'Ainda sem estatísticas';

  @override
  String get statsMoreInConsole => 'O uso e os detalhes dos erros estão na consola do Firebase';

  @override
  String get notifReminder => 'Lembretes de serviço';

  @override
  String get notifReminderWeeklySub => 'À segunda-feira, uma lista dos serviços da semana';

  @override
  String notifReminderDayBeforeSub(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days dias antes do seu serviço',
      one: 'No dia anterior ao seu serviço',
    );
    return '$_temp0';
  }

  @override
  String notifReminderBothSub(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'À segunda-feira e $days dias antes do seu serviço',
      one: 'À segunda-feira e no dia anterior ao seu serviço',
    );
    return '$_temp0';
  }

  @override
  String get notifReminderWeekly => 'À segunda-feira';

  @override
  String get notifReminderDaysLead => '';

  @override
  String notifReminderDaysTrail(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'dias antes',
      one: 'dia antes',
    );
    return '$_temp0';
  }

  @override
  String notifReminderTimeFooter(int first, int last) {
    return 'Pode escolher os dois. De $first a $last dias.';
  }

  @override
  String get notifReminderHour => 'Hora do lembrete';

  @override
  String hourMorning(int hour) {
    return '$hour da manhã';
  }

  @override
  String get hourMidnight => 'Meia-noite';

  @override
  String hourDawn(int hour) {
    return '$hour da madrugada';
  }

  @override
  String get hourNoon => 'Meio-dia';

  @override
  String hourAfternoon(int hour) {
    return '$hour da tarde';
  }

  @override
  String hourEvening(int hour) {
    return '$hour da noite';
  }

  @override
  String get notifRosterChange => 'Alterações na escala';

  @override
  String get notifRosterOversight => 'Alterações na escala de todos os cultos';

  @override
  String get notifRosterChangeSub => 'Quando é adicionado ou removido de um serviço';

  @override
  String get notifMemberJoined => 'Novo colaborador';

  @override
  String get notifMemberJoinedSub => 'Quando alguém se junta com um convite';

  @override
  String get notifMemberLeft => 'Colaborador saiu';

  @override
  String get notifMemberLeftSub => 'Quando alguém sai da igreja';

  @override
  String get notifThisChurch => 'Notificações desta igreja';

  @override
  String get notifPermissionOff => 'As notificações estão desativadas. Ative-as nas Definições.';

  @override
  String get notifEnable => 'Ativar notificações';

  @override
  String get notifAskTitle => 'Saiba quando está de serviço';

  @override
  String get notifAskBody =>
      'Ficará também a saber quando a escala muda e receberá, todas as segundas à noite, um lembrete dos serviços da semana';

  @override
  String get notifNextTitle => 'Um lembrete antes de cada serviço';

  @override
  String notifNextBody(String date) {
    return 'Ficará também a saber quando a escala muda. O seu próximo serviço é a $date';
  }

  @override
  String get notifNextBodyToday => 'Ficará também a saber quando a escala muda. O seu próximo serviço é hoje';

  @override
  String get notifSeenByArrangers => 'Quem organiza a escala pode ver se tem as notificações ativadas';

  @override
  String notifRosterSeenByArrangers(String kind) {
    return 'Quem organiza a escala pode ver se tem as notificações de «$kind» ativadas';
  }

  @override
  String get notifAskLater => 'Agora não';

  @override
  String get notifCardHide => 'Não mostrar novamente';

  @override
  String get notifOpenSettings => 'Ativar nas definições do sistema';

  @override
  String get notifNotAllowed => 'As notificações ainda não estão ativas. Quando lhe for pedido, toque em «Permitir».';

  @override
  String get notifRegisterFailed =>
      'As notificações ainda não estão configuradas. A app volta a tentar na próxima vez que a abrir.';

  @override
  String get notifTroubleTitle => 'As notificações ainda não funcionam';

  @override
  String get notifTroubleRetry => 'Tentar de novo';

  @override
  String get notifTroubleOther =>
      'Este telemóvel não consegue ativar as notificações neste momento. Atualize a app e tente de novo.';

  @override
  String get pushView => 'Ver';

  @override
  String nameTaken(String name) {
    return 'Aqui já há alguém chamado $name';
  }

  @override
  String get staffDuties => 'Funções';

  @override
  String get joinService => 'Adicionar a um culto';

  @override
  String leaveService(String service) {
    return 'Remover de $service';
  }

  @override
  String get noneChosen => 'Nenhum';

  @override
  String zoneSwitch(String service) {
    return 'Colaborador de $service';
  }

  @override
  String zoneLeft(String service) {
    return 'Já não está em $service';
  }

  @override
  String renameNoAccount(String name) {
    return '$name é um colaborador sem conta';
  }

  @override
  String get eventRosterGone => 'Não foi possível encontrar a escala deste evento';

  @override
  String get eventRoster => 'Escala';

  @override
  String eventRosterPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pessoas',
      one: '1 pessoa',
    );
    return '$_temp0';
  }

  @override
  String get arrangeEventRoster => 'Organizar a escala';

  @override
  String get eventNameFirst => 'Introduza primeiro um nome';

  @override
  String get eventRosterEmpty => 'Ainda sem funções';

  @override
  String get addEventStaff => 'Adicionar colaboradores';

  @override
  String get copyDuties => 'Copiar de outro evento';

  @override
  String get copyDutiesHeader => 'Copiar as funções de que evento?';

  @override
  String get copyDutiesNone => 'Ainda não há escalas de outros eventos';

  @override
  String dutiesCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count funções adicionadas',
      one: '1 função adicionada',
    );
    return '$_temp0';
  }

  @override
  String get noZoneYet => 'Ainda não está em nenhum culto. Peça a um administrador que o adicione.';

  @override
  String welcomeWaitTitle(String church) {
    return 'Bem-vindo a $church';
  }

  @override
  String get welcomeWaitBody => 'Quando um administrador o adicionar a um culto, verá aqui a escala.';

  @override
  String get waitsForZone => 'Ainda sem cultos';

  @override
  String waitingForZone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count colaboradores ainda não têm cultos',
      one: '1 colaborador ainda não tem cultos',
    );
    return '$_temp0';
  }

  @override
  String get inviteZones => 'Colaborador destes cultos';

  @override
  String get inviteZonesFooter => 'Sem nenhum marcado, não verão nenhuma escala até os adicionar a um culto.';

  @override
  String get photoImport => 'Importar escala';

  @override
  String get photoImportAction => 'Importar escala';

  @override
  String get photoIntro => 'A IA lê fotos, PDF, Word e Excel';

  @override
  String photoRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Restam $count importações este mês',
      one: 'Resta 1 importação este mês',
    );
    return '$_temp0 · repõe-se no dia 1';
  }

  @override
  String get photoTake => 'Tirar foto';

  @override
  String get photoPick => 'Escolher foto';

  @override
  String get photoPickFile => 'Escolher ficheiro';

  @override
  String get filePdfTooLarge => 'O PDF tem mais de 20 MB. Use capturas de ecrã.';

  @override
  String get fileOfficeTooLarge => 'O ficheiro Word ou Excel tem mais de 10 MB. Guarde-o como PDF.';

  @override
  String get fileTooMuch => 'O ficheiro tem demasiado conteúdo. Deixe só a escala e tente novamente.';

  @override
  String get fileTooManyPages => 'O ficheiro tem mais de 10 páginas. Deixe só as da escala.';

  @override
  String get fileLocked => 'O ficheiro tem palavra-passe. Remova-a ou use capturas de ecrã.';

  @override
  String get fileUnreadable => 'Não é possível abrir o ficheiro. Experimente outro ou use capturas de ecrã.';

  @override
  String get fileFailed => 'Não foi possível ler o ficheiro. Experimente capturas de ecrã nítidas.';

  @override
  String get fileOfficeUnavailable =>
      'De momento não é possível ler ficheiros Word ou Excel. Guarde como PDF e tente novamente.';

  @override
  String photoRecognizing(String elapsed) {
    return 'A ler · há $elapsed';
  }

  @override
  String get photoRecognizingHint => 'Costuma demorar cerca de um minuto';

  @override
  String photoStillRecognizing(String elapsed) {
    return 'Ainda a ler · há $elapsed';
  }

  @override
  String get photoStillRecognizingHint => 'Está a demorar mais do que o normal. Só mais um momento.';

  @override
  String photoChurchLimit(int limit) {
    String _temp0 = intl.Intl.pluralLogic(
      limit,
      locale: localeName,
      other: 'As $limit importações deste mês já foram usadas',
      one: 'A importação deste mês já foi usada',
    );
    return '$_temp0. Há mais no dia 1 do mês seguinte.';
  }

  @override
  String get photoPlatformOff => 'A leitura com IA está em pausa este mês e retoma no mês seguinte';

  @override
  String get photoTooLarge => 'A foto é demasiado grande. Recorte-a só à tabela e tente novamente.';

  @override
  String get photoFailed => 'Não foi possível ler esta foto. Experimente uma mais nítida.';

  @override
  String get photoUnavailable => 'A leitura com IA não está disponível neste momento. Tente mais tarde.';

  @override
  String get importPreview => 'Pré-visualização';

  @override
  String importFixFirst(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count coisas por corrigir',
      one: '1 coisa por corrigir',
    );
    return '$_temp0';
  }

  @override
  String get importNoDay => 'Data pouco clara';

  @override
  String importWhoIs(String name) {
    return 'Quem é «$name»?';
  }

  @override
  String get importAddAllStaff => 'Adicionar como colaboradores os não encontrados';

  @override
  String importApplied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dias importados',
      one: '1 dia importado',
    );
    return '$_temp0';
  }

  @override
  String importEventsHeader(int count) {
    return 'Eventos · $count selecionados';
  }

  @override
  String get importEventOnCalendar => 'Já está no calendário';

  @override
  String get importEventNoDate => 'Não foi encontrada data';

  @override
  String get importSkipEvent => 'Não importar este evento';

  @override
  String importApplyBoth(int days, int events) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days dias',
      one: '1 dia',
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
      other: '$days dias',
      one: '1 dia',
    );
    String _temp1 = intl.Intl.pluralLogic(
      events,
      locale: localeName,
      other: '$events eventos',
      one: '1 evento',
    );
    return 'Importados $_temp0, $_temp1';
  }

  @override
  String importAppliedEvents(int events) {
    String _temp0 = intl.Intl.pluralLogic(
      events,
      locale: localeName,
      other: '$events eventos',
      one: '1 evento',
    );
    return 'Importados $_temp0';
  }

  @override
  String importEventsFailed(String names) {
    return 'Não importados: $names';
  }

  @override
  String get importNothing => 'Não foram encontradas datas futuras na escala';

  @override
  String get importNotInList =>
      'Não está na lista de colaboradores (adicionado como escrito, sem associação a uma conta)';

  @override
  String importNear(String names) {
    return 'Nomes parecidos na lista: $names';
  }

  @override
  String get importAmbiguous => 'Não se sabe quem é (sem associação a uma conta)';

  @override
  String get importUnknownDuties => 'Este culto não tem estas funções';

  @override
  String get importPastDays => 'Datas passadas, não importadas';

  @override
  String get importBadRows => 'Linhas ilegíveis';

  @override
  String get jsonHint => 'Cole aqui a resposta completa da IA';

  @override
  String get next2 => 'Pré-visualização';

  @override
  String get calConnect => 'Ligar o Google Agenda';

  @override
  String get calReconnect => 'Voltar a ligar';

  @override
  String get calNeedsReconnectStaff =>
      'Não é possível carregar o calendário neste momento. Peça a um administrador que o volte a ligar.';

  @override
  String get calPickCalendar => 'Escolher um calendário';

  @override
  String get calDisconnect => 'Desligar';

  @override
  String get calDisconnectTitle => 'Desligar o Google Agenda?';

  @override
  String get calDisconnectBody =>
      'Os eventos adicionados na app ou com escala ficam. Os outros do Google Agenda deixam de aparecer.';

  @override
  String get calConnectNote => 'Só lê e escreve no calendário que escolher';

  @override
  String get calConnectScopes => 'No ecrã da Google, deixe todas as permissões marcadas';

  @override
  String get calConnectNoteCard => 'Se a sua igreja já o usa, pode trazê-lo para aqui';

  @override
  String get calReconnectGoogle => 'Voltar a ligar o Google Agenda';

  @override
  String get calReconnectNote => 'O acesso expirou. Depois de ligar, sincroniza automaticamente.';

  @override
  String get calConnectorLeft => 'Quem o ligou já não é administrador';

  @override
  String get calConnectorOut => 'Quem o ligou saiu da igreja';

  @override
  String get calConnectorWithdrew => 'Quem o ligou desligou-o';

  @override
  String get calTakeOver => 'Ligar com a minha conta';

  @override
  String get calTakeOverTitle => 'Ligue o Google Agenda com a sua conta';

  @override
  String calTakeOverAccountNote(String calendar) {
    return 'Para usar outra conta, primeiro partilhe “$calendar” com ela no Google Agenda, com a permissão “Fazer alterações e ver detalhes do evento”';
  }

  @override
  String calTakeOverNote(String calendar) {
    return 'Só lê e escreve em “$calendar”';
  }

  @override
  String calTakeOverReadonly(String calendar) {
    return 'Esta conta não pode editar “$calendar”';
  }

  @override
  String get calStillSyncing => 'O calendário continua a sincronizar';

  @override
  String get calOtherAccount => 'Usar outra conta';

  @override
  String get calTakenOver => 'O Google Agenda está agora ligado por si';

  @override
  String calConnectedBy(String name) {
    return 'Ligado por $name';
  }

  @override
  String get calConnectedByYou => 'Ligado por si';

  @override
  String get calNotAdminNote => 'Já não é administrador. O calendário da igreja continua a sincronizar com esta conta.';

  @override
  String get calPickNote => 'Depois, os eventos sincronizam com o Google Agenda';

  @override
  String get calStepAccount => 'Inicie sessão com a conta Google da igreja';

  @override
  String get calStepPermissions => 'Marque todas as permissões';

  @override
  String get calStepCalendar => 'Escolha o calendário da igreja';

  @override
  String get calStepCalendarNote => 'Não um pessoal: os colaboradores veem todos os eventos';

  @override
  String get calGoToGoogle => 'Continuar para a Google';

  @override
  String get calNotConnectedYet => 'O Google Agenda ainda não está ligado';

  @override
  String get calTryAgain => 'Tentar novamente';

  @override
  String get calConnectLater => 'Agora não';

  @override
  String get googleCalendar => 'Google Agenda';

  @override
  String get calPrimary => 'Calendário principal da conta';

  @override
  String get calPickFooter => 'Os colaboradores veem todos os eventos deste calendário';

  @override
  String get calPrimaryTitle => 'Usar o calendário principal da conta?';

  @override
  String get calPrimaryBody => 'Os colaboradores veem tudo, incluindo os eventos privados';

  @override
  String get calPrimaryUse => 'Usar';

  @override
  String get calNoEvents => 'Sem eventos este mês';

  @override
  String calNoEventsFiltered(String filter) {
    return 'Sem eventos «$filter» este mês';
  }

  @override
  String get calShowAllEvents => 'Mostrar todos os eventos';

  @override
  String get calNoEventsMine => 'Sem eventos relacionados comigo este mês';

  @override
  String get calNoEventsThatDay => 'Sem eventos neste dia';

  @override
  String get calAllDay => 'Todo o dia';

  @override
  String get calGoogleOnly => 'Altere este evento no Google Agenda';

  @override
  String get calNewEvent => 'Novo evento';

  @override
  String get calNewEventGroup => 'Adicionar a que grupo?';

  @override
  String get calEditEvent => 'Editar evento';

  @override
  String get calTitle => 'Nome do evento';

  @override
  String get calLocation => 'Local';

  @override
  String get calStart => 'Início';

  @override
  String get calEnd => 'Fim';

  @override
  String get calDelete => 'Eliminar evento';

  @override
  String calDeleted(String title) {
    return 'Eliminado: $title';
  }

  @override
  String get calOutOfDate => 'Não foi possível. O calendário acabou de mudar. Verifique-o e tente novamente.';

  @override
  String get calSaved => 'Evento guardado';

  @override
  String get calRecurThis => 'Este evento';

  @override
  String get calRecurFollowing => 'Este e os eventos seguintes';

  @override
  String get calRecurAll => 'Todos os eventos';

  @override
  String get calRecurDeleteThis => 'Eliminar este evento';

  @override
  String get calRecurDeleteFollowing => 'Eliminar este e os eventos seguintes';

  @override
  String get calRecurDeleteAll => 'Eliminar todos os eventos';

  @override
  String get calRecurSaveTitle => 'Guardar evento recorrente';

  @override
  String get calRecurDeleteTitle => 'Eliminar evento recorrente';

  @override
  String get calPrevMonth => 'Mês anterior';

  @override
  String get calNextMonth => 'Mês seguinte';

  @override
  String get prevMeetingDay => 'Reunião anterior';

  @override
  String get nextMeetingDay => 'Reunião seguinte';

  @override
  String get calMonthAndList => 'Mês e lista';

  @override
  String get calHideMonth => 'Só a lista';

  @override
  String get calPickMonth => 'Escolher mês';

  @override
  String get calThisMonth => 'Este mês';

  @override
  String get calendarSetting => 'Calendário';

  @override
  String get support => 'Apoiar Martha, sit';

  @override
  String get supportVerse =>
      'Mas para egualdade; n’este tempo presente, a vossa abundancia suppra a falta dos outros, para que tambem a sua abundancia suppra a vossa falta, para que haja egualdade; Como está escripto: «O que muito colheu não teve de mais; e o que pouco não teve de menos.»';

  @override
  String get supportVerseSource => '2 Coríntios 8:14–15 (Almeida Revista e Corrigida, 1911)';

  @override
  String get supportInvite =>
      'Todas as igrejas podem usá-la gratuitamente. Se tiver algum a mais, pode ajudar a partilhar os custos do servidor.';

  @override
  String get supportTips => 'Apoio único';

  @override
  String get supportMonthly => 'Apoio mensal';

  @override
  String supportPerMonth(String price) {
    return '$price/mês';
  }

  @override
  String get supportRestore => 'Restaurar compras';

  @override
  String get supportRate => 'Apoie-nos com uma avaliação';

  @override
  String supportMonthlyTerms(String store) {
    return 'Renova automaticamente todos os meses. Cancele quando quiser nas suas subscrições da $store.';
  }

  @override
  String get manageSubscription => 'Gerir subscrição';

  @override
  String get supportThanks => 'Obrigado pelo seu apoio';

  @override
  String get supportThanksBody => 'O seu apoio ajuda a cobrir os custos do servidor';

  @override
  String get supportPending => 'A processar o pagamento';

  @override
  String get supportFailed => 'O pagamento não foi concluído. Não foi cobrado.';

  @override
  String get supportUnavailable => 'Não é possível contactar a loja neste momento. Tente mais tarde.';

  @override
  String get supportComingSoon => 'O apoio na app chega em breve';

  @override
  String get supporterBadge => 'Apoiante';

  @override
  String get appIcon => 'Ícone da app';

  @override
  String get appIconSupporterOnly => 'Os apoiantes mensais podem mudar o ícone da app';

  @override
  String supportMonthlyTermsAndIcons(String store) {
    return 'Os apoiantes mensais podem mudar o ícone da app. Renova automaticamente todos os meses. Cancele quando quiser nas suas subscrições da $store.';
  }

  @override
  String get appIconDefault => 'Predefinido';

  @override
  String get appIconGreen => 'Verde';

  @override
  String get appIconPurple => 'Roxo';

  @override
  String get appIconNight => 'Noite';

  @override
  String get goHome => 'Ir para o início';

  @override
  String get churchNotFound => 'Não foi possível encontrar esta igreja';

  @override
  String get churchEntryNotMember => 'Peça uma ligação de convite a um administrador';

  @override
  String get churchUrlCopy => 'Copiar endereço da igreja';

  @override
  String get addToHome => 'Adicionar ao ecrã principal';

  @override
  String get addToHomeIosNote =>
      'No iPhone, os ícones já adicionados não se atualizam. Depois de mudar o nome ou o logótipo, elimine o ícone e adicione-o de novo.';

  @override
  String get addToHomeLater => 'Agora não';

  @override
  String addToHomeDone(String name) {
    return 'Adicionado. A partir de agora, toque no ícone «$name» no telemóvel para abrir.';
  }

  @override
  String get addToHomeIntro => 'Da próxima vez, toque no ícone do ecrã principal para abrir a escala';

  @override
  String addToHomeBrowserGuide(String device, String browser) {
    return '$device · guia do $browser';
  }

  @override
  String get addToHomeChooseBrowser => 'Tem um aspeto diferente?';

  @override
  String get addToHomeChooseGuide => 'Escolher um guia';

  @override
  String get addToHomeSafariLayoutTitle => 'Aspeto do Safari';

  @override
  String get addToHomeSafariLayoutHint => 'Escolha conforme os botões da sua barra de ferramentas';

  @override
  String get addToHomeSafariMoreChoice => 'Vejo «⋯»';

  @override
  String get addToHomeSafariShareChoice => 'Vejo o ícone de partilha';

  @override
  String get addToHomeSafariMoreShare => 'Toque em «⋯» e depois em «Partilhar»';

  @override
  String get addToHomeSafariDirectShareHint =>
      'A barra de endereço pode estar na parte superior ou inferior. Procure o quadrado com uma seta para cima.';

  @override
  String get addToHomeInApp => 'Navegador integrado na app';

  @override
  String get addToHomeOtherBrowser => 'Outro navegador';

  @override
  String get addToHomeScreenshotNote => 'Toque no botão assinalado com um círculo no seu navegador';

  @override
  String get addToHomeAddressBar => 'Barra de endereço';

  @override
  String get addToHomeChromeShare => 'Toque no ícone de partilha junto à barra de endereço';

  @override
  String get addToHomeChromeShareHint => 'Não o menu «⋯» nem «Partilhar o Chrome»';

  @override
  String get addToHomeChromeScroll => 'Não o vê? Expanda a folha de partilha e desloque-se para baixo.';

  @override
  String get addToHomeSafariShare => 'Toque no ícone de partilha no Safari';

  @override
  String get addToHomeFirefoxShare => 'Toque no ícone de partilha na barra de endereço';

  @override
  String get addToHomeIpadMore => 'No iPad, se não vir esta opção, toque primeiro em «Mais» na folha de partilha';

  @override
  String get addToHomeSelectAdd => 'Toque em «Adicionar ao ecrã principal»';

  @override
  String get addToHomeShareMore =>
      'Se só vir uma fila de ícones, toque primeiro em «Ver mais». Nas versões mais antigas, desloque-se para baixo.';

  @override
  String get addToHomeIosConfirm =>
      'Se existir o interruptor «Abrir como app Web», deixe-o ativo. Depois, toque em «Adicionar» no canto superior direito.';

  @override
  String get addToHomeOpenTitle => 'Vá ao ecrã principal e toque no novo ícone';

  @override
  String addToHomeMenu(String browser) {
    return 'Toque no menu do $browser';
  }

  @override
  String get addToHomeChromeInstall => 'Instale e crie um atalho → Instalar';

  @override
  String get addToHomeChromeInstallHint =>
      'Nas versões mais antigas pode dizer «Adicionar ao ecrã principal» ou «Instalar aplicação». Escolha Instalar, não Criar atalho.';

  @override
  String get addToHomeFirefoxInstallHint =>
      'Depois siga as indicações do telemóvel. Se só vir «Adicionar ao ecrã principal», pode criar apenas um atalho do navegador.';

  @override
  String get addToHomeTrouble => 'Não encontra «Adicionar ao ecrã principal»?';

  @override
  String get addToHomeSafariTrouble =>
      'Deslize a folha de partilha para cima para ver mais ações. Continua sem a ver? Toque em «Editar ações» na parte inferior.';

  @override
  String addToHomeExternalTitle(String browser) {
    return 'Abra primeiro no $browser';
  }

  @override
  String addToHomeExternalHint(String browser) {
    return 'Copie o endereço da igreja, cole-o na barra de endereço do $browser e continue com o guia';
  }

  @override
  String get addToHomeEmbeddedHint =>
      'Está a ver esta página dentro de uma app. Mude primeiro para o navegador do telemóvel.';

  @override
  String get addToHomeUnknownHint => 'Experimente os passos abaixo';

  @override
  String addToHomeCopiedForBrowser(String browser) {
    return 'Copiado. Abra o $browser e cole-o na barra de endereço.';
  }

  @override
  String get addToHomePhoneOnly => 'Abra o endereço da igreja no telemóvel e depois adicione-o ao ecrã principal';

  @override
  String get addToHomeNotificationsAfter =>
      'Depois de a abrir a partir do ecrã principal, ative as notificações nas Definições para receber avisos dos serviços';

  @override
  String get addToHomeIosShare => 'Partilhar';

  @override
  String get addToHomeIosAdd => 'Adicionar';

  @override
  String addToHomeIosOpen(String name) {
    return 'Toque no ícone «$name» no telemóvel para abrir e inicie sessão novamente';
  }

  @override
  String get addToHomeAndroidAdd => 'Adicionar ao ecrã principal';

  @override
  String get addToHomeAndroidInstall => 'Instalar';

  @override
  String addToHomeAndroidOpen(String name) {
    return 'Toque no ícone «$name» no telemóvel para abrir';
  }

  @override
  String get addToHomeCardBody => 'Abra com um toque e receba avisos dos serviços';

  @override
  String get addToHomeCardHide => 'Não mostrar novamente';

  @override
  String get notifNeedsHomeScreen => 'Para receber notificações, adicione primeiro ao ecrã principal';

  @override
  String get churchLink => 'Ligação da página inicial';

  @override
  String get churchLinkNone => 'Não definida';

  @override
  String get churchLinkTitle => 'Título';

  @override
  String get churchLinkBody => 'Descrição (opcional)';

  @override
  String get churchLinkUrl => 'Ligação';

  @override
  String get churchLinkNeedsTitle => 'Introduza um título';

  @override
  String get churchLinkNeedsHttps => 'Introduza uma ligação que comece por https://';

  @override
  String get churchLinkRemove => 'Remover a ligação da página inicial';

  @override
  String get churchLinkRemoved => 'Ligação da página inicial removida';

  @override
  String get churchLinkOpens => 'Abre no navegador';

  @override
  String get linkSource => 'Atualizar todos os dias (opcional)';

  @override
  String get linkSourceUrl => 'URL do conteúdo (JSON)';

  @override
  String get linkFetchTime => 'Hora da atualização diária';

  @override
  String get linkSourceFooter => 'Uma vez por dia, à hora definida, é substituído pelo do dia.';

  @override
  String get linkSourceFormat => 'Sobre o formato';

  @override
  String linkSourceUpdated(String time) {
    return 'Última atualização: $time';
  }

  @override
  String linkSourceFailed(String reason) {
    return 'Falhou a última obtenção: $reason';
  }

  @override
  String linkSourceFetched(String title) {
    return 'Guardado. Obtido «$title».';
  }

  @override
  String get linkErrTimeout => 'O site não respondeu em 30 segundos';

  @override
  String get linkErrTooLarge => 'O conteúdo tem mais de 64 KB';

  @override
  String get linkErrBadFormat => 'O conteúdo não é um JSON completo com data, título, texto e ligação';

  @override
  String get linkErrNotHttps => 'O URL ou um redirecionamento não é https';

  @override
  String linkErrHttp(String status) {
    return 'O site devolveu um erro ($status)';
  }

  @override
  String get linkErrNetwork => 'Não foi possível aceder ao site';

  @override
  String get linkErrUnknown => 'Algo correu mal. Tente novamente.';

  @override
  String get webhook => 'Ligar outros sistemas';

  @override
  String get webhookRowSub => 'Por exemplo, para passar as alterações a um grupo do LINE';

  @override
  String get webhookUrl => 'URL do webhook';

  @override
  String get webhookNeedsHttps => 'Introduza um URL que comece por https://';

  @override
  String get webhookCalendar => 'Alterações no calendário';

  @override
  String get webhookCalendarHint => 'Eventos adicionados, editados ou eliminados';

  @override
  String get webhookRoster => 'Alterações na escala';

  @override
  String get webhookRosterHint => 'As alterações feitas em poucos minutos são enviadas em conjunto';

  @override
  String get webhookWhichEvents => 'Quais eventos';

  @override
  String get webhookWhichEventsAll => 'Todos';

  @override
  String get webhookEventsAll => 'Todos os eventos';

  @override
  String webhookWhichEventsCount(int count) {
    return '$count escolhidos';
  }

  @override
  String get webhookWeekly => 'Escala semanal';

  @override
  String get webhookWeeklyOff => 'Desativada';

  @override
  String get webhookWeeklyFooter => 'Todas as semanas envia para o URL do webhook as escalas dos próximos 7 dias';

  @override
  String get webhookWeeklySendNow => 'Enviar agora';

  @override
  String get webhookWeeklySendNowFooter =>
      'Envia agora, uma vez, as escalas dos próximos 7 dias; a semanal continua a ser enviada';

  @override
  String get webhookWeeklySendBusy => 'Já está a enviar. Tente novamente daqui a pouco';

  @override
  String get webhookWeeklyDay => 'Dia';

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
  String get webhookWhen => 'Quando enviar';

  @override
  String get webhookWhenNow => 'De imediato';

  @override
  String webhookWhenDaily(String hour) {
    return 'Todos os dias, $hour';
  }

  @override
  String get webhookWhenNowFooter => 'As alterações são enviadas em poucos minutos';

  @override
  String get webhookWhenDailyFooter => 'As alterações de um dia são enviadas num único aviso a esta hora';

  @override
  String get webhookWeeklyServices => 'Que cultos';

  @override
  String get webhookFooter =>
      'Quando o calendário ou uma escala muda, o Martha, sit envia o que mudou para este URL e também pode enviar as escalas uma vez por semana. Receba-o com uma ferramenta como o n8n ou o Make para o passar a um grupo do LINE ou a outro lado.';

  @override
  String get webhookGuide => 'Guia de configuração';

  @override
  String get webhookTest => 'Enviar teste';

  @override
  String webhookLast(String time, String result) {
    return 'Último envio: $time · $result';
  }

  @override
  String get webhookOk => 'Com êxito';

  @override
  String webhookHttp(String status) {
    return 'Respondeu $status';
  }

  @override
  String get webhookTimeout => 'Tempo esgotado';

  @override
  String get webhookNetwork => 'Não foi possível ligar';

  @override
  String get webhookRotate => 'Substituir o segredo';

  @override
  String get webhookRotateTitle => 'Substituir o segredo?';

  @override
  String get webhookRotateMessage => 'O segredo antigo deixa de funcionar de imediato. Quem recebe tem de usar o novo.';

  @override
  String get webhookRotateAction => 'Substituir';

  @override
  String get webhookSecretTitle => 'Segredo de assinatura';

  @override
  String get webhookSecretShow => 'Mostrar';

  @override
  String get webhookSecretHide => 'Ocultar';

  @override
  String get webhookSecretFooter => 'Use este segredo para verificar que as notificações vêm do Martha, sit.';

  @override
  String get webhookCopySecret => 'Copiar';

  @override
  String get webhookSecretCopied => 'Segredo copiado';

  @override
  String get webhookSecretChanged => 'Segredo substituído';

  @override
  String get webhookOff => 'Desligar';

  @override
  String get webhookOffTitle => 'Desligar?';

  @override
  String get webhookOffMessage => 'O URL e o segredo serão eliminados. Terá de o configurar novamente.';

  @override
  String get webhookOffAction => 'Desligar';

  @override
  String get exportData => 'Exportar dados';

  @override
  String get exported => 'Exportado';

  @override
  String get exportCsvFile => 'Escalas.csv';

  @override
  String get exportCsvDate => 'Data';

  @override
  String get exportCsvService => 'Culto ou evento';

  @override
  String get exportCsvRole => 'Função';

  @override
  String get exportCsvPeople => 'Colaboradores';

  @override
  String get errMoveInvalid => 'Este não é um ficheiro de transferência. Verifique se escolheu o ficheiro certo.';

  @override
  String get errMoveTooLarge =>
      'Mais de 2000 colaboradores ou 20 000 escalas não podem ser transferidos automaticamente. Abra um pedido para o marthasit no GitHub.';

  @override
  String get moveFromSelfHost => 'Transferir da versão antiga';

  @override
  String get moveIntro =>
      'Execute o comando de transferência na Cloud Shell da versão antiga (church-staff-pwa) e carregue o ficheiro de transferência que ele cria. A igreja só é criada depois de confirmar a pré-visualização.';

  @override
  String get movePickFile => 'Escolher ficheiro de transferência';

  @override
  String get moveHowTo => 'Como criar o ficheiro de transferência';

  @override
  String get moveReading => 'A ler o ficheiro de transferência…';

  @override
  String get moveContents => 'Conteúdo do ficheiro de transferência';

  @override
  String get moveMembers => 'Colaboradores';

  @override
  String moveMembersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pessoas',
      one: '1 pessoa',
    );
    return '$_temp0';
  }

  @override
  String get moveRosters => 'Escalas';

  @override
  String moveRostersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count escalas',
      one: '1 escala',
    );
    return '$_temp0';
  }

  @override
  String get moveServices => 'Cultos';

  @override
  String get moveWhoAmI => 'Qual destes nomes é o seu?';

  @override
  String get moveWhoAmIFooter =>
      'Escolha-se para trazer as suas escalas e pequenos grupos da versão antiga para esta conta. Caso contrário, o antigo utilizador passa a ser outra pessoa que ainda não iniciou sessão.';

  @override
  String get moveCreate => 'Criar igreja e transferir';

  @override
  String moveDone(String church) {
    return '«$church» criada';
  }

  @override
  String get noAccount => 'Sem conta';

  @override
  String noAccountCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pessoas sem conta',
      one: '1 pessoa sem conta',
    );
    return '$_temp0';
  }

  @override
  String claimTitle(String church) {
    return 'Juntar-se a $church?';
  }

  @override
  String get claimBody => 'Os seus serviços anteriores foram transferidos para o Martha, sit.';

  @override
  String claimByNameTitle(String name) {
    return 'É «$name» nas escalas?';
  }

  @override
  String claimByNameBody(String name) {
    return 'Se sim, o que está escalado para «$name» e os respetivos cultos passam a ser seus';
  }

  @override
  String claimSmallGroups(String groups) {
    return 'Pequenos grupos: $groups';
  }

  @override
  String claimServe(String service, String duty) {
    return '$service: $duty';
  }

  @override
  String get claimByNameYes => 'Sou eu';

  @override
  String get claimByNameNo => 'Não sou eu';

  @override
  String claimByNameDone(String name) {
    return 'As escalas de «$name» são agora suas';
  }

  @override
  String get claimJoin => 'Juntar-me';

  @override
  String get claimDecline => 'Não me juntar';

  @override
  String get movedPasswordNote =>
      'Transferiu da versão antiga? Crie uma nova conta com o mesmo e-mail. Se for um endereço Google, também pode iniciar sessão com o Google.';

  @override
  String get pendingDelete => 'Eliminar este registo';

  @override
  String pendingDeleteTitle(String name) {
    return 'Eliminar o registo de «$name»?';
  }

  @override
  String get pendingDeleteBody => 'Deixa de o poder reivindicar pelo e-mail. O nome fica nas escalas.';

  @override
  String get pendingDeleted => 'Eliminado';

  @override
  String get pendingRenamed => 'Nome alterado';

  @override
  String get claimAskEntry => 'Já está na escala?';

  @override
  String get claimAskPick => 'Qual destes nomes é o seu?';

  @override
  String claimAskTitle(String name) {
    return 'É «$name»?';
  }

  @override
  String claimAskBody(String name) {
    return 'Quando um administrador confirmar, o que está escalado para «$name» e os respetivos cultos passam a ser seus';
  }

  @override
  String get claimAskSend => 'Enviar';

  @override
  String claimAskWaiting(String name) {
    return 'A aguardar que um administrador confirme que é «$name»';
  }

  @override
  String claimAsksCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pessoas dizem que estão na escala',
      one: '1 pessoa diz que está na escala',
    );
    return '$_temp0';
  }

  @override
  String claimAskSays(String name) {
    return 'Diz que é «$name»';
  }

  @override
  String get claimAskConfirm => 'Confirmar';

  @override
  String claimAskConfirmLabel(String name) {
    return 'Confirmar $name';
  }

  @override
  String claimAskDenyLabel(String name) {
    return 'Recusar $name';
  }

  @override
  String get claimAskDenied => 'Recusado';

  @override
  String get mergePending => 'Juntar a um colaborador sem conta';

  @override
  String get mergePendingFooter => 'Se já estava na escala, ao juntar recupera-se o que serve';

  @override
  String get mergePendingPick => 'Escolher um colaborador sem conta';

  @override
  String mergePendingTitle(String pending, String member) {
    return '$pending e $member são a mesma pessoa?';
  }

  @override
  String mergePendingSameName(String name) {
    return 'Estes dois $name são a mesma pessoa?';
  }

  @override
  String get mergePendingBody => 'Depois de juntos, não se podem separar';

  @override
  String get presetIdentities => 'Função na igreja ao entrar';

  @override
  String mergePendingIdentities(String name, String identities, String member) {
    return 'As funções definidas antes para $name ($identities) serão adicionadas a $member';
  }

  @override
  String get mergePendingAction => 'Juntar';

  @override
  String get merged => 'Juntados';

  @override
  String get mergeSuggestion => 'Também aparece com este nome, sem conta';

  @override
  String mergeSuggestionLabel(String name) {
    return 'Juntar $name';
  }

  @override
  String get fundingTitle => 'O apoio deste mês';

  @override
  String fundingProgress(String available, String target) {
    return '$available / $target';
  }

  @override
  String fundingBalanceShort(String amount) {
    return 'Até agora faltam $amount';
  }

  @override
  String get fundingBalanceEven => 'Até agora, receitas e custos estão equilibrados';

  @override
  String fundingBalanceOver(String amount) {
    return 'Até agora há $amount a mais';
  }

  @override
  String fundingBalanceOverMonths(String amount, int months) {
    String _temp0 = intl.Intl.pluralLogic(
      months,
      locale: localeName,
      other: 'mais $months meses',
      one: 'mais 1 mês',
    );
    return 'Até agora há $amount a mais, o suficiente para cerca de $_temp0';
  }

  @override
  String fundingCarried(String amount) {
    return 'Inclui $amount transitados de meses anteriores';
  }

  @override
  String get fundingCosts => 'Custos do servidor';

  @override
  String fundingTarget(String amount) {
    return 'Meta mensal $amount';
  }

  @override
  String get fundingTargetUpdating => 'A atualizar a meta mensal…';

  @override
  String get fundingCostsHeader => 'Custos';

  @override
  String get fundingCostsFooter =>
      'Atualize quando os preços mudarem. Introduza o que foi realmente pago. Os itens anuais são repartidos por igual pelos meses; um item único conta apenas no mês em que foi pago e, se for pago no fim do mês, pode indicar o mês seguinte. Os nomes e os valores são públicos na página de apoio.';

  @override
  String get supportRecords => 'Pagamentos de apoio';

  @override
  String supportRecordsMonth(String month, int count) {
    return '$month: $count';
  }

  @override
  String get supportKindAll => 'Todos';

  @override
  String get supportKindOnce => 'Único';

  @override
  String get supportKindMonthly => 'Mensal';

  @override
  String get paidOnWeb => 'Site';

  @override
  String get supportRefunded => 'Reembolsado';

  @override
  String supportMonthSplit(String once, String monthly) {
    return 'Único $once · Mensal $monthly';
  }

  @override
  String get supportRecordsNone => 'Ainda sem pagamentos de apoio';

  @override
  String get fundingMonthsHeader => 'Últimos meses';

  @override
  String fundingMonthValue(String received, String target) {
    return '$received / $target';
  }

  @override
  String get costAdd => 'Adicionar item';

  @override
  String get costEdit => 'Item de custo';

  @override
  String get costName => 'Nome';

  @override
  String get costAmount => 'Valor';

  @override
  String get costPerMonth => 'Mensal';

  @override
  String get costPerYear => 'Anual';

  @override
  String get costPerOnce => 'Único';

  @override
  String get costPaidMonth => 'Mês do pagamento (por exemplo 2026-10)';

  @override
  String get costStartMonth => 'Conta a partir do mês (por exemplo 2026-11; vazio é 2026-10)';

  @override
  String costValueOnce(String amount) {
    return '$amount · único';
  }

  @override
  String costValueMonth(String amount) {
    return '$amount · mensal';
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
  String get fundingWhereItGoes => 'Para onde vai todos os meses';

  @override
  String get fundingYearlySplit => 'Os custos anuais são repartidos pelos meses';

  @override
  String get fundingRatesBy => 'Taxas de câmbio: Exchange Rate API';

  @override
  String get fundingSpent => 'Custos';

  @override
  String get fundingReceivedAll => 'Apoio recebido';

  @override
  String get fundingDetailShort => 'Faltam';

  @override
  String get fundingDetailOver => 'A mais';

  @override
  String get importAdvanced => 'Avançado';

  @override
  String get importCopyPrompt => 'Copiar o prompt para a IA';

  @override
  String get importPromptCopied => 'Copiado. Envie-o a uma IA com a escala e cole depois o JSON que ela responder';

  @override
  String get importPhotoFormatError =>
      'O resultado reconhecido não está no formato certo. Reconheça novamente ou use o JSON avançado.';

  @override
  String get importJsonSyntaxError => 'JSON inválido. Cole a resposta completa da IA.';

  @override
  String get importJsonEdit => 'Editar JSON';

  @override
  String get importJsonArrayRequired => 'Introduza um array JSON';

  @override
  String get importEditDate => 'Editar data';

  @override
  String get importEditDuty => 'Editar função';

  @override
  String get importDutyLabel => 'Função';

  @override
  String get importPeopleLines => 'Nomes';

  @override
  String get importAddEventAction => 'Adicionar ocasião';

  @override
  String get importEditEvent => 'Editar ocasião';

  @override
  String get importConflict => 'A escala mudou. Reveja de novo as diferenças antes de aplicar.';

  @override
  String get importScopeChanged => 'A igreja ou a conta mudou. Importe novamente.';

  @override
  String importRow(int number) {
    return 'Linha $number';
  }

  @override
  String get importDateLabel => 'Data';

  @override
  String get importDateMissing => 'Toque para escolher';

  @override
  String get importFixDuty => 'Corrigir função';

  @override
  String get importPeopleArrayHint => 'people tem de ser um array de nomes';

  @override
  String get importFixEvent => 'Corrigir ocasião';

  @override
  String importChangeDuty(String role, String before, String after) {
    return '$role: $before → $after';
  }

  @override
  String importRemoveEvent(String name) {
    return 'Remover ocasião: $name';
  }

  @override
  String importChangedColor(String before, String after) {
    return '$before → $after';
  }

  @override
  String get importNoChange => 'Sem alterações nas atribuições';

  @override
  String get importNoCandidate => 'Não encontrado';

  @override
  String importCandidates(String names) {
    return 'Sugeridos: $names';
  }

  @override
  String get importNamesNoMatch => 'Nomes sem correspondência';

  @override
  String get importNamesMatched => 'Com correspondência';

  @override
  String get importGuestsHeader => 'Não são colaboradores, só o nome';

  @override
  String importFromPhoto(String name) {
    return 'Na escala: «$name»';
  }

  @override
  String importAddStaffTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Adicionar $count colaboradores',
      one: 'Adicionar 1 colaborador',
    );
    return '$_temp0';
  }

  @override
  String get importRepairSettings => 'Corrigir as definições da igreja (opcional)';

  @override
  String get importNoSettingsChange => 'Isto não altera os colaboradores nem as definições da igreja';

  @override
  String importAddConfiguredDuty(String role, String service) {
    return 'Adicionar “$role” às funções de $service';
  }

  @override
  String importAddCommonEvent(String name, String service) {
    return 'Adicionar “$name” às ocasiões frequentes de $service';
  }

  @override
  String importNotCommonEvent(String name) {
    return 'Não é uma ocasião frequente: $name';
  }

  @override
  String get importChangesHeader => 'Alterações a aplicar';

  @override
  String importSummaryAdd(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count novos',
      one: '1 novo',
    );
    return '$_temp0';
  }

  @override
  String importSummaryChange(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count alterados',
      one: '1 alterado',
    );
    return '$_temp0';
  }

  @override
  String importSummaryReplace(String names) {
    return 'Substitui $names';
  }

  @override
  String get importBlankHeader => 'Funções em branco na escala';

  @override
  String importBlankNone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dias em branco, sem escala',
      one: '1 dia em branco, sem escala',
    );
    return '$_temp0';
  }

  @override
  String importBlankSome(int scheduled, int off) {
    return '$scheduled por definir, $off sem escala';
  }

  @override
  String importBlankAll(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dias por definir',
      one: '1 dia por definir',
    );
    return '$_temp0';
  }

  @override
  String importBlankDays(String role) {
    return '$role: dias em branco';
  }

  @override
  String importBlankHint(String role) {
    return 'Assinale os dias em que é preciso $role';
  }

  @override
  String get importBlankOff => 'Sem escala';

  @override
  String importSummaryDrop(int count) {
    return '$count sem escala';
  }

  @override
  String importOffMovedRow(String day) {
    return 'Culto mudou para $day';
  }

  @override
  String importOffRead(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nomes lidos',
      one: '1 nome lido',
    );
    return '$_temp0';
  }

  @override
  String get importKeepOriginal => 'Manter o atual';

  @override
  String importKeepToggleLabel(String name) {
    return 'Aplicar as alterações a $name';
  }

  @override
  String importRequiredField(String field) {
    return 'Introduza $field';
  }

  @override
  String get importColor => 'Cor';

  @override
  String get importIssueRowObject => 'Cada linha precisa de uma data e de funções';

  @override
  String get importIssueRowFields => 'Uma linha só pode ter data, funções e ocasiões';

  @override
  String get importIssueDate => 'Introduza uma data válida, como 2026-12-06';

  @override
  String get importIssueDuplicateDate => 'Data duplicada. Junte-as numa só linha.';

  @override
  String get importIssueDutiesArray => 'As funções têm de ser uma lista entre [ ]';

  @override
  String importIssueDutyFields(int index) {
    return 'Função $index: só são permitidos o nome da função e as pessoas';
  }

  @override
  String importIssueRole(int index) {
    return 'Função $index: precisa de um nome que nenhuma outra função use';
  }

  @override
  String importIssuePeopleArray(int index) {
    return 'Função $index: os nomes têm de ser uma lista sem nomes vazios; use [] se ninguém estiver de serviço';
  }

  @override
  String importIssueDuplicatePeople(int index) {
    return 'Função $index: há um nome repetido';
  }

  @override
  String get importIssueEventsArray => 'As ocasiões têm de ser uma lista entre [ ]';

  @override
  String importIssueEventObject(int index) {
    return 'Ocasião $index: precisa de um nome e de uma cor';
  }

  @override
  String importIssueEventName(int index) {
    return 'Ocasião $index: precisa de um nome que nenhuma outra ocasião use';
  }

  @override
  String importIssueEventColor(int index) {
    return 'Escolha uma cor para a ocasião $index';
  }

  @override
  String get appRunningVersion => 'Versão atual';

  @override
  String appVersionWithFix(String version, int patch) {
    return '$version · correção $patch';
  }

  @override
  String get appVersionDevelopment => 'Compilação de desenvolvimento (ainda sem versão publicada)';

  @override
  String get updateRequiredTitle => 'Atualize o Martha, sit';

  @override
  String get updateRequiredBody => 'Esta versão é demasiado antiga. Atualize-a para continuar a usar a app.';

  @override
  String updateRequiredOpen(String store) {
    return 'Atualizar na $store';
  }

  @override
  String get updateRequiredWebBody => 'Esta versão é demasiado antiga. Recarregue para continuar a usar a app.';

  @override
  String get updateRequiredWebReload => 'Recarregar';

  @override
  String get appUpdateCheck => 'Procurar atualizações';

  @override
  String get appUpdateChecking => 'A verificar…';

  @override
  String get appUpdateApply => 'Recarregar';

  @override
  String get appUpdateApplying => 'A atualizar…';

  @override
  String get saving => 'A guardar…';

  @override
  String get notSaved => 'Por guardar';

  @override
  String get appUpdateCurrent => 'Tem a versão mais recente';

  @override
  String get appUpdateReady => 'Está disponível uma nova versão';

  @override
  String get appUpdateFinishEditing => 'Tem alterações por guardar. Guarde-as e depois atualize.';

  @override
  String get appUpdateFinishEditingNote => 'Guarde primeiro o que está a editar';

  @override
  String get appUpdateFailed => 'Não foi possível atualizar. Verifique a ligação e tente novamente.';

  @override
  String get appUpdateScopeChanged => 'A conta ou a igreja mudou. Procure atualizações novamente.';

  @override
  String get appUpdateCheckFirst => 'Procure primeiro atualizações';

  @override
  String get rosterShowMore => 'Mostrar mais';

  @override
  String get rosterShowPrevious => 'Escalas anteriores';

  @override
  String get rosterNoEarlier => 'Sem escalas anteriores';

  @override
  String get pickerGuestNames => 'Preenchidos antes';

  @override
  String get serviceSettingsSaved => 'Culto atualizado';

  @override
  String get serviceSyncOriginalEvent => 'Ocasião original';

  @override
  String get serviceSyncOriginalDuty => 'Função original';

  @override
  String serviceFutureSyncTitle(String from, String to) {
    return 'Sincronizar «$from» com «$to»';
  }

  @override
  String serviceFutureSyncSaved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count escalas futuras sincronizadas',
      one: '1 escala futura sincronizada',
    );
    return '$_temp0';
  }

  @override
  String get serviceSyncFutureRosters => 'Sincronizar escalas futuras';

  @override
  String get rosterFutureChangesNone => 'Nenhuma escala futura precisa de alterações';

  @override
  String get rosterFutureChangesFooter => 'Só são alteradas as escalas guardadas a partir de amanhã';

  @override
  String get rosterFutureChangesConflict => 'Já existe um item com o mesmo nome. Altere-o primeiro.';

  @override
  String get rosterApplyFutureChanges => 'Aplicar alterações';

  @override
  String get rosterRemoveFutureGuest => 'Não em datas posteriores';

  @override
  String rosterRemoveFutureGuestTitle(String name) {
    return 'Retirar «$name» das datas posteriores';
  }

  @override
  String rosterFutureGuestRemoved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Retirado de $count datas',
      one: 'Retirado de 1 data',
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
  String get errConflict => 'Outro colaborador acabou de alterar isto. Recarregue e faça novamente a alteração.';

  @override
  String get errOfflineReadOnly => 'Está offline. Ligue-se para guardar as alterações.';

  @override
  String get errTooManyChanges =>
      'Pode alterar no máximo 500 escalas de cada vez. Faça as alterações em lotes mais pequenos.';

  @override
  String get errTooManyLedDuties => 'Atingiu o limite do que pode liderar. Não é possível adicionar outro serviço.';

  @override
  String get errDutyHasLead => 'Este serviço já tem um responsável.';

  @override
  String get undoDone => 'Anulado';

  @override
  String get undoFailed => 'Não foi possível anular. Tente novamente.';

  @override
  String get offlineReadOnlyBanner =>
      'Offline. A mostrar o último conteúdo carregado. Ligue-se para guardar as alterações.';

  @override
  String get calendarCached => 'A mostrar o último conteúdo carregado';

  @override
  String calendarReadAt(String time) {
    return 'Atualizado às $time';
  }

  @override
  String get calDescription => 'Detalhes do evento';

  @override
  String get calDuplicate => 'Duplicar evento';

  @override
  String get calPastEvents => 'Eventos anteriores';

  @override
  String get homeUpcomingEvents => 'Próximos eventos';

  @override
  String get homeServicesViewAll => 'Ver tudo';

  @override
  String get allServicesTitle => 'Todos os cultos';

  @override
  String get linkErrNotToday => 'A fonte ainda não publicou o conteúdo de hoje';

  @override
  String linkSourceToday(String reason) {
    return 'O conteúdo de hoje não foi atualizado: $reason';
  }

  @override
  String get linkSourceRetry => 'Atualizar agora';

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
    return '$name (eu)';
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
  String get timeZone => 'Fuso horário';

  @override
  String timeZoneChangeTitle(String city) {
    return 'Mudar para a hora de $city?';
  }

  @override
  String get timeZoneChangeBody =>
      'As horas dos eventos passam a ser mostradas no novo fuso horário. As datas das escalas não mudam.';

  @override
  String timeZoneChange(String city) {
    return 'Mudar para a hora de $city';
  }

  @override
  String churchLocalTime(String city) {
    return 'Hora local da igreja ($city)';
  }

  @override
  String calendarTimeZoneDiffers(String zone, String city) {
    return 'Este calendário está definido para $zone, e não para o fuso horário da igreja ($city). As horas do calendário seguem o fuso horário da igreja.';
  }

  @override
  String get cityAuckland => 'Auckland';

  @override
  String get citySydney => 'Sydney';

  @override
  String get cityMelbourne => 'Melbourne';

  @override
  String get cityTokyo => 'Tóquio';

  @override
  String get citySeoul => 'Seul';

  @override
  String get cityTaipei => 'Taipé';

  @override
  String get cityHongKong => 'Hong Kong';

  @override
  String get citySingapore => 'Singapura';

  @override
  String get cityKualaLumpur => 'Kuala Lumpur';

  @override
  String get cityLondon => 'Londres';

  @override
  String get cityToronto => 'Toronto';

  @override
  String get cityNewYork => 'Nova Iorque';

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
  String get cityBangkok => 'Banguecoque';

  @override
  String get cityJakarta => 'Jacarta';

  @override
  String get cityBerlin => 'Berlim';

  @override
  String get cityParis => 'Paris';

  @override
  String get cityPhoenix => 'Phoenix';

  @override
  String get cityHonolulu => 'Honolulu';

  @override
  String get cityGuam => 'Guam';

  @override
  String get cityBeijing => 'Pequim';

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
  String get signInMethods => 'Métodos de início de sessão';

  @override
  String get signInMethodPassword => 'E-mail e palavra-passe';

  @override
  String get linkGoogle => 'Associar uma conta Google';

  @override
  String get linkedGoogle => 'Conta Google associada';

  @override
  String get linkApple => 'Associar uma conta Apple';

  @override
  String get linkedApple => 'Conta Apple associada';

  @override
  String get unlink => 'Desassociar';

  @override
  String unlinkTitle(String method) {
    return 'Desassociar $method?';
  }

  @override
  String unlinkBody(String email) {
    return 'Deixa de poder iniciar sessão nesta conta com $email';
  }

  @override
  String get errCredentialInUse =>
      'Essa conta já tem uma conta Martha, sit própria. Para a associar, inicie sessão com ela e elimine primeiro essa conta.';

  @override
  String get onlineRefundHeader => 'Reembolsos do apoio online';

  @override
  String get onlineRefundFooter =>
      'Depois de reembolsar um pagamento no back office da ECPay, introduza o respetivo número de encomenda do comerciante para o retirar dos custos do servidor';

  @override
  String get onlineRefundAdd => 'Retirar um reembolso';

  @override
  String get onlineRefundOrderNo => 'Número de encomenda do comerciante (MerchantTradeNo)';

  @override
  String get onlineRefundApply => 'Retirar';

  @override
  String onlineRefunded(String month, String amount) {
    return 'Retirados $amount de $month';
  }

  @override
  String get onlineRefundNotFound =>
      'Nenhum pagamento de apoio online tem este número de encomenda. Verifique-o no back office da ECPay.';

  @override
  String get photoAiTitle => 'Ler escalas com IA';

  @override
  String get photoAiBody =>
      'A escala e a lista de colaboradores da sua igreja são enviadas para o Gemini da Google para serem lidas. A Google não as usa para treinar IA.';

  @override
  String get photoAiAgree => 'Aceitar e continuar';

  @override
  String onlineRefundAlready(String month) {
    return 'Este já foi retirado de $month';
  }

  @override
  String get identitySmallGroupLead => 'Responsável do pequeno grupo';

  @override
  String identitySmallGroupLeadOf(String group) {
    return 'Responsável do pequeno grupo $group';
  }

  @override
  String canSmallGroupLead(String group) {
    return 'Dirige os eventos de $group, preenche a presença e adiciona ou remove os seus colaboradores';
  }

  @override
  String get smallGroups => 'Pequenos grupos';

  @override
  String get addSmallGroup => 'Adicionar um pequeno grupo';

  @override
  String get smallGroupName => 'Nome do pequeno grupo';

  @override
  String smallGroupOfService(String service) {
    return 'Um pequeno grupo de $service';
  }

  @override
  String get smallGroupMeets => 'Reúne-se';

  @override
  String get meetsNotSet => 'Não definido';

  @override
  String meetsWeekly(String weekday) {
    return '$weekday, todas as semanas';
  }

  @override
  String meetsBiweekly(String weekday) {
    return '$weekday, de duas em duas semanas';
  }

  @override
  String get meetsEveryWeek => 'Todas as semanas';

  @override
  String get meetsEveryOtherWeek => 'De 2 em 2 semanas';

  @override
  String get meetsEveryMonth => 'Todos os meses';

  @override
  String meetsMonthly(String weeks, String weekday) {
    return 'Todos os meses: $weekday, semanas $weeks';
  }

  @override
  String meetsWeekOfMonth(int n, String weekday) {
    return '$weekday, semana $n';
  }

  @override
  String get serviceStartWeek => 'A partir de';

  @override
  String get thisWeek => 'Esta semana';

  @override
  String get nextWeek => 'Próxima semana';

  @override
  String get weekAfterNext => 'Daqui a duas semanas';

  @override
  String get nextMeeting => 'Próxima reunião';

  @override
  String get assignSmallGroupLead => 'Atribuir um responsável';

  @override
  String get smallGroupLeadUnassigned => 'Nenhum';

  @override
  String get deleteSmallGroup => 'Eliminar pequeno grupo';

  @override
  String deleteSmallGroupTitle(String name) {
    return 'Eliminar «$name»?';
  }

  @override
  String smallGroupDeleted(String name) {
    return 'Eliminado «$name»';
  }

  @override
  String get attendance => 'Presenças';

  @override
  String get attendanceSub => 'Quem as preenche recebe um lembrete às 21h00 desse dia';

  @override
  String get attendanceHeader => 'Presenças';

  @override
  String attendanceCount(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString pessoas',
      one: '1 pessoa',
    );
    return '$_temp0';
  }

  @override
  String get attendanceMissing => 'Por preencher';

  @override
  String get attendanceNone => 'Sem reunião';

  @override
  String get attendanceFill => 'Preencher presenças';

  @override
  String get attendanceCountField => 'Quantos vieram';

  @override
  String get attendanceNote => 'Nota';

  @override
  String get attendanceNewcomersField => 'Novos';

  @override
  String get attendanceDecisionsField => 'Decisões';

  @override
  String attendanceNewcomers(int count) {
    return 'Novos $count';
  }

  @override
  String attendanceDecisions(int count) {
    return 'Decisões $count';
  }

  @override
  String get attendanceExtrasOver => 'Não pode ser mais do que os que vieram';

  @override
  String attendanceNoDuty(String duties) {
    return 'Ninguém em $duties nesse dia';
  }

  @override
  String get attendanceNoMeeting => 'Não nos reunimos';

  @override
  String get attendanceNoDays => 'Ainda não há reuniões para preencher';

  @override
  String get attendanceNoMeets => 'Ainda não há horário de reunião definido';

  @override
  String get attendanceOtherDay => 'Preencher outra data';

  @override
  String get attendanceOff => 'Desativado';

  @override
  String get fill => 'Preencher';

  @override
  String get attendanceListedOnDay => 'As reuniões aparecem aqui no próprio dia';

  @override
  String get attendanceSetFillers => 'Definir quem regista';

  @override
  String attendanceOverviewMissing(int count) {
    return '$count por preencher';
  }

  @override
  String get attendanceOverviewDone => 'Tudo preenchido';

  @override
  String get attendanceTodayWaiting => 'As de hoje ainda não estão preenchidas';

  @override
  String get attendanceRemind => 'Lembrar';

  @override
  String get attendanceExport => 'Exportar';

  @override
  String get attendanceCsvFile => 'Presencas.csv';

  @override
  String get attendanceCsvGroup => 'Reunião';

  @override
  String get attendanceCsvCount => 'Presenças';

  @override
  String get attendanceCsvNote => 'Nota';

  @override
  String get rosterTable => 'Tabela';

  @override
  String get planWholeTable => 'Ver a escala completa';

  @override
  String get serveCountsTitle => 'Vezes de serviço';

  @override
  String serveCountsMonths(String from, String to) {
    return '$from–$to';
  }

  @override
  String get serveCountsAll => 'Todos os cultos e eventos';

  @override
  String serveCountsDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days dias',
      one: '1 dia',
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
      other: '$days dias',
      one: '1 dia',
    );
    String _temp1 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days dias',
      one: '1 dia',
    );
    String _temp2 = intl.Intl.selectLogic(
      more,
      {
        'true': '$duties funções, 2 ou mais em $_temp0',
        'other': '$duties funções, 2 em $_temp1',
      },
    );
    return '$_temp2';
  }

  @override
  String serveCountsBoth(String weeks, String twice) {
    return '$weeks · $twice';
  }

  @override
  String get serveCountsNone => 'Ainda ninguém escalado';

  @override
  String get attendanceRemindSent => 'Lembrete enviado';

  @override
  String attendanceRemindNobody(String names) {
    return 'Ninguém pode receber o lembrete de $names';
  }

  @override
  String get attendanceRemindNoOne => 'Ninguém pode receber o lembrete';

  @override
  String attendanceRemindSomeNobody(String names) {
    return 'Lembrete enviado\nNinguém pode receber o lembrete de $names';
  }

  @override
  String attendanceInfoLabel(String name) {
    return 'Definições de relatório de $name';
  }

  @override
  String get attendanceRemindSetup => 'Definições';

  @override
  String get attendanceTogether => 'Reuniu-se junto com';

  @override
  String attendanceWith(String name) {
    return 'Com $name';
  }

  @override
  String attendanceOf(String name) {
    return 'Presenças de $name';
  }

  @override
  String get attendanceFillers => 'Registado por';

  @override
  String get ministryAttendanceFillers => 'Quem regista a presença';

  @override
  String get gatherings => 'Outras reuniões';

  @override
  String get addGathering => 'Adicionar uma reunião';

  @override
  String get gatheringName => 'Nome';

  @override
  String get deleteGathering => 'Eliminar esta reunião';

  @override
  String gatheringDeleted(String name) {
    return 'Eliminado «$name»';
  }

  @override
  String get attendancePrevWeek => 'Semana anterior';

  @override
  String get attendanceNextWeek => 'Semana seguinte';

  @override
  String get errRemindedToday => 'Já foi lembrado hoje';

  @override
  String get errCoverAway => 'Essa pessoa não pode servir nesse dia. Peça a outra.';

  @override
  String get errTogetherFilled => 'Um grupo escolhido já preencheu as presenças desse dia';

  @override
  String get notifAttendance => 'Lembretes de presenças';

  @override
  String get notifAttendanceSub => 'Às 21h00 do dia da reunião e no dia seguinte, se ninguém as tiver preenchido';

  @override
  String get churchEntryCanAsk => 'Peça para se juntar e entra quando um administrador aceitar.';

  @override
  String get askToJoin => 'Pedir para me juntar';

  @override
  String askToJoinTitle(String church) {
    return 'Pedir para me juntar a $church';
  }

  @override
  String get joinNoteLabel => 'Nota para o administrador (opcional)';

  @override
  String get joinNoteHint => 'p. ex. Sou o Ming, da equipa de louvor';

  @override
  String get joinRequestSent => 'Pedido enviado';

  @override
  String get joinRequestPending => 'Pedido enviado. Juntar-se-á quando um administrador o aceitar.';

  @override
  String welcomeAskedToJoin(String church) {
    return 'Pediu para se juntar a $church. A aguardar um administrador.';
  }

  @override
  String get withdrawJoinRequest => 'Cancelar pedido';

  @override
  String get joinRequestWithdrawn => 'Pedido cancelado';

  @override
  String get joinRequestRejected => 'Este pedido não foi aceite. Contacte diretamente a igreja.';

  @override
  String get askAgain => 'Pedir novamente';

  @override
  String get joinVerifyFirst => 'Verifique o e-mail para pedir para se juntar';

  @override
  String joinRequestsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pessoas pediram para se juntar',
      one: '1 pessoa pediu para se juntar',
    );
    return '$_temp0';
  }

  @override
  String joinRequestAskedOn(String date) {
    return 'Pedido em $date';
  }

  @override
  String get allowJoin => 'Aceitar';

  @override
  String get declineJoin => 'Recusar';

  @override
  String allowJoinLabel(String name) {
    return 'Aceitar $name';
  }

  @override
  String declineJoinLabel(String name) {
    return 'Recusar o pedido de $name';
  }

  @override
  String joinAllowedToast(String name) {
    return '$name juntou-se';
  }

  @override
  String joinDeclinedToast(String name) {
    return 'Pedido de $name recusado';
  }

  @override
  String get errRequestsClosed =>
      'Esta igreja não aceita pedidos para se juntar. Peça uma ligação de convite a um administrador.';

  @override
  String get errRequestGone => 'Este pedido foi cancelado ou expirou';

  @override
  String get takesJoinRequests => 'Pedidos para se juntar';

  @override
  String get takesJoinRequestsFooter =>
      'Qualquer pessoa com esta ligação pode pedir e junta-se quando um administrador aceitar';

  @override
  String get joinRequestLink => 'Ligação para pedir para se juntar';

  @override
  String get joinRequestLinkCopied => 'Ligação copiada';

  @override
  String get notifJoinRequest => 'Pedidos para se juntar';

  @override
  String get notifJoinRequestSub => 'Quando alguém pede para se juntar à igreja';

  @override
  String get notifListEmpty => 'Sem notificações nos últimos 30 dias';

  @override
  String get notifRead => 'Lida';

  @override
  String get notifMarkAllRead => 'Marcar todas como lidas';

  @override
  String get notifDeleteAll => 'Eliminar todas';

  @override
  String get notifSettings => 'Definições de notificações';

  @override
  String get notifUnread => 'Não lidas';

  @override
  String get notifUnreadLabel => 'Notificações, algumas por ler';

  @override
  String get notifJustNow => 'Agora mesmo';

  @override
  String notifMinutesAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'há $count minutos',
      one: 'há 1 minuto',
    );
    return '$_temp0';
  }

  @override
  String notifHoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'há $count horas',
      one: 'há 1 hora',
    );
    return '$_temp0';
  }

  @override
  String get planWeeksAction => 'Editar';

  @override
  String get planWeeksTitle => 'Organizar a escala';

  @override
  String get planShowPreviousMonth => 'Mostrar o mês anterior';

  @override
  String planWeeksTitleOne(String duty) {
    return 'Organizar $duty';
  }

  @override
  String planNotifyAsk(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Avisar $count pessoas?',
      one: 'Avisar 1 pessoa?',
    );
    return '$_temp0';
  }

  @override
  String planNotifyOff(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pessoas não têm as notificações ativadas',
      one: '1 pessoa não tem as notificações ativadas',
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
      other: 'Avisar $count pessoas',
      one: 'Avisar 1 pessoa',
    );
    return '$_temp0';
  }

  @override
  String planUndoTip(String shortcut) {
    return 'Anular ($shortcut)';
  }

  @override
  String planNotified(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pessoas avisadas',
      one: '1 pessoa avisada',
    );
    return '$_temp0';
  }

  @override
  String planNotifiedLater(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pessoas serão avisadas às 7h00',
      one: '1 pessoa será avisada às 7h00',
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
      other: 'Serve mais $count vezes este mês',
      one: 'Serve mais 1 vez este mês',
    );
    return '$_temp0';
  }

  @override
  String pickerWeeksRunning(int count) {
    return 'Serviu em cada uma das últimas $count semanas';
  }

  @override
  String pickerNotFilled(String names) {
    return '$names ainda não indicaram os dias em que não podem servir';
  }

  @override
  String planEmptyCells(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count vazias',
      one: '1 vazia',
    );
    return '$_temp0';
  }

  @override
  String pickerSameDay(String what) {
    return 'No mesmo dia: $what';
  }

  @override
  String planDutiesThatDay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count funções neste dia',
      one: '1 função neste dia',
    );
    return '$_temp0';
  }

  @override
  String pickerSameService(String duties) {
    return 'Também aqui: $duties';
  }

  @override
  String gettingStartedAs(String identity) {
    return 'Primeiros passos · $identity';
  }

  @override
  String get gettingStartedArrange => 'Organizar a escala';

  @override
  String get gettingStartedArrangeBody => 'Organize várias semanas e avise a equipa uma só vez';

  @override
  String get gettingStartedArrangeByName => 'Escreva os nomes, mesmo antes de a equipa se juntar';

  @override
  String gettingStartedAddStaff(String group) {
    return 'Adicionar colaboradores a $group';
  }

  @override
  String gettingStartedPlan(String service) {
    return 'Organizar a escala de $service';
  }

  @override
  String gettingStartedMeets(String group) {
    return 'Definir quando se reúne $group';
  }

  @override
  String get gettingStartedAddStaffAny => 'Adicionar colaboradores a um culto';

  @override
  String get gettingStartedSmallGroups => 'Criar pequenos grupos';

  @override
  String get gettingStartedSmallGroupsBody =>
      'Opcional · os responsáveis adicionam os seus membros e registam as presenças';

  @override
  String get gettingStartedLogoBody => 'Opcional · aparece na página de convite e no início';

  @override
  String get gettingStartedInviteWaiting => 'Convite enviado, a aguardar que a equipa se junte';

  @override
  String get gettingStartedDone => 'Concluído';

  @override
  String gettingStartedNext(String step) {
    return 'Seguinte: $step';
  }

  @override
  String get gettingStartedHide => 'Não mostrar novamente';

  @override
  String get guides => 'Guias';

  @override
  String get howToUse => 'Como se usa';

  @override
  String get discardChangesTitle => 'Descartar as alterações?';

  @override
  String get discardChanges => 'Descartar alterações';

  @override
  String get keepEditing => 'Continuar a editar';

  @override
  String get ministryEvents => 'Eventos';

  @override
  String get addAnotherLead => 'Adicionar outro responsável';

  @override
  String get unavailableTitle => 'Dias em que não posso servir';

  @override
  String get phoneCalendar => 'Adicionar o meu serviço ao calendário';

  @override
  String get phoneCalendarIphone => 'Adicionar ao Calendário do iPhone';

  @override
  String get phoneCalendarMac => 'Adicionar ao Calendário do Mac';

  @override
  String get phoneCalendarGoogle => 'Usar o Google Calendar';

  @override
  String get phoneCalendarFooter => 'As alterações à escala também aparecem aqui, mas não de imediato';

  @override
  String get phoneCalendarReset => 'Repor ligação';

  @override
  String get phoneCalendarResetFooter => 'Quem tiver a ligação pode ver quando serve: não a partilhe';

  @override
  String get phoneCalendarResetTitle => 'Repor a ligação?';

  @override
  String get phoneCalendarResetMessage =>
      'A ligação antiga deixa de funcionar e terá de adicionar o calendário de novo';

  @override
  String get phoneCalendarResetAction => 'Repor';

  @override
  String get phoneCalendarResetDone => 'Ligação reposta';

  @override
  String get linkCopied => 'Ligação copiada';

  @override
  String get phoneCalendarStepSend => 'Envie a ligação para o computador';

  @override
  String get phoneCalendarStepOpen => 'Abra o Google Calendar no computador';

  @override
  String get phoneCalendarStepAdd => 'À esquerda, junto a «Outros calendários», clique em + e escolha «Do URL»';

  @override
  String get phoneCalendarStepPaste => 'Cole a ligação e clique em «Adicionar calendário»';

  @override
  String get phoneCalendarGoogleFooter =>
      'Não é possível adicionar na app Google Calendar, só num computador. Depois também o verá no telemóvel. As alterações à escala também aparecem, mas não de imediato.';

  @override
  String get memberUnavailable => 'Dias em que não pode servir';

  @override
  String get unavailableHint => 'Toque num dia para o marcar ou arraste por vários. Só quem organiza a escala os vê.';

  @override
  String get unavailableMarked => 'Dias em que não posso';

  @override
  String get unavailableNote => 'Motivo';

  @override
  String get unavailableNoteHint => 'Opcional, p. ex. em viagem';

  @override
  String get unavailableNoteFooter => 'O motivo é opcional; quem organiza a escala vê-o ao escolher as pessoas';

  @override
  String get unavailableAddNote => 'Adicionar um motivo';

  @override
  String get unavailableAddNoteAndCan => 'Adicionar motivo ou funções possíveis';

  @override
  String get unavailableCanDay => 'Ainda disponível neste dia para';

  @override
  String get unavailableCanDays => 'Ainda disponível nestes dias para';

  @override
  String unavailableCanDo(String duties) {
    return 'Ainda disponível para: $duties';
  }

  @override
  String unavailableNoteCanDo(String note, String duties) {
    return '$note · Ainda disponível para: $duties';
  }

  @override
  String get pickerCanDo => 'Disponível para esta função';

  @override
  String pickerCanDoBecause(String note) {
    return '$note · Disponível para esta função';
  }

  @override
  String unavailableOverviewCan(String duties) {
    return 'ainda disponível para $duties';
  }

  @override
  String unavailableOverviewCanOn(String day, String duties) {
    return '$day: ainda disponível para $duties';
  }

  @override
  String unavailableOverviewCanWrap(String text) {
    return ' ($text)';
  }

  @override
  String get unavailableServing => 'Já está escalado nestes dias';

  @override
  String get unavailableServingFooter => 'Quem organiza vai ver que não pode';

  @override
  String unavailableServedTitle(String day, String duties) {
    return 'Está escalado em $day\n$duties';
  }

  @override
  String get unavailableServedMessage => 'Se não puder, procure primeiro quem o substitua ou uma troca.';

  @override
  String unavailableDayServing(String day, String duties) {
    return '$day, está escalado: $duties';
  }

  @override
  String get pickerUnavailable => 'Não pode servir neste dia';

  @override
  String pickerUnavailableBecause(String note) {
    return 'Não pode servir neste dia: $note';
  }

  @override
  String swapAway(String name, String day) {
    return '$name não pode servir em $day';
  }

  @override
  String swapAwayBecause(String name, String day, String note) {
    return '$name não pode servir em $day: $note';
  }

  @override
  String swapNotDone(String why) {
    return '$why, não é possível trocar';
  }

  @override
  String dutyUpdatedUnavailable(String duty, String names) {
    return '$duty atualizada · $names não pode servir neste dia';
  }

  @override
  String get planAskUnavailable => 'Perguntar pelos dias em que não podem servir';

  @override
  String rosterImageTitle(String service, String month) {
    return '$service · $month';
  }

  @override
  String rosterImageChanges(String date, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count alterações',
      one: '1 alteração',
    );
    return '$_temp0 desde a partilha de $date';
  }

  @override
  String rosterImageUpdated(String date) {
    return 'Atualizado desde a partilha de $date';
  }

  @override
  String rosterImageMarkChanges(String date) {
    return 'Marcar as alterações desde $date';
  }

  @override
  String get share => 'Partilhar';

  @override
  String get planAskWhich => 'Perguntar por que meses?';

  @override
  String get planAskPick => 'Toque no primeiro e no último mês';

  @override
  String get planMonthArranged => 'Escalado';

  @override
  String get planAskStart => 'Início';

  @override
  String get planAskEnd => 'Fim';

  @override
  String planAskNotifyMonths(String months) {
    return 'Perguntar por $months';
  }

  @override
  String planAskConfirm(int count, String months) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Perguntar a $count colaboradores pelos dias em que não podem servir em $months?',
      one: 'Perguntar a 1 colaborador pelos dias em que não pode servir em $months?',
    );
    return '$_temp0';
  }

  @override
  String planAskMonths(String from, String to) {
    return '$from–$to';
  }

  @override
  String get planAskSend => 'Perguntar';

  @override
  String get homeUnavailableAsked => 'Marque os dias em que não pode servir';

  @override
  String unavailableSendMonth(String month) {
    return 'Enviar $month';
  }

  @override
  String unavailableMonthAllFree(String month) {
    return 'Posso servir todo $month';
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
      other: 'Faltam enviar $count meses',
      one: 'Falta enviar 1 mês',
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
      other: 'Preencha estes $count meses',
      one: 'Preencha este mês',
    );
    return '$_temp0';
  }

  @override
  String get unavailableSendNote => 'Preencha o que souber. Pode alterar depois de enviar.';

  @override
  String planAskRound(String months, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$months · faltam responder $count',
      one: '$months · falta responder 1',
    );
    return '$_temp0';
  }

  @override
  String planAskRoundDone(String months) {
    return '$months · Todos responderam';
  }

  @override
  String planAskRoundTitle(String months) {
    return 'Dias em que não podem servir, $months';
  }

  @override
  String planAskWaiting(int count) {
    return 'Por responder · $count';
  }

  @override
  String planAskFilledHeader(int count) {
    return 'Responderam · $count';
  }

  @override
  String planAskDaysOff(String days) {
    return 'Não pode servir $days';
  }

  @override
  String get unavailableOverviewTitle => 'Dias em que as pessoas não podem servir';

  @override
  String unavailableOverviewOff(int count) {
    return 'Não podem em alguns dias · $count';
  }

  @override
  String unavailableOverviewNoAccount(int count) {
    return 'Sem conta · $count';
  }

  @override
  String get unavailableChanged => 'Alguém acabou de os alterar. A mostrar os mais recentes.';

  @override
  String get unavailableHintFor => 'Toque num dia para o marcar ou arraste por vários.';

  @override
  String unavailableOverviewFree(int count) {
    return 'Livres todos os dias · $count';
  }

  @override
  String planAskDaysOffBecause(String days, String note) {
    return 'Não pode servir $days: $note';
  }

  @override
  String planAskPartly(String month) {
    return 'Enviado até $month';
  }

  @override
  String planAskPartlyDaysOff(String month, String days) {
    return 'Enviado até $month · Não pode servir $days';
  }

  @override
  String planAskDayWeekday(String date, String weekday) {
    return '$weekday, $date';
  }

  @override
  String get planAskAllFree => 'Livre todos os dias';

  @override
  String planAskRemind(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Lembrar estas $count',
      one: 'Lembrar 1 pessoa',
    );
    return '$_temp0';
  }

  @override
  String get notifSwap => 'Substituições e trocas';

  @override
  String get notifSwapSub => 'Substituições, trocas e dias em que não pode servir';

  @override
  String get notifEvent => 'Eventos';

  @override
  String get notifEventSub => 'Quando um evento é adicionado ou cancelado';

  @override
  String get notifNightHold => 'As notificações depois das 22h00 são enviadas às 7h00 do dia seguinte';

  @override
  String get swapMenu => 'Procurar substituto ou troca';

  @override
  String get myDutyHere => 'Está escalado';

  @override
  String get swapAskCover => 'Não posso';

  @override
  String get swapAskCoverSub =>
      'Vai para os colaboradores da lista que estão livres nesse dia; o primeiro que disser «Eu fico com isso» fica com a função';

  @override
  String get swapAskSwap => 'Trocar com outra semana';

  @override
  String get swapAskSwapSub => 'Escolha um dia e a pessoa escalada nele; a troca faz-se quando ela aceitar';

  @override
  String get swapAskAnyone => 'Perguntar a quem estiver livre';

  @override
  String get swapAskOne => 'Perguntar a uma pessoa';

  @override
  String get swapAskOneSub => 'Escolha uma pessoa a quem perguntar; fica com a função quando disser «Eu fico com isso»';

  @override
  String swapSoon(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Faltam só $days dias; avise também diretamente o responsável',
      one: 'Falta só 1 dia; avise também diretamente o responsável',
    );
    return '$_temp0';
  }

  @override
  String get swapSoonToday => 'Serve hoje; avise também diretamente o responsável';

  @override
  String swapPickCoverListed(String duty) {
    return 'Equipa de $duty';
  }

  @override
  String get swapNoOne => 'Não há mais ninguém a quem perguntar';

  @override
  String swapAskedOne(String name) {
    return 'Perguntou a $name; fica com a função quando disser «Eu fico com isso»';
  }

  @override
  String swapPendingOne(String name) {
    return 'Pediu a $name que o substitua; sem resposta';
  }

  @override
  String swapAskedCover(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Perguntou a $count colaboradores; será avisado quando alguém ficar com a função',
      one: 'Perguntou a 1 colaborador; será avisado quando alguém ficar com a função',
    );
    return '$_temp0';
  }

  @override
  String swapAskedSwap(String name) {
    return 'Perguntou a $name; a troca faz-se quando aceitar';
  }

  @override
  String swapPickTitle(String duty) {
    return 'Trocar $duty com quem?';
  }

  @override
  String get swapNoDays => 'Ninguém pode trocar consigo mais tarde';

  @override
  String get swapPendingCover => 'Pediu um substituto; ninguém ficou ainda com a função';

  @override
  String swapPendingSwap(String name) {
    return 'Pediu a $name uma troca; sem resposta';
  }

  @override
  String get swapWithdraw => 'Retirar';

  @override
  String get swapWithdrawn => 'Retirado';

  @override
  String get swapRequestTitle => 'Substituição ou troca';

  @override
  String get swapWaitingForYou => 'À espera de resposta';

  @override
  String swapCoverAsks(String name) {
    return '$name pede que o substitua';
  }

  @override
  String get homeOpenCovers => 'Ainda sem substituto';

  @override
  String homeCoverLooking(String name) {
    return '$name procura um substituto';
  }

  @override
  String swapSwapAsks(String name) {
    return '$name pede uma troca';
  }

  @override
  String get swapYouGet => 'Fica com';

  @override
  String swapTheyGet(String name) {
    return '$name fica com';
  }

  @override
  String get swapTake => 'Eu fico com isso';

  @override
  String get swapAccept => 'Aceitar';

  @override
  String get swapDecline => 'Não posso';

  @override
  String get swapTook => 'Fica com a função';

  @override
  String get swapTraded => 'Trocado';

  @override
  String get swapDeclined => 'Respondeu que não pode';

  @override
  String swapStatusTaken(String name) {
    return '$name ficou com a função';
  }

  @override
  String get swapStatusMine => 'Ficou com a função';

  @override
  String swapStatusWithdrawn(String name) {
    return '$name retirou este pedido';
  }

  @override
  String get swapStatusVoided => 'Este pedido já não é válido: a escala mudou ou o dia já passou';

  @override
  String get swapStatusDeclined => 'Disse que não pode';

  @override
  String get errSwapClosed => 'Este pedido está fechado';

  @override
  String get swapOutCover => 'Substituição pedida';

  @override
  String get swapOutTold => 'Não pode';

  @override
  String get swapToldCover => 'Avisou os responsáveis e a equipa de que não pode';

  @override
  String get swapOutSwap => 'Troca pedida';

  @override
  String get family => 'Família';

  @override
  String familyCount(int count) {
    return '$count';
  }

  @override
  String get familyAdd => 'Adicionar familiar';

  @override
  String familyMe(String name) {
    return '$name (eu)';
  }

  @override
  String get familyWaiting => 'A aguardar que aceite';

  @override
  String get familyFooter =>
      'As escalas da sua família aparecem no início. Quando familiares sem conta são escalados, também recebe a notificação.';

  @override
  String familyMoveOutLabel(String name) {
    return 'Remover $name da família';
  }

  @override
  String get familyWithdraw => 'Retirar';

  @override
  String familyWithdrawLabel(String name) {
    return 'Retirar o convite a $name';
  }

  @override
  String familyMovedOut(String name) {
    return '$name removido da família';
  }

  @override
  String familyMoveOutAsk(String name) {
    return 'Remover $name da família?';
  }

  @override
  String familyTakeOutLabel(String name, String family) {
    return 'Remover $name da família de $family';
  }

  @override
  String familyTakeOutAsk(String name, String family) {
    return 'Remover $name da família de $family?';
  }

  @override
  String familyAsksYou(String name) {
    return '$name quer adicioná-lo como familiar';
  }

  @override
  String get familyDecline => 'Recusar';

  @override
  String familyDeclineLabel(String name) {
    return 'Recusar o convite de família de $name';
  }

  @override
  String familyAcceptLabel(String name) {
    return 'Aceitar o convite de família de $name';
  }

  @override
  String get myFamilyServicesTitle => 'Próximos serviços seus e da família';

  @override
  String serviceDutyCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count funções',
      one: '1 função',
    );
    return '$_temp0';
  }

  @override
  String serviceItemCount(int count) {
    return '$count';
  }

  @override
  String get servicePartNone => 'Nenhuma';

  @override
  String get noService => 'Sem culto';

  @override
  String get noServiceDay => 'Não há culto neste dia';

  @override
  String noServiceAsk(String day) {
    return 'Não há culto em $day?';
  }

  @override
  String noServiceTold(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'As $count pessoas escaladas serão avisadas',
      one: 'A pessoa escalada será avisada',
    );
    return '$_temp0';
  }

  @override
  String noServiceDone(String day) {
    return 'Não há culto em $day';
  }

  @override
  String get restoreService => 'Restaurar culto';

  @override
  String get noServiceReason => 'Motivo';

  @override
  String get noServiceReasonTitle => 'Porque não há culto';

  @override
  String get noServiceReasonHint => 'Pausa de férias, culto conjunto…';

  @override
  String noServiceBecause(String reason) {
    return 'Sem culto · $reason';
  }

  @override
  String get moveDay => 'Mudar para outro dia';

  @override
  String moveDayAsk(String day) {
    return 'Mudar para $day?';
  }

  @override
  String moveTo(String day) {
    return 'Mudar para $day';
  }

  @override
  String movedTo(String day) {
    return 'Mudado para $day';
  }

  @override
  String movedFrom(String day) {
    return 'Mudado de $day';
  }

  @override
  String get moveBack => 'Voltar ao dia original';

  @override
  String movedBack(String day) {
    return 'Voltou para $day';
  }

  @override
  String get dutyOrderChanged => 'Ordem deste dia alterada';

  @override
  String get dutyOrderReset => 'Ordem deste dia restaurada';

  @override
  String get dutyOrderResetAction => 'Restaurar a ordem do culto';

  @override
  String moveDayTaken(String day) {
    return 'Já há um culto em $day';
  }

  @override
  String moveDayPaused(String day) {
    return 'As presenças estão em pausa em $day';
  }

  @override
  String get moveWhich => 'Qual reunião?';

  @override
  String movedDays(String from, String to) {
    return '$from → $to';
  }

  @override
  String get holdToReorder => 'Mantenha premido e arraste para reordenar';

  @override
  String dutyLeadName(String service, String duty) {
    return '$service $duty';
  }

  @override
  String canDutyLead(String service, String duty) {
    return 'Organiza $duty em $service e altera quem está na respetiva lista';
  }

  @override
  String dutyLeadsCan(int count, String leads, String service, String duty) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$leads podem, cada um, organizar $duty em $service e alterar quem está na respetiva lista',
      one: '$leads pode organizar $duty em $service e alterar quem está na respetiva lista',
    );
    return '$_temp0';
  }

  @override
  String dutyOnceLeads(String service, String duty) {
    return 'Depois de atribuídos, os responsáveis poderão organizar $duty em $service e alterar quem está na respetiva lista';
  }

  @override
  String dutyLeadsLine(String leads) {
    return 'Liderado por $leads';
  }

  @override
  String ministryLeadsCanEvents(int count, String leads) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$leads podem, cada um, adicionar e alterar estes eventos e organizar as respetivas escalas',
      one: '$leads pode adicionar e alterar estes eventos e organizar as respetivas escalas',
    );
    return '$_temp0';
  }

  @override
  String get ministryOnceLeadsEvents =>
      'Depois de atribuídos, os responsáveis poderão adicionar e alterar estes eventos e organizar as respetivas escalas';

  @override
  String get addAnotherSmallGroupLead => 'Adicionar outro responsável';

  @override
  String get offering => 'Ofertas';

  @override
  String get offeringSub => 'Registra o total da oferta de cada reunião, não por pessoa';

  @override
  String get offeringSettings => 'Configurações de ofertas';

  @override
  String get offeringTypes => 'Tipos de oferta';

  @override
  String get offeringAddType => 'Adicionar tipo';

  @override
  String get offeringTypeName => 'Nome do tipo';

  @override
  String get offeringCurrency => 'Moeda';

  @override
  String get offeringWho => 'Quem pode ver';

  @override
  String get offeringWhoSub =>
      'Administradores e pastores veem os valores; secretaria e finanças são definidas à parte';

  @override
  String get offeringOfficeSees => 'A secretaria também vê os valores';

  @override
  String get offeringFinance => 'Finanças';

  @override
  String get offeringNobody => 'Ninguém';

  @override
  String get offeringFilled => 'Registrada';

  @override
  String get offeringUnfilled => 'Não registrada';

  @override
  String get offeringNone => 'Sem oferta';

  @override
  String get offeringThisNone => 'Sem oferta desta vez';

  @override
  String get offeringConfirmedBy => 'Confirmado por';

  @override
  String get offeringTotal => 'Total';

  @override
  String get offeringNoTypes => 'Configure primeiro os tipos de oferta';

  @override
  String offeringCurrencyName(String code) {
    String _temp0 = intl.Intl.selectLogic(
      code,
      {
        'TWD': 'Novo dólar taiwanês',
        'CNY': 'Yuan chinês',
        'USD': 'Dólar americano',
        'JPY': 'Iene japonês',
        'KRW': 'Won sul-coreano',
        'EUR': 'Euro (€)',
        'BRL': 'Real brasileiro',
        'HKD': 'Dólar de Hong Kong',
        'MYR': 'Ringgit malaio',
        'other': '$code',
      },
    );
    return '$_temp0';
  }

  @override
  String get notifOffering => 'Lembretes de oferta';

  @override
  String get notifOfferingSub => 'Às 21h00 do dia da reunião e no dia seguinte, se ninguém a tiver registrado';

  @override
  String get offeringStats => 'Estatísticas';

  @override
  String get offeringRow => 'Ofertas';

  @override
  String offeringOf(String name) {
    return 'Ofertas de $name';
  }

  @override
  String get statsAverage => 'Média por reunião';

  @override
  String get statsNoData => 'Sem dados';

  @override
  String offeringRemindLate(String names, int days) {
    return 'Sem lembrete para $names: quem regista só pode preencher os últimos $days dias';
  }

  @override
  String get offeringFill => 'Preencher oferta';

  @override
  String get offeringExport => 'Exportar';

  @override
  String offeringStatsWeeks(int count) {
    return 'Últimas $count semanas';
  }

  @override
  String get offeringCsvFile => 'Ofertas.csv';

  @override
  String get offeringCsvDate => 'Data';

  @override
  String get offeringCsvGroup => 'Reunião';

  @override
  String get offeringCsvType => 'Tipo';

  @override
  String get offeringCsvAmount => 'Valor';

  @override
  String get offeringCsvBy => 'Registrada por';

  @override
  String get offeringStatsMonths => 'Por mês';

  @override
  String get offeringStatsYears => 'Por ano';

  @override
  String get offeringDeletedService => 'Reunião eliminada';

  @override
  String offeringTypesFull(int count) {
    return 'Até $count tipos de oferta';
  }

  @override
  String get calNationalHolidays => 'Feriados';

  @override
  String get calNationalHoliday => 'Feriado';

  @override
  String get calFeasts => 'Festas de Israel';

  @override
  String get holidayObserved => 'Compensação';

  @override
  String feastSunsets(String from, String to) {
    return '$from ao pôr do sol – $to ao pôr do sol';
  }

  @override
  String get feastPassover => 'Páscoa';

  @override
  String get feastUnleavenedBread => 'Pães Ázimos';

  @override
  String get feastFirstFruits => 'Primícias';

  @override
  String get feastPentecost => 'Pentecostes';

  @override
  String get feastTrumpets => 'Trombetas';

  @override
  String get feastAtonement => 'Dia da Expiação';

  @override
  String get feastTabernacles => 'Tabernáculos';

  @override
  String get countryOrRegion => 'País ou região';

  @override
  String get countryTW => 'Taiwan';

  @override
  String get countryHK => 'Hong Kong';

  @override
  String get countryMO => 'Macau';

  @override
  String get countryCN => 'China continental';

  @override
  String get countrySG => 'Singapura';

  @override
  String get countryMY => 'Malásia';

  @override
  String get countryUS => 'Estados Unidos';

  @override
  String get countryCA => 'Canadá';

  @override
  String get countryJP => 'Japão';

  @override
  String get countryKR => 'Coreia do Sul';

  @override
  String get countryDE => 'Alemanha';

  @override
  String get countryGB => 'Reino Unido';

  @override
  String get countryAU => 'Austrália';

  @override
  String get countryOther => 'Outro';

  @override
  String get holidaySources =>
      'Feriados: administração de pessoal de Taiwan (CC BY 4.0), holidays (MIT). Festas de Israel: Hebcal (CC BY 4.0).';

  @override
  String dutyRemoveTitle(String name) {
    return 'Eliminar “$name”';
  }

  @override
  String get dutyRemoveAhead => 'Remover também das escalas futuras';

  @override
  String get dutyRemoveAheadFooter => 'Hoje e antes fica igual. Quem estava escalado é notificado';

  @override
  String dutyRemoveKeptFooter(String name) {
    return 'As escalas já feitas mantêm “$name”';
  }

  @override
  String dutyRemoveFromCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dias a partir de amanhã',
      one: '1 dia a partir de amanhã',
    );
    return '$_temp0';
  }

  @override
  String dutyRemovedFromDays(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name eliminado e removido de $count dias',
      one: '$name eliminado e removido de 1 dia',
    );
    return '$_temp0';
  }

  @override
  String get dutyRemoveUndoChanged => 'A escala mudou entretanto, por isso nada foi anulado';

  @override
  String get planRemoveDuty => 'Remover uma função';

  @override
  String get planRemoveDutyGone => 'Não estão nas definições, ainda nas escalas';

  @override
  String planRemoveDutySet(String service) {
    return 'Funções de $service';
  }

  @override
  String planRemoveDutyDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dias',
      one: '1 dia',
    );
    return '$_temp0';
  }

  @override
  String planRemoveDutyTitle(String name) {
    return 'Remover “$name”';
  }

  @override
  String get selectAll => 'Selecionar tudo';

  @override
  String get selectNone => 'Desmarcar tudo';

  @override
  String get planRemoveDutyHeader => 'Escalas a partir de amanhã';

  @override
  String get planRemoveDutyFooter => 'As de hoje e anteriores não mudam';

  @override
  String planRemoveDutyFrom(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Remover de $count dias',
      one: 'Remover de 1 dia',
    );
    return '$_temp0';
  }

  @override
  String planRemovedFromDays(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name removido de $count dias',
      one: '$name removido de 1 dia',
    );
    return '$_temp0';
  }

  @override
  String get planRemoveDutyNone => 'Ainda não há escalas a partir de amanhã';

  @override
  String importDutyRenamed(int count, String from, String to) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '“$from” mudado para “$to” em $count dias',
      one: '“$from” mudado para “$to” em 1 dia',
    );
    return '$_temp0';
  }

  @override
  String sharedImages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count imagens',
      one: '1 imagem',
    );
    return '$_temp0';
  }

  @override
  String sharedImagesExtra(int max) {
    return 'No máximo $max de cada vez. As restantes não foram enviadas.';
  }

  @override
  String sharedImagesUnreadable(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count imagens não abrem e não foram enviadas',
      one: '1 imagem não abre e não foi enviada',
    );
    return '$_temp0';
  }

  @override
  String get sharedFileExtra => 'Só é possível importar um ficheiro de cada vez. Os restantes não foram enviados.';

  @override
  String get sharedImportFor => 'De que culto é a escala?';

  @override
  String get sharedImportRead => 'Ler';

  @override
  String get sharedImportSignIn => 'Inicie sessão para importar as suas imagens';

  @override
  String get sharedImportSignInFile => 'Inicie sessão para importar o seu ficheiro';

  @override
  String get sharedImportCannot =>
      'Só quem organiza o serviço pode importar uma escala. Fale com o administrador da sua igreja.';

  @override
  String get sharedImportNoChurch =>
      'Para importar uma escala, primeiro junte-se a uma igreja. Depois partilhe novamente as imagens.';

  @override
  String get sharedImportNoChurchFile =>
      'Para importar uma escala, primeiro junte-se a uma igreja. Depois partilhe novamente o ficheiro.';

  @override
  String get sharedImportJoin => 'Juntar-se a uma igreja';

  @override
  String get importDutiesNoMatch => 'Funções sem correspondência';

  @override
  String importWhichDuty(String name) {
    return 'Qual função é “$name”?';
  }

  @override
  String get importOtherDuties => 'Outras funções';

  @override
  String importOnlyTheseDays(String name) {
    return 'Adicionar “$name” só nestes dias';
  }

  @override
  String get importOnlyTheseNote => 'Só nestes dias';

  @override
  String importDutyAdded(String role, String service) {
    return '“$role” adicionada às funções de $service';
  }

  @override
  String get importReplaces => 'Substitui quem estava escalado';

  @override
  String importMatchedCount(int count) {
    return '$count';
  }

  @override
  String get importAddedStaff => 'Novo colaborador';

  @override
  String get importOnceDetail => 'Só o nome, sem adicionar colaborador';

  @override
  String importConfirmFirst(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count itens por confirmar',
      one: '1 item por confirmar',
    );
    return '$_temp0';
  }

  @override
  String get importPhoto => 'Foto';

  @override
  String get originalFile => 'Original';

  @override
  String get originalFileNoApp => 'Nenhuma app encontrada para abrir este ficheiro';

  @override
  String get importUnfinished => 'A importação não terminou';

  @override
  String get importContinue => 'Continuar';

  @override
  String get importContinueLast => 'Continuar a última importação';

  @override
  String importDateRange(String first, String last) {
    return '$first – $last';
  }

  @override
  String importApplyDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Importar $days dias',
      one: 'Importar 1 dia',
    );
    return '$_temp0';
  }

  @override
  String importSkipDuty(String name) {
    return 'Não importar “$name”';
  }

  @override
  String importDutySkipped(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '“$name” não será importado em $count dias',
      one: '“$name” não será importado em 1 dia',
    );
    return '$_temp0';
  }

  @override
  String get importDutiesSkipped => 'Funções não importadas';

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
    return 'Escolher $name';
  }

  @override
  String importPickFor(String from, String to) {
    return 'Escolher $to para «$from»';
  }

  @override
  String importNameChanged(String from, String to) {
    return '“$from” mudado para “$to”';
  }

  @override
  String get rosterCopyText => 'Copiar como texto';

  @override
  String copyTextTitle(String name) {
    return 'Escala de $name';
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
  String get copyTextDone => 'Escala copiada';

  @override
  String get copyTextNoneThisMonth => 'Não há escala este mês';

  @override
  String get copyTextNone => 'Não há escalas próximas';

  @override
  String get copyTextNothingPicked => 'Ainda não escolheu datas';

  @override
  String get shareRosterTitle => 'Partilhar escala';

  @override
  String get shareRosterImage => 'Imagem';

  @override
  String get shareRosterText => 'Texto';

  @override
  String get shareRosterTable => 'Tabela';

  @override
  String get shareRosterRange => 'Período';

  @override
  String shareRosterUntil(String month) {
    return 'Até $month';
  }

  @override
  String get shareRosterPasteHint => 'Pode colar no Excel ou no Google Sheets';

  @override
  String get shareRosterSaveCsv => 'Guardar como CSV';

  @override
  String get rosterTableDate => 'Data';

  @override
  String get rosterTableWeekday => 'Dia';

  @override
  String get rosterTableTopic => 'Tema e ocasiões especiais';

  @override
  String shareRosterFileRange(String from, String to) {
    return '$from a $to';
  }

  @override
  String shareRosterNext(String date) {
    return 'Próximo · $date';
  }

  @override
  String get shareRosterNext7Days => 'Próximos 7 dias';

  @override
  String shareRosterMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count meses',
      one: '1 mês',
    );
    return '$_temp0';
  }

  @override
  String shareRosterPrevMonths(int count) {
    return '$count meses anteriores';
  }

  @override
  String shareRosterNextMonths(int count) {
    return '$count meses seguintes';
  }

  @override
  String get shareRosterNone => 'Não há escala neste período';

  @override
  String get shareRosterTooMany => 'Demasiadas datas. Escolha um período mais curto.';

  @override
  String shareRosterShareCount(int count) {
    return 'Partilhar $count imagens';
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
  String get shareRosterFullScreen => 'Ver em ecrã completo';

  @override
  String get heardFromQuestion => 'Como você conheceu Martha, sit?';

  @override
  String get heardFromFriend => 'Um amigo ou outra igreja';

  @override
  String get heardFromChatGroup => 'Grupo do LINE ou WhatsApp';

  @override
  String get heardFromSearch => 'Pesquisa no Google';

  @override
  String heardFromStoreSearch(String store) {
    String _temp0 = intl.Intl.selectLogic(
      store,
      {
        'appStore': 'Pesquisa na App Store',
        'googlePlay': 'Pesquisa no Google Play',
        'other': 'Pesquisa na App Store ou no Google Play',
      },
    );
    return '$_temp0';
  }

  @override
  String get heardFromOther => 'Outro';

  @override
  String get heardFromSkip => 'Pular';

  @override
  String get adminHeardFrom => 'Como nos conheceu';

  @override
  String homeWidgetInDays(String days) {
    return 'Daqui a $days dias';
  }

  @override
  String homeWidgetMoreDuties(String names, String count, String others) {
    String _temp0 = intl.Intl.selectLogic(
      count,
      {
        'other': '',
      },
    );
    return '$names e mais $others$_temp0';
  }

  @override
  String homeWidgetOtherDuties(String count) {
    return 'e mais $count';
  }

  @override
  String get homeWidgetSignedOut => 'Inicie sessão para ver quando está de serviço';

  @override
  String get homeWidgetNoChurch => 'Abra a app para se juntar a uma igreja';

  @override
  String get homeWidgetStale => 'Abra a app para atualizar as escalas';
}
