import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_it.dart';
import 'app_localizations_ja.dart';
import 'app_localizations_ko.dart';
import 'app_localizations_pt.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of L10n
/// returned by `L10n.of(context)`.
///
/// Applications need to include `L10n.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: L10n.localizationsDelegates,
///   supportedLocales: L10n.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the L10n.supportedLocales
/// property.
abstract class L10n {
  L10n(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static L10n of(BuildContext context) {
    return Localizations.of<L10n>(context, L10n)!;
  }

  static const LocalizationsDelegate<L10n> delegate = _L10nDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
    Locale('es'),
    Locale('it'),
    Locale('ja'),
    Locale('ko'),
    Locale('pt'),
    Locale('zh'),
    Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
  ];

  /// No description provided for @appName.
  ///
  /// In zh, this message translates to:
  /// **'馬大別忙'**
  String get appName;

  /// No description provided for @tabHome.
  ///
  /// In zh, this message translates to:
  /// **'首頁'**
  String get tabHome;

  /// No description provided for @tabRosters.
  ///
  /// In zh, this message translates to:
  /// **'服事表'**
  String get tabRosters;

  /// No description provided for @tabCalendar.
  ///
  /// In zh, this message translates to:
  /// **'行事曆'**
  String get tabCalendar;

  /// No description provided for @tabSettings.
  ///
  /// In zh, this message translates to:
  /// **'設定'**
  String get tabSettings;

  /// No description provided for @undo.
  ///
  /// In zh, this message translates to:
  /// **'復原'**
  String get undo;

  /// No description provided for @cancel.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In zh, this message translates to:
  /// **'儲存'**
  String get save;

  /// No description provided for @done.
  ///
  /// In zh, this message translates to:
  /// **'完成'**
  String get done;

  /// No description provided for @refresh.
  ///
  /// In zh, this message translates to:
  /// **'重新整理'**
  String get refresh;

  /// No description provided for @retry.
  ///
  /// In zh, this message translates to:
  /// **'再試一次'**
  String get retry;

  /// No description provided for @search.
  ///
  /// In zh, this message translates to:
  /// **'搜尋'**
  String get search;

  /// No description provided for @clear.
  ///
  /// In zh, this message translates to:
  /// **'清除'**
  String get clear;

  /// No description provided for @selected.
  ///
  /// In zh, this message translates to:
  /// **'已選取'**
  String get selected;

  /// No description provided for @close.
  ///
  /// In zh, this message translates to:
  /// **'關閉'**
  String get close;

  /// No description provided for @add.
  ///
  /// In zh, this message translates to:
  /// **'新增'**
  String get add;

  /// No description provided for @delete.
  ///
  /// In zh, this message translates to:
  /// **'刪除'**
  String get delete;

  /// No description provided for @edit.
  ///
  /// In zh, this message translates to:
  /// **'編輯'**
  String get edit;

  /// No description provided for @deleted.
  ///
  /// In zh, this message translates to:
  /// **'已刪除'**
  String get deleted;

  /// Toast after deleting a 服事項目 or 常用特別活動 from a service, with 復原
  ///
  /// In zh, this message translates to:
  /// **'已刪除「{name}」'**
  String deletedName(String name);

  /// No description provided for @loadFailed.
  ///
  /// In zh, this message translates to:
  /// **'載入失敗，請檢查網路後再試一次'**
  String get loadFailed;

  /// No description provided for @saveFailed.
  ///
  /// In zh, this message translates to:
  /// **'沒有儲存成功，請檢查網路後再試一次'**
  String get saveFailed;

  /// No description provided for @noPermission.
  ///
  /// In zh, this message translates to:
  /// **'你沒有權限做這件事'**
  String get noPermission;

  /// Placeholder for a tab that is not built yet
  ///
  /// In zh, this message translates to:
  /// **'還在做'**
  String get comingSoon;

  /// No description provided for @signInWithGoogle.
  ///
  /// In zh, this message translates to:
  /// **'使用 Google 登入'**
  String get signInWithGoogle;

  /// Apple’s own title for the Sign in with Apple button, as Apple localizes it
  ///
  /// In zh, this message translates to:
  /// **'使用 Apple 登入'**
  String get signInWithApple;

  /// No description provided for @signInWithEmail.
  ///
  /// In zh, this message translates to:
  /// **'使用電子郵件登入'**
  String get signInWithEmail;

  /// No description provided for @copyPageUrl.
  ///
  /// In zh, this message translates to:
  /// **'複製連結'**
  String get copyPageUrl;

  /// No description provided for @pageUrlCopied.
  ///
  /// In zh, this message translates to:
  /// **'已複製連結，貼到 Safari 或 Chrome 開啟'**
  String get pageUrlCopied;

  /// No description provided for @openInSafariTitle.
  ///
  /// In zh, this message translates to:
  /// **'要用網頁版，請改用 Safari 開啟'**
  String get openInSafariTitle;

  /// No description provided for @openInChromeTitle.
  ///
  /// In zh, this message translates to:
  /// **'要用網頁版，請改用 Chrome 開啟'**
  String get openInChromeTitle;

  /// Inside an app’s built-in browser (Instagram, Facebook, LINE…): the first step to open the page in the phone’s own browser
  ///
  /// In zh, this message translates to:
  /// **'點右上角「⋯」'**
  String get openOutsideMenu;

  /// The menu item to choose; its wording differs from app to app
  ///
  /// In zh, this message translates to:
  /// **'選「在外部瀏覽器開啟」'**
  String get openOutsideChoose;

  /// Before the copy-link button, when the menu item is not there
  ///
  /// In zh, this message translates to:
  /// **'找不到的話'**
  String get openOutsideNotFound;

  /// No description provided for @openInChrome.
  ///
  /// In zh, this message translates to:
  /// **'用 Chrome 開啟'**
  String get openInChrome;

  /// No description provided for @signInWithEmailHere.
  ///
  /// In zh, this message translates to:
  /// **'在這裡使用電子郵件登入'**
  String get signInWithEmailHere;

  /// Under the download button on the sign-in page in a phone’s browser
  ///
  /// In zh, this message translates to:
  /// **'手機上請用 App'**
  String get getAppOnPhone;

  /// No description provided for @orSignInOnWeb.
  ///
  /// In zh, this message translates to:
  /// **'或在網頁登入'**
  String get orSignInOnWeb;

  /// No description provided for @loginTagline.
  ///
  /// In zh, this message translates to:
  /// **'馬大！馬大！你為許多的事思慮煩擾，\n但是不可少的只有一件；\n馬利亞已經選擇那上好的福分，\n是不能奪去的。'**
  String get loginTagline;

  /// No description provided for @loginTaglineSource.
  ///
  /// In zh, this message translates to:
  /// **'路加福音 10:41–42（和合本）'**
  String get loginTaglineSource;

  /// On the login page when it was opened from an invite link
  ///
  /// In zh, this message translates to:
  /// **'受邀加入〈{church}〉'**
  String loginInvitedTo(String church);

  /// On a phone's browser, an invite link first offers the app: the heading
  ///
  /// In zh, this message translates to:
  /// **'邀請你加入〈{church}〉'**
  String getAppInvited(String church);

  /// The button to the phone's store; store is App Store or Google Play
  ///
  /// In zh, this message translates to:
  /// **'從 {store} 下載'**
  String getAppFrom(String store);

  /// No description provided for @getAppThenInvite.
  ///
  /// In zh, this message translates to:
  /// **'裝好後，再點一次邀請連結'**
  String get getAppThenInvite;

  /// No description provided for @getAppThenChurch.
  ///
  /// In zh, this message translates to:
  /// **'裝好後，再點一次教會網址'**
  String get getAppThenChurch;

  /// Goes on in the browser instead of getting the app
  ///
  /// In zh, this message translates to:
  /// **'用網頁版'**
  String get useWebVersion;

  /// No description provided for @email.
  ///
  /// In zh, this message translates to:
  /// **'電子郵件'**
  String get email;

  /// No description provided for @password.
  ///
  /// In zh, this message translates to:
  /// **'密碼'**
  String get password;

  /// No description provided for @yourName.
  ///
  /// In zh, this message translates to:
  /// **'你的名字'**
  String get yourName;

  /// Sign-up with email: the name field, asking for the full name the rosters will show
  ///
  /// In zh, this message translates to:
  /// **'姓名'**
  String get yourFullName;

  /// No description provided for @yourNameFooter.
  ///
  /// In zh, this message translates to:
  /// **'顯示在服事表上，建議用全名'**
  String get yourNameFooter;

  /// No description provided for @signIn.
  ///
  /// In zh, this message translates to:
  /// **'登入'**
  String get signIn;

  /// No description provided for @register.
  ///
  /// In zh, this message translates to:
  /// **'註冊'**
  String get register;

  /// No description provided for @createAccount.
  ///
  /// In zh, this message translates to:
  /// **'註冊新帳號'**
  String get createAccount;

  /// No description provided for @haveAccount.
  ///
  /// In zh, this message translates to:
  /// **'已經有帳號？登入'**
  String get haveAccount;

  /// No description provided for @forgotPassword.
  ///
  /// In zh, this message translates to:
  /// **'忘記密碼'**
  String get forgotPassword;

  /// No description provided for @resetSent.
  ///
  /// In zh, this message translates to:
  /// **'重設密碼的信已寄到 {email}'**
  String resetSent(String email);

  /// No description provided for @errInvalidCredential.
  ///
  /// In zh, this message translates to:
  /// **'電子郵件或密碼不對'**
  String get errInvalidCredential;

  /// No description provided for @errEmailInUse.
  ///
  /// In zh, this message translates to:
  /// **'這個電子郵件註冊過了，請直接登入或用 Google 登入'**
  String get errEmailInUse;

  /// No description provided for @errWeakPassword.
  ///
  /// In zh, this message translates to:
  /// **'密碼至少要 6 個字元'**
  String get errWeakPassword;

  /// No description provided for @errInvalidEmail.
  ///
  /// In zh, this message translates to:
  /// **'電子郵件格式不對'**
  String get errInvalidEmail;

  /// No description provided for @errNeedsLink.
  ///
  /// In zh, this message translates to:
  /// **'這個電子郵件已經有帳號。請用原本的方式登入，登入後會自動連在一起。'**
  String get errNeedsLink;

  /// No description provided for @errTooMany.
  ///
  /// In zh, this message translates to:
  /// **'嘗試太多次，請稍後再試'**
  String get errTooMany;

  /// No description provided for @errLastAdmin.
  ///
  /// In zh, this message translates to:
  /// **'教會至少要有一位管理員'**
  String get errLastAdmin;

  /// No description provided for @errNetwork.
  ///
  /// In zh, this message translates to:
  /// **'連不上網路，請檢查後再試一次'**
  String get errNetwork;

  /// No description provided for @errUnknown.
  ///
  /// In zh, this message translates to:
  /// **'發生錯誤，請再試一次'**
  String get errUnknown;

  /// No description provided for @nameRequired.
  ///
  /// In zh, this message translates to:
  /// **'請輸入名字'**
  String get nameRequired;

  /// No description provided for @emailRequired.
  ///
  /// In zh, this message translates to:
  /// **'請輸入電子郵件'**
  String get emailRequired;

  /// No description provided for @verifyEmailTitle.
  ///
  /// In zh, this message translates to:
  /// **'到信箱點驗證連結'**
  String get verifyEmailTitle;

  /// No description provided for @verifyEmailBody.
  ///
  /// In zh, this message translates to:
  /// **'驗證信已寄到 {email}。點信裡的連結後，回到這裡就會自動繼續。'**
  String verifyEmailBody(String email);

  /// No description provided for @verifyEmailNoMail.
  ///
  /// In zh, this message translates to:
  /// **'沒收到？看看垃圾郵件，或重寄一次。'**
  String get verifyEmailNoMail;

  /// No description provided for @verifyResend.
  ///
  /// In zh, this message translates to:
  /// **'重寄驗證信'**
  String get verifyResend;

  /// No description provided for @verifyResent.
  ///
  /// In zh, this message translates to:
  /// **'已重寄'**
  String get verifyResent;

  /// No description provided for @welcomeTitle.
  ///
  /// In zh, this message translates to:
  /// **'加入你的教會'**
  String get welcomeTitle;

  /// No description provided for @welcomeBody.
  ///
  /// In zh, this message translates to:
  /// **'請教會的管理員給你邀請連結'**
  String get welcomeBody;

  /// No description provided for @signedInWith.
  ///
  /// In zh, this message translates to:
  /// **'目前用 {method} 登入'**
  String signedInWith(String method);

  /// No description provided for @switchAccount.
  ///
  /// In zh, this message translates to:
  /// **'使用其他帳號登入'**
  String get switchAccount;

  /// No description provided for @createChurch.
  ///
  /// In zh, this message translates to:
  /// **'建立新教會'**
  String get createChurch;

  /// No description provided for @signOut.
  ///
  /// In zh, this message translates to:
  /// **'登出'**
  String get signOut;

  /// No description provided for @churchName.
  ///
  /// In zh, this message translates to:
  /// **'教會名稱'**
  String get churchName;

  /// No description provided for @createChurchVerifyFirst.
  ///
  /// In zh, this message translates to:
  /// **'驗證電子郵件後才能建立教會'**
  String get createChurchVerifyFirst;

  /// No description provided for @create.
  ///
  /// In zh, this message translates to:
  /// **'建立'**
  String get create;

  /// A 同工 name someone in the church already has, where the name itself is not at hand
  ///
  /// In zh, this message translates to:
  /// **'教會裡已經有人叫這個名字'**
  String get errDuplicateName;

  /// No description provided for @joinTitle.
  ///
  /// In zh, this message translates to:
  /// **'加入〈{church}〉'**
  String joinTitle(String church);

  /// No description provided for @join.
  ///
  /// In zh, this message translates to:
  /// **'加入'**
  String get join;

  /// No description provided for @pasteInviteLink.
  ///
  /// In zh, this message translates to:
  /// **'貼上邀請連結'**
  String get pasteInviteLink;

  /// No description provided for @inviteLinkLabel.
  ///
  /// In zh, this message translates to:
  /// **'邀請連結'**
  String get inviteLinkLabel;

  /// No description provided for @pasteContinue.
  ///
  /// In zh, this message translates to:
  /// **'繼續'**
  String get pasteContinue;

  /// No description provided for @inviteLinkInName.
  ///
  /// In zh, this message translates to:
  /// **'這是邀請連結，要加入這間教會嗎？'**
  String get inviteLinkInName;

  /// No description provided for @inviteLinkNo.
  ///
  /// In zh, this message translates to:
  /// **'清除'**
  String get inviteLinkNo;

  /// No description provided for @notInviteLink.
  ///
  /// In zh, this message translates to:
  /// **'這不是邀請連結'**
  String get notInviteLink;

  /// No description provided for @errNameIsUrl.
  ///
  /// In zh, this message translates to:
  /// **'教會名稱不能是網址'**
  String get errNameIsUrl;

  /// No description provided for @joined.
  ///
  /// In zh, this message translates to:
  /// **'已加入〈{church}〉'**
  String joined(String church);

  /// An invite link opened by someone already in that church
  ///
  /// In zh, this message translates to:
  /// **'你已經是〈{church}〉的同工'**
  String alreadyMember(String church);

  /// No description provided for @errInviteInvalid.
  ///
  /// In zh, this message translates to:
  /// **'找不到這個邀請，請向管理員要新的邀請'**
  String get errInviteInvalid;

  /// No description provided for @errInviteExpired.
  ///
  /// In zh, this message translates to:
  /// **'這個邀請過期了，請向管理員要新的邀請'**
  String get errInviteExpired;

  /// The church is suspended or deleted (教會停用), so nothing can be done in it
  ///
  /// In zh, this message translates to:
  /// **'這間教會已停用'**
  String get errChurchClosed;

  /// No description provided for @churchSuspendedTitle.
  ///
  /// In zh, this message translates to:
  /// **'〈{church}〉已停用'**
  String churchSuspendedTitle(String church);

  /// No description provided for @churchSuspendedBody.
  ///
  /// In zh, this message translates to:
  /// **'有問題請聯絡教會的管理員'**
  String get churchSuspendedBody;

  /// No description provided for @churchDeletedTitle.
  ///
  /// In zh, this message translates to:
  /// **'〈{church}〉已刪除'**
  String churchDeletedTitle(String church);

  /// No description provided for @churchDeletedBody.
  ///
  /// In zh, this message translates to:
  /// **'管理員可以在 {date} 前還原'**
  String churchDeletedBody(String date);

  /// No description provided for @churchDeletedExpired.
  ///
  /// In zh, this message translates to:
  /// **'已經超過 30 天，不能再還原了'**
  String get churchDeletedExpired;

  /// On a deleted or suspended church's page: how to join another church instead
  ///
  /// In zh, this message translates to:
  /// **'要加入其他教會，點管理員給的邀請連結'**
  String get closedJoinOther;

  /// No description provided for @churchUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'無法開啟這間教會'**
  String get churchUnavailable;

  /// Instead of churchUnavailable: offline, and this church was never read on this device
  ///
  /// In zh, this message translates to:
  /// **'離線中'**
  String get churchOfflineTitle;

  /// No description provided for @churchOfflineBody.
  ///
  /// In zh, this message translates to:
  /// **'連上網路就會開啟這間教會'**
  String get churchOfflineBody;

  /// No description provided for @restoreChurch.
  ///
  /// In zh, this message translates to:
  /// **'還原教會'**
  String get restoreChurch;

  /// No description provided for @churchRestored.
  ///
  /// In zh, this message translates to:
  /// **'教會已還原'**
  String get churchRestored;

  /// No description provided for @switchChurch.
  ///
  /// In zh, this message translates to:
  /// **'切換教會'**
  String get switchChurch;

  /// No description provided for @myServicesTitle.
  ///
  /// In zh, this message translates to:
  /// **'我接下來的服事'**
  String get myServicesTitle;

  /// No description provided for @noUpcomingServices.
  ///
  /// In zh, this message translates to:
  /// **'接下來沒有你的服事'**
  String get noUpcomingServices;

  /// No description provided for @viewRosters.
  ///
  /// In zh, this message translates to:
  /// **'看服事表'**
  String get viewRosters;

  /// Home page section for an admin who is still the church's only member
  ///
  /// In zh, this message translates to:
  /// **'開始使用'**
  String get gettingStarted;

  /// Opens the invites page: on the home page's getting started, the members page and the people picker while nobody serves a duty
  ///
  /// In zh, this message translates to:
  /// **'邀請同工'**
  String get inviteMembers;

  /// No description provided for @gettingStartedInviteBody.
  ///
  /// In zh, this message translates to:
  /// **'建立邀請連結，傳給同工'**
  String get gettingStartedInviteBody;

  /// No description provided for @gettingStartedServices.
  ///
  /// In zh, this message translates to:
  /// **'設定聚會'**
  String get gettingStartedServices;

  /// No description provided for @gettingStartedServicesBody.
  ///
  /// In zh, this message translates to:
  /// **'星期幾、要安排哪些服事'**
  String get gettingStartedServicesBody;

  /// No description provided for @nobodyYet.
  ///
  /// In zh, this message translates to:
  /// **'待定'**
  String get nobodyYet;

  /// No description provided for @noServicesConfigured.
  ///
  /// In zh, this message translates to:
  /// **'還沒有設定聚會'**
  String get noServicesConfigured;

  /// No description provided for @setUpServices.
  ///
  /// In zh, this message translates to:
  /// **'設定聚會'**
  String get setUpServices;

  /// No description provided for @noRostersAhead.
  ///
  /// In zh, this message translates to:
  /// **'接下來沒有聚會'**
  String get noRostersAhead;

  /// Top of the schedule tab, for those who can edit it, while every upcoming day of the service is TBD
  ///
  /// In zh, this message translates to:
  /// **'還沒有安排任何人'**
  String get rostersNobodyArranged;

  /// Button under rostersNobodyArranged: opens the first upcoming day to arrange
  ///
  /// In zh, this message translates to:
  /// **'開始安排'**
  String get rostersStartArranging;

  /// Second button under rostersNobodyArranged: reads a roster made elsewhere from a photo or a file
  ///
  /// In zh, this message translates to:
  /// **'匯入服事表'**
  String get rostersImportPhoto;

  /// No description provided for @today.
  ///
  /// In zh, this message translates to:
  /// **'今天'**
  String get today;

  /// No description provided for @tomorrow.
  ///
  /// In zh, this message translates to:
  /// **'明天'**
  String get tomorrow;

  /// No description provided for @offlineShowingCached.
  ///
  /// In zh, this message translates to:
  /// **'離線中，顯示上次的資料'**
  String get offlineShowingCached;

  /// No description provided for @dutyCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 項服事'**
  String dutyCount(int count);

  /// No description provided for @addDuty.
  ///
  /// In zh, this message translates to:
  /// **'新增服事項目'**
  String get addDuty;

  /// An empty event roster's button under 還沒有服事項目, so the words are not said twice
  ///
  /// In zh, this message translates to:
  /// **'新增項目'**
  String get addDutyFirst;

  /// No description provided for @dutyName.
  ///
  /// In zh, this message translates to:
  /// **'服事項目名稱'**
  String get dutyName;

  /// No description provided for @removeDuty.
  ///
  /// In zh, this message translates to:
  /// **'這一天沒有這項服事'**
  String get removeDuty;

  /// No description provided for @dutyRemoved.
  ///
  /// In zh, this message translates to:
  /// **'已移除{duty}'**
  String dutyRemoved(String duty);

  /// Footnote under a list whose rows an admin swipes left to delete: 服事項目, 常用特別活動
  ///
  /// In zh, this message translates to:
  /// **'左滑刪除'**
  String get swipeToDelete;

  /// Under a list whose rows have no drag handle: held, a row moves; swiped left, it is deleted
  ///
  /// In zh, this message translates to:
  /// **'按住拖曳排序，左滑刪除'**
  String get holdToMoveSwipeToDelete;

  /// Header over a day roster's note (text and files) at the bottom of its page
  ///
  /// In zh, this message translates to:
  /// **'備註'**
  String get rosterNote;

  /// Row at the bottom of a day roster, for who arranges it, when it has no note yet
  ///
  /// In zh, this message translates to:
  /// **'新增備註'**
  String get addRosterNote;

  /// Screen-reader label of the small icon on a roster card whose day has a note
  ///
  /// In zh, this message translates to:
  /// **'有備註'**
  String get rosterHasNote;

  /// Button after a note's files, in the sheet editing it
  ///
  /// In zh, this message translates to:
  /// **'附加檔案'**
  String get noteAddFile;

  /// Under the files in the sheet editing a day's note
  ///
  /// In zh, this message translates to:
  /// **'最多 5 個檔案，每個 20 MB 以內\n服事過後 30 天自動刪除'**
  String get noteFilesFooter;

  /// Toast when a picked file is too big to add to a note
  ///
  /// In zh, this message translates to:
  /// **'「{name}」超過 20 MB'**
  String noteFileTooBig(String name);

  /// Toast when a file picked for a note did not upload
  ///
  /// In zh, this message translates to:
  /// **'「{name}」沒有上傳成功'**
  String noteFileFailed(String name);

  /// Screen-reader label of the × on a file in the note sheet
  ///
  /// In zh, this message translates to:
  /// **'移除「{name}」'**
  String noteRemoveFile(String name);

  /// Toast when more files are picked than a note may have
  ///
  /// In zh, this message translates to:
  /// **'最多 5 個檔案'**
  String get noteTooManyFiles;

  /// No description provided for @dutyUpdated.
  ///
  /// In zh, this message translates to:
  /// **'已更新{duty}'**
  String dutyUpdated(String duty);

  /// Header over the people the picker suggests: those the duty was given to, by hand or by being scheduled; anyone else is found by searching
  ///
  /// In zh, this message translates to:
  /// **'建議'**
  String get pickerServes;

  /// No description provided for @pickerOthers.
  ///
  /// In zh, this message translates to:
  /// **'其他同工'**
  String get pickerOthers;

  /// pickerOthers as a row that opens and shuts: how many people are in it
  ///
  /// In zh, this message translates to:
  /// **'其他同工（{count}）'**
  String pickerOthersCount(int count);

  /// No description provided for @pickerEveryone.
  ///
  /// In zh, this message translates to:
  /// **'所有同工'**
  String get pickerEveryone;

  /// No description provided for @pickerSwapDay.
  ///
  /// In zh, this message translates to:
  /// **'和別週交換'**
  String get pickerSwapDay;

  /// No description provided for @pickerOne.
  ///
  /// In zh, this message translates to:
  /// **'選一位'**
  String get pickerOne;

  /// No description provided for @pickerSeveral.
  ///
  /// In zh, this message translates to:
  /// **'選多位'**
  String get pickerSeveral;

  /// No description provided for @holdReplacePerson.
  ///
  /// In zh, this message translates to:
  /// **'換人'**
  String get holdReplacePerson;

  /// No description provided for @pickerOffList.
  ///
  /// In zh, this message translates to:
  /// **'從{duty}名單移除'**
  String pickerOffList(String duty);

  /// No description provided for @pickerLeaveEmpty.
  ///
  /// In zh, this message translates to:
  /// **'先空著'**
  String get pickerLeaveEmpty;

  /// No description provided for @pickerAddStaff.
  ///
  /// In zh, this message translates to:
  /// **'新增同工「{name}」'**
  String pickerAddStaff(String name);

  /// No description provided for @pickerAddStaffDetail.
  ///
  /// In zh, this message translates to:
  /// **'之後加入，就接得到排好的服事'**
  String get pickerAddStaffDetail;

  /// No description provided for @pickerOnce.
  ///
  /// In zh, this message translates to:
  /// **'臨時排「{name}」'**
  String pickerOnce(String name);

  /// No description provided for @pickerSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜尋所有同工'**
  String get pickerSearchHint;

  /// The people picker's search field when the church has 小組, which can be picked for a duty too
  ///
  /// In zh, this message translates to:
  /// **'搜尋同工或小組'**
  String get pickerSearchHintGroups;

  /// The people picker's search field, to one who may add a 同工 by typing a name nobody has
  ///
  /// In zh, this message translates to:
  /// **'搜尋或新增同工'**
  String get pickerSearchAddHint;

  /// pickerSearchAddHint when the church has 小組: 同工 and 小組 are found, only a 同工 is added
  ///
  /// In zh, this message translates to:
  /// **'搜尋同工、小組，或新增'**
  String get pickerSearchAddHintGroups;

  /// Screen reader label of a person in the picker, and of the 安排服事 cell's action: takes them off the duty's list
  ///
  /// In zh, this message translates to:
  /// **'把{name}從{duty}名單移除'**
  String pickerTakeOff(String name, String duty);

  /// No description provided for @dutyListRemoved.
  ///
  /// In zh, this message translates to:
  /// **'已從{duty}名單移除{names}'**
  String dutyListRemoved(String duty, String names);

  /// No description provided for @orderSaved.
  ///
  /// In zh, this message translates to:
  /// **'已更新順序'**
  String get orderSaved;

  /// No description provided for @swap.
  ///
  /// In zh, this message translates to:
  /// **'交換'**
  String get swap;

  /// No description provided for @swapWith.
  ///
  /// In zh, this message translates to:
  /// **'和誰交換{duty}？'**
  String swapWith(String duty);

  /// No description provided for @swapWhich.
  ///
  /// In zh, this message translates to:
  /// **'交換哪一位？'**
  String get swapWhich;

  /// No description provided for @swapNone.
  ///
  /// In zh, this message translates to:
  /// **'其他日期沒有可以交換的人'**
  String get swapNone;

  /// No description provided for @swapped.
  ///
  /// In zh, this message translates to:
  /// **'已交換「{a}」和「{b}」'**
  String swapped(String a, String b);

  /// No description provided for @moved.
  ///
  /// In zh, this message translates to:
  /// **'已把「{name}」移到 {day}'**
  String moved(String name, String day);

  /// No description provided for @emptySlot.
  ///
  /// In zh, this message translates to:
  /// **'待定'**
  String get emptySlot;

  /// No description provided for @removeFromDuty.
  ///
  /// In zh, this message translates to:
  /// **'從{duty}移除'**
  String removeFromDuty(String duty);

  /// No description provided for @events.
  ///
  /// In zh, this message translates to:
  /// **'特別活動'**
  String get events;

  /// No description provided for @eventsUpdated.
  ///
  /// In zh, this message translates to:
  /// **'已更新特別活動'**
  String get eventsUpdated;

  /// No description provided for @customEvent.
  ///
  /// In zh, this message translates to:
  /// **'自訂特別活動'**
  String get customEvent;

  /// Row at the end of a service's common special events (服事設定): adds one
  ///
  /// In zh, this message translates to:
  /// **'新增特別活動'**
  String get addEvent;

  /// No description provided for @eventName.
  ///
  /// In zh, this message translates to:
  /// **'特別活動名稱'**
  String get eventName;

  /// No description provided for @eventColor.
  ///
  /// In zh, this message translates to:
  /// **'顏色'**
  String get eventColor;

  /// No description provided for @colorName0.
  ///
  /// In zh, this message translates to:
  /// **'紅'**
  String get colorName0;

  /// No description provided for @colorName1.
  ///
  /// In zh, this message translates to:
  /// **'橘'**
  String get colorName1;

  /// No description provided for @colorName2.
  ///
  /// In zh, this message translates to:
  /// **'黃'**
  String get colorName2;

  /// No description provided for @colorName3.
  ///
  /// In zh, this message translates to:
  /// **'綠'**
  String get colorName3;

  /// No description provided for @colorName4.
  ///
  /// In zh, this message translates to:
  /// **'藍'**
  String get colorName4;

  /// No description provided for @colorName5.
  ///
  /// In zh, this message translates to:
  /// **'紫'**
  String get colorName5;

  /// No description provided for @colorName6.
  ///
  /// In zh, this message translates to:
  /// **'青綠'**
  String get colorName6;

  /// No description provided for @colorName7.
  ///
  /// In zh, this message translates to:
  /// **'粉紅'**
  String get colorName7;

  /// No description provided for @colorName8.
  ///
  /// In zh, this message translates to:
  /// **'黃綠'**
  String get colorName8;

  /// No description provided for @colorName9.
  ///
  /// In zh, this message translates to:
  /// **'棕'**
  String get colorName9;

  /// A 行事曆 活動 with no color of its own: the first of its color dots, as it looks with none
  ///
  /// In zh, this message translates to:
  /// **'灰'**
  String get colorNameGrey;

  /// A day's 每週主題: 「＋ 主題」 beside 「＋ 特別活動」 under the date on the day's page, for one with none; shown as plain words under the date. Also the colour menu's choice in 匯入 for a 特別活動 with no colour
  ///
  /// In zh, this message translates to:
  /// **'主題'**
  String get eventTheme;

  /// The 每週主題 sheet's title: the day (月日) and 主題
  ///
  /// In zh, this message translates to:
  /// **'{date}的主題'**
  String themeOf(String date);

  /// Greyed in the 每週主題 sheet's empty field
  ///
  /// In zh, this message translates to:
  /// **'講題、經文…'**
  String get themeHint;

  /// No description provided for @deleteTheme.
  ///
  /// In zh, this message translates to:
  /// **'刪除主題'**
  String get deleteTheme;

  /// No description provided for @themeUpdated.
  ///
  /// In zh, this message translates to:
  /// **'已更新主題'**
  String get themeUpdated;

  /// No description provided for @themeDeleted.
  ///
  /// In zh, this message translates to:
  /// **'已刪除主題'**
  String get themeDeleted;

  /// No description provided for @name.
  ///
  /// In zh, this message translates to:
  /// **'名字'**
  String get name;

  /// No description provided for @nameSaved.
  ///
  /// In zh, this message translates to:
  /// **'已更新名字'**
  String get nameSaved;

  /// No description provided for @language.
  ///
  /// In zh, this message translates to:
  /// **'語言'**
  String get language;

  /// No description provided for @languageSystem.
  ///
  /// In zh, this message translates to:
  /// **'系統預設'**
  String get languageSystem;

  /// No description provided for @churchInfo.
  ///
  /// In zh, this message translates to:
  /// **'教會資訊'**
  String get churchInfo;

  /// No description provided for @manageChurch.
  ///
  /// In zh, this message translates to:
  /// **'管理教會'**
  String get manageChurch;

  /// No description provided for @lineCommunity.
  ///
  /// In zh, this message translates to:
  /// **'LINE 社群'**
  String get lineCommunity;

  /// No description provided for @whatsAppGroup.
  ///
  /// In zh, this message translates to:
  /// **'WhatsApp 群組'**
  String get whatsAppGroup;

  /// Row in 設定 above 關於, and the title of its sheet: our own Instagram, Threads, Facebook and YouTube. Shown in Chinese only, as the posts are.
  ///
  /// In zh, this message translates to:
  /// **'追蹤我們'**
  String get followUs;

  /// No description provided for @members.
  ///
  /// In zh, this message translates to:
  /// **'同工'**
  String get members;

  /// No description provided for @invites.
  ///
  /// In zh, this message translates to:
  /// **'邀請'**
  String get invites;

  /// No description provided for @notifications.
  ///
  /// In zh, this message translates to:
  /// **'通知'**
  String get notifications;

  /// Second tab of the 通知 page (#317): what each release added
  ///
  /// In zh, this message translates to:
  /// **'新功能'**
  String get whatsNewTab;

  /// No description provided for @account.
  ///
  /// In zh, this message translates to:
  /// **'帳號'**
  String get account;

  /// Row in 設定 and the title of its page: the version, updates, the privacy policy and the terms
  ///
  /// In zh, this message translates to:
  /// **'關於馬大別忙'**
  String get about;

  /// No description provided for @deleteAccount.
  ///
  /// In zh, this message translates to:
  /// **'刪除帳號'**
  String get deleteAccount;

  /// No description provided for @privacyPolicy.
  ///
  /// In zh, this message translates to:
  /// **'隱私權政策'**
  String get privacyPolicy;

  /// No description provided for @cookieSettings.
  ///
  /// In zh, this message translates to:
  /// **'Cookie 設定'**
  String get cookieSettings;

  /// Switch in 關於 of the store apps, in Europe: counting how the app is used (Google Analytics)
  ///
  /// In zh, this message translates to:
  /// **'分享使用狀況'**
  String get shareUsage;

  /// No description provided for @shareUsageTitle.
  ///
  /// In zh, this message translates to:
  /// **'要分享使用狀況嗎？'**
  String get shareUsageTitle;

  /// In the sheet asking for it, in Europe, at the first launch. The page named is `about`
  ///
  /// In zh, this message translates to:
  /// **'同意的話，我們會用 Google Analytics 統計 App 的使用狀況。之後可以在「關於馬大別忙」更改。'**
  String get shareUsageBody;

  /// No description provided for @shareUsageDecline.
  ///
  /// In zh, this message translates to:
  /// **'不同意'**
  String get shareUsageDecline;

  /// No description provided for @shareUsageAgree.
  ///
  /// In zh, this message translates to:
  /// **'同意'**
  String get shareUsageAgree;

  /// No description provided for @termsOfService.
  ///
  /// In zh, this message translates to:
  /// **'服務條款'**
  String get termsOfService;

  /// No description provided for @developer.
  ///
  /// In zh, this message translates to:
  /// **'開發'**
  String get developer;

  /// No description provided for @components.
  ///
  /// In zh, this message translates to:
  /// **'元件'**
  String get components;

  /// No description provided for @testCrash.
  ///
  /// In zh, this message translates to:
  /// **'測試當機'**
  String get testCrash;

  /// No description provided for @operatorConsole.
  ///
  /// In zh, this message translates to:
  /// **'平台後台'**
  String get operatorConsole;

  /// No description provided for @leaveChurch.
  ///
  /// In zh, this message translates to:
  /// **'退出教會'**
  String get leaveChurch;

  /// No description provided for @leaveChurchTitle.
  ///
  /// In zh, this message translates to:
  /// **'退出〈{church}〉？'**
  String leaveChurchTitle(String church);

  /// No description provided for @leaveChurchBody.
  ///
  /// In zh, this message translates to:
  /// **'需要重新邀請才能回來'**
  String get leaveChurchBody;

  /// Over leaveChurchBody, asked before leaving the church, of who connected its Google Calendar.
  ///
  /// In zh, this message translates to:
  /// **'教會的 Google 日曆是你連接的，退出後會中斷連接'**
  String get leaveChurchCalendar;

  /// No description provided for @leave.
  ///
  /// In zh, this message translates to:
  /// **'退出教會'**
  String get leave;

  /// No description provided for @leftChurch.
  ///
  /// In zh, this message translates to:
  /// **'已退出〈{church}〉'**
  String leftChurch(String church);

  /// No description provided for @adminCannotLeave.
  ///
  /// In zh, this message translates to:
  /// **'要退出教會，先把管理員交給別人'**
  String get adminCannotLeave;

  /// No description provided for @churchLogo.
  ///
  /// In zh, this message translates to:
  /// **'教會 logo'**
  String get churchLogo;

  /// No description provided for @uploadLogo.
  ///
  /// In zh, this message translates to:
  /// **'上傳 logo'**
  String get uploadLogo;

  /// No description provided for @changeLogo.
  ///
  /// In zh, this message translates to:
  /// **'更換 logo'**
  String get changeLogo;

  /// No description provided for @logoUploaded.
  ///
  /// In zh, this message translates to:
  /// **'已更新 logo'**
  String get logoUploaded;

  /// No description provided for @logoTooLarge.
  ///
  /// In zh, this message translates to:
  /// **'圖片太大了，請選 1 MB 以下的圖片'**
  String get logoTooLarge;

  /// No description provided for @logoNotImage.
  ///
  /// In zh, this message translates to:
  /// **'請選一張圖片'**
  String get logoNotImage;

  /// No description provided for @memberCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 位同工'**
  String memberCount(int count);

  /// Members page for an admin who is the only member; followed by the inviteMembers button
  ///
  /// In zh, this message translates to:
  /// **'還沒有其他同工'**
  String get membersOnlyYou;

  /// No description provided for @deleteChurch.
  ///
  /// In zh, this message translates to:
  /// **'刪除教會'**
  String get deleteChurch;

  /// No description provided for @deleteChurchTitle.
  ///
  /// In zh, this message translates to:
  /// **'刪除〈{church}〉？'**
  String deleteChurchTitle(String church);

  /// No description provided for @deleteChurchBody.
  ///
  /// In zh, this message translates to:
  /// **'所有同工都看不到這間教會。30 天內可以還原，之後資料會永久刪除。'**
  String get deleteChurchBody;

  /// No description provided for @roleAdmin.
  ///
  /// In zh, this message translates to:
  /// **'管理員'**
  String get roleAdmin;

  /// No description provided for @role.
  ///
  /// In zh, this message translates to:
  /// **'身分'**
  String get role;

  /// 身分 #82: arranges every roster and edits the calendar, manages no one
  ///
  /// In zh, this message translates to:
  /// **'行政'**
  String get identityOffice;

  /// 身分 #82: a pastor
  ///
  /// In zh, this message translates to:
  /// **'牧者'**
  String get identityPastor;

  /// A service's or ministry's lead, e.g. 敬拜團 負責人
  ///
  /// In zh, this message translates to:
  /// **'{group} 負責人'**
  String identityLeadOf(String group);

  /// 身分 #82, in the list to pick from: a service's or a ministry's lead
  ///
  /// In zh, this message translates to:
  /// **'負責人'**
  String get identityLead;

  /// 新功能 #317: the tag of what only a 聚會's 負責人 may use, not a 事工's or a duty's
  ///
  /// In zh, this message translates to:
  /// **'聚會負責人'**
  String get identityServiceLead;

  /// What an admin can do; one sentence
  ///
  /// In zh, this message translates to:
  /// **'什麼都能管'**
  String get canAdmin;

  /// What 行政 can do; one sentence
  ///
  /// In zh, this message translates to:
  /// **'排所有服事表、改所有活動和同工，不能給身分、改設定'**
  String get canOffice;

  /// What a service's lead or pastor can do; one sentence
  ///
  /// In zh, this message translates to:
  /// **'排{service}的服事表、加入和移出它的同工'**
  String canServiceLead(String service);

  /// What a pastor can do (2026-12-22: the lead of the services they look after); one sentence
  ///
  /// In zh, this message translates to:
  /// **'排負責聚會的服事表、加入和移出同工，看這些聚會的人數'**
  String get canPastor;

  /// What a ministry's lead can do; one sentence
  ///
  /// In zh, this message translates to:
  /// **'管{ministry}的活動，排它們的服事'**
  String canMinistryLead(String ministry);

  /// Button under 身分 on a member's page when they hold none
  ///
  /// In zh, this message translates to:
  /// **'新增身分'**
  String get addIdentity;

  /// Toast: an admin took a service off a pastor on its page
  ///
  /// In zh, this message translates to:
  /// **'已把{name}移出{service}的負責人'**
  String pastorRemoved(String name, String service);

  /// Toast: an admin gave a pastor a service back
  ///
  /// In zh, this message translates to:
  /// **'已把{name}加回{service}的負責人'**
  String pastorAddedBack(String name, String service);

  /// Notification switch, for a pastor who is neither admin nor office: changes to the rosters of the services they look after
  ///
  /// In zh, this message translates to:
  /// **'負責聚會的服事表異動'**
  String get notifRosterOversightLed;

  /// Toast after taking a 身分 away, with undo
  ///
  /// In zh, this message translates to:
  /// **'已移除「{identity}」'**
  String identityRemoved(String identity);

  /// Toast after giving a 身分, with undo
  ///
  /// In zh, this message translates to:
  /// **'已加上「{identity}」'**
  String identityAdded(String identity);

  /// Under 牧者 on a member's page: they look after every service
  ///
  /// In zh, this message translates to:
  /// **'全教會'**
  String get wholeChurch;

  /// Page and row in 管理教會: the church's services and ministries
  ///
  /// In zh, this message translates to:
  /// **'聚會與事工'**
  String get groupsTitle;

  /// Under 聚會與事工 in settings: what is set there (#94)
  ///
  /// In zh, this message translates to:
  /// **'服事項目、負責人、同工'**
  String get groupsSub;

  /// Header: the church's ministries (事工)
  ///
  /// In zh, this message translates to:
  /// **'事工'**
  String get ministries;

  /// Button: make a new ministry
  ///
  /// In zh, this message translates to:
  /// **'新增事工'**
  String get addMinistry;

  /// Under the 事工 on 聚會與事工: what goes there (the 事工 of no one service), with examples
  ///
  /// In zh, this message translates to:
  /// **'時間不固定、在行事曆上排活動的，例如多媒體、佈置。'**
  String get ministriesFooter;

  /// ministriesFooter and holdToReorder as two sentences, each with its period (2+ 事工)
  ///
  /// In zh, this message translates to:
  /// **'時間不固定、在行事曆上排活動的，例如多媒體、佈置。按住拖曳排序。'**
  String get ministriesFooterReorder;

  /// Field hint: a ministry's name, e.g. 敬拜團
  ///
  /// In zh, this message translates to:
  /// **'事工名稱'**
  String get ministryName;

  /// On a role's page, the people list: header over those not yet the service's team members (#94)
  ///
  /// In zh, this message translates to:
  /// **'其他人'**
  String get dutyOthers;

  /// No description provided for @dutyTakesMany.
  ///
  /// In zh, this message translates to:
  /// **'多人服事'**
  String get dutyTakesMany;

  /// Destructive row on a ministry's page
  ///
  /// In zh, this message translates to:
  /// **'刪除事工'**
  String get deleteMinistry;

  /// Toast after deleting a ministry, with undo
  ///
  /// In zh, this message translates to:
  /// **'已刪除「{name}」'**
  String ministryDeleted(String name);

  /// Header on a group's page: its leads
  ///
  /// In zh, this message translates to:
  /// **'負責人'**
  String get leads;

  /// When a group has no lead yet
  ///
  /// In zh, this message translates to:
  /// **'還沒有負責人'**
  String get noLeads;

  /// Button for admins on a group's page
  ///
  /// In zh, this message translates to:
  /// **'指派負責人'**
  String get assignLead;

  /// Header on a group's page: its team members (同工)
  ///
  /// In zh, this message translates to:
  /// **'同工'**
  String get groupStaff;

  /// Title of a service's page of its team members
  ///
  /// In zh, this message translates to:
  /// **'{group}的同工'**
  String groupStaffTitle(String group);

  /// How many team members a service has, beside the row opening them
  ///
  /// In zh, this message translates to:
  /// **'{count} 人'**
  String groupStaffCount(int count);

  /// When a group has no team members
  ///
  /// In zh, this message translates to:
  /// **'還沒有同工'**
  String get noGroupStaff;

  /// Row: take someone out of a group (not out of the church)
  ///
  /// In zh, this message translates to:
  /// **'移出{group}'**
  String removeFromGroup(String group);

  /// Toast, with undo
  ///
  /// In zh, this message translates to:
  /// **'已把{name}加為{group}同工'**
  String addedToGroup(String name, String group);

  /// Toast, with undo
  ///
  /// In zh, this message translates to:
  /// **'已把{name}移出{group}'**
  String removedFromGroup(String name, String group);

  /// Header in 設定 for leads: the groups they lead
  ///
  /// In zh, this message translates to:
  /// **'我負責的'**
  String get myGroups;

  /// Row in the event editor: whose the event is (#84), the whole church's or a group's
  ///
  /// In zh, this message translates to:
  /// **'屬於'**
  String get eventGroup;

  /// Under a group's event in its detail; group is the service's or ministry's name
  ///
  /// In zh, this message translates to:
  /// **'{group}的活動'**
  String eventOfGroup(String group);

  /// Tooltip of the calendar's menu: month grid or list only, and which events
  ///
  /// In zh, this message translates to:
  /// **'顯示與篩選'**
  String get calFilter;

  /// Calendar filter: the church's events, my groups' and those I serve at
  ///
  /// In zh, this message translates to:
  /// **'跟我有關的'**
  String get calFilterMine;

  /// Calendar filter: every event
  ///
  /// In zh, this message translates to:
  /// **'全部'**
  String get calFilterAll;

  /// Under the calendar's title when the filter is not the usual one: the first one's name, and with more than one how many in all (count) and how many besides it (others, for 「X + 1 more」)
  ///
  /// In zh, this message translates to:
  /// **'{name} 等 {count} 個{others, plural, other{}}'**
  String calFilterSummary(String name, int count, int others);

  /// Said after the palette on a 顯示與篩選 row changed a color: the 聚會 or 事工 name and the new color's name, with 復原
  ///
  /// In zh, this message translates to:
  /// **'{name}改成{color}'**
  String calFilterColorChanged(String name, String color);

  /// In the calendar menu, under the name of a service that has 小組 under it: how many, and that they open
  ///
  /// In zh, this message translates to:
  /// **'含 {count} 個小組'**
  String calFilterSmallGroups(int count);

  /// Button beside a 身分: take it away (undo follows)
  ///
  /// In zh, this message translates to:
  /// **'移除'**
  String get removeShort;

  /// What a screen reader reads for that button
  ///
  /// In zh, this message translates to:
  /// **'移除「{identity}」'**
  String removeIdentityLabel(String identity);

  /// Button beside a group's team member: take them out of the group (not the church)
  ///
  /// In zh, this message translates to:
  /// **'移出'**
  String get moveOutShort;

  /// What a screen reader reads for that button
  ///
  /// In zh, this message translates to:
  /// **'把{name}移出{group}'**
  String removeFromGroupLabel(String name, String group);

  /// Row on a group's page: add any team member of the church to it
  ///
  /// In zh, this message translates to:
  /// **'加入同工'**
  String get addGroupStaff;

  /// No description provided for @zones.
  ///
  /// In zh, this message translates to:
  /// **'聚會與服事'**
  String get zones;

  /// No description provided for @removeMember.
  ///
  /// In zh, this message translates to:
  /// **'移除同工'**
  String get removeMember;

  /// No description provided for @removeMemberTitle.
  ///
  /// In zh, this message translates to:
  /// **'移除「{name}」？'**
  String removeMemberTitle(String name);

  /// Asked before removing from the church who connected its Google Calendar.
  ///
  /// In zh, this message translates to:
  /// **'Google 日曆是{name}連接的，移除後會中斷連接。要繼續同步，請先改由你連接。'**
  String removeConnectorBody(String name);

  /// Answer to removeConnectorBody.
  ///
  /// In zh, this message translates to:
  /// **'移除並中斷連接'**
  String get removeAndDisconnect;

  /// No description provided for @memberRemoved.
  ///
  /// In zh, this message translates to:
  /// **'已移除「{name}」'**
  String memberRemoved(String name);

  /// No description provided for @memberSaved.
  ///
  /// In zh, this message translates to:
  /// **'已儲存'**
  String get memberSaved;

  /// No description provided for @searchMembers.
  ///
  /// In zh, this message translates to:
  /// **'搜尋同工'**
  String get searchMembers;

  /// No description provided for @noMembersFound.
  ///
  /// In zh, this message translates to:
  /// **'找不到這位同工'**
  String get noMembersFound;

  /// No description provided for @you.
  ///
  /// In zh, this message translates to:
  /// **'你'**
  String get you;

  /// No description provided for @inviteCreate.
  ///
  /// In zh, this message translates to:
  /// **'建立邀請連結'**
  String get inviteCreate;

  /// Header of the list of invite links that still work, on 邀請
  ///
  /// In zh, this message translates to:
  /// **'邀請連結'**
  String get inviteLinks;

  /// An invite link in the list on 邀請 that puts who joins in no 聚會, in place of the 聚會 names
  ///
  /// In zh, this message translates to:
  /// **'只加入教會'**
  String get inviteChurchOnly;

  /// No description provided for @inviteCopy.
  ///
  /// In zh, this message translates to:
  /// **'複製連結'**
  String get inviteCopy;

  /// No description provided for @inviteCopied.
  ///
  /// In zh, this message translates to:
  /// **'已複製邀請連結'**
  String get inviteCopied;

  /// No description provided for @copyByHand.
  ///
  /// In zh, this message translates to:
  /// **'沒辦法自動複製，請選取下面的文字自己複製'**
  String get copyByHand;

  /// No description provided for @inviteShare.
  ///
  /// In zh, this message translates to:
  /// **'分享'**
  String get inviteShare;

  /// No description provided for @inviteRevoke.
  ///
  /// In zh, this message translates to:
  /// **'停用'**
  String get inviteRevoke;

  /// No description provided for @inviteRevoked.
  ///
  /// In zh, this message translates to:
  /// **'已停用，這個連結不能再用來加入'**
  String get inviteRevoked;

  /// No description provided for @inviteExpiresOn.
  ///
  /// In zh, this message translates to:
  /// **'{date} 到期'**
  String inviteExpiresOn(String date);

  /// No description provided for @inviteNone.
  ///
  /// In zh, this message translates to:
  /// **'還沒有邀請連結'**
  String get inviteNone;

  /// No description provided for @inviteMessage.
  ///
  /// In zh, this message translates to:
  /// **'邀請你加入〈{church}〉\n{link}'**
  String inviteMessage(String church, String link);

  /// No description provided for @servicesTitle.
  ///
  /// In zh, this message translates to:
  /// **'聚會'**
  String get servicesTitle;

  /// No description provided for @serviceAdd.
  ///
  /// In zh, this message translates to:
  /// **'新增聚會'**
  String get serviceAdd;

  /// Destructive row at the bottom of a service's page (admins)
  ///
  /// In zh, this message translates to:
  /// **'刪除聚會'**
  String get deleteService;

  /// Dialog title before deleting a service that has days arranged
  ///
  /// In zh, this message translates to:
  /// **'刪除「{name}」？'**
  String deleteServiceTitle(String name);

  /// Dialog body: its saved rosters from today on go with it
  ///
  /// In zh, this message translates to:
  /// **'已經排好的 {count} 天服事表會一起刪除'**
  String deleteServiceArranged(int count);

  /// No description provided for @serviceName.
  ///
  /// In zh, this message translates to:
  /// **'聚會名稱'**
  String get serviceName;

  /// No description provided for @weekday.
  ///
  /// In zh, this message translates to:
  /// **'星期'**
  String get weekday;

  /// Beside a duty: how many are on its list
  ///
  /// In zh, this message translates to:
  /// **'{count} 人'**
  String dutyPeopleCount(int count);

  /// No description provided for @templateDuties.
  ///
  /// In zh, this message translates to:
  /// **'服事項目'**
  String get templateDuties;

  /// No description provided for @commonEvents.
  ///
  /// In zh, this message translates to:
  /// **'常用特別活動'**
  String get commonEvents;

  /// No description provided for @rename.
  ///
  /// In zh, this message translates to:
  /// **'重新命名'**
  String get rename;

  /// No description provided for @remove.
  ///
  /// In zh, this message translates to:
  /// **'移除'**
  String get remove;

  /// No description provided for @saved.
  ///
  /// In zh, this message translates to:
  /// **'已儲存'**
  String get saved;

  /// No description provided for @weekday1.
  ///
  /// In zh, this message translates to:
  /// **'週一'**
  String get weekday1;

  /// No description provided for @weekday2.
  ///
  /// In zh, this message translates to:
  /// **'週二'**
  String get weekday2;

  /// No description provided for @weekday3.
  ///
  /// In zh, this message translates to:
  /// **'週三'**
  String get weekday3;

  /// No description provided for @weekday4.
  ///
  /// In zh, this message translates to:
  /// **'週四'**
  String get weekday4;

  /// No description provided for @weekday5.
  ///
  /// In zh, this message translates to:
  /// **'週五'**
  String get weekday5;

  /// No description provided for @weekday6.
  ///
  /// In zh, this message translates to:
  /// **'週六'**
  String get weekday6;

  /// No description provided for @weekday7.
  ///
  /// In zh, this message translates to:
  /// **'週日'**
  String get weekday7;

  /// Three or more days in a row a service meets on: 週一到週五; from and to are weekday1–7's
  ///
  /// In zh, this message translates to:
  /// **'{from}到{to}'**
  String weekdayRange(String from, String to);

  /// No description provided for @deleteAccountTitle.
  ///
  /// In zh, this message translates to:
  /// **'刪除你的帳號？'**
  String get deleteAccountTitle;

  /// No description provided for @deleteAccountBody.
  ///
  /// In zh, this message translates to:
  /// **'你會退出所有教會，帳號與個人資料會刪除且無法復原。服事表上的名字會保留。'**
  String get deleteAccountBody;

  /// On the delete-account page, one for each church whose Google Calendar the reader connected.
  ///
  /// In zh, this message translates to:
  /// **'〈{church}〉的 Google 日曆是你連接的，刪除帳號後會中斷連接'**
  String deleteAccountCalendar(String church);

  /// No description provided for @deleteAccountLastAdmin.
  ///
  /// In zh, this message translates to:
  /// **'你是〈{churches}〉唯一的管理員，請先把管理員交給別的同工'**
  String deleteAccountLastAdmin(String churches);

  /// On the delete-account page: the churches no one else is in, which are deleted along with the account. count is how many.
  ///
  /// In zh, this message translates to:
  /// **'{count, plural, other{〈{churches}〉只有你一個人，會跟帳號一起刪除。}}'**
  String deleteAccountChurchesToo(String churches, int count);

  /// Button on the delete-account page for the only admin of a church: opens the members page to make someone else an admin
  ///
  /// In zh, this message translates to:
  /// **'前往同工'**
  String get goToMembers;

  /// No description provided for @accountDeleted.
  ///
  /// In zh, this message translates to:
  /// **'帳號已刪除'**
  String get accountDeleted;

  /// No description provided for @adminSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'教會名稱或 ID'**
  String get adminSearchHint;

  /// No description provided for @adminNoChurches.
  ///
  /// In zh, this message translates to:
  /// **'找不到教會'**
  String get adminNoChurches;

  /// Back office: how many churches there are, not deleted, above the list
  ///
  /// In zh, this message translates to:
  /// **'共 {count} 間'**
  String adminChurchCount(int count);

  /// No description provided for @adminShowMore.
  ///
  /// In zh, this message translates to:
  /// **'顯示更多'**
  String get adminShowMore;

  /// No description provided for @adminStats.
  ///
  /// In zh, this message translates to:
  /// **'統計'**
  String get adminStats;

  /// No description provided for @adminChurches.
  ///
  /// In zh, this message translates to:
  /// **'教會'**
  String get adminChurches;

  /// No description provided for @adminRename.
  ///
  /// In zh, this message translates to:
  /// **'重新命名'**
  String get adminRename;

  /// No description provided for @adminMakeAdmin.
  ///
  /// In zh, this message translates to:
  /// **'設為管理員'**
  String get adminMakeAdmin;

  /// No description provided for @adminRevokeAdmin.
  ///
  /// In zh, this message translates to:
  /// **'取消管理員'**
  String get adminRevokeAdmin;

  /// No description provided for @adminRevokedAdmin.
  ///
  /// In zh, this message translates to:
  /// **'已取消「{name}」的管理員'**
  String adminRevokedAdmin(String name);

  /// No description provided for @adminMadeAdmin.
  ///
  /// In zh, this message translates to:
  /// **'已把「{name}」設為管理員'**
  String adminMadeAdmin(String name);

  /// No description provided for @adminSuspend.
  ///
  /// In zh, this message translates to:
  /// **'停用教會'**
  String get adminSuspend;

  /// No description provided for @adminReopen.
  ///
  /// In zh, this message translates to:
  /// **'恢復教會'**
  String get adminReopen;

  /// No description provided for @adminSuspendTitle.
  ///
  /// In zh, this message translates to:
  /// **'停用〈{church}〉？'**
  String adminSuspendTitle(String church);

  /// No description provided for @adminSuspendBody.
  ///
  /// In zh, this message translates to:
  /// **'所有同工會立刻看到停用畫面'**
  String get adminSuspendBody;

  /// No description provided for @statusActive.
  ///
  /// In zh, this message translates to:
  /// **'使用中'**
  String get statusActive;

  /// No description provided for @statusSuspended.
  ///
  /// In zh, this message translates to:
  /// **'已停用'**
  String get statusSuspended;

  /// No description provided for @statusDeleted.
  ///
  /// In zh, this message translates to:
  /// **'已刪除'**
  String get statusDeleted;

  /// No description provided for @statsUsers.
  ///
  /// In zh, this message translates to:
  /// **'帳號'**
  String get statsUsers;

  /// No description provided for @statsChurches.
  ///
  /// In zh, this message translates to:
  /// **'教會'**
  String get statsChurches;

  /// No description provided for @statsMembers.
  ///
  /// In zh, this message translates to:
  /// **'成員'**
  String get statsMembers;

  /// Stats card: accounts that opened the app in the 7 days to the day shown
  ///
  /// In zh, this message translates to:
  /// **'7 天內開啟過的人'**
  String get statsActiveUsers;

  /// Stats card: churches where someone (not the calendar sync) changed a roster in the 7 days to the day shown
  ///
  /// In zh, this message translates to:
  /// **'7 天內改過服事表的教會'**
  String get statsChurchesEditing;

  /// No description provided for @statsNone.
  ///
  /// In zh, this message translates to:
  /// **'還沒有統計資料'**
  String get statsNone;

  /// No description provided for @statsMoreInConsole.
  ///
  /// In zh, this message translates to:
  /// **'行為與錯誤細節在 Firebase console'**
  String get statsMoreInConsole;

  /// No description provided for @notifReminder.
  ///
  /// In zh, this message translates to:
  /// **'服事提醒'**
  String get notifReminder;

  /// No description provided for @notifReminderWeeklySub.
  ///
  /// In zh, this message translates to:
  /// **'每週一，列出這週的服事'**
  String get notifReminderWeeklySub;

  /// Under 服事提醒 while the days choice is hidden: reminded [days] days before each duty
  ///
  /// In zh, this message translates to:
  /// **'{days, plural, =1{服事前一天提醒你} other{服事前 {days} 天提醒你}}'**
  String notifReminderDayBeforeSub(int days);

  /// Under 服事提醒 while the days choice is hidden: Mondays and [days] days before each duty
  ///
  /// In zh, this message translates to:
  /// **'{days, plural, =1{每週一，和服事前一天} other{每週一，和服事前 {days} 天}}'**
  String notifReminderBothSub(int days);

  /// No description provided for @notifReminderWeekly.
  ///
  /// In zh, this message translates to:
  /// **'每週一'**
  String get notifReminderWeekly;

  /// Choice row in the 服事提醒 group: the words before the days field (服事前 [3] 天); may be empty
  ///
  /// In zh, this message translates to:
  /// **'服事前'**
  String get notifReminderDaysLead;

  /// Choice row in the 服事提醒 group: the words after the days field (服事前 [3] 天)
  ///
  /// In zh, this message translates to:
  /// **'{days, plural, other{天}}'**
  String notifReminderDaysTrail(int days);

  /// Footer of the 服事提醒 group: both may be on; the days allowed
  ///
  /// In zh, this message translates to:
  /// **'可以兩個都選。天數 {first} 到 {last}'**
  String notifReminderTimeFooter(int first, int last);

  /// Row in the 服事提醒 group: the hour reminders come at, on the church's clock
  ///
  /// In zh, this message translates to:
  /// **'提醒時間'**
  String get notifReminderHour;

  /// An hour from 6 to 11 in the morning
  ///
  /// In zh, this message translates to:
  /// **'早上 {hour} 點'**
  String hourMorning(int hour);

  /// Midnight, hour 0 (only the 什麼時候送通知 menu goes this early)
  ///
  /// In zh, this message translates to:
  /// **'凌晨 12 點'**
  String get hourMidnight;

  /// An hour from 1 to 5 in the small hours (hour is 1–5)
  ///
  /// In zh, this message translates to:
  /// **'凌晨 {hour} 點'**
  String hourDawn(int hour);

  /// Twelve noon
  ///
  /// In zh, this message translates to:
  /// **'中午 12 點'**
  String get hourNoon;

  /// An hour from 1 to 5 in the afternoon (hour is 1–5)
  ///
  /// In zh, this message translates to:
  /// **'下午 {hour} 點'**
  String hourAfternoon(int hour);

  /// An hour from 6 to 10 in the evening (hour is 6–10)
  ///
  /// In zh, this message translates to:
  /// **'晚上 {hour} 點'**
  String hourEvening(int hour);

  /// No description provided for @notifRosterChange.
  ///
  /// In zh, this message translates to:
  /// **'服事表異動'**
  String get notifRosterChange;

  /// Notification switch, for admins and 行政: any change to any service's roster, by anyone
  ///
  /// In zh, this message translates to:
  /// **'每個聚會的服事表異動'**
  String get notifRosterOversight;

  /// No description provided for @notifRosterChangeSub.
  ///
  /// In zh, this message translates to:
  /// **'你被排進或移出服事時'**
  String get notifRosterChangeSub;

  /// Notification switch: someone joined by invite
  ///
  /// In zh, this message translates to:
  /// **'同工加入'**
  String get notifMemberJoined;

  /// No description provided for @notifMemberJoinedSub.
  ///
  /// In zh, this message translates to:
  /// **'有人用邀請加入教會時'**
  String get notifMemberJoinedSub;

  /// No description provided for @notifMemberLeft.
  ///
  /// In zh, this message translates to:
  /// **'同工退出'**
  String get notifMemberLeft;

  /// No description provided for @notifMemberLeftSub.
  ///
  /// In zh, this message translates to:
  /// **'有人退出教會時'**
  String get notifMemberLeftSub;

  /// No description provided for @notifThisChurch.
  ///
  /// In zh, this message translates to:
  /// **'這間教會的通知'**
  String get notifThisChurch;

  /// No description provided for @notifPermissionOff.
  ///
  /// In zh, this message translates to:
  /// **'通知被關掉了，請到系統設定開啟'**
  String get notifPermissionOff;

  /// No description provided for @notifEnable.
  ///
  /// In zh, this message translates to:
  /// **'開啟通知'**
  String get notifEnable;

  /// No description provided for @notifAskTitle.
  ///
  /// In zh, this message translates to:
  /// **'被排到服事時通知你'**
  String get notifAskTitle;

  /// No description provided for @notifAskBody.
  ///
  /// In zh, this message translates to:
  /// **'服事表有變動時也會通知，每週一晚上提醒這週的服事'**
  String get notifAskBody;

  /// Home page card, notification list and first ask to turn notifications on, in place of notifAskTitle when the reader serves on a day ahead
  ///
  /// In zh, this message translates to:
  /// **'每次服事前提醒你'**
  String get notifNextTitle;

  /// Under notifNextTitle: when the reader serves next
  ///
  /// In zh, this message translates to:
  /// **'服事表有變動也會通知。你下次服事是{date}'**
  String notifNextBody(String date);

  /// notifNextBody when that is today
  ///
  /// In zh, this message translates to:
  /// **'服事表有變動也會通知。你下次服事是今天'**
  String get notifNextBodyToday;

  /// On the page after joining a church that asks to turn notifications on: a 負責人 sees who has them off before 通知同工
  ///
  /// In zh, this message translates to:
  /// **'排服事的人看得到你有沒有開啟通知'**
  String get notifSeenByArrangers;

  /// 設定 → 通知, a line of its own under the switches: a 負責人 sees who has 服事表異動 off; [kind] is notifRosterChange
  ///
  /// In zh, this message translates to:
  /// **'排服事的人看得到你有沒有開啟「{kind}」通知'**
  String notifRosterSeenByArrangers(String kind);

  /// No description provided for @notifAskLater.
  ///
  /// In zh, this message translates to:
  /// **'稍後再說'**
  String get notifAskLater;

  /// No description provided for @notifCardHide.
  ///
  /// In zh, this message translates to:
  /// **'不再顯示'**
  String get notifCardHide;

  /// No description provided for @notifOpenSettings.
  ///
  /// In zh, this message translates to:
  /// **'到系統設定開啟通知'**
  String get notifOpenSettings;

  /// No description provided for @notifNotAllowed.
  ///
  /// In zh, this message translates to:
  /// **'通知還沒開。跳出詢問時，請點「允許」。'**
  String get notifNotAllowed;

  /// No description provided for @notifRegisterFailed.
  ///
  /// In zh, this message translates to:
  /// **'通知還沒設定好，下次開啟 App 會再試'**
  String get notifRegisterFailed;

  /// No description provided for @notifTroubleTitle.
  ///
  /// In zh, this message translates to:
  /// **'通知還沒開好'**
  String get notifTroubleTitle;

  /// No description provided for @notifTroubleRetry.
  ///
  /// In zh, this message translates to:
  /// **'再試一次'**
  String get notifTroubleRetry;

  /// No description provided for @notifTroubleOther.
  ///
  /// In zh, this message translates to:
  /// **'這支手機目前沒辦法開啟通知，更新 App 後再試看看'**
  String get notifTroubleOther;

  /// No description provided for @pushView.
  ///
  /// In zh, this message translates to:
  /// **'查看'**
  String get pushView;

  /// 加入同工 by a name someone in the church already has
  ///
  /// In zh, this message translates to:
  /// **'教會裡已經有人叫「{name}」'**
  String nameTaken(String name);

  /// Row on a member's page, under a service: the duties they serve there, ticked in a menu
  ///
  /// In zh, this message translates to:
  /// **'服事項目'**
  String get staffDuties;

  /// Row at the end of a member's services: makes them one of another service's 同工, picked from a menu
  ///
  /// In zh, this message translates to:
  /// **'加入聚會'**
  String get joinService;

  /// Last row of a service on a member's page: no longer one of its 同工
  ///
  /// In zh, this message translates to:
  /// **'移出{service}'**
  String leaveService(String service);

  /// A menu row's value with nothing ticked
  ///
  /// In zh, this message translates to:
  /// **'無'**
  String get noneChosen;

  /// On a member's page, per service: whether they are one of its team members (#94)
  ///
  /// In zh, this message translates to:
  /// **'{service}的同工'**
  String zoneSwitch(String service);

  /// No description provided for @zoneLeft.
  ///
  /// In zh, this message translates to:
  /// **'不再是{service}的同工'**
  String zoneLeft(String service);

  /// Under the name typed in 改名: it is the name of one of the 同工 without an account, whom 儲存 offers to merge with them.
  ///
  /// In zh, this message translates to:
  /// **'{name}是沒有帳號的同工'**
  String renameNoAccount(String name);

  /// No description provided for @eventRosterGone.
  ///
  /// In zh, this message translates to:
  /// **'找不到這個活動的服事表'**
  String get eventRosterGone;

  /// No description provided for @eventRoster.
  ///
  /// In zh, this message translates to:
  /// **'服事表'**
  String get eventRoster;

  /// No description provided for @eventRosterPeople.
  ///
  /// In zh, this message translates to:
  /// **'{count} 人'**
  String eventRosterPeople(int count);

  /// No description provided for @arrangeEventRoster.
  ///
  /// In zh, this message translates to:
  /// **'安排服事'**
  String get arrangeEventRoster;

  /// Read out by the screen reader when 安排服事 is pressed on a new event with no name yet; the cursor goes back to the name. Not shown on screen.
  ///
  /// In zh, this message translates to:
  /// **'請先輸入名稱'**
  String get eventNameFirst;

  /// No description provided for @eventRosterEmpty.
  ///
  /// In zh, this message translates to:
  /// **'還沒有服事項目'**
  String get eventRosterEmpty;

  /// No description provided for @addEventStaff.
  ///
  /// In zh, this message translates to:
  /// **'加入同工'**
  String get addEventStaff;

  /// No description provided for @copyDuties.
  ///
  /// In zh, this message translates to:
  /// **'沿用其他活動'**
  String get copyDuties;

  /// No description provided for @copyDutiesHeader.
  ///
  /// In zh, this message translates to:
  /// **'沿用哪一場的服事項目'**
  String get copyDutiesHeader;

  /// No description provided for @copyDutiesNone.
  ///
  /// In zh, this message translates to:
  /// **'還沒有其他活動的服事表'**
  String get copyDutiesNone;

  /// No description provided for @dutiesCopied.
  ///
  /// In zh, this message translates to:
  /// **'已加入 {count} 個服事項目'**
  String dutiesCopied(int count);

  /// No description provided for @noZoneYet.
  ///
  /// In zh, this message translates to:
  /// **'你還沒加入任何聚會，請找管理員設定'**
  String get noZoneYet;

  /// Home, for someone who joined and is in no service yet
  ///
  /// In zh, this message translates to:
  /// **'歡迎加入〈{church}〉'**
  String welcomeWaitTitle(String church);

  /// No description provided for @welcomeWaitBody.
  ///
  /// In zh, this message translates to:
  /// **'管理員把你加進聚會後，就看得到服事表了。'**
  String get welcomeWaitBody;

  /// No description provided for @waitsForZone.
  ///
  /// In zh, this message translates to:
  /// **'還沒加入任何聚會'**
  String get waitsForZone;

  /// No description provided for @waitingForZone.
  ///
  /// In zh, this message translates to:
  /// **'{count} 位同工還沒加入任何聚會'**
  String waitingForZone(int count);

  /// No description provided for @inviteZones.
  ///
  /// In zh, this message translates to:
  /// **'加入後成為這些聚會的同工'**
  String get inviteZones;

  /// No description provided for @inviteZonesFooter.
  ///
  /// In zh, this message translates to:
  /// **'沒選的話，對方加入後看不到服事表，要等你把他加進聚會。'**
  String get inviteZonesFooter;

  /// No description provided for @photoImport.
  ///
  /// In zh, this message translates to:
  /// **'匯入服事表'**
  String get photoImport;

  /// Item in 安排服事's menu (⋯) that opens 匯入服事表
  ///
  /// In zh, this message translates to:
  /// **'匯入服事表'**
  String get photoImportAction;

  /// Top of 匯入服事表: what it reads
  ///
  /// In zh, this message translates to:
  /// **'AI 自動辨識照片、PDF、Word、Excel'**
  String get photoIntro;

  /// No description provided for @photoRemaining.
  ///
  /// In zh, this message translates to:
  /// **'這個月還剩 {count} 次・每月 1 日重算'**
  String photoRemaining(int count);

  /// No description provided for @photoTake.
  ///
  /// In zh, this message translates to:
  /// **'拍照'**
  String get photoTake;

  /// No description provided for @photoPick.
  ///
  /// In zh, this message translates to:
  /// **'選擇照片'**
  String get photoPick;

  /// 匯入服事表: pick a PDF, Word or Excel file
  ///
  /// In zh, this message translates to:
  /// **'選擇檔案'**
  String get photoPickFile;

  /// No description provided for @filePdfTooLarge.
  ///
  /// In zh, this message translates to:
  /// **'PDF 超過 20 MB，請改用截圖'**
  String get filePdfTooLarge;

  /// No description provided for @fileOfficeTooLarge.
  ///
  /// In zh, this message translates to:
  /// **'Word、Excel 超過 10 MB，請另存成 PDF'**
  String get fileOfficeTooLarge;

  /// No description provided for @fileTooMuch.
  ///
  /// In zh, this message translates to:
  /// **'檔案內容太多，請只留服事表再試'**
  String get fileTooMuch;

  /// No description provided for @fileTooManyPages.
  ///
  /// In zh, this message translates to:
  /// **'檔案超過 10 頁，請只留服事表那幾頁'**
  String get fileTooManyPages;

  /// No description provided for @fileLocked.
  ///
  /// In zh, this message translates to:
  /// **'檔案有密碼，請移除密碼或改用截圖'**
  String get fileLocked;

  /// No description provided for @fileUnreadable.
  ///
  /// In zh, this message translates to:
  /// **'檔案打不開，請換一個或改用截圖'**
  String get fileUnreadable;

  /// No description provided for @fileFailed.
  ///
  /// In zh, this message translates to:
  /// **'辨識失敗，請改用清楚的截圖再試'**
  String get fileFailed;

  /// No description provided for @fileOfficeUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'現在讀不了 Word、Excel，請另存成 PDF 再試'**
  String get fileOfficeUnavailable;

  /// Under the photo while it is read: the time gone, m:ss
  ///
  /// In zh, this message translates to:
  /// **'辨識中・已過 {elapsed}'**
  String photoRecognizing(String elapsed);

  /// No description provided for @photoRecognizingHint.
  ///
  /// In zh, this message translates to:
  /// **'通常要 1 分鐘左右'**
  String get photoRecognizingHint;

  /// Replaces photoRecognizing once reading has taken over a minute
  ///
  /// In zh, this message translates to:
  /// **'還在辨識・已過 {elapsed}'**
  String photoStillRecognizing(String elapsed);

  /// No description provided for @photoStillRecognizingHint.
  ///
  /// In zh, this message translates to:
  /// **'比平常久一點，再等一下'**
  String get photoStillRecognizingHint;

  /// No description provided for @photoChurchLimit.
  ///
  /// In zh, this message translates to:
  /// **'這個月的 {limit} 次用完了，下個月 1 日恢復'**
  String photoChurchLimit(int limit);

  /// No description provided for @photoPlatformOff.
  ///
  /// In zh, this message translates to:
  /// **'AI 辨識這個月暫停，下個月恢復'**
  String get photoPlatformOff;

  /// No description provided for @photoTooLarge.
  ///
  /// In zh, this message translates to:
  /// **'照片太大，請裁到只剩表格再試'**
  String get photoTooLarge;

  /// No description provided for @photoFailed.
  ///
  /// In zh, this message translates to:
  /// **'辨識失敗，請換一張清楚一點的照片再試'**
  String get photoFailed;

  /// No description provided for @photoUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'AI 辨識暫時不能用，請稍後再試'**
  String get photoUnavailable;

  /// No description provided for @importPreview.
  ///
  /// In zh, this message translates to:
  /// **'預覽'**
  String get importPreview;

  /// The import button while something on the days is still to fix
  ///
  /// In zh, this message translates to:
  /// **'還有 {count} 處要修'**
  String importFixFirst(int count);

  /// Heads an imported day whose date could not be read
  ///
  /// In zh, this message translates to:
  /// **'看不出是哪一天'**
  String get importNoDay;

  /// Heads the sheet that says who an imported name is
  ///
  /// In zh, this message translates to:
  /// **'「{name}」是誰'**
  String importWhoIs(String name);

  /// Adds every imported name nobody in the church has as a team member without an account
  ///
  /// In zh, this message translates to:
  /// **'找不到的都新增成同工'**
  String get importAddAllStaff;

  /// No description provided for @importApplied.
  ///
  /// In zh, this message translates to:
  /// **'已匯入 {count} 天'**
  String importApplied(int count);

  /// No description provided for @importEventsHeader.
  ///
  /// In zh, this message translates to:
  /// **'活動　已選 {count} 個'**
  String importEventsHeader(int count);

  /// No description provided for @importEventOnCalendar.
  ///
  /// In zh, this message translates to:
  /// **'行事曆已有'**
  String get importEventOnCalendar;

  /// No description provided for @importEventNoDate.
  ///
  /// In zh, this message translates to:
  /// **'沒有讀到日期'**
  String get importEventNoDate;

  /// No description provided for @importSkipEvent.
  ///
  /// In zh, this message translates to:
  /// **'不匯入這個活動'**
  String get importSkipEvent;

  /// No description provided for @importApplyBoth.
  ///
  /// In zh, this message translates to:
  /// **'匯入 {days} 天、{events} 個活動'**
  String importApplyBoth(int days, int events);

  /// No description provided for @importApplyEvents.
  ///
  /// In zh, this message translates to:
  /// **'匯入 {events} 個活動'**
  String importApplyEvents(int events);

  /// No description provided for @importAppliedBoth.
  ///
  /// In zh, this message translates to:
  /// **'已匯入 {days} 天、{events} 個活動'**
  String importAppliedBoth(int days, int events);

  /// No description provided for @importAppliedEvents.
  ///
  /// In zh, this message translates to:
  /// **'已匯入 {events} 個活動'**
  String importAppliedEvents(int events);

  /// No description provided for @importEventsFailed.
  ///
  /// In zh, this message translates to:
  /// **'沒有匯入：{names}'**
  String importEventsFailed(String names);

  /// No description provided for @importNothing.
  ///
  /// In zh, this message translates to:
  /// **'服事表裡沒有讀到之後的日期'**
  String get importNothing;

  /// No description provided for @importNotInList.
  ///
  /// In zh, this message translates to:
  /// **'名單裡沒有這些人（照原文寫入，沒有連到帳號）'**
  String get importNotInList;

  /// No description provided for @importNear.
  ///
  /// In zh, this message translates to:
  /// **'名單裡有很像的：{names}'**
  String importNear(String names);

  /// No description provided for @importAmbiguous.
  ///
  /// In zh, this message translates to:
  /// **'不確定是哪一位（沒有連到帳號）'**
  String get importAmbiguous;

  /// No description provided for @importUnknownDuties.
  ///
  /// In zh, this message translates to:
  /// **'這個聚會沒有這些服事項目'**
  String get importUnknownDuties;

  /// No description provided for @importPastDays.
  ///
  /// In zh, this message translates to:
  /// **'已經過去的日期，沒有匯入'**
  String get importPastDays;

  /// No description provided for @importBadRows.
  ///
  /// In zh, this message translates to:
  /// **'讀不懂的資料'**
  String get importBadRows;

  /// No description provided for @jsonHint.
  ///
  /// In zh, this message translates to:
  /// **'把 AI 的回覆整段貼在這裡'**
  String get jsonHint;

  /// No description provided for @next2.
  ///
  /// In zh, this message translates to:
  /// **'預覽'**
  String get next2;

  /// No description provided for @calConnect.
  ///
  /// In zh, this message translates to:
  /// **'連接 Google 日曆'**
  String get calConnect;

  /// No description provided for @calReconnect.
  ///
  /// In zh, this message translates to:
  /// **'重新連接'**
  String get calReconnect;

  /// No description provided for @calNeedsReconnectStaff.
  ///
  /// In zh, this message translates to:
  /// **'行事曆暫時讀不到，請管理員重新連接'**
  String get calNeedsReconnectStaff;

  /// No description provided for @calPickCalendar.
  ///
  /// In zh, this message translates to:
  /// **'選擇要用的日曆'**
  String get calPickCalendar;

  /// No description provided for @calDisconnect.
  ///
  /// In zh, this message translates to:
  /// **'中斷連接'**
  String get calDisconnect;

  /// No description provided for @calDisconnectTitle.
  ///
  /// In zh, this message translates to:
  /// **'中斷 Google 日曆連接？'**
  String get calDisconnectTitle;

  /// No description provided for @calDisconnectBody.
  ///
  /// In zh, this message translates to:
  /// **'在 App 新增的和排了服事的活動會留著，其他 Google 日曆的活動不再顯示'**
  String get calDisconnectBody;

  /// No description provided for @calConnectNote.
  ///
  /// In zh, this message translates to:
  /// **'只會讀寫你選的那個日曆'**
  String get calConnectNote;

  /// Back from connecting Google Calendar with one of its permissions ticked off on Google's consent screen
  ///
  /// In zh, this message translates to:
  /// **'Google 授權畫面的每一項都要勾選'**
  String get calConnectScopes;

  /// No description provided for @calConnectNoteCard.
  ///
  /// In zh, this message translates to:
  /// **'教會已經在用的話，可以接過來'**
  String get calConnectNoteCard;

  /// No description provided for @calReconnectGoogle.
  ///
  /// In zh, this message translates to:
  /// **'重新連接 Google 日曆'**
  String get calReconnectGoogle;

  /// No description provided for @calReconnectNote.
  ///
  /// In zh, this message translates to:
  /// **'授權失效了，連接後會自動同步'**
  String get calReconnectNote;

  /// No description provided for @calConnectorLeft.
  ///
  /// In zh, this message translates to:
  /// **'原本連接的人已經不是管理員'**
  String get calConnectorLeft;

  /// Under the row to connect Google Calendar again: it was disconnected as whoever connected it is no longer in the church.
  ///
  /// In zh, this message translates to:
  /// **'原本連接的人已離開教會'**
  String get calConnectorOut;

  /// As calConnectorOut: whoever connected it, no longer an admin, disconnected it themselves.
  ///
  /// In zh, this message translates to:
  /// **'原本連接的人自己中斷了'**
  String get calConnectorWithdrew;

  /// Row and button: the calendar is to be connected with the reader’s Google account from now on, not a colleague’s.
  ///
  /// In zh, this message translates to:
  /// **'改由我連接'**
  String get calTakeOver;

  /// Over the steps to calTakeOver.
  ///
  /// In zh, this message translates to:
  /// **'改由你連接 Google 日曆'**
  String get calTakeOverTitle;

  /// Under the step to sign in with the church’s Google account. The permission is called what Google Calendar calls it in this language: https://support.google.com/calendar/answer/37082
  ///
  /// In zh, this message translates to:
  /// **'用其他帳號的話，先在 Google 日曆把「{calendar}」共用給那個帳號，權限選「變更活動及查看活動詳細資料」'**
  String calTakeOverAccountNote(String calendar);

  /// No description provided for @calTakeOverNote.
  ///
  /// In zh, this message translates to:
  /// **'只會讀寫「{calendar}」'**
  String calTakeOverNote(String calendar);

  /// The account signed in to cannot edit the church’s calendar.
  ///
  /// In zh, this message translates to:
  /// **'這個帳號不能編輯「{calendar}」'**
  String calTakeOverReadonly(String calendar);

  /// Under calTakeOverReadonly: nothing changed, it syncs as before.
  ///
  /// In zh, this message translates to:
  /// **'日曆仍照常同步'**
  String get calStillSyncing;

  /// Button: to Google again, to sign in with another account.
  ///
  /// In zh, this message translates to:
  /// **'使用其他帳號'**
  String get calOtherAccount;

  /// No description provided for @calTakenOver.
  ///
  /// In zh, this message translates to:
  /// **'Google 日曆已改由你連接'**
  String get calTakenOver;

  /// No description provided for @calConnectedBy.
  ///
  /// In zh, this message translates to:
  /// **'由「{name}」連接'**
  String calConnectedBy(String name);

  /// No description provided for @calConnectedByYou.
  ///
  /// In zh, this message translates to:
  /// **'由你連接'**
  String get calConnectedByYou;

  /// On the page of who connected the church’s Google Calendar and is no longer an admin.
  ///
  /// In zh, this message translates to:
  /// **'你已經不是管理員，教會的日曆仍用這個帳號同步'**
  String get calNotAdminNote;

  /// No description provided for @calPickNote.
  ///
  /// In zh, this message translates to:
  /// **'選好後，活動會和 Google 日曆同步'**
  String get calPickNote;

  /// No description provided for @calStepAccount.
  ///
  /// In zh, this message translates to:
  /// **'用教會的 Google 帳號登入'**
  String get calStepAccount;

  /// No description provided for @calStepPermissions.
  ///
  /// In zh, this message translates to:
  /// **'權限每一項都勾選'**
  String get calStepPermissions;

  /// No description provided for @calStepCalendar.
  ///
  /// In zh, this message translates to:
  /// **'選教會用的日曆'**
  String get calStepCalendar;

  /// No description provided for @calStepCalendarNote.
  ///
  /// In zh, this message translates to:
  /// **'不要選個人的日曆，活動同工都看得到'**
  String get calStepCalendarNote;

  /// No description provided for @calGoToGoogle.
  ///
  /// In zh, this message translates to:
  /// **'前往 Google 登入'**
  String get calGoToGoogle;

  /// No description provided for @calNotConnectedYet.
  ///
  /// In zh, this message translates to:
  /// **'Google 日曆還沒連接好'**
  String get calNotConnectedYet;

  /// No description provided for @calTryAgain.
  ///
  /// In zh, this message translates to:
  /// **'再試一次'**
  String get calTryAgain;

  /// No description provided for @calConnectLater.
  ///
  /// In zh, this message translates to:
  /// **'稍後再說'**
  String get calConnectLater;

  /// No description provided for @googleCalendar.
  ///
  /// In zh, this message translates to:
  /// **'Google 日曆'**
  String get googleCalendar;

  /// No description provided for @calPrimary.
  ///
  /// In zh, this message translates to:
  /// **'帳號的主要日曆'**
  String get calPrimary;

  /// No description provided for @calPickFooter.
  ///
  /// In zh, this message translates to:
  /// **'同工看得到這個日曆的所有活動'**
  String get calPickFooter;

  /// No description provided for @calPrimaryTitle.
  ///
  /// In zh, this message translates to:
  /// **'要用帳號的主要日曆嗎？'**
  String get calPrimaryTitle;

  /// No description provided for @calPrimaryBody.
  ///
  /// In zh, this message translates to:
  /// **'同工看得到裡面的所有活動，包括私人行程'**
  String get calPrimaryBody;

  /// No description provided for @calPrimaryUse.
  ///
  /// In zh, this message translates to:
  /// **'使用'**
  String get calPrimaryUse;

  /// No description provided for @calNoEvents.
  ///
  /// In zh, this message translates to:
  /// **'這個月沒有活動'**
  String get calNoEvents;

  /// Month with nothing under the filter picked (the month has events under 全部)
  ///
  /// In zh, this message translates to:
  /// **'這個月沒有「{filter}」的活動'**
  String calNoEventsFiltered(String filter);

  /// Button under calNoEventsFiltered: picks the 全部 filter
  ///
  /// In zh, this message translates to:
  /// **'顯示全部活動'**
  String get calShowAllEvents;

  /// calNoEventsFiltered for the 跟我有關的 filter, without the doubled 的
  ///
  /// In zh, this message translates to:
  /// **'這個月沒有跟我有關的活動'**
  String get calNoEventsMine;

  /// Under a day picked on the month grid, when no event covers it
  ///
  /// In zh, this message translates to:
  /// **'這天沒有活動'**
  String get calNoEventsThatDay;

  /// No description provided for @calAllDay.
  ///
  /// In zh, this message translates to:
  /// **'全天'**
  String get calAllDay;

  /// A birthday or other event Google keeps its own rules for: the app cannot change it
  ///
  /// In zh, this message translates to:
  /// **'這個活動要到 Google 日曆修改'**
  String get calGoogleOnly;

  /// No description provided for @calNewEvent.
  ///
  /// In zh, this message translates to:
  /// **'新增活動'**
  String get calNewEvent;

  /// Sheet title before a new event's form, for someone who may give it to more than one group (#84): whose it is
  ///
  /// In zh, this message translates to:
  /// **'新增到哪個群組？'**
  String get calNewEventGroup;

  /// No description provided for @calEditEvent.
  ///
  /// In zh, this message translates to:
  /// **'編輯活動'**
  String get calEditEvent;

  /// No description provided for @calTitle.
  ///
  /// In zh, this message translates to:
  /// **'活動名稱'**
  String get calTitle;

  /// No description provided for @calLocation.
  ///
  /// In zh, this message translates to:
  /// **'地點'**
  String get calLocation;

  /// No description provided for @calStart.
  ///
  /// In zh, this message translates to:
  /// **'開始'**
  String get calStart;

  /// No description provided for @calEnd.
  ///
  /// In zh, this message translates to:
  /// **'結束'**
  String get calEnd;

  /// No description provided for @calDelete.
  ///
  /// In zh, this message translates to:
  /// **'刪除活動'**
  String get calDelete;

  /// No description provided for @calDeleted.
  ///
  /// In zh, this message translates to:
  /// **'已刪除「{title}」'**
  String calDeleted(String title);

  /// Saving or deleting an event failed as the calendar is no longer as shown (deleted by someone, or a series that cannot be reached): sending the same again would fail too. The calendar has been read again
  ///
  /// In zh, this message translates to:
  /// **'沒有成功，行事曆剛有變動，請確認後再試一次'**
  String get calOutOfDate;

  /// No description provided for @calSaved.
  ///
  /// In zh, this message translates to:
  /// **'已儲存活動'**
  String get calSaved;

  /// No description provided for @calRecurThis.
  ///
  /// In zh, this message translates to:
  /// **'這項活動'**
  String get calRecurThis;

  /// No description provided for @calRecurFollowing.
  ///
  /// In zh, this message translates to:
  /// **'這項活動和後續活動'**
  String get calRecurFollowing;

  /// No description provided for @calRecurAll.
  ///
  /// In zh, this message translates to:
  /// **'所有活動'**
  String get calRecurAll;

  /// No description provided for @calRecurDeleteThis.
  ///
  /// In zh, this message translates to:
  /// **'刪除這項活動'**
  String get calRecurDeleteThis;

  /// No description provided for @calRecurDeleteFollowing.
  ///
  /// In zh, this message translates to:
  /// **'刪除這項活動和後續活動'**
  String get calRecurDeleteFollowing;

  /// No description provided for @calRecurDeleteAll.
  ///
  /// In zh, this message translates to:
  /// **'刪除所有活動'**
  String get calRecurDeleteAll;

  /// No description provided for @calRecurSaveTitle.
  ///
  /// In zh, this message translates to:
  /// **'儲存重複活動'**
  String get calRecurSaveTitle;

  /// No description provided for @calRecurDeleteTitle.
  ///
  /// In zh, this message translates to:
  /// **'刪除重複活動'**
  String get calRecurDeleteTitle;

  /// No description provided for @calPrevMonth.
  ///
  /// In zh, this message translates to:
  /// **'上個月'**
  String get calPrevMonth;

  /// No description provided for @calNextMonth.
  ///
  /// In zh, this message translates to:
  /// **'下個月'**
  String get calNextMonth;

  /// ‹ on a day's page (服事表): the service's meeting before this one
  ///
  /// In zh, this message translates to:
  /// **'上一次聚會'**
  String get prevMeetingDay;

  /// › on a day's page (服事表): the service's next meeting
  ///
  /// In zh, this message translates to:
  /// **'下一次聚會'**
  String get nextMeetingDay;

  /// Calendar menu choice: the month grid above the list of events (the other is calHideMonth, the list only)
  ///
  /// In zh, this message translates to:
  /// **'月曆和列表'**
  String get calMonthAndList;

  /// No description provided for @calHideMonth.
  ///
  /// In zh, this message translates to:
  /// **'只看列表'**
  String get calHideMonth;

  /// Title of the sheet the calendar's month name opens: wheels for the year and month
  ///
  /// In zh, this message translates to:
  /// **'選月份'**
  String get calPickMonth;

  /// Button at the leading edge of the month sheet: back to the current month at once
  ///
  /// In zh, this message translates to:
  /// **'這個月'**
  String get calThisMonth;

  /// No description provided for @calendarSetting.
  ///
  /// In zh, this message translates to:
  /// **'行事曆'**
  String get calendarSetting;

  /// No description provided for @support.
  ///
  /// In zh, this message translates to:
  /// **'支持馬大別忙'**
  String get support;

  /// No description provided for @supportVerse.
  ///
  /// In zh, this message translates to:
  /// **'乃要均平，就是要你們的富餘，現在可以補他們的不足，使他們的富餘，將來也可以補你們的不足，這就均平了。如經上所記：多收的也沒有餘；少收的也沒有缺。'**
  String get supportVerse;

  /// No description provided for @supportVerseSource.
  ///
  /// In zh, this message translates to:
  /// **'哥林多後書 8:14–15（和合本）'**
  String get supportVerseSource;

  /// On the support page under the verse, above this month's support: every church uses it free, and who has some to spare is welcome to share the server costs. Spare echoes the verse's plenty; not about a church's size
  ///
  /// In zh, this message translates to:
  /// **'讓每間教會都能免費使用，有餘力的話，歡迎一起分擔雲端費用。'**
  String get supportInvite;

  /// No description provided for @supportTips.
  ///
  /// In zh, this message translates to:
  /// **'一次性支持'**
  String get supportTips;

  /// No description provided for @supportMonthly.
  ///
  /// In zh, this message translates to:
  /// **'每月支持'**
  String get supportMonthly;

  /// A monthly plan's button on the support page: its price a month
  ///
  /// In zh, this message translates to:
  /// **'{price}／月'**
  String supportPerMonth(String price);

  /// No description provided for @supportRestore.
  ///
  /// In zh, this message translates to:
  /// **'回復購買項目'**
  String get supportRestore;

  /// A row on the support page that opens the app's page in the App Store or Google Play to rate it, a way to support without paying
  ///
  /// In zh, this message translates to:
  /// **'評分支持我們'**
  String get supportRate;

  /// Under the monthly subscription, as App Store 3.1.2 asks: it renews itself and how to cancel. store is App Store or Google Play
  ///
  /// In zh, this message translates to:
  /// **'每月自動續訂，可以隨時到 {store} 的訂閱設定取消'**
  String supportMonthlyTerms(String store);

  /// No description provided for @manageSubscription.
  ///
  /// In zh, this message translates to:
  /// **'管理訂閱'**
  String get manageSubscription;

  /// No description provided for @supportThanks.
  ///
  /// In zh, this message translates to:
  /// **'謝謝你的支持'**
  String get supportThanks;

  /// On the sheet that thanks someone for support just paid, one-time or monthly, under supportThanks: what the money is for
  ///
  /// In zh, this message translates to:
  /// **'你的支持會用來分擔馬大別忙的雲端費用'**
  String get supportThanksBody;

  /// No description provided for @supportPending.
  ///
  /// In zh, this message translates to:
  /// **'付款處理中'**
  String get supportPending;

  /// No description provided for @supportFailed.
  ///
  /// In zh, this message translates to:
  /// **'沒有完成付款，沒有扣款'**
  String get supportFailed;

  /// No description provided for @supportUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'現在無法連上商店，請稍後再試'**
  String get supportUnavailable;

  /// No description provided for @supportComingSoon.
  ///
  /// In zh, this message translates to:
  /// **'App 內支持即將開放'**
  String get supportComingSoon;

  /// No description provided for @supporterBadge.
  ///
  /// In zh, this message translates to:
  /// **'支持者'**
  String get supporterBadge;

  /// No description provided for @appIcon.
  ///
  /// In zh, this message translates to:
  /// **'App 圖示'**
  String get appIcon;

  /// No description provided for @appIconSupporterOnly.
  ///
  /// In zh, this message translates to:
  /// **'每月支持者可以換 App 圖示'**
  String get appIconSupporterOnly;

  /// Under 每月支持 for someone not subscribed: the app icon perk, then supportMonthlyTerms; two sentences, so each ends in a period
  ///
  /// In zh, this message translates to:
  /// **'每月支持者可以換 App 圖示。每月自動續訂，可以隨時到 {store} 的訂閱設定取消。'**
  String supportMonthlyTermsAndIcons(String store);

  /// No description provided for @appIconDefault.
  ///
  /// In zh, this message translates to:
  /// **'預設'**
  String get appIconDefault;

  /// No description provided for @appIconGreen.
  ///
  /// In zh, this message translates to:
  /// **'綠'**
  String get appIconGreen;

  /// No description provided for @appIconPurple.
  ///
  /// In zh, this message translates to:
  /// **'紫'**
  String get appIconPurple;

  /// No description provided for @appIconNight.
  ///
  /// In zh, this message translates to:
  /// **'夜'**
  String get appIconNight;

  /// No description provided for @goHome.
  ///
  /// In zh, this message translates to:
  /// **'回首頁'**
  String get goHome;

  /// No description provided for @churchNotFound.
  ///
  /// In zh, this message translates to:
  /// **'找不到這間教會'**
  String get churchNotFound;

  /// No description provided for @churchEntryNotMember.
  ///
  /// In zh, this message translates to:
  /// **'請向管理員要邀請連結'**
  String get churchEntryNotMember;

  /// No description provided for @churchUrlCopy.
  ///
  /// In zh, this message translates to:
  /// **'複製教會網址'**
  String get churchUrlCopy;

  /// No description provided for @addToHome.
  ///
  /// In zh, this message translates to:
  /// **'加入主畫面'**
  String get addToHome;

  /// No description provided for @addToHomeIosNote.
  ///
  /// In zh, this message translates to:
  /// **'換了名稱或 logo 後，iPhone 上的圖示要刪掉再重新加入'**
  String get addToHomeIosNote;

  /// No description provided for @addToHomeLater.
  ///
  /// In zh, this message translates to:
  /// **'稍後再說'**
  String get addToHomeLater;

  /// No description provided for @addToHomeDone.
  ///
  /// In zh, this message translates to:
  /// **'已加入，之後點手機上的「{name}」圖示開啟'**
  String addToHomeDone(String name);

  /// No description provided for @addToHomeIntro.
  ///
  /// In zh, this message translates to:
  /// **'下次點主畫面的圖示，就能開啟服事表'**
  String get addToHomeIntro;

  /// No description provided for @addToHomeBrowserGuide.
  ///
  /// In zh, this message translates to:
  /// **'{device} · {browser} 教學'**
  String addToHomeBrowserGuide(String device, String browser);

  /// No description provided for @addToHomeChooseBrowser.
  ///
  /// In zh, this message translates to:
  /// **'畫面不一樣？'**
  String get addToHomeChooseBrowser;

  /// No description provided for @addToHomeChooseGuide.
  ///
  /// In zh, this message translates to:
  /// **'選擇要看的教學'**
  String get addToHomeChooseGuide;

  /// No description provided for @addToHomeSafariLayoutTitle.
  ///
  /// In zh, this message translates to:
  /// **'Safari 畫面'**
  String get addToHomeSafariLayoutTitle;

  /// No description provided for @addToHomeSafariLayoutHint.
  ///
  /// In zh, this message translates to:
  /// **'照工具列上的按鈕選'**
  String get addToHomeSafariLayoutHint;

  /// No description provided for @addToHomeSafariMoreChoice.
  ///
  /// In zh, this message translates to:
  /// **'我看到「⋯」'**
  String get addToHomeSafariMoreChoice;

  /// No description provided for @addToHomeSafariShareChoice.
  ///
  /// In zh, this message translates to:
  /// **'我看到分享圖示'**
  String get addToHomeSafariShareChoice;

  /// No description provided for @addToHomeSafariMoreShare.
  ///
  /// In zh, this message translates to:
  /// **'點「⋯」，再選「分享」'**
  String get addToHomeSafariMoreShare;

  /// No description provided for @addToHomeSafariDirectShareHint.
  ///
  /// In zh, this message translates to:
  /// **'網址列在上或下都可以，請找「方框向上箭頭」'**
  String get addToHomeSafariDirectShareHint;

  /// No description provided for @addToHomeInApp.
  ///
  /// In zh, this message translates to:
  /// **'App 內建瀏覽器'**
  String get addToHomeInApp;

  /// No description provided for @addToHomeOtherBrowser.
  ///
  /// In zh, this message translates to:
  /// **'其他瀏覽器'**
  String get addToHomeOtherBrowser;

  /// No description provided for @addToHomeScreenshotNote.
  ///
  /// In zh, this message translates to:
  /// **'請點瀏覽器上圈出的按鈕'**
  String get addToHomeScreenshotNote;

  /// No description provided for @addToHomeAddressBar.
  ///
  /// In zh, this message translates to:
  /// **'網址列'**
  String get addToHomeAddressBar;

  /// No description provided for @addToHomeChromeShare.
  ///
  /// In zh, this message translates to:
  /// **'點網址列旁的分享圖示'**
  String get addToHomeChromeShare;

  /// No description provided for @addToHomeChromeShareHint.
  ///
  /// In zh, this message translates to:
  /// **'不是「⋯」選單，也不是「分享 Chrome」'**
  String get addToHomeChromeShareHint;

  /// No description provided for @addToHomeChromeScroll.
  ///
  /// In zh, this message translates to:
  /// **'看不到時，先把分享面板展開，再往下滑'**
  String get addToHomeChromeScroll;

  /// No description provided for @addToHomeSafariShare.
  ///
  /// In zh, this message translates to:
  /// **'點 Safari 的分享圖示'**
  String get addToHomeSafariShare;

  /// No description provided for @addToHomeFirefoxShare.
  ///
  /// In zh, this message translates to:
  /// **'點網址列的分享圖示'**
  String get addToHomeFirefoxShare;

  /// No description provided for @addToHomeIpadMore.
  ///
  /// In zh, this message translates to:
  /// **'iPad 沒看到這個選項時，先點分享面板中的「更多」'**
  String get addToHomeIpadMore;

  /// No description provided for @addToHomeSelectAdd.
  ///
  /// In zh, this message translates to:
  /// **'點「加入主畫面」'**
  String get addToHomeSelectAdd;

  /// No description provided for @addToHomeShareMore.
  ///
  /// In zh, this message translates to:
  /// **'只看到一排圖示時，先點「檢視較多」；舊版要往下滑'**
  String get addToHomeShareMore;

  /// No description provided for @addToHomeIosConfirm.
  ///
  /// In zh, this message translates to:
  /// **'有網頁 App 開關時保持開啟，最後點右上角的「加入」或「新增」'**
  String get addToHomeIosConfirm;

  /// No description provided for @addToHomeOpenTitle.
  ///
  /// In zh, this message translates to:
  /// **'回主畫面，點新圖示開啟'**
  String get addToHomeOpenTitle;

  /// No description provided for @addToHomeMenu.
  ///
  /// In zh, this message translates to:
  /// **'點 {browser} 的選單'**
  String addToHomeMenu(String browser);

  /// No description provided for @addToHomeChromeInstall.
  ///
  /// In zh, this message translates to:
  /// **'安裝並建立捷徑 → 安裝'**
  String get addToHomeChromeInstall;

  /// No description provided for @addToHomeChromeInstallHint.
  ///
  /// In zh, this message translates to:
  /// **'舊版可能叫「加到主畫面」或「安裝應用程式」。請選「安裝」，不是「建立捷徑」。'**
  String get addToHomeChromeInstallHint;

  /// No description provided for @addToHomeFirefoxInstallHint.
  ///
  /// In zh, this message translates to:
  /// **'再照手機的提示新增；只有「新增至主畫面」時，可能只會建立瀏覽器捷徑'**
  String get addToHomeFirefoxInstallHint;

  /// No description provided for @addToHomeTrouble.
  ///
  /// In zh, this message translates to:
  /// **'找不到「加入主畫面」？'**
  String get addToHomeTrouble;

  /// No description provided for @addToHomeSafariTrouble.
  ///
  /// In zh, this message translates to:
  /// **'先把分享面板往上拉，查看下方的動作；仍找不到時，點最下方「編輯動作」查看'**
  String get addToHomeSafariTrouble;

  /// No description provided for @addToHomeExternalTitle.
  ///
  /// In zh, this message translates to:
  /// **'先用 {browser} 開啟'**
  String addToHomeExternalTitle(String browser);

  /// No description provided for @addToHomeExternalHint.
  ///
  /// In zh, this message translates to:
  /// **'複製教會網址，再貼到 {browser} 的網址列，開啟後繼續教學'**
  String addToHomeExternalHint(String browser);

  /// No description provided for @addToHomeEmbeddedHint.
  ///
  /// In zh, this message translates to:
  /// **'你正在 App 裡看網頁，請先換到手機的瀏覽器'**
  String get addToHomeEmbeddedHint;

  /// No description provided for @addToHomeUnknownHint.
  ///
  /// In zh, this message translates to:
  /// **'改用下面的方式'**
  String get addToHomeUnknownHint;

  /// No description provided for @addToHomeCopiedForBrowser.
  ///
  /// In zh, this message translates to:
  /// **'已複製，請開啟 {browser}，貼到網址列'**
  String addToHomeCopiedForBrowser(String browser);

  /// No description provided for @addToHomePhoneOnly.
  ///
  /// In zh, this message translates to:
  /// **'請用手機開啟教會網址，再加入主畫面'**
  String get addToHomePhoneOnly;

  /// No description provided for @addToHomeNotificationsAfter.
  ///
  /// In zh, this message translates to:
  /// **'從主畫面進入後，在「設定」開啟通知，就收得到服事通知'**
  String get addToHomeNotificationsAfter;

  /// No description provided for @addToHomeIosShare.
  ///
  /// In zh, this message translates to:
  /// **'分享'**
  String get addToHomeIosShare;

  /// No description provided for @addToHomeIosAdd.
  ///
  /// In zh, this message translates to:
  /// **'加入'**
  String get addToHomeIosAdd;

  /// No description provided for @addToHomeIosOpen.
  ///
  /// In zh, this message translates to:
  /// **'點手機上的「{name}」圖示開啟，再登入一次'**
  String addToHomeIosOpen(String name);

  /// No description provided for @addToHomeAndroidAdd.
  ///
  /// In zh, this message translates to:
  /// **'加到主畫面'**
  String get addToHomeAndroidAdd;

  /// No description provided for @addToHomeAndroidInstall.
  ///
  /// In zh, this message translates to:
  /// **'安裝'**
  String get addToHomeAndroidInstall;

  /// No description provided for @addToHomeAndroidOpen.
  ///
  /// In zh, this message translates to:
  /// **'點手機上的「{name}」圖示開啟'**
  String addToHomeAndroidOpen(String name);

  /// No description provided for @addToHomeCardBody.
  ///
  /// In zh, this message translates to:
  /// **'一點就開啟，也收得到服事通知'**
  String get addToHomeCardBody;

  /// No description provided for @addToHomeCardHide.
  ///
  /// In zh, this message translates to:
  /// **'不再顯示'**
  String get addToHomeCardHide;

  /// No description provided for @notifNeedsHomeScreen.
  ///
  /// In zh, this message translates to:
  /// **'先加入主畫面，才收得到通知'**
  String get notifNeedsHomeScreen;

  /// No description provided for @churchLink.
  ///
  /// In zh, this message translates to:
  /// **'首頁連結'**
  String get churchLink;

  /// No description provided for @churchLinkNone.
  ///
  /// In zh, this message translates to:
  /// **'未設定'**
  String get churchLinkNone;

  /// No description provided for @churchLinkTitle.
  ///
  /// In zh, this message translates to:
  /// **'標題'**
  String get churchLinkTitle;

  /// No description provided for @churchLinkBody.
  ///
  /// In zh, this message translates to:
  /// **'敘述（選填）'**
  String get churchLinkBody;

  /// No description provided for @churchLinkUrl.
  ///
  /// In zh, this message translates to:
  /// **'連結'**
  String get churchLinkUrl;

  /// No description provided for @churchLinkNeedsTitle.
  ///
  /// In zh, this message translates to:
  /// **'請輸入標題'**
  String get churchLinkNeedsTitle;

  /// No description provided for @churchLinkNeedsHttps.
  ///
  /// In zh, this message translates to:
  /// **'請輸入 https:// 開頭的連結'**
  String get churchLinkNeedsHttps;

  /// No description provided for @churchLinkRemove.
  ///
  /// In zh, this message translates to:
  /// **'移除首頁連結'**
  String get churchLinkRemove;

  /// No description provided for @churchLinkRemoved.
  ///
  /// In zh, this message translates to:
  /// **'已移除首頁連結'**
  String get churchLinkRemoved;

  /// No description provided for @churchLinkOpens.
  ///
  /// In zh, this message translates to:
  /// **'用瀏覽器開啟'**
  String get churchLinkOpens;

  /// No description provided for @linkSource.
  ///
  /// In zh, this message translates to:
  /// **'每天自動換內容（選填）'**
  String get linkSource;

  /// No description provided for @linkSourceUrl.
  ///
  /// In zh, this message translates to:
  /// **'內容網址（JSON）'**
  String get linkSourceUrl;

  /// No description provided for @linkFetchTime.
  ///
  /// In zh, this message translates to:
  /// **'每天更新時間'**
  String get linkFetchTime;

  /// No description provided for @linkSourceFooter.
  ///
  /// In zh, this message translates to:
  /// **'每天在設定的時間換成當天的內容。'**
  String get linkSourceFooter;

  /// Link under 每天自動換內容 to the site's guide with the JSON it takes
  ///
  /// In zh, this message translates to:
  /// **'格式說明'**
  String get linkSourceFormat;

  /// No description provided for @linkSourceUpdated.
  ///
  /// In zh, this message translates to:
  /// **'上次更新：{time}'**
  String linkSourceUpdated(String time);

  /// No description provided for @linkSourceFailed.
  ///
  /// In zh, this message translates to:
  /// **'上次沒有抓到：{reason}'**
  String linkSourceFailed(String reason);

  /// No description provided for @linkSourceFetched.
  ///
  /// In zh, this message translates to:
  /// **'已儲存，抓到「{title}」'**
  String linkSourceFetched(String title);

  /// No description provided for @linkErrTimeout.
  ///
  /// In zh, this message translates to:
  /// **'對方網站 30 秒內沒有回應'**
  String get linkErrTimeout;

  /// No description provided for @linkErrTooLarge.
  ///
  /// In zh, this message translates to:
  /// **'內容超過 64 KB'**
  String get linkErrTooLarge;

  /// No description provided for @linkErrBadFormat.
  ///
  /// In zh, this message translates to:
  /// **'內容不是完整的 date、title、body、link JSON'**
  String get linkErrBadFormat;

  /// No description provided for @linkErrNotHttps.
  ///
  /// In zh, this message translates to:
  /// **'網址或轉址不是 https'**
  String get linkErrNotHttps;

  /// No description provided for @linkErrHttp.
  ///
  /// In zh, this message translates to:
  /// **'對方網站回應錯誤（{status}）'**
  String linkErrHttp(String status);

  /// No description provided for @linkErrNetwork.
  ///
  /// In zh, this message translates to:
  /// **'連不上對方網站'**
  String get linkErrNetwork;

  /// No description provided for @linkErrUnknown.
  ///
  /// In zh, this message translates to:
  /// **'原因不明，請再試一次'**
  String get linkErrUnknown;

  /// No description provided for @webhook.
  ///
  /// In zh, this message translates to:
  /// **'串接其他系統'**
  String get webhook;

  /// No description provided for @webhookRowSub.
  ///
  /// In zh, this message translates to:
  /// **'例如把異動轉到 LINE 群組'**
  String get webhookRowSub;

  /// No description provided for @webhookUrl.
  ///
  /// In zh, this message translates to:
  /// **'Webhook 網址'**
  String get webhookUrl;

  /// No description provided for @webhookNeedsHttps.
  ///
  /// In zh, this message translates to:
  /// **'請輸入 https:// 開頭的網址'**
  String get webhookNeedsHttps;

  /// No description provided for @webhookCalendar.
  ///
  /// In zh, this message translates to:
  /// **'行事曆異動'**
  String get webhookCalendar;

  /// No description provided for @webhookCalendarHint.
  ///
  /// In zh, this message translates to:
  /// **'新增、修改、刪除活動'**
  String get webhookCalendarHint;

  /// No description provided for @webhookRoster.
  ///
  /// In zh, this message translates to:
  /// **'服事表異動'**
  String get webhookRoster;

  /// No description provided for @webhookRosterHint.
  ///
  /// In zh, this message translates to:
  /// **'幾分鐘內的異動合併成一則'**
  String get webhookRosterHint;

  /// No description provided for @webhookWhichEvents.
  ///
  /// In zh, this message translates to:
  /// **'哪些活動'**
  String get webhookWhichEvents;

  /// No description provided for @webhookWhichEventsAll.
  ///
  /// In zh, this message translates to:
  /// **'全部'**
  String get webhookWhichEventsAll;

  /// No description provided for @webhookEventsAll.
  ///
  /// In zh, this message translates to:
  /// **'全部活動'**
  String get webhookEventsAll;

  /// No description provided for @webhookWhichEventsCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 項'**
  String webhookWhichEventsCount(int count);

  /// Webhook page: the row and page that send the next 7 days' rosters once a week (event roster.weekly)
  ///
  /// In zh, this message translates to:
  /// **'每週服事表'**
  String get webhookWeekly;

  /// Value of the 每週服事表 row while it is off
  ///
  /// In zh, this message translates to:
  /// **'未開啟'**
  String get webhookWeeklyOff;

  /// Under the 每週服事表 switch
  ///
  /// In zh, this message translates to:
  /// **'每週把接下來 7 天的服事表送到 Webhook 網址'**
  String get webhookWeeklyFooter;

  /// Row at the bottom of the 每週服事表 page: sends roster.weekly once now
  ///
  /// In zh, this message translates to:
  /// **'立即傳送'**
  String get webhookWeeklySendNow;

  /// Under the 立即傳送 row
  ///
  /// In zh, this message translates to:
  /// **'現在送一次接下來 7 天的服事表，每週的照常送'**
  String get webhookWeeklySendNowFooter;

  /// Toast when 立即傳送 is refused because one is still on its way (another admin pressed it)
  ///
  /// In zh, this message translates to:
  /// **'已經在送了，等一下再按'**
  String get webhookWeeklySendBusy;

  /// Row on the 每週服事表 page: the weekday it goes, and its sheet's title
  ///
  /// In zh, this message translates to:
  /// **'哪一天'**
  String get webhookWeeklyDay;

  /// A weekday as the 每週服事表 day is said: weekday is weekday1–7's
  ///
  /// In zh, this message translates to:
  /// **'{weekday}'**
  String webhookWeeklyWeekday(String weekday);

  /// Value of the 每週服事表 row: its day (webhookWeeklyWeekday) and hour (hourEvening…)
  ///
  /// In zh, this message translates to:
  /// **'{day} {hour}'**
  String webhookWeeklyWhen(String day, String hour);

  /// Row on the 每週服事表 page: the hour it goes, on the church's clock, and its sheet's title
  ///
  /// In zh, this message translates to:
  /// **'時間'**
  String get webhookWeeklyHour;

  /// Row on the 串接 page: when its notices go, 立即 or each day at an hour; and its sheet's title
  ///
  /// In zh, this message translates to:
  /// **'什麼時候送通知'**
  String get webhookWhen;

  /// No description provided for @webhookWhenNow.
  ///
  /// In zh, this message translates to:
  /// **'立即'**
  String get webhookWhenNow;

  /// 每天 and an hour (hourEvening…): one option of 什麼時候送通知, and its row's value
  ///
  /// In zh, this message translates to:
  /// **'每天 {hour}'**
  String webhookWhenDaily(String hour);

  /// No description provided for @webhookWhenNowFooter.
  ///
  /// In zh, this message translates to:
  /// **'有異動幾分鐘內就送'**
  String get webhookWhenNowFooter;

  /// No description provided for @webhookWhenDailyFooter.
  ///
  /// In zh, this message translates to:
  /// **'一天的異動合成一則，在這個時間送'**
  String get webhookWhenDailyFooter;

  /// Header over the services the 每週服事表 lists, each ticked or not
  ///
  /// In zh, this message translates to:
  /// **'哪幾個聚會'**
  String get webhookWeeklyServices;

  /// No description provided for @webhookFooter.
  ///
  /// In zh, this message translates to:
  /// **'行事曆或服事表有異動時，馬大別忙把異動的內容送到這個網址，也可以每週送一次服事表。用 n8n、Make 這類工具接收，就能轉到 LINE 群組或其他地方。'**
  String get webhookFooter;

  /// No description provided for @webhookGuide.
  ///
  /// In zh, this message translates to:
  /// **'設定教學'**
  String get webhookGuide;

  /// No description provided for @webhookTest.
  ///
  /// In zh, this message translates to:
  /// **'傳送測試'**
  String get webhookTest;

  /// No description provided for @webhookLast.
  ///
  /// In zh, this message translates to:
  /// **'上次傳送：{time} · {result}'**
  String webhookLast(String time, String result);

  /// No description provided for @webhookOk.
  ///
  /// In zh, this message translates to:
  /// **'成功'**
  String get webhookOk;

  /// No description provided for @webhookHttp.
  ///
  /// In zh, this message translates to:
  /// **'對方回應 {status}'**
  String webhookHttp(String status);

  /// No description provided for @webhookTimeout.
  ///
  /// In zh, this message translates to:
  /// **'逾時'**
  String get webhookTimeout;

  /// No description provided for @webhookNetwork.
  ///
  /// In zh, this message translates to:
  /// **'連不上'**
  String get webhookNetwork;

  /// No description provided for @webhookRotate.
  ///
  /// In zh, this message translates to:
  /// **'重設密鑰'**
  String get webhookRotate;

  /// No description provided for @webhookRotateTitle.
  ///
  /// In zh, this message translates to:
  /// **'重設密鑰？'**
  String get webhookRotateTitle;

  /// No description provided for @webhookRotateMessage.
  ///
  /// In zh, this message translates to:
  /// **'舊的密鑰會立刻失效，接收端要改用新的'**
  String get webhookRotateMessage;

  /// No description provided for @webhookRotateAction.
  ///
  /// In zh, this message translates to:
  /// **'重設'**
  String get webhookRotateAction;

  /// No description provided for @webhookSecretTitle.
  ///
  /// In zh, this message translates to:
  /// **'簽章密鑰'**
  String get webhookSecretTitle;

  /// No description provided for @webhookSecretShow.
  ///
  /// In zh, this message translates to:
  /// **'顯示'**
  String get webhookSecretShow;

  /// No description provided for @webhookSecretHide.
  ///
  /// In zh, this message translates to:
  /// **'隱藏'**
  String get webhookSecretHide;

  /// No description provided for @webhookSecretFooter.
  ///
  /// In zh, this message translates to:
  /// **'用這個密鑰驗證通知是馬大別忙送的'**
  String get webhookSecretFooter;

  /// No description provided for @webhookCopySecret.
  ///
  /// In zh, this message translates to:
  /// **'複製'**
  String get webhookCopySecret;

  /// No description provided for @webhookSecretCopied.
  ///
  /// In zh, this message translates to:
  /// **'已複製密鑰'**
  String get webhookSecretCopied;

  /// No description provided for @webhookSecretChanged.
  ///
  /// In zh, this message translates to:
  /// **'已重設密鑰'**
  String get webhookSecretChanged;

  /// No description provided for @webhookOff.
  ///
  /// In zh, this message translates to:
  /// **'停止串接'**
  String get webhookOff;

  /// No description provided for @webhookOffTitle.
  ///
  /// In zh, this message translates to:
  /// **'停止串接？'**
  String get webhookOffTitle;

  /// No description provided for @webhookOffMessage.
  ///
  /// In zh, this message translates to:
  /// **'網址和密鑰都會刪除，之後要重新設定'**
  String get webhookOffMessage;

  /// No description provided for @webhookOffAction.
  ///
  /// In zh, this message translates to:
  /// **'停止'**
  String get webhookOffAction;

  /// No description provided for @exportData.
  ///
  /// In zh, this message translates to:
  /// **'匯出資料'**
  String get exportData;

  /// No description provided for @exported.
  ///
  /// In zh, this message translates to:
  /// **'已匯出'**
  String get exported;

  /// The exported schedule's file name, in the zip; Excel opens it.
  ///
  /// In zh, this message translates to:
  /// **'服事表.csv'**
  String get exportCsvFile;

  /// Column of the exported schedule: the day.
  ///
  /// In zh, this message translates to:
  /// **'日期'**
  String get exportCsvDate;

  /// Column of the exported schedule: the service's name, or the event's title.
  ///
  /// In zh, this message translates to:
  /// **'聚會／活動'**
  String get exportCsvService;

  /// Column of the exported schedule: the role.
  ///
  /// In zh, this message translates to:
  /// **'服事項目'**
  String get exportCsvRole;

  /// Column of the exported schedule: the people on the role.
  ///
  /// In zh, this message translates to:
  /// **'同工'**
  String get exportCsvPeople;

  /// No description provided for @errMoveInvalid.
  ///
  /// In zh, this message translates to:
  /// **'這不是搬家檔，請確認選對了檔案'**
  String get errMoveInvalid;

  /// No description provided for @errMoveTooLarge.
  ///
  /// In zh, this message translates to:
  /// **'同工超過 2,000 位或服事表超過 20,000 份，沒辦法自動搬。請到 GitHub 的 marthasit 開 issue。'**
  String get errMoveTooLarge;

  /// No description provided for @moveFromSelfHost.
  ///
  /// In zh, this message translates to:
  /// **'從舊版搬過來'**
  String get moveFromSelfHost;

  /// No description provided for @moveIntro.
  ///
  /// In zh, this message translates to:
  /// **'在舊版（church-staff-pwa）的 Cloud Shell 執行搬家指令，把得到的搬家檔上傳。確認預覽後才會建立教會。'**
  String get moveIntro;

  /// No description provided for @movePickFile.
  ///
  /// In zh, this message translates to:
  /// **'選擇搬家檔'**
  String get movePickFile;

  /// Button on 從舊版搬過來 under 選擇搬家檔: opens the website's guide to making the move file in the old version's Cloud Shell
  ///
  /// In zh, this message translates to:
  /// **'怎麼產生搬家檔'**
  String get moveHowTo;

  /// No description provided for @moveReading.
  ///
  /// In zh, this message translates to:
  /// **'讀取搬家檔…'**
  String get moveReading;

  /// No description provided for @moveContents.
  ///
  /// In zh, this message translates to:
  /// **'搬家檔內容'**
  String get moveContents;

  /// No description provided for @moveMembers.
  ///
  /// In zh, this message translates to:
  /// **'同工'**
  String get moveMembers;

  /// No description provided for @moveMembersCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 位'**
  String moveMembersCount(int count);

  /// No description provided for @moveRosters.
  ///
  /// In zh, this message translates to:
  /// **'服事表'**
  String get moveRosters;

  /// No description provided for @moveRostersCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 份'**
  String moveRostersCount(int count);

  /// No description provided for @moveServices.
  ///
  /// In zh, this message translates to:
  /// **'聚會'**
  String get moveServices;

  /// No description provided for @moveWhoAmI.
  ///
  /// In zh, this message translates to:
  /// **'你在舊版是哪一位？'**
  String get moveWhoAmI;

  /// No description provided for @moveWhoAmIFooter.
  ///
  /// In zh, this message translates to:
  /// **'選你自己，舊版的服事和小組就會接到這個帳號。沒選的話，舊版的你會變成另一位還沒登入的同工。'**
  String get moveWhoAmIFooter;

  /// No description provided for @moveCreate.
  ///
  /// In zh, this message translates to:
  /// **'建立教會並搬過來'**
  String get moveCreate;

  /// No description provided for @moveDone.
  ///
  /// In zh, this message translates to:
  /// **'已建立〈{church}〉'**
  String moveDone(String church);

  /// Under one of the 同工 without an account (moved, or added by name). Nobody gets notified for them, so whoever arranges tells them
  ///
  /// In zh, this message translates to:
  /// **'沒有帳號'**
  String get noAccount;

  /// No description provided for @noAccountCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 位沒有帳號'**
  String noAccountCount(int count);

  /// No description provided for @claimTitle.
  ///
  /// In zh, this message translates to:
  /// **'加入〈{church}〉？'**
  String claimTitle(String church);

  /// No description provided for @claimBody.
  ///
  /// In zh, this message translates to:
  /// **'你之前的服事資料已經搬到馬大別忙了'**
  String get claimBody;

  /// No description provided for @claimByNameTitle.
  ///
  /// In zh, this message translates to:
  /// **'服事表上的「{name}」是你嗎？'**
  String claimByNameTitle(String name);

  /// No description provided for @claimByNameBody.
  ///
  /// In zh, this message translates to:
  /// **'是的話，「{name}」的服事和所屬聚會都會接過來'**
  String claimByNameBody(String name);

  /// Their 小組 on a line of their own, above what they serve, so 小組 named after people do not read as people
  ///
  /// In zh, this message translates to:
  /// **'小組：{groups}'**
  String claimSmallGroups(String groups);

  /// No description provided for @claimServe.
  ///
  /// In zh, this message translates to:
  /// **'{service}：{duty}'**
  String claimServe(String service, String duty);

  /// No description provided for @claimByNameYes.
  ///
  /// In zh, this message translates to:
  /// **'是我'**
  String get claimByNameYes;

  /// No description provided for @claimByNameNo.
  ///
  /// In zh, this message translates to:
  /// **'不是'**
  String get claimByNameNo;

  /// No description provided for @claimByNameDone.
  ///
  /// In zh, this message translates to:
  /// **'已接上「{name}」的服事'**
  String claimByNameDone(String name);

  /// No description provided for @claimJoin.
  ///
  /// In zh, this message translates to:
  /// **'加入'**
  String get claimJoin;

  /// No description provided for @claimDecline.
  ///
  /// In zh, this message translates to:
  /// **'不加入'**
  String get claimDecline;

  /// No description provided for @movedPasswordNote.
  ///
  /// In zh, this message translates to:
  /// **'從舊版搬過來的同工：請用同一個電子郵件註冊新帳號\n原本用 Google 信箱的，也可以直接用 Google 登入'**
  String get movedPasswordNote;

  /// No description provided for @pendingDelete.
  ///
  /// In zh, this message translates to:
  /// **'刪除這筆資料'**
  String get pendingDelete;

  /// No description provided for @pendingDeleteTitle.
  ///
  /// In zh, this message translates to:
  /// **'刪除「{name}」的資料？'**
  String pendingDeleteTitle(String name);

  /// No description provided for @pendingDeleteBody.
  ///
  /// In zh, this message translates to:
  /// **'對方就不能用電子郵件認領了。服事表上的名字會保留。'**
  String get pendingDeleteBody;

  /// No description provided for @pendingDeleted.
  ///
  /// In zh, this message translates to:
  /// **'已刪除'**
  String get pendingDeleted;

  /// Toast after an admin or 行政 renames one of the 同工, with or without an account
  ///
  /// In zh, this message translates to:
  /// **'已重新命名'**
  String get pendingRenamed;

  /// 認領申請 (claimAsks)
  ///
  /// In zh, this message translates to:
  /// **'服事表上已經有你了嗎？'**
  String get claimAskEntry;

  /// 認領申請 (claimAsks)
  ///
  /// In zh, this message translates to:
  /// **'服事表上哪一位是你？'**
  String get claimAskPick;

  /// 認領申請 (claimAsks)
  ///
  /// In zh, this message translates to:
  /// **'你是「{name}」嗎？'**
  String claimAskTitle(String name);

  /// 認領申請 (claimAsks)
  ///
  /// In zh, this message translates to:
  /// **'管理員確認後，「{name}」的服事和所屬聚會就會接過來'**
  String claimAskBody(String name);

  /// 認領申請 (claimAsks)
  ///
  /// In zh, this message translates to:
  /// **'送出'**
  String get claimAskSend;

  /// 認領申請 (claimAsks)
  ///
  /// In zh, this message translates to:
  /// **'等管理員確認你是「{name}」'**
  String claimAskWaiting(String name);

  /// 認領申請 (claimAsks)
  ///
  /// In zh, this message translates to:
  /// **'{count} 位說自己在服事表上'**
  String claimAsksCount(int count);

  /// 認領申請 (claimAsks)
  ///
  /// In zh, this message translates to:
  /// **'說自己是「{name}」'**
  String claimAskSays(String name);

  /// 認領申請 (claimAsks)
  ///
  /// In zh, this message translates to:
  /// **'確認'**
  String get claimAskConfirm;

  /// 認領申請 (claimAsks)
  ///
  /// In zh, this message translates to:
  /// **'確認{name}'**
  String claimAskConfirmLabel(String name);

  /// 認領申請 (claimAsks)
  ///
  /// In zh, this message translates to:
  /// **'{name}不是'**
  String claimAskDenyLabel(String name);

  /// 認領申請 (claimAsks)
  ///
  /// In zh, this message translates to:
  /// **'已退回'**
  String get claimAskDenied;

  /// No description provided for @mergePending.
  ///
  /// In zh, this message translates to:
  /// **'合併沒有帳號的同工'**
  String get mergePending;

  /// No description provided for @mergePendingFooter.
  ///
  /// In zh, this message translates to:
  /// **'原本就在服事表上的話，合併後會接上原本的服事'**
  String get mergePendingFooter;

  /// No description provided for @mergePendingPick.
  ///
  /// In zh, this message translates to:
  /// **'選一位沒有帳號的同工'**
  String get mergePendingPick;

  /// Asked before merging one without an account into a member: whether they are one person
  ///
  /// In zh, this message translates to:
  /// **'{pending}和{member}是同一個人？'**
  String mergePendingTitle(String pending, String member);

  /// mergePendingTitle when both have the same name
  ///
  /// In zh, this message translates to:
  /// **'這兩位{name}是同一個人？'**
  String mergePendingSameName(String name);

  /// Under mergePendingTitle: a merge has no 復原
  ///
  /// In zh, this message translates to:
  /// **'合併後無法分開'**
  String get mergePendingBody;

  /// Header of the section on a page of 同工 without an account (#107): the 身分 (管理員, 牧者, 行政) set for them to have once they join
  ///
  /// In zh, this message translates to:
  /// **'加入後的身分'**
  String get presetIdentities;

  /// In the merge dialog, when the 同工 without an account has 身分 set: they go to the member; identities joined by listSeparator
  ///
  /// In zh, this message translates to:
  /// **'{name}先設好的{identities}會一起加給{member}'**
  String mergePendingIdentities(String name, String identities, String member);

  /// No description provided for @mergePendingAction.
  ///
  /// In zh, this message translates to:
  /// **'合併'**
  String get mergePendingAction;

  /// No description provided for @merged.
  ///
  /// In zh, this message translates to:
  /// **'已合併'**
  String get merged;

  /// Under a member's name on 同工, when a pending member has the same name
  ///
  /// In zh, this message translates to:
  /// **'有同名、沒有帳號的同工'**
  String get mergeSuggestion;

  /// No description provided for @mergeSuggestionLabel.
  ///
  /// In zh, this message translates to:
  /// **'合併{name}'**
  String mergeSuggestionLabel(String name);

  /// No description provided for @fundingTitle.
  ///
  /// In zh, this message translates to:
  /// **'這個月的支持'**
  String get fundingTitle;

  /// No description provided for @fundingProgress.
  ///
  /// In zh, this message translates to:
  /// **'{available} / {target}'**
  String fundingProgress(String available, String target);

  /// 支持頁: the running balance since 2026-10 when costs are ahead; amount is the shortfall, positive
  ///
  /// In zh, this message translates to:
  /// **'到目前為止還差 {amount}'**
  String fundingBalanceShort(String amount);

  /// No description provided for @fundingBalanceEven.
  ///
  /// In zh, this message translates to:
  /// **'到目前為止收支打平'**
  String get fundingBalanceEven;

  /// 支持頁: the running balance when income is ahead by under a month of costs
  ///
  /// In zh, this message translates to:
  /// **'到目前為止多出 {amount}'**
  String fundingBalanceOver(String amount);

  /// 支持頁: the running balance when income is ahead; months is how many average months of costs it covers, at least 1
  ///
  /// In zh, this message translates to:
  /// **'到目前為止多出 {amount}，還夠用約 {months} 個月'**
  String fundingBalanceOverMonths(String amount, int months);

  /// No description provided for @fundingCarried.
  ///
  /// In zh, this message translates to:
  /// **'含前幾個月留下的 {amount}'**
  String fundingCarried(String amount);

  /// No description provided for @fundingCosts.
  ///
  /// In zh, this message translates to:
  /// **'雲端費用'**
  String get fundingCosts;

  /// No description provided for @fundingTarget.
  ///
  /// In zh, this message translates to:
  /// **'每月目標 {amount}'**
  String fundingTarget(String amount);

  /// No description provided for @fundingTargetUpdating.
  ///
  /// In zh, this message translates to:
  /// **'每月目標更新中…'**
  String get fundingTargetUpdating;

  /// No description provided for @fundingCostsHeader.
  ///
  /// In zh, this message translates to:
  /// **'費用'**
  String get fundingCostsHeader;

  /// No description provided for @fundingCostsFooter.
  ///
  /// In zh, this message translates to:
  /// **'價格變了再改。金額填實際付的；每年的項目平均分到每個月，一次性的只算在付款那個月，月底才付的可以填下個月。名稱和金額會公開在支持頁。'**
  String get fundingCostsFooter;

  /// Platform console: every 支持 paid, by month (App Store, Google Play, 線上支持)
  ///
  /// In zh, this message translates to:
  /// **'支持紀錄'**
  String get supportRecords;

  /// Value of 支持紀錄 on 雲端費用: this month's name and how many payments
  ///
  /// In zh, this message translates to:
  /// **'{month} {count} 筆'**
  String supportRecordsMonth(String month, int count);

  /// No description provided for @supportKindAll.
  ///
  /// In zh, this message translates to:
  /// **'全部'**
  String get supportKindAll;

  /// No description provided for @supportKindOnce.
  ///
  /// In zh, this message translates to:
  /// **'一次性'**
  String get supportKindOnce;

  /// No description provided for @supportKindMonthly.
  ///
  /// In zh, this message translates to:
  /// **'每月'**
  String get supportKindMonthly;

  /// Where a 支持 was paid: 線上支持 on the website (ECPay)
  ///
  /// In zh, this message translates to:
  /// **'網站'**
  String get paidOnWeb;

  /// No description provided for @supportRefunded.
  ///
  /// In zh, this message translates to:
  /// **'已退款'**
  String get supportRefunded;

  /// Under a month of 支持紀錄: what came in each way, net of refunds
  ///
  /// In zh, this message translates to:
  /// **'一次性 {once} · 每月 {monthly}'**
  String supportMonthSplit(String once, String monthly);

  /// No description provided for @supportRecordsNone.
  ///
  /// In zh, this message translates to:
  /// **'還沒有支持紀錄'**
  String get supportRecordsNone;

  /// No description provided for @fundingMonthsHeader.
  ///
  /// In zh, this message translates to:
  /// **'最近幾個月'**
  String get fundingMonthsHeader;

  /// No description provided for @fundingMonthValue.
  ///
  /// In zh, this message translates to:
  /// **'{received} / {target}'**
  String fundingMonthValue(String received, String target);

  /// No description provided for @costAdd.
  ///
  /// In zh, this message translates to:
  /// **'新增項目'**
  String get costAdd;

  /// No description provided for @costEdit.
  ///
  /// In zh, this message translates to:
  /// **'費用項目'**
  String get costEdit;

  /// No description provided for @costName.
  ///
  /// In zh, this message translates to:
  /// **'名稱'**
  String get costName;

  /// No description provided for @costAmount.
  ///
  /// In zh, this message translates to:
  /// **'金額'**
  String get costAmount;

  /// No description provided for @costPerMonth.
  ///
  /// In zh, this message translates to:
  /// **'每月'**
  String get costPerMonth;

  /// No description provided for @costPerYear.
  ///
  /// In zh, this message translates to:
  /// **'每年'**
  String get costPerYear;

  /// No description provided for @costPerOnce.
  ///
  /// In zh, this message translates to:
  /// **'一次性'**
  String get costPerOnce;

  /// No description provided for @costPaidMonth.
  ///
  /// In zh, this message translates to:
  /// **'付款月份（例如 2026-10）'**
  String get costPaidMonth;

  /// No description provided for @costStartMonth.
  ///
  /// In zh, this message translates to:
  /// **'從哪個月開始算（例如 2026-11，不填就是 2026-10）'**
  String get costStartMonth;

  /// No description provided for @costValueOnce.
  ///
  /// In zh, this message translates to:
  /// **'{amount} · 一次性'**
  String costValueOnce(String amount);

  /// No description provided for @costValueMonth.
  ///
  /// In zh, this message translates to:
  /// **'{amount} · 每月'**
  String costValueMonth(String amount);

  /// No description provided for @costValueYear.
  ///
  /// In zh, this message translates to:
  /// **'{amount} · 每年'**
  String costValueYear(String amount);

  /// No description provided for @moneyTwd.
  ///
  /// In zh, this message translates to:
  /// **'NT\${amount}'**
  String moneyTwd(String amount);

  /// No description provided for @moneyUsd.
  ///
  /// In zh, this message translates to:
  /// **'US\${amount}'**
  String moneyUsd(String amount);

  /// No description provided for @currencyTwd.
  ///
  /// In zh, this message translates to:
  /// **'NT\$'**
  String get currencyTwd;

  /// No description provided for @currencyUsd.
  ///
  /// In zh, this message translates to:
  /// **'US\$'**
  String get currencyUsd;

  /// No description provided for @fundingWhereItGoes.
  ///
  /// In zh, this message translates to:
  /// **'每個月用在哪裡'**
  String get fundingWhereItGoes;

  /// No description provided for @fundingYearlySplit.
  ///
  /// In zh, this message translates to:
  /// **'每年付一次的費用平均分到每個月'**
  String get fundingYearlySplit;

  /// No description provided for @fundingRatesBy.
  ///
  /// In zh, this message translates to:
  /// **'匯率：Exchange Rate API'**
  String get fundingRatesBy;

  /// No description provided for @fundingSpent.
  ///
  /// In zh, this message translates to:
  /// **'費用'**
  String get fundingSpent;

  /// No description provided for @fundingReceivedAll.
  ///
  /// In zh, this message translates to:
  /// **'收到的支持'**
  String get fundingReceivedAll;

  /// No description provided for @fundingDetailShort.
  ///
  /// In zh, this message translates to:
  /// **'還差'**
  String get fundingDetailShort;

  /// No description provided for @fundingDetailOver.
  ///
  /// In zh, this message translates to:
  /// **'多出'**
  String get fundingDetailOver;

  /// Import source advanced controls heading
  ///
  /// In zh, this message translates to:
  /// **'進階'**
  String get importAdvanced;

  /// Copies the prompt photo recognition sends the AI, built by the backend from the church's settings, for the editor to use with an AI of their own.
  ///
  /// In zh, this message translates to:
  /// **'複製 AI 指令'**
  String get importCopyPrompt;

  /// No description provided for @importPromptCopied.
  ///
  /// In zh, this message translates to:
  /// **'已複製，連同服事表傳給 AI，再把它回的 JSON 貼上來'**
  String get importPromptCopied;

  /// Photo recognizer returned an invalid canonical JSON response
  ///
  /// In zh, this message translates to:
  /// **'辨識結果的格式不對，請重新辨識或用進階 JSON'**
  String get importPhotoFormatError;

  /// Pasted import JSON syntax or root-array error
  ///
  /// In zh, this message translates to:
  /// **'JSON 格式不對，請把 AI 的回覆整段貼上'**
  String get importJsonSyntaxError;

  /// Import preview source JSON edit action and sheet title
  ///
  /// In zh, this message translates to:
  /// **'編輯 JSON'**
  String get importJsonEdit;

  /// Import source JSON editor validation
  ///
  /// In zh, this message translates to:
  /// **'請填 JSON 陣列'**
  String get importJsonArrayRequired;

  /// Import row date editor sheet title
  ///
  /// In zh, this message translates to:
  /// **'編輯日期'**
  String get importEditDate;

  /// Import duty and people editor sheet title
  ///
  /// In zh, this message translates to:
  /// **'編輯服事項目'**
  String get importEditDuty;

  /// Import duty editor role field label
  ///
  /// In zh, this message translates to:
  /// **'服事項目'**
  String get importDutyLabel;

  /// Import people multiline field label
  ///
  /// In zh, this message translates to:
  /// **'名字'**
  String get importPeopleLines;

  /// Add an import event action and editor sheet title
  ///
  /// In zh, this message translates to:
  /// **'新增特別活動'**
  String get importAddEventAction;

  /// Import event name and palette editor sheet title
  ///
  /// In zh, this message translates to:
  /// **'編輯特別活動'**
  String get importEditEvent;

  /// Applying an import rejected a change not included in the displayed preview
  ///
  /// In zh, this message translates to:
  /// **'服事表已變更，請重新檢查差異後再套用'**
  String get importConflict;

  /// Old import input and preview cleared after church or account scope changed
  ///
  /// In zh, this message translates to:
  /// **'教會或帳號已切換，請重新匯入'**
  String get importScopeChanged;

  /// One-based import source row label
  ///
  /// In zh, this message translates to:
  /// **'第 {number} 列'**
  String importRow(int number);

  /// Editable import row date label
  ///
  /// In zh, this message translates to:
  /// **'日期'**
  String get importDateLabel;

  /// Import row has no string date
  ///
  /// In zh, this message translates to:
  /// **'點這裡選'**
  String get importDateMissing;

  /// Malformed import duty edit action
  ///
  /// In zh, this message translates to:
  /// **'修正服事項目'**
  String get importFixDuty;

  /// Malformed imported people field hint; people is a protocol field name
  ///
  /// In zh, this message translates to:
  /// **'people 請填人名陣列'**
  String get importPeopleArrayHint;

  /// Malformed import event edit action
  ///
  /// In zh, this message translates to:
  /// **'修正特別活動'**
  String get importFixEvent;

  /// Import duty diff before and after names
  ///
  /// In zh, this message translates to:
  /// **'{role}：{before} → {after}'**
  String importChangeDuty(String role, String before, String after);

  /// Import diff removes an event
  ///
  /// In zh, this message translates to:
  /// **'移除特別活動：{name}'**
  String importRemoveEvent(String name);

  /// Localized palette labels before and after import event color change
  ///
  /// In zh, this message translates to:
  /// **'{before} → {after}'**
  String importChangedColor(String before, String after);

  /// Import diff has no arrangement changes
  ///
  /// In zh, this message translates to:
  /// **'安排沒有變更'**
  String get importNoChange;

  /// Imported name has no member candidate and requires an explicit decision
  ///
  /// In zh, this message translates to:
  /// **'找不到'**
  String get importNoCandidate;

  /// Unconfirmed import name member candidates
  ///
  /// In zh, this message translates to:
  /// **'建議：{names}'**
  String importCandidates(String names);

  /// Header over sheet names nobody in the church matches yet
  ///
  /// In zh, this message translates to:
  /// **'還沒對到的名字'**
  String get importNamesNoMatch;

  /// Header over sheet names put on a member (by itself or by choice) or arranged for this once; tap to change
  ///
  /// In zh, this message translates to:
  /// **'已對到'**
  String get importNamesMatched;

  /// Header over names arranged for this once, who are not 同工; tap to change
  ///
  /// In zh, this message translates to:
  /// **'不是同工，只寫名字'**
  String get importGuestsHeader;

  /// Grey line under a matched member: the name as the photo has it
  ///
  /// In zh, this message translates to:
  /// **'服事表上寫「{name}」'**
  String importFromPhoto(String name);

  /// No description provided for @importAddStaffTitle.
  ///
  /// In zh, this message translates to:
  /// **'新增 {count} 位同工'**
  String importAddStaffTitle(int count);

  /// Admin-only optional import repair section heading
  ///
  /// In zh, this message translates to:
  /// **'修正教會設定（選填）'**
  String get importRepairSettings;

  /// Ordinary editor import does not grant qualifications or change settings
  ///
  /// In zh, this message translates to:
  /// **'這次安排不會變更同工或教會設定'**
  String get importNoSettingsChange;

  /// Admin adds an imported duty to the service's 服事項目
  ///
  /// In zh, this message translates to:
  /// **'新增「{role}」到{service}的服事項目'**
  String importAddConfiguredDuty(String role, String service);

  /// Admin keeps an imported event as a common service option
  ///
  /// In zh, this message translates to:
  /// **'新增「{name}」到{service}的常用特別活動'**
  String importAddCommonEvent(String name, String service);

  /// Imported event remains a one-day event rather than a common option
  ///
  /// In zh, this message translates to:
  /// **'未設為常用特別活動：{name}'**
  String importNotCommonEvent(String name);

  /// No description provided for @importChangesHeader.
  ///
  /// In zh, this message translates to:
  /// **'要套用的變更'**
  String get importChangesHeader;

  /// No description provided for @importSummaryAdd.
  ///
  /// In zh, this message translates to:
  /// **'新增 {count} 項'**
  String importSummaryAdd(int count);

  /// No description provided for @importSummaryChange.
  ///
  /// In zh, this message translates to:
  /// **'改 {count} 項'**
  String importSummaryChange(int count);

  /// Day line: the duties whose people the photo replaces, after the count added
  ///
  /// In zh, this message translates to:
  /// **'取代{names}'**
  String importSummaryReplace(String names);

  /// Preview section: duties the photo leaves blank on some days
  ///
  /// In zh, this message translates to:
  /// **'服事表上空白的服事項目'**
  String get importBlankHeader;

  /// Under such a duty's name, no day ticked
  ///
  /// In zh, this message translates to:
  /// **'{count, plural, =1{1 天空白，那天不排} other{{count} 天空白，那幾天不排}}'**
  String importBlankNone(int count);

  /// No description provided for @importBlankSome.
  ///
  /// In zh, this message translates to:
  /// **'{scheduled} 天待定，{off} 天不排'**
  String importBlankSome(int scheduled, int off);

  /// No description provided for @importBlankAll.
  ///
  /// In zh, this message translates to:
  /// **'{count} 天待定'**
  String importBlankAll(int count);

  /// No description provided for @importBlankDays.
  ///
  /// In zh, this message translates to:
  /// **'{role}空白的日子'**
  String importBlankDays(String role);

  /// No description provided for @importBlankHint.
  ///
  /// In zh, this message translates to:
  /// **'要排{role}的日子請打勾'**
  String importBlankHint(String role);

  /// A blank day of such a duty that is not ticked
  ///
  /// In zh, this message translates to:
  /// **'不排'**
  String get importBlankOff;

  /// No description provided for @importSummaryDrop.
  ///
  /// In zh, this message translates to:
  /// **'{count} 項不排'**
  String importSummaryDrop(int count);

  /// No description provided for @importOffMovedRow.
  ///
  /// In zh, this message translates to:
  /// **'聚會改到 {day}'**
  String importOffMovedRow(String day);

  /// No description provided for @importOffRead.
  ///
  /// In zh, this message translates to:
  /// **'讀到 {count} 個名字'**
  String importOffRead(int count);

  /// Second line of an import diff row left as saved
  ///
  /// In zh, this message translates to:
  /// **'保留原本的'**
  String get importKeepOriginal;

  /// Screen reader label of the circle ticking one import change
  ///
  /// In zh, this message translates to:
  /// **'套用{name}的變更'**
  String importKeepToggleLabel(String name);

  /// Required import editor field validation
  ///
  /// In zh, this message translates to:
  /// **'請填{field}'**
  String importRequiredField(String field);

  /// Import event palette field label
  ///
  /// In zh, this message translates to:
  /// **'顏色'**
  String get importColor;

  /// ImportIssueCode.rowObject
  ///
  /// In zh, this message translates to:
  /// **'這一列要有日期和服事項目'**
  String get importIssueRowObject;

  /// ImportIssueCode.rowFields
  ///
  /// In zh, this message translates to:
  /// **'這一列只能有日期、服事項目和特別活動'**
  String get importIssueRowFields;

  /// ImportIssueCode.date
  ///
  /// In zh, this message translates to:
  /// **'日期要填有效的年月日，例如 2026-12-06'**
  String get importIssueDate;

  /// ImportIssueCode.duplicateDate
  ///
  /// In zh, this message translates to:
  /// **'日期重複，請合併成同一列'**
  String get importIssueDuplicateDate;

  /// ImportIssueCode.dutiesArray
  ///
  /// In zh, this message translates to:
  /// **'服事項目要填成清單，用 [ ] 括起來'**
  String get importIssueDutiesArray;

  /// ImportIssueCode.dutyFields; source duty item position is one-based
  ///
  /// In zh, this message translates to:
  /// **'第 {index} 個服事項目只能有服事名稱和人名'**
  String importIssueDutyFields(int index);

  /// ImportIssueCode.role; source duty item position is one-based
  ///
  /// In zh, this message translates to:
  /// **'第 {index} 個服事項目要有名稱，且不能和其他項目重複'**
  String importIssueRole(int index);

  /// ImportIssueCode.peopleArray; source duty item position is one-based
  ///
  /// In zh, this message translates to:
  /// **'第 {index} 個服事項目的人名要填成清單，名字不能空白；沒人服事就填 []'**
  String importIssuePeopleArray(int index);

  /// ImportIssueCode.duplicatePeople; source duty item position is one-based
  ///
  /// In zh, this message translates to:
  /// **'第 {index} 個服事項目的人名不能重複'**
  String importIssueDuplicatePeople(int index);

  /// ImportIssueCode.eventsArray
  ///
  /// In zh, this message translates to:
  /// **'特別活動要填成清單，用 [ ] 括起來'**
  String get importIssueEventsArray;

  /// ImportIssueCode.eventObject; source event item position is one-based
  ///
  /// In zh, this message translates to:
  /// **'第 {index} 個特別活動要有名稱和顏色'**
  String importIssueEventObject(int index);

  /// ImportIssueCode.eventName; source event item position is one-based
  ///
  /// In zh, this message translates to:
  /// **'第 {index} 個特別活動要有名稱，且不能和其他活動重複'**
  String importIssueEventName(int index);

  /// ImportIssueCode.eventColor; source event item position is one-based
  ///
  /// In zh, this message translates to:
  /// **'請為第 {index} 個特別活動選顏色'**
  String importIssueEventColor(int index);

  /// The release that actually booted the running PWA, never the server-latest release. Its opaque release id is shown as the row subtitle.
  ///
  /// In zh, this message translates to:
  /// **'目前版本'**
  String get appRunningVersion;

  /// Store app 設定 row: the store version and build (`1.0.0 (15)`) plus the Shorebird hot fix it runs, so a bug report says which code was running. Same word as the privacy policy 3.8 (修正編號).
  ///
  /// In zh, this message translates to:
  /// **'{version} · 修正 {patch}'**
  String appVersionWithFix(String version, int patch);

  /// Web development build without a generated release manifest; no update or native store claim.
  ///
  /// In zh, this message translates to:
  /// **'開發版本（還沒有發布版本）'**
  String get appVersionDevelopment;

  /// Over the whole store app while it is older than the lowest build the backend allows (platform/app); the user cannot go on without updating.
  ///
  /// In zh, this message translates to:
  /// **'請更新馬大別忙'**
  String get updateRequiredTitle;

  /// No description provided for @updateRequiredBody.
  ///
  /// In zh, this message translates to:
  /// **'這個版本太舊了，更新後才能繼續使用'**
  String get updateRequiredBody;

  /// Opens the app's page in the store it came from.
  ///
  /// In zh, this message translates to:
  /// **'到 {store} 更新'**
  String updateRequiredOpen(String store);

  /// Web app too old to run (platform/app minBuild.web): the full-page notice body
  ///
  /// In zh, this message translates to:
  /// **'這個版本太舊了，重新整理後才能繼續使用'**
  String get updateRequiredWebBody;

  /// Web app too old to run: the button that loads the new version
  ///
  /// In zh, this message translates to:
  /// **'重新整理'**
  String get updateRequiredWebReload;

  /// No description provided for @appUpdateCheck.
  ///
  /// In zh, this message translates to:
  /// **'檢查更新'**
  String get appUpdateCheck;

  /// No description provided for @appUpdateChecking.
  ///
  /// In zh, this message translates to:
  /// **'檢查中…'**
  String get appUpdateChecking;

  /// No description provided for @appUpdateApply.
  ///
  /// In zh, this message translates to:
  /// **'重新整理'**
  String get appUpdateApply;

  /// No description provided for @appUpdateApplying.
  ///
  /// In zh, this message translates to:
  /// **'更新中…'**
  String get appUpdateApplying;

  /// No description provided for @saving.
  ///
  /// In zh, this message translates to:
  /// **'儲存中…'**
  String get saving;

  /// No description provided for @notSaved.
  ///
  /// In zh, this message translates to:
  /// **'尚未儲存'**
  String get notSaved;

  /// Only after an explicit server check confirms the currently running release is latest.
  ///
  /// In zh, this message translates to:
  /// **'已是最新版本'**
  String get appUpdateCurrent;

  /// No description provided for @appUpdateReady.
  ///
  /// In zh, this message translates to:
  /// **'有新版本'**
  String get appUpdateReady;

  /// No description provided for @appUpdateFinishEditing.
  ///
  /// In zh, this message translates to:
  /// **'還有沒儲存的內容，儲存後再更新'**
  String get appUpdateFinishEditing;

  /// No description provided for @appUpdateFinishEditingNote.
  ///
  /// In zh, this message translates to:
  /// **'先儲存正在編輯的內容'**
  String get appUpdateFinishEditingNote;

  /// No description provided for @appUpdateFailed.
  ///
  /// In zh, this message translates to:
  /// **'沒有更新成功，請檢查網路後再試一次'**
  String get appUpdateFailed;

  /// No description provided for @appUpdateScopeChanged.
  ///
  /// In zh, this message translates to:
  /// **'帳號或教會換了，請重新檢查更新'**
  String get appUpdateScopeChanged;

  /// No description provided for @appUpdateCheckFirst.
  ///
  /// In zh, this message translates to:
  /// **'請先檢查更新'**
  String get appUpdateCheckFirst;

  /// No description provided for @rosterShowMore.
  ///
  /// In zh, this message translates to:
  /// **'顯示更多'**
  String get rosterShowMore;

  /// 服事表 tab: shows the saved day before the ones listed, one at a time
  ///
  /// In zh, this message translates to:
  /// **'之前的服事表'**
  String get rosterShowPrevious;

  /// 服事表 tab: in place of rosterShowPrevious once no earlier day is saved
  ///
  /// In zh, this message translates to:
  /// **'沒有之前的服事表了'**
  String get rosterNoEarlier;

  /// No description provided for @pickerGuestNames.
  ///
  /// In zh, this message translates to:
  /// **'臨時排過的人'**
  String get pickerGuestNames;

  /// No description provided for @serviceSettingsSaved.
  ///
  /// In zh, this message translates to:
  /// **'已更新聚會'**
  String get serviceSettingsSaved;

  /// No description provided for @serviceSyncOriginalEvent.
  ///
  /// In zh, this message translates to:
  /// **'原本的特別活動'**
  String get serviceSyncOriginalEvent;

  /// No description provided for @serviceSyncOriginalDuty.
  ///
  /// In zh, this message translates to:
  /// **'原本的服事項目'**
  String get serviceSyncOriginalDuty;

  /// No description provided for @serviceFutureSyncTitle.
  ///
  /// In zh, this message translates to:
  /// **'同步「{from}」為「{to}」'**
  String serviceFutureSyncTitle(String from, String to);

  /// No description provided for @serviceFutureSyncSaved.
  ///
  /// In zh, this message translates to:
  /// **'已同步 {count} 份未來服事表'**
  String serviceFutureSyncSaved(int count);

  /// No description provided for @serviceSyncFutureRosters.
  ///
  /// In zh, this message translates to:
  /// **'同步未來服事表'**
  String get serviceSyncFutureRosters;

  /// No description provided for @rosterFutureChangesNone.
  ///
  /// In zh, this message translates to:
  /// **'沒有需要變更的未來服事表'**
  String get rosterFutureChangesNone;

  /// No description provided for @rosterFutureChangesFooter.
  ///
  /// In zh, this message translates to:
  /// **'只變更明天起已儲存的服事表'**
  String get rosterFutureChangesFooter;

  /// No description provided for @rosterFutureChangesConflict.
  ///
  /// In zh, this message translates to:
  /// **'已有同名項目，請先調整'**
  String get rosterFutureChangesConflict;

  /// No description provided for @rosterApplyFutureChanges.
  ///
  /// In zh, this message translates to:
  /// **'套用變更'**
  String get rosterApplyFutureChanges;

  /// No description provided for @rosterRemoveFutureGuest.
  ///
  /// In zh, this message translates to:
  /// **'之後都不排'**
  String get rosterRemoveFutureGuest;

  /// No description provided for @rosterRemoveFutureGuestTitle.
  ///
  /// In zh, this message translates to:
  /// **'之後的服事表都不排「{name}」'**
  String rosterRemoveFutureGuestTitle(String name);

  /// No description provided for @rosterFutureGuestRemoved.
  ///
  /// In zh, this message translates to:
  /// **'已從 {count} 天的服事表拿掉'**
  String rosterFutureGuestRemoved(int count);

  /// No description provided for @rosterFutureDutyChange.
  ///
  /// In zh, this message translates to:
  /// **'{role}：{before} → {after}'**
  String rosterFutureDutyChange(String role, String before, String after);

  /// No description provided for @rosterFutureEventChange.
  ///
  /// In zh, this message translates to:
  /// **'{before} → {after}'**
  String rosterFutureEventChange(String before, String after);

  /// No description provided for @errConflict.
  ///
  /// In zh, this message translates to:
  /// **'其他同工剛改過，重新整理後再改一次'**
  String get errConflict;

  /// No description provided for @errOfflineReadOnly.
  ///
  /// In zh, this message translates to:
  /// **'離線中，連線後才能儲存'**
  String get errOfflineReadOnly;

  /// No description provided for @errTooManyChanges.
  ///
  /// In zh, this message translates to:
  /// **'一次最多改 500 份服事表，請分成幾次改'**
  String get errTooManyChanges;

  /// No description provided for @errTooManyLedDuties.
  ///
  /// In zh, this message translates to:
  /// **'你負責的項目已達上限，沒辦法再新增'**
  String get errTooManyLedDuties;

  /// No description provided for @errDutyHasLead.
  ///
  /// In zh, this message translates to:
  /// **'這個服事項目已經有負責人了'**
  String get errDutyHasLead;

  /// No description provided for @undoDone.
  ///
  /// In zh, this message translates to:
  /// **'已復原'**
  String get undoDone;

  /// No description provided for @undoFailed.
  ///
  /// In zh, this message translates to:
  /// **'復原失敗，請再試一次'**
  String get undoFailed;

  /// No description provided for @offlineReadOnlyBanner.
  ///
  /// In zh, this message translates to:
  /// **'離線中，顯示上次的資料，連線後才能儲存'**
  String get offlineReadOnlyBanner;

  /// Calendar content shown from a previous read, never presented as fresh
  ///
  /// In zh, this message translates to:
  /// **'顯示上次的資料'**
  String get calendarCached;

  /// Church-time stamp of the last complete read
  ///
  /// In zh, this message translates to:
  /// **'{time} 更新'**
  String calendarReadAt(String time);

  /// No description provided for @calDescription.
  ///
  /// In zh, this message translates to:
  /// **'活動說明'**
  String get calDescription;

  /// No description provided for @calDuplicate.
  ///
  /// In zh, this message translates to:
  /// **'複製活動'**
  String get calDuplicate;

  /// Header over the past events like the name being typed in a new event's form; one tapped fills the form
  ///
  /// In zh, this message translates to:
  /// **'過去的活動'**
  String get calPastEvents;

  /// No description provided for @homeUpcomingEvents.
  ///
  /// In zh, this message translates to:
  /// **'近期活動'**
  String get homeUpcomingEvents;

  /// Right of 我接下來的服事 on 首頁, when there are more than five: opens 全部服事
  ///
  /// In zh, this message translates to:
  /// **'查看全部'**
  String get homeServicesViewAll;

  /// The page 查看全部 opens: every service of mine from today, by month
  ///
  /// In zh, this message translates to:
  /// **'全部服事'**
  String get allServicesTitle;

  /// No description provided for @linkErrNotToday.
  ///
  /// In zh, this message translates to:
  /// **'來源還沒有今天的內容'**
  String get linkErrNotToday;

  /// No description provided for @linkSourceToday.
  ///
  /// In zh, this message translates to:
  /// **'今天的內容沒有更新：{reason}'**
  String linkSourceToday(String reason);

  /// No description provided for @linkSourceRetry.
  ///
  /// In zh, this message translates to:
  /// **'立即更新'**
  String get linkSourceRetry;

  /// Between items in a list of names or roles.
  ///
  /// In zh, this message translates to:
  /// **'、'**
  String get listSeparator;

  /// Between stretches of days in one line, when the items within each use listSeparator.
  ///
  /// In zh, this message translates to:
  /// **'；'**
  String get listStretchSeparator;

  /// A label and what it says, as in a notification shown in the app.
  ///
  /// In zh, this message translates to:
  /// **'{label}：{value}'**
  String labelValue(String label, String value);

  /// The signed-in member in the member list.
  ///
  /// In zh, this message translates to:
  /// **'{name}（你）'**
  String nameIsYou(String name);

  /// Between church names in deleteAccountLastAdmin, inside its quotes.
  ///
  /// In zh, this message translates to:
  /// **'〉〈'**
  String get churchListSeparator;

  /// A calendar day and its events, read by screen readers.
  ///
  /// In zh, this message translates to:
  /// **'{day}，{events}'**
  String dayWithEvents(String day, String events);

  /// Between short facts on one line, such as a status and a count.
  ///
  /// In zh, this message translates to:
  /// **' · '**
  String get dotSeparator;

  /// A church's status (active, suspended, deleted) in the platform console.
  ///
  /// In zh, this message translates to:
  /// **'狀態'**
  String get churchStatus;

  /// The church's time zone, in church settings.
  ///
  /// In zh, this message translates to:
  /// **'時區'**
  String get timeZone;

  /// No description provided for @timeZoneChangeTitle.
  ///
  /// In zh, this message translates to:
  /// **'改成{city}時間？'**
  String timeZoneChangeTitle(String city);

  /// No description provided for @timeZoneChangeBody.
  ///
  /// In zh, this message translates to:
  /// **'活動時間會照新時區顯示，服事表的日期不變'**
  String get timeZoneChangeBody;

  /// Confirms changing the church's time zone.
  ///
  /// In zh, this message translates to:
  /// **'改成{city}時間'**
  String timeZoneChange(String city);

  /// Under times, when the phone is in another time zone than the church.
  ///
  /// In zh, this message translates to:
  /// **'教會當地時間（{city}）'**
  String churchLocalTime(String city);

  /// Under the calendar list, when the picked Google calendar's time zone is not the church's.
  ///
  /// In zh, this message translates to:
  /// **'這本日曆的時區是{zone}，跟教會的時區（{city}）不同。行事曆的時間照教會的時區顯示。'**
  String calendarTimeZoneDiffers(String zone, String city);

  /// No description provided for @cityAuckland.
  ///
  /// In zh, this message translates to:
  /// **'奧克蘭'**
  String get cityAuckland;

  /// No description provided for @citySydney.
  ///
  /// In zh, this message translates to:
  /// **'雪梨'**
  String get citySydney;

  /// No description provided for @cityMelbourne.
  ///
  /// In zh, this message translates to:
  /// **'墨爾本'**
  String get cityMelbourne;

  /// No description provided for @cityTokyo.
  ///
  /// In zh, this message translates to:
  /// **'東京'**
  String get cityTokyo;

  /// No description provided for @citySeoul.
  ///
  /// In zh, this message translates to:
  /// **'首爾'**
  String get citySeoul;

  /// No description provided for @cityTaipei.
  ///
  /// In zh, this message translates to:
  /// **'台北'**
  String get cityTaipei;

  /// No description provided for @cityHongKong.
  ///
  /// In zh, this message translates to:
  /// **'香港'**
  String get cityHongKong;

  /// No description provided for @citySingapore.
  ///
  /// In zh, this message translates to:
  /// **'新加坡'**
  String get citySingapore;

  /// No description provided for @cityKualaLumpur.
  ///
  /// In zh, this message translates to:
  /// **'吉隆坡'**
  String get cityKualaLumpur;

  /// No description provided for @cityLondon.
  ///
  /// In zh, this message translates to:
  /// **'倫敦'**
  String get cityLondon;

  /// No description provided for @cityToronto.
  ///
  /// In zh, this message translates to:
  /// **'多倫多'**
  String get cityToronto;

  /// No description provided for @cityNewYork.
  ///
  /// In zh, this message translates to:
  /// **'紐約'**
  String get cityNewYork;

  /// No description provided for @cityChicago.
  ///
  /// In zh, this message translates to:
  /// **'芝加哥'**
  String get cityChicago;

  /// No description provided for @cityDenver.
  ///
  /// In zh, this message translates to:
  /// **'丹佛'**
  String get cityDenver;

  /// No description provided for @cityVancouver.
  ///
  /// In zh, this message translates to:
  /// **'溫哥華'**
  String get cityVancouver;

  /// No description provided for @cityLosAngeles.
  ///
  /// In zh, this message translates to:
  /// **'洛杉磯'**
  String get cityLosAngeles;

  /// No description provided for @cityBrisbane.
  ///
  /// In zh, this message translates to:
  /// **'布里斯本'**
  String get cityBrisbane;

  /// No description provided for @cityBangkok.
  ///
  /// In zh, this message translates to:
  /// **'曼谷'**
  String get cityBangkok;

  /// No description provided for @cityJakarta.
  ///
  /// In zh, this message translates to:
  /// **'雅加達'**
  String get cityJakarta;

  /// No description provided for @cityBerlin.
  ///
  /// In zh, this message translates to:
  /// **'柏林'**
  String get cityBerlin;

  /// No description provided for @cityParis.
  ///
  /// In zh, this message translates to:
  /// **'巴黎'**
  String get cityParis;

  /// No description provided for @cityPhoenix.
  ///
  /// In zh, this message translates to:
  /// **'鳳凰城'**
  String get cityPhoenix;

  /// No description provided for @cityHonolulu.
  ///
  /// In zh, this message translates to:
  /// **'檀香山'**
  String get cityHonolulu;

  /// No description provided for @cityGuam.
  ///
  /// In zh, this message translates to:
  /// **'關島'**
  String get cityGuam;

  /// No description provided for @cityBeijing.
  ///
  /// In zh, this message translates to:
  /// **'北京'**
  String get cityBeijing;

  /// No description provided for @cityManila.
  ///
  /// In zh, this message translates to:
  /// **'馬尼拉'**
  String get cityManila;

  /// No description provided for @cityPerth.
  ///
  /// In zh, this message translates to:
  /// **'伯斯'**
  String get cityPerth;

  /// No description provided for @citySaoPaulo.
  ///
  /// In zh, this message translates to:
  /// **'聖保羅'**
  String get citySaoPaulo;

  /// No description provided for @cityRome.
  ///
  /// In zh, this message translates to:
  /// **'羅馬'**
  String get cityRome;

  /// No description provided for @cityMadrid.
  ///
  /// In zh, this message translates to:
  /// **'馬德里'**
  String get cityMadrid;

  /// No description provided for @cityLisbon.
  ///
  /// In zh, this message translates to:
  /// **'里斯本'**
  String get cityLisbon;

  /// No description provided for @cityBuenosAires.
  ///
  /// In zh, this message translates to:
  /// **'布宜諾斯艾利斯'**
  String get cityBuenosAires;

  /// No description provided for @signInMethods.
  ///
  /// In zh, this message translates to:
  /// **'登入方式'**
  String get signInMethods;

  /// No description provided for @signInMethodPassword.
  ///
  /// In zh, this message translates to:
  /// **'電子郵件與密碼'**
  String get signInMethodPassword;

  /// No description provided for @linkGoogle.
  ///
  /// In zh, this message translates to:
  /// **'連結 Google 帳號'**
  String get linkGoogle;

  /// No description provided for @linkedGoogle.
  ///
  /// In zh, this message translates to:
  /// **'已連結 Google 帳號'**
  String get linkedGoogle;

  /// No description provided for @linkApple.
  ///
  /// In zh, this message translates to:
  /// **'連結 Apple 帳號'**
  String get linkApple;

  /// No description provided for @linkedApple.
  ///
  /// In zh, this message translates to:
  /// **'已連結 Apple 帳號'**
  String get linkedApple;

  /// No description provided for @unlink.
  ///
  /// In zh, this message translates to:
  /// **'解除連結'**
  String get unlink;

  /// Confirming unlinking a sign-in method. method is Google, Apple, or the email-and-password one
  ///
  /// In zh, this message translates to:
  /// **'解除連結 {method}？'**
  String unlinkTitle(String method);

  /// No description provided for @unlinkBody.
  ///
  /// In zh, this message translates to:
  /// **'之後就不能用 {email} 登入這個帳號'**
  String unlinkBody(String email);

  /// Linking a Google or Apple account that already has an account of its own
  ///
  /// In zh, this message translates to:
  /// **'這個帳號已經註冊過馬大別忙。要連結，請先用它登入並刪除帳號。'**
  String get errCredentialInUse;

  /// No description provided for @onlineRefundHeader.
  ///
  /// In zh, this message translates to:
  /// **'線上支持退款'**
  String get onlineRefundHeader;

  /// No description provided for @onlineRefundFooter.
  ///
  /// In zh, this message translates to:
  /// **'在綠界後台退款後，填這筆的特店訂單編號，就會從雲端費用進度扣回'**
  String get onlineRefundFooter;

  /// No description provided for @onlineRefundAdd.
  ///
  /// In zh, this message translates to:
  /// **'扣回一筆退款'**
  String get onlineRefundAdd;

  /// ECPay's 特店訂單編號 (MerchantTradeNo), as its back office calls it
  ///
  /// In zh, this message translates to:
  /// **'特店訂單編號'**
  String get onlineRefundOrderNo;

  /// No description provided for @onlineRefundApply.
  ///
  /// In zh, this message translates to:
  /// **'從進度扣回'**
  String get onlineRefundApply;

  /// Toast after the operator takes a refunded online payment off the server costs
  ///
  /// In zh, this message translates to:
  /// **'已從 {month} 扣回 {amount}'**
  String onlineRefunded(String month, String amount);

  /// No description provided for @onlineRefundNotFound.
  ///
  /// In zh, this message translates to:
  /// **'找不到這筆線上支持，請確認特店訂單編號'**
  String get onlineRefundNotFound;

  /// No description provided for @photoAiTitle.
  ///
  /// In zh, this message translates to:
  /// **'用 AI 辨識服事表'**
  String get photoAiTitle;

  /// Asked once per account before the first photo recognition (App Store 5.1.2(i)): what goes to which AI
  ///
  /// In zh, this message translates to:
  /// **'服事表和同工名單會送到 Google 的 Gemini，辨識成服事表。Google 不會拿這些內容訓練 AI。'**
  String get photoAiBody;

  /// No description provided for @photoAiAgree.
  ///
  /// In zh, this message translates to:
  /// **'同意並繼續'**
  String get photoAiAgree;

  /// The operator entered a refunded online payment a second time
  ///
  /// In zh, this message translates to:
  /// **'這筆已經從 {month} 扣回過了'**
  String onlineRefundAlready(String month);

  /// 身分 #85, in the list to pick from, and the row on a 小組's page naming its one 小組長
  ///
  /// In zh, this message translates to:
  /// **'小組長'**
  String get identitySmallGroupLead;

  /// A 小組's leader, e.g. 喜樂小組 小組長
  ///
  /// In zh, this message translates to:
  /// **'{group} 小組長'**
  String identitySmallGroupLeadOf(String group);

  /// What a 小組長 may do, in one sentence
  ///
  /// In zh, this message translates to:
  /// **'管{group}的活動、回報人數，加入和移出它的同工'**
  String canSmallGroupLead(String group);

  /// Section on a service's page: its 小組 (#85); on a member's page, the row whose menu ticks theirs
  ///
  /// In zh, this message translates to:
  /// **'小組'**
  String get smallGroups;

  /// Row and dialog title: open a 小組 in this service
  ///
  /// In zh, this message translates to:
  /// **'新增小組'**
  String get addSmallGroup;

  /// A 小組's name: row, field hint
  ///
  /// In zh, this message translates to:
  /// **'小組名稱'**
  String get smallGroupName;

  /// Header over a small group's name and 小組長: the service it is part of
  ///
  /// In zh, this message translates to:
  /// **'{service}的小組'**
  String smallGroupOfService(String service);

  /// Row and sheet title on a 小組's page: when it meets, for 人數統計
  ///
  /// In zh, this message translates to:
  /// **'聚會時間'**
  String get smallGroupMeets;

  /// When a 小組 meets, not set yet
  ///
  /// In zh, this message translates to:
  /// **'未設定'**
  String get meetsNotSet;

  /// A 小組 meeting every week; weekday is weekday1–7's, or a service's days (週三、週日, 週一到週五)
  ///
  /// In zh, this message translates to:
  /// **'每{weekday}'**
  String meetsWeekly(String weekday);

  /// A 小組 meeting every other week; weekday is weekday1–7's
  ///
  /// In zh, this message translates to:
  /// **'隔{weekday}'**
  String meetsBiweekly(String weekday);

  /// Segment: a 小組 meets every week
  ///
  /// In zh, this message translates to:
  /// **'每週'**
  String get meetsEveryWeek;

  /// Segment: a 小組 meets every other week
  ///
  /// In zh, this message translates to:
  /// **'隔週'**
  String get meetsEveryOtherWeek;

  /// 聚會時間: those weeks of each month (第 1、3 個週五)
  ///
  /// In zh, this message translates to:
  /// **'每月'**
  String get meetsEveryMonth;

  /// Meeting on those weeks of each month; weeks is a list like 1、3
  ///
  /// In zh, this message translates to:
  /// **'每月第 {weeks} 個{weekday}'**
  String meetsMonthly(String weeks, String weekday);

  /// A row to tick: that week of each month
  ///
  /// In zh, this message translates to:
  /// **'第 {n} 個{weekday}'**
  String meetsWeekOfMonth(int n, String weekday);

  /// Header in a service's 聚會時間 sheet, every other week: which of its next two days it starts from
  ///
  /// In zh, this message translates to:
  /// **'從哪一週開始'**
  String get serviceStartWeek;

  /// Beside a day in this calendar week
  ///
  /// In zh, this message translates to:
  /// **'這週'**
  String get thisWeek;

  /// Beside a day in next calendar week
  ///
  /// In zh, this message translates to:
  /// **'下週'**
  String get nextWeek;

  /// Beside a day two calendar weeks ahead
  ///
  /// In zh, this message translates to:
  /// **'下下週'**
  String get weekAfterNext;

  /// Row for a 小組 meeting every other week: the next day it meets; tapping moves it a week
  ///
  /// In zh, this message translates to:
  /// **'下次聚會'**
  String get nextMeeting;

  /// Row and sheet header on a 小組's page
  ///
  /// In zh, this message translates to:
  /// **'指派小組長'**
  String get assignSmallGroupLead;

  /// Value of a 小組's 小組長 row while it has none
  ///
  /// In zh, this message translates to:
  /// **'未指派'**
  String get smallGroupLeadUnassigned;

  /// Destructive row and dialog action on a 小組's page
  ///
  /// In zh, this message translates to:
  /// **'刪除小組'**
  String get deleteSmallGroup;

  /// Dialog title before deleting a 小組
  ///
  /// In zh, this message translates to:
  /// **'刪除「{name}」？'**
  String deleteSmallGroupTitle(String name);

  /// Toast after deleting a 小組
  ///
  /// In zh, this message translates to:
  /// **'已刪除「{name}」'**
  String smallGroupDeleted(String name);

  /// Row in 設定 for admins and 行政, its page, and the switch on it turning 人數統計 on for the church (#85, #93)
  ///
  /// In zh, this message translates to:
  /// **'人數統計'**
  String get attendance;

  /// Under the 人數統計 switch: what it does
  ///
  /// In zh, this message translates to:
  /// **'聚會當天 21:00 提醒填人數的人'**
  String get attendanceSub;

  /// Section on a service's or 小組's page: how many came to each meeting
  ///
  /// In zh, this message translates to:
  /// **'聚會人數'**
  String get attendanceHeader;

  /// How many came to one meeting
  ///
  /// In zh, this message translates to:
  /// **'{count} 人'**
  String attendanceCount(int count);

  /// A meeting whose 人數 nobody filled in: never shown as 0
  ///
  /// In zh, this message translates to:
  /// **'未填'**
  String get attendanceMissing;

  /// A meeting marked 這次沒聚會
  ///
  /// In zh, this message translates to:
  /// **'沒聚會'**
  String get attendanceNone;

  /// Home card header and the sheet's title
  ///
  /// In zh, this message translates to:
  /// **'填寫人數'**
  String get attendanceFill;

  /// Number field in the fill-in sheet
  ///
  /// In zh, this message translates to:
  /// **'人數'**
  String get attendanceCountField;

  /// Optional note field in the fill-in sheet
  ///
  /// In zh, this message translates to:
  /// **'備註'**
  String get attendanceNote;

  /// Optional number field in the fill-in sheet: how many of those who came were new (only a number, no names)
  ///
  /// In zh, this message translates to:
  /// **'新朋友'**
  String get attendanceNewcomersField;

  /// Optional number field in the fill-in sheet: how many of those who came made a decision of faith, 決志
  ///
  /// In zh, this message translates to:
  /// **'決志'**
  String get attendanceDecisionsField;

  /// On a meeting's row, after the date: how many were new
  ///
  /// In zh, this message translates to:
  /// **'新朋友 {count}'**
  String attendanceNewcomers(int count);

  /// On a meeting's row, after the date: how many made a decision of faith
  ///
  /// In zh, this message translates to:
  /// **'決志 {count}'**
  String attendanceDecisions(int count);

  /// Error under 新朋友 or 決志 when it is more than the count
  ///
  /// In zh, this message translates to:
  /// **'不能多於人數'**
  String get attendanceExtrasOver;

  /// A meeting not filled in whose 人數統計 asks the 服事項目 and nobody is on them that day (replaces 未填); duties is their names, joined
  ///
  /// In zh, this message translates to:
  /// **'這天沒排{duties}'**
  String attendanceNoDuty(String duties);

  /// Button in the fill-in sheet: no meeting this time
  ///
  /// In zh, this message translates to:
  /// **'這次沒聚會'**
  String get attendanceNoMeeting;

  /// The 人數 section with no meetings yet
  ///
  /// In zh, this message translates to:
  /// **'還沒有要填的聚會'**
  String get attendanceNoDays;

  /// A 小組 with nothing to fill in because its 聚會時間 is not set
  ///
  /// In zh, this message translates to:
  /// **'還沒設聚會時間'**
  String get attendanceNoMeets;

  /// Row under a group's 人數: pick any past day to fill in its 人數
  ///
  /// In zh, this message translates to:
  /// **'填寫其他日期'**
  String get attendanceOtherDay;

  /// Value of the 人數統計 row in 設定 while it is off
  ///
  /// In zh, this message translates to:
  /// **'未開啟'**
  String get attendanceOff;

  /// The button on an 未填 row of 人數統計, 奉獻統計 and their cards on 首頁
  ///
  /// In zh, this message translates to:
  /// **'填寫'**
  String get fill;

  /// 人數統計 or 奉獻統計 just turned on, with nothing to list yet
  ///
  /// In zh, this message translates to:
  /// **'聚會當天才會列在這裡'**
  String get attendanceListedOnDay;

  /// In place of 提醒 when nobody reports any of the unfilled meetings
  ///
  /// In zh, this message translates to:
  /// **'設定負責回報'**
  String get attendanceSetFillers;

  /// Header of 人數總覽: how many groups have not filled in their latest meeting
  ///
  /// In zh, this message translates to:
  /// **'還有 {count} 個未填'**
  String attendanceOverviewMissing(int count);

  /// Header of 人數總覽 when every group has filled in
  ///
  /// In zh, this message translates to:
  /// **'都填好了'**
  String get attendanceOverviewDone;

  /// Value of the 人數統計 row on 首頁 for admins and 行政 when nothing is 未填 but a meeting today still is to fill in
  ///
  /// In zh, this message translates to:
  /// **'今天的還沒填'**
  String get attendanceTodayWaiting;

  /// Button beside 還有 N 個未填 on 人數總覽: pushes whoever fills in each 未填
  ///
  /// In zh, this message translates to:
  /// **'提醒'**
  String get attendanceRemind;

  /// Text button at the top right of 人數統計: shares every meeting it lists as a CSV Excel opens
  ///
  /// In zh, this message translates to:
  /// **'匯出'**
  String get attendanceExport;

  /// The exported attendance's file name; Excel opens it
  ///
  /// In zh, this message translates to:
  /// **'聚會人數.csv'**
  String get attendanceCsvFile;

  /// Column of the exported attendance: the service, 小組 or 其他聚會
  ///
  /// In zh, this message translates to:
  /// **'聚會'**
  String get attendanceCsvGroup;

  /// Column of the exported attendance: how many came, or 沒聚會, 未填, 和○○一起
  ///
  /// In zh, this message translates to:
  /// **'人數'**
  String get attendanceCsvCount;

  /// Column of the exported attendance: the note filled in with it
  ///
  /// In zh, this message translates to:
  /// **'備註'**
  String get attendanceCsvNote;

  /// Text button at the top right of the 服事表 tab, for whoever does not arrange the service shown: its days as a table, read-only
  ///
  /// In zh, this message translates to:
  /// **'表格'**
  String get rosterTable;

  /// 安排服事's ⋯ menu, for one who arranges only some duties: every duty's days as a table, read-only
  ///
  /// In zh, this message translates to:
  /// **'看整張服事表'**
  String get planWholeTable;

  /// 安排服事's ⋯ menu item, and the title of the sheet it opens: in the months picked, how many days each person serves across every service and event, most first
  ///
  /// In zh, this message translates to:
  /// **'排了幾次'**
  String get serveCountsTitle;

  /// The last choice on serveCountsTitle: the three months together. to is the last month's short name (3月, Mar); from the first's, without what follows the number where the name is a number (1, not 1月), so 1–3月 but Jan–Mar
  ///
  /// In zh, this message translates to:
  /// **'{from}–{to}'**
  String serveCountsMonths(String from, String to);

  /// Header over the list on serveCountsTitle: the counts take in every service and event
  ///
  /// In zh, this message translates to:
  /// **'所有聚會和活動'**
  String get serveCountsAll;

  /// On serveCountsTitle, after a name: how many days they serve in the months picked
  ///
  /// In zh, this message translates to:
  /// **'{days} 天'**
  String serveCountsDays(int days);

  /// Under a name on serveCountsTitle: they serve this many weeks in a row (4 or more)
  ///
  /// In zh, this message translates to:
  /// **'連續 {weeks} 週'**
  String serveCountsWeeks(int weeks);

  /// Under a name on serveCountsTitle: how many duties they hold, and on how many days two of them (more is true when some day has three or more). A fact, not a warning: 會前禱告 and 奉獻教導 are often one person's
  ///
  /// In zh, this message translates to:
  /// **'{more, select, true{{duties} 項，有 {days} 天排兩項以上} other{{duties} 項，有 {days} 天排兩項}}'**
  String serveCountsTwice(int duties, int days, String more);

  /// Under a name on serveCountsTitle with both: serveCountsWeeks, then serveCountsTwice
  ///
  /// In zh, this message translates to:
  /// **'{weeks}，{twice}'**
  String serveCountsBoth(String weeks, String twice);

  /// serveCountsTitle when nobody serves in the months picked
  ///
  /// In zh, this message translates to:
  /// **'還沒有人排'**
  String get serveCountsNone;

  /// Toast after 提醒
  ///
  /// In zh, this message translates to:
  /// **'已提醒'**
  String get attendanceRemindSent;

  /// Toast after 提醒 when the groups named have no 負責人 or 小組長 to remind
  ///
  /// In zh, this message translates to:
  /// **'{names}沒有人能收到提醒'**
  String attendanceRemindNobody(String names);

  /// Toast after 提醒 when none of the groups on 人數總覽 is theirs to ask for
  ///
  /// In zh, this message translates to:
  /// **'沒有人能收到提醒'**
  String get attendanceRemindNoOne;

  /// Toast after 提醒 on 人數總覽 when some were reminded but the groups named have nobody to remind
  ///
  /// In zh, this message translates to:
  /// **'已提醒\n{names}沒有人能收到提醒'**
  String attendanceRemindSomeNobody(String names);

  /// Screen-reader label of the ⓘ on a 人數總覽 row, to the group's 人數 page where 負責回報 is set
  ///
  /// In zh, this message translates to:
  /// **'{name}回報設定'**
  String attendanceInfoLabel(String name);

  /// Button on the toast after 提醒 when a group has nobody to remind: opens its 人數 page to set 負責回報
  ///
  /// In zh, this message translates to:
  /// **'設定'**
  String get attendanceRemindSetup;

  /// Section in the fill-in sheet of a 小組 (#93): the others it met with this time
  ///
  /// In zh, this message translates to:
  /// **'和其他小組一起'**
  String get attendanceTogether;

  /// A 小組's meeting held with another one, whose 人數 they are; or, on that one, the others
  ///
  /// In zh, this message translates to:
  /// **'和{name}一起'**
  String attendanceWith(String name);

  /// A group's own 人數 page (#95), and the row in 填寫人數 opening it
  ///
  /// In zh, this message translates to:
  /// **'{name}的聚會人數'**
  String attendanceOf(String name);

  /// A group's 人數 page: who reports its 人數 and is reminded (負責回報); its leads are ticked at first and can be taken off
  ///
  /// In zh, this message translates to:
  /// **'負責回報'**
  String get attendanceFillers;

  /// A 事工's page, with 人數統計 on: who fills in its 人數 (its 負責人 and 負責回報), opening its 人數 page (#74)
  ///
  /// In zh, this message translates to:
  /// **'誰回報人數'**
  String get ministryAttendanceFillers;

  /// Groups only for their 人數, like 禱告會 or 長者共餐, with no roster
  ///
  /// In zh, this message translates to:
  /// **'其他聚會'**
  String get gatherings;

  /// No description provided for @addGathering.
  ///
  /// In zh, this message translates to:
  /// **'新增其他聚會'**
  String get addGathering;

  /// A 其他聚會's name
  ///
  /// In zh, this message translates to:
  /// **'名稱'**
  String get gatheringName;

  /// No description provided for @deleteGathering.
  ///
  /// In zh, this message translates to:
  /// **'刪除這個聚會'**
  String get deleteGathering;

  /// Toast after deleting a 其他聚會, with undo
  ///
  /// In zh, this message translates to:
  /// **'已刪除「{name}」'**
  String gatheringDeleted(String name);

  /// Button on 人數總覽 (#95): the week before
  ///
  /// In zh, this message translates to:
  /// **'上一週'**
  String get attendancePrevWeek;

  /// Button on 人數總覽 (#95): the week after
  ///
  /// In zh, this message translates to:
  /// **'下一週'**
  String get attendanceNextWeek;

  /// 提醒 on 人數總覽 again the same day
  ///
  /// In zh, this message translates to:
  /// **'今天已經提醒過了'**
  String get errRemindedToday;

  /// 找一位同工代: the one picked marked that day as one they cannot serve
  ///
  /// In zh, this message translates to:
  /// **'對方那天不能服事，請找別人'**
  String get errCoverAway;

  /// A 小組 picked in 和其他小組一起 already has that day's 人數
  ///
  /// In zh, this message translates to:
  /// **'選的小組那天已經填了人數'**
  String get errTogetherFilled;

  /// Notification switch (#85)
  ///
  /// In zh, this message translates to:
  /// **'人數統計提醒'**
  String get notifAttendance;

  /// Under the 人數統計提醒 switch
  ///
  /// In zh, this message translates to:
  /// **'聚會當天和隔天 21:00 還沒人填時'**
  String get notifAttendanceSub;

  /// Church URL page for a non-member when the church takes requests to join (#88)
  ///
  /// In zh, this message translates to:
  /// **'申請後，管理員允許就會加入'**
  String get churchEntryCanAsk;

  /// No description provided for @askToJoin.
  ///
  /// In zh, this message translates to:
  /// **'申請加入'**
  String get askToJoin;

  /// No description provided for @askToJoinTitle.
  ///
  /// In zh, this message translates to:
  /// **'申請加入〈{church}〉'**
  String askToJoinTitle(String church);

  /// No description provided for @joinNoteLabel.
  ///
  /// In zh, this message translates to:
  /// **'想跟管理員說的話（選填）'**
  String get joinNoteLabel;

  /// No description provided for @joinNoteHint.
  ///
  /// In zh, this message translates to:
  /// **'例如：我是敬拜團的小明'**
  String get joinNoteHint;

  /// No description provided for @joinRequestSent.
  ///
  /// In zh, this message translates to:
  /// **'已送出申請'**
  String get joinRequestSent;

  /// No description provided for @joinRequestPending.
  ///
  /// In zh, this message translates to:
  /// **'已送出申請，管理員允許後就會加入'**
  String get joinRequestPending;

  /// No description provided for @welcomeAskedToJoin.
  ///
  /// In zh, this message translates to:
  /// **'已申請加入〈{church}〉，等管理員允許'**
  String welcomeAskedToJoin(String church);

  /// No description provided for @withdrawJoinRequest.
  ///
  /// In zh, this message translates to:
  /// **'取消申請'**
  String get withdrawJoinRequest;

  /// No description provided for @joinRequestWithdrawn.
  ///
  /// In zh, this message translates to:
  /// **'已取消申請'**
  String get joinRequestWithdrawn;

  /// No description provided for @joinRequestRejected.
  ///
  /// In zh, this message translates to:
  /// **'這次申請沒有通過，請直接聯絡教會'**
  String get joinRequestRejected;

  /// No description provided for @askAgain.
  ///
  /// In zh, this message translates to:
  /// **'再申請一次'**
  String get askAgain;

  /// No description provided for @joinVerifyFirst.
  ///
  /// In zh, this message translates to:
  /// **'驗證電子郵件後才能申請加入'**
  String get joinVerifyFirst;

  /// No description provided for @joinRequestsCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 位申請加入'**
  String joinRequestsCount(int count);

  /// No description provided for @joinRequestAskedOn.
  ///
  /// In zh, this message translates to:
  /// **'{date} 申請'**
  String joinRequestAskedOn(String date);

  /// No description provided for @allowJoin.
  ///
  /// In zh, this message translates to:
  /// **'允許'**
  String get allowJoin;

  /// No description provided for @declineJoin.
  ///
  /// In zh, this message translates to:
  /// **'拒絕'**
  String get declineJoin;

  /// No description provided for @allowJoinLabel.
  ///
  /// In zh, this message translates to:
  /// **'允許{name}加入'**
  String allowJoinLabel(String name);

  /// No description provided for @declineJoinLabel.
  ///
  /// In zh, this message translates to:
  /// **'拒絕{name}的申請'**
  String declineJoinLabel(String name);

  /// No description provided for @joinAllowedToast.
  ///
  /// In zh, this message translates to:
  /// **'{name}加入了'**
  String joinAllowedToast(String name);

  /// No description provided for @joinDeclinedToast.
  ///
  /// In zh, this message translates to:
  /// **'已拒絕{name}的申請'**
  String joinDeclinedToast(String name);

  /// No description provided for @errRequestsClosed.
  ///
  /// In zh, this message translates to:
  /// **'這間教會沒有開放申請加入，請向管理員要邀請連結'**
  String get errRequestsClosed;

  /// No description provided for @errRequestGone.
  ///
  /// In zh, this message translates to:
  /// **'這個申請已經取消或過期了'**
  String get errRequestGone;

  /// No description provided for @takesJoinRequests.
  ///
  /// In zh, this message translates to:
  /// **'開放申請加入'**
  String get takesJoinRequests;

  /// No description provided for @takesJoinRequestsFooter.
  ///
  /// In zh, this message translates to:
  /// **'拿到這個連結的人可以申請，管理員允許後加入'**
  String get takesJoinRequestsFooter;

  /// Row on 邀請, while 開放申請加入 is on: the church URL, from which anyone may ask to join (申請加入); tapped, share or copy it
  ///
  /// In zh, this message translates to:
  /// **'申請加入的連結'**
  String get joinRequestLink;

  /// Toast once the link to ask to join is copied
  ///
  /// In zh, this message translates to:
  /// **'已複製連結'**
  String get joinRequestLinkCopied;

  /// Notification switch (#88)
  ///
  /// In zh, this message translates to:
  /// **'申請加入'**
  String get notifJoinRequest;

  /// No description provided for @notifJoinRequestSub.
  ///
  /// In zh, this message translates to:
  /// **'有人申請加入教會時'**
  String get notifJoinRequestSub;

  /// 通知列表 is empty (#89)
  ///
  /// In zh, this message translates to:
  /// **'最近 30 天沒有通知'**
  String get notifListEmpty;

  /// No description provided for @notifRead.
  ///
  /// In zh, this message translates to:
  /// **'已讀'**
  String get notifRead;

  /// No description provided for @notifMarkAllRead.
  ///
  /// In zh, this message translates to:
  /// **'全部標示為已讀'**
  String get notifMarkAllRead;

  /// No description provided for @notifDeleteAll.
  ///
  /// In zh, this message translates to:
  /// **'全部刪除'**
  String get notifDeleteAll;

  /// No description provided for @notifSettings.
  ///
  /// In zh, this message translates to:
  /// **'通知設定'**
  String get notifSettings;

  /// No description provided for @notifUnread.
  ///
  /// In zh, this message translates to:
  /// **'未讀'**
  String get notifUnread;

  /// The bell on 首頁 with its dot, for screen readers
  ///
  /// In zh, this message translates to:
  /// **'通知，有未讀的'**
  String get notifUnreadLabel;

  /// No description provided for @notifJustNow.
  ///
  /// In zh, this message translates to:
  /// **'剛剛'**
  String get notifJustNow;

  /// No description provided for @notifMinutesAgo.
  ///
  /// In zh, this message translates to:
  /// **'{count} 分鐘前'**
  String notifMinutesAgo(int count);

  /// No description provided for @notifHoursAgo.
  ///
  /// In zh, this message translates to:
  /// **'{count} 小時前'**
  String notifHoursAgo(int count);

  /// No description provided for @planWeeksAction.
  ///
  /// In zh, this message translates to:
  /// **'安排服事'**
  String get planWeeksAction;

  /// No description provided for @planWeeksTitle.
  ///
  /// In zh, this message translates to:
  /// **'安排服事'**
  String get planWeeksTitle;

  /// Above the one duty's list in 安排服事: shows the month before, gone by, only to look at
  ///
  /// In zh, this message translates to:
  /// **'顯示上個月'**
  String get planShowPreviousMonth;

  /// 安排服事's title when the only duty it arranges is [duty]: the table then has no row of duty names
  ///
  /// In zh, this message translates to:
  /// **'安排{duty}'**
  String planWeeksTitleOne(String duty);

  /// Asked from 安排服事's ⋯ 「通知 N 位同工」 (planNotifyAction), the names under it, when [count] people put on or taken off there are not told yet; the answers are cancel and planNotifyNow
  ///
  /// In zh, this message translates to:
  /// **'通知 {count} 位同工？'**
  String planNotifyAsk(int count);

  /// In the planNotifyAsk box, over the names of those of the people about to be told whose notifications are off; how many of them
  ///
  /// In zh, this message translates to:
  /// **'{count} 位未開啟通知'**
  String planNotifyOff(int count);

  /// No description provided for @planNotifyNow.
  ///
  /// In zh, this message translates to:
  /// **'通知'**
  String get planNotifyNow;

  /// 安排服事: the action on 完成's 已儲存 toast, and the ⋯ menu's first item, while [count] people put on or taken off are not told yet; the menu's asks planNotifyAsk first
  ///
  /// In zh, this message translates to:
  /// **'通知 {count} 位同工'**
  String planNotifyAction(int count);

  /// 安排服事: the tooltip of the 復原 button beside the back button, with its keyboard shortcut ([shortcut]: ⌘Z on Apple, Ctrl+Z elsewhere); read out as just 復原
  ///
  /// In zh, this message translates to:
  /// **'復原（{shortcut}）'**
  String planUndoTip(String shortcut);

  /// No description provided for @planNotified.
  ///
  /// In zh, this message translates to:
  /// **'已通知 {count} 位同工'**
  String planNotified(int count);

  /// No description provided for @planNotifiedLater.
  ///
  /// In zh, this message translates to:
  /// **'早上 7 點會通知 {count} 位同工'**
  String planNotifiedLater(int count);

  /// No description provided for @planOpenDay.
  ///
  /// In zh, this message translates to:
  /// **'開啟 {day}'**
  String planOpenDay(String day);

  /// In the picker, under a name: the other services and events this month they serve at, any duty anywhere in the church; the one being arranged not counted
  ///
  /// In zh, this message translates to:
  /// **'這個月另有 {count} 次服事'**
  String pickerMonthCount(int count);

  /// In the picker, under a name, after 這個月另有 N 次: they served at this 聚會 every one of the weeks before the day, this many (4 or more) running
  ///
  /// In zh, this message translates to:
  /// **'前 {count} 週都有服事'**
  String pickerWeeksRunning(int count);

  /// 安排服事's picker, the grey last line of the list: those on the duty's list who have not filled in 不能服事的日子 for the day's month, joined by listSeparator; tapped, it opens 不能服事的日子
  ///
  /// In zh, this message translates to:
  /// **'{names}還沒填不能服事的日子'**
  String pickerNotFilled(String names);

  /// 安排服事, orange under each date of the month's table: how many cells of that day I arrange have nobody. Short: it sits in a column about four characters wide
  ///
  /// In zh, this message translates to:
  /// **'空 {count} 格'**
  String planEmptyCells(int count);

  /// No description provided for @pickerSameDay.
  ///
  /// In zh, this message translates to:
  /// **'同一天：{what}'**
  String pickerSameDay(String what);

  /// 安排服事, read out for the circle after a name on two duties or more at one 聚會: how many duties they have at it
  ///
  /// In zh, this message translates to:
  /// **'這天有 {count} 項服事'**
  String planDutiesThatDay(int count);

  /// In the picker, under a name: their other duties at the service being arranged, e.g. 同一場：司會
  ///
  /// In zh, this message translates to:
  /// **'同一場：{duties}'**
  String pickerSameService(String duties);

  /// Header of 開始使用 for one 身分 that is not admin, e.g. 開始使用 · 青年崇拜 負責人
  ///
  /// In zh, this message translates to:
  /// **'開始使用 · {identity}'**
  String gettingStartedAs(String identity);

  /// 開始使用 step for an admin or 行政: opens the 服事表 tab
  ///
  /// In zh, this message translates to:
  /// **'安排服事表'**
  String get gettingStartedArrange;

  /// Under gettingStartedArrange; one sentence
  ///
  /// In zh, this message translates to:
  /// **'幾週一起排，排完再一次通知同工'**
  String get gettingStartedArrangeBody;

  /// Under gettingStartedArrange for an admin: a name typed in the picker can be a 同工 without an account, so arranging needs no one to have joined (2026-11-20)
  ///
  /// In zh, this message translates to:
  /// **'同工還沒加入，也能打名字先排'**
  String get gettingStartedArrangeByName;

  /// 開始使用 step for a lead: opens the group page to add its 同工
  ///
  /// In zh, this message translates to:
  /// **'加入{group}的同工'**
  String gettingStartedAddStaff(String group);

  /// 開始使用 step for a lead: opens 安排服事 of the service
  ///
  /// In zh, this message translates to:
  /// **'排{service}的服事'**
  String gettingStartedPlan(String service);

  /// 開始使用 step for a 小組長 while 人數統計 is on: opens the 小組 to set when it meets
  ///
  /// In zh, this message translates to:
  /// **'設定{group}的聚會時間'**
  String gettingStartedMeets(String group);

  /// 開始使用 step for an admin while no service is open: opens 聚會與事工
  ///
  /// In zh, this message translates to:
  /// **'把同工加入聚會'**
  String get gettingStartedAddStaffAny;

  /// 開始使用 step for an admin, optional: opens the service page with its 小組
  ///
  /// In zh, this message translates to:
  /// **'建立小組'**
  String get gettingStartedSmallGroups;

  /// Under gettingStartedSmallGroups; says it may be skipped
  ///
  /// In zh, this message translates to:
  /// **'選用 · 小組長加入自己的同工、回報人數'**
  String get gettingStartedSmallGroupsBody;

  /// Under 上傳 logo in 開始使用 (admin, optional): where the logo shows
  ///
  /// In zh, this message translates to:
  /// **'選用 · 邀請頁和首頁會顯示'**
  String get gettingStartedLogoBody;

  /// Under 邀請同工 once an invite works and nobody has joined yet
  ///
  /// In zh, this message translates to:
  /// **'已發出邀請，等同工加入'**
  String get gettingStartedInviteWaiting;

  /// Screen-reader label of the check on a 開始使用 step done
  ///
  /// In zh, this message translates to:
  /// **'已完成'**
  String get gettingStartedDone;

  /// Button at the bottom of a page opened from 開始使用, once its step is done: opens the next step
  ///
  /// In zh, this message translates to:
  /// **'下一步：{step}'**
  String gettingStartedNext(String step);

  /// Last row of 開始使用: puts it away on this device
  ///
  /// In zh, this message translates to:
  /// **'不再顯示'**
  String get gettingStartedHide;

  /// Row in 我的: opens the website's guides (marthasit.com/blog/), for whoever forgot how something works
  ///
  /// In zh, this message translates to:
  /// **'使用教學'**
  String get guides;

  /// Help button or menu item on a page that has its own guide on the website (安排服事, a 小組, 通知)
  ///
  /// In zh, this message translates to:
  /// **'使用說明'**
  String get howToUse;

  /// Asked when a sheet with unsaved changes is closed without 完成
  ///
  /// In zh, this message translates to:
  /// **'放棄變更？'**
  String get discardChangesTitle;

  /// Destructive answer: close the sheet without saving
  ///
  /// In zh, this message translates to:
  /// **'放棄變更'**
  String get discardChanges;

  /// Answer: stay in the sheet
  ///
  /// In zh, this message translates to:
  /// **'繼續編輯'**
  String get keepEditing;

  /// On a ministry's page: header over its events on the calendar
  ///
  /// In zh, this message translates to:
  /// **'活動'**
  String get ministryEvents;

  /// Button on a group page that already has a lead
  ///
  /// In zh, this message translates to:
  /// **'再加一位負責人'**
  String get addAnotherLead;

  /// Settings row and page (#91): the days a member marks as unable to serve
  ///
  /// In zh, this message translates to:
  /// **'不能服事的日子'**
  String get unavailableTitle;

  /// Settings row and page title: a private link that puts my own serving in my phone's calendar
  ///
  /// In zh, this message translates to:
  /// **'服事加到手機日曆'**
  String get phoneCalendar;

  /// Opens the iPhone's Calendar to subscribe
  ///
  /// In zh, this message translates to:
  /// **'加到 iPhone 日曆'**
  String get phoneCalendarIphone;

  /// On a Mac: opens its Calendar to subscribe
  ///
  /// In zh, this message translates to:
  /// **'加到 Mac 日曆'**
  String get phoneCalendarMac;

  /// Opens the steps for Google Calendar
  ///
  /// In zh, this message translates to:
  /// **'用 Google 日曆'**
  String get phoneCalendarGoogle;

  /// Under the two: changes follow, though hours later
  ///
  /// In zh, this message translates to:
  /// **'服事表有改會跟著更新，但不會馬上看到'**
  String get phoneCalendarFooter;

  /// Action: makes a new link
  ///
  /// In zh, this message translates to:
  /// **'重設連結'**
  String get phoneCalendarReset;

  /// Under it: the link is private
  ///
  /// In zh, this message translates to:
  /// **'拿到連結的人都看得到你的服事，不要傳給別人'**
  String get phoneCalendarResetFooter;

  /// Asked before making a new link
  ///
  /// In zh, this message translates to:
  /// **'重設連結？'**
  String get phoneCalendarResetTitle;

  /// What resetting does
  ///
  /// In zh, this message translates to:
  /// **'舊連結會失效，日曆要重新加一次'**
  String get phoneCalendarResetMessage;

  /// Destructive answer: reset
  ///
  /// In zh, this message translates to:
  /// **'重設'**
  String get phoneCalendarResetAction;

  /// Toast once reset
  ///
  /// In zh, this message translates to:
  /// **'已重設連結'**
  String get phoneCalendarResetDone;

  /// Toast once the link is copied
  ///
  /// In zh, this message translates to:
  /// **'已複製連結'**
  String get linkCopied;

  /// Step 1, over the link with 複製連結 and 分享
  ///
  /// In zh, this message translates to:
  /// **'把連結傳到電腦'**
  String get phoneCalendarStepSend;

  /// Step 2
  ///
  /// In zh, this message translates to:
  /// **'在電腦上開啟 Google 日曆'**
  String get phoneCalendarStepOpen;

  /// Step 3: the labels Google Calendar on a computer shows in this language
  ///
  /// In zh, this message translates to:
  /// **'點左側「其他日曆」旁的 +，選「加入日曆網址」'**
  String get phoneCalendarStepAdd;

  /// Step 4: the button Google Calendar shows in this language
  ///
  /// In zh, this message translates to:
  /// **'貼上連結，按「新增日曆」'**
  String get phoneCalendarStepPaste;

  /// Under the steps
  ///
  /// In zh, this message translates to:
  /// **'手機的 Google 日曆 App 不能加，要用電腦。加好後手機上也看得到，服事表有改會跟著更新，但不會馬上看到。'**
  String get phoneCalendarGoogleFooter;

  /// A row on 管理教會 › 同工 › one member (admin, 行政): opens the sheet that keeps their 不能服事的日子 for them, the days from today on under it
  ///
  /// In zh, this message translates to:
  /// **'不能服事的日子'**
  String get memberUnavailable;

  /// Under the month on the page of days a member can't serve
  ///
  /// In zh, this message translates to:
  /// **'點一天標記，拖過去可以一次標好幾天。\n只有排服事的人看得到。'**
  String get unavailableHint;

  /// Header over the stretches a member has marked
  ///
  /// In zh, this message translates to:
  /// **'不行的日子'**
  String get unavailableMarked;

  /// No description provided for @unavailableNote.
  ///
  /// In zh, this message translates to:
  /// **'原因'**
  String get unavailableNote;

  /// No description provided for @unavailableNoteHint.
  ///
  /// In zh, this message translates to:
  /// **'選填，例如出國'**
  String get unavailableNoteHint;

  /// No description provided for @unavailableNoteFooter.
  ///
  /// In zh, this message translates to:
  /// **'原因選填，排服事的人選人時看得到'**
  String get unavailableNoteFooter;

  /// Under a stretch of days one cannot serve with no reason yet, in the accent color: tapping the row writes one
  ///
  /// In zh, this message translates to:
  /// **'寫原因'**
  String get unavailableAddNote;

  /// unavailableAddNote for one on a duty list (#250d): tapping the row writes a reason and ticks duties
  ///
  /// In zh, this message translates to:
  /// **'寫原因、還可以做的服事'**
  String get unavailableAddNoteAndCan;

  /// Header over the duties to tick as still possible, on a single day one cannot serve
  ///
  /// In zh, this message translates to:
  /// **'這天還可以做'**
  String get unavailableCanDay;

  /// unavailableCanDay for a stretch of several days
  ///
  /// In zh, this message translates to:
  /// **'這幾天還可以做'**
  String get unavailableCanDays;

  /// On a stretch of days one cannot serve: the duties ticked as still possible
  ///
  /// In zh, this message translates to:
  /// **'還可以做：{duties}'**
  String unavailableCanDo(String duties);

  /// unavailableCanDo after the reason
  ///
  /// In zh, this message translates to:
  /// **'{note}・還可以做：{duties}'**
  String unavailableNoteCanDo(String note, String duties);

  /// Under a name in the picker: away that day, but ticked this duty as still possible
  ///
  /// In zh, this message translates to:
  /// **'這項可以做'**
  String get pickerCanDo;

  /// pickerCanDo after the reason
  ///
  /// In zh, this message translates to:
  /// **'{note}・這項可以做'**
  String pickerCanDoBecause(String note);

  /// On 不能服事的日子 overview, after a day: the duties still possible
  ///
  /// In zh, this message translates to:
  /// **'還可以做{duties}'**
  String unavailableOverviewCan(String duties);

  /// unavailableOverviewCan with the date, when one has several stretches
  ///
  /// In zh, this message translates to:
  /// **'{day} 還可以做{duties}'**
  String unavailableOverviewCanOn(String day, String duties);

  /// Brackets around unavailableOverviewCan(On) after the days; keep a leading space where the language needs one
  ///
  /// In zh, this message translates to:
  /// **'（{text}）'**
  String unavailableOverviewCanWrap(String text);

  /// Header over the days a member marked but is already arranged to serve
  ///
  /// In zh, this message translates to:
  /// **'這幾天你已經被排到'**
  String get unavailableServing;

  /// No description provided for @unavailableServingFooter.
  ///
  /// In zh, this message translates to:
  /// **'排服事的人會看到你這天不行'**
  String get unavailableServingFooter;

  /// Asked when a member taps a day on 不能服事的日子 they are already arranged to serve on: the day is not marked. duties is each service on its own line, with its duties (主日崇拜 司會、讀經)
  ///
  /// In zh, this message translates to:
  /// **'{day}你排了\n{duties}'**
  String unavailableServedTitle(String day, String duties);

  /// No description provided for @unavailableServedMessage.
  ///
  /// In zh, this message translates to:
  /// **'這天不行的話，先找人代或交換。'**
  String get unavailableServedMessage;

  /// Read out for a day on 不能服事的日子 the member is arranged to serve on
  ///
  /// In zh, this message translates to:
  /// **'{day}，你排了{duties}'**
  String unavailableDayServing(String day, String duties);

  /// Under a name in the picker, and read out on 安排服事: they marked the day as one they can't serve
  ///
  /// In zh, this message translates to:
  /// **'這天不行'**
  String get pickerUnavailable;

  /// No description provided for @pickerUnavailableBecause.
  ///
  /// In zh, this message translates to:
  /// **'這天不行：{note}'**
  String pickerUnavailableBecause(String note);

  /// Under a week in 和別週交換 that a trade cannot go to (#169): who would serve a day they marked as one they cannot, and that day
  ///
  /// In zh, this message translates to:
  /// **'{name} {day}不行'**
  String swapAway(String name, String day);

  /// swapAway with the reason they gave
  ///
  /// In zh, this message translates to:
  /// **'{name} {day}不行：{note}'**
  String swapAwayBecause(String name, String day, String note);

  /// Toast when a held name is let go on a day a trade cannot go to: swapAway, then that nothing changed
  ///
  /// In zh, this message translates to:
  /// **'{why}，換不了'**
  String swapNotDone(String why);

  /// Toast after picking someone who marked the day as one they can't serve
  ///
  /// In zh, this message translates to:
  /// **'已更新{duty} · {names}這天不行'**
  String dutyUpdatedUnavailable(String duty, String names);

  /// Menu on 安排服事 (#91): pushes the people on the lists to mark the days they can't serve
  ///
  /// In zh, this message translates to:
  /// **'請同工填不能服事日'**
  String get planAskUnavailable;

  /// Title on the roster picture: the service's name and the month
  ///
  /// In zh, this message translates to:
  /// **'{service} {month}'**
  String rosterImageTitle(String service, String month);

  /// Under the roster picture: how many changes it marks since the month's picture was last shared
  ///
  /// In zh, this message translates to:
  /// **'{date}分享後有 {count} 處異動'**
  String rosterImageChanges(String date, int count);

  /// Under the roster picture, marking nothing as too much changed since it was last shared
  ///
  /// In zh, this message translates to:
  /// **'{date}分享後的更新版'**
  String rosterImageUpdated(String date);

  /// Switch in the 分享成圖片 preview: mark on the picture what changed since it was last shared
  ///
  /// In zh, this message translates to:
  /// **'標出 {date}分享後的異動'**
  String rosterImageMarkChanges(String date);

  /// No description provided for @share.
  ///
  /// In zh, this message translates to:
  /// **'分享'**
  String get share;

  /// No description provided for @planAskWhich.
  ///
  /// In zh, this message translates to:
  /// **'要問哪幾個月？'**
  String get planAskWhich;

  /// No description provided for @planAskPick.
  ///
  /// In zh, this message translates to:
  /// **'點開始和結束的月份'**
  String get planAskPick;

  /// Under a month in 要問哪幾個月: every day of it has someone on each duty I arrange
  ///
  /// In zh, this message translates to:
  /// **'已排好'**
  String get planMonthArranged;

  /// Under the first month picked in 要問哪幾個月
  ///
  /// In zh, this message translates to:
  /// **'開始'**
  String get planAskStart;

  /// Under the last month picked in 要問哪幾個月
  ///
  /// In zh, this message translates to:
  /// **'結束'**
  String get planAskEnd;

  /// The button under 要問哪幾個月, with the months picked (planAskMonths or one month)
  ///
  /// In zh, this message translates to:
  /// **'通知 {months}'**
  String planAskNotifyMonths(String months);

  /// No description provided for @planAskConfirm.
  ///
  /// In zh, this message translates to:
  /// **'要通知 {count} 位同工填 {months}不能服事的日子嗎？'**
  String planAskConfirm(int count, String months);

  /// Two months asked for, each as the month's short name
  ///
  /// In zh, this message translates to:
  /// **'{from}到{to}'**
  String planAskMonths(String from, String to);

  /// No description provided for @planAskSend.
  ///
  /// In zh, this message translates to:
  /// **'通知'**
  String get planAskSend;

  /// Home row (#91): asked by 通知同工填 to mark the days one cannot serve, not sent yet
  ///
  /// In zh, this message translates to:
  /// **'填不能服事的日子'**
  String get homeUnavailableAsked;

  /// 不能服事的日子 (#128h): the button at the bottom, sending the month showing as it is, answering 通知同工填; month is a month name (1月)
  ///
  /// In zh, this message translates to:
  /// **'送出 {month}'**
  String unavailableSendMonth(String month);

  /// 不能服事的日子 (#128h): the button when no day of the month showing is marked
  ///
  /// In zh, this message translates to:
  /// **'{month}都可以服事'**
  String unavailableMonthAllFree(String month);

  /// 不能服事的日子 (#128h): at the bottom, the month showing is sent, others not yet
  ///
  /// In zh, this message translates to:
  /// **'{month}已送出'**
  String unavailableMonthSent(String month);

  /// 不能服事的日子 (#128h): at the bottom, the months asked not sent yet, joined by listSeparator
  ///
  /// In zh, this message translates to:
  /// **'還有 {months} 還沒送'**
  String unavailableMonthsLeft(String months);

  /// Home row (#128h): beside 填不能服事的日子 once some of the months asked are sent
  ///
  /// In zh, this message translates to:
  /// **'還有 {count} 個月沒送'**
  String unavailableHomeLeft(int count);

  /// 不能服事的日子 (#91): sent, at the bottom
  ///
  /// In zh, this message translates to:
  /// **'已送出'**
  String get unavailableSent;

  /// 不能服事的日子 (#91): above the months asked, while not sent
  ///
  /// In zh, this message translates to:
  /// **'{count, plural, =1{請填這個月} =2{請填這兩個月} other{請填這 {count} 個月}}'**
  String unavailableAskedMonths(int count);

  /// 不能服事的日子 (#91): above 送出 while asked and not sent; one may not know the later days yet
  ///
  /// In zh, this message translates to:
  /// **'填知道的就好，送出後還能改。'**
  String get unavailableSendNote;

  /// No description provided for @planAskRound.
  ///
  /// In zh, this message translates to:
  /// **'{months}・{count} 位還沒填'**
  String planAskRound(String months, int count);

  /// No description provided for @planAskRoundDone.
  ///
  /// In zh, this message translates to:
  /// **'{months}・都填好了'**
  String planAskRoundDone(String months);

  /// No description provided for @planAskRoundTitle.
  ///
  /// In zh, this message translates to:
  /// **'{months}不能服事的日子'**
  String planAskRoundTitle(String months);

  /// No description provided for @planAskWaiting.
  ///
  /// In zh, this message translates to:
  /// **'還沒填・{count} 位'**
  String planAskWaiting(int count);

  /// Header over the names of those who have sent theirs, under planAskWaiting
  ///
  /// In zh, this message translates to:
  /// **'填好了・{count} 位'**
  String planAskFilledHeader(int count);

  /// Under a name on the round sheet (planAskRoundTitle): every day of the months asked they cannot serve, whichever service's day it is, each a date or a stretch of them (1/26–1/28), without the reason given, joined by listSeparator; those this service meets on are in bold red
  ///
  /// In zh, this message translates to:
  /// **'{days} 不行'**
  String planAskDaysOff(String days);

  /// 安排服事's ⋯ menu item, first, and the title of the sheet it opens: everyone who can be picked for the service, by whether they have days they cannot serve from today on, have not sent theirs, or are free
  ///
  /// In zh, this message translates to:
  /// **'不能服事的日子'**
  String get unavailableOverviewTitle;

  /// Header on unavailableOverviewTitle over who has days they cannot serve from today on
  ///
  /// In zh, this message translates to:
  /// **'有不行的日子・{count} 位'**
  String unavailableOverviewOff(int count);

  /// Header on unavailableOverviewTitle over the 同工 without an account (沒有帳號的同工) one may keep 不能服事的日子 for; a tap on one opens theirs
  ///
  /// In zh, this message translates to:
  /// **'沒有帳號・{count} 位'**
  String unavailableOverviewNoAccount(int count);

  /// Toast when 不能服事的日子 kept for someone (or one's own) were changed by someone else meanwhile: the change was not kept, and the latest now shows to change again
  ///
  /// In zh, this message translates to:
  /// **'剛有人改過，已經換成最新的'**
  String get unavailableChanged;

  /// Under the month when keeping someone else's 不能服事的日子 (from 安排服事's ⋯ 不能服事的日子): how to mark; unavailableHint's first line
  ///
  /// In zh, this message translates to:
  /// **'點一天標記，拖過去可以一次標好幾天。'**
  String get unavailableHintFor;

  /// Header on unavailableOverviewTitle over who sent theirs through this month or later and has no day from today on they cannot serve; each row says planAskAllFree
  ///
  /// In zh, this message translates to:
  /// **'都可以・{count} 位'**
  String unavailableOverviewFree(int count);

  /// planAskDaysOff with the reason they wrote, on unavailableOverviewTitle
  ///
  /// In zh, this message translates to:
  /// **'{days} 不行：{note}'**
  String planAskDaysOffBecause(String days, String note);

  /// Under a name yet to fill on the round sheet (planAskRoundTitle): they sent their days only through [month], a month of those asked
  ///
  /// In zh, this message translates to:
  /// **'只填到 {month}'**
  String planAskPartly(String month);

  /// planAskPartly with the days they cannot serve (as planAskDaysOff)
  ///
  /// In zh, this message translates to:
  /// **'只填到 {month}・{days} 不行'**
  String planAskPartlyDaysOff(String month, String days);

  /// A day in planAskDaysOff, or either end of a stretch (1/26（一）–1/28（三）), with its weekday, as this language writes a short date with one; weekday is the one-letter weekday (六) when no two of the week's are alike, else the short one (Sat)
  ///
  /// In zh, this message translates to:
  /// **'{date}（{weekday}）'**
  String planAskDayWeekday(String date, String weekday);

  /// Under a name in planAskFilledHeader (or unavailableOverviewFree, from today on): answered, and no day at all of the months asked marked, for any service
  ///
  /// In zh, this message translates to:
  /// **'都可以'**
  String get planAskAllFree;

  /// No description provided for @planAskRemind.
  ///
  /// In zh, this message translates to:
  /// **'再通知這 {count} 位'**
  String planAskRemind(int count);

  /// Notification kind (#92): asked to cover or swap, or an answer to one's own request
  ///
  /// In zh, this message translates to:
  /// **'找人代／交換'**
  String get notifSwap;

  /// No description provided for @notifSwapSub.
  ///
  /// In zh, this message translates to:
  /// **'找人代、交換、填不能服事的日子'**
  String get notifSwapSub;

  /// No description provided for @notifEvent.
  ///
  /// In zh, this message translates to:
  /// **'活動'**
  String get notifEvent;

  /// No description provided for @notifEventSub.
  ///
  /// In zh, this message translates to:
  /// **'新增或取消活動時'**
  String get notifEventSub;

  /// Footer under the notification switches: pushes between 22:00 and 7:00 on the church's clock wait for 7:00 (not 服事提醒 or 人數統計)
  ///
  /// In zh, this message translates to:
  /// **'晚上 10 點後的通知，會在隔天早上 7 點送出'**
  String get notifNightHold;

  /// On one's own name on a roster (#92)
  ///
  /// In zh, this message translates to:
  /// **'找人代／交換'**
  String get swapMenu;

  /// No description provided for @myDutyHere.
  ///
  /// In zh, this message translates to:
  /// **'你的服事'**
  String get myDutyHere;

  /// No description provided for @swapAskCover.
  ///
  /// In zh, this message translates to:
  /// **'我不行'**
  String get swapAskCover;

  /// No description provided for @swapAskCoverSub.
  ///
  /// In zh, this message translates to:
  /// **'送給名單上那天有空的同工，先按「我來」的人接手'**
  String get swapAskCoverSub;

  /// No description provided for @swapAskSwap.
  ///
  /// In zh, this message translates to:
  /// **'和別週交換'**
  String get swapAskSwap;

  /// No description provided for @swapAskSwapSub.
  ///
  /// In zh, this message translates to:
  /// **'挑一天和那天的人換，對方接受才換'**
  String get swapAskSwapSub;

  /// No description provided for @swapAskAnyone.
  ///
  /// In zh, this message translates to:
  /// **'請有空的人代'**
  String get swapAskAnyone;

  /// 找一位同工代 (#92): a cover asked of one person alone
  ///
  /// In zh, this message translates to:
  /// **'找一位同工代'**
  String get swapAskOne;

  /// No description provided for @swapAskOneSub.
  ///
  /// In zh, this message translates to:
  /// **'挑一位來問，對方按「我來」才換'**
  String get swapAskOneSub;

  /// Under 我不行's menu title, 1 to 3 days before the day (#191)
  ///
  /// In zh, this message translates to:
  /// **'離服事只剩 {days} 天，也請直接跟負責人說一聲'**
  String swapSoon(int days);

  /// No description provided for @swapSoonToday.
  ///
  /// In zh, this message translates to:
  /// **'今天就要服事，也請直接跟負責人說一聲'**
  String get swapSoonToday;

  /// No description provided for @swapPickCoverListed.
  ///
  /// In zh, this message translates to:
  /// **'{duty}的同工'**
  String swapPickCoverListed(String duty);

  /// No description provided for @swapNoOne.
  ///
  /// In zh, this message translates to:
  /// **'沒有別人可以問'**
  String get swapNoOne;

  /// No description provided for @swapAskedOne.
  ///
  /// In zh, this message translates to:
  /// **'已請「{name}」代，對方按「我來」才換'**
  String swapAskedOne(String name);

  /// No description provided for @swapPendingOne.
  ///
  /// In zh, this message translates to:
  /// **'已請「{name}」代，還沒有回應'**
  String swapPendingOne(String name);

  /// No description provided for @swapAskedCover.
  ///
  /// In zh, this message translates to:
  /// **'已請 {count} 位同工代，有人接手會通知你'**
  String swapAskedCover(int count);

  /// No description provided for @swapAskedSwap.
  ///
  /// In zh, this message translates to:
  /// **'已請「{name}」交換，對方接受才換'**
  String swapAskedSwap(String name);

  /// No description provided for @swapPickTitle.
  ///
  /// In zh, this message translates to:
  /// **'和誰交換{duty}？'**
  String swapPickTitle(String duty);

  /// No description provided for @swapNoDays.
  ///
  /// In zh, this message translates to:
  /// **'之後沒有人能和你換'**
  String get swapNoDays;

  /// No description provided for @swapPendingCover.
  ///
  /// In zh, this message translates to:
  /// **'已請人代，還沒有人接手'**
  String get swapPendingCover;

  /// No description provided for @swapPendingSwap.
  ///
  /// In zh, this message translates to:
  /// **'已請「{name}」交換，還沒有回應'**
  String swapPendingSwap(String name);

  /// No description provided for @swapWithdraw.
  ///
  /// In zh, this message translates to:
  /// **'收回'**
  String get swapWithdraw;

  /// No description provided for @swapWithdrawn.
  ///
  /// In zh, this message translates to:
  /// **'已收回'**
  String get swapWithdrawn;

  /// No description provided for @swapRequestTitle.
  ///
  /// In zh, this message translates to:
  /// **'找人代／交換'**
  String get swapRequestTitle;

  /// No description provided for @swapWaitingForYou.
  ///
  /// In zh, this message translates to:
  /// **'等你回覆'**
  String get swapWaitingForYou;

  /// No description provided for @swapCoverAsks.
  ///
  /// In zh, this message translates to:
  /// **'「{name}」想請你代'**
  String swapCoverAsks(String name);

  /// No description provided for @homeOpenCovers.
  ///
  /// In zh, this message translates to:
  /// **'還沒有人接手'**
  String get homeOpenCovers;

  /// No description provided for @homeCoverLooking.
  ///
  /// In zh, this message translates to:
  /// **'「{name}」在找人代'**
  String homeCoverLooking(String name);

  /// No description provided for @swapSwapAsks.
  ///
  /// In zh, this message translates to:
  /// **'「{name}」想和你交換'**
  String swapSwapAsks(String name);

  /// No description provided for @swapYouGet.
  ///
  /// In zh, this message translates to:
  /// **'你改成'**
  String get swapYouGet;

  /// No description provided for @swapTheyGet.
  ///
  /// In zh, this message translates to:
  /// **'「{name}」改成'**
  String swapTheyGet(String name);

  /// No description provided for @swapTake.
  ///
  /// In zh, this message translates to:
  /// **'我來'**
  String get swapTake;

  /// No description provided for @swapAccept.
  ///
  /// In zh, this message translates to:
  /// **'接受'**
  String get swapAccept;

  /// No description provided for @swapDecline.
  ///
  /// In zh, this message translates to:
  /// **'不方便'**
  String get swapDecline;

  /// No description provided for @swapTook.
  ///
  /// In zh, this message translates to:
  /// **'已接手'**
  String get swapTook;

  /// No description provided for @swapTraded.
  ///
  /// In zh, this message translates to:
  /// **'已交換'**
  String get swapTraded;

  /// No description provided for @swapDeclined.
  ///
  /// In zh, this message translates to:
  /// **'已回覆不方便'**
  String get swapDeclined;

  /// No description provided for @swapStatusTaken.
  ///
  /// In zh, this message translates to:
  /// **'「{name}」已經接手了'**
  String swapStatusTaken(String name);

  /// No description provided for @swapStatusMine.
  ///
  /// In zh, this message translates to:
  /// **'你接手了'**
  String get swapStatusMine;

  /// No description provided for @swapStatusWithdrawn.
  ///
  /// In zh, this message translates to:
  /// **'「{name}」收回了這個請求'**
  String swapStatusWithdrawn(String name);

  /// No description provided for @swapStatusVoided.
  ///
  /// In zh, this message translates to:
  /// **'這個請求已經不算了：服事表改過，或日子已經過了'**
  String get swapStatusVoided;

  /// No description provided for @swapStatusDeclined.
  ///
  /// In zh, this message translates to:
  /// **'你說了不方便'**
  String get swapStatusDeclined;

  /// No description provided for @errSwapClosed.
  ///
  /// In zh, this message translates to:
  /// **'這個請求已經結束了'**
  String get errSwapClosed;

  /// At the end of my duty's row on a roster: a request of mine is out (#92)
  ///
  /// In zh, this message translates to:
  /// **'已請人代'**
  String get swapOutCover;

  /// At the end of my duty's row: nobody on the list could be asked, so the leads and those serving that day were told (#92)
  ///
  /// In zh, this message translates to:
  /// **'已說不行'**
  String get swapOutTold;

  /// No description provided for @swapToldCover.
  ///
  /// In zh, this message translates to:
  /// **'已告訴負責人和同工你不行'**
  String get swapToldCover;

  /// No description provided for @swapOutSwap.
  ///
  /// In zh, this message translates to:
  /// **'已請交換'**
  String get swapOutSwap;

  /// Settings row and page: people in this church who see each other's serving; those without an account are told about to the family
  ///
  /// In zh, this message translates to:
  /// **'家人'**
  String get family;

  /// Settings row 家人: how many are in my family
  ///
  /// In zh, this message translates to:
  /// **'{count} 位'**
  String familyCount(int count);

  /// Row on 家人, and the sheet's title: pick someone in the church to add
  ///
  /// In zh, this message translates to:
  /// **'加入家人'**
  String get familyAdd;

  /// On 家人: my own row
  ///
  /// In zh, this message translates to:
  /// **'{name}（你）'**
  String familyMe(String name);

  /// On 家人, under someone with an account asked and not answered yet
  ///
  /// In zh, this message translates to:
  /// **'等對方接受'**
  String get familyWaiting;

  /// Under the list on 家人: what being family does
  ///
  /// In zh, this message translates to:
  /// **'家人的服事會列在你的首頁。沒有帳號的家人被排到服事時，也通知你。'**
  String get familyFooter;

  /// Screen reader label of 移出 on 家人
  ///
  /// In zh, this message translates to:
  /// **'把{name}移出家人'**
  String familyMoveOutLabel(String name);

  /// Button on 家人 beside someone asked who has not answered: cancels the invitation
  ///
  /// In zh, this message translates to:
  /// **'取消邀請'**
  String get familyWithdraw;

  /// Screen reader label of 取消邀請 on 家人
  ///
  /// In zh, this message translates to:
  /// **'取消給{name}的邀請'**
  String familyWithdrawLabel(String name);

  /// Toast after 移出 on 家人, with 復原
  ///
  /// In zh, this message translates to:
  /// **'已把{name}移出家人'**
  String familyMovedOut(String name);

  /// Asked before 移出 of someone with an account: to add them again they must accept again
  ///
  /// In zh, this message translates to:
  /// **'把{name}移出家人？'**
  String familyMoveOutAsk(String name);

  /// Screen reader label of 移出 on a member's page, for an admin: [name] out of the family of [family], its others' names
  ///
  /// In zh, this message translates to:
  /// **'把{name}移出{family}的家'**
  String familyTakeOutLabel(String name, String family);

  /// Asked before an admin's 移出 on a member's page
  ///
  /// In zh, this message translates to:
  /// **'把{name}移出{family}的家？'**
  String familyTakeOutAsk(String name, String family);

  /// 首頁 under 等你回覆: someone asked me into their family
  ///
  /// In zh, this message translates to:
  /// **'{name}想加你為家人'**
  String familyAsksYou(String name);

  /// 首頁: saying no to being family
  ///
  /// In zh, this message translates to:
  /// **'拒絕'**
  String get familyDecline;

  /// Screen reader label of 拒絕
  ///
  /// In zh, this message translates to:
  /// **'拒絕{name}的家人邀請'**
  String familyDeclineLabel(String name);

  /// Screen reader label of 接受
  ///
  /// In zh, this message translates to:
  /// **'接受{name}的家人邀請'**
  String familyAcceptLabel(String name);

  /// 首頁 header over my days and my family's, once I have family
  ///
  /// In zh, this message translates to:
  /// **'我和家人接下來的服事'**
  String get myFamilyServicesTitle;

  /// On a service's page, beside 服事項目: how many it has; the row opens them
  ///
  /// In zh, this message translates to:
  /// **'{count} 項'**
  String serviceDutyCount(int count);

  /// On a service's page, beside 事工, 常用特別活動 or 小組: how many it has; the row opens them
  ///
  /// In zh, this message translates to:
  /// **'{count} 個'**
  String serviceItemCount(int count);

  /// On a service's page, beside 服事項目, 事工, 常用特別活動 or 小組 when it has none
  ///
  /// In zh, this message translates to:
  /// **'沒有'**
  String get servicePartNone;

  /// No description provided for @noService.
  ///
  /// In zh, this message translates to:
  /// **'沒有聚會'**
  String get noService;

  /// A day's page: the row at the bottom that marks the day as having no meeting
  ///
  /// In zh, this message translates to:
  /// **'這天沒有聚會'**
  String get noServiceDay;

  /// No description provided for @noServiceAsk.
  ///
  /// In zh, this message translates to:
  /// **'{day}沒有聚會？'**
  String noServiceAsk(String day);

  /// No description provided for @noServiceTold.
  ///
  /// In zh, this message translates to:
  /// **'已經排的 {count} 位會收到通知'**
  String noServiceTold(int count);

  /// No description provided for @noServiceDone.
  ///
  /// In zh, this message translates to:
  /// **'{day}沒有聚會'**
  String noServiceDone(String day);

  /// No description provided for @restoreService.
  ///
  /// In zh, this message translates to:
  /// **'恢復聚會'**
  String get restoreService;

  /// A day with no meeting: the row above 恢復聚會 that says why, and the sheet that writes it
  ///
  /// In zh, this message translates to:
  /// **'原因'**
  String get noServiceReason;

  /// No description provided for @noServiceReasonTitle.
  ///
  /// In zh, this message translates to:
  /// **'沒有聚會的原因'**
  String get noServiceReasonTitle;

  /// No description provided for @noServiceReasonHint.
  ///
  /// In zh, this message translates to:
  /// **'過年暫停、聯合聚會…'**
  String get noServiceReasonHint;

  /// 沒有聚會 with why, on one line (the card on 服事表, a day a row on 安排服事); each language its own joiner
  ///
  /// In zh, this message translates to:
  /// **'沒有聚會・{reason}'**
  String noServiceBecause(String reason);

  /// A day's page: the row beside 這天沒有聚會 that moves this week's meeting to another day (#93), its people with it; also the title of the day picked, and on a 小組's or 其他聚會's 人數 page
  ///
  /// In zh, this message translates to:
  /// **'改到別天'**
  String get moveDay;

  /// Asked before moving a day's meeting with people on it: day is like 1月23日 週六
  ///
  /// In zh, this message translates to:
  /// **'改到 {day}？'**
  String moveDayAsk(String day);

  /// The button that moves the meeting: day is like 1月23日
  ///
  /// In zh, this message translates to:
  /// **'改到 {day}'**
  String moveTo(String day);

  /// Said once moved, and on 服事表 after 沒有聚會・: day is like 1月23日
  ///
  /// In zh, this message translates to:
  /// **'改到 {day}'**
  String movedTo(String day);

  /// A day's page, on the day a meeting was moved to: day is the day it was moved from
  ///
  /// In zh, this message translates to:
  /// **'從 {day} 改過來'**
  String movedFrom(String day);

  /// The row that puts a moved meeting back on its own day
  ///
  /// In zh, this message translates to:
  /// **'改回'**
  String get moveBack;

  /// Said once a moved meeting is back on its own day
  ///
  /// In zh, this message translates to:
  /// **'改回 {day}'**
  String movedBack(String day);

  /// Said once the duties of one day are put in another order by dragging (just that day, over the service's order)
  ///
  /// In zh, this message translates to:
  /// **'已調整這天的順序'**
  String get dutyOrderChanged;

  /// Said once a day's duties are back in its service's order
  ///
  /// In zh, this message translates to:
  /// **'已還原這天的順序'**
  String get dutyOrderReset;

  /// The blue button under a day's duties, shown while the day's order differs from its service's: puts it back, with no question
  ///
  /// In zh, this message translates to:
  /// **'還原成聚會的順序'**
  String get dutyOrderResetAction;

  /// Refused: the day picked already has a meeting
  ///
  /// In zh, this message translates to:
  /// **'{day}已經有聚會'**
  String moveDayTaken(String day);

  /// Refused: the day picked is inside a pause of 人數統計, where it would never be asked
  ///
  /// In zh, this message translates to:
  /// **'{day}暫停回報人數'**
  String moveDayPaused(String day);

  /// A 小組's or 其他聚會's 人數 page: the title of the list of its next meetings, one to move
  ///
  /// In zh, this message translates to:
  /// **'哪一次聚會？'**
  String get moveWhich;

  /// A 小組's or 其他聚會's 人數 page: a meeting moved, from and to like 1月16日
  ///
  /// In zh, this message translates to:
  /// **'{from} 改到 {to}'**
  String movedDays(String from, String to);

  /// Small words under a list put in order by holding a row (聚會, 小組, 其他聚會), two or more
  ///
  /// In zh, this message translates to:
  /// **'按住拖曳排序'**
  String get holdToReorder;

  /// A role in a service as one name, e.g. 主日崇拜攝影 (主日崇拜攝影 負責人)
  ///
  /// In zh, this message translates to:
  /// **'{service}{duty}'**
  String dutyLeadName(String service, String duty);

  /// What a role's lead can do; one sentence
  ///
  /// In zh, this message translates to:
  /// **'排{service}的{duty}，也可以改這一項的名單'**
  String canDutyLead(String service, String duty);

  /// On a role's page under its leads: what they (names) can do
  ///
  /// In zh, this message translates to:
  /// **'{count, plural, =1{{leads}可以排{service}的{duty}，也可以改這一項的名單} other{{leads}都可以排{service}的{duty}，也可以改這一項的名單}}'**
  String dutyLeadsCan(int count, String leads, String service, String duty);

  /// On a role's page with no lead yet: what one will be able to do
  ///
  /// In zh, this message translates to:
  /// **'指派之後，負責人可以排{service}的{duty}，也可以改這一項的名單'**
  String dutyOnceLeads(String service, String duty);

  /// Under a role in a service's list of roles: who leads it
  ///
  /// In zh, this message translates to:
  /// **'{leads} 負責'**
  String dutyLeadsLine(String leads);

  /// On a ministry's page under its events: what its leads (names) can do
  ///
  /// In zh, this message translates to:
  /// **'{count, plural, =1{{leads}可以新增、修改這些活動，排它們的服事} other{{leads}都可以新增、修改這些活動，排它們的服事}}'**
  String ministryLeadsCanEvents(int count, String leads);

  /// On a ministry's page with no lead yet: what one will be able to do
  ///
  /// In zh, this message translates to:
  /// **'指派之後，負責人可以新增、修改這些活動，排它們的服事'**
  String get ministryOnceLeadsEvents;

  /// On a small group's page, under its leaders
  ///
  /// In zh, this message translates to:
  /// **'再加一位小組長'**
  String get addAnotherSmallGroupLead;

  /// Offering statistics (#135): offering
  ///
  /// In zh, this message translates to:
  /// **'奉獻統計'**
  String get offering;

  /// Offering statistics (#135): offeringSub
  ///
  /// In zh, this message translates to:
  /// **'記錄每場聚會的奉獻總額，不記個人'**
  String get offeringSub;

  /// Offering statistics (#135): offeringSettings
  ///
  /// In zh, this message translates to:
  /// **'奉獻設定'**
  String get offeringSettings;

  /// Offering statistics (#135): offeringTypes
  ///
  /// In zh, this message translates to:
  /// **'奉獻類型'**
  String get offeringTypes;

  /// Offering statistics (#135): offeringAddType
  ///
  /// In zh, this message translates to:
  /// **'新增類型'**
  String get offeringAddType;

  /// Offering statistics (#135): offeringTypeName
  ///
  /// In zh, this message translates to:
  /// **'類型名稱'**
  String get offeringTypeName;

  /// Offering statistics (#135): offeringCurrency
  ///
  /// In zh, this message translates to:
  /// **'幣別'**
  String get offeringCurrency;

  /// Offering statistics (#135): offeringWho
  ///
  /// In zh, this message translates to:
  /// **'誰能查看'**
  String get offeringWho;

  /// Offering statistics (#135): offeringWhoSub
  ///
  /// In zh, this message translates to:
  /// **'管理員和牧者可以查看金額，行政和財務另外指定'**
  String get offeringWhoSub;

  /// Offering statistics (#135): offeringOfficeSees
  ///
  /// In zh, this message translates to:
  /// **'行政也能查看金額'**
  String get offeringOfficeSees;

  /// Offering statistics (#135): offeringFinance
  ///
  /// In zh, this message translates to:
  /// **'財務'**
  String get offeringFinance;

  /// Offering statistics (#135): offeringNobody
  ///
  /// In zh, this message translates to:
  /// **'沒有'**
  String get offeringNobody;

  /// Offering statistics (#135): offeringFilled
  ///
  /// In zh, this message translates to:
  /// **'已填'**
  String get offeringFilled;

  /// Offering statistics (#135): offeringUnfilled
  ///
  /// In zh, this message translates to:
  /// **'未填'**
  String get offeringUnfilled;

  /// Offering statistics (#135): offeringNone
  ///
  /// In zh, this message translates to:
  /// **'沒收奉獻'**
  String get offeringNone;

  /// Offering statistics (#135): offeringThisNone
  ///
  /// In zh, this message translates to:
  /// **'這次沒收奉獻'**
  String get offeringThisNone;

  /// Offering statistics (#135): offeringConfirmedBy
  ///
  /// In zh, this message translates to:
  /// **'確認的人'**
  String get offeringConfirmedBy;

  /// Offering statistics (#135): offeringTotal
  ///
  /// In zh, this message translates to:
  /// **'合計'**
  String get offeringTotal;

  /// Offering statistics (#135): offeringNoTypes
  ///
  /// In zh, this message translates to:
  /// **'先設定奉獻類型'**
  String get offeringNoTypes;

  /// Offering currency name by ISO code
  ///
  /// In zh, this message translates to:
  /// **'{code, select, TWD{新臺幣} CNY{人民幣} USD{美元} JPY{日圓} KRW{韓元} EUR{歐元} BRL{巴西雷亞爾} HKD{港幣} MYR{馬幣} other{{code}}}'**
  String offeringCurrencyName(String code);

  /// Switch in 通知設定, for whoever fills in a service's 奉獻
  ///
  /// In zh, this message translates to:
  /// **'奉獻提醒'**
  String get notifOffering;

  /// Under the 奉獻提醒 switch
  ///
  /// In zh, this message translates to:
  /// **'聚會當天和隔天 21:00 還沒人填時'**
  String get notifOfferingSub;

  /// Row on 奉獻統計: the last weeks as bars, and each type's share
  ///
  /// In zh, this message translates to:
  /// **'統計'**
  String get offeringStats;

  /// The 奉獻 row on a 聚會's page (#282): its latest meeting's amount, or 未開啟
  ///
  /// In zh, this message translates to:
  /// **'奉獻'**
  String get offeringRow;

  /// Title of one service's 奉獻 page: its last 12 weeks
  ///
  /// In zh, this message translates to:
  /// **'{name}的奉獻'**
  String offeringOf(String name);

  /// 人數統計's chart: a row under it, and after a month or a year over it (2026年11月 · 平均每次): how many came to a meeting on average
  ///
  /// In zh, this message translates to:
  /// **'平均每次'**
  String get statsAverage;

  /// 人數統計's chart: in place of how many came, for a week, month or year with none filled in
  ///
  /// In zh, this message translates to:
  /// **'沒有資料'**
  String get statsNoData;

  /// Toast after 提醒 on 奉獻統計, a line after 已提醒 if some were: the services named were not asked for, whoever fills them in (負責回報) being allowed only the last [days] days
  ///
  /// In zh, this message translates to:
  /// **'{names}沒有提醒，負責回報的人只能填最近 {days} 天'**
  String offeringRemindLate(String names, int days);

  /// Header on 首頁: meetings of the last week whose 奉獻 is not filled in
  ///
  /// In zh, this message translates to:
  /// **'填寫奉獻'**
  String get offeringFill;

  /// Text button at the top right of 奉獻統計: shares 奉獻.csv
  ///
  /// In zh, this message translates to:
  /// **'匯出'**
  String get offeringExport;

  /// Header of the bars on 統計
  ///
  /// In zh, this message translates to:
  /// **'最近 {count} 週'**
  String offeringStatsWeeks(int count);

  /// The exported offerings' file name; Excel opens it
  ///
  /// In zh, this message translates to:
  /// **'奉獻.csv'**
  String get offeringCsvFile;

  /// Column of the exported offerings: the day
  ///
  /// In zh, this message translates to:
  /// **'日期'**
  String get offeringCsvDate;

  /// Column of the exported offerings: the service
  ///
  /// In zh, this message translates to:
  /// **'聚會'**
  String get offeringCsvGroup;

  /// Column of the exported offerings: the type
  ///
  /// In zh, this message translates to:
  /// **'類型'**
  String get offeringCsvType;

  /// Column of the exported offerings: the amount, a number alone
  ///
  /// In zh, this message translates to:
  /// **'金額'**
  String get offeringCsvAmount;

  /// Column of the exported offerings: who filled it in
  ///
  /// In zh, this message translates to:
  /// **'填寫人'**
  String get offeringCsvBy;

  /// The 統計 period menu: the last twelve months, a bar each
  ///
  /// In zh, this message translates to:
  /// **'依月'**
  String get offeringStatsMonths;

  /// The 統計 period menu: the last five years, a bar each
  ///
  /// In zh, this message translates to:
  /// **'依年'**
  String get offeringStatsYears;

  /// What a service the church deleted is called in the exported offerings, whose name is gone
  ///
  /// In zh, this message translates to:
  /// **'已刪除的聚會'**
  String get offeringDeletedService;

  /// Toast when adding a 奉獻 type past the most a church counts
  ///
  /// In zh, this message translates to:
  /// **'奉獻類型最多 {count} 個'**
  String offeringTypesFull(int count);

  /// In the calendar's 顯示與篩選 menu: show the church country's public holidays.
  ///
  /// In zh, this message translates to:
  /// **'國定假日'**
  String get calNationalHolidays;

  /// Under a public holiday's name in the calendar's list.
  ///
  /// In zh, this message translates to:
  /// **'國定假日'**
  String get calNationalHoliday;

  /// The feasts of Leviticus 23: the menu row, and under a feast's name in the list.
  ///
  /// In zh, this message translates to:
  /// **'以色列節期'**
  String get calFeasts;

  /// In a day of the month grid: a day off for a holiday that fell on a weekend.
  ///
  /// In zh, this message translates to:
  /// **'補假'**
  String get holidayObserved;

  /// A feast's days, sunset to sunset, under its name.
  ///
  /// In zh, this message translates to:
  /// **'{from} 日落 – {to} 日落'**
  String feastSunsets(String from, String to);

  /// No description provided for @feastPassover.
  ///
  /// In zh, this message translates to:
  /// **'逾越節'**
  String get feastPassover;

  /// No description provided for @feastUnleavenedBread.
  ///
  /// In zh, this message translates to:
  /// **'無酵節'**
  String get feastUnleavenedBread;

  /// No description provided for @feastFirstFruits.
  ///
  /// In zh, this message translates to:
  /// **'初熟節'**
  String get feastFirstFruits;

  /// No description provided for @feastPentecost.
  ///
  /// In zh, this message translates to:
  /// **'五旬節'**
  String get feastPentecost;

  /// No description provided for @feastTrumpets.
  ///
  /// In zh, this message translates to:
  /// **'吹角節'**
  String get feastTrumpets;

  /// No description provided for @feastAtonement.
  ///
  /// In zh, this message translates to:
  /// **'贖罪日'**
  String get feastAtonement;

  /// No description provided for @feastTabernacles.
  ///
  /// In zh, this message translates to:
  /// **'住棚節'**
  String get feastTabernacles;

  /// The church's country, whose public holidays the calendar shows; in church settings.
  ///
  /// In zh, this message translates to:
  /// **'國家或地區'**
  String get countryOrRegion;

  /// No description provided for @countryTW.
  ///
  /// In zh, this message translates to:
  /// **'台灣'**
  String get countryTW;

  /// No description provided for @countryHK.
  ///
  /// In zh, this message translates to:
  /// **'香港'**
  String get countryHK;

  /// No description provided for @countryMO.
  ///
  /// In zh, this message translates to:
  /// **'澳門'**
  String get countryMO;

  /// No description provided for @countryCN.
  ///
  /// In zh, this message translates to:
  /// **'中國大陸'**
  String get countryCN;

  /// No description provided for @countrySG.
  ///
  /// In zh, this message translates to:
  /// **'新加坡'**
  String get countrySG;

  /// No description provided for @countryMY.
  ///
  /// In zh, this message translates to:
  /// **'馬來西亞'**
  String get countryMY;

  /// No description provided for @countryUS.
  ///
  /// In zh, this message translates to:
  /// **'美國'**
  String get countryUS;

  /// No description provided for @countryCA.
  ///
  /// In zh, this message translates to:
  /// **'加拿大'**
  String get countryCA;

  /// No description provided for @countryJP.
  ///
  /// In zh, this message translates to:
  /// **'日本'**
  String get countryJP;

  /// No description provided for @countryKR.
  ///
  /// In zh, this message translates to:
  /// **'南韓'**
  String get countryKR;

  /// No description provided for @countryDE.
  ///
  /// In zh, this message translates to:
  /// **'德國'**
  String get countryDE;

  /// No description provided for @countryGB.
  ///
  /// In zh, this message translates to:
  /// **'英國'**
  String get countryGB;

  /// No description provided for @countryAU.
  ///
  /// In zh, this message translates to:
  /// **'澳洲'**
  String get countryAU;

  /// In the 國家或地區 list: none of the countries listed.
  ///
  /// In zh, this message translates to:
  /// **'其他'**
  String get countryOther;

  /// On the About page: where the calendar's holidays come from, as their licences ask.
  ///
  /// In zh, this message translates to:
  /// **'國定假日：行政院人事行政總處（CC BY 4.0）、holidays（MIT）。以色列節期：Hebcal（CC BY 4.0）。'**
  String get holidaySources;

  /// Title of the sheet deleting a 服事項目 that is still on rosters ahead
  ///
  /// In zh, this message translates to:
  /// **'刪除「{name}」'**
  String dutyRemoveTitle(String name);

  /// Switch on that sheet: take the duty off the rosters after today too
  ///
  /// In zh, this message translates to:
  /// **'未來的服事表也移除'**
  String get dutyRemoveAhead;

  /// Under that switch, on
  ///
  /// In zh, this message translates to:
  /// **'今天和以前的不變，排到的同工會收到通知'**
  String get dutyRemoveAheadFooter;

  /// Under that switch, off
  ///
  /// In zh, this message translates to:
  /// **'已經排好的服事表會留著「{name}」'**
  String dutyRemoveKeptFooter(String name);

  /// Header of the days listed on that sheet
  ///
  /// In zh, this message translates to:
  /// **'明天起有 {count} 天'**
  String dutyRemoveFromCount(int count);

  /// Toast, with 復原
  ///
  /// In zh, this message translates to:
  /// **'已刪除「{name}」，也從 {count} 天的服事表移除'**
  String dutyRemovedFromDays(String name, int count);

  /// 復原 refused: a roster was changed since
  ///
  /// In zh, this message translates to:
  /// **'服事表後來改過，沒有復原'**
  String get dutyRemoveUndoChanged;

  /// 安排服事's ⋯ and the title of its sheet
  ///
  /// In zh, this message translates to:
  /// **'移除服事項目'**
  String get planRemoveDuty;

  /// Header: duties the settings do not have that are still on rosters ahead
  ///
  /// In zh, this message translates to:
  /// **'設定裡沒有，服事表上還有'**
  String get planRemoveDutyGone;

  /// Header: the service's duties
  ///
  /// In zh, this message translates to:
  /// **'{service}的服事項目'**
  String planRemoveDutySet(String service);

  /// On a duty's row: how many days have it
  ///
  /// In zh, this message translates to:
  /// **'{count} 天'**
  String planRemoveDutyDays(int count);

  /// Title of the sheet's second step
  ///
  /// In zh, this message translates to:
  /// **'移除「{name}」'**
  String planRemoveDutyTitle(String name);

  /// Ticks every row
  ///
  /// In zh, this message translates to:
  /// **'全選'**
  String get selectAll;

  /// Unticks every row
  ///
  /// In zh, this message translates to:
  /// **'全不選'**
  String get selectNone;

  /// Header of the days to tick
  ///
  /// In zh, this message translates to:
  /// **'明天起排好的服事表'**
  String get planRemoveDutyHeader;

  /// Under the days
  ///
  /// In zh, this message translates to:
  /// **'今天和以前的服事表不會變'**
  String get planRemoveDutyFooter;

  /// Button
  ///
  /// In zh, this message translates to:
  /// **'從 {count} 天移除'**
  String planRemoveDutyFrom(int count);

  /// Toast, with 復原
  ///
  /// In zh, this message translates to:
  /// **'已從 {count} 天移除「{name}」'**
  String planRemovedFromDays(int count, String name);

  /// The sheet with no saved day after today
  ///
  /// In zh, this message translates to:
  /// **'明天起還沒有排好的服事表'**
  String get planRemoveDutyNone;

  /// Toast, with 復原
  ///
  /// In zh, this message translates to:
  /// **'已把 {count} 天的「{from}」改成「{to}」'**
  String importDutyRenamed(int count, String from, String to);

  /// On the page for images shared from another app: how many there are, over their pictures.
  ///
  /// In zh, this message translates to:
  /// **'{count} 張圖片'**
  String sharedImages(int count);

  /// More were shared than are taken at once.
  ///
  /// In zh, this message translates to:
  /// **'一次最多 {max} 張，多的沒有傳過來'**
  String sharedImagesExtra(int max);

  /// Some of the shared files could not be read as images.
  ///
  /// In zh, this message translates to:
  /// **'有 {count} 張圖片打不開，沒有傳過來'**
  String sharedImagesUnreadable(int count);

  /// On the page for a file shared from another app: more were shared with it, and only the first came.
  ///
  /// In zh, this message translates to:
  /// **'一次只能匯入一個檔案，其他的沒有傳過來'**
  String get sharedFileExtra;

  /// Header over the services, one to be picked for the shared images.
  ///
  /// In zh, this message translates to:
  /// **'哪個聚會的服事表'**
  String get sharedImportFor;

  /// Button: has the AI read the shared images into a roster.
  ///
  /// In zh, this message translates to:
  /// **'辨識'**
  String get sharedImportRead;

  /// On the sign-in page, opened by sharing images to the app.
  ///
  /// In zh, this message translates to:
  /// **'登入後就能匯入剛才的圖片'**
  String get sharedImportSignIn;

  /// As sharedImportSignIn, a file having been shared.
  ///
  /// In zh, this message translates to:
  /// **'登入後就能匯入剛才的檔案'**
  String get sharedImportSignInFile;

  /// Images were shared by someone who arranges no roster.
  ///
  /// In zh, this message translates to:
  /// **'能安排服事的人才能匯入服事表，請找教會的管理員'**
  String get sharedImportCannot;

  /// Images were shared by someone in no church yet.
  ///
  /// In zh, this message translates to:
  /// **'要先加入教會，才能匯入服事表。加入後再把圖片分享過來就好。'**
  String get sharedImportNoChurch;

  /// As sharedImportNoChurch, a file having been shared.
  ///
  /// In zh, this message translates to:
  /// **'要先加入教會，才能匯入服事表。加入後再把檔案分享過來就好。'**
  String get sharedImportNoChurchFile;

  /// Button under sharedImportNoChurch, to the page for joining a church.
  ///
  /// In zh, this message translates to:
  /// **'加入教會'**
  String get sharedImportJoin;

  /// Header: duties on the photo the service lacks, each asked once
  ///
  /// In zh, this message translates to:
  /// **'還沒對到的服事項目'**
  String get importDutiesNoMatch;

  /// Sheet title: which of the service's duties a name on the photo is
  ///
  /// In zh, this message translates to:
  /// **'「{name}」是哪一項'**
  String importWhichDuty(String name);

  /// Sheet header under the suggested duties
  ///
  /// In zh, this message translates to:
  /// **'其他服事項目'**
  String get importOtherDuties;

  /// Sheet row and toast: keep the duty as named, on the imported days only
  ///
  /// In zh, this message translates to:
  /// **'只在這幾天加「{name}」'**
  String importOnlyTheseDays(String name);

  /// Under a matched duty answered that way
  ///
  /// In zh, this message translates to:
  /// **'只在這幾天加'**
  String get importOnlyTheseNote;

  /// Toast, with 復原
  ///
  /// In zh, this message translates to:
  /// **'已新增「{role}」到{service}的服事項目'**
  String importDutyAdded(String role, String service);

  /// Header: duties whose saved people the photo replaces
  ///
  /// In zh, this message translates to:
  /// **'會取代原本排的人'**
  String get importReplaces;

  /// Beside 已對到
  ///
  /// In zh, this message translates to:
  /// **'{count} 個'**
  String importMatchedCount(int count);

  /// Under a name added as a 同工 during this import
  ///
  /// In zh, this message translates to:
  /// **'新增同工'**
  String get importAddedStaff;

  /// Under 臨時排 when asking who a name is, and in the picker when nobody has the name searched for
  ///
  /// In zh, this message translates to:
  /// **'只寫名字，不會新增同工'**
  String get importOnceDetail;

  /// The import button while duties or names wait for an answer
  ///
  /// In zh, this message translates to:
  /// **'還有 {count} 項要確認'**
  String importConfirmFirst(int count);

  /// App bar button: look at the photo read; also that page's title
  ///
  /// In zh, this message translates to:
  /// **'照片'**
  String get importPhoto;

  /// App bar button on the import preview: opens the PDF, Word or Excel file read; also the title it is shown under on an iPhone
  ///
  /// In zh, this message translates to:
  /// **'原檔'**
  String get originalFile;

  /// Toast: no app on the phone opens such a file
  ///
  /// In zh, this message translates to:
  /// **'找不到可以開這個檔案的 App'**
  String get originalFileNoApp;

  /// Toast after leaving an import not applied
  ///
  /// In zh, this message translates to:
  /// **'匯入還沒完成'**
  String get importUnfinished;

  /// Its action
  ///
  /// In zh, this message translates to:
  /// **'繼續'**
  String get importContinue;

  /// Row on 照片匯入 while an import waits
  ///
  /// In zh, this message translates to:
  /// **'繼續上次的匯入'**
  String get importContinueLast;

  /// The first to the last day of the waiting import
  ///
  /// In zh, this message translates to:
  /// **'{first}–{last}'**
  String importDateRange(String first, String last);

  /// The import button: how many days will be written
  ///
  /// In zh, this message translates to:
  /// **'匯入 {days} 天'**
  String importApplyDays(int days);

  /// Sheet row: leave this duty of the photo out on every day
  ///
  /// In zh, this message translates to:
  /// **'不匯入「{name}」'**
  String importSkipDuty(String name);

  /// Toast, with 復原
  ///
  /// In zh, this message translates to:
  /// **'{count, plural, =1{1 天的「{name}」不匯入} other{{count} 天的「{name}」都不匯入}}'**
  String importDutySkipped(int count, String name);

  /// Header over the duties left out
  ///
  /// In zh, this message translates to:
  /// **'不匯入的服事項目'**
  String get importDutiesSkipped;

  /// Preview's first row: how many 行事曆活動 the photo had; leads to them
  ///
  /// In zh, this message translates to:
  /// **'讀到 {count} 個活動'**
  String importEventsRead(int count);

  /// Button on a name or duty not matched yet with one suggestion: picks it
  ///
  /// In zh, this message translates to:
  /// **'選{name}'**
  String importPickName(String name);

  /// Screen reader label of that button: what the photo says and what is picked
  ///
  /// In zh, this message translates to:
  /// **'「{from}」選{to}'**
  String importPickFor(String from, String to);

  /// Toast, with 復原: a name on the photo is now this person
  ///
  /// In zh, this message translates to:
  /// **'已把「{from}」改成「{to}」'**
  String importNameChanged(String from, String to);

  /// Menu on 安排服事 and button on 表格 and an event's roster: the roster as plain text on the clipboard; also the sheet's title
  ///
  /// In zh, this message translates to:
  /// **'複製文字'**
  String get rosterCopyText;

  /// First line of the copied text: the service's or event's name
  ///
  /// In zh, this message translates to:
  /// **'{name}服事表'**
  String copyTextTitle(String name);

  /// A line of the copied text: a duty and who serves it, 主題 and the theme, 沒有聚會 and why
  ///
  /// In zh, this message translates to:
  /// **'{label}：{value}'**
  String copyTextLine(String label, String value);

  /// A date line of the copied text with a 特別活動 after it; again for each further one
  ///
  /// In zh, this message translates to:
  /// **'{date}・{tag}'**
  String copyTextTagged(String date, String tag);

  /// 複製文字: the next meeting only
  ///
  /// In zh, this message translates to:
  /// **'下次'**
  String get copyTextNext;

  /// 複製文字: pick which days
  ///
  /// In zh, this message translates to:
  /// **'自訂'**
  String get copyTextPickDates;

  /// 複製文字 sheet's button
  ///
  /// In zh, this message translates to:
  /// **'複製'**
  String get copyTextButton;

  /// Toast once the roster's text is on the clipboard
  ///
  /// In zh, this message translates to:
  /// **'已複製服事表'**
  String get copyTextDone;

  /// 複製文字 preview: nothing this month
  ///
  /// In zh, this message translates to:
  /// **'這個月沒有服事表'**
  String get copyTextNoneThisMonth;

  /// 複製文字 preview: no day from today on
  ///
  /// In zh, this message translates to:
  /// **'接下來沒有服事表'**
  String get copyTextNone;

  /// 複製文字 preview under 自訂 with no day picked
  ///
  /// In zh, this message translates to:
  /// **'還沒選日期'**
  String get copyTextNothingPicked;

  /// Title of the sheet (and the menu item and button that open it) that shares a roster as a picture, text or table
  ///
  /// In zh, this message translates to:
  /// **'分享服事表'**
  String get shareRosterTitle;

  /// 分享服事表: the picture format
  ///
  /// In zh, this message translates to:
  /// **'圖片'**
  String get shareRosterImage;

  /// 分享服事表: the text format
  ///
  /// In zh, this message translates to:
  /// **'文字'**
  String get shareRosterText;

  /// 分享服事表: the spreadsheet table format
  ///
  /// In zh, this message translates to:
  /// **'表格'**
  String get shareRosterTable;

  /// 分享服事表: the row that picks which days
  ///
  /// In zh, this message translates to:
  /// **'範圍'**
  String get shareRosterRange;

  /// 分享服事表 表格: from today through this month
  ///
  /// In zh, this message translates to:
  /// **'到{month}'**
  String shareRosterUntil(String month);

  /// Under the table preview
  ///
  /// In zh, this message translates to:
  /// **'可以貼到 Excel 或 Google 試算表'**
  String get shareRosterPasteHint;

  /// 分享服事表 表格: save the table as a CSV file
  ///
  /// In zh, this message translates to:
  /// **'存成 CSV 檔'**
  String get shareRosterSaveCsv;

  /// Table column: the date
  ///
  /// In zh, this message translates to:
  /// **'日期'**
  String get rosterTableDate;

  /// Table column: the weekday
  ///
  /// In zh, this message translates to:
  /// **'星期'**
  String get rosterTableWeekday;

  /// Table column: the 主題 and 特別活動, or why there is no meeting
  ///
  /// In zh, this message translates to:
  /// **'主題、特別活動'**
  String get rosterTableTopic;

  /// The months of a CSV file name
  ///
  /// In zh, this message translates to:
  /// **'{from}到{to}'**
  String shareRosterFileRange(String from, String to);

  /// 分享服事表 範圍: the next meeting only, with its date
  ///
  /// In zh, this message translates to:
  /// **'下次・{date}'**
  String shareRosterNext(String date);

  /// 分享服事表 範圍: the meetings of today and the six days after, for a service that meets more than once a week
  ///
  /// In zh, this message translates to:
  /// **'接下來 7 天'**
  String get shareRosterNext7Days;

  /// 分享服事表: how many months the range takes in, in its menu
  ///
  /// In zh, this message translates to:
  /// **'{count, plural, other{{count} 個月}}'**
  String shareRosterMonths(int count);

  /// Accessibility label of ‹ by the months shown: turns back 3 or 6 months
  ///
  /// In zh, this message translates to:
  /// **'前 {count} 個月'**
  String shareRosterPrevMonths(int count);

  /// Accessibility label of › by the months shown: turns on 3 or 6 months
  ///
  /// In zh, this message translates to:
  /// **'後 {count} 個月'**
  String shareRosterNextMonths(int count);

  /// 分享服事表 preview: no meeting in the three or six months shown
  ///
  /// In zh, this message translates to:
  /// **'這段時間沒有服事表'**
  String get shareRosterNone;

  /// 分享服事表 preview: more days than two pictures take
  ///
  /// In zh, this message translates to:
  /// **'天數太多，請選短一點的範圍'**
  String get shareRosterTooMany;

  /// 分享服事表 button that shares two pictures at once
  ///
  /// In zh, this message translates to:
  /// **'分享 {count} 張'**
  String shareRosterShareCount(int count);

  /// Under the title on one of two roster pictures: its dates and which one it is
  ///
  /// In zh, this message translates to:
  /// **'{range}（{part}/{count}）'**
  String rosterImagePart(String range, int part, int count);

  /// Dates on a roster picture of days picked: the first and the last
  ///
  /// In zh, this message translates to:
  /// **'{from}－{to}'**
  String rosterImageDates(String from, String to);

  /// Accessibility label of the roster picture in the preview: tapping it shows it full screen
  ///
  /// In zh, this message translates to:
  /// **'以全螢幕檢視'**
  String get shareRosterFullScreen;

  /// No description provided for @heardFromQuestion.
  ///
  /// In zh, this message translates to:
  /// **'你從哪裡知道馬大別忙？'**
  String get heardFromQuestion;

  /// No description provided for @heardFromFriend.
  ///
  /// In zh, this message translates to:
  /// **'朋友或其他教會介紹'**
  String get heardFromFriend;

  /// No description provided for @heardFromChatGroup.
  ///
  /// In zh, this message translates to:
  /// **'LINE 或 WhatsApp 群組'**
  String get heardFromChatGroup;

  /// No description provided for @heardFromSearch.
  ///
  /// In zh, this message translates to:
  /// **'Google 搜尋'**
  String get heardFromSearch;

  /// The app store searched: the phone's own, or both on the web and in the back office
  ///
  /// In zh, this message translates to:
  /// **'{store, select, appStore{App Store 搜尋} googlePlay{Google Play 搜尋} other{App Store 或 Google Play 搜尋}}'**
  String heardFromStoreSearch(String store);

  /// No description provided for @heardFromOther.
  ///
  /// In zh, this message translates to:
  /// **'其他'**
  String get heardFromOther;

  /// No description provided for @heardFromSkip.
  ///
  /// In zh, this message translates to:
  /// **'略過'**
  String get heardFromSkip;

  /// No description provided for @adminHeardFrom.
  ///
  /// In zh, this message translates to:
  /// **'從哪裡知道'**
  String get adminHeardFrom;

  /// 手機主畫面小工具 (#318): how far off a day of serving is, from two days on (今天, 明天 before that). The phone fills the number in, later than this is read, so it is never one
  ///
  /// In zh, this message translates to:
  /// **'{days} 天後'**
  String homeWidgetInDays(String days);

  /// 手機主畫面小工具: the duties of a day when there are more than fit: the first ones joined by listSeparator; count is all of them, others those not named. The phone fills these in
  ///
  /// In zh, this message translates to:
  /// **'{names}等 {count} 項{others, select, other{}}'**
  String homeWidgetMoreDuties(String names, String count, String others);

  /// 手機主畫面小工具, small: under the first duty of a day, how many there are besides it. The phone fills it in
  ///
  /// In zh, this message translates to:
  /// **'另有 {count} 項'**
  String homeWidgetOtherDuties(String count);

  /// 手機主畫面小工具, signed out: the one line on it
  ///
  /// In zh, this message translates to:
  /// **'登入後查看你的服事'**
  String get homeWidgetSignedOut;

  /// 手機主畫面小工具, in no church yet: the one line on it
  ///
  /// In zh, this message translates to:
  /// **'打開 App 加入教會'**
  String get homeWidgetNoChurch;

  /// 手機主畫面小工具, not updated for over 14 days: the one line on it, over linkSourceUpdated
  ///
  /// In zh, this message translates to:
  /// **'打開 App 更新服事'**
  String get homeWidgetStale;
}

class _L10nDelegate extends LocalizationsDelegate<L10n> {
  const _L10nDelegate();

  @override
  Future<L10n> load(Locale locale) {
    return SynchronousFuture<L10n>(lookupL10n(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['de', 'en', 'es', 'it', 'ja', 'ko', 'pt', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_L10nDelegate old) => false;
}

L10n lookupL10n(Locale locale) {
  // Lookup logic when language+script codes are specified.
  switch (locale.languageCode) {
    case 'zh':
      {
        switch (locale.scriptCode) {
          case 'Hans':
            return L10nZhHans();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return L10nDe();
    case 'en':
      return L10nEn();
    case 'es':
      return L10nEs();
    case 'it':
      return L10nIt();
    case 'ja':
      return L10nJa();
    case 'ko':
      return L10nKo();
    case 'pt':
      return L10nPt();
    case 'zh':
      return L10nZh();
  }

  throw FlutterError(
    'L10n.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
