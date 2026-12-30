// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class L10nKo extends L10n {
  L10nKo([String locale = 'ko']) : super(locale);

  @override
  String get appName => '마르다의 쉼표';

  @override
  String get tabHome => '홈';

  @override
  String get tabRosters => '봉사표';

  @override
  String get tabCalendar => '캘린더';

  @override
  String get tabSettings => '설정';

  @override
  String get undo => '실행 취소';

  @override
  String get cancel => '취소';

  @override
  String get save => '저장';

  @override
  String get done => '완료';

  @override
  String get refresh => '새로고침';

  @override
  String get retry => '다시 시도';

  @override
  String get search => '검색';

  @override
  String get clear => '지우기';

  @override
  String get selected => '선택됨';

  @override
  String get close => '닫기';

  @override
  String get add => '추가';

  @override
  String get delete => '삭제';

  @override
  String get edit => '편집';

  @override
  String get deleted => '삭제했어요';

  @override
  String deletedName(String name) {
    return '‘$name’을(를) 삭제했어요';
  }

  @override
  String get loadFailed => '불러오지 못했어요. 네트워크를 확인하고 다시 시도해 주세요.';

  @override
  String get saveFailed => '저장하지 못했어요. 네트워크를 확인하고 다시 시도해 주세요.';

  @override
  String get noPermission => '이 작업을 할 권한이 없어요';

  @override
  String get comingSoon => '아직 준비 중이에요';

  @override
  String get signInWithGoogle => 'Google로 로그인';

  @override
  String get signInWithApple => 'Apple로 로그인';

  @override
  String get signInWithEmail => '이메일로 로그인';

  @override
  String get copyPageUrl => '링크 복사';

  @override
  String get pageUrlCopied => '링크를 복사했어요. Safari나 Chrome에 붙여넣어 열어 주세요.';

  @override
  String get openInSafariTitle => '웹 버전은 Safari에서 열어 주세요';

  @override
  String get openInChromeTitle => '웹 버전은 Chrome에서 열어 주세요';

  @override
  String get openOutsideMenu => '오른쪽 위 ‘⋯’를 탭하세요';

  @override
  String get openOutsideChoose => '‘외부 브라우저에서 열기’를 선택하세요';

  @override
  String get openOutsideNotFound => '찾을 수 없다면';

  @override
  String get openInChrome => 'Chrome에서 열기';

  @override
  String get signInWithEmailHere => '여기서 이메일로 로그인';

  @override
  String get getAppOnPhone => '휴대폰에서는 앱을 사용해 주세요';

  @override
  String get orSignInOnWeb => '또는 웹에서 로그인';

  @override
  String get loginTagline =>
      '마르다야 마르다야\n네가 많은 일로 염려하고 근심하나\n몇 가지만 하든지\n혹은 한 가지만이라도 족하니라\n마리아는 이 좋은 편을 택하였으니\n빼앗기지 아니하리라';

  @override
  String get loginTaglineSource => '누가복음 10:41–42 (개역개정)';

  @override
  String loginInvitedTo(String church) {
    return '$church에 초대받았어요';
  }

  @override
  String getAppInvited(String church) {
    return '$church에 초대합니다';
  }

  @override
  String getAppFrom(String store) {
    return '$store에서 다운로드';
  }

  @override
  String get getAppThenInvite => '설치한 뒤 초대 링크를 다시 눌러 주세요';

  @override
  String get getAppThenChurch => '설치한 뒤 교회 주소를 다시 눌러 주세요';

  @override
  String get useWebVersion => '웹 버전 사용';

  @override
  String get email => '이메일';

  @override
  String get password => '비밀번호';

  @override
  String get yourName => '이름';

  @override
  String get yourFullName => '성명';

  @override
  String get yourNameFooter => '봉사표에 표시돼요. 성과 이름을 모두 쓰는 걸 권해요';

  @override
  String get signIn => '로그인';

  @override
  String get register => '회원가입';

  @override
  String get createAccount => '새 계정 만들기';

  @override
  String get haveAccount => '이미 계정이 있나요? 로그인';

  @override
  String get forgotPassword => '비밀번호 찾기';

  @override
  String resetSent(String email) {
    return '$email 주소로 비밀번호 재설정 메일을 보냈어요';
  }

  @override
  String get errInvalidCredential => '이메일 또는 비밀번호가 맞지 않아요';

  @override
  String get errEmailInUse => '이미 가입된 이메일이에요. 바로 로그인하거나 Google로 로그인해 주세요.';

  @override
  String get errWeakPassword => '비밀번호는 6자 이상이어야 해요';

  @override
  String get errInvalidEmail => '이메일 형식이 올바르지 않아요';

  @override
  String get errNeedsLink => '이미 계정이 있는 이메일이에요. 원래 쓰던 방법으로 로그인하면 계정이 자동으로 연결돼요.';

  @override
  String get errTooMany => '시도 횟수가 너무 많아요. 잠시 후 다시 시도해 주세요.';

  @override
  String get errLastAdmin => '교회에는 관리자가 한 명 이상 있어야 해요';

  @override
  String get errNetwork => '인터넷에 연결할 수 없어요. 확인 후 다시 시도해 주세요.';

  @override
  String get errUnknown => '문제가 생겼어요. 다시 시도해 주세요.';

  @override
  String get nameRequired => '이름을 입력해 주세요';

  @override
  String get emailRequired => '이메일을 입력해 주세요';

  @override
  String get verifyEmailTitle => '메일의 인증 링크를 눌러 주세요';

  @override
  String verifyEmailBody(String email) {
    return '$email 주소로 인증 메일을 보냈어요. 메일의 링크를 누르면 이 화면이 자동으로 넘어가요.';
  }

  @override
  String get verifyEmailNoMail => '메일이 안 왔나요? 스팸함을 확인하거나 다시 보내 주세요.';

  @override
  String get verifyResend => '인증 메일 재전송';

  @override
  String get verifyResent => '다시 보냈어요';

  @override
  String get welcomeTitle => '교회에 가입하기';

  @override
  String get welcomeBody => '교회 관리자에게 초대 링크를 요청해 주세요';

  @override
  String signedInWith(String method) {
    return '$method(으)로 로그인됨';
  }

  @override
  String get switchAccount => '다른 계정으로 로그인';

  @override
  String get createChurch => '새 교회 만들기';

  @override
  String get signOut => '로그아웃';

  @override
  String get churchName => '교회 이름';

  @override
  String get createChurchVerifyFirst => '이메일을 인증해야 교회를 만들 수 있어요';

  @override
  String get create => '만들기';

  @override
  String get errDuplicateName => '같은 이름의 사람이 이미 있어요';

  @override
  String joinTitle(String church) {
    return '$church에 가입';
  }

  @override
  String get join => '가입';

  @override
  String get pasteInviteLink => '초대 링크 붙여넣기';

  @override
  String get inviteLinkLabel => '초대 링크';

  @override
  String get pasteContinue => '계속';

  @override
  String get inviteLinkInName => '초대 링크예요. 이 교회에 가입할까요?';

  @override
  String get inviteLinkNo => '지우기';

  @override
  String get notInviteLink => '초대 링크가 아니에요';

  @override
  String get errNameIsUrl => '교회 이름에 웹 주소는 쓸 수 없어요';

  @override
  String joined(String church) {
    return '$church에 가입했어요';
  }

  @override
  String alreadyMember(String church) {
    return '이미 $church의 멤버예요';
  }

  @override
  String get errInviteInvalid => '초대를 찾을 수 없어요. 관리자에게 새 초대를 요청해 주세요.';

  @override
  String get errInviteExpired => '만료된 초대예요. 관리자에게 새 초대를 요청해 주세요.';

  @override
  String get errChurchClosed => '사용이 중지된 교회예요';

  @override
  String churchSuspendedTitle(String church) {
    return '$church 사용 중지됨';
  }

  @override
  String get churchSuspendedBody => '궁금한 점은 교회 관리자에게 문의해 주세요';

  @override
  String churchDeletedTitle(String church) {
    return '$church 삭제됨';
  }

  @override
  String churchDeletedBody(String date) {
    return '관리자가 $date 전까지 복원할 수 있어요';
  }

  @override
  String get churchDeletedExpired => '30일이 지나서 더 이상 복원할 수 없어요';

  @override
  String get closedJoinOther => '다른 교회에 참여하려면 관리자가 보낸 초대 링크를 여세요';

  @override
  String get churchUnavailable => '이 교회를 열 수 없어요';

  @override
  String get churchOfflineTitle => '오프라인';

  @override
  String get churchOfflineBody => '인터넷에 연결되면 이 교회가 열려요';

  @override
  String get restoreChurch => '교회 복원';

  @override
  String get churchRestored => '교회를 복원했어요';

  @override
  String get switchChurch => '교회 전환';

  @override
  String get myServicesTitle => '다가오는 내 봉사';

  @override
  String get noUpcomingServices => '예정된 봉사가 없어요';

  @override
  String get viewRosters => '봉사표 보기';

  @override
  String get gettingStarted => '시작하기';

  @override
  String get inviteMembers => '멤버 초대';

  @override
  String get gettingStartedInviteBody => '초대 링크를 만들어 멤버에게 보내 주세요';

  @override
  String get gettingStartedServices => '예배 설정';

  @override
  String get gettingStartedServicesBody => '요일과 배정할 담당 정하기';

  @override
  String get nobodyYet => '미정';

  @override
  String get noServicesConfigured => '아직 설정된 예배가 없어요';

  @override
  String get setUpServices => '예배 설정';

  @override
  String get noRostersAhead => '예정된 예배가 없어요';

  @override
  String get rostersNobodyArranged => '아직 아무도 배정되지 않았어요';

  @override
  String get rostersStartArranging => '배정 시작하기';

  @override
  String get rostersImportPhoto => '봉사표 가져오기';

  @override
  String get today => '오늘';

  @override
  String get tomorrow => '내일';

  @override
  String get offlineShowingCached => '오프라인이에요. 마지막으로 불러온 내용을 보여 드려요.';

  @override
  String dutyCount(int count) {
    return '담당 $count개';
  }

  @override
  String get addDuty => '담당 추가';

  @override
  String get addDutyFirst => '추가하기';

  @override
  String get dutyName => '담당 이름';

  @override
  String get removeDuty => '이날은 이 담당 없음';

  @override
  String dutyRemoved(String duty) {
    return '$duty 담당을 뺐어요';
  }

  @override
  String get swipeToDelete => '왼쪽으로 밀어서 삭제';

  @override
  String get holdToMoveSwipeToDelete => '길게 눌러 순서 변경, 왼쪽으로 밀어서 삭제';

  @override
  String get rosterNote => '메모';

  @override
  String get addRosterNote => '메모 추가';

  @override
  String get rosterHasNote => '메모 있음';

  @override
  String get noteAddFile => '파일 추가';

  @override
  String get noteFilesFooter => '파일은 최대 5개, 각 20MB 이하\n섬긴 날로부터 30일 후 자동 삭제돼요';

  @override
  String noteFileTooBig(String name) {
    return '‘$name’이(가) 20MB를 넘어요';
  }

  @override
  String noteFileFailed(String name) {
    return '‘$name’을(를) 올리지 못했어요';
  }

  @override
  String noteRemoveFile(String name) {
    return '‘$name’ 삭제';
  }

  @override
  String get noteTooManyFiles => '파일은 최대 5개예요';

  @override
  String dutyUpdated(String duty) {
    return '$duty 담당을 수정했어요';
  }

  @override
  String get pickerServes => '추천';

  @override
  String get pickerOthers => '다른 멤버';

  @override
  String pickerOthersCount(int count) {
    return '다른 멤버($count)';
  }

  @override
  String get pickerEveryone => '모든 멤버';

  @override
  String get pickerSwapDay => '다른 주와 바꾸기';

  @override
  String get pickerOne => '한 명';

  @override
  String get pickerSeveral => '여러 명';

  @override
  String get holdReplacePerson => '교체';

  @override
  String pickerOffList(String duty) {
    return '$duty 목록에서 빼기';
  }

  @override
  String get pickerLeaveEmpty => '비워 두기';

  @override
  String pickerAddStaff(String name) {
    return '‘$name’ 님을 멤버로 추가';
  }

  @override
  String get pickerAddStaffDetail => '가입하면 배정한 봉사를 이어받아요';

  @override
  String pickerOnce(String name) {
    return '‘$name’ 님을 이번만 넣기';
  }

  @override
  String get pickerSearchHint => '모든 멤버 검색';

  @override
  String get pickerSearchHintGroups => '멤버나 소그룹 검색';

  @override
  String get pickerSearchAddHint => '멤버 검색 또는 추가';

  @override
  String get pickerSearchAddHintGroups => '멤버나 소그룹 검색 또는 추가';

  @override
  String pickerTakeOff(String name, String duty) {
    return '$name 님을 $duty 목록에서 빼기';
  }

  @override
  String dutyListRemoved(String duty, String names) {
    return '$duty 목록에서 $names 님을 뺐어요';
  }

  @override
  String get orderSaved => '순서를 변경했어요';

  @override
  String get swap => '교환';

  @override
  String swapWith(String duty) {
    return '$duty 담당을 누구와 바꿀까요?';
  }

  @override
  String get swapWhich => '누구를 바꿀까요?';

  @override
  String get swapNone => '다른 날짜에 바꿀 수 있는 사람이 없어요';

  @override
  String swapped(String a, String b) {
    return '$a, $b 자리를 바꿨어요';
  }

  @override
  String moved(String name, String day) {
    return '$name 님을 $day 봉사로 옮겼어요';
  }

  @override
  String get emptySlot => '미정';

  @override
  String removeFromDuty(String duty) {
    return '$duty 담당에서 빼기';
  }

  @override
  String get events => '특별 순서';

  @override
  String get eventsUpdated => '특별 순서를 업데이트했어요';

  @override
  String get customEvent => '직접 입력';

  @override
  String get addEvent => '특별 순서 추가';

  @override
  String get eventName => '특별 순서 이름';

  @override
  String get eventColor => '색상';

  @override
  String get colorName0 => '빨강';

  @override
  String get colorName1 => '주황';

  @override
  String get colorName2 => '노랑';

  @override
  String get colorName3 => '초록';

  @override
  String get colorName4 => '파랑';

  @override
  String get colorName5 => '보라';

  @override
  String get colorName6 => '청록';

  @override
  String get colorName7 => '분홍';

  @override
  String get colorName8 => '연두';

  @override
  String get colorName9 => '갈색';

  @override
  String get colorNameGrey => '회색';

  @override
  String get eventTheme => '주제';

  @override
  String themeOf(String date) {
    return '$date 주제';
  }

  @override
  String get themeHint => '설교 제목, 본문 말씀…';

  @override
  String get deleteTheme => '주제 삭제';

  @override
  String get themeUpdated => '주제를 업데이트했어요';

  @override
  String get themeDeleted => '주제를 삭제했어요';

  @override
  String get name => '이름';

  @override
  String get nameSaved => '이름을 변경했어요';

  @override
  String get language => '언어';

  @override
  String get languageSystem => '시스템 언어 사용';

  @override
  String get churchInfo => '교회 정보';

  @override
  String get manageChurch => '교회 관리';

  @override
  String get lineCommunity => 'LINE 오픈채팅';

  @override
  String get whatsAppGroup => 'WhatsApp 그룹';

  @override
  String get followUs => '팔로우하기';

  @override
  String get members => '멤버';

  @override
  String get invites => '초대';

  @override
  String get notifications => '알림';

  @override
  String get whatsNewTab => '새로운 기능';

  @override
  String get account => '계정';

  @override
  String get about => '마르다의 쉼표 정보';

  @override
  String get deleteAccount => '계정 삭제';

  @override
  String get privacyPolicy => '개인정보 처리방침';

  @override
  String get cookieSettings => '쿠키 설정';

  @override
  String get shareUsage => '사용 현황 공유';

  @override
  String get shareUsageTitle => '사용 현황을 공유할까요?';

  @override
  String get shareUsageBody => '동의하면 Google Analytics로 앱 사용 현황을 측정해요. 언제든지 ‘마르다의 쉼표 정보’에서 바꿀 수 있어요.';

  @override
  String get shareUsageDecline => '동의 안 함';

  @override
  String get shareUsageAgree => '동의';

  @override
  String get termsOfService => '서비스 이용약관';

  @override
  String get developer => '개발자';

  @override
  String get components => '컴포넌트';

  @override
  String get testCrash => '크래시 테스트';

  @override
  String get operatorConsole => '플랫폼 관리';

  @override
  String get leaveChurch => '교회 나가기';

  @override
  String leaveChurchTitle(String church) {
    return '$church에서 나갈까요?';
  }

  @override
  String get leaveChurchBody => '다시 돌아오려면 새 초대가 필요해요';

  @override
  String get leaveChurchCalendar => '교회 Google 캘린더는 내가 연결했어요. 나가면 연결이 해제돼요.';

  @override
  String get leave => '교회 나가기';

  @override
  String leftChurch(String church) {
    return '$church에서 나갔어요';
  }

  @override
  String get adminCannotLeave => '나가려면 먼저 관리자를 다른 멤버에게 넘겨 주세요';

  @override
  String get churchLogo => '교회 로고';

  @override
  String get uploadLogo => '로고 업로드';

  @override
  String get changeLogo => '로고 변경';

  @override
  String get logoUploaded => '로고를 변경했어요';

  @override
  String get logoTooLarge => '이미지가 너무 커요. 1MB 이하의 이미지를 선택해 주세요.';

  @override
  String get logoNotImage => '이미지를 선택해 주세요';

  @override
  String memberCount(int count) {
    return '멤버 $count명';
  }

  @override
  String get membersOnlyYou => '아직 다른 멤버가 없어요';

  @override
  String get deleteChurch => '교회 삭제';

  @override
  String deleteChurchTitle(String church) {
    return '$church을(를) 삭제할까요?';
  }

  @override
  String get deleteChurchBody => '모든 멤버가 이 교회를 볼 수 없게 돼요. 30일 안에 복원할 수 있고, 그 후에는 데이터가 영구 삭제돼요.';

  @override
  String get roleAdmin => '관리자';

  @override
  String get role => '역할';

  @override
  String get identityOffice => '행정';

  @override
  String get identityPastor => '목회자';

  @override
  String identityLeadOf(String group) {
    return '$group 리더';
  }

  @override
  String get identityLead => '리더';

  @override
  String get identityServiceLead => '예배 리더';

  @override
  String get canAdmin => '모든 것을 관리할 수 있어요';

  @override
  String get canOffice => '모든 봉사표, 일정, 멤버를 편집할 수 있지만 역할과 설정은 바꿀 수 없어요';

  @override
  String canServiceLead(String service) {
    return '$service의 봉사표를 편집하고 멤버를 추가하거나 뺄 수 있어요';
  }

  @override
  String get canPastor => '담당하는 예배의 봉사표를 편집하고 멤버를 추가하거나 뺄 수 있으며, 그 인원 기록을 볼 수 있어요';

  @override
  String canMinistryLead(String ministry) {
    return '$ministry의 활동을 관리하고 그 봉사를 배정';
  }

  @override
  String get addIdentity => '역할 추가';

  @override
  String pastorRemoved(String name, String service) {
    return '$name 님을 $service 리더에서 뺐어요';
  }

  @override
  String pastorAddedBack(String name, String service) {
    return '$name 님을 $service 리더로 다시 추가함';
  }

  @override
  String get notifRosterOversightLed => '담당하는 예배의 봉사표 변경';

  @override
  String identityRemoved(String identity) {
    return '‘$identity’ 뺐어요';
  }

  @override
  String identityAdded(String identity) {
    return '‘$identity’ 추가함';
  }

  @override
  String get wholeChurch => '교회 전체';

  @override
  String get groupsTitle => '예배와 사역팀';

  @override
  String get groupsSub => '담당, 리더, 멤버';

  @override
  String get ministries => '사역팀';

  @override
  String get addMinistry => '사역팀 추가';

  @override
  String get ministriesFooter => '정해진 시간 없이 캘린더에 활동을 잡는 팀. 예: 미디어, 장식.';

  @override
  String get ministriesFooterReorder => '정해진 시간 없이 캘린더에 활동을 잡는 팀. 예: 미디어, 장식. 길게 눌러 순서 변경.';

  @override
  String get ministryName => '사역팀 이름';

  @override
  String get dutyOthers => '그 밖의 사람';

  @override
  String get dutyTakesMany => '여러 명이 봉사';

  @override
  String get deleteMinistry => '사역팀 삭제';

  @override
  String ministryDeleted(String name) {
    return '‘$name’ 삭제함';
  }

  @override
  String get leads => '리더';

  @override
  String get noLeads => '아직 리더가 없어요';

  @override
  String get assignLead => '리더 지정';

  @override
  String get groupStaff => '멤버';

  @override
  String groupStaffTitle(String group) {
    return '$group 멤버';
  }

  @override
  String groupStaffCount(int count) {
    return '$count명';
  }

  @override
  String get noGroupStaff => '아직 멤버가 없어요';

  @override
  String removeFromGroup(String group) {
    return '$group에서 빼기';
  }

  @override
  String addedToGroup(String name, String group) {
    return '$name을(를) $group 멤버로 추가했어요';
  }

  @override
  String removedFromGroup(String name, String group) {
    return '$name을(를) $group에서 뺐어요';
  }

  @override
  String get myGroups => '내가 맡은 것';

  @override
  String get eventGroup => '소속';

  @override
  String eventOfGroup(String group) {
    return '$group 행사';
  }

  @override
  String get calFilter => '보기 및 필터';

  @override
  String get calFilterMine => '나와 관련된 행사';

  @override
  String get calFilterAll => '전체';

  @override
  String calFilterSummary(String name, int count, int others) {
    String _temp0 = intl.Intl.pluralLogic(
      others,
      locale: localeName,
      other: '',
    );
    return '$name 등 $count개$_temp0';
  }

  @override
  String calFilterColorChanged(String name, String color) {
    return '$name 색상을 $color(으)로 바꿨어요';
  }

  @override
  String calFilterSmallGroups(int count) {
    return '소그룹 $count개';
  }

  @override
  String get removeShort => '빼기';

  @override
  String removeIdentityLabel(String identity) {
    return '‘$identity’ 빼기';
  }

  @override
  String get moveOutShort => '빼기';

  @override
  String removeFromGroupLabel(String name, String group) {
    return '$name을(를) $group에서 빼기';
  }

  @override
  String get addGroupStaff => '멤버 추가';

  @override
  String get zones => '소속 예배와 담당';

  @override
  String get removeMember => '멤버 내보내기';

  @override
  String removeMemberTitle(String name) {
    return '$name 님을 내보낼까요?';
  }

  @override
  String removeConnectorBody(String name) {
    return 'Google 캘린더는 $name 님이 연결했어요. 내보내면 연결이 해제돼요. 계속 동기화하려면 먼저 직접 연결해 주세요.';
  }

  @override
  String get removeAndDisconnect => '내보내고 연결 해제';

  @override
  String memberRemoved(String name) {
    return '$name 님을 내보냈어요';
  }

  @override
  String get memberSaved => '저장했어요';

  @override
  String get searchMembers => '멤버 검색';

  @override
  String get noMembersFound => '멤버를 찾을 수 없어요';

  @override
  String get you => '나';

  @override
  String get inviteCreate => '초대 링크 만들기';

  @override
  String get inviteLinks => '초대 링크';

  @override
  String get inviteChurchOnly => '교회만 가입';

  @override
  String get inviteCopy => '링크 복사';

  @override
  String get inviteCopied => '초대 링크를 복사했어요';

  @override
  String get copyByHand => '자동으로 복사하지 못했어요. 아래 텍스트를 선택해 직접 복사해 주세요.';

  @override
  String get inviteShare => '공유';

  @override
  String get inviteRevoke => '사용 중지';

  @override
  String get inviteRevoked => '사용 중지했어요. 이 링크로는 더 이상 가입할 수 없어요';

  @override
  String inviteExpiresOn(String date) {
    return '$date 만료';
  }

  @override
  String get inviteNone => '아직 초대 링크가 없어요';

  @override
  String inviteMessage(String church, String link) {
    return '$church에 초대합니다\n$link';
  }

  @override
  String get servicesTitle => '예배';

  @override
  String get serviceAdd => '예배 추가';

  @override
  String get deleteService => '예배 삭제';

  @override
  String deleteServiceTitle(String name) {
    return '‘$name’을(를) 삭제할까요?';
  }

  @override
  String deleteServiceArranged(int count) {
    return '이미 짠 $count일의 봉사표도 함께 삭제돼요';
  }

  @override
  String get serviceName => '예배 이름';

  @override
  String get weekday => '요일';

  @override
  String dutyPeopleCount(int count) {
    return '$count명';
  }

  @override
  String get templateDuties => '담당';

  @override
  String get commonEvents => '자주 쓰는 특별 순서';

  @override
  String get rename => '이름 변경';

  @override
  String get remove => '빼기';

  @override
  String get saved => '저장했어요';

  @override
  String get weekday1 => '월';

  @override
  String get weekday2 => '화';

  @override
  String get weekday3 => '수';

  @override
  String get weekday4 => '목';

  @override
  String get weekday5 => '금';

  @override
  String get weekday6 => '토';

  @override
  String get weekday7 => '일';

  @override
  String weekdayRange(String from, String to) {
    return '$from~$to';
  }

  @override
  String get deleteAccountTitle => '계정을 삭제할까요?';

  @override
  String get deleteAccountBody => '모든 교회에서 나가고, 계정과 개인정보가 영구 삭제돼요. 봉사표에 있는 이름은 남아요.';

  @override
  String deleteAccountCalendar(String church) {
    return '$church의 Google 캘린더는 내가 연결했어요. 계정을 삭제하면 연결이 해제돼요.';
  }

  @override
  String deleteAccountLastAdmin(String churches) {
    return '$churches의 유일한 관리자예요. 먼저 다른 멤버를 관리자로 지정해 주세요.';
  }

  @override
  String deleteAccountChurchesToo(String churches, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$churches에는 다른 멤버가 없어서 계정과 함께 삭제돼요.',
    );
    return '$_temp0';
  }

  @override
  String get goToMembers => '멤버로 이동';

  @override
  String get accountDeleted => '계정을 삭제했어요';

  @override
  String get adminSearchHint => '교회 이름 또는 ID';

  @override
  String get adminNoChurches => '교회를 찾을 수 없어요';

  @override
  String adminChurchCount(int count) {
    return '총 $count곳';
  }

  @override
  String get adminShowMore => '더 보기';

  @override
  String get adminStats => '통계';

  @override
  String get adminChurches => '교회';

  @override
  String get adminRename => '이름 변경';

  @override
  String get adminMakeAdmin => '관리자로 지정';

  @override
  String get adminRevokeAdmin => '관리자 해제';

  @override
  String adminRevokedAdmin(String name) {
    return '$name 님을 관리자에서 해제했어요';
  }

  @override
  String adminMadeAdmin(String name) {
    return '$name 님을 관리자로 지정했어요';
  }

  @override
  String get adminSuspend => '교회 사용 중지';

  @override
  String get adminReopen => '교회 사용 재개';

  @override
  String adminSuspendTitle(String church) {
    return '$church 사용을 중지할까요?';
  }

  @override
  String get adminSuspendBody => '모든 멤버에게 바로 사용 중지 화면이 표시돼요';

  @override
  String get statusActive => '사용 중';

  @override
  String get statusSuspended => '중지됨';

  @override
  String get statusDeleted => '삭제됨';

  @override
  String get statsUsers => '사용자';

  @override
  String get statsChurches => '교회';

  @override
  String get statsMembers => '멤버';

  @override
  String get statsActiveUsers => '7일 내 연 사람';

  @override
  String get statsChurchesEditing => '7일 내 봉사표를 바꾼 교회';

  @override
  String get statsNone => '아직 통계가 없어요';

  @override
  String get statsMoreInConsole => '사용 현황과 오류 정보는 Firebase 콘솔에서 볼 수 있어요';

  @override
  String get notifReminder => '봉사 알림';

  @override
  String get notifReminderWeeklySub => '매주 월요일, 이번 주 봉사 목록';

  @override
  String notifReminderDayBeforeSub(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '봉사 $days일 전에 알려 드려요',
      one: '봉사 전날 알려 드려요',
    );
    return '$_temp0';
  }

  @override
  String notifReminderBothSub(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '매주 월요일과 봉사 $days일 전',
      one: '매주 월요일과 봉사 전날',
    );
    return '$_temp0';
  }

  @override
  String get notifReminderWeekly => '매주 월요일';

  @override
  String get notifReminderDaysLead => '봉사';

  @override
  String notifReminderDaysTrail(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '일 전',
    );
    return '$_temp0';
  }

  @override
  String notifReminderTimeFooter(int first, int last) {
    return '둘 다 고를 수 있어요. $first~$last일';
  }

  @override
  String get notifReminderHour => '알림 시간';

  @override
  String hourMorning(int hour) {
    return '오전 $hour시';
  }

  @override
  String get hourMidnight => '자정 12시';

  @override
  String hourDawn(int hour) {
    return '새벽 $hour시';
  }

  @override
  String get hourNoon => '낮 12시';

  @override
  String hourAfternoon(int hour) {
    return '오후 $hour시';
  }

  @override
  String hourEvening(int hour) {
    return '저녁 $hour시';
  }

  @override
  String get notifRosterChange => '봉사표 변경';

  @override
  String get notifRosterOversight => '모든 예배의 봉사표 변경';

  @override
  String get notifRosterChangeSub => '내가 봉사에 배정되거나 빠졌을 때';

  @override
  String get notifMemberJoined => '새 멤버가 들어왔어요';

  @override
  String get notifMemberJoinedSub => '누군가 초대로 교회에 들어왔을 때';

  @override
  String get notifMemberLeft => '멤버 나감';

  @override
  String get notifMemberLeftSub => '누군가 교회에서 나갔을 때';

  @override
  String get notifThisChurch => '이 교회의 알림';

  @override
  String get notifPermissionOff => '알림이 꺼져 있어요. 시스템 설정에서 켜 주세요.';

  @override
  String get notifEnable => '알림 켜기';

  @override
  String get notifAskTitle => '봉사에 배정되면 알려 드려요';

  @override
  String get notifAskBody => '봉사표가 바뀌어도 알려 드리고, 매주 월요일 저녁에 이번 주 봉사를 알려 드려요';

  @override
  String get notifNextTitle => '봉사 전마다 알려 드려요';

  @override
  String notifNextBody(String date) {
    return '봉사표가 바뀌어도 알려 드려요. 다음 봉사는 $date이에요';
  }

  @override
  String get notifNextBodyToday => '봉사표가 바뀌어도 알려 드려요. 다음 봉사는 오늘이에요';

  @override
  String get notifSeenByArrangers => '봉사를 배정하는 사람은 내가 알림을 켰는지 볼 수 있어요';

  @override
  String notifRosterSeenByArrangers(String kind) {
    return '봉사를 배정하는 사람은 내가 ‘$kind’ 알림을 켰는지 볼 수 있어요';
  }

  @override
  String get notifAskLater => '나중에';

  @override
  String get notifCardHide => '다시 보지 않기';

  @override
  String get notifOpenSettings => '기기 설정에서 알림 켜기';

  @override
  String get notifNotAllowed => '알림이 아직 꺼져 있어요. 권한을 물으면 ‘허용’을 눌러 주세요.';

  @override
  String get notifRegisterFailed => '알림 설정을 아직 마치지 못했어요. 다음에 앱을 열 때 다시 시도할게요.';

  @override
  String get notifTroubleTitle => '알림이 아직 켜지지 않았어요';

  @override
  String get notifTroubleRetry => '다시 시도';

  @override
  String get notifTroubleOther => '이 휴대폰에서는 지금 알림을 켤 수 없어요. 앱을 업데이트한 뒤 다시 시도해 주세요.';

  @override
  String get pushView => '보기';

  @override
  String nameTaken(String name) {
    return '‘$name’이라는 사람이 이미 있어요';
  }

  @override
  String get staffDuties => '담당';

  @override
  String get joinService => '예배에 추가';

  @override
  String leaveService(String service) {
    return '$service에서 빼기';
  }

  @override
  String get noneChosen => '없음';

  @override
  String zoneSwitch(String service) {
    return '$service 멤버';
  }

  @override
  String zoneLeft(String service) {
    return '더 이상 $service 소속이 아니에요';
  }

  @override
  String renameNoAccount(String name) {
    return '‘$name’ 님은 계정 없는 멤버예요';
  }

  @override
  String get eventRosterGone => '이 행사의 봉사표를 찾을 수 없어요';

  @override
  String get eventRoster => '봉사표';

  @override
  String eventRosterPeople(int count) {
    return '$count명';
  }

  @override
  String get arrangeEventRoster => '봉사 배정';

  @override
  String get eventNameFirst => '먼저 이름을 입력하세요';

  @override
  String get eventRosterEmpty => '아직 담당이 없어요';

  @override
  String get addEventStaff => '멤버 추가';

  @override
  String get copyDuties => '다른 행사에서 가져오기';

  @override
  String get copyDutiesHeader => '어느 행사의 담당을 가져올까요?';

  @override
  String get copyDutiesNone => '아직 다른 행사의 봉사표가 없어요';

  @override
  String dutiesCopied(int count) {
    return '담당 $count개를 추가했어요';
  }

  @override
  String get noZoneYet => '아직 소속 예배가 없어요. 관리자에게 설정을 요청해 주세요.';

  @override
  String welcomeWaitTitle(String church) {
    return '$church에 오신 걸 환영해요';
  }

  @override
  String get welcomeWaitBody => '관리자가 예배에 추가하면 봉사표를 볼 수 있어요.';

  @override
  String get waitsForZone => '소속 예배 미설정';

  @override
  String waitingForZone(int count) {
    return '멤버 $count명의 소속 예배가 아직 없어요';
  }

  @override
  String get inviteZones => '가입 후 멤버가 될 예배';

  @override
  String get inviteZonesFooter => '선택하지 않으면 예배에 추가하기 전까지 봉사표를 볼 수 없어요.';

  @override
  String get photoImport => '봉사표 가져오기';

  @override
  String get photoImportAction => '봉사표 가져오기';

  @override
  String get photoIntro => '사진, PDF, Word, Excel을 AI가 읽어 들여요';

  @override
  String photoRemaining(int count) {
    return '이번 달 $count회 남음 · 매달 1일에 초기화';
  }

  @override
  String get photoTake => '사진 찍기';

  @override
  String get photoPick => '사진 선택';

  @override
  String get photoPickFile => '파일 선택';

  @override
  String get filePdfTooLarge => 'PDF가 20 MB를 넘어요. 스크린샷을 사용해 주세요.';

  @override
  String get fileOfficeTooLarge => 'Word, Excel 파일이 10 MB를 넘어요. PDF로 저장해 주세요.';

  @override
  String get fileTooMuch => '파일 내용이 너무 많아요. 봉사표만 남기고 다시 시도해 주세요.';

  @override
  String get fileTooManyPages => '파일이 10쪽을 넘어요. 봉사표가 있는 쪽만 남겨 주세요.';

  @override
  String get fileLocked => '파일에 암호가 있어요. 암호를 없애거나 스크린샷을 사용해 주세요.';

  @override
  String get fileUnreadable => '파일을 열 수 없어요. 다른 파일이나 스크린샷을 사용해 주세요.';

  @override
  String get fileFailed => '인식하지 못했어요. 선명한 스크린샷으로 다시 시도해 주세요.';

  @override
  String get fileOfficeUnavailable => '지금은 Word, Excel을 읽을 수 없어요. PDF로 저장해서 다시 시도해 주세요.';

  @override
  String photoRecognizing(String elapsed) {
    return '인식하는 중 · $elapsed 경과';
  }

  @override
  String get photoRecognizingHint => '보통 1분 정도 걸려요';

  @override
  String photoStillRecognizing(String elapsed) {
    return '아직 인식하는 중 · $elapsed 경과';
  }

  @override
  String get photoStillRecognizingHint => '평소보다 오래 걸려요. 조금만 기다려 주세요.';

  @override
  String photoChurchLimit(int limit) {
    return '이번 달 $limit회를 모두 사용했어요. 다음 달 1일에 다시 쓸 수 있어요.';
  }

  @override
  String get photoPlatformOff => '이번 달은 AI 인식이 중단됐어요. 다음 달에 다시 쓸 수 있어요.';

  @override
  String get photoTooLarge => '사진이 너무 커요. 표 부분만 잘라서 다시 시도해 주세요.';

  @override
  String get photoFailed => '인식하지 못했어요. 더 선명한 사진으로 다시 시도해 주세요.';

  @override
  String get photoUnavailable => '지금은 AI 인식을 쓸 수 없어요. 잠시 후 다시 시도해 주세요.';

  @override
  String get importPreview => '미리보기';

  @override
  String importFixFirst(int count) {
    return '고칠 곳 $count곳 남음';
  }

  @override
  String get importNoDay => '날짜를 알 수 없어요';

  @override
  String importWhoIs(String name) {
    return '‘$name’ 님은 누구인가요?';
  }

  @override
  String get importAddAllStaff => '못 찾은 사람 모두 멤버로 추가';

  @override
  String importApplied(int count) {
    return '$count일분을 가져왔어요';
  }

  @override
  String importEventsHeader(int count) {
    return '일정　$count개 선택됨';
  }

  @override
  String get importEventOnCalendar => '캘린더에 이미 있음';

  @override
  String get importEventNoDate => '날짜를 읽지 못했어요';

  @override
  String get importSkipEvent => '이 일정은 가져오지 않기';

  @override
  String importApplyBoth(int days, int events) {
    return '$days일분과 일정 $events개 가져오기';
  }

  @override
  String importApplyEvents(int events) {
    return '일정 $events개 가져오기';
  }

  @override
  String importAppliedBoth(int days, int events) {
    return '$days일분과 일정 $events개를 가져왔어요';
  }

  @override
  String importAppliedEvents(int events) {
    return '일정 $events개를 가져왔어요';
  }

  @override
  String importEventsFailed(String names) {
    return '가져오지 못한 일정: $names';
  }

  @override
  String get importNothing => '봉사표에서 앞으로의 날짜를 찾지 못했어요';

  @override
  String get importNotInList => '명단에 없는 이름이에요(입력된 그대로 저장되고 계정에 연결되지 않아요)';

  @override
  String importNear(String names) {
    return '명단의 비슷한 이름: $names';
  }

  @override
  String get importAmbiguous => '누구인지 확실하지 않아요(계정에 연결되지 않음)';

  @override
  String get importUnknownDuties => '이 예배에 없는 담당이에요';

  @override
  String get importPastDays => '지난 날짜라서 가져오지 않았어요';

  @override
  String get importBadRows => '읽을 수 없는 데이터';

  @override
  String get jsonHint => 'AI 답변을 통째로 붙여넣어 주세요';

  @override
  String get next2 => '미리보기';

  @override
  String get calConnect => 'Google 캘린더 연결';

  @override
  String get calReconnect => '다시 연결';

  @override
  String get calNeedsReconnectStaff => '지금은 캘린더를 불러올 수 없어요. 관리자에게 다시 연결을 요청해 주세요.';

  @override
  String get calPickCalendar => '사용할 캘린더 선택';

  @override
  String get calDisconnect => '연결 해제';

  @override
  String get calDisconnectTitle => 'Google 캘린더 연결을 해제할까요?';

  @override
  String get calDisconnectBody => '앱에서 추가했거나 봉사를 배정한 행사는 남아요. 다른 Google 캘린더 행사는 더 이상 표시되지 않아요.';

  @override
  String get calConnectNote => '선택한 캘린더만 읽고 써요';

  @override
  String get calConnectScopes => 'Google 화면에서 모든 권한을 선택해 주세요';

  @override
  String get calConnectNoteCard => '교회에서 이미 쓰고 있다면 가져올 수 있어요';

  @override
  String get calReconnectGoogle => 'Google 캘린더 다시 연결';

  @override
  String get calReconnectNote => '권한이 만료됐어요. 다시 연결하면 자동으로 동기화돼요.';

  @override
  String get calConnectorLeft => '연결했던 사람이 이제 관리자가 아니에요';

  @override
  String get calConnectorOut => '연결했던 사람이 교회를 나갔어요';

  @override
  String get calConnectorWithdrew => '연결했던 사람이 직접 연결을 해제했어요';

  @override
  String get calTakeOver => '내가 연결하기';

  @override
  String get calTakeOverTitle => '내 계정으로 Google 캘린더 연결';

  @override
  String calTakeOverAccountNote(String calendar) {
    return '다른 계정을 쓰려면 먼저 Google 캘린더에서 ‘$calendar’ 캘린더를 그 계정과 공유하고, 권한은 ‘변경 후 일정 세부정보 확인’을 선택해 주세요';
  }

  @override
  String calTakeOverNote(String calendar) {
    return '‘$calendar’ 캘린더만 읽고 써요';
  }

  @override
  String calTakeOverReadonly(String calendar) {
    return '이 계정으로는 ‘$calendar’ 캘린더를 편집할 수 없어요';
  }

  @override
  String get calStillSyncing => '캘린더는 계속 동기화되고 있어요';

  @override
  String get calOtherAccount => '다른 계정 사용';

  @override
  String get calTakenOver => '이제 내가 Google 캘린더를 연결하고 있어요';

  @override
  String calConnectedBy(String name) {
    return '$name 님이 연결함';
  }

  @override
  String get calConnectedByYou => '내가 연결함';

  @override
  String get calNotAdminNote => '이제 관리자가 아니지만, 교회 캘린더는 계속 이 계정으로 동기화돼요';

  @override
  String get calPickNote => '선택하면 행사가 Google 캘린더와 동기화돼요';

  @override
  String get calStepAccount => '교회 Google 계정으로 로그인';

  @override
  String get calStepPermissions => '모든 권한 선택';

  @override
  String get calStepCalendar => '교회용 캘린더 선택';

  @override
  String get calStepCalendarNote => '개인 캘린더는 고르지 마세요. 멤버 모두가 행사를 볼 수 있어요.';

  @override
  String get calGoToGoogle => 'Google 로그인으로 이동';

  @override
  String get calNotConnectedYet => 'Google 캘린더가 아직 연결되지 않았어요';

  @override
  String get calTryAgain => '다시 시도';

  @override
  String get calConnectLater => '나중에';

  @override
  String get googleCalendar => 'Google 캘린더';

  @override
  String get calPrimary => '계정의 기본 캘린더';

  @override
  String get calPickFooter => '멤버들이 이 캘린더의 모든 행사를 볼 수 있어요';

  @override
  String get calPrimaryTitle => '계정의 기본 캘린더를 사용할까요?';

  @override
  String get calPrimaryBody => '개인 일정을 포함해 모든 행사를 멤버들이 볼 수 있어요';

  @override
  String get calPrimaryUse => '사용';

  @override
  String get calNoEvents => '이번 달에는 행사가 없어요';

  @override
  String calNoEventsFiltered(String filter) {
    return '이번 달에는 “$filter” 행사가 없어요';
  }

  @override
  String get calShowAllEvents => '모든 행사 보기';

  @override
  String get calNoEventsMine => '이번 달에는 나와 관련된 행사가 없어요';

  @override
  String get calNoEventsThatDay => '이날은 행사가 없어요';

  @override
  String get calAllDay => '종일';

  @override
  String get calGoogleOnly => '이 행사는 Google 캘린더에서 바꿔 주세요';

  @override
  String get calNewEvent => '새 행사';

  @override
  String get calNewEventGroup => '어느 그룹에 추가할까요?';

  @override
  String get calEditEvent => '행사 편집';

  @override
  String get calTitle => '행사 이름';

  @override
  String get calLocation => '장소';

  @override
  String get calStart => '시작';

  @override
  String get calEnd => '종료';

  @override
  String get calDelete => '행사 삭제';

  @override
  String calDeleted(String title) {
    return '‘$title’을(를) 삭제했어요';
  }

  @override
  String get calOutOfDate => '완료하지 못했어요. 캘린더가 방금 바뀌었어요. 확인한 뒤 다시 시도해 주세요.';

  @override
  String get calSaved => '행사를 저장했어요';

  @override
  String get calRecurThis => '이 행사';

  @override
  String get calRecurFollowing => '이 행사 및 이후 행사';

  @override
  String get calRecurAll => '모든 행사';

  @override
  String get calRecurDeleteThis => '이 행사 삭제';

  @override
  String get calRecurDeleteFollowing => '이 행사 및 이후 행사 삭제';

  @override
  String get calRecurDeleteAll => '모든 행사 삭제';

  @override
  String get calRecurSaveTitle => '반복 행사 저장';

  @override
  String get calRecurDeleteTitle => '반복 행사 삭제';

  @override
  String get calPrevMonth => '이전 달';

  @override
  String get calNextMonth => '다음 달';

  @override
  String get prevMeetingDay => '이전 모임';

  @override
  String get nextMeetingDay => '다음 모임';

  @override
  String get calMonthAndList => '달력과 목록';

  @override
  String get calHideMonth => '목록만 보기';

  @override
  String get calPickMonth => '월 선택';

  @override
  String get calThisMonth => '이번 달';

  @override
  String get calendarSetting => '캘린더';

  @override
  String get support => '마르다의 쉼표 후원하기';

  @override
  String get supportVerse =>
      '이제 너희의 넉넉한 것으로 그들의 부족한 것을 보충함은 후에 그들의 넉넉한 것으로 너희의 부족한 것을 보충하여 균등하게 하려 함이라 기록된 것 같이 많이 거둔 자도 남지 아니하였고 적게 거둔 자도 모자라지 아니하였느니라';

  @override
  String get supportVerseSource => '고린도후서 8:14–15 (개역개정)';

  @override
  String get supportInvite => '모든 교회가 무료로 쓸 수 있도록, 넉넉하시다면 서버 비용을 함께 나눠 주세요.';

  @override
  String get supportTips => '일시 후원';

  @override
  String get supportMonthly => '정기 후원';

  @override
  String supportPerMonth(String price) {
    return '월 $price';
  }

  @override
  String get supportRestore => '구매 복원';

  @override
  String get supportRate => '평점으로 응원하기';

  @override
  String supportMonthlyTerms(String store) {
    return '매월 자동으로 갱신돼요. $store의 구독 설정에서 언제든지 해지할 수 있어요.';
  }

  @override
  String get manageSubscription => '구독 관리';

  @override
  String get supportThanks => '후원해 주셔서 감사합니다';

  @override
  String get supportThanksBody => '보내 주신 후원은 마르다의 쉼표 서버 비용에 쓰여요';

  @override
  String get supportPending => '결제 처리 중';

  @override
  String get supportFailed => '결제가 완료되지 않았어요. 요금은 청구되지 않았어요.';

  @override
  String get supportUnavailable => '지금은 스토어에 연결할 수 없어요. 잠시 후 다시 시도해 주세요.';

  @override
  String get supportComingSoon => '앱 안에서 후원하기는 곧 열려요';

  @override
  String get supporterBadge => '후원자';

  @override
  String get appIcon => '앱 아이콘';

  @override
  String get appIconSupporterOnly => '정기 후원자는 앱 아이콘을 바꿀 수 있어요';

  @override
  String supportMonthlyTermsAndIcons(String store) {
    return '정기 후원자는 앱 아이콘을 바꿀 수 있어요. 매월 자동으로 갱신돼요. $store의 구독 설정에서 언제든지 해지할 수 있어요.';
  }

  @override
  String get appIconDefault => '기본';

  @override
  String get appIconGreen => '초록';

  @override
  String get appIconPurple => '보라';

  @override
  String get appIconNight => '밤';

  @override
  String get goHome => '홈으로';

  @override
  String get churchNotFound => '교회를 찾을 수 없어요';

  @override
  String get churchEntryNotMember => '관리자에게 초대 링크를 받아 주세요';

  @override
  String get churchUrlCopy => '교회 주소 복사';

  @override
  String get addToHome => '홈 화면에 추가';

  @override
  String get addToHomeIosNote => 'iPhone에 이미 추가한 아이콘은 업데이트되지 않아요. 이름이나 로고를 바꾼 뒤에는 아이콘을 삭제하고 다시 추가해 주세요.';

  @override
  String get addToHomeLater => '나중에';

  @override
  String addToHomeDone(String name) {
    return '추가했어요. 앞으로 휴대폰의 ‘$name’ 아이콘을 눌러 열어 주세요.';
  }

  @override
  String get addToHomeIntro => '다음부터는 홈 화면 아이콘을 눌러 봉사표를 열 수 있어요';

  @override
  String addToHomeBrowserGuide(String device, String browser) {
    return '$device · $browser 안내';
  }

  @override
  String get addToHomeChooseBrowser => '화면이 다른가요?';

  @override
  String get addToHomeChooseGuide => '안내 선택';

  @override
  String get addToHomeSafariLayoutTitle => 'Safari 화면';

  @override
  String get addToHomeSafariLayoutHint => '도구 막대의 버튼을 보고 골라 주세요';

  @override
  String get addToHomeSafariMoreChoice => '‘⋯’이 보여요';

  @override
  String get addToHomeSafariShareChoice => '공유 아이콘이 보여요';

  @override
  String get addToHomeSafariMoreShare => '‘⋯’을 누른 뒤 ‘공유’ 선택';

  @override
  String get addToHomeSafariDirectShareHint => '주소창은 위나 아래에 있을 수 있어요. 위쪽 화살표가 있는 네모를 찾아 주세요.';

  @override
  String get addToHomeInApp => '앱 내 브라우저';

  @override
  String get addToHomeOtherBrowser => '다른 브라우저';

  @override
  String get addToHomeScreenshotNote => '브라우저에서 동그라미 친 버튼을 눌러 주세요';

  @override
  String get addToHomeAddressBar => '주소창';

  @override
  String get addToHomeChromeShare => '주소창 옆의 공유 아이콘을 눌러 주세요';

  @override
  String get addToHomeChromeShareHint => '‘⋯’ 메뉴도, ‘Chrome 공유’도 아니에요';

  @override
  String get addToHomeChromeScroll => '보이지 않으면 공유 시트를 펼친 뒤 아래로 스크롤해 주세요';

  @override
  String get addToHomeSafariShare => 'Safari의 공유 아이콘을 눌러 주세요';

  @override
  String get addToHomeFirefoxShare => '주소창의 공유 아이콘을 눌러 주세요';

  @override
  String get addToHomeIpadMore => 'iPad에서 이 항목이 보이지 않으면 공유 시트에서 먼저 ‘더 보기’를 눌러 주세요';

  @override
  String get addToHomeSelectAdd => '‘홈 화면에 추가’를 눌러 주세요';

  @override
  String get addToHomeShareMore => '아이콘 한 줄만 보이면 먼저 ‘더 보기’를 눌러 주세요. 이전 버전에서는 아래로 스크롤해 주세요.';

  @override
  String get addToHomeIosConfirm => '‘웹 앱으로 열기’ 스위치가 있으면 켠 채로 두고, 오른쪽 위의 ‘추가’를 눌러 주세요';

  @override
  String get addToHomeOpenTitle => '홈 화면으로 가서 새 아이콘을 눌러 주세요';

  @override
  String addToHomeMenu(String browser) {
    return '$browser 메뉴를 눌러 주세요';
  }

  @override
  String get addToHomeChromeInstall => '설치 및 바로가기 만들기 → 설치';

  @override
  String get addToHomeChromeInstallHint => '이전 버전에서는 ‘홈 화면에 추가’ 또는 ‘앱 설치’라고 표시될 수 있어요. ‘바로가기 만들기’가 아니라 ‘설치’를 선택해 주세요.';

  @override
  String get addToHomeFirefoxInstallHint => '이어서 휴대폰 안내에 따라 추가해 주세요. ‘홈 화면에 추가’만 보이면 브라우저 바로가기만 만들어질 수 있어요.';

  @override
  String get addToHomeTrouble => '‘홈 화면에 추가’가 안 보이나요?';

  @override
  String get addToHomeSafariTrouble => '공유 시트를 위로 올려 아래쪽 동작을 확인해 주세요. 그래도 없으면 맨 아래의 ‘동작 편집’을 눌러 주세요.';

  @override
  String addToHomeExternalTitle(String browser) {
    return '먼저 $browser에서 열기';
  }

  @override
  String addToHomeExternalHint(String browser) {
    return '교회 주소를 복사해 $browser 주소창에 붙여넣고, 열리면 안내를 계속해 주세요';
  }

  @override
  String get addToHomeEmbeddedHint => '지금 앱 안에서 웹페이지를 보고 있어요. 먼저 휴대폰 브라우저로 옮겨 주세요.';

  @override
  String get addToHomeUnknownHint => '아래 방법으로 해 보세요';

  @override
  String addToHomeCopiedForBrowser(String browser) {
    return '복사했어요. $browser 앱을 열고 주소창에 붙여넣어 주세요.';
  }

  @override
  String get addToHomePhoneOnly => '휴대폰에서 교회 주소를 연 뒤 홈 화면에 추가해 주세요';

  @override
  String get addToHomeNotificationsAfter => '홈 화면에서 연 뒤 ‘설정’에서 알림을 켜면 봉사 알림을 받을 수 있어요';

  @override
  String get addToHomeIosShare => '공유';

  @override
  String get addToHomeIosAdd => '추가';

  @override
  String addToHomeIosOpen(String name) {
    return '휴대폰의 ‘$name’ 아이콘을 눌러 열고, 다시 로그인해 주세요';
  }

  @override
  String get addToHomeAndroidAdd => '홈 화면에 추가';

  @override
  String get addToHomeAndroidInstall => '설치';

  @override
  String addToHomeAndroidOpen(String name) {
    return '휴대폰의 ‘$name’ 아이콘을 눌러 열어 주세요';
  }

  @override
  String get addToHomeCardBody => '한 번에 열고, 봉사 알림도 받을 수 있어요';

  @override
  String get addToHomeCardHide => '다시 보지 않기';

  @override
  String get notifNeedsHomeScreen => '알림을 받으려면 먼저 홈 화면에 추가해 주세요';

  @override
  String get churchLink => '홈 링크';

  @override
  String get churchLinkNone => '설정 안 됨';

  @override
  String get churchLinkTitle => '제목';

  @override
  String get churchLinkBody => '설명(선택)';

  @override
  String get churchLinkUrl => '링크';

  @override
  String get churchLinkNeedsTitle => '제목을 입력해 주세요';

  @override
  String get churchLinkNeedsHttps => 'https://로 시작하는 링크를 입력해 주세요';

  @override
  String get churchLinkRemove => '홈 링크 빼기';

  @override
  String get churchLinkRemoved => '홈 링크를 뺐어요';

  @override
  String get churchLinkOpens => '브라우저에서 열림';

  @override
  String get linkSource => '매일 자동으로 바꾸기(선택)';

  @override
  String get linkSourceUrl => '내용 주소(JSON)';

  @override
  String get linkFetchTime => '매일 업데이트 시간';

  @override
  String get linkSourceFooter => '정한 시각에 매일 그날의 내용으로 바꿔요.';

  @override
  String get linkSourceFormat => '형식 안내';

  @override
  String linkSourceUpdated(String time) {
    return '마지막 업데이트: $time';
  }

  @override
  String linkSourceFailed(String reason) {
    return '마지막 가져오기 실패: $reason';
  }

  @override
  String linkSourceFetched(String title) {
    return '저장했어요. ‘$title’을(를) 가져왔어요.';
  }

  @override
  String get linkErrTimeout => '상대 사이트가 30초 안에 응답하지 않았어요';

  @override
  String get linkErrTooLarge => '내용이 64KB를 넘어요';

  @override
  String get linkErrBadFormat => 'date, title, body, link가 모두 있는 JSON이 아니에요';

  @override
  String get linkErrNotHttps => '주소나 리디렉션이 https가 아니에요';

  @override
  String linkErrHttp(String status) {
    return '상대 사이트가 오류를 반환했어요($status)';
  }

  @override
  String get linkErrNetwork => '상대 사이트에 연결할 수 없어요';

  @override
  String get linkErrUnknown => '알 수 없는 오류예요. 다시 시도해 주세요.';

  @override
  String get webhook => '다른 시스템과 연결';

  @override
  String get webhookRowSub => '예: 변경 사항을 LINE 그룹으로 전달';

  @override
  String get webhookUrl => 'Webhook 주소';

  @override
  String get webhookNeedsHttps => 'https://로 시작하는 주소를 입력해 주세요';

  @override
  String get webhookCalendar => '캘린더 변경';

  @override
  String get webhookCalendarHint => '행사 추가, 수정, 삭제';

  @override
  String get webhookRoster => '봉사표 변경';

  @override
  String get webhookRosterHint => '몇 분 안의 변경은 하나로 묶어 보내요';

  @override
  String get webhookWhichEvents => '어떤 일정';

  @override
  String get webhookWhichEventsAll => '전체';

  @override
  String get webhookEventsAll => '모든 일정';

  @override
  String webhookWhichEventsCount(int count) {
    return '$count개';
  }

  @override
  String get webhookWeekly => '매주 봉사표';

  @override
  String get webhookWeeklyOff => '꺼짐';

  @override
  String get webhookWeeklyFooter => '매주 앞으로 7일간의 봉사표를 Webhook 주소로 보내요';

  @override
  String get webhookWeeklySendNow => '지금 보내기';

  @override
  String get webhookWeeklySendNowFooter => '앞으로 7일간의 봉사표를 지금 한 번 보내요. 매주 보내는 건 그대로예요';

  @override
  String get webhookWeeklySendBusy => '이미 보내는 중이에요. 잠시 후 다시 눌러 주세요';

  @override
  String get webhookWeeklyDay => '요일';

  @override
  String webhookWeeklyWeekday(String weekday) {
    return '$weekday요일';
  }

  @override
  String webhookWeeklyWhen(String day, String hour) {
    return '$day $hour';
  }

  @override
  String get webhookWeeklyHour => '시간';

  @override
  String get webhookWhen => '보내는 시점';

  @override
  String get webhookWhenNow => '바로';

  @override
  String webhookWhenDaily(String hour) {
    return '매일 $hour';
  }

  @override
  String get webhookWhenNowFooter => '변경은 몇 분 안에 보내요';

  @override
  String get webhookWhenDailyFooter => '하루의 변경을 하나로 묶어 이 시간에 보내요';

  @override
  String get webhookWeeklyServices => '어떤 예배';

  @override
  String get webhookFooter =>
      '캘린더나 봉사표가 바뀌면 마르다의 쉼표가 바뀐 내용을 이 주소로 보내요. 일주일에 한 번 봉사표를 보낼 수도 있어요. n8n, Make 같은 도구로 받으면 LINE 그룹 등으로 전달할 수 있어요.';

  @override
  String get webhookGuide => '설정 안내';

  @override
  String get webhookTest => '테스트 보내기';

  @override
  String webhookLast(String time, String result) {
    return '마지막 전송: $time · $result';
  }

  @override
  String get webhookOk => '성공';

  @override
  String webhookHttp(String status) {
    return '응답 $status';
  }

  @override
  String get webhookTimeout => '시간 초과';

  @override
  String get webhookNetwork => '연결 실패';

  @override
  String get webhookRotate => '비밀 키 교체';

  @override
  String get webhookRotateTitle => '비밀 키를 교체할까요?';

  @override
  String get webhookRotateMessage => '이전 비밀 키는 바로 쓸 수 없게 돼요. 받는 쪽도 새 키로 바꿔야 해요.';

  @override
  String get webhookRotateAction => '교체';

  @override
  String get webhookSecretTitle => '서명 비밀 키';

  @override
  String get webhookSecretShow => '보기';

  @override
  String get webhookSecretHide => '숨기기';

  @override
  String get webhookSecretFooter => '이 비밀 키로 마르다의 쉼표에서 보낸 알림인지 확인해요';

  @override
  String get webhookCopySecret => '복사';

  @override
  String get webhookSecretCopied => '비밀 키를 복사했어요';

  @override
  String get webhookSecretChanged => '비밀 키를 교체했어요';

  @override
  String get webhookOff => '연결 끊기';

  @override
  String get webhookOffTitle => '연결을 끊을까요?';

  @override
  String get webhookOffMessage => '주소와 비밀 키가 삭제돼요. 다시 쓰려면 처음부터 설정해야 해요.';

  @override
  String get webhookOffAction => '끊기';

  @override
  String get exportData => '데이터 내보내기';

  @override
  String get exported => '내보냈어요';

  @override
  String get exportCsvFile => '봉사표.csv';

  @override
  String get exportCsvDate => '날짜';

  @override
  String get exportCsvService => '예배/행사';

  @override
  String get exportCsvRole => '담당';

  @override
  String get exportCsvPeople => '멤버';

  @override
  String get errMoveInvalid => '이전용 파일이 아니에요. 올바른 파일을 선택했는지 확인해 주세요.';

  @override
  String get errMoveTooLarge => '멤버가 2,000명 또는 봉사표가 20,000개를 넘으면 자동으로 옮길 수 없어요. GitHub의 marthasit에 이슈를 남겨 주세요.';

  @override
  String get moveFromSelfHost => '구버전에서 옮겨 오기';

  @override
  String get moveIntro =>
      '구버전(church-staff-pwa)의 Cloud Shell에서 이전 명령을 실행하고, 만들어진 이전용 파일을 업로드해 주세요. 미리보기를 확인해야 교회가 만들어져요.';

  @override
  String get movePickFile => '이전용 파일 선택';

  @override
  String get moveHowTo => '이전용 파일 만드는 법';

  @override
  String get moveReading => '이전용 파일 읽는 중…';

  @override
  String get moveContents => '이전용 파일 내용';

  @override
  String get moveMembers => '멤버';

  @override
  String moveMembersCount(int count) {
    return '$count명';
  }

  @override
  String get moveRosters => '봉사표';

  @override
  String moveRostersCount(int count) {
    return '$count개';
  }

  @override
  String get moveServices => '예배';

  @override
  String get moveWhoAmI => '예전 버전에서 나는 누구인가요?';

  @override
  String get moveWhoAmIFooter => '자신을 고르면 예전 버전의 봉사와 소그룹이 이 계정으로 이어져요. 고르지 않으면 예전의 나는 아직 로그인하지 않은 다른 멤버로 남아요.';

  @override
  String get moveCreate => '교회 만들고 옮겨 오기';

  @override
  String moveDone(String church) {
    return '‘$church’을(를) 만들었어요';
  }

  @override
  String get noAccount => '계정 없음';

  @override
  String noAccountCount(int count) {
    return '$count명은 계정이 없어요';
  }

  @override
  String claimTitle(String church) {
    return '$church에 가입할까요?';
  }

  @override
  String get claimBody => '그동안의 봉사 기록은 마르다의 쉼표로 옮겨 왔어요.';

  @override
  String claimByNameTitle(String name) {
    return '봉사표의 ‘$name’ 님이 맞나요?';
  }

  @override
  String claimByNameBody(String name) {
    return '맞다면 ‘$name’ 님에게 배정된 봉사와 소속 예배를 이어받아요';
  }

  @override
  String claimSmallGroups(String groups) {
    return '소그룹: $groups';
  }

  @override
  String claimServe(String service, String duty) {
    return '$service: $duty';
  }

  @override
  String get claimByNameYes => '네, 저예요';

  @override
  String get claimByNameNo => '아니에요';

  @override
  String claimByNameDone(String name) {
    return '‘$name’ 님의 봉사를 이어받았어요';
  }

  @override
  String get claimJoin => '가입';

  @override
  String get claimDecline => '가입 안 함';

  @override
  String get movedPasswordNote => '구버전에서 옮겨 온 멤버는 같은 이메일로 새 계정을 만들어 주세요. Google 이메일이었다면 Google로 로그인해도 돼요.';

  @override
  String get pendingDelete => '이 정보 삭제';

  @override
  String pendingDeleteTitle(String name) {
    return '‘$name’ 정보를 삭제할까요?';
  }

  @override
  String get pendingDeleteBody => '이제 이메일로 이 정보를 연결할 수 없어요. 봉사표의 이름은 남아요.';

  @override
  String get pendingDeleted => '삭제했어요';

  @override
  String get pendingRenamed => '이름을 변경했어요';

  @override
  String get claimAskEntry => '봉사표에 이미 있나요?';

  @override
  String get claimAskPick => '봉사표에서 어느 분이 본인인가요?';

  @override
  String claimAskTitle(String name) {
    return '‘$name’ 님이 본인인가요?';
  }

  @override
  String claimAskBody(String name) {
    return '관리자가 확인하면 ‘$name’ 님의 봉사와 소속 예배를 이어받아요';
  }

  @override
  String get claimAskSend => '보내기';

  @override
  String claimAskWaiting(String name) {
    return '관리자가 ‘$name’ 님이 본인인지 확인하고 있어요';
  }

  @override
  String claimAsksCount(int count) {
    return '$count명이 봉사표에 있다고 해요';
  }

  @override
  String claimAskSays(String name) {
    return '‘$name’ 님이 본인이라고 해요';
  }

  @override
  String get claimAskConfirm => '확인';

  @override
  String claimAskConfirmLabel(String name) {
    return '$name 확인';
  }

  @override
  String claimAskDenyLabel(String name) {
    return '$name 거절';
  }

  @override
  String get claimAskDenied => '거절했어요';

  @override
  String get mergePending => '계정 없는 멤버와 합치기';

  @override
  String get mergePendingFooter => '원래 봉사표에 있던 분이면, 합치면 원래 봉사를 이어받아요';

  @override
  String get mergePendingPick => '계정 없는 멤버 선택';

  @override
  String mergePendingTitle(String pending, String member) {
    return '$pending 님과 $member 님은 같은 사람인가요?';
  }

  @override
  String mergePendingSameName(String name) {
    return '두 명의 $name 님은 같은 사람인가요?';
  }

  @override
  String get mergePendingBody => '합치면 다시 나눌 수 없어요';

  @override
  String get presetIdentities => '가입 후 역할';

  @override
  String mergePendingIdentities(String name, String identities, String member) {
    return '$name님에게 미리 정해 둔 $identities이(가) $member님에게 함께 추가돼요';
  }

  @override
  String get mergePendingAction => '합치기';

  @override
  String get merged => '합쳤어요';

  @override
  String get mergeSuggestion => '같은 이름의 계정 없는 멤버가 있어요';

  @override
  String mergeSuggestionLabel(String name) {
    return '$name 합치기';
  }

  @override
  String get fundingTitle => '이번 달 후원';

  @override
  String fundingProgress(String available, String target) {
    return '$available / $target';
  }

  @override
  String fundingBalanceShort(String amount) {
    return '지금까지 $amount 부족해요';
  }

  @override
  String get fundingBalanceEven => '지금까지 수입과 지출이 같아요';

  @override
  String fundingBalanceOver(String amount) {
    return '지금까지 $amount 남았어요';
  }

  @override
  String fundingBalanceOverMonths(String amount, int months) {
    return '지금까지 $amount 남았고, 약 $months개월 더 쓸 수 있어요';
  }

  @override
  String fundingCarried(String amount) {
    return '이전 달에서 이월된 $amount 포함';
  }

  @override
  String get fundingCosts => '서버 비용';

  @override
  String fundingTarget(String amount) {
    return '월 목표 $amount';
  }

  @override
  String get fundingTargetUpdating => '월 목표 업데이트 중…';

  @override
  String get fundingCostsHeader => '비용';

  @override
  String get fundingCostsFooter =>
      '가격이 바뀌면 고쳐 주세요. 실제로 낸 금액을 넣습니다. 연간 항목은 12개월로 나누고, 1회성 항목은 결제한 달에만 반영해요. 월말에 낸 것은 다음 달로 넣어도 됩니다. 이름과 금액은 후원 페이지에 공개돼요.';

  @override
  String get supportRecords => '후원 기록';

  @override
  String supportRecordsMonth(String month, int count) {
    return '$month $count건';
  }

  @override
  String get supportKindAll => '전체';

  @override
  String get supportKindOnce => '일회';

  @override
  String get supportKindMonthly => '매월';

  @override
  String get paidOnWeb => '웹사이트';

  @override
  String get supportRefunded => '환불됨';

  @override
  String supportMonthSplit(String once, String monthly) {
    return '일회 $once · 매월 $monthly';
  }

  @override
  String get supportRecordsNone => '아직 후원 기록이 없습니다';

  @override
  String get fundingMonthsHeader => '최근 몇 달';

  @override
  String fundingMonthValue(String received, String target) {
    return '$received / $target';
  }

  @override
  String get costAdd => '항목 추가';

  @override
  String get costEdit => '비용 항목';

  @override
  String get costName => '이름';

  @override
  String get costAmount => '금액';

  @override
  String get costPerMonth => '매월';

  @override
  String get costPerYear => '매년';

  @override
  String get costPerOnce => '1회';

  @override
  String get costPaidMonth => '결제한 달 (예: 2026-10)';

  @override
  String get costStartMonth => '반영을 시작하는 달 (예: 2026-11, 비우면 2026-10)';

  @override
  String costValueOnce(String amount) {
    return '$amount · 1회';
  }

  @override
  String costValueMonth(String amount) {
    return '$amount · 매월';
  }

  @override
  String costValueYear(String amount) {
    return '$amount · 매년';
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
  String get fundingWhereItGoes => '매달 쓰이는 곳';

  @override
  String get fundingYearlySplit => '연간 비용은 매달로 나눠 표시해요';

  @override
  String get fundingRatesBy => '환율: Exchange Rate API';

  @override
  String get fundingSpent => '비용';

  @override
  String get fundingReceivedAll => '받은 후원';

  @override
  String get fundingDetailShort => '부족';

  @override
  String get fundingDetailOver => '남음';

  @override
  String get importAdvanced => '고급';

  @override
  String get importCopyPrompt => 'AI 프롬프트 복사';

  @override
  String get importPromptCopied => '복사했어요. 봉사표와 함께 AI에 보내고, 받은 JSON을 붙여 넣어 주세요';

  @override
  String get importPhotoFormatError => '인식 결과 형식이 맞지 않아요. 다시 인식하거나 고급 JSON을 사용해 주세요.';

  @override
  String get importJsonSyntaxError => 'JSON 형식이 잘못됐어요. AI 답변을 통째로 붙여넣어 주세요.';

  @override
  String get importJsonEdit => 'JSON 편집';

  @override
  String get importJsonArrayRequired => 'JSON 배열을 입력해 주세요';

  @override
  String get importEditDate => '날짜 편집';

  @override
  String get importEditDuty => '담당 편집';

  @override
  String get importDutyLabel => '담당';

  @override
  String get importPeopleLines => '이름';

  @override
  String get importAddEventAction => '특별 순서 추가';

  @override
  String get importEditEvent => '특별 순서 편집';

  @override
  String get importConflict => '봉사표가 바뀌었어요. 변경 사항을 다시 확인한 뒤 적용해 주세요.';

  @override
  String get importScopeChanged => '교회나 계정이 바뀌었어요. 다시 가져와 주세요.';

  @override
  String importRow(int number) {
    return '$number행';
  }

  @override
  String get importDateLabel => '날짜';

  @override
  String get importDateMissing => '눌러서 선택';

  @override
  String get importFixDuty => '담당 수정';

  @override
  String get importPeopleArrayHint => 'people에는 이름 배열을 넣어 주세요';

  @override
  String get importFixEvent => '특별 순서 수정';

  @override
  String importChangeDuty(String role, String before, String after) {
    return '$role: $before → $after';
  }

  @override
  String importRemoveEvent(String name) {
    return '특별 순서 빼기: $name';
  }

  @override
  String importChangedColor(String before, String after) {
    return '$before → $after';
  }

  @override
  String get importNoChange => '배정 변경 없음';

  @override
  String get importNoCandidate => '찾을 수 없어요';

  @override
  String importCandidates(String names) {
    return '추천: $names';
  }

  @override
  String get importNamesNoMatch => '아직 연결 안 된 이름';

  @override
  String get importNamesMatched => '연결됨';

  @override
  String get importGuestsHeader => '멤버가 아닌 사람 (이름만)';

  @override
  String importFromPhoto(String name) {
    return '봉사표에는 ‘$name’';
  }

  @override
  String importAddStaffTitle(int count) {
    return '멤버 $count명 추가';
  }

  @override
  String get importRepairSettings => '교회 설정 수정(선택)';

  @override
  String get importNoSettingsChange => '이번 배정은 멤버나 교회 설정을 바꾸지 않아요';

  @override
  String importAddConfiguredDuty(String role, String service) {
    return '“$role”을(를) $service의 담당에 추가';
  }

  @override
  String importAddCommonEvent(String name, String service) {
    return '“$name”을(를) $service의 자주 쓰는 특별 순서에 추가';
  }

  @override
  String importNotCommonEvent(String name) {
    return '자주 쓰는 특별 순서 아님: $name';
  }

  @override
  String get importChangesHeader => '적용할 변경 사항';

  @override
  String importSummaryAdd(int count) {
    return '$count개 추가';
  }

  @override
  String importSummaryChange(int count) {
    return '$count개 변경';
  }

  @override
  String importSummaryReplace(String names) {
    return '$names 교체';
  }

  @override
  String get importBlankHeader => '봉사표에서 빈칸인 담당';

  @override
  String importBlankNone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '빈칸 $count일, 배정 안 함',
      one: '빈칸 1일, 배정 안 함',
    );
    return '$_temp0';
  }

  @override
  String importBlankSome(int scheduled, int off) {
    return '미정 $scheduled일, 배정 안 함 $off일';
  }

  @override
  String importBlankAll(int count) {
    return '미정 $count일';
  }

  @override
  String importBlankDays(String role) {
    return '$role 빈칸인 날';
  }

  @override
  String importBlankHint(String role) {
    return '$role 담당이 필요한 날을 선택하세요';
  }

  @override
  String get importBlankOff => '배정 안 함';

  @override
  String importSummaryDrop(int count) {
    return '$count개 배정 안 함';
  }

  @override
  String importOffMovedRow(String day) {
    return '예배가 $day(으)로 변경됨';
  }

  @override
  String importOffRead(int count) {
    return '이름 $count개를 읽었어요';
  }

  @override
  String get importKeepOriginal => '기존 유지';

  @override
  String importKeepToggleLabel(String name) {
    return '$name 변경 사항 적용';
  }

  @override
  String importRequiredField(String field) {
    return '$field 항목을 입력해 주세요';
  }

  @override
  String get importColor => '색상';

  @override
  String get importIssueRowObject => '각 행에는 날짜와 담당이 있어야 해요';

  @override
  String get importIssueRowFields => '한 행에는 날짜, 담당, 특별 순서만 넣을 수 있어요';

  @override
  String get importIssueDate => '날짜는 2026-12-06처럼 올바른 형식으로 입력해 주세요';

  @override
  String get importIssueDuplicateDate => '날짜가 중복돼요. 한 행으로 합쳐 주세요.';

  @override
  String get importIssueDutiesArray => '담당은 [ ]로 묶은 목록으로 입력해 주세요';

  @override
  String importIssueDutyFields(int index) {
    return '$index번째 담당에는 담당 이름과 사람 이름만 넣을 수 있어요';
  }

  @override
  String importIssueRole(int index) {
    return '$index번째 담당에는 다른 담당과 겹치지 않는 이름을 입력해 주세요';
  }

  @override
  String importIssuePeopleArray(int index) {
    return '$index번째 담당의 이름은 빈칸 없는 이름 목록으로 입력해 주세요. 아무도 없으면 []를 넣어요.';
  }

  @override
  String importIssueDuplicatePeople(int index) {
    return '$index번째 담당에 같은 이름이 두 번 들어 있어요';
  }

  @override
  String get importIssueEventsArray => '특별 순서는 [ ]로 묶은 목록으로 입력해 주세요';

  @override
  String importIssueEventObject(int index) {
    return '$index번째 특별 순서에는 이름과 색상이 있어야 해요';
  }

  @override
  String importIssueEventName(int index) {
    return '$index번째 특별 순서에는 다른 순서와 겹치지 않는 이름을 입력해 주세요';
  }

  @override
  String importIssueEventColor(int index) {
    return '$index번째 특별 순서의 색상을 선택해 주세요';
  }

  @override
  String get appRunningVersion => '현재 버전';

  @override
  String appVersionWithFix(String version, int patch) {
    return '$version · 수정 $patch';
  }

  @override
  String get appVersionDevelopment => '개발 버전(아직 릴리스 없음)';

  @override
  String get updateRequiredTitle => '마르다의 쉼표를 업데이트해 주세요';

  @override
  String get updateRequiredBody => '이 버전은 너무 오래되었어요. 업데이트하면 계속 사용할 수 있어요.';

  @override
  String updateRequiredOpen(String store) {
    return '$store에서 업데이트';
  }

  @override
  String get updateRequiredWebBody => '이 버전은 너무 오래되었어요. 새로고침하면 계속 사용할 수 있어요.';

  @override
  String get updateRequiredWebReload => '새로고침';

  @override
  String get appUpdateCheck => '업데이트 확인';

  @override
  String get appUpdateChecking => '확인 중…';

  @override
  String get appUpdateApply => '새로고침';

  @override
  String get appUpdateApplying => '업데이트 중…';

  @override
  String get saving => '저장 중…';

  @override
  String get notSaved => '저장되지 않음';

  @override
  String get appUpdateCurrent => '최신 버전이에요';

  @override
  String get appUpdateReady => '새 버전이 있어요';

  @override
  String get appUpdateFinishEditing => '저장하지 않은 내용이 있어요. 저장한 뒤 업데이트해 주세요.';

  @override
  String get appUpdateFinishEditingNote => '편집 중인 내용을 먼저 저장해 주세요';

  @override
  String get appUpdateFailed => '업데이트하지 못했어요. 네트워크를 확인하고 다시 시도해 주세요.';

  @override
  String get appUpdateScopeChanged => '계정이나 교회가 바뀌었어요. 업데이트를 다시 확인해 주세요.';

  @override
  String get appUpdateCheckFirst => '먼저 업데이트를 확인해 주세요';

  @override
  String get rosterShowMore => '더 보기';

  @override
  String get rosterShowPrevious => '이전 봉사표';

  @override
  String get rosterNoEarlier => '이전 봉사표가 없어요';

  @override
  String get pickerGuestNames => '임시로 넣은 사람';

  @override
  String get serviceSettingsSaved => '예배를 변경했어요';

  @override
  String get serviceSyncOriginalEvent => '원래 특별 순서';

  @override
  String get serviceSyncOriginalDuty => '원래 담당';

  @override
  String serviceFutureSyncTitle(String from, String to) {
    return '‘$from’ → ‘$to’ 동기화';
  }

  @override
  String serviceFutureSyncSaved(int count) {
    return '이후 봉사표 $count개를 동기화했어요';
  }

  @override
  String get serviceSyncFutureRosters => '이후 봉사표 동기화';

  @override
  String get rosterFutureChangesNone => '변경할 이후 봉사표가 없어요';

  @override
  String get rosterFutureChangesFooter => '내일부터 저장된 봉사표만 바뀌어요';

  @override
  String get rosterFutureChangesConflict => '같은 이름의 항목이 이미 있어요. 먼저 수정해 주세요.';

  @override
  String get rosterApplyFutureChanges => '변경 적용';

  @override
  String get rosterRemoveFutureGuest => '앞으로 넣지 않기';

  @override
  String rosterRemoveFutureGuestTitle(String name) {
    return '앞으로의 봉사표에서 ‘$name’ 빼기';
  }

  @override
  String rosterFutureGuestRemoved(int count) {
    return '$count일 봉사표에서 뺐어요';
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
  String get errConflict => '다른 멤버가 방금 수정했어요. 다시 불러온 뒤 다시 수정해 주세요.';

  @override
  String get errOfflineReadOnly => '오프라인이에요. 연결되면 저장할 수 있어요.';

  @override
  String get errTooManyChanges => '한 번에 봉사표를 500개까지 바꿀 수 있어요. 여러 번에 나눠서 바꿔 주세요.';

  @override
  String get errTooManyLedDuties => '맡을 수 있는 수를 모두 채워서 봉사 항목을 더 추가할 수 없어요.';

  @override
  String get errDutyHasLead => '이 봉사 항목에는 이미 담당자가 있어요.';

  @override
  String get undoDone => '되돌렸어요';

  @override
  String get undoFailed => '되돌리지 못했어요. 다시 시도해 주세요.';

  @override
  String get offlineReadOnlyBanner => '오프라인이에요. 마지막으로 불러온 내용을 보여 드려요. 연결되면 저장할 수 있어요.';

  @override
  String get calendarCached => '마지막으로 불러온 내용';

  @override
  String calendarReadAt(String time) {
    return '$time 기준';
  }

  @override
  String get calDescription => '행사 설명';

  @override
  String get calDuplicate => '행사 복제';

  @override
  String get calPastEvents => '지난 행사';

  @override
  String get homeUpcomingEvents => '다가오는 행사';

  @override
  String get homeServicesViewAll => '모두 보기';

  @override
  String get allServicesTitle => '전체 봉사';

  @override
  String get linkErrNotToday => '출처에 아직 오늘 내용이 없어요';

  @override
  String linkSourceToday(String reason) {
    return '오늘 내용이 업데이트되지 않았어요: $reason';
  }

  @override
  String get linkSourceRetry => '지금 업데이트';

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
    return '$name(나)';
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
  String get churchStatus => '상태';

  @override
  String get timeZone => '시간대';

  @override
  String timeZoneChangeTitle(String city) {
    return '$city 시간으로 바꿀까요?';
  }

  @override
  String get timeZoneChangeBody => '행사 시간은 새 시간대로 표시되고, 봉사표 날짜는 그대로예요';

  @override
  String timeZoneChange(String city) {
    return '$city 시간으로 변경';
  }

  @override
  String churchLocalTime(String city) {
    return '교회 현지 시간($city)';
  }

  @override
  String calendarTimeZoneDiffers(String zone, String city) {
    return '이 캘린더의 시간대($zone)는 교회 시간대($city)와 달라요. 캘린더 시간은 교회 시간대로 표시돼요.';
  }

  @override
  String get cityAuckland => '오클랜드';

  @override
  String get citySydney => '시드니';

  @override
  String get cityMelbourne => '멜버른';

  @override
  String get cityTokyo => '도쿄';

  @override
  String get citySeoul => '서울';

  @override
  String get cityTaipei => '타이베이';

  @override
  String get cityHongKong => '홍콩';

  @override
  String get citySingapore => '싱가포르';

  @override
  String get cityKualaLumpur => '쿠알라룸푸르';

  @override
  String get cityLondon => '런던';

  @override
  String get cityToronto => '토론토';

  @override
  String get cityNewYork => '뉴욕';

  @override
  String get cityChicago => '시카고';

  @override
  String get cityDenver => '덴버';

  @override
  String get cityVancouver => '밴쿠버';

  @override
  String get cityLosAngeles => '로스앤젤레스';

  @override
  String get cityBrisbane => '브리즈번';

  @override
  String get cityBangkok => '방콕';

  @override
  String get cityJakarta => '자카르타';

  @override
  String get cityBerlin => '베를린';

  @override
  String get cityParis => '파리';

  @override
  String get cityPhoenix => '피닉스';

  @override
  String get cityHonolulu => '호놀룰루';

  @override
  String get cityGuam => '괌';

  @override
  String get cityBeijing => '베이징';

  @override
  String get cityManila => '마닐라';

  @override
  String get cityPerth => '퍼스';

  @override
  String get citySaoPaulo => '상파울루';

  @override
  String get cityRome => '로마';

  @override
  String get cityMadrid => '마드리드';

  @override
  String get cityLisbon => '리스본';

  @override
  String get cityBuenosAires => '부에노스아이레스';

  @override
  String get signInMethods => '로그인 방법';

  @override
  String get signInMethodPassword => '이메일과 비밀번호';

  @override
  String get linkGoogle => 'Google 계정 연결';

  @override
  String get linkedGoogle => 'Google 계정을 연결했어요';

  @override
  String get linkApple => 'Apple 계정 연결';

  @override
  String get linkedApple => 'Apple 계정을 연결했어요';

  @override
  String get unlink => '연결 해제';

  @override
  String unlinkTitle(String method) {
    return '$method 연결을 해제할까요?';
  }

  @override
  String unlinkBody(String email) {
    return '앞으로 $email(으)로 이 계정에 로그인할 수 없어요';
  }

  @override
  String get errCredentialInUse => '그 계정은 이미 마르다의 쉼표에 가입돼 있어요. 연결하려면 먼저 그 계정으로 로그인해 삭제해 주세요.';

  @override
  String get onlineRefundHeader => '온라인 후원 환불';

  @override
  String get onlineRefundFooter => '綠界(ECPay) 관리 화면에서 환불한 뒤 그 결제의 가맹점 주문 번호를 입력하면 서버 비용에서 빠져요';

  @override
  String get onlineRefundAdd => '환불 반영하기';

  @override
  String get onlineRefundOrderNo => '가맹점 주문 번호(特店訂單編號)';

  @override
  String get onlineRefundApply => '반영하기';

  @override
  String onlineRefunded(String month, String amount) {
    return '$month에서 $amount을(를) 뺐어요';
  }

  @override
  String get onlineRefundNotFound => '그 주문 번호의 온라인 후원을 찾을 수 없어요. 綠界 관리 화면에서 번호를 확인해 주세요.';

  @override
  String get photoAiTitle => 'AI로 봉사표 읽기';

  @override
  String get photoAiBody => '봉사표와 교회 멤버 명단을 Google의 Gemini로 보내 읽어요. Google은 이 내용을 AI 학습에 쓰지 않아요.';

  @override
  String get photoAiAgree => '동의하고 계속';

  @override
  String onlineRefundAlready(String month) {
    return '이 결제는 이미 $month에서 뺐어요';
  }

  @override
  String get identitySmallGroupLead => '소그룹 리더';

  @override
  String identitySmallGroupLeadOf(String group) {
    return '$group 소그룹 리더';
  }

  @override
  String canSmallGroupLead(String group) {
    return '$group의 행사를 관리하고 인원을 기록하며 멤버를 추가하거나 뺄 수 있어요';
  }

  @override
  String get smallGroups => '소그룹';

  @override
  String get addSmallGroup => '소그룹 추가';

  @override
  String get smallGroupName => '소그룹 이름';

  @override
  String smallGroupOfService(String service) {
    return '$service의 소그룹';
  }

  @override
  String get smallGroupMeets => '모이는 날';

  @override
  String get meetsNotSet => '설정 안 함';

  @override
  String meetsWeekly(String weekday) {
    return '매주 $weekday';
  }

  @override
  String meetsBiweekly(String weekday) {
    return '격주 $weekday';
  }

  @override
  String get meetsEveryWeek => '매주';

  @override
  String get meetsEveryOtherWeek => '격주';

  @override
  String get meetsEveryMonth => '매월';

  @override
  String meetsMonthly(String weeks, String weekday) {
    return '매월 $weeks째 주 $weekday';
  }

  @override
  String meetsWeekOfMonth(int n, String weekday) {
    return '$n째 주 $weekday';
  }

  @override
  String get serviceStartWeek => '시작하는 주';

  @override
  String get thisWeek => '이번 주';

  @override
  String get nextWeek => '다음 주';

  @override
  String get weekAfterNext => '다다음 주';

  @override
  String get nextMeeting => '다음 모임';

  @override
  String get assignSmallGroupLead => '리더 지정';

  @override
  String get smallGroupLeadUnassigned => '없음';

  @override
  String get deleteSmallGroup => '소그룹 삭제';

  @override
  String deleteSmallGroupTitle(String name) {
    return '‘$name’을(를) 삭제할까요?';
  }

  @override
  String smallGroupDeleted(String name) {
    return '‘$name’ 삭제함';
  }

  @override
  String get attendance => '인원 집계';

  @override
  String get attendanceSub => '모임 당일 오후 9시에 인원 기록하는 사람에게 알려요';

  @override
  String get attendanceHeader => '출석 인원';

  @override
  String attendanceCount(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString명';
  }

  @override
  String get attendanceMissing => '미입력';

  @override
  String get attendanceNone => '모임 없음';

  @override
  String get attendanceFill => '인원 입력하기';

  @override
  String get attendanceCountField => '인원';

  @override
  String get attendanceNote => '메모';

  @override
  String get attendanceNewcomersField => '새가족';

  @override
  String get attendanceDecisionsField => '결신';

  @override
  String attendanceNewcomers(int count) {
    return '새가족 $count';
  }

  @override
  String attendanceDecisions(int count) {
    return '결신 $count';
  }

  @override
  String get attendanceExtrasOver => '인원보다 많을 수 없어요';

  @override
  String attendanceNoDuty(String duties) {
    return '이날은 $duties 배정이 없어요';
  }

  @override
  String get attendanceNoMeeting => '이번엔 모이지 않았어요';

  @override
  String get attendanceNoDays => '기록할 모임이 아직 없어요';

  @override
  String get attendanceNoMeets => '모임 시간이 아직 없어요';

  @override
  String get attendanceOtherDay => '다른 날짜 입력';

  @override
  String get attendanceOff => '꺼짐';

  @override
  String get fill => '입력';

  @override
  String get attendanceListedOnDay => '모임은 당일에 여기에 표시돼요';

  @override
  String get attendanceSetFillers => '보고 담당 설정';

  @override
  String attendanceOverviewMissing(int count) {
    return '아직 $count개가 미입력이에요';
  }

  @override
  String get attendanceOverviewDone => '모두 기록했어요';

  @override
  String get attendanceTodayWaiting => '오늘 것은 아직이에요';

  @override
  String get attendanceRemind => '알리기';

  @override
  String get attendanceExport => '내보내기';

  @override
  String get attendanceCsvFile => '모임 인원.csv';

  @override
  String get attendanceCsvGroup => '모임';

  @override
  String get attendanceCsvCount => '인원';

  @override
  String get attendanceCsvNote => '메모';

  @override
  String get rosterTable => '표';

  @override
  String get planWholeTable => '봉사표 전체 보기';

  @override
  String get serveCountsTitle => '봉사 횟수';

  @override
  String serveCountsMonths(String from, String to) {
    return '$from~$to';
  }

  @override
  String get serveCountsAll => '모든 예배와 행사';

  @override
  String serveCountsDays(int days) {
    return '$days일';
  }

  @override
  String serveCountsWeeks(int weeks) {
    return '$weeks주 연속';
  }

  @override
  String serveCountsTwice(int duties, int days, String more) {
    String _temp0 = intl.Intl.selectLogic(
      more,
      {
        'true': '$duties건, 두 가지 이상인 날 $days일',
        'other': '$duties건, 두 가지인 날 $days일',
      },
    );
    return '$_temp0';
  }

  @override
  String serveCountsBoth(String weeks, String twice) {
    return '$weeks, $twice';
  }

  @override
  String get serveCountsNone => '아직 배정된 사람이 없어요';

  @override
  String get attendanceRemindSent => '알렸어요';

  @override
  String attendanceRemindNobody(String names) {
    return '$names에는 알림을 받을 사람이 없어요';
  }

  @override
  String get attendanceRemindNoOne => '알림을 받을 사람이 없어요';

  @override
  String attendanceRemindSomeNobody(String names) {
    return '알렸어요\n$names에는 알림을 받을 사람이 없어요';
  }

  @override
  String attendanceInfoLabel(String name) {
    return '$name 보고 설정';
  }

  @override
  String get attendanceRemindSetup => '설정';

  @override
  String get attendanceTogether => '함께 모인 소그룹';

  @override
  String attendanceWith(String name) {
    return '$name와 함께';
  }

  @override
  String attendanceOf(String name) {
    return '$name 출석 인원';
  }

  @override
  String get attendanceFillers => '보고 담당';

  @override
  String get ministryAttendanceFillers => '인원 보고 담당';

  @override
  String get gatherings => '기타 모임';

  @override
  String get addGathering => '기타 모임 추가';

  @override
  String get gatheringName => '이름';

  @override
  String get deleteGathering => '이 모임 삭제';

  @override
  String gatheringDeleted(String name) {
    return '‘$name’ 삭제함';
  }

  @override
  String get attendancePrevWeek => '이전 주';

  @override
  String get attendanceNextWeek => '다음 주';

  @override
  String get errRemindedToday => '오늘 이미 알렸어요';

  @override
  String get errCoverAway => '그날 봉사할 수 없는 분이에요. 다른 사람에게 부탁하세요.';

  @override
  String get errTogetherFilled => '선택한 소그룹은 그날 인원이 이미 기록됐어요';

  @override
  String get notifAttendance => '인원 집계 알림';

  @override
  String get notifAttendanceSub => '모임 당일과 다음 날 오후 9시까지 아무도 기록하지 않았을 때';

  @override
  String get churchEntryCanAsk => '가입을 신청하면 관리자가 승인한 뒤 가입돼요.';

  @override
  String get askToJoin => '가입 신청';

  @override
  String askToJoinTitle(String church) {
    return '$church 가입 신청';
  }

  @override
  String get joinNoteLabel => '관리자에게 남길 말(선택)';

  @override
  String get joinNoteHint => '예: 찬양팀 민수예요';

  @override
  String get joinRequestSent => '신청을 보냈어요';

  @override
  String get joinRequestPending => '신청을 보냈어요. 관리자가 승인하면 가입돼요.';

  @override
  String welcomeAskedToJoin(String church) {
    return '$church에 가입을 신청했어요. 관리자 승인을 기다리는 중이에요.';
  }

  @override
  String get withdrawJoinRequest => '신청 취소';

  @override
  String get joinRequestWithdrawn => '신청을 취소했어요';

  @override
  String get joinRequestRejected => '이번 신청은 승인되지 않았어요. 교회에 직접 문의해 주세요.';

  @override
  String get askAgain => '다시 신청';

  @override
  String get joinVerifyFirst => '이메일을 인증해야 가입을 신청할 수 있어요';

  @override
  String joinRequestsCount(int count) {
    return '$count명이 가입을 신청했어요';
  }

  @override
  String joinRequestAskedOn(String date) {
    return '$date 신청';
  }

  @override
  String get allowJoin => '승인';

  @override
  String get declineJoin => '거절';

  @override
  String allowJoinLabel(String name) {
    return '$name 님 가입 승인';
  }

  @override
  String declineJoinLabel(String name) {
    return '$name 님 신청 거절';
  }

  @override
  String joinAllowedToast(String name) {
    return '$name 님이 가입했어요';
  }

  @override
  String joinDeclinedToast(String name) {
    return '$name 님의 신청을 거절했어요';
  }

  @override
  String get errRequestsClosed => '이 교회는 가입 신청을 받지 않아요. 관리자에게 초대 링크를 받아 주세요.';

  @override
  String get errRequestGone => '취소되었거나 기한이 지난 신청이에요';

  @override
  String get takesJoinRequests => '가입 신청 받기';

  @override
  String get takesJoinRequestsFooter => '이 링크를 아는 사람이 신청할 수 있고, 관리자가 승인하면 가입돼요';

  @override
  String get joinRequestLink => '가입 신청 링크';

  @override
  String get joinRequestLinkCopied => '링크를 복사했어요';

  @override
  String get notifJoinRequest => '가입 신청';

  @override
  String get notifJoinRequestSub => '누군가 가입을 신청했을 때';

  @override
  String get notifListEmpty => '최근 30일 동안 알림이 없어요';

  @override
  String get notifRead => '읽음';

  @override
  String get notifMarkAllRead => '모두 읽음으로 표시';

  @override
  String get notifDeleteAll => '모두 삭제';

  @override
  String get notifSettings => '알림 설정';

  @override
  String get notifUnread => '읽지 않음';

  @override
  String get notifUnreadLabel => '알림, 읽지 않은 알림 있음';

  @override
  String get notifJustNow => '방금';

  @override
  String notifMinutesAgo(int count) {
    return '$count분 전';
  }

  @override
  String notifHoursAgo(int count) {
    return '$count시간 전';
  }

  @override
  String get planWeeksAction => '봉사 배정';

  @override
  String get planWeeksTitle => '봉사 배정';

  @override
  String get planShowPreviousMonth => '이전 달 보기';

  @override
  String planWeeksTitleOne(String duty) {
    return '$duty 배정';
  }

  @override
  String planNotifyAsk(int count) {
    return '$count명에게 알릴까요?';
  }

  @override
  String planNotifyOff(int count) {
    return '$count명이 알림을 켜지 않았어요';
  }

  @override
  String get planNotifyNow => '알리기';

  @override
  String planNotifyAction(int count) {
    return '$count명에게 알리기';
  }

  @override
  String planUndoTip(String shortcut) {
    return '실행 취소 ($shortcut)';
  }

  @override
  String planNotified(int count) {
    return '$count명에게 알렸어요';
  }

  @override
  String planNotifiedLater(int count) {
    return '오전 7시에 $count명에게 알려요';
  }

  @override
  String planOpenDay(String day) {
    return '$day 열기';
  }

  @override
  String pickerMonthCount(int count) {
    return '이번 달 그 외 $count회';
  }

  @override
  String pickerWeeksRunning(int count) {
    return '지난 $count주 연속 봉사';
  }

  @override
  String pickerNotFilled(String names) {
    return '$names 님은 봉사할 수 없는 날을 아직 안 적었어요';
  }

  @override
  String planEmptyCells(int count) {
    return '빈칸 $count개';
  }

  @override
  String pickerSameDay(String what) {
    return '같은 날: $what';
  }

  @override
  String planDutiesThatDay(int count) {
    return '이날 봉사 $count개';
  }

  @override
  String pickerSameService(String duties) {
    return '같은 예배: $duties';
  }

  @override
  String gettingStartedAs(String identity) {
    return '시작하기 · $identity';
  }

  @override
  String get gettingStartedArrange => '봉사표 배정하기';

  @override
  String get gettingStartedArrangeBody => '몇 주를 한꺼번에 배정하고 마지막에 한 번만 알려요';

  @override
  String get gettingStartedArrangeByName => '멤버가 들어오기 전에도 이름을 입력해 배정할 수 있어요';

  @override
  String gettingStartedAddStaff(String group) {
    return '$group에 멤버 추가';
  }

  @override
  String gettingStartedPlan(String service) {
    return '$service 봉사 배정하기';
  }

  @override
  String gettingStartedMeets(String group) {
    return '$group 모이는 날 정하기';
  }

  @override
  String get gettingStartedAddStaffAny => '예배에 멤버 추가';

  @override
  String get gettingStartedSmallGroups => '소그룹 만들기';

  @override
  String get gettingStartedSmallGroupsBody => '선택 · 리더가 직접 멤버를 추가하고 인원을 보고해요';

  @override
  String get gettingStartedLogoBody => '선택 · 초대 페이지와 홈에 보여요';

  @override
  String get gettingStartedInviteWaiting => '초대를 보냈어요. 멤버가 들어오기를 기다리는 중';

  @override
  String get gettingStartedDone => '완료';

  @override
  String gettingStartedNext(String step) {
    return '다음: $step';
  }

  @override
  String get gettingStartedHide => '다시 보지 않기';

  @override
  String get guides => '사용법 안내';

  @override
  String get howToUse => '사용법';

  @override
  String get discardChangesTitle => '변경 사항을 버릴까요?';

  @override
  String get discardChanges => '변경 사항 버리기';

  @override
  String get keepEditing => '계속 편집';

  @override
  String get ministryEvents => '행사';

  @override
  String get addAnotherLead => '리더 한 명 더 지정';

  @override
  String get unavailableTitle => '봉사할 수 없는 날';

  @override
  String get phoneCalendar => '봉사를 휴대폰 캘린더에 추가';

  @override
  String get phoneCalendarIphone => 'iPhone 캘린더에 추가';

  @override
  String get phoneCalendarMac => 'Mac 캘린더에 추가';

  @override
  String get phoneCalendarGoogle => 'Google 캘린더 사용';

  @override
  String get phoneCalendarFooter => '봉사표가 바뀌면 함께 업데이트되지만 바로 보이지는 않아요';

  @override
  String get phoneCalendarReset => '링크 재설정';

  @override
  String get phoneCalendarResetFooter => '링크를 아는 사람은 누구나 내 봉사를 볼 수 있으니 다른 사람에게 보내지 마세요';

  @override
  String get phoneCalendarResetTitle => '링크를 재설정할까요?';

  @override
  String get phoneCalendarResetMessage => '이전 링크는 더 이상 쓸 수 없고 캘린더를 다시 추가해야 해요';

  @override
  String get phoneCalendarResetAction => '재설정';

  @override
  String get phoneCalendarResetDone => '링크를 재설정했어요';

  @override
  String get linkCopied => '링크를 복사했어요';

  @override
  String get phoneCalendarStepSend => '링크를 컴퓨터로 보내기';

  @override
  String get phoneCalendarStepOpen => '컴퓨터에서 Google 캘린더 열기';

  @override
  String get phoneCalendarStepAdd => '왼쪽 ‘다른 캘린더’ 옆의 +를 누르고 ‘URL로 추가’ 선택';

  @override
  String get phoneCalendarStepPaste => '링크를 붙여넣고 ‘캘린더 추가’ 누르기';

  @override
  String get phoneCalendarGoogleFooter =>
      '휴대폰의 Google 캘린더 앱에서는 추가할 수 없고 컴퓨터를 써야 해요. 추가하면 휴대폰에서도 보여요. 봉사표가 바뀌면 함께 업데이트되지만 바로 보이지는 않아요.';

  @override
  String get memberUnavailable => '봉사할 수 없는 날';

  @override
  String get unavailableHint => '날짜를 눌러 표시하고, 끌면 여러 날을 한 번에 표시해요. 봉사를 배정하는 사람만 볼 수 있어요.';

  @override
  String get unavailableMarked => '못 가는 날';

  @override
  String get unavailableNote => '이유';

  @override
  String get unavailableNoteHint => '선택 사항, 예: 여행';

  @override
  String get unavailableNoteFooter => '이유는 선택 사항이에요. 봉사를 배정하는 사람이 사람을 고를 때 보여요';

  @override
  String get unavailableAddNote => '이유 쓰기';

  @override
  String get unavailableAddNoteAndCan => '이유나 할 수 있는 봉사 쓰기';

  @override
  String get unavailableCanDay => '이날도 할 수 있는 봉사';

  @override
  String get unavailableCanDays => '이 기간에도 할 수 있는 봉사';

  @override
  String unavailableCanDo(String duties) {
    return '할 수 있는 봉사: $duties';
  }

  @override
  String unavailableNoteCanDo(String note, String duties) {
    return '$note · 할 수 있는 봉사: $duties';
  }

  @override
  String get pickerCanDo => '이 봉사는 돼요';

  @override
  String pickerCanDoBecause(String note) {
    return '$note · 이 봉사는 돼요';
  }

  @override
  String unavailableOverviewCan(String duties) {
    return '$duties 가능';
  }

  @override
  String unavailableOverviewCanOn(String day, String duties) {
    return '$day에는 $duties 가능';
  }

  @override
  String unavailableOverviewCanWrap(String text) {
    return ' ($text)';
  }

  @override
  String get unavailableServing => '이날은 이미 봉사가 있어요';

  @override
  String get unavailableServingFooter => '봉사를 배정하는 사람에게 이날은 안 된다고 보여요';

  @override
  String unavailableServedTitle(String day, String duties) {
    return '$day에 봉사가 있어요\n$duties';
  }

  @override
  String get unavailableServedMessage => '이날 안 되면 먼저 대신할 사람을 찾거나 교환해 주세요.';

  @override
  String unavailableDayServing(String day, String duties) {
    return '$day, 봉사: $duties';
  }

  @override
  String get pickerUnavailable => '이날은 안 돼요';

  @override
  String pickerUnavailableBecause(String note) {
    return '이날은 안 돼요: $note';
  }

  @override
  String swapAway(String name, String day) {
    return '$name은(는) $day에 안 돼요';
  }

  @override
  String swapAwayBecause(String name, String day, String note) {
    return '$name은(는) $day에 안 돼요: $note';
  }

  @override
  String swapNotDone(String why) {
    return '$why 바꿀 수 없어요';
  }

  @override
  String dutyUpdatedUnavailable(String duty, String names) {
    return '$duty을(를) 바꿨어요 · $names은(는) 이날 안 돼요';
  }

  @override
  String get planAskUnavailable => '봉사할 수 없는 날 입력 요청';

  @override
  String rosterImageTitle(String service, String month) {
    return '$service $month';
  }

  @override
  String rosterImageChanges(String date, int count) {
    return '$date 공유 후 $count곳 변경';
  }

  @override
  String rosterImageUpdated(String date) {
    return '$date 공유 후 업데이트';
  }

  @override
  String rosterImageMarkChanges(String date) {
    return '$date 공유 후 변경 표시';
  }

  @override
  String get share => '공유';

  @override
  String get planAskWhich => '어느 달을 물어볼까요?';

  @override
  String get planAskPick => '시작 달과 끝 달을 누르세요';

  @override
  String get planMonthArranged => '편성 완료';

  @override
  String get planAskStart => '시작';

  @override
  String get planAskEnd => '끝';

  @override
  String planAskNotifyMonths(String months) {
    return '$months 요청하기';
  }

  @override
  String planAskConfirm(int count, String months) {
    return '멤버 $count명에게 $months 중 봉사할 수 없는 날을 입력해 달라고 할까요?';
  }

  @override
  String planAskMonths(String from, String to) {
    return '$from~$to';
  }

  @override
  String get planAskSend => '요청하기';

  @override
  String get homeUnavailableAsked => '봉사할 수 없는 날 입력';

  @override
  String unavailableSendMonth(String month) {
    return '$month 보내기';
  }

  @override
  String unavailableMonthAllFree(String month) {
    return '$month은 모든 날 가능해요';
  }

  @override
  String unavailableMonthSent(String month) {
    return '$month 보냈어요';
  }

  @override
  String unavailableMonthsLeft(String months) {
    return '아직 안 보낸 달: $months';
  }

  @override
  String unavailableHomeLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '아직 $count개월 남았어요',
    );
    return '$_temp0';
  }

  @override
  String get unavailableSent => '보냈어요';

  @override
  String unavailableAskedMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '이 $count개월을 입력해 주세요',
      one: '이 달을 입력해 주세요',
    );
    return '$_temp0';
  }

  @override
  String get unavailableSendNote => '아는 날만 입력하면 돼요. 보낸 후에도 바꿀 수 있어요.';

  @override
  String planAskRound(String months, int count) {
    return '$months · $count명 아직 안 함';
  }

  @override
  String planAskRoundDone(String months) {
    return '$months · 모두 입력했어요';
  }

  @override
  String planAskRoundTitle(String months) {
    return '$months 봉사할 수 없는 날';
  }

  @override
  String planAskWaiting(int count) {
    return '아직 안 함 · $count명';
  }

  @override
  String planAskFilledHeader(int count) {
    return '입력함 · $count명';
  }

  @override
  String planAskDaysOff(String days) {
    return '$days 불가';
  }

  @override
  String get unavailableOverviewTitle => '봉사할 수 없는 날';

  @override
  String unavailableOverviewOff(int count) {
    return '안 되는 날 있음 · $count명';
  }

  @override
  String unavailableOverviewNoAccount(int count) {
    return '계정 없음 · $count명';
  }

  @override
  String get unavailableChanged => '방금 다른 사람이 바꿔서 최신 내용으로 바꿨어요';

  @override
  String get unavailableHintFor => '날짜를 눌러 표시하고, 끌면 여러 날을 한 번에 표시해요.';

  @override
  String unavailableOverviewFree(int count) {
    return '모두 가능 · $count명';
  }

  @override
  String planAskDaysOffBecause(String days, String note) {
    return '$days 불가: $note';
  }

  @override
  String planAskPartly(String month) {
    return '$month까지 입력';
  }

  @override
  String planAskPartlyDaysOff(String month, String days) {
    return '$month까지 입력 · $days 불가';
  }

  @override
  String planAskDayWeekday(String date, String weekday) {
    return '$date ($weekday)';
  }

  @override
  String get planAskAllFree => '모두 가능';

  @override
  String planAskRemind(int count) {
    return '이 $count명에게 다시 요청';
  }

  @override
  String get notifSwap => '대신 봉사·교환';

  @override
  String get notifSwapSub => '대신 봉사, 교환, 봉사할 수 없는 날 입력';

  @override
  String get notifEvent => '행사';

  @override
  String get notifEventSub => '행사가 추가되거나 취소되었을 때';

  @override
  String get notifNightHold => '밤 10시 이후의 알림은 다음 날 아침 7시에 보내요';

  @override
  String get swapMenu => '대신 봉사·교환';

  @override
  String get myDutyHere => '내 봉사';

  @override
  String get swapAskCover => '못 가요';

  @override
  String get swapAskCoverSub => '그날 시간이 되는 명단의 멤버에게 보내고, 먼저 ‘제가 할게요’를 누른 사람이 맡아요';

  @override
  String get swapAskSwap => '다른 주와 교환';

  @override
  String get swapAskSwapSub => '날짜와 그날의 사람을 고르면, 상대가 수락할 때 교환돼요';

  @override
  String get swapAskAnyone => '시간 되는 사람에게 부탁';

  @override
  String get swapAskOne => '한 사람에게 부탁';

  @override
  String get swapAskOneSub => '한 사람을 골라 부탁하고, ‘제가 할게요’를 누르면 바뀌어요';

  @override
  String swapSoon(int days) {
    return '봉사까지 $days일 남았어요. 리더에게도 직접 알려 주세요.';
  }

  @override
  String get swapSoonToday => '오늘 봉사예요. 리더에게도 직접 알려 주세요.';

  @override
  String swapPickCoverListed(String duty) {
    return '$duty 멤버';
  }

  @override
  String get swapNoOne => '부탁할 다른 사람이 없어요';

  @override
  String swapAskedOne(String name) {
    return '$name 님에게 부탁했어요. ‘제가 할게요’를 누르면 바뀌어요.';
  }

  @override
  String swapPendingOne(String name) {
    return '$name 님에게 부탁했어요. 아직 답이 없어요.';
  }

  @override
  String swapAskedCover(int count) {
    return '멤버 $count명에게 부탁했어요. 누군가 맡으면 알려 드릴게요.';
  }

  @override
  String swapAskedSwap(String name) {
    return '$name 님에게 요청했어요. 수락하면 교환돼요.';
  }

  @override
  String swapPickTitle(String duty) {
    return '$duty을(를) 누구와 교환할까요?';
  }

  @override
  String get swapNoDays => '앞으로 교환할 수 있는 사람이 없어요';

  @override
  String get swapPendingCover => '대신 봉사를 부탁했어요. 아직 맡은 사람이 없어요.';

  @override
  String swapPendingSwap(String name) {
    return '$name 님에게 교환을 요청했어요. 아직 답이 없어요.';
  }

  @override
  String get swapWithdraw => '취소';

  @override
  String get swapWithdrawn => '취소했어요';

  @override
  String get swapRequestTitle => '대신 봉사·교환';

  @override
  String get swapWaitingForYou => '답을 기다려요';

  @override
  String swapCoverAsks(String name) {
    return '$name 님이 대신 봉사를 부탁했어요';
  }

  @override
  String get homeOpenCovers => '아직 맡은 사람이 없어요';

  @override
  String homeCoverLooking(String name) {
    return '$name 님이 대신 봉사할 사람을 찾고 있어요';
  }

  @override
  String swapSwapAsks(String name) {
    return '$name 님이 교환을 원해요';
  }

  @override
  String get swapYouGet => '내가 맡게 될 날';

  @override
  String swapTheyGet(String name) {
    return '$name 님이 맡게 될 날';
  }

  @override
  String get swapTake => '제가 할게요';

  @override
  String get swapAccept => '수락';

  @override
  String get swapDecline => '어려워요';

  @override
  String get swapTook => '맡았어요';

  @override
  String get swapTraded => '교환했어요';

  @override
  String get swapDeclined => '어렵다고 답했어요';

  @override
  String swapStatusTaken(String name) {
    return '$name 님이 맡았어요';
  }

  @override
  String get swapStatusMine => '내가 맡았어요';

  @override
  String swapStatusWithdrawn(String name) {
    return '$name 님이 이 요청을 취소했어요';
  }

  @override
  String get swapStatusVoided => '이 요청은 더 이상 유효하지 않아요. 봉사표가 바뀌었거나 날짜가 지났어요.';

  @override
  String get swapStatusDeclined => '어렵다고 답했어요';

  @override
  String get errSwapClosed => '이 요청은 이미 끝났어요';

  @override
  String get swapOutCover => '대신 봉사 요청 중';

  @override
  String get swapOutTold => '못 간다고 알림';

  @override
  String get swapToldCover => '리더와 멤버에게 못 간다고 알렸어요';

  @override
  String get swapOutSwap => '교환 요청 중';

  @override
  String get family => '가족';

  @override
  String familyCount(int count) {
    return '$count명';
  }

  @override
  String get familyAdd => '가족 추가';

  @override
  String familyMe(String name) {
    return '$name (나)';
  }

  @override
  String get familyWaiting => '상대방 수락 대기 중';

  @override
  String get familyFooter => '가족의 봉사도 홈에 표시돼요. 계정이 없는 가족이 봉사에 배정되면 알려 드려요.';

  @override
  String familyMoveOutLabel(String name) {
    return '$name 님을 가족에서 빼기';
  }

  @override
  String get familyWithdraw => '취소';

  @override
  String familyWithdrawLabel(String name) {
    return '$name 님에게 보낸 초대 취소';
  }

  @override
  String familyMovedOut(String name) {
    return '$name 님을 가족에서 뺐어요';
  }

  @override
  String familyMoveOutAsk(String name) {
    return '$name 님을 가족에서 뺄까요?';
  }

  @override
  String familyTakeOutLabel(String name, String family) {
    return '$name 님을 $family 님의 가족에서 빼기';
  }

  @override
  String familyTakeOutAsk(String name, String family) {
    return '$name 님을 $family 님의 가족에서 뺄까요?';
  }

  @override
  String familyAsksYou(String name) {
    return '$name 님이 가족으로 추가하려고 해요';
  }

  @override
  String get familyDecline => '거절';

  @override
  String familyDeclineLabel(String name) {
    return '$name 님의 가족 초대 거절';
  }

  @override
  String familyAcceptLabel(String name) {
    return '$name 님의 가족 초대 수락';
  }

  @override
  String get myFamilyServicesTitle => '나와 가족의 다가오는 봉사';

  @override
  String serviceDutyCount(int count) {
    return '$count개';
  }

  @override
  String serviceItemCount(int count) {
    return '$count개';
  }

  @override
  String get servicePartNone => '없음';

  @override
  String get noService => '모임 없음';

  @override
  String get noServiceDay => '이날은 모임 없음';

  @override
  String noServiceAsk(String day) {
    return '$day에 모임이 없나요?';
  }

  @override
  String noServiceTold(int count) {
    return '배정된 $count명에게 알림이 갑니다';
  }

  @override
  String noServiceDone(String day) {
    return '$day 모임 없음';
  }

  @override
  String get restoreService => '모임 되돌리기';

  @override
  String get noServiceReason => '사유';

  @override
  String get noServiceReasonTitle => '모임이 없는 사유';

  @override
  String get noServiceReasonHint => '명절 휴무, 연합 예배…';

  @override
  String noServiceBecause(String reason) {
    return '모임 없음 · $reason';
  }

  @override
  String get moveDay => '다른 날로 변경';

  @override
  String moveDayAsk(String day) {
    return '$day(으)로 변경할까요?';
  }

  @override
  String moveTo(String day) {
    return '$day(으)로 변경';
  }

  @override
  String movedTo(String day) {
    return '$day(으)로 변경됨';
  }

  @override
  String movedFrom(String day) {
    return '$day에서 변경됨';
  }

  @override
  String get moveBack => '원래대로';

  @override
  String movedBack(String day) {
    return '$day(으)로 되돌림';
  }

  @override
  String get dutyOrderChanged => '이날의 순서를 바꿨어요';

  @override
  String get dutyOrderReset => '이날의 순서를 되돌렸어요';

  @override
  String get dutyOrderResetAction => '모임 순서로 되돌리기';

  @override
  String moveDayTaken(String day) {
    return '$day에 이미 모임이 있습니다';
  }

  @override
  String moveDayPaused(String day) {
    return '$day에는 인원 기록이 중지되어 있습니다';
  }

  @override
  String get moveWhich => '어느 모임인가요?';

  @override
  String movedDays(String from, String to) {
    return '$from → $to';
  }

  @override
  String get holdToReorder => '길게 눌러 순서 변경';

  @override
  String dutyLeadName(String service, String duty) {
    return '$service $duty';
  }

  @override
  String canDutyLead(String service, String duty) {
    return '$service의 $duty을(를) 배정하고 명단도 바꿀 수 있음';
  }

  @override
  String dutyLeadsCan(int count, String leads, String service, String duty) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$leads은(는) $service의 $duty을(를) 배정하고 명단도 바꿀 수 있습니다',
    );
    return '$_temp0';
  }

  @override
  String dutyOnceLeads(String service, String duty) {
    return '지정하면 리더가 $service의 $duty을(를) 배정하고 명단도 바꿀 수 있습니다';
  }

  @override
  String dutyLeadsLine(String leads) {
    return '리더: $leads';
  }

  @override
  String ministryLeadsCanEvents(int count, String leads) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$leads은(는) 이 활동들을 추가·수정하고 봉사를 배정할 수 있습니다',
    );
    return '$_temp0';
  }

  @override
  String get ministryOnceLeadsEvents => '지정하면 리더가 이 활동들을 추가·수정하고 봉사를 배정할 수 있습니다';

  @override
  String get addAnotherSmallGroupLead => '리더 한 명 더 지정';

  @override
  String get offering => '헌금 집계';

  @override
  String get offeringSub => '모임별 헌금 총액만 기록하며 개인별로는 기록하지 않습니다';

  @override
  String get offeringSettings => '헌금 설정';

  @override
  String get offeringTypes => '헌금 종류';

  @override
  String get offeringAddType => '종류 추가';

  @override
  String get offeringTypeName => '종류 이름';

  @override
  String get offeringCurrency => '통화';

  @override
  String get offeringWho => '볼 수 있는 사람';

  @override
  String get offeringWhoSub => '관리자와 목회자는 금액을 볼 수 있고, 행정과 재정은 따로 지정합니다';

  @override
  String get offeringOfficeSees => '행정도 금액 보기';

  @override
  String get offeringFinance => '재정';

  @override
  String get offeringNobody => '없음';

  @override
  String get offeringFilled => '입력함';

  @override
  String get offeringUnfilled => '미입력';

  @override
  String get offeringNone => '헌금 없음';

  @override
  String get offeringThisNone => '이번에는 헌금 없음';

  @override
  String get offeringConfirmedBy => '확인한 사람';

  @override
  String get offeringTotal => '합계';

  @override
  String get offeringNoTypes => '먼저 헌금 종류를 설정하세요';

  @override
  String offeringCurrencyName(String code) {
    String _temp0 = intl.Intl.selectLogic(
      code,
      {
        'TWD': '신 타이완 달러',
        'CNY': '위안',
        'USD': '미국 달러',
        'JPY': '일본 엔',
        'KRW': '한국 원',
        'EUR': '유로',
        'BRL': '브라질 헤알',
        'HKD': '홍콩 달러',
        'MYR': '말레이시아 링깃',
        'other': '$code',
      },
    );
    return '$_temp0';
  }

  @override
  String get notifOffering => '헌금 알림';

  @override
  String get notifOfferingSub => '모임 당일과 다음 날 오후 9시까지 아무도 입력하지 않았을 때';

  @override
  String get offeringStats => '통계';

  @override
  String get offeringRow => '헌금';

  @override
  String offeringOf(String name) {
    return '$name 헌금';
  }

  @override
  String get statsAverage => '회당 평균';

  @override
  String get statsNoData => '데이터 없음';

  @override
  String offeringRemindLate(String names, int days) {
    return '$names에는 알리지 않았어요. 보고 담당은 최근 $days일만 입력할 수 있어요';
  }

  @override
  String get offeringFill => '헌금 입력하기';

  @override
  String get offeringExport => '내보내기';

  @override
  String offeringStatsWeeks(int count) {
    return '최근 $count주';
  }

  @override
  String get offeringCsvFile => '헌금.csv';

  @override
  String get offeringCsvDate => '날짜';

  @override
  String get offeringCsvGroup => '모임';

  @override
  String get offeringCsvType => '종류';

  @override
  String get offeringCsvAmount => '금액';

  @override
  String get offeringCsvBy => '입력한 사람';

  @override
  String get offeringStatsMonths => '월별';

  @override
  String get offeringStatsYears => '연도별';

  @override
  String get offeringDeletedService => '삭제된 모임';

  @override
  String offeringTypesFull(int count) {
    return '헌금 종류는 최대 $count개입니다';
  }

  @override
  String get calNationalHolidays => '공휴일';

  @override
  String get calNationalHoliday => '공휴일';

  @override
  String get calFeasts => '이스라엘 절기';

  @override
  String get holidayObserved => '대체 휴일';

  @override
  String feastSunsets(String from, String to) {
    return '$from 일몰 – $to 일몰';
  }

  @override
  String get feastPassover => '유월절';

  @override
  String get feastUnleavenedBread => '무교절';

  @override
  String get feastFirstFruits => '초실절';

  @override
  String get feastPentecost => '오순절';

  @override
  String get feastTrumpets => '나팔절';

  @override
  String get feastAtonement => '속죄일';

  @override
  String get feastTabernacles => '초막절';

  @override
  String get countryOrRegion => '국가 또는 지역';

  @override
  String get countryTW => '대만';

  @override
  String get countryHK => '홍콩';

  @override
  String get countryMO => '마카오';

  @override
  String get countryCN => '중국 본토';

  @override
  String get countrySG => '싱가포르';

  @override
  String get countryMY => '말레이시아';

  @override
  String get countryUS => '미국';

  @override
  String get countryCA => '캐나다';

  @override
  String get countryJP => '일본';

  @override
  String get countryKR => '대한민국';

  @override
  String get countryDE => '독일';

  @override
  String get countryGB => '영국';

  @override
  String get countryAU => '오스트레일리아';

  @override
  String get countryOther => '기타';

  @override
  String get holidaySources => '공휴일: 대만 행정원 인사행정총처(CC BY 4.0), holidays(MIT). 이스라엘 절기: Hebcal(CC BY 4.0).';

  @override
  String dutyRemoveTitle(String name) {
    return '‘$name’ 삭제';
  }

  @override
  String get dutyRemoveAhead => '이후 봉사표에서도 빼기';

  @override
  String get dutyRemoveAheadFooter => '오늘과 그 이전은 그대로예요. 배정된 분께는 알림이 가요';

  @override
  String dutyRemoveKeptFooter(String name) {
    return '이미 짠 봉사표에는 ‘$name’이(가) 남아요';
  }

  @override
  String dutyRemoveFromCount(int count) {
    return '내일부터 $count일';
  }

  @override
  String dutyRemovedFromDays(String name, int count) {
    return '‘$name’을(를) 삭제하고 $count일 봉사표에서도 뺐어요';
  }

  @override
  String get dutyRemoveUndoChanged => '그 뒤에 봉사표가 바뀌어서 되돌리지 않았어요';

  @override
  String get planRemoveDuty => '담당 빼기';

  @override
  String get planRemoveDutyGone => '설정에는 없지만 봉사표에 남은 담당';

  @override
  String planRemoveDutySet(String service) {
    return '$service 담당';
  }

  @override
  String planRemoveDutyDays(int count) {
    return '$count일';
  }

  @override
  String planRemoveDutyTitle(String name) {
    return '‘$name’ 빼기';
  }

  @override
  String get selectAll => '모두 선택';

  @override
  String get selectNone => '모두 해제';

  @override
  String get planRemoveDutyHeader => '내일부터의 봉사표';

  @override
  String get planRemoveDutyFooter => '오늘과 그 이전 봉사표는 그대로예요';

  @override
  String planRemoveDutyFrom(int count) {
    return '$count일에서 빼기';
  }

  @override
  String planRemovedFromDays(int count, String name) {
    return '$count일에서 ‘$name’을(를) 뺐어요';
  }

  @override
  String get planRemoveDutyNone => '내일부터의 봉사표가 아직 없어요';

  @override
  String importDutyRenamed(int count, String from, String to) {
    return '$count일의 ‘$from’을(를) ‘$to’(으)로 바꿨어요';
  }

  @override
  String sharedImages(int count) {
    return '이미지 $count장';
  }

  @override
  String sharedImagesExtra(int max) {
    return '한 번에 $max장까지예요. 나머지는 보내지 않았어요.';
  }

  @override
  String sharedImagesUnreadable(int count) {
    return '열 수 없는 이미지 $count장은 보내지 않았어요';
  }

  @override
  String get sharedFileExtra => '파일은 한 번에 하나만 가져올 수 있어요. 나머지는 보내지 않았어요.';

  @override
  String get sharedImportFor => '어느 예배의 봉사표인가요?';

  @override
  String get sharedImportRead => '인식하기';

  @override
  String get sharedImportSignIn => '로그인하면 방금 공유한 이미지를 가져올 수 있어요';

  @override
  String get sharedImportSignInFile => '로그인하면 방금 공유한 파일을 가져올 수 있어요';

  @override
  String get sharedImportCannot => '봉사를 배정할 수 있는 사람만 봉사표를 가져올 수 있어요. 교회 관리자에게 문의하세요.';

  @override
  String get sharedImportNoChurch => '먼저 교회에 가입해야 봉사표를 가져올 수 있어요. 가입한 뒤 이미지를 다시 공유하세요.';

  @override
  String get sharedImportNoChurchFile => '먼저 교회에 가입해야 봉사표를 가져올 수 있어요. 가입한 뒤 파일을 다시 공유하세요.';

  @override
  String get sharedImportJoin => '교회 가입';

  @override
  String get importDutiesNoMatch => '아직 연결 안 된 담당';

  @override
  String importWhichDuty(String name) {
    return '‘$name’은(는) 어느 담당인가요?';
  }

  @override
  String get importOtherDuties => '다른 담당';

  @override
  String importOnlyTheseDays(String name) {
    return '이 날짜에만 ‘$name’ 추가';
  }

  @override
  String get importOnlyTheseNote => '이 날짜에만 추가';

  @override
  String importDutyAdded(String role, String service) {
    return '‘$role’을(를) $service의 담당에 추가했어요';
  }

  @override
  String get importReplaces => '원래 배정된 사람이 바뀜';

  @override
  String importMatchedCount(int count) {
    return '$count개';
  }

  @override
  String get importAddedStaff => '새 멤버';

  @override
  String get importOnceDetail => '이름만 적고 멤버는 추가하지 않아요';

  @override
  String importConfirmFirst(int count) {
    return '확인할 항목 $count개 남음';
  }

  @override
  String get importPhoto => '사진';

  @override
  String get originalFile => '원본 파일';

  @override
  String get originalFileNoApp => '이 파일을 열 수 있는 앱을 찾을 수 없어요';

  @override
  String get importUnfinished => '가져오기가 아직 안 끝났어요';

  @override
  String get importContinue => '계속';

  @override
  String get importContinueLast => '지난 가져오기 이어서 하기';

  @override
  String importDateRange(String first, String last) {
    return '$first~$last';
  }

  @override
  String importApplyDays(int days) {
    return '$days일 가져오기';
  }

  @override
  String importSkipDuty(String name) {
    return '‘$name’ 가져오지 않기';
  }

  @override
  String importDutySkipped(int count, String name) {
    return '$count일의 ‘$name’은(는) 가져오지 않아요';
  }

  @override
  String get importDutiesSkipped => '가져오지 않는 담당';

  @override
  String importEventsRead(int count) {
    return '일정 $count개를 읽었어요';
  }

  @override
  String importPickName(String name) {
    return '$name 선택';
  }

  @override
  String importPickFor(String from, String to) {
    return '‘$from’에 $to 선택';
  }

  @override
  String importNameChanged(String from, String to) {
    return '‘$from’을(를) ‘$to’(으)로 바꿨어요';
  }

  @override
  String get rosterCopyText => '텍스트 복사';

  @override
  String copyTextTitle(String name) {
    return '$name 봉사표';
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
  String get copyTextNext => '다음';

  @override
  String get copyTextPickDates => '사용자화';

  @override
  String get copyTextButton => '복사';

  @override
  String get copyTextDone => '봉사표를 복사했어요';

  @override
  String get copyTextNoneThisMonth => '이번 달 봉사표가 없어요';

  @override
  String get copyTextNone => '예정된 봉사표가 없어요';

  @override
  String get copyTextNothingPicked => '선택한 날짜가 없어요';

  @override
  String get shareRosterTitle => '봉사표 공유';

  @override
  String get shareRosterImage => '이미지';

  @override
  String get shareRosterText => '텍스트';

  @override
  String get shareRosterTable => '표';

  @override
  String get shareRosterRange => '기간';

  @override
  String shareRosterUntil(String month) {
    return '$month까지';
  }

  @override
  String get shareRosterPasteHint => 'Excel이나 Google 스프레드시트에 붙여 넣을 수 있어요';

  @override
  String get shareRosterSaveCsv => 'CSV로 저장';

  @override
  String get rosterTableDate => '날짜';

  @override
  String get rosterTableWeekday => '요일';

  @override
  String get rosterTableTopic => '주제·특별 순서';

  @override
  String shareRosterFileRange(String from, String to) {
    return '$from~$to';
  }

  @override
  String shareRosterNext(String date) {
    return '다음 · $date';
  }

  @override
  String get shareRosterNext7Days => '앞으로 7일';

  @override
  String shareRosterMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count개월',
    );
    return '$_temp0';
  }

  @override
  String shareRosterPrevMonths(int count) {
    return '이전 $count개월';
  }

  @override
  String shareRosterNextMonths(int count) {
    return '다음 $count개월';
  }

  @override
  String get shareRosterNone => '이 기간의 봉사표가 없어요';

  @override
  String get shareRosterTooMany => '날짜가 너무 많아요. 더 짧은 기간을 선택해 주세요.';

  @override
  String shareRosterShareCount(int count) {
    return '$count장 공유';
  }

  @override
  String rosterImagePart(String range, int part, int count) {
    return '$range ($part/$count)';
  }

  @override
  String rosterImageDates(String from, String to) {
    return '$from~$to';
  }

  @override
  String get shareRosterFullScreen => '전체 화면으로 보기';

  @override
  String get heardFromQuestion => '마르다의 쉼표를 어떻게 알게 되셨나요?';

  @override
  String get heardFromFriend => '지인이나 다른 교회의 소개';

  @override
  String get heardFromChatGroup => 'LINE 또는 WhatsApp 그룹';

  @override
  String get heardFromSearch => 'Google 검색';

  @override
  String heardFromStoreSearch(String store) {
    String _temp0 = intl.Intl.selectLogic(
      store,
      {
        'appStore': 'App Store 검색',
        'googlePlay': 'Google Play 검색',
        'other': 'App Store 또는 Google Play 검색',
      },
    );
    return '$_temp0';
  }

  @override
  String get heardFromOther => '기타';

  @override
  String get heardFromSkip => '건너뛰기';

  @override
  String get adminHeardFrom => '알게 된 경로';

  @override
  String homeWidgetInDays(String days) {
    return '$days일 후';
  }

  @override
  String homeWidgetMoreDuties(String names, String count, String others) {
    String _temp0 = intl.Intl.selectLogic(
      others,
      {
        'other': '',
      },
    );
    return '$names 등 $count개$_temp0';
  }

  @override
  String homeWidgetOtherDuties(String count) {
    return '외 $count개';
  }

  @override
  String get homeWidgetSignedOut => '로그인하고 내 봉사를 확인하세요';

  @override
  String get homeWidgetNoChurch => '앱을 열고 교회에 가입하세요';

  @override
  String get homeWidgetStale => '앱을 열고 봉사 일정을 새로 고치세요';
}
