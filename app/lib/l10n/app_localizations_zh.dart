// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class L10nZh extends L10n {
  L10nZh([String locale = 'zh']) : super(locale);

  @override
  String get appName => '馬大別忙';

  @override
  String get tabHome => '首頁';

  @override
  String get tabRosters => '服事表';

  @override
  String get tabCalendar => '行事曆';

  @override
  String get tabSettings => '設定';

  @override
  String get undo => '復原';

  @override
  String get cancel => '取消';

  @override
  String get save => '儲存';

  @override
  String get done => '完成';

  @override
  String get refresh => '重新整理';

  @override
  String get retry => '再試一次';

  @override
  String get search => '搜尋';

  @override
  String get clear => '清除';

  @override
  String get selected => '已選取';

  @override
  String get close => '關閉';

  @override
  String get add => '新增';

  @override
  String get delete => '刪除';

  @override
  String get edit => '編輯';

  @override
  String get deleted => '已刪除';

  @override
  String deletedName(String name) {
    return '已刪除「$name」';
  }

  @override
  String get loadFailed => '載入失敗，請檢查網路後再試一次';

  @override
  String get saveFailed => '沒有儲存成功，請檢查網路後再試一次';

  @override
  String get noPermission => '你沒有權限做這件事';

  @override
  String get comingSoon => '還在做';

  @override
  String get signInWithGoogle => '使用 Google 登入';

  @override
  String get signInWithApple => '使用 Apple 登入';

  @override
  String get signInWithEmail => '使用電子郵件登入';

  @override
  String get copyPageUrl => '複製連結';

  @override
  String get pageUrlCopied => '已複製連結，貼到 Safari 或 Chrome 開啟';

  @override
  String get openInSafariTitle => '要用網頁版，請改用 Safari 開啟';

  @override
  String get openInChromeTitle => '要用網頁版，請改用 Chrome 開啟';

  @override
  String get openOutsideMenu => '點右上角「⋯」';

  @override
  String get openOutsideChoose => '選「在外部瀏覽器開啟」';

  @override
  String get openOutsideNotFound => '找不到的話';

  @override
  String get openInChrome => '用 Chrome 開啟';

  @override
  String get signInWithEmailHere => '在這裡使用電子郵件登入';

  @override
  String get getAppOnPhone => '手機上請用 App';

  @override
  String get orSignInOnWeb => '或在網頁登入';

  @override
  String get loginTagline => '馬大！馬大！你為許多的事思慮煩擾，\n但是不可少的只有一件；\n馬利亞已經選擇那上好的福分，\n是不能奪去的。';

  @override
  String get loginTaglineSource => '路加福音 10:41–42（和合本）';

  @override
  String loginInvitedTo(String church) {
    return '受邀加入〈$church〉';
  }

  @override
  String getAppInvited(String church) {
    return '邀請你加入〈$church〉';
  }

  @override
  String getAppFrom(String store) {
    return '從 $store 下載';
  }

  @override
  String get getAppThenInvite => '裝好後，再點一次邀請連結';

  @override
  String get getAppThenChurch => '裝好後，再點一次教會網址';

  @override
  String get useWebVersion => '用網頁版';

  @override
  String get email => '電子郵件';

  @override
  String get password => '密碼';

  @override
  String get yourName => '你的名字';

  @override
  String get yourFullName => '姓名';

  @override
  String get yourNameFooter => '顯示在服事表上，建議用全名';

  @override
  String get signIn => '登入';

  @override
  String get register => '註冊';

  @override
  String get createAccount => '註冊新帳號';

  @override
  String get haveAccount => '已經有帳號？登入';

  @override
  String get forgotPassword => '忘記密碼';

  @override
  String resetSent(String email) {
    return '重設密碼的信已寄到 $email';
  }

  @override
  String get errInvalidCredential => '電子郵件或密碼不對';

  @override
  String get errEmailInUse => '這個電子郵件註冊過了，請直接登入或用 Google 登入';

  @override
  String get errWeakPassword => '密碼至少要 6 個字元';

  @override
  String get errInvalidEmail => '電子郵件格式不對';

  @override
  String get errNeedsLink => '這個電子郵件已經有帳號。請用原本的方式登入，登入後會自動連在一起。';

  @override
  String get errTooMany => '嘗試太多次，請稍後再試';

  @override
  String get errLastAdmin => '教會至少要有一位管理員';

  @override
  String get errNetwork => '連不上網路，請檢查後再試一次';

  @override
  String get errUnknown => '發生錯誤，請再試一次';

  @override
  String get nameRequired => '請輸入名字';

  @override
  String get emailRequired => '請輸入電子郵件';

  @override
  String get verifyEmailTitle => '到信箱點驗證連結';

  @override
  String verifyEmailBody(String email) {
    return '驗證信已寄到 $email。點信裡的連結後，回到這裡就會自動繼續。';
  }

  @override
  String get verifyEmailNoMail => '沒收到？看看垃圾郵件，或重寄一次。';

  @override
  String get verifyResend => '重寄驗證信';

  @override
  String get verifyResent => '已重寄';

  @override
  String get welcomeTitle => '加入你的教會';

  @override
  String get welcomeBody => '請教會的管理員給你邀請連結';

  @override
  String signedInWith(String method) {
    return '目前用 $method 登入';
  }

  @override
  String get switchAccount => '使用其他帳號登入';

  @override
  String get createChurch => '建立新教會';

  @override
  String get signOut => '登出';

  @override
  String get churchName => '教會名稱';

  @override
  String get createChurchVerifyFirst => '驗證電子郵件後才能建立教會';

  @override
  String get create => '建立';

  @override
  String get errDuplicateName => '教會裡已經有人叫這個名字';

  @override
  String joinTitle(String church) {
    return '加入〈$church〉';
  }

  @override
  String get join => '加入';

  @override
  String get pasteInviteLink => '貼上邀請連結';

  @override
  String get inviteLinkLabel => '邀請連結';

  @override
  String get pasteContinue => '繼續';

  @override
  String get inviteLinkInName => '這是邀請連結，要加入這間教會嗎？';

  @override
  String get inviteLinkNo => '清除';

  @override
  String get notInviteLink => '這不是邀請連結';

  @override
  String get errNameIsUrl => '教會名稱不能是網址';

  @override
  String joined(String church) {
    return '已加入〈$church〉';
  }

  @override
  String alreadyMember(String church) {
    return '你已經是〈$church〉的同工';
  }

  @override
  String get errInviteInvalid => '找不到這個邀請，請向管理員要新的邀請';

  @override
  String get errInviteExpired => '這個邀請過期了，請向管理員要新的邀請';

  @override
  String get errChurchClosed => '這間教會已停用';

  @override
  String churchSuspendedTitle(String church) {
    return '〈$church〉已停用';
  }

  @override
  String get churchSuspendedBody => '有問題請聯絡教會的管理員';

  @override
  String churchDeletedTitle(String church) {
    return '〈$church〉已刪除';
  }

  @override
  String churchDeletedBody(String date) {
    return '管理員可以在 $date 前還原';
  }

  @override
  String get churchDeletedExpired => '已經超過 30 天，不能再還原了';

  @override
  String get closedJoinOther => '要加入其他教會，點管理員給的邀請連結';

  @override
  String get churchUnavailable => '無法開啟這間教會';

  @override
  String get churchOfflineTitle => '離線中';

  @override
  String get churchOfflineBody => '連上網路就會開啟這間教會';

  @override
  String get restoreChurch => '還原教會';

  @override
  String get churchRestored => '教會已還原';

  @override
  String get switchChurch => '切換教會';

  @override
  String get myServicesTitle => '我接下來的服事';

  @override
  String get noUpcomingServices => '接下來沒有你的服事';

  @override
  String get viewRosters => '看服事表';

  @override
  String get gettingStarted => '開始使用';

  @override
  String get inviteMembers => '邀請同工';

  @override
  String get gettingStartedInviteBody => '建立邀請連結，傳給同工';

  @override
  String get gettingStartedServices => '設定聚會';

  @override
  String get gettingStartedServicesBody => '星期幾、要安排哪些服事';

  @override
  String get nobodyYet => '待定';

  @override
  String get noServicesConfigured => '還沒有設定聚會';

  @override
  String get setUpServices => '設定聚會';

  @override
  String get noRostersAhead => '接下來沒有聚會';

  @override
  String get rostersNobodyArranged => '還沒有安排任何人';

  @override
  String get rostersStartArranging => '開始安排';

  @override
  String get rostersImportPhoto => '匯入服事表';

  @override
  String get today => '今天';

  @override
  String get tomorrow => '明天';

  @override
  String get offlineShowingCached => '離線中，顯示上次的資料';

  @override
  String dutyCount(int count) {
    return '$count 項服事';
  }

  @override
  String get addDuty => '新增服事項目';

  @override
  String get addDutyFirst => '新增項目';

  @override
  String get dutyName => '服事項目名稱';

  @override
  String get removeDuty => '這一天沒有這項服事';

  @override
  String dutyRemoved(String duty) {
    return '已移除$duty';
  }

  @override
  String get swipeToDelete => '左滑刪除';

  @override
  String get holdToMoveSwipeToDelete => '按住拖曳排序，左滑刪除';

  @override
  String get rosterNote => '備註';

  @override
  String get addRosterNote => '新增備註';

  @override
  String get rosterHasNote => '有備註';

  @override
  String get noteAddFile => '附加檔案';

  @override
  String get noteFilesFooter => '最多 5 個檔案，每個 20 MB 以內\n服事過後 30 天自動刪除';

  @override
  String noteFileTooBig(String name) {
    return '「$name」超過 20 MB';
  }

  @override
  String noteFileFailed(String name) {
    return '「$name」沒有上傳成功';
  }

  @override
  String noteRemoveFile(String name) {
    return '移除「$name」';
  }

  @override
  String get noteTooManyFiles => '最多 5 個檔案';

  @override
  String dutyUpdated(String duty) {
    return '已更新$duty';
  }

  @override
  String get pickerServes => '建議';

  @override
  String get pickerOthers => '其他同工';

  @override
  String pickerOthersCount(int count) {
    return '其他同工（$count）';
  }

  @override
  String get pickerEveryone => '所有同工';

  @override
  String get pickerSwapDay => '和別週交換';

  @override
  String get pickerOne => '選一位';

  @override
  String get pickerSeveral => '選多位';

  @override
  String get holdReplacePerson => '換人';

  @override
  String pickerOffList(String duty) {
    return '從$duty名單移除';
  }

  @override
  String get pickerLeaveEmpty => '先空著';

  @override
  String pickerAddStaff(String name) {
    return '新增同工「$name」';
  }

  @override
  String get pickerAddStaffDetail => '之後加入，就接得到排好的服事';

  @override
  String pickerOnce(String name) {
    return '臨時排「$name」';
  }

  @override
  String get pickerSearchHint => '搜尋所有同工';

  @override
  String get pickerSearchHintGroups => '搜尋同工或小組';

  @override
  String get pickerSearchAddHint => '搜尋或新增同工';

  @override
  String get pickerSearchAddHintGroups => '搜尋同工、小組，或新增';

  @override
  String pickerTakeOff(String name, String duty) {
    return '把$name從$duty名單移除';
  }

  @override
  String dutyListRemoved(String duty, String names) {
    return '已從$duty名單移除$names';
  }

  @override
  String get orderSaved => '已更新順序';

  @override
  String get swap => '交換';

  @override
  String swapWith(String duty) {
    return '和誰交換$duty？';
  }

  @override
  String get swapWhich => '交換哪一位？';

  @override
  String get swapNone => '其他日期沒有可以交換的人';

  @override
  String swapped(String a, String b) {
    return '已交換「$a」和「$b」';
  }

  @override
  String moved(String name, String day) {
    return '已把「$name」移到 $day';
  }

  @override
  String get emptySlot => '待定';

  @override
  String removeFromDuty(String duty) {
    return '從$duty移除';
  }

  @override
  String get events => '特別活動';

  @override
  String get eventsUpdated => '已更新特別活動';

  @override
  String get customEvent => '自訂特別活動';

  @override
  String get addEvent => '新增特別活動';

  @override
  String get eventName => '特別活動名稱';

  @override
  String get eventColor => '顏色';

  @override
  String get colorName0 => '紅';

  @override
  String get colorName1 => '橘';

  @override
  String get colorName2 => '黃';

  @override
  String get colorName3 => '綠';

  @override
  String get colorName4 => '藍';

  @override
  String get colorName5 => '紫';

  @override
  String get colorName6 => '青綠';

  @override
  String get colorName7 => '粉紅';

  @override
  String get colorName8 => '黃綠';

  @override
  String get colorName9 => '棕';

  @override
  String get colorNameGrey => '灰';

  @override
  String get eventTheme => '主題';

  @override
  String themeOf(String date) {
    return '$date的主題';
  }

  @override
  String get themeHint => '講題、經文…';

  @override
  String get deleteTheme => '刪除主題';

  @override
  String get themeUpdated => '已更新主題';

  @override
  String get themeDeleted => '已刪除主題';

  @override
  String get name => '名字';

  @override
  String get nameSaved => '已更新名字';

  @override
  String get language => '語言';

  @override
  String get languageSystem => '系統預設';

  @override
  String get churchInfo => '教會資訊';

  @override
  String get manageChurch => '管理教會';

  @override
  String get lineCommunity => 'LINE 社群';

  @override
  String get whatsAppGroup => 'WhatsApp 群組';

  @override
  String get followUs => '追蹤我們';

  @override
  String get members => '同工';

  @override
  String get invites => '邀請';

  @override
  String get notifications => '通知';

  @override
  String get whatsNewTab => '新功能';

  @override
  String get account => '帳號';

  @override
  String get about => '關於馬大別忙';

  @override
  String get deleteAccount => '刪除帳號';

  @override
  String get privacyPolicy => '隱私權政策';

  @override
  String get cookieSettings => 'Cookie 設定';

  @override
  String get shareUsage => '分享使用狀況';

  @override
  String get shareUsageTitle => '要分享使用狀況嗎？';

  @override
  String get shareUsageBody => '同意的話，我們會用 Google Analytics 統計 App 的使用狀況。之後可以在「關於馬大別忙」更改。';

  @override
  String get shareUsageDecline => '不同意';

  @override
  String get shareUsageAgree => '同意';

  @override
  String get termsOfService => '服務條款';

  @override
  String get developer => '開發';

  @override
  String get components => '元件';

  @override
  String get testCrash => '測試當機';

  @override
  String get operatorConsole => '平台後台';

  @override
  String get leaveChurch => '退出教會';

  @override
  String leaveChurchTitle(String church) {
    return '退出〈$church〉？';
  }

  @override
  String get leaveChurchBody => '需要重新邀請才能回來';

  @override
  String get leaveChurchCalendar => '教會的 Google 日曆是你連接的，退出後會中斷連接';

  @override
  String get leave => '退出教會';

  @override
  String leftChurch(String church) {
    return '已退出〈$church〉';
  }

  @override
  String get adminCannotLeave => '要退出教會，先把管理員交給別人';

  @override
  String get churchLogo => '教會 logo';

  @override
  String get uploadLogo => '上傳 logo';

  @override
  String get changeLogo => '更換 logo';

  @override
  String get logoUploaded => '已更新 logo';

  @override
  String get logoTooLarge => '圖片太大了，請選 1 MB 以下的圖片';

  @override
  String get logoNotImage => '請選一張圖片';

  @override
  String memberCount(int count) {
    return '$count 位同工';
  }

  @override
  String get membersOnlyYou => '還沒有其他同工';

  @override
  String get deleteChurch => '刪除教會';

  @override
  String deleteChurchTitle(String church) {
    return '刪除〈$church〉？';
  }

  @override
  String get deleteChurchBody => '所有同工都看不到這間教會。30 天內可以還原，之後資料會永久刪除。';

  @override
  String get roleAdmin => '管理員';

  @override
  String get role => '身分';

  @override
  String get identityOffice => '行政';

  @override
  String get identityPastor => '牧者';

  @override
  String identityLeadOf(String group) {
    return '$group 負責人';
  }

  @override
  String get identityLead => '負責人';

  @override
  String get identityServiceLead => '聚會負責人';

  @override
  String get canAdmin => '什麼都能管';

  @override
  String get canOffice => '排所有服事表、改所有活動和同工，不能給身分、改設定';

  @override
  String canServiceLead(String service) {
    return '排$service的服事表、加入和移出它的同工';
  }

  @override
  String get canPastor => '排負責聚會的服事表、加入和移出同工，看這些聚會的人數';

  @override
  String canMinistryLead(String ministry) {
    return '管$ministry的活動，排它們的服事';
  }

  @override
  String get addIdentity => '新增身分';

  @override
  String pastorRemoved(String name, String service) {
    return '已把$name移出$service的負責人';
  }

  @override
  String pastorAddedBack(String name, String service) {
    return '已把$name加回$service的負責人';
  }

  @override
  String get notifRosterOversightLed => '負責聚會的服事表異動';

  @override
  String identityRemoved(String identity) {
    return '已移除「$identity」';
  }

  @override
  String identityAdded(String identity) {
    return '已加上「$identity」';
  }

  @override
  String get wholeChurch => '全教會';

  @override
  String get groupsTitle => '聚會與事工';

  @override
  String get groupsSub => '服事項目、負責人、同工';

  @override
  String get ministries => '事工';

  @override
  String get addMinistry => '新增事工';

  @override
  String get ministriesFooter => '時間不固定、在行事曆上排活動的，例如多媒體、佈置。';

  @override
  String get ministriesFooterReorder => '時間不固定、在行事曆上排活動的，例如多媒體、佈置。按住拖曳排序。';

  @override
  String get ministryName => '事工名稱';

  @override
  String get dutyOthers => '其他人';

  @override
  String get dutyTakesMany => '多人服事';

  @override
  String get deleteMinistry => '刪除事工';

  @override
  String ministryDeleted(String name) {
    return '已刪除「$name」';
  }

  @override
  String get leads => '負責人';

  @override
  String get noLeads => '還沒有負責人';

  @override
  String get assignLead => '指派負責人';

  @override
  String get groupStaff => '同工';

  @override
  String groupStaffTitle(String group) {
    return '$group的同工';
  }

  @override
  String groupStaffCount(int count) {
    return '$count 人';
  }

  @override
  String get noGroupStaff => '還沒有同工';

  @override
  String removeFromGroup(String group) {
    return '移出$group';
  }

  @override
  String addedToGroup(String name, String group) {
    return '已把$name加為$group同工';
  }

  @override
  String removedFromGroup(String name, String group) {
    return '已把$name移出$group';
  }

  @override
  String get myGroups => '我負責的';

  @override
  String get eventGroup => '屬於';

  @override
  String eventOfGroup(String group) {
    return '$group的活動';
  }

  @override
  String get calFilter => '顯示與篩選';

  @override
  String get calFilterMine => '跟我有關的';

  @override
  String get calFilterAll => '全部';

  @override
  String calFilterSummary(String name, int count, int others) {
    String _temp0 = intl.Intl.pluralLogic(
      others,
      locale: localeName,
      other: '',
    );
    return '$name 等 $count 個$_temp0';
  }

  @override
  String calFilterColorChanged(String name, String color) {
    return '$name改成$color';
  }

  @override
  String calFilterSmallGroups(int count) {
    return '含 $count 個小組';
  }

  @override
  String get removeShort => '移除';

  @override
  String removeIdentityLabel(String identity) {
    return '移除「$identity」';
  }

  @override
  String get moveOutShort => '移出';

  @override
  String removeFromGroupLabel(String name, String group) {
    return '把$name移出$group';
  }

  @override
  String get addGroupStaff => '加入同工';

  @override
  String get zones => '聚會與服事';

  @override
  String get removeMember => '移除同工';

  @override
  String removeMemberTitle(String name) {
    return '移除「$name」？';
  }

  @override
  String removeConnectorBody(String name) {
    return 'Google 日曆是$name連接的，移除後會中斷連接。要繼續同步，請先改由你連接。';
  }

  @override
  String get removeAndDisconnect => '移除並中斷連接';

  @override
  String memberRemoved(String name) {
    return '已移除「$name」';
  }

  @override
  String get memberSaved => '已儲存';

  @override
  String get searchMembers => '搜尋同工';

  @override
  String get noMembersFound => '找不到這位同工';

  @override
  String get you => '你';

  @override
  String get inviteCreate => '建立邀請連結';

  @override
  String get inviteLinks => '邀請連結';

  @override
  String get inviteChurchOnly => '只加入教會';

  @override
  String get inviteCopy => '複製連結';

  @override
  String get inviteCopied => '已複製邀請連結';

  @override
  String get copyByHand => '沒辦法自動複製，請選取下面的文字自己複製';

  @override
  String get inviteShare => '分享';

  @override
  String get inviteRevoke => '停用';

  @override
  String get inviteRevoked => '已停用，這個連結不能再用來加入';

  @override
  String inviteExpiresOn(String date) {
    return '$date 到期';
  }

  @override
  String get inviteNone => '還沒有邀請連結';

  @override
  String inviteMessage(String church, String link) {
    return '邀請你加入〈$church〉\n$link';
  }

  @override
  String get servicesTitle => '聚會';

  @override
  String get serviceAdd => '新增聚會';

  @override
  String get deleteService => '刪除聚會';

  @override
  String deleteServiceTitle(String name) {
    return '刪除「$name」？';
  }

  @override
  String deleteServiceArranged(int count) {
    return '已經排好的 $count 天服事表會一起刪除';
  }

  @override
  String get serviceName => '聚會名稱';

  @override
  String get weekday => '星期';

  @override
  String dutyPeopleCount(int count) {
    return '$count 人';
  }

  @override
  String get templateDuties => '服事項目';

  @override
  String get commonEvents => '常用特別活動';

  @override
  String get rename => '重新命名';

  @override
  String get remove => '移除';

  @override
  String get saved => '已儲存';

  @override
  String get weekday1 => '週一';

  @override
  String get weekday2 => '週二';

  @override
  String get weekday3 => '週三';

  @override
  String get weekday4 => '週四';

  @override
  String get weekday5 => '週五';

  @override
  String get weekday6 => '週六';

  @override
  String get weekday7 => '週日';

  @override
  String weekdayRange(String from, String to) {
    return '$from到$to';
  }

  @override
  String get deleteAccountTitle => '刪除你的帳號？';

  @override
  String get deleteAccountBody => '你會退出所有教會，帳號與個人資料會刪除且無法復原。服事表上的名字會保留。';

  @override
  String deleteAccountCalendar(String church) {
    return '〈$church〉的 Google 日曆是你連接的，刪除帳號後會中斷連接';
  }

  @override
  String deleteAccountLastAdmin(String churches) {
    return '你是〈$churches〉唯一的管理員，請先把管理員交給別的同工';
  }

  @override
  String deleteAccountChurchesToo(String churches, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '〈$churches〉只有你一個人，會跟帳號一起刪除。',
    );
    return '$_temp0';
  }

  @override
  String get goToMembers => '前往同工';

  @override
  String get accountDeleted => '帳號已刪除';

  @override
  String get adminSearchHint => '教會名稱或 ID';

  @override
  String get adminNoChurches => '找不到教會';

  @override
  String adminChurchCount(int count) {
    return '共 $count 間';
  }

  @override
  String get adminShowMore => '顯示更多';

  @override
  String get adminStats => '統計';

  @override
  String get adminChurches => '教會';

  @override
  String get adminRename => '重新命名';

  @override
  String get adminMakeAdmin => '設為管理員';

  @override
  String get adminRevokeAdmin => '取消管理員';

  @override
  String adminRevokedAdmin(String name) {
    return '已取消「$name」的管理員';
  }

  @override
  String adminMadeAdmin(String name) {
    return '已把「$name」設為管理員';
  }

  @override
  String get adminSuspend => '停用教會';

  @override
  String get adminReopen => '恢復教會';

  @override
  String adminSuspendTitle(String church) {
    return '停用〈$church〉？';
  }

  @override
  String get adminSuspendBody => '所有同工會立刻看到停用畫面';

  @override
  String get statusActive => '使用中';

  @override
  String get statusSuspended => '已停用';

  @override
  String get statusDeleted => '已刪除';

  @override
  String get statsUsers => '帳號';

  @override
  String get statsChurches => '教會';

  @override
  String get statsMembers => '成員';

  @override
  String get statsActiveUsers => '7 天內開啟過的人';

  @override
  String get statsChurchesEditing => '7 天內改過服事表的教會';

  @override
  String get statsNone => '還沒有統計資料';

  @override
  String get statsMoreInConsole => '行為與錯誤細節在 Firebase console';

  @override
  String get notifReminder => '服事提醒';

  @override
  String get notifReminderWeeklySub => '每週一，列出這週的服事';

  @override
  String notifReminderDayBeforeSub(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '服事前 $days 天提醒你',
      one: '服事前一天提醒你',
    );
    return '$_temp0';
  }

  @override
  String notifReminderBothSub(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '每週一，和服事前 $days 天',
      one: '每週一，和服事前一天',
    );
    return '$_temp0';
  }

  @override
  String get notifReminderWeekly => '每週一';

  @override
  String get notifReminderDaysLead => '服事前';

  @override
  String notifReminderDaysTrail(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '天',
    );
    return '$_temp0';
  }

  @override
  String notifReminderTimeFooter(int first, int last) {
    return '可以兩個都選。天數 $first 到 $last';
  }

  @override
  String get notifReminderHour => '提醒時間';

  @override
  String hourMorning(int hour) {
    return '早上 $hour 點';
  }

  @override
  String get hourMidnight => '凌晨 12 點';

  @override
  String hourDawn(int hour) {
    return '凌晨 $hour 點';
  }

  @override
  String get hourNoon => '中午 12 點';

  @override
  String hourAfternoon(int hour) {
    return '下午 $hour 點';
  }

  @override
  String hourEvening(int hour) {
    return '晚上 $hour 點';
  }

  @override
  String get notifRosterChange => '服事表異動';

  @override
  String get notifRosterOversight => '每個聚會的服事表異動';

  @override
  String get notifRosterChangeSub => '你被排進或移出服事時';

  @override
  String get notifMemberJoined => '同工加入';

  @override
  String get notifMemberJoinedSub => '有人用邀請加入教會時';

  @override
  String get notifMemberLeft => '同工退出';

  @override
  String get notifMemberLeftSub => '有人退出教會時';

  @override
  String get notifThisChurch => '這間教會的通知';

  @override
  String get notifPermissionOff => '通知被關掉了，請到系統設定開啟';

  @override
  String get notifEnable => '開啟通知';

  @override
  String get notifAskTitle => '被排到服事時通知你';

  @override
  String get notifAskBody => '服事表有變動時也會通知，每週一晚上提醒這週的服事';

  @override
  String get notifNextTitle => '每次服事前提醒你';

  @override
  String notifNextBody(String date) {
    return '服事表有變動也會通知。你下次服事是$date';
  }

  @override
  String get notifNextBodyToday => '服事表有變動也會通知。你下次服事是今天';

  @override
  String get notifSeenByArrangers => '排服事的人看得到你有沒有開啟通知';

  @override
  String notifRosterSeenByArrangers(String kind) {
    return '排服事的人看得到你有沒有開啟「$kind」通知';
  }

  @override
  String get notifAskLater => '稍後再說';

  @override
  String get notifCardHide => '不再顯示';

  @override
  String get notifOpenSettings => '到系統設定開啟通知';

  @override
  String get notifNotAllowed => '通知還沒開。跳出詢問時，請點「允許」。';

  @override
  String get notifRegisterFailed => '通知還沒設定好，下次開啟 App 會再試';

  @override
  String get notifTroubleTitle => '通知還沒開好';

  @override
  String get notifTroubleRetry => '再試一次';

  @override
  String get notifTroubleOther => '這支手機目前沒辦法開啟通知，更新 App 後再試看看';

  @override
  String get pushView => '查看';

  @override
  String nameTaken(String name) {
    return '教會裡已經有人叫「$name」';
  }

  @override
  String get staffDuties => '服事項目';

  @override
  String get joinService => '加入聚會';

  @override
  String leaveService(String service) {
    return '移出$service';
  }

  @override
  String get noneChosen => '無';

  @override
  String zoneSwitch(String service) {
    return '$service的同工';
  }

  @override
  String zoneLeft(String service) {
    return '不再是$service的同工';
  }

  @override
  String renameNoAccount(String name) {
    return '$name是沒有帳號的同工';
  }

  @override
  String get eventRosterGone => '找不到這個活動的服事表';

  @override
  String get eventRoster => '服事表';

  @override
  String eventRosterPeople(int count) {
    return '$count 人';
  }

  @override
  String get arrangeEventRoster => '安排服事';

  @override
  String get eventNameFirst => '請先輸入名稱';

  @override
  String get eventRosterEmpty => '還沒有服事項目';

  @override
  String get addEventStaff => '加入同工';

  @override
  String get copyDuties => '沿用其他活動';

  @override
  String get copyDutiesHeader => '沿用哪一場的服事項目';

  @override
  String get copyDutiesNone => '還沒有其他活動的服事表';

  @override
  String dutiesCopied(int count) {
    return '已加入 $count 個服事項目';
  }

  @override
  String get noZoneYet => '你還沒加入任何聚會，請找管理員設定';

  @override
  String welcomeWaitTitle(String church) {
    return '歡迎加入〈$church〉';
  }

  @override
  String get welcomeWaitBody => '管理員把你加進聚會後，就看得到服事表了。';

  @override
  String get waitsForZone => '還沒加入任何聚會';

  @override
  String waitingForZone(int count) {
    return '$count 位同工還沒加入任何聚會';
  }

  @override
  String get inviteZones => '加入後成為這些聚會的同工';

  @override
  String get inviteZonesFooter => '沒選的話，對方加入後看不到服事表，要等你把他加進聚會。';

  @override
  String get photoImport => '匯入服事表';

  @override
  String get photoImportAction => '匯入服事表';

  @override
  String get photoIntro => 'AI 自動辨識照片、PDF、Word、Excel';

  @override
  String photoRemaining(int count) {
    return '這個月還剩 $count 次・每月 1 日重算';
  }

  @override
  String get photoTake => '拍照';

  @override
  String get photoPick => '選擇照片';

  @override
  String get photoPickFile => '選擇檔案';

  @override
  String get filePdfTooLarge => 'PDF 超過 20 MB，請改用截圖';

  @override
  String get fileOfficeTooLarge => 'Word、Excel 超過 10 MB，請另存成 PDF';

  @override
  String get fileTooMuch => '檔案內容太多，請只留服事表再試';

  @override
  String get fileTooManyPages => '檔案超過 10 頁，請只留服事表那幾頁';

  @override
  String get fileLocked => '檔案有密碼，請移除密碼或改用截圖';

  @override
  String get fileUnreadable => '檔案打不開，請換一個或改用截圖';

  @override
  String get fileFailed => '辨識失敗，請改用清楚的截圖再試';

  @override
  String get fileOfficeUnavailable => '現在讀不了 Word、Excel，請另存成 PDF 再試';

  @override
  String photoRecognizing(String elapsed) {
    return '辨識中・已過 $elapsed';
  }

  @override
  String get photoRecognizingHint => '通常要 1 分鐘左右';

  @override
  String photoStillRecognizing(String elapsed) {
    return '還在辨識・已過 $elapsed';
  }

  @override
  String get photoStillRecognizingHint => '比平常久一點，再等一下';

  @override
  String photoChurchLimit(int limit) {
    return '這個月的 $limit 次用完了，下個月 1 日恢復';
  }

  @override
  String get photoPlatformOff => 'AI 辨識這個月暫停，下個月恢復';

  @override
  String get photoTooLarge => '照片太大，請裁到只剩表格再試';

  @override
  String get photoFailed => '辨識失敗，請換一張清楚一點的照片再試';

  @override
  String get photoUnavailable => 'AI 辨識暫時不能用，請稍後再試';

  @override
  String get importPreview => '預覽';

  @override
  String importFixFirst(int count) {
    return '還有 $count 處要修';
  }

  @override
  String get importNoDay => '看不出是哪一天';

  @override
  String importWhoIs(String name) {
    return '「$name」是誰';
  }

  @override
  String get importAddAllStaff => '找不到的都新增成同工';

  @override
  String importApplied(int count) {
    return '已匯入 $count 天';
  }

  @override
  String importEventsHeader(int count) {
    return '活動　已選 $count 個';
  }

  @override
  String get importEventOnCalendar => '行事曆已有';

  @override
  String get importEventNoDate => '沒有讀到日期';

  @override
  String get importSkipEvent => '不匯入這個活動';

  @override
  String importApplyBoth(int days, int events) {
    return '匯入 $days 天、$events 個活動';
  }

  @override
  String importApplyEvents(int events) {
    return '匯入 $events 個活動';
  }

  @override
  String importAppliedBoth(int days, int events) {
    return '已匯入 $days 天、$events 個活動';
  }

  @override
  String importAppliedEvents(int events) {
    return '已匯入 $events 個活動';
  }

  @override
  String importEventsFailed(String names) {
    return '沒有匯入：$names';
  }

  @override
  String get importNothing => '服事表裡沒有讀到之後的日期';

  @override
  String get importNotInList => '名單裡沒有這些人（照原文寫入，沒有連到帳號）';

  @override
  String importNear(String names) {
    return '名單裡有很像的：$names';
  }

  @override
  String get importAmbiguous => '不確定是哪一位（沒有連到帳號）';

  @override
  String get importUnknownDuties => '這個聚會沒有這些服事項目';

  @override
  String get importPastDays => '已經過去的日期，沒有匯入';

  @override
  String get importBadRows => '讀不懂的資料';

  @override
  String get jsonHint => '把 AI 的回覆整段貼在這裡';

  @override
  String get next2 => '預覽';

  @override
  String get calConnect => '連接 Google 日曆';

  @override
  String get calReconnect => '重新連接';

  @override
  String get calNeedsReconnectStaff => '行事曆暫時讀不到，請管理員重新連接';

  @override
  String get calPickCalendar => '選擇要用的日曆';

  @override
  String get calDisconnect => '中斷連接';

  @override
  String get calDisconnectTitle => '中斷 Google 日曆連接？';

  @override
  String get calDisconnectBody => '在 App 新增的和排了服事的活動會留著，其他 Google 日曆的活動不再顯示';

  @override
  String get calConnectNote => '只會讀寫你選的那個日曆';

  @override
  String get calConnectScopes => 'Google 授權畫面的每一項都要勾選';

  @override
  String get calConnectNoteCard => '教會已經在用的話，可以接過來';

  @override
  String get calReconnectGoogle => '重新連接 Google 日曆';

  @override
  String get calReconnectNote => '授權失效了，連接後會自動同步';

  @override
  String get calConnectorLeft => '原本連接的人已經不是管理員';

  @override
  String get calConnectorOut => '原本連接的人已離開教會';

  @override
  String get calConnectorWithdrew => '原本連接的人自己中斷了';

  @override
  String get calTakeOver => '改由我連接';

  @override
  String get calTakeOverTitle => '改由你連接 Google 日曆';

  @override
  String calTakeOverAccountNote(String calendar) {
    return '用其他帳號的話，先在 Google 日曆把「$calendar」共用給那個帳號，權限選「變更活動及查看活動詳細資料」';
  }

  @override
  String calTakeOverNote(String calendar) {
    return '只會讀寫「$calendar」';
  }

  @override
  String calTakeOverReadonly(String calendar) {
    return '這個帳號不能編輯「$calendar」';
  }

  @override
  String get calStillSyncing => '日曆仍照常同步';

  @override
  String get calOtherAccount => '使用其他帳號';

  @override
  String get calTakenOver => 'Google 日曆已改由你連接';

  @override
  String calConnectedBy(String name) {
    return '由「$name」連接';
  }

  @override
  String get calConnectedByYou => '由你連接';

  @override
  String get calNotAdminNote => '你已經不是管理員，教會的日曆仍用這個帳號同步';

  @override
  String get calPickNote => '選好後，活動會和 Google 日曆同步';

  @override
  String get calStepAccount => '用教會的 Google 帳號登入';

  @override
  String get calStepPermissions => '權限每一項都勾選';

  @override
  String get calStepCalendar => '選教會用的日曆';

  @override
  String get calStepCalendarNote => '不要選個人的日曆，活動同工都看得到';

  @override
  String get calGoToGoogle => '前往 Google 登入';

  @override
  String get calNotConnectedYet => 'Google 日曆還沒連接好';

  @override
  String get calTryAgain => '再試一次';

  @override
  String get calConnectLater => '稍後再說';

  @override
  String get googleCalendar => 'Google 日曆';

  @override
  String get calPrimary => '帳號的主要日曆';

  @override
  String get calPickFooter => '同工看得到這個日曆的所有活動';

  @override
  String get calPrimaryTitle => '要用帳號的主要日曆嗎？';

  @override
  String get calPrimaryBody => '同工看得到裡面的所有活動，包括私人行程';

  @override
  String get calPrimaryUse => '使用';

  @override
  String get calNoEvents => '這個月沒有活動';

  @override
  String calNoEventsFiltered(String filter) {
    return '這個月沒有「$filter」的活動';
  }

  @override
  String get calShowAllEvents => '顯示全部活動';

  @override
  String get calNoEventsMine => '這個月沒有跟我有關的活動';

  @override
  String get calNoEventsThatDay => '這天沒有活動';

  @override
  String get calAllDay => '全天';

  @override
  String get calGoogleOnly => '這個活動要到 Google 日曆修改';

  @override
  String get calNewEvent => '新增活動';

  @override
  String get calNewEventGroup => '新增到哪個群組？';

  @override
  String get calEditEvent => '編輯活動';

  @override
  String get calTitle => '活動名稱';

  @override
  String get calLocation => '地點';

  @override
  String get calStart => '開始';

  @override
  String get calEnd => '結束';

  @override
  String get calDelete => '刪除活動';

  @override
  String calDeleted(String title) {
    return '已刪除「$title」';
  }

  @override
  String get calOutOfDate => '沒有成功，行事曆剛有變動，請確認後再試一次';

  @override
  String get calSaved => '已儲存活動';

  @override
  String get calRecurThis => '這項活動';

  @override
  String get calRecurFollowing => '這項活動和後續活動';

  @override
  String get calRecurAll => '所有活動';

  @override
  String get calRecurDeleteThis => '刪除這項活動';

  @override
  String get calRecurDeleteFollowing => '刪除這項活動和後續活動';

  @override
  String get calRecurDeleteAll => '刪除所有活動';

  @override
  String get calRecurSaveTitle => '儲存重複活動';

  @override
  String get calRecurDeleteTitle => '刪除重複活動';

  @override
  String get calPrevMonth => '上個月';

  @override
  String get calNextMonth => '下個月';

  @override
  String get prevMeetingDay => '上一次聚會';

  @override
  String get nextMeetingDay => '下一次聚會';

  @override
  String get calMonthAndList => '月曆和列表';

  @override
  String get calHideMonth => '只看列表';

  @override
  String get calPickMonth => '選月份';

  @override
  String get calThisMonth => '這個月';

  @override
  String get calendarSetting => '行事曆';

  @override
  String get support => '支持馬大別忙';

  @override
  String get supportVerse => '乃要均平，就是要你們的富餘，現在可以補他們的不足，使他們的富餘，將來也可以補你們的不足，這就均平了。如經上所記：多收的也沒有餘；少收的也沒有缺。';

  @override
  String get supportVerseSource => '哥林多後書 8:14–15（和合本）';

  @override
  String get supportInvite => '讓每間教會都能免費使用，有餘力的話，歡迎一起分擔雲端費用。';

  @override
  String get supportTips => '一次性支持';

  @override
  String get supportMonthly => '每月支持';

  @override
  String supportPerMonth(String price) {
    return '$price／月';
  }

  @override
  String get supportRestore => '回復購買項目';

  @override
  String get supportRate => '評分支持我們';

  @override
  String supportMonthlyTerms(String store) {
    return '每月自動續訂，可以隨時到 $store 的訂閱設定取消';
  }

  @override
  String get manageSubscription => '管理訂閱';

  @override
  String get supportThanks => '謝謝你的支持';

  @override
  String get supportThanksBody => '你的支持會用來分擔馬大別忙的雲端費用';

  @override
  String get supportPending => '付款處理中';

  @override
  String get supportFailed => '沒有完成付款，沒有扣款';

  @override
  String get supportUnavailable => '現在無法連上商店，請稍後再試';

  @override
  String get supportComingSoon => 'App 內支持即將開放';

  @override
  String get supporterBadge => '支持者';

  @override
  String get appIcon => 'App 圖示';

  @override
  String get appIconSupporterOnly => '每月支持者可以換 App 圖示';

  @override
  String supportMonthlyTermsAndIcons(String store) {
    return '每月支持者可以換 App 圖示。每月自動續訂，可以隨時到 $store 的訂閱設定取消。';
  }

  @override
  String get appIconDefault => '預設';

  @override
  String get appIconGreen => '綠';

  @override
  String get appIconPurple => '紫';

  @override
  String get appIconNight => '夜';

  @override
  String get goHome => '回首頁';

  @override
  String get churchNotFound => '找不到這間教會';

  @override
  String get churchEntryNotMember => '請向管理員要邀請連結';

  @override
  String get churchUrlCopy => '複製教會網址';

  @override
  String get addToHome => '加入主畫面';

  @override
  String get addToHomeIosNote => '換了名稱或 logo 後，iPhone 上的圖示要刪掉再重新加入';

  @override
  String get addToHomeLater => '稍後再說';

  @override
  String addToHomeDone(String name) {
    return '已加入，之後點手機上的「$name」圖示開啟';
  }

  @override
  String get addToHomeIntro => '下次點主畫面的圖示，就能開啟服事表';

  @override
  String addToHomeBrowserGuide(String device, String browser) {
    return '$device · $browser 教學';
  }

  @override
  String get addToHomeChooseBrowser => '畫面不一樣？';

  @override
  String get addToHomeChooseGuide => '選擇要看的教學';

  @override
  String get addToHomeSafariLayoutTitle => 'Safari 畫面';

  @override
  String get addToHomeSafariLayoutHint => '照工具列上的按鈕選';

  @override
  String get addToHomeSafariMoreChoice => '我看到「⋯」';

  @override
  String get addToHomeSafariShareChoice => '我看到分享圖示';

  @override
  String get addToHomeSafariMoreShare => '點「⋯」，再選「分享」';

  @override
  String get addToHomeSafariDirectShareHint => '網址列在上或下都可以，請找「方框向上箭頭」';

  @override
  String get addToHomeInApp => 'App 內建瀏覽器';

  @override
  String get addToHomeOtherBrowser => '其他瀏覽器';

  @override
  String get addToHomeScreenshotNote => '請點瀏覽器上圈出的按鈕';

  @override
  String get addToHomeAddressBar => '網址列';

  @override
  String get addToHomeChromeShare => '點網址列旁的分享圖示';

  @override
  String get addToHomeChromeShareHint => '不是「⋯」選單，也不是「分享 Chrome」';

  @override
  String get addToHomeChromeScroll => '看不到時，先把分享面板展開，再往下滑';

  @override
  String get addToHomeSafariShare => '點 Safari 的分享圖示';

  @override
  String get addToHomeFirefoxShare => '點網址列的分享圖示';

  @override
  String get addToHomeIpadMore => 'iPad 沒看到這個選項時，先點分享面板中的「更多」';

  @override
  String get addToHomeSelectAdd => '點「加入主畫面」';

  @override
  String get addToHomeShareMore => '只看到一排圖示時，先點「檢視較多」；舊版要往下滑';

  @override
  String get addToHomeIosConfirm => '有網頁 App 開關時保持開啟，最後點右上角的「加入」或「新增」';

  @override
  String get addToHomeOpenTitle => '回主畫面，點新圖示開啟';

  @override
  String addToHomeMenu(String browser) {
    return '點 $browser 的選單';
  }

  @override
  String get addToHomeChromeInstall => '安裝並建立捷徑 → 安裝';

  @override
  String get addToHomeChromeInstallHint => '舊版可能叫「加到主畫面」或「安裝應用程式」。請選「安裝」，不是「建立捷徑」。';

  @override
  String get addToHomeFirefoxInstallHint => '再照手機的提示新增；只有「新增至主畫面」時，可能只會建立瀏覽器捷徑';

  @override
  String get addToHomeTrouble => '找不到「加入主畫面」？';

  @override
  String get addToHomeSafariTrouble => '先把分享面板往上拉，查看下方的動作；仍找不到時，點最下方「編輯動作」查看';

  @override
  String addToHomeExternalTitle(String browser) {
    return '先用 $browser 開啟';
  }

  @override
  String addToHomeExternalHint(String browser) {
    return '複製教會網址，再貼到 $browser 的網址列，開啟後繼續教學';
  }

  @override
  String get addToHomeEmbeddedHint => '你正在 App 裡看網頁，請先換到手機的瀏覽器';

  @override
  String get addToHomeUnknownHint => '改用下面的方式';

  @override
  String addToHomeCopiedForBrowser(String browser) {
    return '已複製，請開啟 $browser，貼到網址列';
  }

  @override
  String get addToHomePhoneOnly => '請用手機開啟教會網址，再加入主畫面';

  @override
  String get addToHomeNotificationsAfter => '從主畫面進入後，在「設定」開啟通知，就收得到服事通知';

  @override
  String get addToHomeIosShare => '分享';

  @override
  String get addToHomeIosAdd => '加入';

  @override
  String addToHomeIosOpen(String name) {
    return '點手機上的「$name」圖示開啟，再登入一次';
  }

  @override
  String get addToHomeAndroidAdd => '加到主畫面';

  @override
  String get addToHomeAndroidInstall => '安裝';

  @override
  String addToHomeAndroidOpen(String name) {
    return '點手機上的「$name」圖示開啟';
  }

  @override
  String get addToHomeCardBody => '一點就開啟，也收得到服事通知';

  @override
  String get addToHomeCardHide => '不再顯示';

  @override
  String get notifNeedsHomeScreen => '先加入主畫面，才收得到通知';

  @override
  String get churchLink => '首頁連結';

  @override
  String get churchLinkNone => '未設定';

  @override
  String get churchLinkTitle => '標題';

  @override
  String get churchLinkBody => '敘述（選填）';

  @override
  String get churchLinkUrl => '連結';

  @override
  String get churchLinkNeedsTitle => '請輸入標題';

  @override
  String get churchLinkNeedsHttps => '請輸入 https:// 開頭的連結';

  @override
  String get churchLinkRemove => '移除首頁連結';

  @override
  String get churchLinkRemoved => '已移除首頁連結';

  @override
  String get churchLinkOpens => '用瀏覽器開啟';

  @override
  String get linkSource => '每天自動換內容（選填）';

  @override
  String get linkSourceUrl => '內容網址（JSON）';

  @override
  String get linkFetchTime => '每天更新時間';

  @override
  String get linkSourceFooter => '每天在設定的時間換成當天的內容。';

  @override
  String get linkSourceFormat => '格式說明';

  @override
  String linkSourceUpdated(String time) {
    return '上次更新：$time';
  }

  @override
  String linkSourceFailed(String reason) {
    return '上次沒有抓到：$reason';
  }

  @override
  String linkSourceFetched(String title) {
    return '已儲存，抓到「$title」';
  }

  @override
  String get linkErrTimeout => '對方網站 30 秒內沒有回應';

  @override
  String get linkErrTooLarge => '內容超過 64 KB';

  @override
  String get linkErrBadFormat => '內容不是完整的 date、title、body、link JSON';

  @override
  String get linkErrNotHttps => '網址或轉址不是 https';

  @override
  String linkErrHttp(String status) {
    return '對方網站回應錯誤（$status）';
  }

  @override
  String get linkErrNetwork => '連不上對方網站';

  @override
  String get linkErrUnknown => '原因不明，請再試一次';

  @override
  String get webhook => '串接其他系統';

  @override
  String get webhookRowSub => '例如把異動轉到 LINE 群組';

  @override
  String get webhookUrl => 'Webhook 網址';

  @override
  String get webhookNeedsHttps => '請輸入 https:// 開頭的網址';

  @override
  String get webhookCalendar => '行事曆異動';

  @override
  String get webhookCalendarHint => '新增、修改、刪除活動';

  @override
  String get webhookRoster => '服事表異動';

  @override
  String get webhookRosterHint => '幾分鐘內的異動合併成一則';

  @override
  String get webhookWhichEvents => '哪些活動';

  @override
  String get webhookWhichEventsAll => '全部';

  @override
  String get webhookEventsAll => '全部活動';

  @override
  String webhookWhichEventsCount(int count) {
    return '$count 項';
  }

  @override
  String get webhookWeekly => '每週服事表';

  @override
  String get webhookWeeklyOff => '未開啟';

  @override
  String get webhookWeeklyFooter => '每週把接下來 7 天的服事表送到 Webhook 網址';

  @override
  String get webhookWeeklySendNow => '立即傳送';

  @override
  String get webhookWeeklySendNowFooter => '現在送一次接下來 7 天的服事表，每週的照常送';

  @override
  String get webhookWeeklySendBusy => '已經在送了，等一下再按';

  @override
  String get webhookWeeklyDay => '哪一天';

  @override
  String webhookWeeklyWeekday(String weekday) {
    return '$weekday';
  }

  @override
  String webhookWeeklyWhen(String day, String hour) {
    return '$day $hour';
  }

  @override
  String get webhookWeeklyHour => '時間';

  @override
  String get webhookWhen => '什麼時候送通知';

  @override
  String get webhookWhenNow => '立即';

  @override
  String webhookWhenDaily(String hour) {
    return '每天 $hour';
  }

  @override
  String get webhookWhenNowFooter => '有異動幾分鐘內就送';

  @override
  String get webhookWhenDailyFooter => '一天的異動合成一則，在這個時間送';

  @override
  String get webhookWeeklyServices => '哪幾個聚會';

  @override
  String get webhookFooter => '行事曆或服事表有異動時，馬大別忙把異動的內容送到這個網址，也可以每週送一次服事表。用 n8n、Make 這類工具接收，就能轉到 LINE 群組或其他地方。';

  @override
  String get webhookGuide => '設定教學';

  @override
  String get webhookTest => '傳送測試';

  @override
  String webhookLast(String time, String result) {
    return '上次傳送：$time · $result';
  }

  @override
  String get webhookOk => '成功';

  @override
  String webhookHttp(String status) {
    return '對方回應 $status';
  }

  @override
  String get webhookTimeout => '逾時';

  @override
  String get webhookNetwork => '連不上';

  @override
  String get webhookRotate => '重設密鑰';

  @override
  String get webhookRotateTitle => '重設密鑰？';

  @override
  String get webhookRotateMessage => '舊的密鑰會立刻失效，接收端要改用新的';

  @override
  String get webhookRotateAction => '重設';

  @override
  String get webhookSecretTitle => '簽章密鑰';

  @override
  String get webhookSecretShow => '顯示';

  @override
  String get webhookSecretHide => '隱藏';

  @override
  String get webhookSecretFooter => '用這個密鑰驗證通知是馬大別忙送的';

  @override
  String get webhookCopySecret => '複製';

  @override
  String get webhookSecretCopied => '已複製密鑰';

  @override
  String get webhookSecretChanged => '已重設密鑰';

  @override
  String get webhookOff => '停止串接';

  @override
  String get webhookOffTitle => '停止串接？';

  @override
  String get webhookOffMessage => '網址和密鑰都會刪除，之後要重新設定';

  @override
  String get webhookOffAction => '停止';

  @override
  String get exportData => '匯出資料';

  @override
  String get exported => '已匯出';

  @override
  String get exportCsvFile => '服事表.csv';

  @override
  String get exportCsvDate => '日期';

  @override
  String get exportCsvService => '聚會／活動';

  @override
  String get exportCsvRole => '服事項目';

  @override
  String get exportCsvPeople => '同工';

  @override
  String get errMoveInvalid => '這不是搬家檔，請確認選對了檔案';

  @override
  String get errMoveTooLarge => '同工超過 2,000 位或服事表超過 20,000 份，沒辦法自動搬。請到 GitHub 的 marthasit 開 issue。';

  @override
  String get moveFromSelfHost => '從舊版搬過來';

  @override
  String get moveIntro => '在舊版（church-staff-pwa）的 Cloud Shell 執行搬家指令，把得到的搬家檔上傳。確認預覽後才會建立教會。';

  @override
  String get movePickFile => '選擇搬家檔';

  @override
  String get moveHowTo => '怎麼產生搬家檔';

  @override
  String get moveReading => '讀取搬家檔…';

  @override
  String get moveContents => '搬家檔內容';

  @override
  String get moveMembers => '同工';

  @override
  String moveMembersCount(int count) {
    return '$count 位';
  }

  @override
  String get moveRosters => '服事表';

  @override
  String moveRostersCount(int count) {
    return '$count 份';
  }

  @override
  String get moveServices => '聚會';

  @override
  String get moveWhoAmI => '你在舊版是哪一位？';

  @override
  String get moveWhoAmIFooter => '選你自己，舊版的服事和小組就會接到這個帳號。沒選的話，舊版的你會變成另一位還沒登入的同工。';

  @override
  String get moveCreate => '建立教會並搬過來';

  @override
  String moveDone(String church) {
    return '已建立〈$church〉';
  }

  @override
  String get noAccount => '沒有帳號';

  @override
  String noAccountCount(int count) {
    return '$count 位沒有帳號';
  }

  @override
  String claimTitle(String church) {
    return '加入〈$church〉？';
  }

  @override
  String get claimBody => '你之前的服事資料已經搬到馬大別忙了';

  @override
  String claimByNameTitle(String name) {
    return '服事表上的「$name」是你嗎？';
  }

  @override
  String claimByNameBody(String name) {
    return '是的話，「$name」的服事和所屬聚會都會接過來';
  }

  @override
  String claimSmallGroups(String groups) {
    return '小組：$groups';
  }

  @override
  String claimServe(String service, String duty) {
    return '$service：$duty';
  }

  @override
  String get claimByNameYes => '是我';

  @override
  String get claimByNameNo => '不是';

  @override
  String claimByNameDone(String name) {
    return '已接上「$name」的服事';
  }

  @override
  String get claimJoin => '加入';

  @override
  String get claimDecline => '不加入';

  @override
  String get movedPasswordNote => '從舊版搬過來的同工：請用同一個電子郵件註冊新帳號\n原本用 Google 信箱的，也可以直接用 Google 登入';

  @override
  String get pendingDelete => '刪除這筆資料';

  @override
  String pendingDeleteTitle(String name) {
    return '刪除「$name」的資料？';
  }

  @override
  String get pendingDeleteBody => '對方就不能用電子郵件認領了。服事表上的名字會保留。';

  @override
  String get pendingDeleted => '已刪除';

  @override
  String get pendingRenamed => '已重新命名';

  @override
  String get claimAskEntry => '服事表上已經有你了嗎？';

  @override
  String get claimAskPick => '服事表上哪一位是你？';

  @override
  String claimAskTitle(String name) {
    return '你是「$name」嗎？';
  }

  @override
  String claimAskBody(String name) {
    return '管理員確認後，「$name」的服事和所屬聚會就會接過來';
  }

  @override
  String get claimAskSend => '送出';

  @override
  String claimAskWaiting(String name) {
    return '等管理員確認你是「$name」';
  }

  @override
  String claimAsksCount(int count) {
    return '$count 位說自己在服事表上';
  }

  @override
  String claimAskSays(String name) {
    return '說自己是「$name」';
  }

  @override
  String get claimAskConfirm => '確認';

  @override
  String claimAskConfirmLabel(String name) {
    return '確認$name';
  }

  @override
  String claimAskDenyLabel(String name) {
    return '$name不是';
  }

  @override
  String get claimAskDenied => '已退回';

  @override
  String get mergePending => '合併沒有帳號的同工';

  @override
  String get mergePendingFooter => '原本就在服事表上的話，合併後會接上原本的服事';

  @override
  String get mergePendingPick => '選一位沒有帳號的同工';

  @override
  String mergePendingTitle(String pending, String member) {
    return '$pending和$member是同一個人？';
  }

  @override
  String mergePendingSameName(String name) {
    return '這兩位$name是同一個人？';
  }

  @override
  String get mergePendingBody => '合併後無法分開';

  @override
  String get presetIdentities => '加入後的身分';

  @override
  String mergePendingIdentities(String name, String identities, String member) {
    return '$name先設好的$identities會一起加給$member';
  }

  @override
  String get mergePendingAction => '合併';

  @override
  String get merged => '已合併';

  @override
  String get mergeSuggestion => '有同名、沒有帳號的同工';

  @override
  String mergeSuggestionLabel(String name) {
    return '合併$name';
  }

  @override
  String get fundingTitle => '這個月的支持';

  @override
  String fundingProgress(String available, String target) {
    return '$available / $target';
  }

  @override
  String fundingBalanceShort(String amount) {
    return '到目前為止還差 $amount';
  }

  @override
  String get fundingBalanceEven => '到目前為止收支打平';

  @override
  String fundingBalanceOver(String amount) {
    return '到目前為止多出 $amount';
  }

  @override
  String fundingBalanceOverMonths(String amount, int months) {
    return '到目前為止多出 $amount，還夠用約 $months 個月';
  }

  @override
  String fundingCarried(String amount) {
    return '含前幾個月留下的 $amount';
  }

  @override
  String get fundingCosts => '雲端費用';

  @override
  String fundingTarget(String amount) {
    return '每月目標 $amount';
  }

  @override
  String get fundingTargetUpdating => '每月目標更新中…';

  @override
  String get fundingCostsHeader => '費用';

  @override
  String get fundingCostsFooter => '價格變了再改。金額填實際付的；每年的項目平均分到每個月，一次性的只算在付款那個月，月底才付的可以填下個月。名稱和金額會公開在支持頁。';

  @override
  String get supportRecords => '支持紀錄';

  @override
  String supportRecordsMonth(String month, int count) {
    return '$month $count 筆';
  }

  @override
  String get supportKindAll => '全部';

  @override
  String get supportKindOnce => '一次性';

  @override
  String get supportKindMonthly => '每月';

  @override
  String get paidOnWeb => '網站';

  @override
  String get supportRefunded => '已退款';

  @override
  String supportMonthSplit(String once, String monthly) {
    return '一次性 $once · 每月 $monthly';
  }

  @override
  String get supportRecordsNone => '還沒有支持紀錄';

  @override
  String get fundingMonthsHeader => '最近幾個月';

  @override
  String fundingMonthValue(String received, String target) {
    return '$received / $target';
  }

  @override
  String get costAdd => '新增項目';

  @override
  String get costEdit => '費用項目';

  @override
  String get costName => '名稱';

  @override
  String get costAmount => '金額';

  @override
  String get costPerMonth => '每月';

  @override
  String get costPerYear => '每年';

  @override
  String get costPerOnce => '一次性';

  @override
  String get costPaidMonth => '付款月份（例如 2026-10）';

  @override
  String get costStartMonth => '從哪個月開始算（例如 2026-11，不填就是 2026-10）';

  @override
  String costValueOnce(String amount) {
    return '$amount · 一次性';
  }

  @override
  String costValueMonth(String amount) {
    return '$amount · 每月';
  }

  @override
  String costValueYear(String amount) {
    return '$amount · 每年';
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
  String get fundingWhereItGoes => '每個月用在哪裡';

  @override
  String get fundingYearlySplit => '每年付一次的費用平均分到每個月';

  @override
  String get fundingRatesBy => '匯率：Exchange Rate API';

  @override
  String get fundingSpent => '費用';

  @override
  String get fundingReceivedAll => '收到的支持';

  @override
  String get fundingDetailShort => '還差';

  @override
  String get fundingDetailOver => '多出';

  @override
  String get importAdvanced => '進階';

  @override
  String get importCopyPrompt => '複製 AI 指令';

  @override
  String get importPromptCopied => '已複製，連同服事表傳給 AI，再把它回的 JSON 貼上來';

  @override
  String get importPhotoFormatError => '辨識結果的格式不對，請重新辨識或用進階 JSON';

  @override
  String get importJsonSyntaxError => 'JSON 格式不對，請把 AI 的回覆整段貼上';

  @override
  String get importJsonEdit => '編輯 JSON';

  @override
  String get importJsonArrayRequired => '請填 JSON 陣列';

  @override
  String get importEditDate => '編輯日期';

  @override
  String get importEditDuty => '編輯服事項目';

  @override
  String get importDutyLabel => '服事項目';

  @override
  String get importPeopleLines => '名字';

  @override
  String get importAddEventAction => '新增特別活動';

  @override
  String get importEditEvent => '編輯特別活動';

  @override
  String get importConflict => '服事表已變更，請重新檢查差異後再套用';

  @override
  String get importScopeChanged => '教會或帳號已切換，請重新匯入';

  @override
  String importRow(int number) {
    return '第 $number 列';
  }

  @override
  String get importDateLabel => '日期';

  @override
  String get importDateMissing => '點這裡選';

  @override
  String get importFixDuty => '修正服事項目';

  @override
  String get importPeopleArrayHint => 'people 請填人名陣列';

  @override
  String get importFixEvent => '修正特別活動';

  @override
  String importChangeDuty(String role, String before, String after) {
    return '$role：$before → $after';
  }

  @override
  String importRemoveEvent(String name) {
    return '移除特別活動：$name';
  }

  @override
  String importChangedColor(String before, String after) {
    return '$before → $after';
  }

  @override
  String get importNoChange => '安排沒有變更';

  @override
  String get importNoCandidate => '找不到';

  @override
  String importCandidates(String names) {
    return '建議：$names';
  }

  @override
  String get importNamesNoMatch => '還沒對到的名字';

  @override
  String get importNamesMatched => '已對到';

  @override
  String get importGuestsHeader => '不是同工，只寫名字';

  @override
  String importFromPhoto(String name) {
    return '服事表上寫「$name」';
  }

  @override
  String importAddStaffTitle(int count) {
    return '新增 $count 位同工';
  }

  @override
  String get importRepairSettings => '修正教會設定（選填）';

  @override
  String get importNoSettingsChange => '這次安排不會變更同工或教會設定';

  @override
  String importAddConfiguredDuty(String role, String service) {
    return '新增「$role」到$service的服事項目';
  }

  @override
  String importAddCommonEvent(String name, String service) {
    return '新增「$name」到$service的常用特別活動';
  }

  @override
  String importNotCommonEvent(String name) {
    return '未設為常用特別活動：$name';
  }

  @override
  String get importChangesHeader => '要套用的變更';

  @override
  String importSummaryAdd(int count) {
    return '新增 $count 項';
  }

  @override
  String importSummaryChange(int count) {
    return '改 $count 項';
  }

  @override
  String importSummaryReplace(String names) {
    return '取代$names';
  }

  @override
  String get importBlankHeader => '服事表上空白的服事項目';

  @override
  String importBlankNone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 天空白，那幾天不排',
      one: '1 天空白，那天不排',
    );
    return '$_temp0';
  }

  @override
  String importBlankSome(int scheduled, int off) {
    return '$scheduled 天待定，$off 天不排';
  }

  @override
  String importBlankAll(int count) {
    return '$count 天待定';
  }

  @override
  String importBlankDays(String role) {
    return '$role空白的日子';
  }

  @override
  String importBlankHint(String role) {
    return '要排$role的日子請打勾';
  }

  @override
  String get importBlankOff => '不排';

  @override
  String importSummaryDrop(int count) {
    return '$count 項不排';
  }

  @override
  String importOffMovedRow(String day) {
    return '聚會改到 $day';
  }

  @override
  String importOffRead(int count) {
    return '讀到 $count 個名字';
  }

  @override
  String get importKeepOriginal => '保留原本的';

  @override
  String importKeepToggleLabel(String name) {
    return '套用$name的變更';
  }

  @override
  String importRequiredField(String field) {
    return '請填$field';
  }

  @override
  String get importColor => '顏色';

  @override
  String get importIssueRowObject => '這一列要有日期和服事項目';

  @override
  String get importIssueRowFields => '這一列只能有日期、服事項目和特別活動';

  @override
  String get importIssueDate => '日期要填有效的年月日，例如 2026-12-06';

  @override
  String get importIssueDuplicateDate => '日期重複，請合併成同一列';

  @override
  String get importIssueDutiesArray => '服事項目要填成清單，用 [ ] 括起來';

  @override
  String importIssueDutyFields(int index) {
    return '第 $index 個服事項目只能有服事名稱和人名';
  }

  @override
  String importIssueRole(int index) {
    return '第 $index 個服事項目要有名稱，且不能和其他項目重複';
  }

  @override
  String importIssuePeopleArray(int index) {
    return '第 $index 個服事項目的人名要填成清單，名字不能空白；沒人服事就填 []';
  }

  @override
  String importIssueDuplicatePeople(int index) {
    return '第 $index 個服事項目的人名不能重複';
  }

  @override
  String get importIssueEventsArray => '特別活動要填成清單，用 [ ] 括起來';

  @override
  String importIssueEventObject(int index) {
    return '第 $index 個特別活動要有名稱和顏色';
  }

  @override
  String importIssueEventName(int index) {
    return '第 $index 個特別活動要有名稱，且不能和其他活動重複';
  }

  @override
  String importIssueEventColor(int index) {
    return '請為第 $index 個特別活動選顏色';
  }

  @override
  String get appRunningVersion => '目前版本';

  @override
  String appVersionWithFix(String version, int patch) {
    return '$version · 修正 $patch';
  }

  @override
  String get appVersionDevelopment => '開發版本（還沒有發布版本）';

  @override
  String get updateRequiredTitle => '請更新馬大別忙';

  @override
  String get updateRequiredBody => '這個版本太舊了，更新後才能繼續使用';

  @override
  String updateRequiredOpen(String store) {
    return '到 $store 更新';
  }

  @override
  String get updateRequiredWebBody => '這個版本太舊了，重新整理後才能繼續使用';

  @override
  String get updateRequiredWebReload => '重新整理';

  @override
  String get appUpdateCheck => '檢查更新';

  @override
  String get appUpdateChecking => '檢查中…';

  @override
  String get appUpdateApply => '重新整理';

  @override
  String get appUpdateApplying => '更新中…';

  @override
  String get saving => '儲存中…';

  @override
  String get notSaved => '尚未儲存';

  @override
  String get appUpdateCurrent => '已是最新版本';

  @override
  String get appUpdateReady => '有新版本';

  @override
  String get appUpdateFinishEditing => '還有沒儲存的內容，儲存後再更新';

  @override
  String get appUpdateFinishEditingNote => '先儲存正在編輯的內容';

  @override
  String get appUpdateFailed => '沒有更新成功，請檢查網路後再試一次';

  @override
  String get appUpdateScopeChanged => '帳號或教會換了，請重新檢查更新';

  @override
  String get appUpdateCheckFirst => '請先檢查更新';

  @override
  String get rosterShowMore => '顯示更多';

  @override
  String get rosterShowPrevious => '之前的服事表';

  @override
  String get rosterNoEarlier => '沒有之前的服事表了';

  @override
  String get pickerGuestNames => '臨時排過的人';

  @override
  String get serviceSettingsSaved => '已更新聚會';

  @override
  String get serviceSyncOriginalEvent => '原本的特別活動';

  @override
  String get serviceSyncOriginalDuty => '原本的服事項目';

  @override
  String serviceFutureSyncTitle(String from, String to) {
    return '同步「$from」為「$to」';
  }

  @override
  String serviceFutureSyncSaved(int count) {
    return '已同步 $count 份未來服事表';
  }

  @override
  String get serviceSyncFutureRosters => '同步未來服事表';

  @override
  String get rosterFutureChangesNone => '沒有需要變更的未來服事表';

  @override
  String get rosterFutureChangesFooter => '只變更明天起已儲存的服事表';

  @override
  String get rosterFutureChangesConflict => '已有同名項目，請先調整';

  @override
  String get rosterApplyFutureChanges => '套用變更';

  @override
  String get rosterRemoveFutureGuest => '之後都不排';

  @override
  String rosterRemoveFutureGuestTitle(String name) {
    return '之後的服事表都不排「$name」';
  }

  @override
  String rosterFutureGuestRemoved(int count) {
    return '已從 $count 天的服事表拿掉';
  }

  @override
  String rosterFutureDutyChange(String role, String before, String after) {
    return '$role：$before → $after';
  }

  @override
  String rosterFutureEventChange(String before, String after) {
    return '$before → $after';
  }

  @override
  String get errConflict => '其他同工剛改過，重新整理後再改一次';

  @override
  String get errOfflineReadOnly => '離線中，連線後才能儲存';

  @override
  String get errTooManyChanges => '一次最多改 500 份服事表，請分成幾次改';

  @override
  String get errTooManyLedDuties => '你負責的項目已達上限，沒辦法再新增';

  @override
  String get errDutyHasLead => '這個服事項目已經有負責人了';

  @override
  String get undoDone => '已復原';

  @override
  String get undoFailed => '復原失敗，請再試一次';

  @override
  String get offlineReadOnlyBanner => '離線中，顯示上次的資料，連線後才能儲存';

  @override
  String get calendarCached => '顯示上次的資料';

  @override
  String calendarReadAt(String time) {
    return '$time 更新';
  }

  @override
  String get calDescription => '活動說明';

  @override
  String get calDuplicate => '複製活動';

  @override
  String get calPastEvents => '過去的活動';

  @override
  String get homeUpcomingEvents => '近期活動';

  @override
  String get homeServicesViewAll => '查看全部';

  @override
  String get allServicesTitle => '全部服事';

  @override
  String get linkErrNotToday => '來源還沒有今天的內容';

  @override
  String linkSourceToday(String reason) {
    return '今天的內容沒有更新：$reason';
  }

  @override
  String get linkSourceRetry => '立即更新';

  @override
  String get listSeparator => '、';

  @override
  String get listStretchSeparator => '；';

  @override
  String labelValue(String label, String value) {
    return '$label：$value';
  }

  @override
  String nameIsYou(String name) {
    return '$name（你）';
  }

  @override
  String get churchListSeparator => '〉〈';

  @override
  String dayWithEvents(String day, String events) {
    return '$day，$events';
  }

  @override
  String get dotSeparator => ' · ';

  @override
  String get churchStatus => '狀態';

  @override
  String get timeZone => '時區';

  @override
  String timeZoneChangeTitle(String city) {
    return '改成$city時間？';
  }

  @override
  String get timeZoneChangeBody => '活動時間會照新時區顯示，服事表的日期不變';

  @override
  String timeZoneChange(String city) {
    return '改成$city時間';
  }

  @override
  String churchLocalTime(String city) {
    return '教會當地時間（$city）';
  }

  @override
  String calendarTimeZoneDiffers(String zone, String city) {
    return '這本日曆的時區是$zone，跟教會的時區（$city）不同。行事曆的時間照教會的時區顯示。';
  }

  @override
  String get cityAuckland => '奧克蘭';

  @override
  String get citySydney => '雪梨';

  @override
  String get cityMelbourne => '墨爾本';

  @override
  String get cityTokyo => '東京';

  @override
  String get citySeoul => '首爾';

  @override
  String get cityTaipei => '台北';

  @override
  String get cityHongKong => '香港';

  @override
  String get citySingapore => '新加坡';

  @override
  String get cityKualaLumpur => '吉隆坡';

  @override
  String get cityLondon => '倫敦';

  @override
  String get cityToronto => '多倫多';

  @override
  String get cityNewYork => '紐約';

  @override
  String get cityChicago => '芝加哥';

  @override
  String get cityDenver => '丹佛';

  @override
  String get cityVancouver => '溫哥華';

  @override
  String get cityLosAngeles => '洛杉磯';

  @override
  String get cityBrisbane => '布里斯本';

  @override
  String get cityBangkok => '曼谷';

  @override
  String get cityJakarta => '雅加達';

  @override
  String get cityBerlin => '柏林';

  @override
  String get cityParis => '巴黎';

  @override
  String get cityPhoenix => '鳳凰城';

  @override
  String get cityHonolulu => '檀香山';

  @override
  String get cityGuam => '關島';

  @override
  String get cityBeijing => '北京';

  @override
  String get cityManila => '馬尼拉';

  @override
  String get cityPerth => '伯斯';

  @override
  String get citySaoPaulo => '聖保羅';

  @override
  String get cityRome => '羅馬';

  @override
  String get cityMadrid => '馬德里';

  @override
  String get cityLisbon => '里斯本';

  @override
  String get cityBuenosAires => '布宜諾斯艾利斯';

  @override
  String get signInMethods => '登入方式';

  @override
  String get signInMethodPassword => '電子郵件與密碼';

  @override
  String get linkGoogle => '連結 Google 帳號';

  @override
  String get linkedGoogle => '已連結 Google 帳號';

  @override
  String get linkApple => '連結 Apple 帳號';

  @override
  String get linkedApple => '已連結 Apple 帳號';

  @override
  String get unlink => '解除連結';

  @override
  String unlinkTitle(String method) {
    return '解除連結 $method？';
  }

  @override
  String unlinkBody(String email) {
    return '之後就不能用 $email 登入這個帳號';
  }

  @override
  String get errCredentialInUse => '這個帳號已經註冊過馬大別忙。要連結，請先用它登入並刪除帳號。';

  @override
  String get onlineRefundHeader => '線上支持退款';

  @override
  String get onlineRefundFooter => '在綠界後台退款後，填這筆的特店訂單編號，就會從雲端費用進度扣回';

  @override
  String get onlineRefundAdd => '扣回一筆退款';

  @override
  String get onlineRefundOrderNo => '特店訂單編號';

  @override
  String get onlineRefundApply => '從進度扣回';

  @override
  String onlineRefunded(String month, String amount) {
    return '已從 $month 扣回 $amount';
  }

  @override
  String get onlineRefundNotFound => '找不到這筆線上支持，請確認特店訂單編號';

  @override
  String get photoAiTitle => '用 AI 辨識服事表';

  @override
  String get photoAiBody => '服事表和同工名單會送到 Google 的 Gemini，辨識成服事表。Google 不會拿這些內容訓練 AI。';

  @override
  String get photoAiAgree => '同意並繼續';

  @override
  String onlineRefundAlready(String month) {
    return '這筆已經從 $month 扣回過了';
  }

  @override
  String get identitySmallGroupLead => '小組長';

  @override
  String identitySmallGroupLeadOf(String group) {
    return '$group 小組長';
  }

  @override
  String canSmallGroupLead(String group) {
    return '管$group的活動、回報人數，加入和移出它的同工';
  }

  @override
  String get smallGroups => '小組';

  @override
  String get addSmallGroup => '新增小組';

  @override
  String get smallGroupName => '小組名稱';

  @override
  String smallGroupOfService(String service) {
    return '$service的小組';
  }

  @override
  String get smallGroupMeets => '聚會時間';

  @override
  String get meetsNotSet => '未設定';

  @override
  String meetsWeekly(String weekday) {
    return '每$weekday';
  }

  @override
  String meetsBiweekly(String weekday) {
    return '隔$weekday';
  }

  @override
  String get meetsEveryWeek => '每週';

  @override
  String get meetsEveryOtherWeek => '隔週';

  @override
  String get meetsEveryMonth => '每月';

  @override
  String meetsMonthly(String weeks, String weekday) {
    return '每月第 $weeks 個$weekday';
  }

  @override
  String meetsWeekOfMonth(int n, String weekday) {
    return '第 $n 個$weekday';
  }

  @override
  String get serviceStartWeek => '從哪一週開始';

  @override
  String get thisWeek => '這週';

  @override
  String get nextWeek => '下週';

  @override
  String get weekAfterNext => '下下週';

  @override
  String get nextMeeting => '下次聚會';

  @override
  String get assignSmallGroupLead => '指派小組長';

  @override
  String get smallGroupLeadUnassigned => '未指派';

  @override
  String get deleteSmallGroup => '刪除小組';

  @override
  String deleteSmallGroupTitle(String name) {
    return '刪除「$name」？';
  }

  @override
  String smallGroupDeleted(String name) {
    return '已刪除「$name」';
  }

  @override
  String get attendance => '人數統計';

  @override
  String get attendanceSub => '聚會當天 21:00 提醒填人數的人';

  @override
  String get attendanceHeader => '聚會人數';

  @override
  String attendanceCount(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString 人';
  }

  @override
  String get attendanceMissing => '未填';

  @override
  String get attendanceNone => '沒聚會';

  @override
  String get attendanceFill => '填寫人數';

  @override
  String get attendanceCountField => '人數';

  @override
  String get attendanceNote => '備註';

  @override
  String get attendanceNewcomersField => '新朋友';

  @override
  String get attendanceDecisionsField => '決志';

  @override
  String attendanceNewcomers(int count) {
    return '新朋友 $count';
  }

  @override
  String attendanceDecisions(int count) {
    return '決志 $count';
  }

  @override
  String get attendanceExtrasOver => '不能多於人數';

  @override
  String attendanceNoDuty(String duties) {
    return '這天沒排$duties';
  }

  @override
  String get attendanceNoMeeting => '這次沒聚會';

  @override
  String get attendanceNoDays => '還沒有要填的聚會';

  @override
  String get attendanceNoMeets => '還沒設聚會時間';

  @override
  String get attendanceOtherDay => '填寫其他日期';

  @override
  String get attendanceOff => '未開啟';

  @override
  String get fill => '填寫';

  @override
  String get attendanceListedOnDay => '聚會當天才會列在這裡';

  @override
  String get attendanceSetFillers => '設定負責回報';

  @override
  String attendanceOverviewMissing(int count) {
    return '還有 $count 個未填';
  }

  @override
  String get attendanceOverviewDone => '都填好了';

  @override
  String get attendanceTodayWaiting => '今天的還沒填';

  @override
  String get attendanceRemind => '提醒';

  @override
  String get attendanceExport => '匯出';

  @override
  String get attendanceCsvFile => '聚會人數.csv';

  @override
  String get attendanceCsvGroup => '聚會';

  @override
  String get attendanceCsvCount => '人數';

  @override
  String get attendanceCsvNote => '備註';

  @override
  String get rosterTable => '表格';

  @override
  String get planWholeTable => '看整張服事表';

  @override
  String get serveCountsTitle => '排了幾次';

  @override
  String serveCountsMonths(String from, String to) {
    return '$from–$to';
  }

  @override
  String get serveCountsAll => '所有聚會和活動';

  @override
  String serveCountsDays(int days) {
    return '$days 天';
  }

  @override
  String serveCountsWeeks(int weeks) {
    return '連續 $weeks 週';
  }

  @override
  String serveCountsTwice(int duties, int days, String more) {
    String _temp0 = intl.Intl.selectLogic(
      more,
      {
        'true': '$duties 項，有 $days 天排兩項以上',
        'other': '$duties 項，有 $days 天排兩項',
      },
    );
    return '$_temp0';
  }

  @override
  String serveCountsBoth(String weeks, String twice) {
    return '$weeks，$twice';
  }

  @override
  String get serveCountsNone => '還沒有人排';

  @override
  String get attendanceRemindSent => '已提醒';

  @override
  String attendanceRemindNobody(String names) {
    return '$names沒有人能收到提醒';
  }

  @override
  String get attendanceRemindNoOne => '沒有人能收到提醒';

  @override
  String attendanceRemindSomeNobody(String names) {
    return '已提醒\n$names沒有人能收到提醒';
  }

  @override
  String attendanceInfoLabel(String name) {
    return '$name回報設定';
  }

  @override
  String get attendanceRemindSetup => '設定';

  @override
  String get attendanceTogether => '和其他小組一起';

  @override
  String attendanceWith(String name) {
    return '和$name一起';
  }

  @override
  String attendanceOf(String name) {
    return '$name的聚會人數';
  }

  @override
  String get attendanceFillers => '負責回報';

  @override
  String get ministryAttendanceFillers => '誰回報人數';

  @override
  String get gatherings => '其他聚會';

  @override
  String get addGathering => '新增其他聚會';

  @override
  String get gatheringName => '名稱';

  @override
  String get deleteGathering => '刪除這個聚會';

  @override
  String gatheringDeleted(String name) {
    return '已刪除「$name」';
  }

  @override
  String get attendancePrevWeek => '上一週';

  @override
  String get attendanceNextWeek => '下一週';

  @override
  String get errRemindedToday => '今天已經提醒過了';

  @override
  String get errCoverAway => '對方那天不能服事，請找別人';

  @override
  String get errTogetherFilled => '選的小組那天已經填了人數';

  @override
  String get notifAttendance => '人數統計提醒';

  @override
  String get notifAttendanceSub => '聚會當天和隔天 21:00 還沒人填時';

  @override
  String get churchEntryCanAsk => '申請後，管理員允許就會加入';

  @override
  String get askToJoin => '申請加入';

  @override
  String askToJoinTitle(String church) {
    return '申請加入〈$church〉';
  }

  @override
  String get joinNoteLabel => '想跟管理員說的話（選填）';

  @override
  String get joinNoteHint => '例如：我是敬拜團的小明';

  @override
  String get joinRequestSent => '已送出申請';

  @override
  String get joinRequestPending => '已送出申請，管理員允許後就會加入';

  @override
  String welcomeAskedToJoin(String church) {
    return '已申請加入〈$church〉，等管理員允許';
  }

  @override
  String get withdrawJoinRequest => '取消申請';

  @override
  String get joinRequestWithdrawn => '已取消申請';

  @override
  String get joinRequestRejected => '這次申請沒有通過，請直接聯絡教會';

  @override
  String get askAgain => '再申請一次';

  @override
  String get joinVerifyFirst => '驗證電子郵件後才能申請加入';

  @override
  String joinRequestsCount(int count) {
    return '$count 位申請加入';
  }

  @override
  String joinRequestAskedOn(String date) {
    return '$date 申請';
  }

  @override
  String get allowJoin => '允許';

  @override
  String get declineJoin => '拒絕';

  @override
  String allowJoinLabel(String name) {
    return '允許$name加入';
  }

  @override
  String declineJoinLabel(String name) {
    return '拒絕$name的申請';
  }

  @override
  String joinAllowedToast(String name) {
    return '$name加入了';
  }

  @override
  String joinDeclinedToast(String name) {
    return '已拒絕$name的申請';
  }

  @override
  String get errRequestsClosed => '這間教會沒有開放申請加入，請向管理員要邀請連結';

  @override
  String get errRequestGone => '這個申請已經取消或過期了';

  @override
  String get takesJoinRequests => '開放申請加入';

  @override
  String get takesJoinRequestsFooter => '拿到這個連結的人可以申請，管理員允許後加入';

  @override
  String get joinRequestLink => '申請加入的連結';

  @override
  String get joinRequestLinkCopied => '已複製連結';

  @override
  String get notifJoinRequest => '申請加入';

  @override
  String get notifJoinRequestSub => '有人申請加入教會時';

  @override
  String get notifListEmpty => '最近 30 天沒有通知';

  @override
  String get notifRead => '已讀';

  @override
  String get notifMarkAllRead => '全部標示為已讀';

  @override
  String get notifDeleteAll => '全部刪除';

  @override
  String get notifSettings => '通知設定';

  @override
  String get notifUnread => '未讀';

  @override
  String get notifUnreadLabel => '通知，有未讀的';

  @override
  String get notifJustNow => '剛剛';

  @override
  String notifMinutesAgo(int count) {
    return '$count 分鐘前';
  }

  @override
  String notifHoursAgo(int count) {
    return '$count 小時前';
  }

  @override
  String get planWeeksAction => '安排服事';

  @override
  String get planWeeksTitle => '安排服事';

  @override
  String get planShowPreviousMonth => '顯示上個月';

  @override
  String planWeeksTitleOne(String duty) {
    return '安排$duty';
  }

  @override
  String planNotifyAsk(int count) {
    return '通知 $count 位同工？';
  }

  @override
  String planNotifyOff(int count) {
    return '$count 位未開啟通知';
  }

  @override
  String get planNotifyNow => '通知';

  @override
  String planNotifyAction(int count) {
    return '通知 $count 位同工';
  }

  @override
  String planUndoTip(String shortcut) {
    return '復原（$shortcut）';
  }

  @override
  String planNotified(int count) {
    return '已通知 $count 位同工';
  }

  @override
  String planNotifiedLater(int count) {
    return '早上 7 點會通知 $count 位同工';
  }

  @override
  String planOpenDay(String day) {
    return '開啟 $day';
  }

  @override
  String pickerMonthCount(int count) {
    return '這個月另有 $count 次服事';
  }

  @override
  String pickerWeeksRunning(int count) {
    return '前 $count 週都有服事';
  }

  @override
  String pickerNotFilled(String names) {
    return '$names還沒填不能服事的日子';
  }

  @override
  String planEmptyCells(int count) {
    return '空 $count 格';
  }

  @override
  String pickerSameDay(String what) {
    return '同一天：$what';
  }

  @override
  String planDutiesThatDay(int count) {
    return '這天有 $count 項服事';
  }

  @override
  String pickerSameService(String duties) {
    return '同一場：$duties';
  }

  @override
  String gettingStartedAs(String identity) {
    return '開始使用 · $identity';
  }

  @override
  String get gettingStartedArrange => '安排服事表';

  @override
  String get gettingStartedArrangeBody => '幾週一起排，排完再一次通知同工';

  @override
  String get gettingStartedArrangeByName => '同工還沒加入，也能打名字先排';

  @override
  String gettingStartedAddStaff(String group) {
    return '加入$group的同工';
  }

  @override
  String gettingStartedPlan(String service) {
    return '排$service的服事';
  }

  @override
  String gettingStartedMeets(String group) {
    return '設定$group的聚會時間';
  }

  @override
  String get gettingStartedAddStaffAny => '把同工加入聚會';

  @override
  String get gettingStartedSmallGroups => '建立小組';

  @override
  String get gettingStartedSmallGroupsBody => '選用 · 小組長加入自己的同工、回報人數';

  @override
  String get gettingStartedLogoBody => '選用 · 邀請頁和首頁會顯示';

  @override
  String get gettingStartedInviteWaiting => '已發出邀請，等同工加入';

  @override
  String get gettingStartedDone => '已完成';

  @override
  String gettingStartedNext(String step) {
    return '下一步：$step';
  }

  @override
  String get gettingStartedHide => '不再顯示';

  @override
  String get guides => '使用教學';

  @override
  String get howToUse => '使用說明';

  @override
  String get discardChangesTitle => '放棄變更？';

  @override
  String get discardChanges => '放棄變更';

  @override
  String get keepEditing => '繼續編輯';

  @override
  String get ministryEvents => '活動';

  @override
  String get addAnotherLead => '再加一位負責人';

  @override
  String get unavailableTitle => '不能服事的日子';

  @override
  String get phoneCalendar => '服事加到手機日曆';

  @override
  String get phoneCalendarIphone => '加到 iPhone 日曆';

  @override
  String get phoneCalendarMac => '加到 Mac 日曆';

  @override
  String get phoneCalendarGoogle => '用 Google 日曆';

  @override
  String get phoneCalendarFooter => '服事表有改會跟著更新，但不會馬上看到';

  @override
  String get phoneCalendarReset => '重設連結';

  @override
  String get phoneCalendarResetFooter => '拿到連結的人都看得到你的服事，不要傳給別人';

  @override
  String get phoneCalendarResetTitle => '重設連結？';

  @override
  String get phoneCalendarResetMessage => '舊連結會失效，日曆要重新加一次';

  @override
  String get phoneCalendarResetAction => '重設';

  @override
  String get phoneCalendarResetDone => '已重設連結';

  @override
  String get linkCopied => '已複製連結';

  @override
  String get phoneCalendarStepSend => '把連結傳到電腦';

  @override
  String get phoneCalendarStepOpen => '在電腦上開啟 Google 日曆';

  @override
  String get phoneCalendarStepAdd => '點左側「其他日曆」旁的 +，選「加入日曆網址」';

  @override
  String get phoneCalendarStepPaste => '貼上連結，按「新增日曆」';

  @override
  String get phoneCalendarGoogleFooter => '手機的 Google 日曆 App 不能加，要用電腦。加好後手機上也看得到，服事表有改會跟著更新，但不會馬上看到。';

  @override
  String get memberUnavailable => '不能服事的日子';

  @override
  String get unavailableHint => '點一天標記，拖過去可以一次標好幾天。\n只有排服事的人看得到。';

  @override
  String get unavailableMarked => '不行的日子';

  @override
  String get unavailableNote => '原因';

  @override
  String get unavailableNoteHint => '選填，例如出國';

  @override
  String get unavailableNoteFooter => '原因選填，排服事的人選人時看得到';

  @override
  String get unavailableAddNote => '寫原因';

  @override
  String get unavailableAddNoteAndCan => '寫原因、還可以做的服事';

  @override
  String get unavailableCanDay => '這天還可以做';

  @override
  String get unavailableCanDays => '這幾天還可以做';

  @override
  String unavailableCanDo(String duties) {
    return '還可以做：$duties';
  }

  @override
  String unavailableNoteCanDo(String note, String duties) {
    return '$note・還可以做：$duties';
  }

  @override
  String get pickerCanDo => '這項可以做';

  @override
  String pickerCanDoBecause(String note) {
    return '$note・這項可以做';
  }

  @override
  String unavailableOverviewCan(String duties) {
    return '還可以做$duties';
  }

  @override
  String unavailableOverviewCanOn(String day, String duties) {
    return '$day 還可以做$duties';
  }

  @override
  String unavailableOverviewCanWrap(String text) {
    return '（$text）';
  }

  @override
  String get unavailableServing => '這幾天你已經被排到';

  @override
  String get unavailableServingFooter => '排服事的人會看到你這天不行';

  @override
  String unavailableServedTitle(String day, String duties) {
    return '$day你排了\n$duties';
  }

  @override
  String get unavailableServedMessage => '這天不行的話，先找人代或交換。';

  @override
  String unavailableDayServing(String day, String duties) {
    return '$day，你排了$duties';
  }

  @override
  String get pickerUnavailable => '這天不行';

  @override
  String pickerUnavailableBecause(String note) {
    return '這天不行：$note';
  }

  @override
  String swapAway(String name, String day) {
    return '$name $day不行';
  }

  @override
  String swapAwayBecause(String name, String day, String note) {
    return '$name $day不行：$note';
  }

  @override
  String swapNotDone(String why) {
    return '$why，換不了';
  }

  @override
  String dutyUpdatedUnavailable(String duty, String names) {
    return '已更新$duty · $names這天不行';
  }

  @override
  String get planAskUnavailable => '請同工填不能服事日';

  @override
  String rosterImageTitle(String service, String month) {
    return '$service $month';
  }

  @override
  String rosterImageChanges(String date, int count) {
    return '$date分享後有 $count 處異動';
  }

  @override
  String rosterImageUpdated(String date) {
    return '$date分享後的更新版';
  }

  @override
  String rosterImageMarkChanges(String date) {
    return '標出 $date分享後的異動';
  }

  @override
  String get share => '分享';

  @override
  String get planAskWhich => '要問哪幾個月？';

  @override
  String get planAskPick => '點開始和結束的月份';

  @override
  String get planMonthArranged => '已排好';

  @override
  String get planAskStart => '開始';

  @override
  String get planAskEnd => '結束';

  @override
  String planAskNotifyMonths(String months) {
    return '通知 $months';
  }

  @override
  String planAskConfirm(int count, String months) {
    return '要通知 $count 位同工填 $months不能服事的日子嗎？';
  }

  @override
  String planAskMonths(String from, String to) {
    return '$from到$to';
  }

  @override
  String get planAskSend => '通知';

  @override
  String get homeUnavailableAsked => '填不能服事的日子';

  @override
  String unavailableSendMonth(String month) {
    return '送出 $month';
  }

  @override
  String unavailableMonthAllFree(String month) {
    return '$month都可以服事';
  }

  @override
  String unavailableMonthSent(String month) {
    return '$month已送出';
  }

  @override
  String unavailableMonthsLeft(String months) {
    return '還有 $months 還沒送';
  }

  @override
  String unavailableHomeLeft(int count) {
    return '還有 $count 個月沒送';
  }

  @override
  String get unavailableSent => '已送出';

  @override
  String unavailableAskedMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '請填這 $count 個月',
      two: '請填這兩個月',
      one: '請填這個月',
    );
    return '$_temp0';
  }

  @override
  String get unavailableSendNote => '填知道的就好，送出後還能改。';

  @override
  String planAskRound(String months, int count) {
    return '$months・$count 位還沒填';
  }

  @override
  String planAskRoundDone(String months) {
    return '$months・都填好了';
  }

  @override
  String planAskRoundTitle(String months) {
    return '$months不能服事的日子';
  }

  @override
  String planAskWaiting(int count) {
    return '還沒填・$count 位';
  }

  @override
  String planAskFilledHeader(int count) {
    return '填好了・$count 位';
  }

  @override
  String planAskDaysOff(String days) {
    return '$days 不行';
  }

  @override
  String get unavailableOverviewTitle => '不能服事的日子';

  @override
  String unavailableOverviewOff(int count) {
    return '有不行的日子・$count 位';
  }

  @override
  String unavailableOverviewNoAccount(int count) {
    return '沒有帳號・$count 位';
  }

  @override
  String get unavailableChanged => '剛有人改過，已經換成最新的';

  @override
  String get unavailableHintFor => '點一天標記，拖過去可以一次標好幾天。';

  @override
  String unavailableOverviewFree(int count) {
    return '都可以・$count 位';
  }

  @override
  String planAskDaysOffBecause(String days, String note) {
    return '$days 不行：$note';
  }

  @override
  String planAskPartly(String month) {
    return '只填到 $month';
  }

  @override
  String planAskPartlyDaysOff(String month, String days) {
    return '只填到 $month・$days 不行';
  }

  @override
  String planAskDayWeekday(String date, String weekday) {
    return '$date（$weekday）';
  }

  @override
  String get planAskAllFree => '都可以';

  @override
  String planAskRemind(int count) {
    return '再通知這 $count 位';
  }

  @override
  String get notifSwap => '找人代／交換';

  @override
  String get notifSwapSub => '找人代、交換、填不能服事的日子';

  @override
  String get notifEvent => '活動';

  @override
  String get notifEventSub => '新增或取消活動時';

  @override
  String get notifNightHold => '晚上 10 點後的通知，會在隔天早上 7 點送出';

  @override
  String get swapMenu => '找人代／交換';

  @override
  String get myDutyHere => '你的服事';

  @override
  String get swapAskCover => '我不行';

  @override
  String get swapAskCoverSub => '送給名單上那天有空的同工，先按「我來」的人接手';

  @override
  String get swapAskSwap => '和別週交換';

  @override
  String get swapAskSwapSub => '挑一天和那天的人換，對方接受才換';

  @override
  String get swapAskAnyone => '請有空的人代';

  @override
  String get swapAskOne => '找一位同工代';

  @override
  String get swapAskOneSub => '挑一位來問，對方按「我來」才換';

  @override
  String swapSoon(int days) {
    return '離服事只剩 $days 天，也請直接跟負責人說一聲';
  }

  @override
  String get swapSoonToday => '今天就要服事，也請直接跟負責人說一聲';

  @override
  String swapPickCoverListed(String duty) {
    return '$duty的同工';
  }

  @override
  String get swapNoOne => '沒有別人可以問';

  @override
  String swapAskedOne(String name) {
    return '已請「$name」代，對方按「我來」才換';
  }

  @override
  String swapPendingOne(String name) {
    return '已請「$name」代，還沒有回應';
  }

  @override
  String swapAskedCover(int count) {
    return '已請 $count 位同工代，有人接手會通知你';
  }

  @override
  String swapAskedSwap(String name) {
    return '已請「$name」交換，對方接受才換';
  }

  @override
  String swapPickTitle(String duty) {
    return '和誰交換$duty？';
  }

  @override
  String get swapNoDays => '之後沒有人能和你換';

  @override
  String get swapPendingCover => '已請人代，還沒有人接手';

  @override
  String swapPendingSwap(String name) {
    return '已請「$name」交換，還沒有回應';
  }

  @override
  String get swapWithdraw => '收回';

  @override
  String get swapWithdrawn => '已收回';

  @override
  String get swapRequestTitle => '找人代／交換';

  @override
  String get swapWaitingForYou => '等你回覆';

  @override
  String swapCoverAsks(String name) {
    return '「$name」想請你代';
  }

  @override
  String get homeOpenCovers => '還沒有人接手';

  @override
  String homeCoverLooking(String name) {
    return '「$name」在找人代';
  }

  @override
  String swapSwapAsks(String name) {
    return '「$name」想和你交換';
  }

  @override
  String get swapYouGet => '你改成';

  @override
  String swapTheyGet(String name) {
    return '「$name」改成';
  }

  @override
  String get swapTake => '我來';

  @override
  String get swapAccept => '接受';

  @override
  String get swapDecline => '不方便';

  @override
  String get swapTook => '已接手';

  @override
  String get swapTraded => '已交換';

  @override
  String get swapDeclined => '已回覆不方便';

  @override
  String swapStatusTaken(String name) {
    return '「$name」已經接手了';
  }

  @override
  String get swapStatusMine => '你接手了';

  @override
  String swapStatusWithdrawn(String name) {
    return '「$name」收回了這個請求';
  }

  @override
  String get swapStatusVoided => '這個請求已經不算了：服事表改過，或日子已經過了';

  @override
  String get swapStatusDeclined => '你說了不方便';

  @override
  String get errSwapClosed => '這個請求已經結束了';

  @override
  String get swapOutCover => '已請人代';

  @override
  String get swapOutTold => '已說不行';

  @override
  String get swapToldCover => '已告訴負責人和同工你不行';

  @override
  String get swapOutSwap => '已請交換';

  @override
  String get family => '家人';

  @override
  String familyCount(int count) {
    return '$count 位';
  }

  @override
  String get familyAdd => '加入家人';

  @override
  String familyMe(String name) {
    return '$name（你）';
  }

  @override
  String get familyWaiting => '等對方接受';

  @override
  String get familyFooter => '家人的服事會列在你的首頁。沒有帳號的家人被排到服事時，也通知你。';

  @override
  String familyMoveOutLabel(String name) {
    return '把$name移出家人';
  }

  @override
  String get familyWithdraw => '取消邀請';

  @override
  String familyWithdrawLabel(String name) {
    return '取消給$name的邀請';
  }

  @override
  String familyMovedOut(String name) {
    return '已把$name移出家人';
  }

  @override
  String familyMoveOutAsk(String name) {
    return '把$name移出家人？';
  }

  @override
  String familyTakeOutLabel(String name, String family) {
    return '把$name移出$family的家';
  }

  @override
  String familyTakeOutAsk(String name, String family) {
    return '把$name移出$family的家？';
  }

  @override
  String familyAsksYou(String name) {
    return '$name想加你為家人';
  }

  @override
  String get familyDecline => '拒絕';

  @override
  String familyDeclineLabel(String name) {
    return '拒絕$name的家人邀請';
  }

  @override
  String familyAcceptLabel(String name) {
    return '接受$name的家人邀請';
  }

  @override
  String get myFamilyServicesTitle => '我和家人接下來的服事';

  @override
  String serviceDutyCount(int count) {
    return '$count 項';
  }

  @override
  String serviceItemCount(int count) {
    return '$count 個';
  }

  @override
  String get servicePartNone => '沒有';

  @override
  String get noService => '沒有聚會';

  @override
  String get noServiceDay => '這天沒有聚會';

  @override
  String noServiceAsk(String day) {
    return '$day沒有聚會？';
  }

  @override
  String noServiceTold(int count) {
    return '已經排的 $count 位會收到通知';
  }

  @override
  String noServiceDone(String day) {
    return '$day沒有聚會';
  }

  @override
  String get restoreService => '恢復聚會';

  @override
  String get noServiceReason => '原因';

  @override
  String get noServiceReasonTitle => '沒有聚會的原因';

  @override
  String get noServiceReasonHint => '過年暫停、聯合聚會…';

  @override
  String noServiceBecause(String reason) {
    return '沒有聚會・$reason';
  }

  @override
  String get moveDay => '改到別天';

  @override
  String moveDayAsk(String day) {
    return '改到 $day？';
  }

  @override
  String moveTo(String day) {
    return '改到 $day';
  }

  @override
  String movedTo(String day) {
    return '改到 $day';
  }

  @override
  String movedFrom(String day) {
    return '從 $day 改過來';
  }

  @override
  String get moveBack => '改回';

  @override
  String movedBack(String day) {
    return '改回 $day';
  }

  @override
  String get dutyOrderChanged => '已調整這天的順序';

  @override
  String get dutyOrderReset => '已還原這天的順序';

  @override
  String get dutyOrderResetAction => '還原成聚會的順序';

  @override
  String moveDayTaken(String day) {
    return '$day已經有聚會';
  }

  @override
  String moveDayPaused(String day) {
    return '$day暫停回報人數';
  }

  @override
  String get moveWhich => '哪一次聚會？';

  @override
  String movedDays(String from, String to) {
    return '$from 改到 $to';
  }

  @override
  String get holdToReorder => '按住拖曳排序';

  @override
  String dutyLeadName(String service, String duty) {
    return '$service$duty';
  }

  @override
  String canDutyLead(String service, String duty) {
    return '排$service的$duty，也可以改這一項的名單';
  }

  @override
  String dutyLeadsCan(int count, String leads, String service, String duty) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$leads都可以排$service的$duty，也可以改這一項的名單',
      one: '$leads可以排$service的$duty，也可以改這一項的名單',
    );
    return '$_temp0';
  }

  @override
  String dutyOnceLeads(String service, String duty) {
    return '指派之後，負責人可以排$service的$duty，也可以改這一項的名單';
  }

  @override
  String dutyLeadsLine(String leads) {
    return '$leads 負責';
  }

  @override
  String ministryLeadsCanEvents(int count, String leads) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$leads都可以新增、修改這些活動，排它們的服事',
      one: '$leads可以新增、修改這些活動，排它們的服事',
    );
    return '$_temp0';
  }

  @override
  String get ministryOnceLeadsEvents => '指派之後，負責人可以新增、修改這些活動，排它們的服事';

  @override
  String get addAnotherSmallGroupLead => '再加一位小組長';

  @override
  String get offering => '奉獻統計';

  @override
  String get offeringSub => '記錄每場聚會的奉獻總額，不記個人';

  @override
  String get offeringSettings => '奉獻設定';

  @override
  String get offeringTypes => '奉獻類型';

  @override
  String get offeringAddType => '新增類型';

  @override
  String get offeringTypeName => '類型名稱';

  @override
  String get offeringCurrency => '幣別';

  @override
  String get offeringWho => '誰能查看';

  @override
  String get offeringWhoSub => '管理員和牧者可以查看金額，行政和財務另外指定';

  @override
  String get offeringOfficeSees => '行政也能查看金額';

  @override
  String get offeringFinance => '財務';

  @override
  String get offeringNobody => '沒有';

  @override
  String get offeringFilled => '已填';

  @override
  String get offeringUnfilled => '未填';

  @override
  String get offeringNone => '沒收奉獻';

  @override
  String get offeringThisNone => '這次沒收奉獻';

  @override
  String get offeringConfirmedBy => '確認的人';

  @override
  String get offeringTotal => '合計';

  @override
  String get offeringNoTypes => '先設定奉獻類型';

  @override
  String offeringCurrencyName(String code) {
    String _temp0 = intl.Intl.selectLogic(
      code,
      {
        'TWD': '新臺幣',
        'CNY': '人民幣',
        'USD': '美元',
        'JPY': '日圓',
        'KRW': '韓元',
        'EUR': '歐元',
        'BRL': '巴西雷亞爾',
        'HKD': '港幣',
        'MYR': '馬幣',
        'other': '$code',
      },
    );
    return '$_temp0';
  }

  @override
  String get notifOffering => '奉獻提醒';

  @override
  String get notifOfferingSub => '聚會當天和隔天 21:00 還沒人填時';

  @override
  String get offeringStats => '統計';

  @override
  String get offeringRow => '奉獻';

  @override
  String offeringOf(String name) {
    return '$name的奉獻';
  }

  @override
  String get statsAverage => '平均每次';

  @override
  String get statsNoData => '沒有資料';

  @override
  String offeringRemindLate(String names, int days) {
    return '$names沒有提醒，負責回報的人只能填最近 $days 天';
  }

  @override
  String get offeringFill => '填寫奉獻';

  @override
  String get offeringExport => '匯出';

  @override
  String offeringStatsWeeks(int count) {
    return '最近 $count 週';
  }

  @override
  String get offeringCsvFile => '奉獻.csv';

  @override
  String get offeringCsvDate => '日期';

  @override
  String get offeringCsvGroup => '聚會';

  @override
  String get offeringCsvType => '類型';

  @override
  String get offeringCsvAmount => '金額';

  @override
  String get offeringCsvBy => '填寫人';

  @override
  String get offeringStatsMonths => '依月';

  @override
  String get offeringStatsYears => '依年';

  @override
  String get offeringDeletedService => '已刪除的聚會';

  @override
  String offeringTypesFull(int count) {
    return '奉獻類型最多 $count 個';
  }

  @override
  String get calNationalHolidays => '國定假日';

  @override
  String get calNationalHoliday => '國定假日';

  @override
  String get calFeasts => '以色列節期';

  @override
  String get holidayObserved => '補假';

  @override
  String feastSunsets(String from, String to) {
    return '$from 日落 – $to 日落';
  }

  @override
  String get feastPassover => '逾越節';

  @override
  String get feastUnleavenedBread => '無酵節';

  @override
  String get feastFirstFruits => '初熟節';

  @override
  String get feastPentecost => '五旬節';

  @override
  String get feastTrumpets => '吹角節';

  @override
  String get feastAtonement => '贖罪日';

  @override
  String get feastTabernacles => '住棚節';

  @override
  String get countryOrRegion => '國家或地區';

  @override
  String get countryTW => '台灣';

  @override
  String get countryHK => '香港';

  @override
  String get countryMO => '澳門';

  @override
  String get countryCN => '中國大陸';

  @override
  String get countrySG => '新加坡';

  @override
  String get countryMY => '馬來西亞';

  @override
  String get countryUS => '美國';

  @override
  String get countryCA => '加拿大';

  @override
  String get countryJP => '日本';

  @override
  String get countryKR => '南韓';

  @override
  String get countryDE => '德國';

  @override
  String get countryGB => '英國';

  @override
  String get countryAU => '澳洲';

  @override
  String get countryOther => '其他';

  @override
  String get holidaySources => '國定假日：行政院人事行政總處（CC BY 4.0）、holidays（MIT）。以色列節期：Hebcal（CC BY 4.0）。';

  @override
  String dutyRemoveTitle(String name) {
    return '刪除「$name」';
  }

  @override
  String get dutyRemoveAhead => '未來的服事表也移除';

  @override
  String get dutyRemoveAheadFooter => '今天和以前的不變，排到的同工會收到通知';

  @override
  String dutyRemoveKeptFooter(String name) {
    return '已經排好的服事表會留著「$name」';
  }

  @override
  String dutyRemoveFromCount(int count) {
    return '明天起有 $count 天';
  }

  @override
  String dutyRemovedFromDays(String name, int count) {
    return '已刪除「$name」，也從 $count 天的服事表移除';
  }

  @override
  String get dutyRemoveUndoChanged => '服事表後來改過，沒有復原';

  @override
  String get planRemoveDuty => '移除服事項目';

  @override
  String get planRemoveDutyGone => '設定裡沒有，服事表上還有';

  @override
  String planRemoveDutySet(String service) {
    return '$service的服事項目';
  }

  @override
  String planRemoveDutyDays(int count) {
    return '$count 天';
  }

  @override
  String planRemoveDutyTitle(String name) {
    return '移除「$name」';
  }

  @override
  String get selectAll => '全選';

  @override
  String get selectNone => '全不選';

  @override
  String get planRemoveDutyHeader => '明天起排好的服事表';

  @override
  String get planRemoveDutyFooter => '今天和以前的服事表不會變';

  @override
  String planRemoveDutyFrom(int count) {
    return '從 $count 天移除';
  }

  @override
  String planRemovedFromDays(int count, String name) {
    return '已從 $count 天移除「$name」';
  }

  @override
  String get planRemoveDutyNone => '明天起還沒有排好的服事表';

  @override
  String importDutyRenamed(int count, String from, String to) {
    return '已把 $count 天的「$from」改成「$to」';
  }

  @override
  String sharedImages(int count) {
    return '$count 張圖片';
  }

  @override
  String sharedImagesExtra(int max) {
    return '一次最多 $max 張，多的沒有傳過來';
  }

  @override
  String sharedImagesUnreadable(int count) {
    return '有 $count 張圖片打不開，沒有傳過來';
  }

  @override
  String get sharedFileExtra => '一次只能匯入一個檔案，其他的沒有傳過來';

  @override
  String get sharedImportFor => '哪個聚會的服事表';

  @override
  String get sharedImportRead => '辨識';

  @override
  String get sharedImportSignIn => '登入後就能匯入剛才的圖片';

  @override
  String get sharedImportSignInFile => '登入後就能匯入剛才的檔案';

  @override
  String get sharedImportCannot => '能安排服事的人才能匯入服事表，請找教會的管理員';

  @override
  String get sharedImportNoChurch => '要先加入教會，才能匯入服事表。加入後再把圖片分享過來就好。';

  @override
  String get sharedImportNoChurchFile => '要先加入教會，才能匯入服事表。加入後再把檔案分享過來就好。';

  @override
  String get sharedImportJoin => '加入教會';

  @override
  String get importDutiesNoMatch => '還沒對到的服事項目';

  @override
  String importWhichDuty(String name) {
    return '「$name」是哪一項';
  }

  @override
  String get importOtherDuties => '其他服事項目';

  @override
  String importOnlyTheseDays(String name) {
    return '只在這幾天加「$name」';
  }

  @override
  String get importOnlyTheseNote => '只在這幾天加';

  @override
  String importDutyAdded(String role, String service) {
    return '已新增「$role」到$service的服事項目';
  }

  @override
  String get importReplaces => '會取代原本排的人';

  @override
  String importMatchedCount(int count) {
    return '$count 個';
  }

  @override
  String get importAddedStaff => '新增同工';

  @override
  String get importOnceDetail => '只寫名字，不會新增同工';

  @override
  String importConfirmFirst(int count) {
    return '還有 $count 項要確認';
  }

  @override
  String get importPhoto => '照片';

  @override
  String get originalFile => '原檔';

  @override
  String get originalFileNoApp => '找不到可以開這個檔案的 App';

  @override
  String get importUnfinished => '匯入還沒完成';

  @override
  String get importContinue => '繼續';

  @override
  String get importContinueLast => '繼續上次的匯入';

  @override
  String importDateRange(String first, String last) {
    return '$first–$last';
  }

  @override
  String importApplyDays(int days) {
    return '匯入 $days 天';
  }

  @override
  String importSkipDuty(String name) {
    return '不匯入「$name」';
  }

  @override
  String importDutySkipped(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 天的「$name」都不匯入',
      one: '1 天的「$name」不匯入',
    );
    return '$_temp0';
  }

  @override
  String get importDutiesSkipped => '不匯入的服事項目';

  @override
  String importEventsRead(int count) {
    return '讀到 $count 個活動';
  }

  @override
  String importPickName(String name) {
    return '選$name';
  }

  @override
  String importPickFor(String from, String to) {
    return '「$from」選$to';
  }

  @override
  String importNameChanged(String from, String to) {
    return '已把「$from」改成「$to」';
  }

  @override
  String get rosterCopyText => '複製文字';

  @override
  String copyTextTitle(String name) {
    return '$name服事表';
  }

  @override
  String copyTextLine(String label, String value) {
    return '$label：$value';
  }

  @override
  String copyTextTagged(String date, String tag) {
    return '$date・$tag';
  }

  @override
  String get copyTextNext => '下次';

  @override
  String get copyTextPickDates => '自訂';

  @override
  String get copyTextButton => '複製';

  @override
  String get copyTextDone => '已複製服事表';

  @override
  String get copyTextNoneThisMonth => '這個月沒有服事表';

  @override
  String get copyTextNone => '接下來沒有服事表';

  @override
  String get copyTextNothingPicked => '還沒選日期';

  @override
  String get shareRosterTitle => '分享服事表';

  @override
  String get shareRosterImage => '圖片';

  @override
  String get shareRosterText => '文字';

  @override
  String get shareRosterTable => '表格';

  @override
  String get shareRosterRange => '範圍';

  @override
  String shareRosterUntil(String month) {
    return '到$month';
  }

  @override
  String get shareRosterPasteHint => '可以貼到 Excel 或 Google 試算表';

  @override
  String get shareRosterSaveCsv => '存成 CSV 檔';

  @override
  String get rosterTableDate => '日期';

  @override
  String get rosterTableWeekday => '星期';

  @override
  String get rosterTableTopic => '主題、特別活動';

  @override
  String shareRosterFileRange(String from, String to) {
    return '$from到$to';
  }

  @override
  String shareRosterNext(String date) {
    return '下次・$date';
  }

  @override
  String get shareRosterNext7Days => '接下來 7 天';

  @override
  String shareRosterMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 個月',
    );
    return '$_temp0';
  }

  @override
  String shareRosterPrevMonths(int count) {
    return '前 $count 個月';
  }

  @override
  String shareRosterNextMonths(int count) {
    return '後 $count 個月';
  }

  @override
  String get shareRosterNone => '這段時間沒有服事表';

  @override
  String get shareRosterTooMany => '天數太多，請選短一點的範圍';

  @override
  String shareRosterShareCount(int count) {
    return '分享 $count 張';
  }

  @override
  String rosterImagePart(String range, int part, int count) {
    return '$range（$part/$count）';
  }

  @override
  String rosterImageDates(String from, String to) {
    return '$from－$to';
  }

  @override
  String get shareRosterFullScreen => '以全螢幕檢視';

  @override
  String get heardFromQuestion => '你從哪裡知道馬大別忙？';

  @override
  String get heardFromFriend => '朋友或其他教會介紹';

  @override
  String get heardFromChatGroup => 'LINE 或 WhatsApp 群組';

  @override
  String get heardFromSearch => 'Google 搜尋';

  @override
  String heardFromStoreSearch(String store) {
    String _temp0 = intl.Intl.selectLogic(
      store,
      {
        'appStore': 'App Store 搜尋',
        'googlePlay': 'Google Play 搜尋',
        'other': 'App Store 或 Google Play 搜尋',
      },
    );
    return '$_temp0';
  }

  @override
  String get heardFromOther => '其他';

  @override
  String get heardFromSkip => '略過';

  @override
  String get adminHeardFrom => '從哪裡知道';

  @override
  String homeWidgetInDays(String days) {
    return '$days 天後';
  }

  @override
  String homeWidgetMoreDuties(String names, String count, String others) {
    String _temp0 = intl.Intl.selectLogic(
      others,
      {
        'other': '',
      },
    );
    return '$names等 $count 項$_temp0';
  }

  @override
  String homeWidgetOtherDuties(String count) {
    return '另有 $count 項';
  }

  @override
  String get homeWidgetSignedOut => '登入後查看你的服事';

  @override
  String get homeWidgetNoChurch => '打開 App 加入教會';

  @override
  String get homeWidgetStale => '打開 App 更新服事';
}

/// The translations for Chinese, using the Han script (`zh_Hans`).
class L10nZhHans extends L10nZh {
  L10nZhHans() : super('zh_Hans');

  @override
  String get appName => '马大别忙';

  @override
  String get tabHome => '首页';

  @override
  String get tabRosters => '服事表';

  @override
  String get tabCalendar => '行事历';

  @override
  String get tabSettings => '设置';

  @override
  String get undo => '撤销';

  @override
  String get cancel => '取消';

  @override
  String get save => '保存';

  @override
  String get done => '完成';

  @override
  String get refresh => '刷新';

  @override
  String get retry => '重试';

  @override
  String get search => '搜索';

  @override
  String get clear => '清除';

  @override
  String get selected => '已选择';

  @override
  String get close => '关闭';

  @override
  String get add => '添加';

  @override
  String get delete => '删除';

  @override
  String get edit => '编辑';

  @override
  String get deleted => '已删除';

  @override
  String deletedName(String name) {
    return '已删除“$name”';
  }

  @override
  String get loadFailed => '加载失败，请检查网络后再试一次';

  @override
  String get saveFailed => '没有保存成功，请检查网络后再试一次';

  @override
  String get noPermission => '你没有权限做这件事';

  @override
  String get comingSoon => '还在开发中';

  @override
  String get signInWithGoogle => '使用 Google 登录';

  @override
  String get signInWithApple => '通过 Apple 登录';

  @override
  String get signInWithEmail => '用邮箱登录';

  @override
  String get copyPageUrl => '复制链接';

  @override
  String get pageUrlCopied => '已复制链接，粘贴到 Safari 或 Chrome 打开';

  @override
  String get openInSafariTitle => '要用网页版，请改用 Safari 打开';

  @override
  String get openInChromeTitle => '要用网页版，请改用 Chrome 打开';

  @override
  String get openOutsideMenu => '点右上角“⋯”';

  @override
  String get openOutsideChoose => '选“在外部浏览器打开”';

  @override
  String get openOutsideNotFound => '找不到的话';

  @override
  String get openInChrome => '用 Chrome 打开';

  @override
  String get signInWithEmailHere => '在这里用邮箱登录';

  @override
  String get getAppOnPhone => '手机上请用 App';

  @override
  String get orSignInOnWeb => '或在网页登录';

  @override
  String get loginTagline => '马大！马大！你为许多的事思虑烦扰，\n但是不可少的只有一件；\n马利亚已经选择那上好的福分，\n是不能夺去的。';

  @override
  String get loginTaglineSource => '路加福音 10:41–42（和合本）';

  @override
  String loginInvitedTo(String church) {
    return '受邀加入“$church”';
  }

  @override
  String getAppInvited(String church) {
    return '邀请你加入“$church”';
  }

  @override
  String getAppFrom(String store) {
    return '从 $store 下载';
  }

  @override
  String get getAppThenInvite => '装好后，再点一次邀请链接';

  @override
  String get getAppThenChurch => '装好后，再点一次教会网址';

  @override
  String get useWebVersion => '用网页版';

  @override
  String get email => '邮箱';

  @override
  String get password => '密码';

  @override
  String get yourName => '你的名字';

  @override
  String get yourFullName => '你的全名';

  @override
  String get yourNameFooter => '显示在服事表上，建议用全名';

  @override
  String get signIn => '登录';

  @override
  String get register => '注册';

  @override
  String get createAccount => '注册新账号';

  @override
  String get haveAccount => '已经有账号？登录';

  @override
  String get forgotPassword => '忘记密码';

  @override
  String resetSent(String email) {
    return '重设密码的邮件已发送到 $email';
  }

  @override
  String get errInvalidCredential => '邮箱或密码不对';

  @override
  String get errEmailInUse => '这个邮箱已经注册过了，请直接登录或用 Google 登录';

  @override
  String get errWeakPassword => '密码至少要 6 个字符';

  @override
  String get errInvalidEmail => '邮箱格式不对';

  @override
  String get errNeedsLink => '这个邮箱已经有账号。请用原本的方式登录，登录后会自动关联在一起。';

  @override
  String get errTooMany => '尝试太多次，请稍后再试';

  @override
  String get errLastAdmin => '教会至少要有一位管理员';

  @override
  String get errNetwork => '连不上网络，请检查后再试一次';

  @override
  String get errUnknown => '没有成功，请再试一次';

  @override
  String get nameRequired => '请输入名字';

  @override
  String get emailRequired => '请输入邮箱';

  @override
  String get verifyEmailTitle => '到邮箱点击验证链接';

  @override
  String verifyEmailBody(String email) {
    return '验证邮件已发送到 $email。点击邮件里的链接后，回到这里就会自动继续。';
  }

  @override
  String get verifyEmailNoMail => '没收到？看看垃圾邮件，或重新发送一次。';

  @override
  String get verifyResend => '重新发送验证邮件';

  @override
  String get verifyResent => '已重新发送';

  @override
  String get welcomeTitle => '加入你的教会';

  @override
  String get welcomeBody => '请向教会的管理员要邀请链接';

  @override
  String signedInWith(String method) {
    return '当前用 $method 登录';
  }

  @override
  String get switchAccount => '换个账号登录';

  @override
  String get createChurch => '创建新教会';

  @override
  String get signOut => '退出登录';

  @override
  String get churchName => '教会名称';

  @override
  String get createChurchVerifyFirst => '验证邮箱后才能创建教会';

  @override
  String get create => '创建';

  @override
  String get errDuplicateName => '教会里已经有人叫这个名字';

  @override
  String joinTitle(String church) {
    return '加入“$church”';
  }

  @override
  String get join => '加入';

  @override
  String get pasteInviteLink => '粘贴邀请链接';

  @override
  String get inviteLinkLabel => '邀请链接';

  @override
  String get pasteContinue => '继续';

  @override
  String get inviteLinkInName => '这是邀请链接，要加入这间教会吗？';

  @override
  String get inviteLinkNo => '清除';

  @override
  String get notInviteLink => '这不是邀请链接';

  @override
  String get errNameIsUrl => '教会名称不能是网址';

  @override
  String joined(String church) {
    return '已加入“$church”';
  }

  @override
  String alreadyMember(String church) {
    return '你已经是“$church”的同工';
  }

  @override
  String get errInviteInvalid => '找不到这个邀请，请向管理员要新的邀请';

  @override
  String get errInviteExpired => '这个邀请已过期，请向管理员要新的邀请';

  @override
  String get errChurchClosed => '这间教会已停用';

  @override
  String churchSuspendedTitle(String church) {
    return '“$church”已停用';
  }

  @override
  String get churchSuspendedBody => '有问题请联系教会的管理员';

  @override
  String churchDeletedTitle(String church) {
    return '“$church”已删除';
  }

  @override
  String churchDeletedBody(String date) {
    return '管理员可以在 $date 前恢复';
  }

  @override
  String get churchDeletedExpired => '已经超过 30 天，不能再恢复了';

  @override
  String get closedJoinOther => '要加入其他教会，点管理员给的邀请链接';

  @override
  String get churchUnavailable => '无法打开这间教会';

  @override
  String get churchOfflineTitle => '离线中';

  @override
  String get churchOfflineBody => '连上网络就会打开这间教会';

  @override
  String get restoreChurch => '恢复教会';

  @override
  String get churchRestored => '教会已恢复';

  @override
  String get switchChurch => '切换教会';

  @override
  String get myServicesTitle => '我接下来的服事';

  @override
  String get noUpcomingServices => '接下来没有你的服事';

  @override
  String get viewRosters => '看服事表';

  @override
  String get gettingStarted => '开始使用';

  @override
  String get inviteMembers => '邀请同工';

  @override
  String get gettingStartedInviteBody => '创建邀请链接，发给同工';

  @override
  String get gettingStartedServices => '设置聚会';

  @override
  String get gettingStartedServicesBody => '星期几、要安排哪些服事';

  @override
  String get nobodyYet => '待定';

  @override
  String get noServicesConfigured => '还没有设置聚会';

  @override
  String get setUpServices => '设置聚会';

  @override
  String get noRostersAhead => '接下来没有聚会';

  @override
  String get rostersNobodyArranged => '还没有安排任何人';

  @override
  String get rostersStartArranging => '开始安排';

  @override
  String get rostersImportPhoto => '导入服事表';

  @override
  String get today => '今天';

  @override
  String get tomorrow => '明天';

  @override
  String get offlineShowingCached => '离线中，显示上次的数据';

  @override
  String dutyCount(int count) {
    return '$count 项服事';
  }

  @override
  String get addDuty => '添加服事项目';

  @override
  String get addDutyFirst => '添加项目';

  @override
  String get dutyName => '服事项目名称';

  @override
  String get removeDuty => '这一天没有这项服事';

  @override
  String dutyRemoved(String duty) {
    return '已移除$duty';
  }

  @override
  String get swipeToDelete => '左滑删除';

  @override
  String get holdToMoveSwipeToDelete => '按住拖动排序，左滑删除';

  @override
  String get rosterNote => '备注';

  @override
  String get addRosterNote => '添加备注';

  @override
  String get rosterHasNote => '有备注';

  @override
  String get noteAddFile => '添加文件';

  @override
  String get noteFilesFooter => '最多 5 个文件，每个 20 MB 以内\n服事过后 30 天自动删除';

  @override
  String noteFileTooBig(String name) {
    return '“$name”超过 20 MB';
  }

  @override
  String noteFileFailed(String name) {
    return '“$name”没有上传成功';
  }

  @override
  String noteRemoveFile(String name) {
    return '移除“$name”';
  }

  @override
  String get noteTooManyFiles => '最多 5 个文件';

  @override
  String dutyUpdated(String duty) {
    return '已更新$duty';
  }

  @override
  String get pickerServes => '建议';

  @override
  String get pickerOthers => '其他同工';

  @override
  String pickerOthersCount(int count) {
    return '其他同工（$count）';
  }

  @override
  String get pickerEveryone => '所有同工';

  @override
  String get pickerSwapDay => '和别的周交换';

  @override
  String get pickerOne => '选一位';

  @override
  String get pickerSeveral => '选多位';

  @override
  String get holdReplacePerson => '换人';

  @override
  String pickerOffList(String duty) {
    return '从$duty名单移除';
  }

  @override
  String get pickerLeaveEmpty => '先空着';

  @override
  String pickerAddStaff(String name) {
    return '新增同工“$name”';
  }

  @override
  String get pickerAddStaffDetail => '之后加入，就接得到排好的服事';

  @override
  String pickerOnce(String name) {
    return '临时排“$name”';
  }

  @override
  String get pickerSearchHint => '搜索所有同工';

  @override
  String get pickerSearchHintGroups => '搜索同工或小组';

  @override
  String get pickerSearchAddHint => '搜索或新增同工';

  @override
  String get pickerSearchAddHintGroups => '搜索同工、小组，或新增';

  @override
  String pickerTakeOff(String name, String duty) {
    return '把$name从$duty名单移除';
  }

  @override
  String dutyListRemoved(String duty, String names) {
    return '已从$duty名单移除$names';
  }

  @override
  String get orderSaved => '已更新顺序';

  @override
  String get swap => '交换';

  @override
  String swapWith(String duty) {
    return '和谁交换$duty？';
  }

  @override
  String get swapWhich => '交换哪一位？';

  @override
  String get swapNone => '其他日期没有可以交换的人';

  @override
  String swapped(String a, String b) {
    return '已交换“$a”和“$b”';
  }

  @override
  String moved(String name, String day) {
    return '已把“$name”移到 $day';
  }

  @override
  String get emptySlot => '待定';

  @override
  String removeFromDuty(String duty) {
    return '从$duty移除';
  }

  @override
  String get events => '特别活动';

  @override
  String get eventsUpdated => '已更新特别活动';

  @override
  String get customEvent => '自定义特别活动';

  @override
  String get addEvent => '添加特别活动';

  @override
  String get eventName => '特别活动名称';

  @override
  String get eventColor => '颜色';

  @override
  String get colorName0 => '红';

  @override
  String get colorName1 => '橙';

  @override
  String get colorName2 => '黄';

  @override
  String get colorName3 => '绿';

  @override
  String get colorName4 => '蓝';

  @override
  String get colorName5 => '紫';

  @override
  String get colorName6 => '青绿';

  @override
  String get colorName7 => '粉红';

  @override
  String get colorName8 => '黄绿';

  @override
  String get colorName9 => '棕';

  @override
  String get colorNameGrey => '灰';

  @override
  String get eventTheme => '主题';

  @override
  String themeOf(String date) {
    return '$date的主题';
  }

  @override
  String get themeHint => '讲题、经文…';

  @override
  String get deleteTheme => '删除主题';

  @override
  String get themeUpdated => '已更新主题';

  @override
  String get themeDeleted => '已删除主题';

  @override
  String get name => '名字';

  @override
  String get nameSaved => '已更新名字';

  @override
  String get language => '语言';

  @override
  String get languageSystem => '跟随系统';

  @override
  String get churchInfo => '教会信息';

  @override
  String get manageChurch => '管理教会';

  @override
  String get lineCommunity => 'LINE 社群';

  @override
  String get whatsAppGroup => 'WhatsApp 群组';

  @override
  String get followUs => '关注我们';

  @override
  String get members => '同工';

  @override
  String get invites => '邀请';

  @override
  String get notifications => '通知';

  @override
  String get whatsNewTab => '新功能';

  @override
  String get account => '账号';

  @override
  String get about => '关于马大别忙';

  @override
  String get deleteAccount => '删除账号';

  @override
  String get privacyPolicy => '隐私政策';

  @override
  String get cookieSettings => 'Cookie 设置';

  @override
  String get shareUsage => '分享使用情况';

  @override
  String get shareUsageTitle => '要分享使用情况吗？';

  @override
  String get shareUsageBody => '如果同意，我们会用 Google Analytics 统计 App 的使用情况。之后可以在“关于马大别忙”中更改。';

  @override
  String get shareUsageDecline => '不同意';

  @override
  String get shareUsageAgree => '同意';

  @override
  String get termsOfService => '服务条款';

  @override
  String get developer => '开发';

  @override
  String get components => '组件';

  @override
  String get testCrash => '测试崩溃';

  @override
  String get operatorConsole => '平台后台';

  @override
  String get leaveChurch => '退出教会';

  @override
  String leaveChurchTitle(String church) {
    return '退出“$church”？';
  }

  @override
  String get leaveChurchBody => '需要重新邀请才能回来';

  @override
  String get leaveChurchCalendar => '教会的 Google 日历是你连接的，退出后会断开连接';

  @override
  String get leave => '退出教会';

  @override
  String leftChurch(String church) {
    return '已退出“$church”';
  }

  @override
  String get adminCannotLeave => '要退出教会，先把管理员交给别人';

  @override
  String get churchLogo => '教会 logo';

  @override
  String get uploadLogo => '上传 logo';

  @override
  String get changeLogo => '更换 logo';

  @override
  String get logoUploaded => '已更新 logo';

  @override
  String get logoTooLarge => '图片太大了，请选 1 MB 以下的图片';

  @override
  String get logoNotImage => '请选一张图片';

  @override
  String memberCount(int count) {
    return '$count 位同工';
  }

  @override
  String get membersOnlyYou => '还没有其他同工';

  @override
  String get deleteChurch => '删除教会';

  @override
  String deleteChurchTitle(String church) {
    return '删除“$church”？';
  }

  @override
  String get deleteChurchBody => '所有同工都看不到这间教会。30 天内可以恢复，之后数据会永久删除。';

  @override
  String get roleAdmin => '管理员';

  @override
  String get role => '身份';

  @override
  String get identityOffice => '行政';

  @override
  String get identityPastor => '牧者';

  @override
  String identityLeadOf(String group) {
    return '$group 负责人';
  }

  @override
  String get identityLead => '负责人';

  @override
  String get identityServiceLead => '聚会负责人';

  @override
  String get canAdmin => '什么都能管';

  @override
  String get canOffice => '排所有服事表、改所有活动和同工，不能给身份、改设置';

  @override
  String canServiceLead(String service) {
    return '排$service的服事表、加入和移出它的同工';
  }

  @override
  String get canPastor => '排负责聚会的服事表、加入和移出同工，看这些聚会的人数';

  @override
  String canMinistryLead(String ministry) {
    return '管$ministry的活动，排它们的服事';
  }

  @override
  String get addIdentity => '新增身份';

  @override
  String pastorRemoved(String name, String service) {
    return '已把$name移出$service的负责人';
  }

  @override
  String pastorAddedBack(String name, String service) {
    return '已把$name加回$service的负责人';
  }

  @override
  String get notifRosterOversightLed => '负责聚会的服事表变动';

  @override
  String identityRemoved(String identity) {
    return '已移除“$identity”';
  }

  @override
  String identityAdded(String identity) {
    return '已加上“$identity”';
  }

  @override
  String get wholeChurch => '全教会';

  @override
  String get groupsTitle => '聚会与事工';

  @override
  String get groupsSub => '服事项目、负责人、同工';

  @override
  String get ministries => '事工';

  @override
  String get addMinistry => '新增事工';

  @override
  String get ministriesFooter => '时间不固定、在行事历上排活动的，例如多媒体、布置。';

  @override
  String get ministriesFooterReorder => '时间不固定、在行事历上排活动的，例如多媒体、布置。按住拖动排序。';

  @override
  String get ministryName => '事工名称';

  @override
  String get dutyOthers => '其他人';

  @override
  String get dutyTakesMany => '多人服事';

  @override
  String get deleteMinistry => '删除事工';

  @override
  String ministryDeleted(String name) {
    return '已删除“$name”';
  }

  @override
  String get leads => '负责人';

  @override
  String get noLeads => '还没有负责人';

  @override
  String get assignLead => '指派负责人';

  @override
  String get groupStaff => '同工';

  @override
  String groupStaffTitle(String group) {
    return '$group的同工';
  }

  @override
  String groupStaffCount(int count) {
    return '$count 人';
  }

  @override
  String get noGroupStaff => '还没有同工';

  @override
  String removeFromGroup(String group) {
    return '移出$group';
  }

  @override
  String addedToGroup(String name, String group) {
    return '已把$name加为$group同工';
  }

  @override
  String removedFromGroup(String name, String group) {
    return '已把$name移出$group';
  }

  @override
  String get myGroups => '我负责的';

  @override
  String get eventGroup => '属于';

  @override
  String eventOfGroup(String group) {
    return '$group的活动';
  }

  @override
  String get calFilter => '显示与筛选';

  @override
  String get calFilterMine => '跟我有关的';

  @override
  String get calFilterAll => '全部';

  @override
  String calFilterSummary(String name, int count, int others) {
    String _temp0 = intl.Intl.pluralLogic(
      others,
      locale: localeName,
      other: '',
    );
    return '$name 等 $count 个$_temp0';
  }

  @override
  String calFilterColorChanged(String name, String color) {
    return '$name改成$color';
  }

  @override
  String calFilterSmallGroups(int count) {
    return '含 $count 个小组';
  }

  @override
  String get removeShort => '移除';

  @override
  String removeIdentityLabel(String identity) {
    return '移除“$identity”';
  }

  @override
  String get moveOutShort => '移出';

  @override
  String removeFromGroupLabel(String name, String group) {
    return '把$name移出$group';
  }

  @override
  String get addGroupStaff => '加入同工';

  @override
  String get zones => '所属聚会与服事';

  @override
  String get removeMember => '移除同工';

  @override
  String removeMemberTitle(String name) {
    return '移除“$name”？';
  }

  @override
  String removeConnectorBody(String name) {
    return 'Google 日历是$name连接的，移除后会断开连接。要继续同步，请先改由你连接。';
  }

  @override
  String get removeAndDisconnect => '移除并断开连接';

  @override
  String memberRemoved(String name) {
    return '已移除“$name”';
  }

  @override
  String get memberSaved => '已保存';

  @override
  String get searchMembers => '搜索同工';

  @override
  String get noMembersFound => '找不到这位同工';

  @override
  String get you => '你';

  @override
  String get inviteCreate => '创建邀请链接';

  @override
  String get inviteLinks => '邀请链接';

  @override
  String get inviteChurchOnly => '只加入教会';

  @override
  String get inviteCopy => '复制链接';

  @override
  String get inviteCopied => '已复制邀请链接';

  @override
  String get copyByHand => '无法自动复制，请选择下面的文字自己复制';

  @override
  String get inviteShare => '分享';

  @override
  String get inviteRevoke => '停用';

  @override
  String get inviteRevoked => '已停用，这个链接不能再用来加入';

  @override
  String inviteExpiresOn(String date) {
    return '$date 到期';
  }

  @override
  String get inviteNone => '还没有邀请链接';

  @override
  String inviteMessage(String church, String link) {
    return '邀请你加入“$church”\n$link';
  }

  @override
  String get servicesTitle => '聚会';

  @override
  String get serviceAdd => '添加聚会';

  @override
  String get deleteService => '删除聚会';

  @override
  String deleteServiceTitle(String name) {
    return '删除“$name”？';
  }

  @override
  String deleteServiceArranged(int count) {
    return '已经排好的 $count 天服事表会一起删除';
  }

  @override
  String get serviceName => '聚会名称';

  @override
  String get weekday => '星期';

  @override
  String dutyPeopleCount(int count) {
    return '$count 人';
  }

  @override
  String get templateDuties => '服事项目';

  @override
  String get commonEvents => '常用特别活动';

  @override
  String get rename => '改名';

  @override
  String get remove => '移除';

  @override
  String get saved => '已保存';

  @override
  String get weekday1 => '周一';

  @override
  String get weekday2 => '周二';

  @override
  String get weekday3 => '周三';

  @override
  String get weekday4 => '周四';

  @override
  String get weekday5 => '周五';

  @override
  String get weekday6 => '周六';

  @override
  String get weekday7 => '周日';

  @override
  String weekdayRange(String from, String to) {
    return '$from到$to';
  }

  @override
  String get deleteAccountTitle => '删除你的账号？';

  @override
  String get deleteAccountBody => '你会退出所有教会，账号与个人资料会被删除且无法恢复。服事表上的名字会保留。';

  @override
  String deleteAccountCalendar(String church) {
    return '“$church”的 Google 日历是你连接的，删除账号后会断开连接';
  }

  @override
  String deleteAccountLastAdmin(String churches) {
    return '你是“$churches”唯一的管理员，请先把管理员交给别的同工';
  }

  @override
  String deleteAccountChurchesToo(String churches, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '“$churches”只有你一个人，会跟账号一起删除。',
    );
    return '$_temp0';
  }

  @override
  String get goToMembers => '前往同工';

  @override
  String get accountDeleted => '账号已删除';

  @override
  String get adminSearchHint => '教会名称或 ID';

  @override
  String get adminNoChurches => '找不到教会';

  @override
  String adminChurchCount(int count) {
    return '共 $count 间';
  }

  @override
  String get adminShowMore => '显示更多';

  @override
  String get adminStats => '统计';

  @override
  String get adminChurches => '教会';

  @override
  String get adminRename => '改名';

  @override
  String get adminMakeAdmin => '设为管理员';

  @override
  String get adminRevokeAdmin => '取消管理员';

  @override
  String adminRevokedAdmin(String name) {
    return '已取消“$name”的管理员';
  }

  @override
  String adminMadeAdmin(String name) {
    return '已把“$name”设为管理员';
  }

  @override
  String get adminSuspend => '停用教会';

  @override
  String get adminReopen => '重新启用教会';

  @override
  String adminSuspendTitle(String church) {
    return '停用“$church”？';
  }

  @override
  String get adminSuspendBody => '所有同工会立刻看到停用画面';

  @override
  String get statusActive => '使用中';

  @override
  String get statusSuspended => '已停用';

  @override
  String get statusDeleted => '已删除';

  @override
  String get statsUsers => '帐号';

  @override
  String get statsChurches => '教会';

  @override
  String get statsMembers => '成员';

  @override
  String get statsActiveUsers => '7 天内打开过的人';

  @override
  String get statsChurchesEditing => '7 天内改过服事表的教会';

  @override
  String get statsNone => '还没有统计数据';

  @override
  String get statsMoreInConsole => '使用行为与错误详情在 Firebase console';

  @override
  String get notifReminder => '服事提醒';

  @override
  String get notifReminderWeeklySub => '每周一，列出这周的服事';

  @override
  String notifReminderDayBeforeSub(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '服事前 $days 天提醒你',
      one: '服事前一天提醒你',
    );
    return '$_temp0';
  }

  @override
  String notifReminderBothSub(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '每周一，和服事前 $days 天',
      one: '每周一，和服事前一天',
    );
    return '$_temp0';
  }

  @override
  String get notifReminderWeekly => '每周一';

  @override
  String get notifReminderDaysLead => '服事前';

  @override
  String notifReminderDaysTrail(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '天',
    );
    return '$_temp0';
  }

  @override
  String notifReminderTimeFooter(int first, int last) {
    return '可以两个都选。天数 $first 到 $last';
  }

  @override
  String get notifReminderHour => '提醒时间';

  @override
  String hourMorning(int hour) {
    return '早上 $hour 点';
  }

  @override
  String get hourMidnight => '凌晨 12 点';

  @override
  String hourDawn(int hour) {
    return '凌晨 $hour 点';
  }

  @override
  String get hourNoon => '中午 12 点';

  @override
  String hourAfternoon(int hour) {
    return '下午 $hour 点';
  }

  @override
  String hourEvening(int hour) {
    return '晚上 $hour 点';
  }

  @override
  String get notifRosterChange => '服事表变动';

  @override
  String get notifRosterOversight => '每个聚会的服事表变动';

  @override
  String get notifRosterChangeSub => '你被排入或移出服事时';

  @override
  String get notifMemberJoined => '同工加入';

  @override
  String get notifMemberJoinedSub => '有人用邀请加入教会时';

  @override
  String get notifMemberLeft => '同工退出';

  @override
  String get notifMemberLeftSub => '有人退出教会时';

  @override
  String get notifThisChurch => '这间教会的通知';

  @override
  String get notifPermissionOff => '通知已关闭，请到系统设置开启';

  @override
  String get notifEnable => '开启通知';

  @override
  String get notifAskTitle => '被排到服事时通知你';

  @override
  String get notifAskBody => '服事表有变动时也会通知，每周一晚上提醒这周的服事';

  @override
  String get notifNextTitle => '每次服事前提醒你';

  @override
  String notifNextBody(String date) {
    return '服事表有变动也会通知。你下次服事是$date';
  }

  @override
  String get notifNextBodyToday => '服事表有变动也会通知。你下次服事是今天';

  @override
  String get notifSeenByArrangers => '排服事的人看得到你有没有开启通知';

  @override
  String notifRosterSeenByArrangers(String kind) {
    return '排服事的人看得到你有没有开启“$kind”通知';
  }

  @override
  String get notifAskLater => '稍后再说';

  @override
  String get notifCardHide => '不再显示';

  @override
  String get notifOpenSettings => '到系统设置开启通知';

  @override
  String get notifNotAllowed => '通知还没开启。弹出询问时，请点“允许”。';

  @override
  String get notifRegisterFailed => '通知还没设置好，下次打开 App 时会再试';

  @override
  String get notifTroubleTitle => '通知还没开好';

  @override
  String get notifTroubleRetry => '再试一次';

  @override
  String get notifTroubleOther => '这部手机目前没办法开启通知，更新 App 后再试试';

  @override
  String get pushView => '查看';

  @override
  String nameTaken(String name) {
    return '教会里已经有人叫「$name」';
  }

  @override
  String get staffDuties => '服事项目';

  @override
  String get joinService => '加入聚会';

  @override
  String leaveService(String service) {
    return '移出$service';
  }

  @override
  String get noneChosen => '无';

  @override
  String zoneSwitch(String service) {
    return '$service的同工';
  }

  @override
  String zoneLeft(String service) {
    return '不再属于$service';
  }

  @override
  String renameNoAccount(String name) {
    return '$name是没有账号的同工';
  }

  @override
  String get eventRosterGone => '找不到这个活动的服事表';

  @override
  String get eventRoster => '服事表';

  @override
  String eventRosterPeople(int count) {
    return '$count 人';
  }

  @override
  String get arrangeEventRoster => '安排服事';

  @override
  String get eventNameFirst => '请先输入名称';

  @override
  String get eventRosterEmpty => '还没有服事项目';

  @override
  String get addEventStaff => '添加同工';

  @override
  String get copyDuties => '沿用其他活动';

  @override
  String get copyDutiesHeader => '沿用哪一场的服事项目';

  @override
  String get copyDutiesNone => '还没有其他活动的服事表';

  @override
  String dutiesCopied(int count) {
    return '已加入 $count 个服事项目';
  }

  @override
  String get noZoneYet => '你还没有所属聚会，请找管理员设置';

  @override
  String welcomeWaitTitle(String church) {
    return '欢迎加入“$church”';
  }

  @override
  String get welcomeWaitBody => '管理员把你加进聚会后，就能看到服事表了。';

  @override
  String get waitsForZone => '还没设置所属聚会';

  @override
  String waitingForZone(int count) {
    return '$count 位同工还没设置所属聚会';
  }

  @override
  String get inviteZones => '加入后成为这些聚会的同工';

  @override
  String get inviteZonesFooter => '不选的话，对方加入后看不到服事表，要等你把他加进聚会。';

  @override
  String get photoImport => '导入服事表';

  @override
  String get photoImportAction => '导入服事表';

  @override
  String get photoIntro => 'AI 自动识别照片、PDF、Word、Excel';

  @override
  String photoRemaining(int count) {
    return '这个月还剩 $count 次・每月 1 日重算';
  }

  @override
  String get photoTake => '拍照';

  @override
  String get photoPick => '选择照片';

  @override
  String get photoPickFile => '选择文件';

  @override
  String get filePdfTooLarge => 'PDF 超过 20 MB，请改用截图';

  @override
  String get fileOfficeTooLarge => 'Word、Excel 超过 10 MB，请另存为 PDF';

  @override
  String get fileTooMuch => '文件内容太多，请只保留服事表再试';

  @override
  String get fileTooManyPages => '文件超过 10 页，请只保留服事表那几页';

  @override
  String get fileLocked => '文件有密码，请移除密码或改用截图';

  @override
  String get fileUnreadable => '文件打不开，请换一个或改用截图';

  @override
  String get fileFailed => '识别失败，请改用清楚的截图再试';

  @override
  String get fileOfficeUnavailable => '现在读不了 Word、Excel，请另存为 PDF 再试';

  @override
  String photoRecognizing(String elapsed) {
    return '识别中・已过 $elapsed';
  }

  @override
  String get photoRecognizingHint => '通常要 1 分钟左右';

  @override
  String photoStillRecognizing(String elapsed) {
    return '还在识别・已过 $elapsed';
  }

  @override
  String get photoStillRecognizingHint => '比平常久一点，再等一下';

  @override
  String photoChurchLimit(int limit) {
    return '这个月的 $limit 次已经用完，下个月 1 日恢复';
  }

  @override
  String get photoPlatformOff => 'AI 识别这个月暂停，下个月恢复';

  @override
  String get photoTooLarge => '照片太大，请裁剪到只剩表格再试';

  @override
  String get photoFailed => '识别失败，请换一张清楚一点的照片再试';

  @override
  String get photoUnavailable => 'AI 识别暂时不能用，请稍后再试';

  @override
  String get importPreview => '预览';

  @override
  String importFixFirst(int count) {
    return '还有 $count 处要修';
  }

  @override
  String get importNoDay => '看不出是哪一天';

  @override
  String importWhoIs(String name) {
    return '“$name”是谁';
  }

  @override
  String get importAddAllStaff => '找不到的都新增成同工';

  @override
  String importApplied(int count) {
    return '已导入 $count 天';
  }

  @override
  String importEventsHeader(int count) {
    return '活动　已选 $count 个';
  }

  @override
  String get importEventOnCalendar => '日历里已有';

  @override
  String get importEventNoDate => '没有读到日期';

  @override
  String get importSkipEvent => '不导入这个活动';

  @override
  String importApplyBoth(int days, int events) {
    return '导入 $days 天、$events 个活动';
  }

  @override
  String importApplyEvents(int events) {
    return '导入 $events 个活动';
  }

  @override
  String importAppliedBoth(int days, int events) {
    return '已导入 $days 天、$events 个活动';
  }

  @override
  String importAppliedEvents(int events) {
    return '已导入 $events 个活动';
  }

  @override
  String importEventsFailed(String names) {
    return '没有导入：$names';
  }

  @override
  String get importNothing => '服事表里没有读到之后的日期';

  @override
  String get importNotInList => '名单里没有这些人（按原文写入，没有关联账号）';

  @override
  String importNear(String names) {
    return '名单里有很像的：$names';
  }

  @override
  String get importAmbiguous => '不确定是哪一位（没有关联账号）';

  @override
  String get importUnknownDuties => '这个聚会没有这些服事项目';

  @override
  String get importPastDays => '已经过去的日期，没有导入';

  @override
  String get importBadRows => '读不懂的数据';

  @override
  String get jsonHint => '把 AI 的回复整段粘贴在这里';

  @override
  String get next2 => '预览';

  @override
  String get calConnect => '连接 Google 日历';

  @override
  String get calReconnect => '重新连接';

  @override
  String get calNeedsReconnectStaff => '行事历暂时读取不到，请管理员重新连接';

  @override
  String get calPickCalendar => '选择要用的日历';

  @override
  String get calDisconnect => '断开连接';

  @override
  String get calDisconnectTitle => '断开 Google 日历连接？';

  @override
  String get calDisconnectBody => '在 App 新增的和排了服事的活动会留着，其他 Google 日历的活动不再显示';

  @override
  String get calConnectNote => '只会读写你选的那个日历';

  @override
  String get calConnectScopes => 'Google 授权画面的每一项都要勾选';

  @override
  String get calConnectNoteCard => '教会已经在用的话，可以接过来';

  @override
  String get calReconnectGoogle => '重新连接 Google 日历';

  @override
  String get calReconnectNote => '授权已失效，连接后会自动同步';

  @override
  String get calConnectorLeft => '原本连接的人已经不是管理员';

  @override
  String get calConnectorOut => '原本连接的人已离开教会';

  @override
  String get calConnectorWithdrew => '原本连接的人自己断开了';

  @override
  String get calTakeOver => '改由我连接';

  @override
  String get calTakeOverTitle => '改由你连接 Google 日历';

  @override
  String calTakeOverAccountNote(String calendar) {
    return '用其他账号的话，先在 Google 日历把“$calendar”共享给那个账号，权限选“做出更改并查看活动详情”';
  }

  @override
  String calTakeOverNote(String calendar) {
    return '只会读写“$calendar”';
  }

  @override
  String calTakeOverReadonly(String calendar) {
    return '这个账号不能编辑“$calendar”';
  }

  @override
  String get calStillSyncing => '日历仍照常同步';

  @override
  String get calOtherAccount => '换一个账号';

  @override
  String get calTakenOver => 'Google 日历已改由你连接';

  @override
  String calConnectedBy(String name) {
    return '由“$name”连接';
  }

  @override
  String get calConnectedByYou => '由你连接';

  @override
  String get calNotAdminNote => '你已经不是管理员，教会的日历仍用这个账号同步';

  @override
  String get calPickNote => '选好后，活动会和 Google 日历同步';

  @override
  String get calStepAccount => '用教会的 Google 账号登录';

  @override
  String get calStepPermissions => '权限每一项都勾选';

  @override
  String get calStepCalendar => '选教会用的日历';

  @override
  String get calStepCalendarNote => '不要选个人的日历，活动同工都看得到';

  @override
  String get calGoToGoogle => '前往 Google 登录';

  @override
  String get calNotConnectedYet => 'Google 日历还没连接好';

  @override
  String get calTryAgain => '再试一次';

  @override
  String get calConnectLater => '先不连接';

  @override
  String get googleCalendar => 'Google 日历';

  @override
  String get calPrimary => '账号的主要日历';

  @override
  String get calPickFooter => '同工看得到这个日历的所有活动';

  @override
  String get calPrimaryTitle => '要用账号的主要日历吗？';

  @override
  String get calPrimaryBody => '同工看得到里面的所有活动，包括私人行程';

  @override
  String get calPrimaryUse => '使用';

  @override
  String get calNoEvents => '这个月没有活动';

  @override
  String calNoEventsFiltered(String filter) {
    return '这个月没有“$filter”的活动';
  }

  @override
  String get calShowAllEvents => '显示全部活动';

  @override
  String get calNoEventsMine => '这个月没有跟我有关的活动';

  @override
  String get calNoEventsThatDay => '这天没有活动';

  @override
  String get calAllDay => '全天';

  @override
  String get calGoogleOnly => '这个活动要到 Google 日历修改';

  @override
  String get calNewEvent => '添加活动';

  @override
  String get calNewEventGroup => '添加到哪个群组？';

  @override
  String get calEditEvent => '编辑活动';

  @override
  String get calTitle => '活动名称';

  @override
  String get calLocation => '地点';

  @override
  String get calStart => '开始';

  @override
  String get calEnd => '结束';

  @override
  String get calDelete => '删除活动';

  @override
  String calDeleted(String title) {
    return '已删除“$title”';
  }

  @override
  String get calOutOfDate => '没有成功，行事历刚有变动，请确认后再试一次';

  @override
  String get calSaved => '已保存活动';

  @override
  String get calRecurThis => '此活动';

  @override
  String get calRecurFollowing => '此活动及后续活动';

  @override
  String get calRecurAll => '所有活动';

  @override
  String get calRecurDeleteThis => '删除此活动';

  @override
  String get calRecurDeleteFollowing => '删除此活动及后续活动';

  @override
  String get calRecurDeleteAll => '删除所有活动';

  @override
  String get calRecurSaveTitle => '保存重复活动';

  @override
  String get calRecurDeleteTitle => '删除重复活动';

  @override
  String get calPrevMonth => '上个月';

  @override
  String get calNextMonth => '下个月';

  @override
  String get prevMeetingDay => '上一次聚会';

  @override
  String get nextMeetingDay => '下一次聚会';

  @override
  String get calMonthAndList => '月历和列表';

  @override
  String get calHideMonth => '只看列表';

  @override
  String get calPickMonth => '选月份';

  @override
  String get calThisMonth => '这个月';

  @override
  String get calendarSetting => '行事历';

  @override
  String get support => '支持马大别忙';

  @override
  String get supportVerse => '乃要均平，就是要你们的富余，现在可以补他们的不足，使他们的富余，将来也可以补你们的不足，这就均平了。如经上所记：多收的也没有余；少收的也没有缺。';

  @override
  String get supportVerseSource => '哥林多后书 8:14–15（和合本）';

  @override
  String get supportInvite => '让每间教会都能免费使用，有余力的话，欢迎一起分担云端费用。';

  @override
  String get supportTips => '一次性支持';

  @override
  String get supportMonthly => '每月支持';

  @override
  String supportPerMonth(String price) {
    return '$price/月';
  }

  @override
  String get supportRestore => '恢复购买';

  @override
  String get supportRate => '评分支持我们';

  @override
  String supportMonthlyTerms(String store) {
    return '每月自动续订，可以随时在 $store 的订阅设置中取消';
  }

  @override
  String get manageSubscription => '管理订阅';

  @override
  String get supportThanks => '谢谢你的支持';

  @override
  String get supportThanksBody => '你的支持会用来分担马大别忙的云端费用';

  @override
  String get supportPending => '付款处理中';

  @override
  String get supportFailed => '没有完成付款，没有扣款';

  @override
  String get supportUnavailable => '现在无法连接商店，请稍后再试';

  @override
  String get supportComingSoon => 'App 内支持即将开放';

  @override
  String get supporterBadge => '支持者';

  @override
  String get appIcon => 'App 图标';

  @override
  String get appIconSupporterOnly => '每月支持者可以更换 App 图标';

  @override
  String supportMonthlyTermsAndIcons(String store) {
    return '每月支持者可以更换 App 图标。每月自动续订，可以随时在 $store 的订阅设置中取消。';
  }

  @override
  String get appIconDefault => '默认';

  @override
  String get appIconGreen => '绿';

  @override
  String get appIconPurple => '紫';

  @override
  String get appIconNight => '夜';

  @override
  String get goHome => '回首页';

  @override
  String get churchNotFound => '找不到这间教会';

  @override
  String get churchEntryNotMember => '请向管理员要邀请链接';

  @override
  String get churchUrlCopy => '复制教会网址';

  @override
  String get addToHome => '添加到主屏幕';

  @override
  String get addToHomeIosNote => '更换名称或 logo 后，iPhone 上的图标要删除再重新添加';

  @override
  String get addToHomeLater => '稍后再说';

  @override
  String addToHomeDone(String name) {
    return '已添加，之后点手机上的“$name”图标打开';
  }

  @override
  String get addToHomeIntro => '下次点主屏幕的图标，就能打开服事表';

  @override
  String addToHomeBrowserGuide(String device, String browser) {
    return '$device · $browser 教程';
  }

  @override
  String get addToHomeChooseBrowser => '画面不一样？';

  @override
  String get addToHomeChooseGuide => '选择要看的教程';

  @override
  String get addToHomeSafariLayoutTitle => 'Safari 画面';

  @override
  String get addToHomeSafariLayoutHint => '按工具栏上的按钮选';

  @override
  String get addToHomeSafariMoreChoice => '我看到“⋯”';

  @override
  String get addToHomeSafariShareChoice => '我看到共享图标';

  @override
  String get addToHomeSafariMoreShare => '点“⋯”，再选“共享”';

  @override
  String get addToHomeSafariDirectShareHint => '地址栏在上方或下方都可以，请找“方框向上箭头”';

  @override
  String get addToHomeInApp => 'App 内置浏览器';

  @override
  String get addToHomeOtherBrowser => '其他浏览器';

  @override
  String get addToHomeScreenshotNote => '请点浏览器上圈出的按钮';

  @override
  String get addToHomeAddressBar => '地址栏';

  @override
  String get addToHomeChromeShare => '点地址栏旁的分享图标';

  @override
  String get addToHomeChromeShareHint => '不是“⋯”菜单，也不是“分享 Chrome”';

  @override
  String get addToHomeChromeScroll => '看不到时，先把分享面板展开，再往下滑';

  @override
  String get addToHomeSafariShare => '点 Safari 的共享图标';

  @override
  String get addToHomeFirefoxShare => '点地址栏的分享图标';

  @override
  String get addToHomeIpadMore => 'iPad 如果没看到这个选项，先点共享面板中的“更多”';

  @override
  String get addToHomeSelectAdd => '点“添加到主屏幕”';

  @override
  String get addToHomeShareMore => '如果只看到一排图标，先点“查看更多”；旧版可以往下滑';

  @override
  String get addToHomeIosConfirm => '如果有“作为网页 App 打开”开关，请保持开启；最后点右上角的“添加”';

  @override
  String get addToHomeOpenTitle => '回到主屏幕，点新图标打开';

  @override
  String addToHomeMenu(String browser) {
    return '点 $browser 的菜单';
  }

  @override
  String get addToHomeChromeInstall => '安装并创建快捷方式 → 安装';

  @override
  String get addToHomeChromeInstallHint => '旧版可能叫“添加到主屏幕”或“安装应用”。请选“安装”，不是“创建快捷方式”。';

  @override
  String get addToHomeFirefoxInstallHint => '再按手机提示添加；如果只有“添加到主屏幕”，可能只会创建浏览器快捷方式';

  @override
  String get addToHomeTrouble => '找不到“添加到主屏幕”？';

  @override
  String get addToHomeSafariTrouble => '先把共享面板往上拉，查看下方的操作；还是找不到时，点最下方的“编辑操作”查看';

  @override
  String addToHomeExternalTitle(String browser) {
    return '先用 $browser 打开';
  }

  @override
  String addToHomeExternalHint(String browser) {
    return '复制教会网址，再粘贴到 $browser 的地址栏，打开后继续教程';
  }

  @override
  String get addToHomeEmbeddedHint => '你正在 App 里看网页，请先换到手机的浏览器';

  @override
  String get addToHomeUnknownHint => '改用下面的方式';

  @override
  String addToHomeCopiedForBrowser(String browser) {
    return '已复制，请打开 $browser，粘贴到地址栏';
  }

  @override
  String get addToHomePhoneOnly => '请用手机打开教会网址，再添加到主屏幕';

  @override
  String get addToHomeNotificationsAfter => '从主屏幕打开后，在“设置”开启通知，就能收到服事通知';

  @override
  String get addToHomeIosShare => '共享';

  @override
  String get addToHomeIosAdd => '添加';

  @override
  String addToHomeIosOpen(String name) {
    return '点手机上的“$name”图标打开，再登录一次';
  }

  @override
  String get addToHomeAndroidAdd => '添加到主屏幕';

  @override
  String get addToHomeAndroidInstall => '安装';

  @override
  String addToHomeAndroidOpen(String name) {
    return '点手机上的“$name”图标打开';
  }

  @override
  String get addToHomeCardBody => '一点就打开，也收得到服事通知';

  @override
  String get addToHomeCardHide => '不再显示';

  @override
  String get notifNeedsHomeScreen => '先添加到主屏幕，才收得到通知';

  @override
  String get churchLink => '首页链接';

  @override
  String get churchLinkNone => '未设置';

  @override
  String get churchLinkTitle => '标题';

  @override
  String get churchLinkBody => '描述（选填）';

  @override
  String get churchLinkUrl => '链接';

  @override
  String get churchLinkNeedsTitle => '请输入标题';

  @override
  String get churchLinkNeedsHttps => '请输入 https:// 开头的链接';

  @override
  String get churchLinkRemove => '移除首页链接';

  @override
  String get churchLinkRemoved => '已移除首页链接';

  @override
  String get churchLinkOpens => '用浏览器打开';

  @override
  String get linkSource => '每天自动换内容（选填）';

  @override
  String get linkSourceUrl => '内容网址（JSON）';

  @override
  String get linkFetchTime => '每天更新时间';

  @override
  String get linkSourceFooter => '每天在设置的时间换成当天的内容。';

  @override
  String get linkSourceFormat => '格式说明';

  @override
  String linkSourceUpdated(String time) {
    return '上次更新：$time';
  }

  @override
  String linkSourceFailed(String reason) {
    return '上次没有获取到：$reason';
  }

  @override
  String linkSourceFetched(String title) {
    return '已保存，获取到“$title”';
  }

  @override
  String get linkErrTimeout => '对方网站 30 秒内没有响应';

  @override
  String get linkErrTooLarge => '内容超过 64 KB';

  @override
  String get linkErrBadFormat => '内容不是完整的 date、title、body、link JSON';

  @override
  String get linkErrNotHttps => '网址或重定向不是 https';

  @override
  String linkErrHttp(String status) {
    return '对方网站响应错误（$status）';
  }

  @override
  String get linkErrNetwork => '连不上对方网站';

  @override
  String get linkErrUnknown => '原因不明，请再试一次';

  @override
  String get webhook => '对接其他系统';

  @override
  String get webhookRowSub => '例如把变动转到 LINE 群组';

  @override
  String get webhookUrl => 'Webhook 网址';

  @override
  String get webhookNeedsHttps => '请输入 https:// 开头的网址';

  @override
  String get webhookCalendar => '行事历变动';

  @override
  String get webhookCalendarHint => '添加、修改、删除活动';

  @override
  String get webhookRoster => '服事表变动';

  @override
  String get webhookRosterHint => '几分钟内的变动合并成一条';

  @override
  String get webhookWhichEvents => '哪些活动';

  @override
  String get webhookWhichEventsAll => '全部';

  @override
  String get webhookEventsAll => '全部活动';

  @override
  String webhookWhichEventsCount(int count) {
    return '$count 项';
  }

  @override
  String get webhookWeekly => '每周服事表';

  @override
  String get webhookWeeklyOff => '未开启';

  @override
  String get webhookWeeklyFooter => '每周把接下来 7 天的服事表发送到 Webhook 网址';

  @override
  String get webhookWeeklySendNow => '立即发送';

  @override
  String get webhookWeeklySendNowFooter => '现在发送一次接下来 7 天的服事表，每周的照常发送';

  @override
  String get webhookWeeklySendBusy => '已经在发送了，等一下再按';

  @override
  String get webhookWeeklyDay => '哪一天';

  @override
  String webhookWeeklyWeekday(String weekday) {
    return '$weekday';
  }

  @override
  String webhookWeeklyWhen(String day, String hour) {
    return '$day $hour';
  }

  @override
  String get webhookWeeklyHour => '时间';

  @override
  String get webhookWhen => '什么时候发通知';

  @override
  String get webhookWhenNow => '立即';

  @override
  String webhookWhenDaily(String hour) {
    return '每天 $hour';
  }

  @override
  String get webhookWhenNowFooter => '有变动几分钟内就发';

  @override
  String get webhookWhenDailyFooter => '一天的变动合成一条，在这个时间发';

  @override
  String get webhookWeeklyServices => '哪几个聚会';

  @override
  String get webhookFooter => '行事历或服事表有变动时，马大别忙把变动的内容发送到这个网址，也可以每周发送一次服事表。用 n8n、Make 这类工具接收，就能转到 LINE 群组或其他地方。';

  @override
  String get webhookGuide => '设置教程';

  @override
  String get webhookTest => '发送测试';

  @override
  String webhookLast(String time, String result) {
    return '上次发送：$time · $result';
  }

  @override
  String get webhookOk => '成功';

  @override
  String webhookHttp(String status) {
    return '对方响应 $status';
  }

  @override
  String get webhookTimeout => '超时';

  @override
  String get webhookNetwork => '连不上';

  @override
  String get webhookRotate => '更换新的密钥';

  @override
  String get webhookRotateTitle => '更换新的密钥？';

  @override
  String get webhookRotateMessage => '旧的密钥会立刻失效，接收端要改用新的';

  @override
  String get webhookRotateAction => '更换';

  @override
  String get webhookSecretTitle => '签名密钥';

  @override
  String get webhookSecretShow => '显示';

  @override
  String get webhookSecretHide => '隐藏';

  @override
  String get webhookSecretFooter => '用这个密钥验证通知是马大别忙发送的';

  @override
  String get webhookCopySecret => '复制';

  @override
  String get webhookSecretCopied => '已复制密钥';

  @override
  String get webhookSecretChanged => '已更换为新的密钥';

  @override
  String get webhookOff => '停止对接';

  @override
  String get webhookOffTitle => '停止对接？';

  @override
  String get webhookOffMessage => '网址和密钥都会删除，之后要重新设置';

  @override
  String get webhookOffAction => '停止';

  @override
  String get exportData => '导出数据';

  @override
  String get exported => '已导出';

  @override
  String get exportCsvFile => '服事表.csv';

  @override
  String get exportCsvDate => '日期';

  @override
  String get exportCsvService => '聚会/活动';

  @override
  String get exportCsvRole => '服事项目';

  @override
  String get exportCsvPeople => '同工';

  @override
  String get errMoveInvalid => '这不是迁移文件，请确认选对了文件';

  @override
  String get errMoveTooLarge => '同工超过 2,000 位或服事表超过 20,000 份，无法自动迁移。请到 GitHub 的 marthasit 提交 issue。';

  @override
  String get moveFromSelfHost => '从旧版迁移过来';

  @override
  String get moveIntro => '在旧版（church-staff-pwa）的 Cloud Shell 执行迁移指令，把得到的迁移文件上传。确认预览后才会创建教会。';

  @override
  String get movePickFile => '选择迁移文件';

  @override
  String get moveHowTo => '怎么生成迁移文件';

  @override
  String get moveReading => '读取迁移文件…';

  @override
  String get moveContents => '迁移文件内容';

  @override
  String get moveMembers => '同工';

  @override
  String moveMembersCount(int count) {
    return '$count 位';
  }

  @override
  String get moveRosters => '服事表';

  @override
  String moveRostersCount(int count) {
    return '$count 份';
  }

  @override
  String get moveServices => '聚会';

  @override
  String get moveWhoAmI => '你在旧版是哪一位？';

  @override
  String get moveWhoAmIFooter => '选你自己，旧版的服事和小组就会接到这个账号。没选的话，旧版的你会变成另一位还没登录的同工。';

  @override
  String get moveCreate => '创建教会并迁移过来';

  @override
  String moveDone(String church) {
    return '已创建“$church”';
  }

  @override
  String get noAccount => '没有账号';

  @override
  String noAccountCount(int count) {
    return '$count 位没有账号';
  }

  @override
  String claimTitle(String church) {
    return '加入〈$church〉？';
  }

  @override
  String get claimBody => '你之前的服事资料已经搬到马大别忙了';

  @override
  String claimByNameTitle(String name) {
    return '服事表上的“$name”是你吗？';
  }

  @override
  String claimByNameBody(String name) {
    return '是的话，“$name”的服事和所属聚会都会接过来';
  }

  @override
  String claimSmallGroups(String groups) {
    return '小组：$groups';
  }

  @override
  String claimServe(String service, String duty) {
    return '$service：$duty';
  }

  @override
  String get claimByNameYes => '是我';

  @override
  String get claimByNameNo => '不是';

  @override
  String claimByNameDone(String name) {
    return '已接上“$name”的服事';
  }

  @override
  String get claimJoin => '加入';

  @override
  String get claimDecline => '不加入';

  @override
  String get movedPasswordNote => '从旧版迁移过来的同工：请用同一个邮箱注册新账号\n原本用 Google 邮箱的，也可以直接用 Google 登录';

  @override
  String get pendingDelete => '删除这条记录';

  @override
  String pendingDeleteTitle(String name) {
    return '删除“$name”的记录？';
  }

  @override
  String get pendingDeleteBody => '对方就不能用邮箱认领了。服事表上的名字会保留。';

  @override
  String get pendingDeleted => '已删除';

  @override
  String get pendingRenamed => '已改名';

  @override
  String get claimAskEntry => '服事表上已经有你了吗？';

  @override
  String get claimAskPick => '服事表上哪一位是你？';

  @override
  String claimAskTitle(String name) {
    return '你是“$name”吗？';
  }

  @override
  String claimAskBody(String name) {
    return '管理员确认后，“$name”的服事和所属聚会就会接过来';
  }

  @override
  String get claimAskSend => '提交';

  @override
  String claimAskWaiting(String name) {
    return '等管理员确认你是“$name”';
  }

  @override
  String claimAsksCount(int count) {
    return '$count 位说自己在服事表上';
  }

  @override
  String claimAskSays(String name) {
    return '说自己是“$name”';
  }

  @override
  String get claimAskConfirm => '确认';

  @override
  String claimAskConfirmLabel(String name) {
    return '确认$name';
  }

  @override
  String claimAskDenyLabel(String name) {
    return '$name不是';
  }

  @override
  String get claimAskDenied => '已退回';

  @override
  String get mergePending => '合并没有账号的同工';

  @override
  String get mergePendingFooter => '原本就在服事表上的话，合并后会接上原本的服事';

  @override
  String get mergePendingPick => '选一位没有账号的同工';

  @override
  String mergePendingTitle(String pending, String member) {
    return '$pending和$member是同一个人？';
  }

  @override
  String mergePendingSameName(String name) {
    return '这两位$name是同一个人？';
  }

  @override
  String get mergePendingBody => '合并后无法分开';

  @override
  String get presetIdentities => '认领后的身份';

  @override
  String mergePendingIdentities(String name, String identities, String member) {
    return '$name先设好的$identities会一起加给$member';
  }

  @override
  String get mergePendingAction => '合并';

  @override
  String get merged => '已合并';

  @override
  String get mergeSuggestion => '有同名、没有账号的同工';

  @override
  String mergeSuggestionLabel(String name) {
    return '合并$name';
  }

  @override
  String get fundingTitle => '这个月的支持';

  @override
  String fundingProgress(String available, String target) {
    return '$available / $target';
  }

  @override
  String fundingBalanceShort(String amount) {
    return '到目前为止还差 $amount';
  }

  @override
  String get fundingBalanceEven => '到目前为止收支打平';

  @override
  String fundingBalanceOver(String amount) {
    return '到目前为止多出 $amount';
  }

  @override
  String fundingBalanceOverMonths(String amount, int months) {
    return '到目前为止多出 $amount，还够用约 $months 个月';
  }

  @override
  String fundingCarried(String amount) {
    return '含前几个月留下的 $amount';
  }

  @override
  String get fundingCosts => '云端费用';

  @override
  String fundingTarget(String amount) {
    return '每月目标 $amount';
  }

  @override
  String get fundingTargetUpdating => '每月目标更新中…';

  @override
  String get fundingCostsHeader => '费用';

  @override
  String get fundingCostsFooter => '价格变了再改。金额填实际付的；每年的项目平均分到每个月，一次性的只算在付款那个月，月底才付的可以填下个月。名称和金额会公开在支持页。';

  @override
  String get supportRecords => '支持记录';

  @override
  String supportRecordsMonth(String month, int count) {
    return '$month $count 笔';
  }

  @override
  String get supportKindAll => '全部';

  @override
  String get supportKindOnce => '一次性';

  @override
  String get supportKindMonthly => '每月';

  @override
  String get paidOnWeb => '网站';

  @override
  String get supportRefunded => '已退款';

  @override
  String supportMonthSplit(String once, String monthly) {
    return '一次性 $once · 每月 $monthly';
  }

  @override
  String get supportRecordsNone => '还没有支持记录';

  @override
  String get fundingMonthsHeader => '最近几个月';

  @override
  String fundingMonthValue(String received, String target) {
    return '$received / $target';
  }

  @override
  String get costAdd => '添加项目';

  @override
  String get costEdit => '费用项目';

  @override
  String get costName => '名称';

  @override
  String get costAmount => '金额';

  @override
  String get costPerMonth => '每月';

  @override
  String get costPerYear => '每年';

  @override
  String get costPerOnce => '一次性';

  @override
  String get costPaidMonth => '付款月份（例如 2026-10）';

  @override
  String get costStartMonth => '从哪个月开始算（例如 2026-11，不填就是 2026-10）';

  @override
  String costValueOnce(String amount) {
    return '$amount · 一次性';
  }

  @override
  String costValueMonth(String amount) {
    return '$amount · 每月';
  }

  @override
  String costValueYear(String amount) {
    return '$amount · 每年';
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
  String get fundingWhereItGoes => '每个月用在哪里';

  @override
  String get fundingYearlySplit => '每年付一次的费用平均分到每个月';

  @override
  String get fundingRatesBy => '汇率：Exchange Rate API';

  @override
  String get fundingSpent => '费用';

  @override
  String get fundingReceivedAll => '收到的支持';

  @override
  String get fundingDetailShort => '还差';

  @override
  String get fundingDetailOver => '多出';

  @override
  String get importAdvanced => '高级';

  @override
  String get importCopyPrompt => '复制 AI 指令';

  @override
  String get importPromptCopied => '已复制，连同服事表发给 AI，再把它回复的 JSON 粘贴进来';

  @override
  String get importPhotoFormatError => '识别结果的格式不对，请重新识别或用高级 JSON';

  @override
  String get importJsonSyntaxError => 'JSON 格式不对，请把 AI 的回复整段粘贴进来';

  @override
  String get importJsonEdit => '编辑 JSON';

  @override
  String get importJsonArrayRequired => '请填 JSON 数组';

  @override
  String get importEditDate => '编辑日期';

  @override
  String get importEditDuty => '编辑服事项目';

  @override
  String get importDutyLabel => '服事项目';

  @override
  String get importPeopleLines => '名字';

  @override
  String get importAddEventAction => '添加特别活动';

  @override
  String get importEditEvent => '编辑特别活动';

  @override
  String get importConflict => '服事表已更改，请重新检查差异后再应用';

  @override
  String get importScopeChanged => '教会或账号已切换，请重新导入';

  @override
  String importRow(int number) {
    return '第 $number 行';
  }

  @override
  String get importDateLabel => '日期';

  @override
  String get importDateMissing => '点这里选';

  @override
  String get importFixDuty => '修正服事项目';

  @override
  String get importPeopleArrayHint => 'people 请填人名数组';

  @override
  String get importFixEvent => '修正特别活动';

  @override
  String importChangeDuty(String role, String before, String after) {
    return '$role：$before → $after';
  }

  @override
  String importRemoveEvent(String name) {
    return '移除特别活动：$name';
  }

  @override
  String importChangedColor(String before, String after) {
    return '$before → $after';
  }

  @override
  String get importNoChange => '安排没有更改';

  @override
  String get importNoCandidate => '找不到';

  @override
  String importCandidates(String names) {
    return '建议：$names';
  }

  @override
  String get importNamesNoMatch => '还没对到的名字';

  @override
  String get importNamesMatched => '已对到';

  @override
  String get importGuestsHeader => '不是同工，只写名字';

  @override
  String importFromPhoto(String name) {
    return '服事表上写“$name”';
  }

  @override
  String importAddStaffTitle(int count) {
    return '添加 $count 位同工';
  }

  @override
  String get importRepairSettings => '修正教会设置（选填）';

  @override
  String get importNoSettingsChange => '这次安排不会更改同工或教会设置';

  @override
  String importAddConfiguredDuty(String role, String service) {
    return '添加“$role”到$service的服事项目';
  }

  @override
  String importAddCommonEvent(String name, String service) {
    return '添加“$name”到$service的常用特别活动';
  }

  @override
  String importNotCommonEvent(String name) {
    return '未设为常用特别活动：$name';
  }

  @override
  String get importChangesHeader => '要应用的更改';

  @override
  String importSummaryAdd(int count) {
    return '新增 $count 项';
  }

  @override
  String importSummaryChange(int count) {
    return '改 $count 项';
  }

  @override
  String importSummaryReplace(String names) {
    return '取代$names';
  }

  @override
  String get importBlankHeader => '服事表上空白的服事项目';

  @override
  String importBlankNone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 天空白，那几天不排',
      one: '1 天空白，那天不排',
    );
    return '$_temp0';
  }

  @override
  String importBlankSome(int scheduled, int off) {
    return '$scheduled 天待定，$off 天不排';
  }

  @override
  String importBlankAll(int count) {
    return '$count 天待定';
  }

  @override
  String importBlankDays(String role) {
    return '$role空白的日子';
  }

  @override
  String importBlankHint(String role) {
    return '要排$role的日子请打勾';
  }

  @override
  String get importBlankOff => '不排';

  @override
  String importSummaryDrop(int count) {
    return '$count 项不排';
  }

  @override
  String importOffMovedRow(String day) {
    return '聚会改到 $day';
  }

  @override
  String importOffRead(int count) {
    return '读到 $count 个名字';
  }

  @override
  String get importKeepOriginal => '保留原本的';

  @override
  String importKeepToggleLabel(String name) {
    return '应用$name的更改';
  }

  @override
  String importRequiredField(String field) {
    return '请填$field';
  }

  @override
  String get importColor => '颜色';

  @override
  String get importIssueRowObject => '这一行要有日期和服事项目';

  @override
  String get importIssueRowFields => '这一行只能有日期、服事项目和特别活动';

  @override
  String get importIssueDate => '日期要填有效的年月日，例如 2026-12-06';

  @override
  String get importIssueDuplicateDate => '日期重复，请合并成同一行';

  @override
  String get importIssueDutiesArray => '服事项目要填成列表，用 [ ] 括起来';

  @override
  String importIssueDutyFields(int index) {
    return '第 $index 个服事项目只能有服事名称和人名';
  }

  @override
  String importIssueRole(int index) {
    return '第 $index 个服事项目要有名称，且不能和其他项目重复';
  }

  @override
  String importIssuePeopleArray(int index) {
    return '第 $index 个服事项目的人名要填成列表，名字不能为空；没人服事就填 []';
  }

  @override
  String importIssueDuplicatePeople(int index) {
    return '第 $index 个服事项目的人名不能重复';
  }

  @override
  String get importIssueEventsArray => '特别活动要填成列表，用 [ ] 括起来';

  @override
  String importIssueEventObject(int index) {
    return '第 $index 个特别活动要有名称和颜色';
  }

  @override
  String importIssueEventName(int index) {
    return '第 $index 个特别活动要有名称，且不能和其他活动重复';
  }

  @override
  String importIssueEventColor(int index) {
    return '请为第 $index 个特别活动选颜色';
  }

  @override
  String get appRunningVersion => '当前版本';

  @override
  String appVersionWithFix(String version, int patch) {
    return '$version · 修正 $patch';
  }

  @override
  String get appVersionDevelopment => '开发版本（还没有发布版本）';

  @override
  String get updateRequiredTitle => '请更新马大别忙';

  @override
  String get updateRequiredBody => '这个版本太旧了，更新后才能继续使用';

  @override
  String updateRequiredOpen(String store) {
    return '到 $store 更新';
  }

  @override
  String get updateRequiredWebBody => '这个版本太旧了，刷新后才能继续使用';

  @override
  String get updateRequiredWebReload => '刷新';

  @override
  String get appUpdateCheck => '检查更新';

  @override
  String get appUpdateChecking => '检查中…';

  @override
  String get appUpdateApply => '刷新';

  @override
  String get appUpdateApplying => '更新中…';

  @override
  String get saving => '保存中…';

  @override
  String get notSaved => '尚未保存';

  @override
  String get appUpdateCurrent => '已是最新版本';

  @override
  String get appUpdateReady => '有新版本';

  @override
  String get appUpdateFinishEditing => '还有没保存的内容，保存后再更新';

  @override
  String get appUpdateFinishEditingNote => '先保存正在编辑的内容';

  @override
  String get appUpdateFailed => '没有更新成功，请检查网络后再试一次';

  @override
  String get appUpdateScopeChanged => '账号或教会换了，请重新检查更新';

  @override
  String get appUpdateCheckFirst => '请先检查更新';

  @override
  String get rosterShowMore => '显示更多';

  @override
  String get rosterShowPrevious => '之前的服事表';

  @override
  String get rosterNoEarlier => '没有之前的服事表了';

  @override
  String get pickerGuestNames => '临时排过的人';

  @override
  String get serviceSettingsSaved => '已更新聚会';

  @override
  String get serviceSyncOriginalEvent => '原本的特别活动';

  @override
  String get serviceSyncOriginalDuty => '原本的服事项目';

  @override
  String serviceFutureSyncTitle(String from, String to) {
    return '同步“$from”为“$to”';
  }

  @override
  String serviceFutureSyncSaved(int count) {
    return '已同步 $count 份未来服事表';
  }

  @override
  String get serviceSyncFutureRosters => '同步未来服事表';

  @override
  String get rosterFutureChangesNone => '没有需要更改的未来服事表';

  @override
  String get rosterFutureChangesFooter => '只更改明天起已保存的服事表';

  @override
  String get rosterFutureChangesConflict => '已有同名项目，请先调整';

  @override
  String get rosterApplyFutureChanges => '应用更改';

  @override
  String get rosterRemoveFutureGuest => '之后都不排';

  @override
  String rosterRemoveFutureGuestTitle(String name) {
    return '之后的服事表都不排“$name”';
  }

  @override
  String rosterFutureGuestRemoved(int count) {
    return '已从 $count 天的服事表拿掉';
  }

  @override
  String rosterFutureDutyChange(String role, String before, String after) {
    return '$role：$before → $after';
  }

  @override
  String rosterFutureEventChange(String before, String after) {
    return '$before → $after';
  }

  @override
  String get errConflict => '其他同工刚改过，刷新后再改一次';

  @override
  String get errOfflineReadOnly => '离线中，联网后才能保存';

  @override
  String get errTooManyChanges => '一次最多改 500 份服事表，请分几次改';

  @override
  String get errTooManyLedDuties => '你负责的项目已达上限，没办法再新增';

  @override
  String get errDutyHasLead => '这个服事项目已经有负责人了';

  @override
  String get undoDone => '已撤销';

  @override
  String get undoFailed => '撤销失败，请再试一次';

  @override
  String get offlineReadOnlyBanner => '离线中，显示上次的数据，联网后才能保存';

  @override
  String get calendarCached => '显示上次的数据';

  @override
  String calendarReadAt(String time) {
    return '$time 更新';
  }

  @override
  String get calDescription => '活动说明';

  @override
  String get calDuplicate => '复制活动';

  @override
  String get calPastEvents => '过去的活动';

  @override
  String get homeUpcomingEvents => '近期活动';

  @override
  String get homeServicesViewAll => '查看全部';

  @override
  String get allServicesTitle => '全部服事';

  @override
  String get linkErrNotToday => '来源还没有提供今天的内容';

  @override
  String linkSourceToday(String reason) {
    return '今天的内容没有更新：$reason';
  }

  @override
  String get linkSourceRetry => '立即更新';

  @override
  String get listSeparator => '、';

  @override
  String get listStretchSeparator => '；';

  @override
  String labelValue(String label, String value) {
    return '$label：$value';
  }

  @override
  String nameIsYou(String name) {
    return '$name（你）';
  }

  @override
  String get churchListSeparator => '”、“';

  @override
  String dayWithEvents(String day, String events) {
    return '$day，$events';
  }

  @override
  String get dotSeparator => ' · ';

  @override
  String get churchStatus => '状态';

  @override
  String get timeZone => '时区';

  @override
  String timeZoneChangeTitle(String city) {
    return '改成$city时间？';
  }

  @override
  String get timeZoneChangeBody => '活动时间会按新时区显示，服事表的日期不变';

  @override
  String timeZoneChange(String city) {
    return '改成$city时间';
  }

  @override
  String churchLocalTime(String city) {
    return '教会当地时间（$city）';
  }

  @override
  String calendarTimeZoneDiffers(String zone, String city) {
    return '这个日历的时区是$zone，跟教会的时区（$city）不同。行事历的时间按教会的时区显示。';
  }

  @override
  String get cityAuckland => '奥克兰';

  @override
  String get citySydney => '悉尼';

  @override
  String get cityMelbourne => '墨尔本';

  @override
  String get cityTokyo => '东京';

  @override
  String get citySeoul => '首尔';

  @override
  String get cityTaipei => '台北';

  @override
  String get cityHongKong => '香港';

  @override
  String get citySingapore => '新加坡';

  @override
  String get cityKualaLumpur => '吉隆坡';

  @override
  String get cityLondon => '伦敦';

  @override
  String get cityToronto => '多伦多';

  @override
  String get cityNewYork => '纽约';

  @override
  String get cityChicago => '芝加哥';

  @override
  String get cityDenver => '丹佛';

  @override
  String get cityVancouver => '温哥华';

  @override
  String get cityLosAngeles => '洛杉矶';

  @override
  String get cityBrisbane => '布里斯班';

  @override
  String get cityBangkok => '曼谷';

  @override
  String get cityJakarta => '雅加达';

  @override
  String get cityBerlin => '柏林';

  @override
  String get cityParis => '巴黎';

  @override
  String get cityPhoenix => '凤凰城';

  @override
  String get cityHonolulu => '檀香山';

  @override
  String get cityGuam => '关岛';

  @override
  String get cityBeijing => '北京';

  @override
  String get cityManila => '马尼拉';

  @override
  String get cityPerth => '珀斯';

  @override
  String get citySaoPaulo => '圣保罗';

  @override
  String get cityRome => '罗马';

  @override
  String get cityMadrid => '马德里';

  @override
  String get cityLisbon => '里斯本';

  @override
  String get cityBuenosAires => '布宜诺斯艾利斯';

  @override
  String get signInMethods => '登录方式';

  @override
  String get signInMethodPassword => '邮箱与密码';

  @override
  String get linkGoogle => '关联 Google 账号';

  @override
  String get linkedGoogle => '已关联 Google 账号';

  @override
  String get linkApple => '关联 Apple 账号';

  @override
  String get linkedApple => '已关联 Apple 账号';

  @override
  String get unlink => '解除关联';

  @override
  String unlinkTitle(String method) {
    return '解除关联 $method？';
  }

  @override
  String unlinkBody(String email) {
    return '之后就不能用 $email 登录这个账号';
  }

  @override
  String get errCredentialInUse => '这个账号已经注册过马大别忙。要关联，请先用它登录并删除账号。';

  @override
  String get onlineRefundHeader => '在线支持退款';

  @override
  String get onlineRefundFooter => '在绿界后台退款后，填这笔的特店订单编号，就会从云端费用进度扣回';

  @override
  String get onlineRefundAdd => '扣回一笔退款';

  @override
  String get onlineRefundOrderNo => '特店订单编号';

  @override
  String get onlineRefundApply => '从进度扣回';

  @override
  String onlineRefunded(String month, String amount) {
    return '已从 $month 扣回 $amount';
  }

  @override
  String get onlineRefundNotFound => '找不到这笔在线支持，请确认特店订单编号';

  @override
  String get photoAiTitle => '用 AI 识别服事表';

  @override
  String get photoAiBody => '服事表和同工名单会发送到 Google 的 Gemini，识别成服事表。Google 不会用这些内容训练 AI。';

  @override
  String get photoAiAgree => '同意并继续';

  @override
  String onlineRefundAlready(String month) {
    return '这笔已经从 $month 扣回过了';
  }

  @override
  String get identitySmallGroupLead => '小组长';

  @override
  String identitySmallGroupLeadOf(String group) {
    return '$group 小组长';
  }

  @override
  String canSmallGroupLead(String group) {
    return '管$group的活动、回报人数，加入和移出它的同工';
  }

  @override
  String get smallGroups => '小组';

  @override
  String get addSmallGroup => '新增小组';

  @override
  String get smallGroupName => '小组名称';

  @override
  String smallGroupOfService(String service) {
    return '$service的小组';
  }

  @override
  String get smallGroupMeets => '聚会时间';

  @override
  String get meetsNotSet => '未设置';

  @override
  String meetsWeekly(String weekday) {
    return '每$weekday';
  }

  @override
  String meetsBiweekly(String weekday) {
    return '隔$weekday';
  }

  @override
  String get meetsEveryWeek => '每周';

  @override
  String get meetsEveryOtherWeek => '隔周';

  @override
  String get meetsEveryMonth => '每月';

  @override
  String meetsMonthly(String weeks, String weekday) {
    return '每月第 $weeks 个$weekday';
  }

  @override
  String meetsWeekOfMonth(int n, String weekday) {
    return '第 $n 个$weekday';
  }

  @override
  String get serviceStartWeek => '从哪一周开始';

  @override
  String get thisWeek => '这周';

  @override
  String get nextWeek => '下周';

  @override
  String get weekAfterNext => '下下周';

  @override
  String get nextMeeting => '下次聚会';

  @override
  String get assignSmallGroupLead => '指派小组长';

  @override
  String get smallGroupLeadUnassigned => '未指派';

  @override
  String get deleteSmallGroup => '删除小组';

  @override
  String deleteSmallGroupTitle(String name) {
    return '删除“$name”？';
  }

  @override
  String smallGroupDeleted(String name) {
    return '已删除“$name”';
  }

  @override
  String get attendance => '人数统计';

  @override
  String get attendanceSub => '聚会当天 21:00 提醒填人数的人';

  @override
  String get attendanceHeader => '聚会人数';

  @override
  String attendanceCount(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString 人';
  }

  @override
  String get attendanceMissing => '未填';

  @override
  String get attendanceNone => '没聚会';

  @override
  String get attendanceFill => '填写人数';

  @override
  String get attendanceCountField => '人数';

  @override
  String get attendanceNote => '备注';

  @override
  String get attendanceNewcomersField => '新朋友';

  @override
  String get attendanceDecisionsField => '决志';

  @override
  String attendanceNewcomers(int count) {
    return '新朋友 $count';
  }

  @override
  String attendanceDecisions(int count) {
    return '决志 $count';
  }

  @override
  String get attendanceExtrasOver => '不能多于人数';

  @override
  String attendanceNoDuty(String duties) {
    return '这天没排$duties';
  }

  @override
  String get attendanceNoMeeting => '这次没聚会';

  @override
  String get attendanceNoDays => '还没有要填的聚会';

  @override
  String get attendanceNoMeets => '还没设聚会时间';

  @override
  String get attendanceOtherDay => '填写其他日期';

  @override
  String get attendanceOff => '未开启';

  @override
  String get fill => '填写';

  @override
  String get attendanceListedOnDay => '聚会当天才会列在这里';

  @override
  String get attendanceSetFillers => '设置负责回报';

  @override
  String attendanceOverviewMissing(int count) {
    return '还有 $count 个未填';
  }

  @override
  String get attendanceOverviewDone => '都填好了';

  @override
  String get attendanceTodayWaiting => '今天的还没填';

  @override
  String get attendanceRemind => '提醒';

  @override
  String get attendanceExport => '导出';

  @override
  String get attendanceCsvFile => '聚会人数.csv';

  @override
  String get attendanceCsvGroup => '聚会';

  @override
  String get attendanceCsvCount => '人数';

  @override
  String get attendanceCsvNote => '备注';

  @override
  String get rosterTable => '表格';

  @override
  String get planWholeTable => '看整张服事表';

  @override
  String get serveCountsTitle => '排了几次';

  @override
  String serveCountsMonths(String from, String to) {
    return '$from–$to';
  }

  @override
  String get serveCountsAll => '所有聚会和活动';

  @override
  String serveCountsDays(int days) {
    return '$days 天';
  }

  @override
  String serveCountsWeeks(int weeks) {
    return '连续 $weeks 周';
  }

  @override
  String serveCountsTwice(int duties, int days, String more) {
    String _temp0 = intl.Intl.selectLogic(
      more,
      {
        'true': '$duties 项，有 $days 天排两项以上',
        'other': '$duties 项，有 $days 天排两项',
      },
    );
    return '$_temp0';
  }

  @override
  String serveCountsBoth(String weeks, String twice) {
    return '$weeks，$twice';
  }

  @override
  String get serveCountsNone => '还没有人排';

  @override
  String get attendanceRemindSent => '已提醒';

  @override
  String attendanceRemindNobody(String names) {
    return '$names没有人能收到提醒';
  }

  @override
  String get attendanceRemindNoOne => '没有人能收到提醒';

  @override
  String attendanceRemindSomeNobody(String names) {
    return '已提醒\n$names没有人能收到提醒';
  }

  @override
  String attendanceInfoLabel(String name) {
    return '$name回报设置';
  }

  @override
  String get attendanceRemindSetup => '设置';

  @override
  String get attendanceTogether => '和其他小组一起';

  @override
  String attendanceWith(String name) {
    return '和$name一起';
  }

  @override
  String attendanceOf(String name) {
    return '$name的聚会人数';
  }

  @override
  String get attendanceFillers => '负责回报';

  @override
  String get ministryAttendanceFillers => '谁回报人数';

  @override
  String get gatherings => '其他聚会';

  @override
  String get addGathering => '新增其他聚会';

  @override
  String get gatheringName => '名称';

  @override
  String get deleteGathering => '删除这个聚会';

  @override
  String gatheringDeleted(String name) {
    return '已删除“$name”';
  }

  @override
  String get attendancePrevWeek => '上一周';

  @override
  String get attendanceNextWeek => '下一周';

  @override
  String get errRemindedToday => '今天已经提醒过了';

  @override
  String get errCoverAway => '对方那天不能服事，请找别人';

  @override
  String get errTogetherFilled => '选的小组那天已经填了人数';

  @override
  String get notifAttendance => '人数统计提醒';

  @override
  String get notifAttendanceSub => '聚会当天和隔天 21:00 还没人填时';

  @override
  String get churchEntryCanAsk => '申请后，管理员允许就会加入';

  @override
  String get askToJoin => '申请加入';

  @override
  String askToJoinTitle(String church) {
    return '申请加入〈$church〉';
  }

  @override
  String get joinNoteLabel => '想跟管理员说的话（选填）';

  @override
  String get joinNoteHint => '例如：我是敬拜团的小明';

  @override
  String get joinRequestSent => '已送出申请';

  @override
  String get joinRequestPending => '已送出申请，管理员允许后就会加入';

  @override
  String welcomeAskedToJoin(String church) {
    return '已申请加入〈$church〉，等管理员允许';
  }

  @override
  String get withdrawJoinRequest => '取消申请';

  @override
  String get joinRequestWithdrawn => '已取消申请';

  @override
  String get joinRequestRejected => '这次申请没有通过，请直接联系教会';

  @override
  String get askAgain => '再申请一次';

  @override
  String get joinVerifyFirst => '验证邮箱后才能申请加入';

  @override
  String joinRequestsCount(int count) {
    return '$count 位申请加入';
  }

  @override
  String joinRequestAskedOn(String date) {
    return '$date 申请';
  }

  @override
  String get allowJoin => '允许';

  @override
  String get declineJoin => '拒绝';

  @override
  String allowJoinLabel(String name) {
    return '允许$name加入';
  }

  @override
  String declineJoinLabel(String name) {
    return '拒绝$name的申请';
  }

  @override
  String joinAllowedToast(String name) {
    return '$name加入了';
  }

  @override
  String joinDeclinedToast(String name) {
    return '已拒绝$name的申请';
  }

  @override
  String get errRequestsClosed => '这间教会没有开放申请加入，请向管理员要邀请链接';

  @override
  String get errRequestGone => '这个申请已经取消或过期了';

  @override
  String get takesJoinRequests => '开放申请加入';

  @override
  String get takesJoinRequestsFooter => '拿到这个链接的人可以申请，管理员允许后加入';

  @override
  String get joinRequestLink => '申请加入的链接';

  @override
  String get joinRequestLinkCopied => '已复制链接';

  @override
  String get notifJoinRequest => '申请加入';

  @override
  String get notifJoinRequestSub => '有人申请加入教会时';

  @override
  String get notifListEmpty => '最近 30 天没有通知';

  @override
  String get notifRead => '已读';

  @override
  String get notifMarkAllRead => '全部标为已读';

  @override
  String get notifDeleteAll => '全部删除';

  @override
  String get notifSettings => '通知设置';

  @override
  String get notifUnread => '未读';

  @override
  String get notifUnreadLabel => '通知，有未读的';

  @override
  String get notifJustNow => '刚刚';

  @override
  String notifMinutesAgo(int count) {
    return '$count 分钟前';
  }

  @override
  String notifHoursAgo(int count) {
    return '$count 小时前';
  }

  @override
  String get planWeeksAction => '安排服事';

  @override
  String get planWeeksTitle => '安排服事';

  @override
  String get planShowPreviousMonth => '显示上个月';

  @override
  String planWeeksTitleOne(String duty) {
    return '安排$duty';
  }

  @override
  String planNotifyAsk(int count) {
    return '通知 $count 位同工？';
  }

  @override
  String planNotifyOff(int count) {
    return '$count 位未开启通知';
  }

  @override
  String get planNotifyNow => '通知';

  @override
  String planNotifyAction(int count) {
    return '通知 $count 位同工';
  }

  @override
  String planUndoTip(String shortcut) {
    return '撤销（$shortcut）';
  }

  @override
  String planNotified(int count) {
    return '已通知 $count 位同工';
  }

  @override
  String planNotifiedLater(int count) {
    return '早上 7 点会通知 $count 位同工';
  }

  @override
  String planOpenDay(String day) {
    return '打开 $day';
  }

  @override
  String pickerMonthCount(int count) {
    return '这个月另有 $count 次服事';
  }

  @override
  String pickerWeeksRunning(int count) {
    return '前 $count 周都有服事';
  }

  @override
  String pickerNotFilled(String names) {
    return '$names还没填不能服事的日子';
  }

  @override
  String planEmptyCells(int count) {
    return '空 $count 格';
  }

  @override
  String pickerSameDay(String what) {
    return '同一天：$what';
  }

  @override
  String planDutiesThatDay(int count) {
    return '这天有 $count 项服事';
  }

  @override
  String pickerSameService(String duties) {
    return '同一场：$duties';
  }

  @override
  String gettingStartedAs(String identity) {
    return '开始使用 · $identity';
  }

  @override
  String get gettingStartedArrange => '安排服事表';

  @override
  String get gettingStartedArrangeBody => '几周一起排，排完再一次通知同工';

  @override
  String get gettingStartedArrangeByName => '同工还没加入，也能打名字先排';

  @override
  String gettingStartedAddStaff(String group) {
    return '加入$group的同工';
  }

  @override
  String gettingStartedPlan(String service) {
    return '排$service的服事';
  }

  @override
  String gettingStartedMeets(String group) {
    return '设置$group的聚会时间';
  }

  @override
  String get gettingStartedAddStaffAny => '把同工加入聚会';

  @override
  String get gettingStartedSmallGroups => '创建小组';

  @override
  String get gettingStartedSmallGroupsBody => '可选 · 小组长加入自己的同工、回报人数';

  @override
  String get gettingStartedLogoBody => '可选 · 邀请页和首页会显示';

  @override
  String get gettingStartedInviteWaiting => '已发出邀请，等同工加入';

  @override
  String get gettingStartedDone => '已完成';

  @override
  String gettingStartedNext(String step) {
    return '下一步：$step';
  }

  @override
  String get gettingStartedHide => '不再显示';

  @override
  String get guides => '使用教学';

  @override
  String get howToUse => '使用说明';

  @override
  String get discardChangesTitle => '放弃更改？';

  @override
  String get discardChanges => '放弃更改';

  @override
  String get keepEditing => '继续编辑';

  @override
  String get ministryEvents => '活动';

  @override
  String get addAnotherLead => '再加一位负责人';

  @override
  String get unavailableTitle => '不能服事的日子';

  @override
  String get phoneCalendar => '服事加到手机日历';

  @override
  String get phoneCalendarIphone => '加到 iPhone 日历';

  @override
  String get phoneCalendarMac => '加到 Mac 日历';

  @override
  String get phoneCalendarGoogle => '用 Google 日历';

  @override
  String get phoneCalendarFooter => '服事表有改会跟着更新，但不会马上看到';

  @override
  String get phoneCalendarReset => '重设链接';

  @override
  String get phoneCalendarResetFooter => '拿到链接的人都看得到你的服事，不要发给别人';

  @override
  String get phoneCalendarResetTitle => '重设链接？';

  @override
  String get phoneCalendarResetMessage => '旧链接会失效，日历要重新加一次';

  @override
  String get phoneCalendarResetAction => '重设';

  @override
  String get phoneCalendarResetDone => '已重设链接';

  @override
  String get linkCopied => '已复制链接';

  @override
  String get phoneCalendarStepSend => '把链接发到电脑';

  @override
  String get phoneCalendarStepOpen => '在电脑上打开 Google 日历';

  @override
  String get phoneCalendarStepAdd => '点左侧“其他日历”旁的 +，选“通过网址添加”';

  @override
  String get phoneCalendarStepPaste => '粘贴链接，点“添加日历”';

  @override
  String get phoneCalendarGoogleFooter => '手机的 Google 日历 App 不能加，要用电脑。加好后手机上也看得到，服事表有改会跟着更新，但不会马上看到。';

  @override
  String get memberUnavailable => '不能服事的日子';

  @override
  String get unavailableHint => '点一天标记，拖过去可以一次标好几天。\n只有排服事的人看得到。';

  @override
  String get unavailableMarked => '不行的日子';

  @override
  String get unavailableNote => '原因';

  @override
  String get unavailableNoteHint => '选填，例如出国';

  @override
  String get unavailableNoteFooter => '原因选填，排服事的人选人时看得到';

  @override
  String get unavailableAddNote => '写原因';

  @override
  String get unavailableAddNoteAndCan => '写原因、还可以做的服事';

  @override
  String get unavailableCanDay => '这天还可以做';

  @override
  String get unavailableCanDays => '这几天还可以做';

  @override
  String unavailableCanDo(String duties) {
    return '还可以做：$duties';
  }

  @override
  String unavailableNoteCanDo(String note, String duties) {
    return '$note・还可以做：$duties';
  }

  @override
  String get pickerCanDo => '这项可以做';

  @override
  String pickerCanDoBecause(String note) {
    return '$note・这项可以做';
  }

  @override
  String unavailableOverviewCan(String duties) {
    return '还可以做$duties';
  }

  @override
  String unavailableOverviewCanOn(String day, String duties) {
    return '$day 还可以做$duties';
  }

  @override
  String unavailableOverviewCanWrap(String text) {
    return '（$text）';
  }

  @override
  String get unavailableServing => '这几天你已经被排到';

  @override
  String get unavailableServingFooter => '排服事的人会看到你这天不行';

  @override
  String unavailableServedTitle(String day, String duties) {
    return '$day你排了\n$duties';
  }

  @override
  String get unavailableServedMessage => '这天不行的话，先找人代或交换。';

  @override
  String unavailableDayServing(String day, String duties) {
    return '$day，你排了$duties';
  }

  @override
  String get pickerUnavailable => '这天不行';

  @override
  String pickerUnavailableBecause(String note) {
    return '这天不行：$note';
  }

  @override
  String swapAway(String name, String day) {
    return '$name $day不行';
  }

  @override
  String swapAwayBecause(String name, String day, String note) {
    return '$name $day不行：$note';
  }

  @override
  String swapNotDone(String why) {
    return '$why，换不了';
  }

  @override
  String dutyUpdatedUnavailable(String duty, String names) {
    return '已更新$duty · $names这天不行';
  }

  @override
  String get planAskUnavailable => '请同工填不能服事日';

  @override
  String rosterImageTitle(String service, String month) {
    return '$service $month';
  }

  @override
  String rosterImageChanges(String date, int count) {
    return '$date分享后有 $count 处变动';
  }

  @override
  String rosterImageUpdated(String date) {
    return '$date分享后的更新版';
  }

  @override
  String rosterImageMarkChanges(String date) {
    return '标出 $date分享后的变动';
  }

  @override
  String get share => '分享';

  @override
  String get planAskWhich => '要问哪几个月？';

  @override
  String get planAskPick => '点开始和结束的月份';

  @override
  String get planMonthArranged => '已排好';

  @override
  String get planAskStart => '开始';

  @override
  String get planAskEnd => '结束';

  @override
  String planAskNotifyMonths(String months) {
    return '通知 $months';
  }

  @override
  String planAskConfirm(int count, String months) {
    return '要通知 $count 位同工填 $months不能服事的日子吗？';
  }

  @override
  String planAskMonths(String from, String to) {
    return '$from到$to';
  }

  @override
  String get planAskSend => '通知';

  @override
  String get homeUnavailableAsked => '填不能服事的日子';

  @override
  String unavailableSendMonth(String month) {
    return '提交 $month';
  }

  @override
  String unavailableMonthAllFree(String month) {
    return '$month都可以服事';
  }

  @override
  String unavailableMonthSent(String month) {
    return '$month已提交';
  }

  @override
  String unavailableMonthsLeft(String months) {
    return '还有 $months 还没提交';
  }

  @override
  String unavailableHomeLeft(int count) {
    return '还有 $count 个月没提交';
  }

  @override
  String get unavailableSent => '已提交';

  @override
  String unavailableAskedMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '请填这 $count 个月',
      two: '请填这两个月',
      one: '请填这个月',
    );
    return '$_temp0';
  }

  @override
  String get unavailableSendNote => '填知道的就好，提交后还能改。';

  @override
  String planAskRound(String months, int count) {
    return '$months・$count 位还没填';
  }

  @override
  String planAskRoundDone(String months) {
    return '$months・都填好了';
  }

  @override
  String planAskRoundTitle(String months) {
    return '$months不能服事的日子';
  }

  @override
  String planAskWaiting(int count) {
    return '还没填・$count 位';
  }

  @override
  String planAskFilledHeader(int count) {
    return '填好了・$count 位';
  }

  @override
  String planAskDaysOff(String days) {
    return '$days 不行';
  }

  @override
  String get unavailableOverviewTitle => '不能服事的日子';

  @override
  String unavailableOverviewOff(int count) {
    return '有不行的日子・$count 位';
  }

  @override
  String unavailableOverviewNoAccount(int count) {
    return '没有账号・$count 位';
  }

  @override
  String get unavailableChanged => '刚有人改过，已经换成最新的';

  @override
  String get unavailableHintFor => '点一天标记，拖过去可以一次标好几天。';

  @override
  String unavailableOverviewFree(int count) {
    return '都可以・$count 位';
  }

  @override
  String planAskDaysOffBecause(String days, String note) {
    return '$days 不行：$note';
  }

  @override
  String planAskPartly(String month) {
    return '只填到 $month';
  }

  @override
  String planAskPartlyDaysOff(String month, String days) {
    return '只填到 $month・$days 不行';
  }

  @override
  String planAskDayWeekday(String date, String weekday) {
    return '$date（$weekday）';
  }

  @override
  String get planAskAllFree => '都可以';

  @override
  String planAskRemind(int count) {
    return '再通知这 $count 位';
  }

  @override
  String get notifSwap => '找人代／交换';

  @override
  String get notifSwapSub => '找人代、交换、填不能服事的日子';

  @override
  String get notifEvent => '活动';

  @override
  String get notifEventSub => '新增或取消活动时';

  @override
  String get notifNightHold => '晚上 10 点后的通知，会在隔天早上 7 点送出';

  @override
  String get swapMenu => '找人代／交换';

  @override
  String get myDutyHere => '你的服事';

  @override
  String get swapAskCover => '我不行';

  @override
  String get swapAskCoverSub => '送给名单上那天有空的同工，先按“我来”的人接手';

  @override
  String get swapAskSwap => '和别周交换';

  @override
  String get swapAskSwapSub => '挑一天和那天的人换，对方接受才换';

  @override
  String get swapAskAnyone => '请有空的人代';

  @override
  String get swapAskOne => '找一位同工代';

  @override
  String get swapAskOneSub => '挑一位来问，对方按“我来”才换';

  @override
  String swapSoon(int days) {
    return '离服事只剩 $days 天，也请直接跟负责人说一声';
  }

  @override
  String get swapSoonToday => '今天就要服事，也请直接跟负责人说一声';

  @override
  String swapPickCoverListed(String duty) {
    return '$duty的同工';
  }

  @override
  String get swapNoOne => '没有别人可以问';

  @override
  String swapAskedOne(String name) {
    return '已请“$name”代，对方按“我来”才换';
  }

  @override
  String swapPendingOne(String name) {
    return '已请“$name”代，还没有回应';
  }

  @override
  String swapAskedCover(int count) {
    return '已请 $count 位同工代，有人接手会通知你';
  }

  @override
  String swapAskedSwap(String name) {
    return '已请“$name”交换，对方接受才换';
  }

  @override
  String swapPickTitle(String duty) {
    return '和谁交换$duty？';
  }

  @override
  String get swapNoDays => '之后没有人能和你换';

  @override
  String get swapPendingCover => '已请人代，还没有人接手';

  @override
  String swapPendingSwap(String name) {
    return '已请“$name”交换，还没有回应';
  }

  @override
  String get swapWithdraw => '收回';

  @override
  String get swapWithdrawn => '已收回';

  @override
  String get swapRequestTitle => '找人代／交换';

  @override
  String get swapWaitingForYou => '等你回复';

  @override
  String swapCoverAsks(String name) {
    return '“$name”想请你代';
  }

  @override
  String get homeOpenCovers => '还没有人接手';

  @override
  String homeCoverLooking(String name) {
    return '“$name”在找人代';
  }

  @override
  String swapSwapAsks(String name) {
    return '“$name”想和你交换';
  }

  @override
  String get swapYouGet => '你改成';

  @override
  String swapTheyGet(String name) {
    return '“$name”改成';
  }

  @override
  String get swapTake => '我来';

  @override
  String get swapAccept => '接受';

  @override
  String get swapDecline => '不方便';

  @override
  String get swapTook => '已接手';

  @override
  String get swapTraded => '已交换';

  @override
  String get swapDeclined => '已回复不方便';

  @override
  String swapStatusTaken(String name) {
    return '“$name”已经接手了';
  }

  @override
  String get swapStatusMine => '你接手了';

  @override
  String swapStatusWithdrawn(String name) {
    return '“$name”收回了这个请求';
  }

  @override
  String get swapStatusVoided => '这个请求已经不算了：服事表改过，或日子已经过了';

  @override
  String get swapStatusDeclined => '你说了不方便';

  @override
  String get errSwapClosed => '这个请求已经结束了';

  @override
  String get swapOutCover => '已请人代';

  @override
  String get swapOutTold => '已说不行';

  @override
  String get swapToldCover => '已告诉负责人和同工你不行';

  @override
  String get swapOutSwap => '已请交换';

  @override
  String get family => '家人';

  @override
  String familyCount(int count) {
    return '$count 位';
  }

  @override
  String get familyAdd => '加入家人';

  @override
  String familyMe(String name) {
    return '$name（你）';
  }

  @override
  String get familyWaiting => '等对方接受';

  @override
  String get familyFooter => '家人的服事会列在你的首页。没有账号的家人被排到服事时，也通知你。';

  @override
  String familyMoveOutLabel(String name) {
    return '把$name移出家人';
  }

  @override
  String get familyWithdraw => '收回';

  @override
  String familyWithdrawLabel(String name) {
    return '收回给$name的邀请';
  }

  @override
  String familyMovedOut(String name) {
    return '已把$name移出家人';
  }

  @override
  String familyMoveOutAsk(String name) {
    return '把$name移出家人？';
  }

  @override
  String familyTakeOutLabel(String name, String family) {
    return '把$name移出$family的家';
  }

  @override
  String familyTakeOutAsk(String name, String family) {
    return '把$name移出$family的家？';
  }

  @override
  String familyAsksYou(String name) {
    return '$name想加你为家人';
  }

  @override
  String get familyDecline => '不要';

  @override
  String familyDeclineLabel(String name) {
    return '不要和$name成为家人';
  }

  @override
  String familyAcceptLabel(String name) {
    return '接受$name的家人邀请';
  }

  @override
  String get myFamilyServicesTitle => '我和家人接下来的服事';

  @override
  String serviceDutyCount(int count) {
    return '$count 项';
  }

  @override
  String serviceItemCount(int count) {
    return '$count 个';
  }

  @override
  String get servicePartNone => '没有';

  @override
  String get noService => '没有聚会';

  @override
  String get noServiceDay => '这天没有聚会';

  @override
  String noServiceAsk(String day) {
    return '$day没有聚会？';
  }

  @override
  String noServiceTold(int count) {
    return '已经排的 $count 位会收到通知';
  }

  @override
  String noServiceDone(String day) {
    return '$day没有聚会';
  }

  @override
  String get restoreService => '恢复聚会';

  @override
  String get noServiceReason => '原因';

  @override
  String get noServiceReasonTitle => '没有聚会的原因';

  @override
  String get noServiceReasonHint => '过年暂停、联合聚会…';

  @override
  String noServiceBecause(String reason) {
    return '没有聚会・$reason';
  }

  @override
  String get moveDay => '改到别天';

  @override
  String moveDayAsk(String day) {
    return '改到 $day？';
  }

  @override
  String moveTo(String day) {
    return '改到 $day';
  }

  @override
  String movedTo(String day) {
    return '改到 $day';
  }

  @override
  String movedFrom(String day) {
    return '从 $day 改过来';
  }

  @override
  String get moveBack => '改回';

  @override
  String movedBack(String day) {
    return '改回 $day';
  }

  @override
  String get dutyOrderChanged => '已调整这天的顺序';

  @override
  String get dutyOrderReset => '已还原这天的顺序';

  @override
  String get dutyOrderResetAction => '还原成聚会的顺序';

  @override
  String moveDayTaken(String day) {
    return '$day已经有聚会';
  }

  @override
  String moveDayPaused(String day) {
    return '$day暂停回报人数';
  }

  @override
  String get moveWhich => '哪一次聚会？';

  @override
  String movedDays(String from, String to) {
    return '$from 改到 $to';
  }

  @override
  String get holdToReorder => '按住拖动排序';

  @override
  String dutyLeadName(String service, String duty) {
    return '$service$duty';
  }

  @override
  String canDutyLead(String service, String duty) {
    return '排$service的$duty，也可以改这一项的名单';
  }

  @override
  String dutyLeadsCan(int count, String leads, String service, String duty) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$leads都可以排$service的$duty，也可以改这一项的名单',
      one: '$leads可以排$service的$duty，也可以改这一项的名单',
    );
    return '$_temp0';
  }

  @override
  String dutyOnceLeads(String service, String duty) {
    return '指派之后，负责人可以排$service的$duty，也可以改这一项的名单';
  }

  @override
  String dutyLeadsLine(String leads) {
    return '$leads 负责';
  }

  @override
  String ministryLeadsCanEvents(int count, String leads) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$leads都可以新增、修改这些活动，排它们的服事',
      one: '$leads可以新增、修改这些活动，排它们的服事',
    );
    return '$_temp0';
  }

  @override
  String get ministryOnceLeadsEvents => '指派之后，负责人可以新增、修改这些活动，排它们的服事';

  @override
  String get addAnotherSmallGroupLead => '再加一位小组长';

  @override
  String get offering => '奉献统计';

  @override
  String get offeringSub => '记录每场聚会的奉献总额，不记个人';

  @override
  String get offeringSettings => '奉献设定';

  @override
  String get offeringTypes => '奉献类型';

  @override
  String get offeringAddType => '新增类型';

  @override
  String get offeringTypeName => '类型名称';

  @override
  String get offeringCurrency => '币别';

  @override
  String get offeringWho => '谁能查看';

  @override
  String get offeringWhoSub => '管理员和牧者可以查看金额，行政和财务另外指定';

  @override
  String get offeringOfficeSees => '行政也能查看金额';

  @override
  String get offeringFinance => '财务';

  @override
  String get offeringNobody => '没有';

  @override
  String get offeringFilled => '已填';

  @override
  String get offeringUnfilled => '未填';

  @override
  String get offeringNone => '没收奉献';

  @override
  String get offeringThisNone => '这次没收奉献';

  @override
  String get offeringConfirmedBy => '确认的人';

  @override
  String get offeringTotal => '合计';

  @override
  String get offeringNoTypes => '先设定奉献类型';

  @override
  String offeringCurrencyName(String code) {
    String _temp0 = intl.Intl.selectLogic(
      code,
      {
        'TWD': '新台币',
        'CNY': '人民币',
        'USD': '美元',
        'JPY': '日元',
        'KRW': '韩元',
        'EUR': '欧元',
        'BRL': '巴西雷亚尔',
        'HKD': '港币',
        'MYR': '马币',
        'other': '$code',
      },
    );
    return '$_temp0';
  }

  @override
  String get notifOffering => '奉献提醒';

  @override
  String get notifOfferingSub => '聚会当天和隔天 21:00 还没人填时';

  @override
  String get offeringStats => '统计';

  @override
  String get offeringRow => '奉献';

  @override
  String offeringOf(String name) {
    return '$name的奉献';
  }

  @override
  String get statsAverage => '平均每次';

  @override
  String get statsNoData => '没有数据';

  @override
  String offeringRemindLate(String names, int days) {
    return '$names没有提醒，负责回报的人只能填最近 $days 天';
  }

  @override
  String get offeringFill => '填写奉献';

  @override
  String get offeringExport => '导出';

  @override
  String offeringStatsWeeks(int count) {
    return '近 $count 周';
  }

  @override
  String get offeringCsvFile => '奉献.csv';

  @override
  String get offeringCsvDate => '日期';

  @override
  String get offeringCsvGroup => '聚会';

  @override
  String get offeringCsvType => '类型';

  @override
  String get offeringCsvAmount => '金额';

  @override
  String get offeringCsvBy => '填写人';

  @override
  String get offeringStatsMonths => '按月';

  @override
  String get offeringStatsYears => '按年';

  @override
  String get offeringDeletedService => '已删除的聚会';

  @override
  String offeringTypesFull(int count) {
    return '奉献类型最多 $count 个';
  }

  @override
  String get calNationalHolidays => '法定节假日';

  @override
  String get calNationalHoliday => '法定节假日';

  @override
  String get calFeasts => '以色列节期';

  @override
  String get holidayObserved => '补假';

  @override
  String feastSunsets(String from, String to) {
    return '$from 日落 – $to 日落';
  }

  @override
  String get feastPassover => '逾越节';

  @override
  String get feastUnleavenedBread => '无酵节';

  @override
  String get feastFirstFruits => '初熟节';

  @override
  String get feastPentecost => '五旬节';

  @override
  String get feastTrumpets => '吹角节';

  @override
  String get feastAtonement => '赎罪日';

  @override
  String get feastTabernacles => '住棚节';

  @override
  String get countryOrRegion => '国家或地区';

  @override
  String get countryTW => '台湾';

  @override
  String get countryHK => '香港';

  @override
  String get countryMO => '澳门';

  @override
  String get countryCN => '中国大陆';

  @override
  String get countrySG => '新加坡';

  @override
  String get countryMY => '马来西亚';

  @override
  String get countryUS => '美国';

  @override
  String get countryCA => '加拿大';

  @override
  String get countryJP => '日本';

  @override
  String get countryKR => '韩国';

  @override
  String get countryDE => '德国';

  @override
  String get countryGB => '英国';

  @override
  String get countryAU => '澳大利亚';

  @override
  String get countryOther => '其他';

  @override
  String get holidaySources => '法定节假日：行政院人事行政总处（CC BY 4.0）、holidays（MIT）。以色列节期：Hebcal（CC BY 4.0）。';

  @override
  String dutyRemoveTitle(String name) {
    return '删除“$name”';
  }

  @override
  String get dutyRemoveAhead => '未来的服事表也移除';

  @override
  String get dutyRemoveAheadFooter => '今天和以前的不变，排到的同工会收到通知';

  @override
  String dutyRemoveKeptFooter(String name) {
    return '已经排好的服事表会留着“$name”';
  }

  @override
  String dutyRemoveFromCount(int count) {
    return '明天起有 $count 天';
  }

  @override
  String dutyRemovedFromDays(String name, int count) {
    return '已删除“$name”，也从 $count 天的服事表移除';
  }

  @override
  String get dutyRemoveUndoChanged => '服事表后来改过，没有撤销';

  @override
  String get planRemoveDuty => '移除服事项目';

  @override
  String get planRemoveDutyGone => '设置里没有，服事表上还有';

  @override
  String planRemoveDutySet(String service) {
    return '$service的服事项目';
  }

  @override
  String planRemoveDutyDays(int count) {
    return '$count 天';
  }

  @override
  String planRemoveDutyTitle(String name) {
    return '移除“$name”';
  }

  @override
  String get selectAll => '全选';

  @override
  String get selectNone => '全不选';

  @override
  String get planRemoveDutyHeader => '明天起排好的服事表';

  @override
  String get planRemoveDutyFooter => '今天和以前的服事表不会变';

  @override
  String planRemoveDutyFrom(int count) {
    return '从 $count 天移除';
  }

  @override
  String planRemovedFromDays(int count, String name) {
    return '已从 $count 天移除“$name”';
  }

  @override
  String get planRemoveDutyNone => '明天起还没有排好的服事表';

  @override
  String importDutyRenamed(int count, String from, String to) {
    return '已把 $count 天的“$from”改成“$to”';
  }

  @override
  String sharedImages(int count) {
    return '$count 张图片';
  }

  @override
  String sharedImagesExtra(int max) {
    return '一次最多 $max 张，多的没有传过来';
  }

  @override
  String sharedImagesUnreadable(int count) {
    return '有 $count 张图片打不开，没有传过来';
  }

  @override
  String get sharedFileExtra => '一次只能导入一个文件，其他的没有传过来';

  @override
  String get sharedImportFor => '哪个聚会的服事表';

  @override
  String get sharedImportRead => '识别';

  @override
  String get sharedImportSignIn => '登录后就能导入刚才的图片';

  @override
  String get sharedImportSignInFile => '登录后就能导入刚才的文件';

  @override
  String get sharedImportCannot => '能安排服事的人才能导入服事表，请找教会的管理员';

  @override
  String get sharedImportNoChurch => '要先加入教会，才能导入服事表。加入后再把图片分享过来就好。';

  @override
  String get sharedImportNoChurchFile => '要先加入教会，才能导入服事表。加入后再把文件分享过来就好。';

  @override
  String get sharedImportJoin => '加入教会';

  @override
  String get importDutiesNoMatch => '还没对到的服事项目';

  @override
  String importWhichDuty(String name) {
    return '“$name”是哪一项';
  }

  @override
  String get importOtherDuties => '其他服事项目';

  @override
  String importOnlyTheseDays(String name) {
    return '只在这几天加“$name”';
  }

  @override
  String get importOnlyTheseNote => '只在这几天加';

  @override
  String importDutyAdded(String role, String service) {
    return '已添加“$role”到$service的服事项目';
  }

  @override
  String get importReplaces => '会取代原本排的人';

  @override
  String importMatchedCount(int count) {
    return '$count 个';
  }

  @override
  String get importAddedStaff => '新增同工';

  @override
  String get importOnceDetail => '只写名字，不会新增同工';

  @override
  String importConfirmFirst(int count) {
    return '还有 $count 项要确认';
  }

  @override
  String get importPhoto => '照片';

  @override
  String get originalFile => '原文件';

  @override
  String get originalFileNoApp => '找不到可以打开这个文件的 App';

  @override
  String get importUnfinished => '导入还没完成';

  @override
  String get importContinue => '继续';

  @override
  String get importContinueLast => '继续上次的导入';

  @override
  String importDateRange(String first, String last) {
    return '$first–$last';
  }

  @override
  String importApplyDays(int days) {
    return '导入 $days 天';
  }

  @override
  String importSkipDuty(String name) {
    return '不导入“$name”';
  }

  @override
  String importDutySkipped(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 天的“$name”都不导入',
      one: '1 天的“$name”不导入',
    );
    return '$_temp0';
  }

  @override
  String get importDutiesSkipped => '不导入的服事项目';

  @override
  String importEventsRead(int count) {
    return '读到 $count 个活动';
  }

  @override
  String importPickName(String name) {
    return '选$name';
  }

  @override
  String importPickFor(String from, String to) {
    return '“$from”选$to';
  }

  @override
  String importNameChanged(String from, String to) {
    return '已把“$from”改成“$to”';
  }

  @override
  String get rosterCopyText => '复制文字';

  @override
  String copyTextTitle(String name) {
    return '$name服事表';
  }

  @override
  String copyTextLine(String label, String value) {
    return '$label：$value';
  }

  @override
  String copyTextTagged(String date, String tag) {
    return '$date・$tag';
  }

  @override
  String get copyTextNext => '下次';

  @override
  String get copyTextPickDates => '自定义';

  @override
  String get copyTextButton => '复制';

  @override
  String get copyTextDone => '已复制服事表';

  @override
  String get copyTextNoneThisMonth => '这个月没有服事表';

  @override
  String get copyTextNone => '接下来没有服事表';

  @override
  String get copyTextNothingPicked => '还没选日期';

  @override
  String get shareRosterTitle => '分享服事表';

  @override
  String get shareRosterImage => '图片';

  @override
  String get shareRosterText => '文字';

  @override
  String get shareRosterTable => '表格';

  @override
  String get shareRosterRange => '范围';

  @override
  String shareRosterUntil(String month) {
    return '到$month';
  }

  @override
  String get shareRosterPasteHint => '可以粘贴到 Excel 或 Google 表格';

  @override
  String get shareRosterSaveCsv => '存为 CSV 文件';

  @override
  String get rosterTableDate => '日期';

  @override
  String get rosterTableWeekday => '星期';

  @override
  String get rosterTableTopic => '主题、特别活动';

  @override
  String shareRosterFileRange(String from, String to) {
    return '$from到$to';
  }

  @override
  String shareRosterNext(String date) {
    return '下次・$date';
  }

  @override
  String get shareRosterNext7Days => '接下来 7 天';

  @override
  String shareRosterMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个月',
    );
    return '$_temp0';
  }

  @override
  String shareRosterPrevMonths(int count) {
    return '前 $count 个月';
  }

  @override
  String shareRosterNextMonths(int count) {
    return '后 $count 个月';
  }

  @override
  String get shareRosterNone => '这段时间没有服事表';

  @override
  String get shareRosterTooMany => '天数太多，请选短一点的范围';

  @override
  String shareRosterShareCount(int count) {
    return '分享 $count 张';
  }

  @override
  String rosterImagePart(String range, int part, int count) {
    return '$range（$part/$count）';
  }

  @override
  String rosterImageDates(String from, String to) {
    return '$from－$to';
  }

  @override
  String get shareRosterFullScreen => '以全屏幕查看';

  @override
  String get heardFromQuestion => '你从哪里知道马大别忙？';

  @override
  String get heardFromFriend => '朋友或其他教会介绍';

  @override
  String get heardFromChatGroup => 'LINE 或 WhatsApp 群组';

  @override
  String get heardFromSearch => 'Google 搜索';

  @override
  String heardFromStoreSearch(String store) {
    String _temp0 = intl.Intl.selectLogic(
      store,
      {
        'appStore': 'App Store 搜索',
        'googlePlay': 'Google Play 搜索',
        'other': 'App Store 或 Google Play 搜索',
      },
    );
    return '$_temp0';
  }

  @override
  String get heardFromOther => '其他';

  @override
  String get heardFromSkip => '跳过';

  @override
  String get adminHeardFrom => '从哪里知道';

  @override
  String homeWidgetInDays(String days) {
    return '$days 天后';
  }

  @override
  String homeWidgetMoreDuties(String names, String count, String others) {
    String _temp0 = intl.Intl.selectLogic(
      others,
      {
        'other': '',
      },
    );
    return '$names等 $count 项$_temp0';
  }

  @override
  String homeWidgetOtherDuties(String count) {
    return '另有 $count 项';
  }

  @override
  String get homeWidgetSignedOut => '登录后查看你的服事';

  @override
  String get homeWidgetNoChurch => '打开 App 加入教会';

  @override
  String get homeWidgetStale => '打开 App 更新服事';
}
