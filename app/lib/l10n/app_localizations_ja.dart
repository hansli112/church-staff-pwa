// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class L10nJa extends L10n {
  L10nJa([String locale = 'ja']) : super(locale);

  @override
  String get appName => 'マルタ、ひと休み';

  @override
  String get tabHome => 'ホーム';

  @override
  String get tabRosters => '奉仕表';

  @override
  String get tabCalendar => 'カレンダー';

  @override
  String get tabSettings => '設定';

  @override
  String get undo => '元に戻す';

  @override
  String get cancel => 'キャンセル';

  @override
  String get save => '保存';

  @override
  String get done => '完了';

  @override
  String get refresh => '更新';

  @override
  String get retry => '再試行';

  @override
  String get search => '検索';

  @override
  String get clear => 'クリア';

  @override
  String get selected => '選択済み';

  @override
  String get close => '閉じる';

  @override
  String get add => '追加';

  @override
  String get delete => '削除';

  @override
  String get edit => '編集';

  @override
  String get deleted => '削除しました';

  @override
  String deletedName(String name) {
    return '$nameを削除しました';
  }

  @override
  String get loadFailed => '読み込めませんでした。接続を確認して、もう一度お試しください。';

  @override
  String get saveFailed => '保存できませんでした。接続を確認して、もう一度お試しください。';

  @override
  String get noPermission => 'この操作を行う権限がありません';

  @override
  String get comingSoon => '準備中です';

  @override
  String get signInWithGoogle => 'Google でログイン';

  @override
  String get signInWithApple => 'Appleでサインイン';

  @override
  String get signInWithEmail => 'メールでログイン';

  @override
  String get copyPageUrl => 'リンクをコピー';

  @override
  String get pageUrlCopied => 'リンクをコピーしました。Safari か Chrome に貼り付けて開いてください。';

  @override
  String get openInSafariTitle => 'Web版は Safari で開いてください';

  @override
  String get openInChromeTitle => 'Web版は Chrome で開いてください';

  @override
  String get openOutsideMenu => '右上の「⋯」をタップ';

  @override
  String get openOutsideChoose => '「外部ブラウザで開く」を選ぶ';

  @override
  String get openOutsideNotFound => '見つからないときは';

  @override
  String get openInChrome => 'Chrome で開く';

  @override
  String get signInWithEmailHere => 'ここでメールでログイン';

  @override
  String get getAppOnPhone => 'スマホではアプリをお使いください';

  @override
  String get orSignInOnWeb => 'またはWebでログイン';

  @override
  String get loginTagline => '「マルタ、マルタ、\nあなたは多くのことに思い悩み、心を乱している。\nしかし、必要なことはただ一つだけである。\nマリアは良い方を選んだ。\nそれを取り上げてはならない。」';

  @override
  String get loginTaglineSource => 'ルカによる福音書 10:41–42（新共同訳）';

  @override
  String loginInvitedTo(String church) {
    return '「$church」に招待されています';
  }

  @override
  String getAppInvited(String church) {
    return '「$church」へのご招待です';
  }

  @override
  String getAppFrom(String store) {
    return '$store からダウンロード';
  }

  @override
  String get getAppThenInvite => 'インストールしたら、もう一度招待リンクをタップしてください';

  @override
  String get getAppThenChurch => 'インストールしたら、もう一度教会の URL をタップしてください';

  @override
  String get useWebVersion => 'Web 版を使う';

  @override
  String get email => 'メールアドレス';

  @override
  String get password => 'パスワード';

  @override
  String get yourName => 'お名前';

  @override
  String get yourFullName => '氏名';

  @override
  String get yourNameFooter => '奉仕表に表示されます。フルネームがおすすめです';

  @override
  String get signIn => 'ログイン';

  @override
  String get register => '新規登録';

  @override
  String get createAccount => 'アカウントを作成';

  @override
  String get haveAccount => 'アカウントをお持ちの方はログイン';

  @override
  String get forgotPassword => 'パスワードを忘れた場合';

  @override
  String resetSent(String email) {
    return 'パスワード再設定のメールを $email に送信しました';
  }

  @override
  String get errInvalidCredential => 'メールアドレスまたはパスワードが正しくありません';

  @override
  String get errEmailInUse => 'このメールアドレスは登録済みです。そのままログインするか、Google でログインしてください。';

  @override
  String get errWeakPassword => 'パスワードは6文字以上にしてください';

  @override
  String get errInvalidEmail => 'メールアドレスの形式が正しくありません';

  @override
  String get errNeedsLink => 'このメールアドレスにはすでにアカウントがあります。以前と同じ方法でログインすると、自動的に連携されます。';

  @override
  String get errTooMany => '試行回数が多すぎます。しばらくしてからもう一度お試しください。';

  @override
  String get errLastAdmin => '教会には管理者が1人以上必要です';

  @override
  String get errNetwork => 'ネットワークに接続できません。確認してもう一度お試しください。';

  @override
  String get errUnknown => 'うまくいきませんでした。もう一度お試しください。';

  @override
  String get nameRequired => '名前を入力してください';

  @override
  String get emailRequired => 'メールアドレスを入力してください';

  @override
  String get verifyEmailTitle => 'メールのリンクをタップしてください';

  @override
  String verifyEmailBody(String email) {
    return '確認メールを $email に送信しました。メール内のリンクをタップすると、この画面は自動で先に進みます。';
  }

  @override
  String get verifyEmailNoMail => '届かない場合は迷惑メールフォルダを確認するか、再送してください';

  @override
  String get verifyResend => '確認メールを再送';

  @override
  String get verifyResent => '再送しました';

  @override
  String get welcomeTitle => '教会に参加する';

  @override
  String get welcomeBody => '教会の管理者に招待リンクをもらってください';

  @override
  String signedInWith(String method) {
    return '$method でログイン中';
  }

  @override
  String get switchAccount => '別のアカウントでログイン';

  @override
  String get createChurch => '新しい教会を作成';

  @override
  String get signOut => 'ログアウト';

  @override
  String get churchName => '教会名';

  @override
  String get createChurchVerifyFirst => '教会を作成するには、メールアドレスの確認が必要です';

  @override
  String get create => '作成';

  @override
  String get errDuplicateName => 'この名前の人がもういます';

  @override
  String joinTitle(String church) {
    return '「$church」に参加';
  }

  @override
  String get join => '参加';

  @override
  String get pasteInviteLink => '招待リンクを貼り付け';

  @override
  String get inviteLinkLabel => '招待リンク';

  @override
  String get pasteContinue => '続ける';

  @override
  String get inviteLinkInName => 'これは招待リンクです。この教会に参加しますか？';

  @override
  String get inviteLinkNo => '消去';

  @override
  String get notInviteLink => '招待リンクではありません';

  @override
  String get errNameIsUrl => '教会名にURLは使えません';

  @override
  String joined(String church) {
    return '「$church」に参加しました';
  }

  @override
  String alreadyMember(String church) {
    return 'すでに「$church」のメンバーです';
  }

  @override
  String get errInviteInvalid => 'この招待が見つかりません。管理者に新しい招待をもらってください。';

  @override
  String get errInviteExpired => 'この招待は期限切れです。管理者に新しい招待をもらってください。';

  @override
  String get errChurchClosed => 'この教会は停止されています';

  @override
  String churchSuspendedTitle(String church) {
    return '「$church」は停止されています';
  }

  @override
  String get churchSuspendedBody => 'ご不明な点は教会の管理者にお問い合わせください';

  @override
  String churchDeletedTitle(String church) {
    return '「$church」は削除されました';
  }

  @override
  String churchDeletedBody(String date) {
    return '$dateまでは管理者が復元できます';
  }

  @override
  String get churchDeletedExpired => '30日を過ぎたため、復元できません';

  @override
  String get closedJoinOther => '別の教会に参加するには、管理者からの招待リンクを開いてください';

  @override
  String get churchUnavailable => 'この教会を開けません';

  @override
  String get churchOfflineTitle => 'オフライン';

  @override
  String get churchOfflineBody => 'オンラインになるとこの教会が開きます';

  @override
  String get restoreChurch => '教会を復元';

  @override
  String get churchRestored => '教会を復元しました';

  @override
  String get switchChurch => '教会を切り替え';

  @override
  String get myServicesTitle => 'これからの奉仕';

  @override
  String get noUpcomingServices => '予定されている奉仕はありません';

  @override
  String get viewRosters => '奉仕表を見る';

  @override
  String get gettingStarted => 'はじめに';

  @override
  String get inviteMembers => 'メンバーを招待';

  @override
  String get gettingStartedInviteBody => '招待リンクを作成して、メンバーに送りましょう';

  @override
  String get gettingStartedServices => '集会を設定';

  @override
  String get gettingStartedServicesBody => '曜日と、割り当てる担当';

  @override
  String get nobodyYet => '未定';

  @override
  String get noServicesConfigured => '集会がまだ設定されていません';

  @override
  String get setUpServices => '集会を設定';

  @override
  String get noRostersAhead => '今後の集会はありません';

  @override
  String get rostersNobodyArranged => 'まだ誰も割り当てられていません';

  @override
  String get rostersStartArranging => '割り当てを始める';

  @override
  String get rostersImportPhoto => '奉仕表を読み込む';

  @override
  String get today => '今日';

  @override
  String get tomorrow => '明日';

  @override
  String get offlineShowingCached => 'オフラインです。前回のデータを表示しています。';

  @override
  String dutyCount(int count) {
    return '担当$count件';
  }

  @override
  String get addDuty => '担当を追加';

  @override
  String get addDutyFirst => '追加する';

  @override
  String get dutyName => '担当名';

  @override
  String get removeDuty => 'この日はこの担当なし';

  @override
  String dutyRemoved(String duty) {
    return '$dutyを外しました';
  }

  @override
  String get swipeToDelete => '左にスワイプして削除';

  @override
  String get holdToMoveSwipeToDelete => '長押しで並べ替え、左にスワイプして削除';

  @override
  String get rosterNote => 'メモ';

  @override
  String get addRosterNote => 'メモを追加';

  @override
  String get rosterHasNote => 'メモあり';

  @override
  String get noteAddFile => 'ファイルを追加';

  @override
  String get noteFilesFooter => 'ファイルは 5 個まで、各 20 MB 以内\n奉仕の 30 日後に自動で削除されます';

  @override
  String noteFileTooBig(String name) {
    return '「$name」は 20 MB を超えています';
  }

  @override
  String noteFileFailed(String name) {
    return '「$name」をアップロードできませんでした';
  }

  @override
  String noteRemoveFile(String name) {
    return '「$name」を削除';
  }

  @override
  String get noteTooManyFiles => 'ファイルは 5 個までです';

  @override
  String dutyUpdated(String duty) {
    return '$dutyを更新しました';
  }

  @override
  String get pickerServes => 'おすすめ';

  @override
  String get pickerOthers => 'ほかのメンバー';

  @override
  String pickerOthersCount(int count) {
    return 'ほかのメンバー（$count）';
  }

  @override
  String get pickerEveryone => 'すべてのメンバー';

  @override
  String get pickerSwapDay => '別の週と交換';

  @override
  String get pickerOne => '1人';

  @override
  String get pickerSeveral => '複数';

  @override
  String get holdReplacePerson => '交代';

  @override
  String pickerOffList(String duty) {
    return '$dutyのリストから外す';
  }

  @override
  String get pickerLeaveEmpty => '空けておく';

  @override
  String pickerAddStaff(String name) {
    return '「$name」をメンバーに追加';
  }

  @override
  String get pickerAddStaffDetail => '参加すると、割り当てた奉仕が引き継がれます';

  @override
  String pickerOnce(String name) {
    return '「$name」を今回だけ入れる';
  }

  @override
  String get pickerSearchHint => 'すべてのメンバーを検索';

  @override
  String get pickerSearchHintGroups => 'メンバーや小グループを検索';

  @override
  String get pickerSearchAddHint => 'メンバーを検索・追加';

  @override
  String get pickerSearchAddHintGroups => 'メンバーや小グループを検索、または追加';

  @override
  String pickerTakeOff(String name, String duty) {
    return '$nameを$dutyのリストから外す';
  }

  @override
  String dutyListRemoved(String duty, String names) {
    return '$dutyのリストから$namesを外しました';
  }

  @override
  String get orderSaved => '順番を更新しました';

  @override
  String get swap => '交換';

  @override
  String swapWith(String duty) {
    return '$dutyを誰と交換しますか？';
  }

  @override
  String get swapWhich => '誰を交換しますか？';

  @override
  String get swapNone => 'ほかの日に交換できる人がいません';

  @override
  String swapped(String a, String b) {
    return '$aと$bを交換しました';
  }

  @override
  String moved(String name, String day) {
    return '$nameを$dayに移動しました';
  }

  @override
  String get emptySlot => '未定';

  @override
  String removeFromDuty(String duty) {
    return '$dutyから外す';
  }

  @override
  String get events => '特別行事';

  @override
  String get eventsUpdated => '特別行事を更新しました';

  @override
  String get customEvent => 'その他の特別行事';

  @override
  String get addEvent => '特別行事を追加';

  @override
  String get eventName => '特別行事の名前';

  @override
  String get eventColor => '色';

  @override
  String get colorName0 => '赤';

  @override
  String get colorName1 => 'オレンジ';

  @override
  String get colorName2 => '黄';

  @override
  String get colorName3 => '緑';

  @override
  String get colorName4 => '青';

  @override
  String get colorName5 => '紫';

  @override
  String get colorName6 => 'ティール';

  @override
  String get colorName7 => 'ピンク';

  @override
  String get colorName8 => 'ライム';

  @override
  String get colorName9 => '茶';

  @override
  String get colorNameGrey => 'グレー';

  @override
  String get eventTheme => 'テーマ';

  @override
  String themeOf(String date) {
    return '$dateのテーマ';
  }

  @override
  String get themeHint => '説教題、聖書箇所…';

  @override
  String get deleteTheme => 'テーマを削除';

  @override
  String get themeUpdated => 'テーマを更新しました';

  @override
  String get themeDeleted => 'テーマを削除しました';

  @override
  String get name => '名前';

  @override
  String get nameSaved => '名前を更新しました';

  @override
  String get language => '言語';

  @override
  String get languageSystem => 'システムに合わせる';

  @override
  String get churchInfo => '教会情報';

  @override
  String get manageChurch => '教会の管理';

  @override
  String get lineCommunity => 'LINE オープンチャット';

  @override
  String get whatsAppGroup => 'WhatsApp グループ';

  @override
  String get followUs => 'フォローする';

  @override
  String get members => 'メンバー';

  @override
  String get invites => '招待';

  @override
  String get notifications => '通知';

  @override
  String get whatsNewTab => '新機能';

  @override
  String get account => 'アカウント';

  @override
  String get about => '「マルタ、ひと休み」について';

  @override
  String get deleteAccount => 'アカウントを削除';

  @override
  String get privacyPolicy => 'プライバシーポリシー';

  @override
  String get cookieSettings => 'Cookie の設定';

  @override
  String get shareUsage => '使用状況を共有';

  @override
  String get shareUsageTitle => '使用状況を共有しますか？';

  @override
  String get shareUsageBody => '同意すると、Google Analytics でアプリの使用状況を測定します。設定は『「マルタ、ひと休み」について』でいつでも変更できます。';

  @override
  String get shareUsageDecline => '同意しない';

  @override
  String get shareUsageAgree => '同意する';

  @override
  String get termsOfService => '利用規約';

  @override
  String get developer => '開発';

  @override
  String get components => 'コンポーネント';

  @override
  String get testCrash => 'クラッシュテスト';

  @override
  String get operatorConsole => '運営コンソール';

  @override
  String get leaveChurch => '教会を退出';

  @override
  String leaveChurchTitle(String church) {
    return '「$church」を退出しますか？';
  }

  @override
  String get leaveChurchBody => '戻るには、もう一度招待してもらう必要があります';

  @override
  String get leaveChurchCalendar => '教会の Google カレンダーはあなたが接続しているため、退出すると接続が解除されます';

  @override
  String get leave => '教会を退出';

  @override
  String leftChurch(String church) {
    return '「$church」を退出しました';
  }

  @override
  String get adminCannotLeave => '退出するには、先に管理者をほかの人に引き継いでください';

  @override
  String get churchLogo => '教会のロゴ';

  @override
  String get uploadLogo => 'ロゴをアップロード';

  @override
  String get changeLogo => 'ロゴを変更';

  @override
  String get logoUploaded => 'ロゴを更新しました';

  @override
  String get logoTooLarge => '画像が大きすぎます。1MB以下の画像を選んでください。';

  @override
  String get logoNotImage => '画像を選んでください';

  @override
  String memberCount(int count) {
    return 'メンバー$count人';
  }

  @override
  String get membersOnlyYou => 'まだほかのメンバーはいません';

  @override
  String get deleteChurch => '教会を削除';

  @override
  String deleteChurchTitle(String church) {
    return '「$church」を削除しますか？';
  }

  @override
  String get deleteChurchBody => 'すべてのメンバーがこの教会を見られなくなります。30日以内なら復元できますが、その後はデータが完全に削除されます。';

  @override
  String get roleAdmin => '管理者';

  @override
  String get role => '役割';

  @override
  String get identityOffice => '事務';

  @override
  String get identityPastor => '牧師';

  @override
  String identityLeadOf(String group) {
    return '$group リーダー';
  }

  @override
  String get identityLead => 'リーダー';

  @override
  String get identityServiceLead => '集会リーダー';

  @override
  String get canAdmin => 'すべて管理できる';

  @override
  String get canOffice => 'すべての奉仕表・行事・メンバーを編集できるが、役割と設定は変更できない';

  @override
  String canServiceLead(String service) {
    return '$serviceの奉仕表を編集し、メンバーを加えたり外したりできる';
  }

  @override
  String get canPastor => '担当する集会の奉仕表を編集し、メンバーを加えたり外したりでき、その人数の記録を見られる';

  @override
  String canMinistryLead(String ministry) {
    return '$ministryの活動を管理し、その奉仕を組む';
  }

  @override
  String get addIdentity => '役割を追加';

  @override
  String pastorRemoved(String name, String service) {
    return '$nameさんを$serviceのリーダーから外しました';
  }

  @override
  String pastorAddedBack(String name, String service) {
    return '$nameさんを$serviceのリーダーに戻しました';
  }

  @override
  String get notifRosterOversightLed => '担当する集会の奉仕表の変更';

  @override
  String identityRemoved(String identity) {
    return '「$identity」を外しました';
  }

  @override
  String identityAdded(String identity) {
    return '「$identity」を追加しました';
  }

  @override
  String get wholeChurch => '教会全体';

  @override
  String get groupsTitle => '集会とミニストリー';

  @override
  String get groupsSub => '担当、リーダー、メンバー';

  @override
  String get ministries => 'ミニストリー';

  @override
  String get addMinistry => 'ミニストリーを追加';

  @override
  String get ministriesFooter => '決まった時間がなく、カレンダーに活動を入れるもの。例：メディア、装飾。';

  @override
  String get ministriesFooterReorder => '決まった時間がなく、カレンダーに活動を入れるもの。例：メディア、装飾。長押しで並べ替え。';

  @override
  String get ministryName => 'ミニストリー名';

  @override
  String get dutyOthers => 'ほかの人';

  @override
  String get dutyTakesMany => '複数人で担当';

  @override
  String get deleteMinistry => 'ミニストリーを削除';

  @override
  String ministryDeleted(String name) {
    return '「$name」を削除しました';
  }

  @override
  String get leads => 'リーダー';

  @override
  String get noLeads => 'リーダーはまだいません';

  @override
  String get assignLead => 'リーダーを指名';

  @override
  String get groupStaff => 'メンバー';

  @override
  String groupStaffTitle(String group) {
    return '$groupのメンバー';
  }

  @override
  String groupStaffCount(int count) {
    return '$count人';
  }

  @override
  String get noGroupStaff => 'メンバーはまだいません';

  @override
  String removeFromGroup(String group) {
    return '$groupから外す';
  }

  @override
  String addedToGroup(String name, String group) {
    return '$nameを$groupのメンバーにしました';
  }

  @override
  String removedFromGroup(String name, String group) {
    return '$nameを$groupから外しました';
  }

  @override
  String get myGroups => '担当しているもの';

  @override
  String get eventGroup => '所属';

  @override
  String eventOfGroup(String group) {
    return '$groupの行事';
  }

  @override
  String get calFilter => '表示と絞り込み';

  @override
  String get calFilterMine => '自分に関係あるもの';

  @override
  String get calFilterAll => 'すべて';

  @override
  String calFilterSummary(String name, int count, int others) {
    String _temp0 = intl.Intl.pluralLogic(
      others,
      locale: localeName,
      other: '',
    );
    return '$name など$count件$_temp0';
  }

  @override
  String calFilterColorChanged(String name, String color) {
    return '$nameを$colorに変更しました';
  }

  @override
  String calFilterSmallGroups(int count) {
    return '$count個の小グループ';
  }

  @override
  String get removeShort => '外す';

  @override
  String removeIdentityLabel(String identity) {
    return '「$identity」を外す';
  }

  @override
  String get moveOutShort => '外す';

  @override
  String removeFromGroupLabel(String name, String group) {
    return '$nameを$groupから外す';
  }

  @override
  String get addGroupStaff => 'メンバーを加える';

  @override
  String get zones => '所属集会と担当';

  @override
  String get removeMember => 'メンバーを外す';

  @override
  String removeMemberTitle(String name) {
    return '$nameさんを外しますか？';
  }

  @override
  String removeConnectorBody(String name) {
    return 'Google カレンダーは$nameさんが接続しているため、外すと接続が解除されます。同期を続けるには、先に自分で接続してください。';
  }

  @override
  String get removeAndDisconnect => '外して接続を解除';

  @override
  String memberRemoved(String name) {
    return '$nameを外しました';
  }

  @override
  String get memberSaved => '保存しました';

  @override
  String get searchMembers => 'メンバーを検索';

  @override
  String get noMembersFound => 'メンバーが見つかりません';

  @override
  String get you => '自分';

  @override
  String get inviteCreate => '招待リンクを作成';

  @override
  String get inviteLinks => '招待リンク';

  @override
  String get inviteChurchOnly => '教会への参加のみ';

  @override
  String get inviteCopy => 'リンクをコピー';

  @override
  String get inviteCopied => '招待リンクをコピーしました';

  @override
  String get copyByHand => '自動でコピーできませんでした。下のテキストを選択してコピーしてください。';

  @override
  String get inviteShare => '共有';

  @override
  String get inviteRevoke => '無効にする';

  @override
  String get inviteRevoked => '無効にしました。このリンクではもう参加できません';

  @override
  String inviteExpiresOn(String date) {
    return '$dateまで有効';
  }

  @override
  String get inviteNone => '招待リンクはまだありません';

  @override
  String inviteMessage(String church, String link) {
    return '「$church」へのご招待です\n$link';
  }

  @override
  String get servicesTitle => '集会';

  @override
  String get serviceAdd => '集会を追加';

  @override
  String get deleteService => '集会を削除';

  @override
  String deleteServiceTitle(String name) {
    return '「$name」を削除しますか？';
  }

  @override
  String deleteServiceArranged(int count) {
    return '組んである $count 日分の奉仕表も削除されます';
  }

  @override
  String get serviceName => '集会名';

  @override
  String get weekday => '曜日';

  @override
  String dutyPeopleCount(int count) {
    return '$count人';
  }

  @override
  String get templateDuties => '担当';

  @override
  String get commonEvents => 'よく使う特別行事';

  @override
  String get rename => '名前を変更';

  @override
  String get remove => '外す';

  @override
  String get saved => '保存しました';

  @override
  String get weekday1 => '月曜';

  @override
  String get weekday2 => '火曜';

  @override
  String get weekday3 => '水曜';

  @override
  String get weekday4 => '木曜';

  @override
  String get weekday5 => '金曜';

  @override
  String get weekday6 => '土曜';

  @override
  String get weekday7 => '日曜';

  @override
  String weekdayRange(String from, String to) {
    return '$from〜$to';
  }

  @override
  String get deleteAccountTitle => 'アカウントを削除しますか？';

  @override
  String get deleteAccountBody => 'すべての教会から退出し、アカウントと個人情報は削除されて元に戻せません。奉仕表上の名前は残ります。';

  @override
  String deleteAccountCalendar(String church) {
    return '「$church」の Google カレンダーはあなたが接続しているため、アカウントを削除すると接続が解除されます';
  }

  @override
  String deleteAccountLastAdmin(String churches) {
    return 'あなたは「$churches」の唯一の管理者です。先にほかのメンバーを管理者にしてください。';
  }

  @override
  String deleteAccountChurchesToo(String churches, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '「$churches」にはほかにだれもいないので、アカウントといっしょに削除されます。',
    );
    return '$_temp0';
  }

  @override
  String get goToMembers => 'メンバーを開く';

  @override
  String get accountDeleted => 'アカウントを削除しました';

  @override
  String get adminSearchHint => '教会名または ID';

  @override
  String get adminNoChurches => '教会が見つかりません';

  @override
  String adminChurchCount(int count) {
    return '全$count件';
  }

  @override
  String get adminShowMore => 'さらに表示';

  @override
  String get adminStats => '統計';

  @override
  String get adminChurches => '教会';

  @override
  String get adminRename => '名前を変更';

  @override
  String get adminMakeAdmin => '管理者にする';

  @override
  String get adminRevokeAdmin => '管理者から外す';

  @override
  String adminRevokedAdmin(String name) {
    return '$nameを管理者から外しました';
  }

  @override
  String adminMadeAdmin(String name) {
    return '$nameを管理者にしました';
  }

  @override
  String get adminSuspend => '教会を停止';

  @override
  String get adminReopen => '教会を再開';

  @override
  String adminSuspendTitle(String church) {
    return '「$church」を停止しますか？';
  }

  @override
  String get adminSuspendBody => 'すべてのメンバーにすぐ停止画面が表示されます';

  @override
  String get statusActive => '利用中';

  @override
  String get statusSuspended => '停止中';

  @override
  String get statusDeleted => '削除済み';

  @override
  String get statsUsers => 'ユーザー';

  @override
  String get statsChurches => '教会';

  @override
  String get statsMembers => 'メンバー';

  @override
  String get statsActiveUsers => '7日以内に開いた人';

  @override
  String get statsChurchesEditing => '7日以内に奉仕表を変えた教会';

  @override
  String get statsNone => '統計データはまだありません';

  @override
  String get statsMoreInConsole => '利用状況とエラーの詳細は Firebase コンソールで確認できます';

  @override
  String get notifReminder => '奉仕のリマインダー';

  @override
  String get notifReminderWeeklySub => '毎週月曜に、その週の奉仕をお知らせします';

  @override
  String notifReminderDayBeforeSub(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '奉仕の$days日前にお知らせします',
      one: '奉仕の前日にお知らせします',
    );
    return '$_temp0';
  }

  @override
  String notifReminderBothSub(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '毎週月曜と、奉仕の$days日前',
      one: '毎週月曜と、奉仕の前日',
    );
    return '$_temp0';
  }

  @override
  String get notifReminderWeekly => '毎週月曜';

  @override
  String get notifReminderDaysLead => '奉仕の';

  @override
  String notifReminderDaysTrail(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '日前',
    );
    return '$_temp0';
  }

  @override
  String notifReminderTimeFooter(int first, int last) {
    return '両方選べます。日数は$first〜$last日';
  }

  @override
  String get notifReminderHour => '通知する時刻';

  @override
  String hourMorning(int hour) {
    return '午前$hour時';
  }

  @override
  String get hourMidnight => '午前0時';

  @override
  String hourDawn(int hour) {
    return '午前$hour時';
  }

  @override
  String get hourNoon => '正午';

  @override
  String hourAfternoon(int hour) {
    return '午後$hour時';
  }

  @override
  String hourEvening(int hour) {
    return '午後$hour時';
  }

  @override
  String get notifRosterChange => '奉仕表の変更';

  @override
  String get notifRosterOversight => 'すべての集会の奉仕表の変更';

  @override
  String get notifRosterChangeSub => '奉仕に入ったり外れたりしたとき';

  @override
  String get notifMemberJoined => 'メンバーの参加';

  @override
  String get notifMemberJoinedSub => '誰かが招待で教会に参加したとき';

  @override
  String get notifMemberLeft => 'メンバーの退出';

  @override
  String get notifMemberLeftSub => '誰かが教会を退出したとき';

  @override
  String get notifThisChurch => 'この教会の通知';

  @override
  String get notifPermissionOff => '通知がオフになっています。システムの設定でオンにしてください。';

  @override
  String get notifEnable => '通知をオンにする';

  @override
  String get notifAskTitle => '奉仕に入ったらお知らせします';

  @override
  String get notifAskBody => '奉仕表が変わったときもお知らせし、毎週月曜の夜にはその週の奉仕をお知らせします。';

  @override
  String get notifNextTitle => '奉仕の前に毎回お知らせします';

  @override
  String notifNextBody(String date) {
    return '奉仕表が変わったときもお知らせします。次の奉仕は$dateです。';
  }

  @override
  String get notifNextBodyToday => '奉仕表が変わったときもお知らせします。次の奉仕は今日です。';

  @override
  String get notifSeenByArrangers => '奉仕を割り当てる人は、あなたの通知がオンかどうかを見られます';

  @override
  String notifRosterSeenByArrangers(String kind) {
    return '奉仕を割り当てる人は、あなたの「$kind」の通知がオンかどうかを見られます';
  }

  @override
  String get notifAskLater => 'あとで';

  @override
  String get notifCardHide => '今後表示しない';

  @override
  String get notifOpenSettings => '端末の設定で通知をオンにする';

  @override
  String get notifNotAllowed => '通知がまだオンになっていません。確認が表示されたら「許可」をタップしてください。';

  @override
  String get notifRegisterFailed => '通知の設定が完了していません。次にアプリを開いたときにもう一度試します。';

  @override
  String get notifTroubleTitle => '通知がまだ使えません';

  @override
  String get notifTroubleRetry => 'もう一度試す';

  @override
  String get notifTroubleOther => 'この端末では今、通知をオンにできません。アプリを更新してからもう一度お試しください。';

  @override
  String get pushView => '表示';

  @override
  String nameTaken(String name) {
    return '「$name」という人がもういます';
  }

  @override
  String get staffDuties => '担当';

  @override
  String get joinService => '集会に加える';

  @override
  String leaveService(String service) {
    return '$serviceから外す';
  }

  @override
  String get noneChosen => 'なし';

  @override
  String zoneSwitch(String service) {
    return '$serviceのメンバー';
  }

  @override
  String zoneLeft(String service) {
    return '$serviceの所属から外れました';
  }

  @override
  String renameNoAccount(String name) {
    return '「$name」はアカウントのないメンバーです';
  }

  @override
  String get eventRosterGone => 'この行事の奉仕表が見つかりません';

  @override
  String get eventRoster => '奉仕表';

  @override
  String eventRosterPeople(int count) {
    return '$count人';
  }

  @override
  String get arrangeEventRoster => '奉仕を割り当てる';

  @override
  String get eventNameFirst => '先に名前を入力してください';

  @override
  String get eventRosterEmpty => '担当はまだありません';

  @override
  String get addEventStaff => 'メンバーを追加';

  @override
  String get copyDuties => 'ほかの行事からコピー';

  @override
  String get copyDutiesHeader => 'どの行事の担当をコピーしますか';

  @override
  String get copyDutiesNone => 'ほかの行事の奉仕表はまだありません';

  @override
  String dutiesCopied(int count) {
    return '担当を$count件追加しました';
  }

  @override
  String get noZoneYet => 'まだどの集会にも所属していません。管理者に設定を依頼してください。';

  @override
  String welcomeWaitTitle(String church) {
    return '「$church」へようこそ';
  }

  @override
  String get welcomeWaitBody => '管理者が集会に加えると、奉仕表が見られるようになります。';

  @override
  String get waitsForZone => '所属集会が未設定';

  @override
  String waitingForZone(int count) {
    return '$count人のメンバーの所属集会が未設定です';
  }

  @override
  String get inviteZones => '参加後にメンバーになる集会';

  @override
  String get inviteZonesFooter => '選ばない場合、集会に加えるまで相手は奉仕表を見られません。';

  @override
  String get photoImport => '奉仕表の読み込み';

  @override
  String get photoImportAction => '奉仕表の読み込み';

  @override
  String get photoIntro => '写真、PDF、Word、Excel を AI が読み取ります';

  @override
  String photoRemaining(int count) {
    return '今月はあと$count回・毎月1日にリセット';
  }

  @override
  String get photoTake => '写真を撮る';

  @override
  String get photoPick => '写真を選ぶ';

  @override
  String get photoPickFile => 'ファイルを選ぶ';

  @override
  String get filePdfTooLarge => 'PDF が 20 MB を超えています。スクリーンショットをお使いください。';

  @override
  String get fileOfficeTooLarge => 'Word、Excel が 10 MB を超えています。PDF で保存し直してください。';

  @override
  String get fileTooMuch => 'ファイルの内容が多すぎます。奉仕表だけを残して、もう一度お試しください。';

  @override
  String get fileTooManyPages => 'ファイルが 10 ページを超えています。奉仕表のページだけを残してください。';

  @override
  String get fileLocked => 'ファイルにパスワードがかかっています。解除するか、スクリーンショットをお使いください。';

  @override
  String get fileUnreadable => 'ファイルを開けません。別のファイルかスクリーンショットをお使いください。';

  @override
  String get fileFailed => '読み取れませんでした。鮮明なスクリーンショットでお試しください。';

  @override
  String get fileOfficeUnavailable => '現在 Word、Excel は読み取れません。PDF で保存してお試しください。';

  @override
  String photoRecognizing(String elapsed) {
    return '読み取り中・$elapsed経過';
  }

  @override
  String get photoRecognizingHint => '通常は1分ほどかかります';

  @override
  String photoStillRecognizing(String elapsed) {
    return 'まだ読み取り中・$elapsed経過';
  }

  @override
  String get photoStillRecognizingHint => 'いつもより時間がかかっています。もう少しお待ちください';

  @override
  String photoChurchLimit(int limit) {
    return '今月の$limit回を使い切りました。来月1日に戻ります。';
  }

  @override
  String get photoPlatformOff => 'AI の読み取りは今月停止しています。来月に再開します。';

  @override
  String get photoTooLarge => '写真が大きすぎます。表の部分だけに切り抜いて、もう一度お試しください。';

  @override
  String get photoFailed => '読み取れませんでした。もっと鮮明な写真でお試しください。';

  @override
  String get photoUnavailable => 'AI の読み取りは現在利用できません。しばらくしてからお試しください。';

  @override
  String get importPreview => 'プレビュー';

  @override
  String importFixFirst(int count) {
    return 'あと$countか所を修正';
  }

  @override
  String get importNoDay => '日付が読み取れません';

  @override
  String importWhoIs(String name) {
    return '「$name」は誰？';
  }

  @override
  String get importAddAllStaff => '見つからない人をメンバーに追加';

  @override
  String importApplied(int count) {
    return '$count日分を読み込みました';
  }

  @override
  String importEventsHeader(int count) {
    return '予定　$count件を選択中';
  }

  @override
  String get importEventOnCalendar => 'カレンダーに登録済み';

  @override
  String get importEventNoDate => '日付を読み取れませんでした';

  @override
  String get importSkipEvent => 'この予定は読み込まない';

  @override
  String importApplyBoth(int days, int events) {
    return '$days日分と予定$events件を読み込む';
  }

  @override
  String importApplyEvents(int events) {
    return '予定$events件を読み込む';
  }

  @override
  String importAppliedBoth(int days, int events) {
    return '$days日分と予定$events件を読み込みました';
  }

  @override
  String importAppliedEvents(int events) {
    return '予定$events件を読み込みました';
  }

  @override
  String importEventsFailed(String names) {
    return '読み込めなかった予定：$names';
  }

  @override
  String get importNothing => '奉仕表から今後の日付が読み取れませんでした';

  @override
  String get importNotInList => '名簿にない人です（書かれたとおりに記入し、アカウントにはつながっていません）';

  @override
  String importNear(String names) {
    return '名簿に似た名前があります：$names';
  }

  @override
  String get importAmbiguous => '誰なのか特定できません（アカウントにはつながっていません）';

  @override
  String get importUnknownDuties => 'この集会にない担当です';

  @override
  String get importPastDays => '過ぎた日付のため読み込んでいません';

  @override
  String get importBadRows => '読み取れなかったデータ';

  @override
  String get jsonHint => 'AI の返答をそのまま貼り付け';

  @override
  String get next2 => 'プレビュー';

  @override
  String get calConnect => 'Google カレンダーに接続';

  @override
  String get calReconnect => '再接続';

  @override
  String get calNeedsReconnectStaff => '現在カレンダーを読み込めません。管理者に再接続を依頼してください。';

  @override
  String get calPickCalendar => '使うカレンダーを選択';

  @override
  String get calDisconnect => '接続を解除';

  @override
  String get calDisconnectTitle => 'Google カレンダーの接続を解除しますか？';

  @override
  String get calDisconnectBody => 'アプリで追加した行事と奉仕を割り当てた行事は残ります。その他の Google カレンダーの行事は表示されなくなります。';

  @override
  String get calConnectNote => '読み書きするのは選んだカレンダーだけです';

  @override
  String get calConnectScopes => 'Google の画面で、すべての権限にチェックを入れてください';

  @override
  String get calConnectNoteCard => '教会で使っていれば、つなげられます';

  @override
  String get calReconnectGoogle => 'Google カレンダーに再接続';

  @override
  String get calReconnectNote => '認証が切れています。再接続すると自動で同期します。';

  @override
  String get calConnectorLeft => '接続した人が管理者ではなくなりました';

  @override
  String get calConnectorOut => '接続した人が教会を退出しました';

  @override
  String get calConnectorWithdrew => '接続した人が接続を解除しました';

  @override
  String get calTakeOver => '自分が接続する';

  @override
  String get calTakeOverTitle => '自分で Google カレンダーに接続';

  @override
  String calTakeOverAccountNote(String calendar) {
    return '別のアカウントを使う場合は、先に Google カレンダーで「$calendar」をそのアカウントと共有し、権限は「予定の詳細を変更、表示可能」を選んでください';
  }

  @override
  String calTakeOverNote(String calendar) {
    return '読み書きするのは「$calendar」だけです';
  }

  @override
  String calTakeOverReadonly(String calendar) {
    return 'このアカウントでは「$calendar」を編集できません';
  }

  @override
  String get calStillSyncing => 'カレンダーの同期は続いています';

  @override
  String get calOtherAccount => '別のアカウントを使う';

  @override
  String get calTakenOver => 'Google カレンダーの接続をあなたに切り替えました';

  @override
  String calConnectedBy(String name) {
    return '$nameさんが接続';
  }

  @override
  String get calConnectedByYou => 'あなたが接続';

  @override
  String get calNotAdminNote => 'あなたは管理者ではなくなりましたが、教会のカレンダーは引き続きこのアカウントで同期しています';

  @override
  String get calPickNote => '選ぶと、行事が Google カレンダーと同期します';

  @override
  String get calStepAccount => '教会の Google アカウントでログイン';

  @override
  String get calStepPermissions => 'すべての権限にチェックを入れる';

  @override
  String get calStepCalendar => '教会用のカレンダーを選ぶ';

  @override
  String get calStepCalendarNote => '個人用は選ばないでください。行事はメンバー全員に見えます。';

  @override
  String get calGoToGoogle => 'Google のログインへ';

  @override
  String get calNotConnectedYet => 'Google カレンダーはまだ接続されていません';

  @override
  String get calTryAgain => 'もう一度試す';

  @override
  String get calConnectLater => '今はしない';

  @override
  String get googleCalendar => 'Google カレンダー';

  @override
  String get calPrimary => 'アカウントのメインカレンダー';

  @override
  String get calPickFooter => 'このカレンダーの行事はすべてメンバーに見えます';

  @override
  String get calPrimaryTitle => 'アカウントのメインカレンダーを使いますか？';

  @override
  String get calPrimaryBody => '個人の予定も含め、すべての行事がメンバーに見えます';

  @override
  String get calPrimaryUse => '使う';

  @override
  String get calNoEvents => '今月の行事はありません';

  @override
  String calNoEventsFiltered(String filter) {
    return '今月は「$filter」の行事はありません';
  }

  @override
  String get calShowAllEvents => 'すべての行事を表示';

  @override
  String get calNoEventsMine => '今月は自分に関係ある行事はありません';

  @override
  String get calNoEventsThatDay => 'この日の行事はありません';

  @override
  String get calAllDay => '終日';

  @override
  String get calGoogleOnly => 'この行事は Google カレンダーで変更してください';

  @override
  String get calNewEvent => '行事を追加';

  @override
  String get calNewEventGroup => 'どのグループに追加しますか？';

  @override
  String get calEditEvent => '行事を編集';

  @override
  String get calTitle => '行事名';

  @override
  String get calLocation => '場所';

  @override
  String get calStart => '開始';

  @override
  String get calEnd => '終了';

  @override
  String get calDelete => '行事を削除';

  @override
  String calDeleted(String title) {
    return '$titleを削除しました';
  }

  @override
  String get calOutOfDate => 'うまくいきませんでした。カレンダーが変わったばかりです。確認してから、もう一度操作してください。';

  @override
  String get calSaved => '行事を保存しました';

  @override
  String get calRecurThis => 'この行事';

  @override
  String get calRecurFollowing => 'この行事以降';

  @override
  String get calRecurAll => 'すべての行事';

  @override
  String get calRecurDeleteThis => 'この行事を削除';

  @override
  String get calRecurDeleteFollowing => 'この行事以降を削除';

  @override
  String get calRecurDeleteAll => 'すべての行事を削除';

  @override
  String get calRecurSaveTitle => '繰り返しの行事を保存';

  @override
  String get calRecurDeleteTitle => '繰り返しの行事を削除';

  @override
  String get calPrevMonth => '前の月';

  @override
  String get calNextMonth => '次の月';

  @override
  String get prevMeetingDay => '前の集まり';

  @override
  String get nextMeetingDay => '次の集まり';

  @override
  String get calMonthAndList => 'カレンダーとリスト';

  @override
  String get calHideMonth => 'リストのみ';

  @override
  String get calPickMonth => '月を選ぶ';

  @override
  String get calThisMonth => '今月';

  @override
  String get calendarSetting => 'カレンダー';

  @override
  String get support => '「マルタ、ひと休み」を応援';

  @override
  String get supportVerse =>
      'あなたがたの現在のゆとりが彼らの欠乏を補えば、いつか彼らのゆとりもあなたがたの欠乏を補うことになり、こうして釣り合いがとれるのです。「多く集めた者も、余ることはなく、わずかしか集めなかった者も、不足することはなかった」と書いてあるとおりです。';

  @override
  String get supportVerseSource => 'コリントの信徒への手紙二 8:14–15（新共同訳）';

  @override
  String get supportInvite => 'どの教会も無料で使えるように、ゆとりのある方は、サーバー費用を一緒に分かち合ってください。';

  @override
  String get supportTips => '1回の応援';

  @override
  String get supportMonthly => '毎月の応援';

  @override
  String supportPerMonth(String price) {
    return '$price/月';
  }

  @override
  String get supportRestore => '購入を復元';

  @override
  String get supportRate => '評価で応援する';

  @override
  String supportMonthlyTerms(String store) {
    return '毎月自動で更新されます。$store のサブスクリプション設定からいつでも解約できます。';
  }

  @override
  String get manageSubscription => 'サブスクリプションを管理';

  @override
  String get supportThanks => '応援ありがとうございます';

  @override
  String get supportThanksBody => 'いただいた応援は「マルタ、ひと休み」のサーバー費用にあてます';

  @override
  String get supportPending => '支払いを処理中';

  @override
  String get supportFailed => '支払いは完了していません。請求はされていません。';

  @override
  String get supportUnavailable => '現在ストアに接続できません。しばらくしてからもう一度お試しください。';

  @override
  String get supportComingSoon => 'アプリ内での応援はまもなく始まります';

  @override
  String get supporterBadge => '応援者';

  @override
  String get appIcon => 'アプリのアイコン';

  @override
  String get appIconSupporterOnly => '毎月の応援者はアプリのアイコンを変えられます';

  @override
  String supportMonthlyTermsAndIcons(String store) {
    return '毎月の応援者はアプリのアイコンを変えられます。毎月自動で更新されます。$store のサブスクリプション設定からいつでも解約できます。';
  }

  @override
  String get appIconDefault => '標準';

  @override
  String get appIconGreen => '緑';

  @override
  String get appIconPurple => '紫';

  @override
  String get appIconNight => '夜';

  @override
  String get goHome => 'ホームに戻る';

  @override
  String get churchNotFound => 'この教会が見つかりません';

  @override
  String get churchEntryNotMember => '管理者に招待リンクをもらってください';

  @override
  String get churchUrlCopy => '教会の URL をコピー';

  @override
  String get addToHome => 'ホーム画面に追加';

  @override
  String get addToHomeIosNote => 'iPhone では、追加済みのアイコンは更新されません。名前やロゴを変えたら、アイコンを削除してもう一度追加してください。';

  @override
  String get addToHomeLater => 'あとで';

  @override
  String addToHomeDone(String name) {
    return '追加しました。これからはスマホの「$name」アイコンをタップして開いてください。';
  }

  @override
  String get addToHomeIntro => '次からはホーム画面のアイコンをタップすると奉仕表が開きます';

  @override
  String addToHomeBrowserGuide(String device, String browser) {
    return '$device · $browser の手順';
  }

  @override
  String get addToHomeChooseBrowser => '画面が違いますか？';

  @override
  String get addToHomeChooseGuide => '見たい手順を選択';

  @override
  String get addToHomeSafariLayoutTitle => 'Safari の画面';

  @override
  String get addToHomeSafariLayoutHint => 'ツールバーのボタンに合わせて選んでください';

  @override
  String get addToHomeSafariMoreChoice => '「⋯」が見える';

  @override
  String get addToHomeSafariShareChoice => '共有アイコンが見える';

  @override
  String get addToHomeSafariMoreShare => '「⋯」をタップして「共有」を選択';

  @override
  String get addToHomeSafariDirectShareHint => 'アドレスバーは上でも下でもかまいません。「四角から上向きの矢印」のアイコンを探してください。';

  @override
  String get addToHomeInApp => 'アプリ内ブラウザ';

  @override
  String get addToHomeOtherBrowser => 'その他のブラウザ';

  @override
  String get addToHomeScreenshotNote => 'ブラウザの丸で囲んだボタンをタップしてください';

  @override
  String get addToHomeAddressBar => 'アドレスバー';

  @override
  String get addToHomeChromeShare => 'アドレスバーの横の共有アイコンをタップ';

  @override
  String get addToHomeChromeShareHint => '「⋯」メニューでも「Chrome を共有」でもありません';

  @override
  String get addToHomeChromeScroll => '見つからないときは、共有シートを広げてから下にスクロールしてください';

  @override
  String get addToHomeSafariShare => 'Safari の共有アイコンをタップ';

  @override
  String get addToHomeFirefoxShare => 'アドレスバーの共有アイコンをタップ';

  @override
  String get addToHomeIpadMore => 'iPad でこの項目が見つからない場合は、先に共有シートの「その他」をタップしてください';

  @override
  String get addToHomeSelectAdd => '「ホーム画面に追加」をタップ';

  @override
  String get addToHomeShareMore => 'アイコンが1列しか見えない場合は、先に「さらに表示」をタップしてください。古いバージョンでは下にスクロールします。';

  @override
  String get addToHomeIosConfirm => '「Web アプリとして開く」のスイッチがあればオンのままにして、最後に右上の「追加」をタップしてください';

  @override
  String get addToHomeOpenTitle => 'ホーム画面に戻り、新しいアイコンをタップして開く';

  @override
  String addToHomeMenu(String browser) {
    return '$browser のメニューをタップ';
  }

  @override
  String get addToHomeChromeInstall => 'ホーム画面に追加 → インストール';

  @override
  String get addToHomeChromeInstallHint => '古いバージョンでは「アプリをインストール」と表示されることがあります。「ショートカットを作成」ではなく「インストール」を選んでください。';

  @override
  String get addToHomeFirefoxInstallHint => 'そのあとはスマホの案内に従って追加してください。「ホーム画面に追加」しかない場合は、ブラウザのショートカットが作られるだけのことがあります。';

  @override
  String get addToHomeTrouble => '「ホーム画面に追加」が見つからない場合';

  @override
  String get addToHomeSafariTrouble => '共有シートを上にスワイプして、下のほうのアクションを確認してください。それでも見つからない場合は、いちばん下の「アクションを編集」をタップしてください。';

  @override
  String addToHomeExternalTitle(String browser) {
    return 'まず $browser で開く';
  }

  @override
  String addToHomeExternalHint(String browser) {
    return '教会の URL をコピーし、$browser のアドレスバーに貼り付けて開いてから、手順を続けてください';
  }

  @override
  String get addToHomeEmbeddedHint => 'アプリの中でページを見ています。先にスマホのブラウザに切り替えてください。';

  @override
  String get addToHomeUnknownHint => '下の方法をお試しください';

  @override
  String addToHomeCopiedForBrowser(String browser) {
    return 'コピーしました。$browser を開いてアドレスバーに貼り付けてください。';
  }

  @override
  String get addToHomePhoneOnly => 'スマホで教会の URL を開いてから、ホーム画面に追加してください';

  @override
  String get addToHomeNotificationsAfter => 'ホーム画面から開いたら、「設定」で通知をオンにすると奉仕の通知が届きます';

  @override
  String get addToHomeIosShare => '共有';

  @override
  String get addToHomeIosAdd => '追加';

  @override
  String addToHomeIosOpen(String name) {
    return 'スマホの「$name」アイコンをタップして開き、もう一度ログインしてください';
  }

  @override
  String get addToHomeAndroidAdd => 'ホーム画面に追加';

  @override
  String get addToHomeAndroidInstall => 'インストール';

  @override
  String addToHomeAndroidOpen(String name) {
    return 'スマホの「$name」アイコンをタップして開いてください';
  }

  @override
  String get addToHomeCardBody => 'タップひとつで開けて、奉仕の通知も届きます';

  @override
  String get addToHomeCardHide => '今後表示しない';

  @override
  String get notifNeedsHomeScreen => '通知を受け取るには、先にホーム画面に追加してください';

  @override
  String get churchLink => 'ホームのリンク';

  @override
  String get churchLinkNone => '未設定';

  @override
  String get churchLinkTitle => 'タイトル';

  @override
  String get churchLinkBody => '説明（任意）';

  @override
  String get churchLinkUrl => 'リンク';

  @override
  String get churchLinkNeedsTitle => 'タイトルを入力してください';

  @override
  String get churchLinkNeedsHttps => 'https:// で始まるリンクを入力してください';

  @override
  String get churchLinkRemove => 'ホームのリンクを外す';

  @override
  String get churchLinkRemoved => 'ホームのリンクを外しました';

  @override
  String get churchLinkOpens => 'ブラウザで開く';

  @override
  String get linkSource => '毎日自動で更新（任意）';

  @override
  String get linkSourceUrl => '内容の URL（JSON）';

  @override
  String get linkFetchTime => '毎日の更新時刻';

  @override
  String get linkSourceFooter => '設定した時刻に毎日、その日の内容に置き換えます。';

  @override
  String get linkSourceFormat => '形式の説明';

  @override
  String linkSourceUpdated(String time) {
    return '前回の更新：$time';
  }

  @override
  String linkSourceFailed(String reason) {
    return '前回は取得できませんでした：$reason';
  }

  @override
  String linkSourceFetched(String title) {
    return '保存しました。「$title」を取得しました。';
  }

  @override
  String get linkErrTimeout => '相手のサイトが30秒以内に応答しませんでした';

  @override
  String get linkErrTooLarge => '内容が64KBを超えています';

  @override
  String get linkErrBadFormat => '内容が date、title、body、link のそろった JSON ではありません';

  @override
  String get linkErrNotHttps => 'URL またはリダイレクト先が https ではありません';

  @override
  String linkErrHttp(String status) {
    return '相手のサイトがエラーを返しました（$status）';
  }

  @override
  String get linkErrNetwork => '相手のサイトに接続できません';

  @override
  String get linkErrUnknown => '原因不明です。もう一度お試しください。';

  @override
  String get webhook => 'ほかのシステムと連携';

  @override
  String get webhookRowSub => 'たとえば変更を LINE グループに転送';

  @override
  String get webhookUrl => 'Webhook URL';

  @override
  String get webhookNeedsHttps => 'https:// で始まる URL を入力してください';

  @override
  String get webhookCalendar => 'カレンダーの変更';

  @override
  String get webhookCalendarHint => '行事の追加・変更・削除';

  @override
  String get webhookRoster => '奉仕表の変更';

  @override
  String get webhookRosterHint => '数分以内の変更は1件にまとめて送ります';

  @override
  String get webhookWhichEvents => '対象の予定';

  @override
  String get webhookWhichEventsAll => 'すべて';

  @override
  String get webhookEventsAll => 'すべての予定';

  @override
  String webhookWhichEventsCount(int count) {
    return '$count 件';
  }

  @override
  String get webhookWeekly => '毎週の奉仕表';

  @override
  String get webhookWeeklyOff => 'オフ';

  @override
  String get webhookWeeklyFooter => '毎週、この先 7 日間の奉仕表を Webhook URL に送ります';

  @override
  String get webhookWeeklySendNow => '今すぐ送信';

  @override
  String get webhookWeeklySendNowFooter => 'この先 7 日間の奉仕表を今 1 回送ります。毎週の送信はそのままです';

  @override
  String get webhookWeeklySendBusy => '送信中です。少し待ってからもう一度押してください';

  @override
  String get webhookWeeklyDay => '曜日';

  @override
  String webhookWeeklyWeekday(String weekday) {
    return '$weekday日';
  }

  @override
  String webhookWeeklyWhen(String day, String hour) {
    return '$day $hour';
  }

  @override
  String get webhookWeeklyHour => '時間';

  @override
  String get webhookWhen => '送信のタイミング';

  @override
  String get webhookWhenNow => 'すぐ';

  @override
  String webhookWhenDaily(String hour) {
    return '毎日 $hour';
  }

  @override
  String get webhookWhenNowFooter => '変更は数分以内に送ります';

  @override
  String get webhookWhenDailyFooter => '1日の変更を1件にまとめて、この時間に送ります';

  @override
  String get webhookWeeklyServices => 'どの集会';

  @override
  String get webhookFooter =>
      'カレンダーや奉仕表が変わると、「マルタ、ひと休み」が変更内容をこの URL に送ります。週に1回、奉仕表を送ることもできます。n8n や Make などのツールで受け取れば、LINE グループなどに転送できます。';

  @override
  String get webhookGuide => '設定ガイド';

  @override
  String get webhookTest => 'テスト送信';

  @override
  String webhookLast(String time, String result) {
    return '前回の送信：$time・$result';
  }

  @override
  String get webhookOk => '成功';

  @override
  String webhookHttp(String status) {
    return '応答 $status';
  }

  @override
  String get webhookTimeout => 'タイムアウト';

  @override
  String get webhookNetwork => '接続できません';

  @override
  String get webhookRotate => 'シークレットを新しくする';

  @override
  String get webhookRotateTitle => 'シークレットを新しくしますか？';

  @override
  String get webhookRotateMessage => '古いシークレットはすぐに使えなくなります。受信側で新しいものに切り替えてください。';

  @override
  String get webhookRotateAction => '新しくする';

  @override
  String get webhookSecretTitle => '署名シークレット';

  @override
  String get webhookSecretShow => '表示';

  @override
  String get webhookSecretHide => '隠す';

  @override
  String get webhookSecretFooter => 'このシークレットで、通知が「マルタ、ひと休み」から送られたことを確認します';

  @override
  String get webhookCopySecret => 'コピー';

  @override
  String get webhookSecretCopied => 'シークレットをコピーしました';

  @override
  String get webhookSecretChanged => '新しいシークレットに変更しました';

  @override
  String get webhookOff => '連携をやめる';

  @override
  String get webhookOffTitle => '連携をやめますか？';

  @override
  String get webhookOffMessage => 'URL とシークレットは削除され、もう一度設定が必要になります';

  @override
  String get webhookOffAction => 'やめる';

  @override
  String get exportData => 'データをエクスポート';

  @override
  String get exported => 'エクスポートしました';

  @override
  String get exportCsvFile => '奉仕表.csv';

  @override
  String get exportCsvDate => '日付';

  @override
  String get exportCsvService => '集会・行事';

  @override
  String get exportCsvRole => '担当';

  @override
  String get exportCsvPeople => 'メンバー';

  @override
  String get errMoveInvalid => '移行ファイルではありません。正しいファイルを選んだか確認してください。';

  @override
  String get errMoveTooLarge => 'メンバーが2,000人、または奉仕表が20,000件を超えるため、自動で移行できません。GitHub の marthasit で issue を作成してください。';

  @override
  String get moveFromSelfHost => '旧バージョンから移行';

  @override
  String get moveIntro =>
      '旧バージョン（church-staff-pwa）の Cloud Shell で移行コマンドを実行し、できた移行ファイルをアップロードしてください。プレビューを確認すると教会が作成されます。';

  @override
  String get movePickFile => '移行ファイルを選択';

  @override
  String get moveHowTo => '移行ファイルの作り方';

  @override
  String get moveReading => '移行ファイルを読み込み中…';

  @override
  String get moveContents => '移行ファイルの内容';

  @override
  String get moveMembers => 'メンバー';

  @override
  String moveMembersCount(int count) {
    return '$count人';
  }

  @override
  String get moveRosters => '奉仕表';

  @override
  String moveRostersCount(int count) {
    return '$count件';
  }

  @override
  String get moveServices => '集会';

  @override
  String get moveWhoAmI => '旧バージョンでのあなたはどの人ですか？';

  @override
  String get moveWhoAmIFooter => '自分を選ぶと、旧バージョンでの奉仕と小グループがこのアカウントに引き継がれます。選ばないと、旧バージョンのあなたは未ログインのメンバーとして別に残ります。';

  @override
  String get moveCreate => '教会を作成して移行';

  @override
  String moveDone(String church) {
    return '「$church」を作成しました';
  }

  @override
  String get noAccount => 'アカウントなし';

  @override
  String noAccountCount(int count) {
    return '$count人はアカウントがありません';
  }

  @override
  String claimTitle(String church) {
    return '$churchに参加しますか？';
  }

  @override
  String get claimBody => 'これまでの奉仕のデータは「マルタ、ひと休み」に移してあります。';

  @override
  String claimByNameTitle(String name) {
    return '奉仕表の「$name」はあなたですか？';
  }

  @override
  String claimByNameBody(String name) {
    return 'そうであれば、「$name」の奉仕と所属集会があなたに引き継がれます';
  }

  @override
  String claimSmallGroups(String groups) {
    return '小グループ：$groups';
  }

  @override
  String claimServe(String service, String duty) {
    return '$service：$duty';
  }

  @override
  String get claimByNameYes => '私です';

  @override
  String get claimByNameNo => '違います';

  @override
  String claimByNameDone(String name) {
    return '「$name」の奉仕を引き継ぎました';
  }

  @override
  String get claimJoin => '参加';

  @override
  String get claimDecline => '参加しない';

  @override
  String get movedPasswordNote =>
      '旧バージョンから移行したメンバーの方へ：同じメールアドレスで新しくアカウントを登録してください。Google のメールアドレスなら、Google でログインもできます。';

  @override
  String get pendingDelete => 'このデータを削除';

  @override
  String pendingDeleteTitle(String name) {
    return '「$name」のデータを削除しますか？';
  }

  @override
  String get pendingDeleteBody => 'この人はメールアドレスで引き継げなくなります。奉仕表上の名前は残ります。';

  @override
  String get pendingDeleted => '削除しました';

  @override
  String get pendingRenamed => '名前を変更しました';

  @override
  String get claimAskEntry => '奉仕表にもう載っていますか？';

  @override
  String get claimAskPick => '奉仕表のどの人があなたですか？';

  @override
  String claimAskTitle(String name) {
    return '「$name」はあなたですか？';
  }

  @override
  String claimAskBody(String name) {
    return '管理者が確認すると、「$name」の奉仕と所属集会が引き継がれます';
  }

  @override
  String get claimAskSend => '送信';

  @override
  String claimAskWaiting(String name) {
    return 'あなたが「$name」であることを管理者が確認中です';
  }

  @override
  String claimAsksCount(int count) {
    return '$count人が奉仕表に載っていると言っています';
  }

  @override
  String claimAskSays(String name) {
    return '「$name」は自分だと言っています';
  }

  @override
  String get claimAskConfirm => '確認';

  @override
  String claimAskConfirmLabel(String name) {
    return '$nameを確認';
  }

  @override
  String claimAskDenyLabel(String name) {
    return '$nameを却下';
  }

  @override
  String get claimAskDenied => '却下しました';

  @override
  String get mergePending => 'アカウントのないメンバーと統合';

  @override
  String get mergePendingFooter => 'もともと奉仕表に載っていた人なら、統合すると元の奉仕が引き継がれます';

  @override
  String get mergePendingPick => 'アカウントのないメンバーを選択';

  @override
  String mergePendingTitle(String pending, String member) {
    return '$pendingさんと$memberさんは同じ人ですか？';
  }

  @override
  String mergePendingSameName(String name) {
    return 'この2人の$nameさんは同じ人ですか？';
  }

  @override
  String get mergePendingBody => '統合すると元に戻せません';

  @override
  String get presetIdentities => '参加後の役割';

  @override
  String mergePendingIdentities(String name, String identities, String member) {
    return '$nameさんに先に設定した$identitiesが、$memberさんに追加されます';
  }

  @override
  String get mergePendingAction => '統合';

  @override
  String get merged => '統合しました';

  @override
  String get mergeSuggestion => '同じ名前でアカウントのないメンバーがいます';

  @override
  String mergeSuggestionLabel(String name) {
    return '$nameを統合';
  }

  @override
  String get fundingTitle => '今月の応援';

  @override
  String fundingProgress(String available, String target) {
    return '$available / $target';
  }

  @override
  String fundingBalanceShort(String amount) {
    return 'これまでに$amount不足しています';
  }

  @override
  String get fundingBalanceEven => 'これまでの収支はちょうど同じです';

  @override
  String fundingBalanceOver(String amount) {
    return 'これまでに$amountの余りがあります';
  }

  @override
  String fundingBalanceOverMonths(String amount, int months) {
    return 'これまでに$amountの余りがあり、あと約$monthsか月まかなえます';
  }

  @override
  String fundingCarried(String amount) {
    return '前月までの繰越$amountを含む';
  }

  @override
  String get fundingCosts => 'サーバー費用';

  @override
  String fundingTarget(String amount) {
    return '毎月の目標 $amount';
  }

  @override
  String get fundingTargetUpdating => '毎月の目標を更新中…';

  @override
  String get fundingCostsHeader => '費用';

  @override
  String get fundingCostsFooter =>
      '料金が変わったら更新してください。金額は実際に支払った額を入れます。年額は12か月に均等に割り、1回のみの費用は支払った月だけに計上します。月末に支払ったものは翌月にしてもかまいません。名前と金額はサポートページで公開されます。';

  @override
  String get supportRecords => '応援の記録';

  @override
  String supportRecordsMonth(String month, int count) {
    return '$month $count 件';
  }

  @override
  String get supportKindAll => 'すべて';

  @override
  String get supportKindOnce => '1回';

  @override
  String get supportKindMonthly => '毎月';

  @override
  String get paidOnWeb => 'ウェブサイト';

  @override
  String get supportRefunded => '返金済み';

  @override
  String supportMonthSplit(String once, String monthly) {
    return '1回 $once・毎月 $monthly';
  }

  @override
  String get supportRecordsNone => '応援の記録はまだありません';

  @override
  String get fundingMonthsHeader => '最近の数か月';

  @override
  String fundingMonthValue(String received, String target) {
    return '$received / $target';
  }

  @override
  String get costAdd => '項目を追加';

  @override
  String get costEdit => '費用の項目';

  @override
  String get costName => '名前';

  @override
  String get costAmount => '金額';

  @override
  String get costPerMonth => '月額';

  @override
  String get costPerYear => '年額';

  @override
  String get costPerOnce => '1回のみ';

  @override
  String get costPaidMonth => '支払った月（例: 2026-10）';

  @override
  String get costStartMonth => '計上を始める月（例: 2026-11、空欄は 2026-10）';

  @override
  String costValueOnce(String amount) {
    return '$amount・1回のみ';
  }

  @override
  String costValueMonth(String amount) {
    return '$amount・月額';
  }

  @override
  String costValueYear(String amount) {
    return '$amount・年額';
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
  String get fundingWhereItGoes => '毎月の使いみち';

  @override
  String get fundingYearlySplit => '年払いの費用は月割りで表示しています';

  @override
  String get fundingRatesBy => '為替レート：Exchange Rate API';

  @override
  String get fundingSpent => '費用';

  @override
  String get fundingReceivedAll => '受け取った支援';

  @override
  String get fundingDetailShort => '不足';

  @override
  String get fundingDetailOver => '余り';

  @override
  String get importAdvanced => '詳細設定';

  @override
  String get importCopyPrompt => 'AI への指示をコピー';

  @override
  String get importPromptCopied => 'コピーしました。奉仕表と一緒に AI に送り、返ってきた JSON を貼り付けてください';

  @override
  String get importPhotoFormatError => '読み取り結果の形式が正しくありません。もう一度読み取るか、詳細設定の JSON を使ってください。';

  @override
  String get importJsonSyntaxError => 'JSON の形式が正しくありません。AI の返答をそのまま貼り付けてください。';

  @override
  String get importJsonEdit => 'JSON を編集';

  @override
  String get importJsonArrayRequired => 'JSON 配列を入力してください';

  @override
  String get importEditDate => '日付を編集';

  @override
  String get importEditDuty => '担当を編集';

  @override
  String get importDutyLabel => '担当';

  @override
  String get importPeopleLines => '名前';

  @override
  String get importAddEventAction => '特別行事を追加';

  @override
  String get importEditEvent => '特別行事を編集';

  @override
  String get importConflict => '奉仕表が変更されました。差分をもう一度確認してから適用してください。';

  @override
  String get importScopeChanged => '教会またはアカウントが切り替わりました。もう一度読み込んでください。';

  @override
  String importRow(int number) {
    return '$number行目';
  }

  @override
  String get importDateLabel => '日付';

  @override
  String get importDateMissing => 'タップして選択';

  @override
  String get importFixDuty => '担当を修正';

  @override
  String get importPeopleArrayHint => 'people には名前の配列を入力してください';

  @override
  String get importFixEvent => '特別行事を修正';

  @override
  String importChangeDuty(String role, String before, String after) {
    return '$role：$before → $after';
  }

  @override
  String importRemoveEvent(String name) {
    return '特別行事を外す：$name';
  }

  @override
  String importChangedColor(String before, String after) {
    return '$before → $after';
  }

  @override
  String get importNoChange => '割り当ての変更はありません';

  @override
  String get importNoCandidate => '見つかりません';

  @override
  String importCandidates(String names) {
    return 'おすすめ：$names';
  }

  @override
  String get importNamesNoMatch => '未照合の名前';

  @override
  String get importNamesMatched => '照合済み';

  @override
  String get importGuestsHeader => 'メンバーではない人（名前だけ）';

  @override
  String importFromPhoto(String name) {
    return '奉仕表には「$name」';
  }

  @override
  String importAddStaffTitle(int count) {
    return 'メンバー$count人を追加';
  }

  @override
  String get importRepairSettings => '教会の設定を修正（任意）';

  @override
  String get importNoSettingsChange => '今回の割り当てでは、メンバーや教会の設定は変わりません';

  @override
  String importAddConfiguredDuty(String role, String service) {
    return '「$role」を$serviceの担当に追加';
  }

  @override
  String importAddCommonEvent(String name, String service) {
    return '「$name」を$serviceのよく使う特別行事に追加';
  }

  @override
  String importNotCommonEvent(String name) {
    return 'よく使う特別行事に未設定：$name';
  }

  @override
  String get importChangesHeader => '適用する変更';

  @override
  String importSummaryAdd(int count) {
    return '$count件追加';
  }

  @override
  String importSummaryChange(int count) {
    return '$count件変更';
  }

  @override
  String importSummaryReplace(String names) {
    return '$namesを置き換え';
  }

  @override
  String get importBlankHeader => '奉仕表で空欄の担当';

  @override
  String importBlankNone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '空欄$count日、担当なし',
      one: '空欄1日、担当なし',
    );
    return '$_temp0';
  }

  @override
  String importBlankSome(int scheduled, int off) {
    return '未定$scheduled日、担当なし$off日';
  }

  @override
  String importBlankAll(int count) {
    return '未定$count日';
  }

  @override
  String importBlankDays(String role) {
    return '$roleが空欄の日';
  }

  @override
  String importBlankHint(String role) {
    return '$roleが必要な日にチェックを入れてください';
  }

  @override
  String get importBlankOff => '担当なし';

  @override
  String importSummaryDrop(int count) {
    return '$count件は担当なし';
  }

  @override
  String importOffMovedRow(String day) {
    return '集会は$dayに変更';
  }

  @override
  String importOffRead(int count) {
    return '$count人の名前を読み取りました';
  }

  @override
  String get importKeepOriginal => '元のまま';

  @override
  String importKeepToggleLabel(String name) {
    return '$nameの変更を適用';
  }

  @override
  String importRequiredField(String field) {
    return '$fieldを入力してください';
  }

  @override
  String get importColor => '色';

  @override
  String get importIssueRowObject => '各行には日付と担当が必要です';

  @override
  String get importIssueRowFields => '1行に入れられるのは日付、担当、特別行事だけです';

  @override
  String get importIssueDate => '日付は 2026-12-06 のような有効な形式で入力してください';

  @override
  String get importIssueDuplicateDate => '日付が重複しています。1つの行にまとめてください。';

  @override
  String get importIssueDutiesArray => '担当は [ ] で囲んだリストで入力してください';

  @override
  String importIssueDutyFields(int index) {
    return '$index番目の担当に入れられるのは、担当名と担当者の名前だけです';
  }

  @override
  String importIssueRole(int index) {
    return '$index番目の担当には、ほかと重複しない名前を入力してください';
  }

  @override
  String importIssuePeopleArray(int index) {
    return '$index番目の担当の名前は、空白のない名前のリストで入力してください。担当者がいない場合は [] にします。';
  }

  @override
  String importIssueDuplicatePeople(int index) {
    return '$index番目の担当に同じ名前が2回入っています';
  }

  @override
  String get importIssueEventsArray => '特別行事は [ ] で囲んだリストで入力してください';

  @override
  String importIssueEventObject(int index) {
    return '$index番目の特別行事には、名前と色が必要です';
  }

  @override
  String importIssueEventName(int index) {
    return '$index番目の特別行事には、ほかと重複しない名前を入力してください';
  }

  @override
  String importIssueEventColor(int index) {
    return '$index番目の特別行事の色を選んでください';
  }

  @override
  String get appRunningVersion => '現在のバージョン';

  @override
  String appVersionWithFix(String version, int patch) {
    return '$version · 修正 $patch';
  }

  @override
  String get appVersionDevelopment => '開発版（リリース版はまだありません）';

  @override
  String get updateRequiredTitle => '「マルタ、ひと休み」をアップデートしてください';

  @override
  String get updateRequiredBody => 'このバージョンは古くなりました。引き続き使うにはアップデートしてください。';

  @override
  String updateRequiredOpen(String store) {
    return '$store でアップデート';
  }

  @override
  String get updateRequiredWebBody => 'このバージョンは古くなりました。引き続き使うには再読み込みしてください。';

  @override
  String get updateRequiredWebReload => '再読み込み';

  @override
  String get appUpdateCheck => 'アップデートを確認';

  @override
  String get appUpdateChecking => '確認中…';

  @override
  String get appUpdateApply => '再読み込み';

  @override
  String get appUpdateApplying => 'アップデート中…';

  @override
  String get saving => '保存中…';

  @override
  String get notSaved => '未保存';

  @override
  String get appUpdateCurrent => '最新のバージョンです';

  @override
  String get appUpdateReady => '新しいバージョンがあります';

  @override
  String get appUpdateFinishEditing => '保存していない内容があります。保存してから更新してください。';

  @override
  String get appUpdateFinishEditingNote => '先に編集中の内容を保存してください';

  @override
  String get appUpdateFailed => 'アップデートできませんでした。接続を確認して、もう一度お試しください。';

  @override
  String get appUpdateScopeChanged => 'アカウントまたは教会が変わりました。もう一度アップデートを確認してください。';

  @override
  String get appUpdateCheckFirst => '先にアップデートを確認してください';

  @override
  String get rosterShowMore => 'さらに表示';

  @override
  String get rosterShowPrevious => '前の奉仕表';

  @override
  String get rosterNoEarlier => 'これより前の奉仕表はありません';

  @override
  String get pickerGuestNames => '臨時で入った人';

  @override
  String get serviceSettingsSaved => '集会を更新しました';

  @override
  String get serviceSyncOriginalEvent => '元の特別行事';

  @override
  String get serviceSyncOriginalDuty => '元の担当';

  @override
  String serviceFutureSyncTitle(String from, String to) {
    return '「$from」を「$to」に同期';
  }

  @override
  String serviceFutureSyncSaved(int count) {
    return '今後の奉仕表$count件を同期しました';
  }

  @override
  String get serviceSyncFutureRosters => '今後の奉仕表を同期';

  @override
  String get rosterFutureChangesNone => '変更が必要な今後の奉仕表はありません';

  @override
  String get rosterFutureChangesFooter => '変更するのは明日以降の保存済みの奉仕表だけです';

  @override
  String get rosterFutureChangesConflict => '同じ名前の項目がすでにあります。先に調整してください。';

  @override
  String get rosterApplyFutureChanges => '変更を適用';

  @override
  String get rosterRemoveFutureGuest => '今後は入れない';

  @override
  String rosterRemoveFutureGuestTitle(String name) {
    return '今後の奉仕表から「$name」を外す';
  }

  @override
  String rosterFutureGuestRemoved(int count) {
    return '$count日分の奉仕表から外しました';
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
  String get errConflict => 'ほかのメンバーが変更したばかりです。再読み込みしてから、もう一度変更してください。';

  @override
  String get errOfflineReadOnly => 'オフラインです。接続すると保存できます。';

  @override
  String get errTooManyChanges => '一度に変更できる奉仕表は500件までです。何回かに分けて変更してください。';

  @override
  String get errTooManyLedDuties => '担当できる数の上限に達しているため、これ以上奉仕項目を追加できません。';

  @override
  String get errDutyHasLead => 'この奉仕項目にはすでに担当者がいます。';

  @override
  String get undoDone => '元に戻しました';

  @override
  String get undoFailed => '元に戻せませんでした。もう一度お試しください。';

  @override
  String get offlineReadOnlyBanner => 'オフラインです。前回のデータを表示しています。接続すると保存できます。';

  @override
  String get calendarCached => '前回のデータを表示しています';

  @override
  String calendarReadAt(String time) {
    return '$timeに更新';
  }

  @override
  String get calDescription => '行事の説明';

  @override
  String get calDuplicate => '行事を複製';

  @override
  String get calPastEvents => '過去の行事';

  @override
  String get homeUpcomingEvents => '近日の行事';

  @override
  String get homeServicesViewAll => 'すべて見る';

  @override
  String get allServicesTitle => 'すべての奉仕';

  @override
  String get linkErrNotToday => '取得元に今日の内容がまだありません';

  @override
  String linkSourceToday(String reason) {
    return '今日の内容が更新されていません：$reason';
  }

  @override
  String get linkSourceRetry => '今すぐ更新';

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
    return '$name（自分）';
  }

  @override
  String get churchListSeparator => '」「';

  @override
  String dayWithEvents(String day, String events) {
    return '$day、$events';
  }

  @override
  String get dotSeparator => '・';

  @override
  String get churchStatus => '状態';

  @override
  String get timeZone => 'タイムゾーン';

  @override
  String timeZoneChangeTitle(String city) {
    return '$city時間に変更しますか？';
  }

  @override
  String get timeZoneChangeBody => '行事の時刻は新しいタイムゾーンで表示されます。奉仕表の日付は変わりません。';

  @override
  String timeZoneChange(String city) {
    return '$city時間に変更';
  }

  @override
  String churchLocalTime(String city) {
    return '教会の現地時間（$city）';
  }

  @override
  String calendarTimeZoneDiffers(String zone, String city) {
    return 'このカレンダーのタイムゾーンは$zoneで、教会のタイムゾーン（$city）と異なります。カレンダーの時刻は教会のタイムゾーンで表示されます。';
  }

  @override
  String get cityAuckland => 'オークランド';

  @override
  String get citySydney => 'シドニー';

  @override
  String get cityMelbourne => 'メルボルン';

  @override
  String get cityTokyo => '東京';

  @override
  String get citySeoul => 'ソウル';

  @override
  String get cityTaipei => '台北';

  @override
  String get cityHongKong => '香港';

  @override
  String get citySingapore => 'シンガポール';

  @override
  String get cityKualaLumpur => 'クアラルンプール';

  @override
  String get cityLondon => 'ロンドン';

  @override
  String get cityToronto => 'トロント';

  @override
  String get cityNewYork => 'ニューヨーク';

  @override
  String get cityChicago => 'シカゴ';

  @override
  String get cityDenver => 'デンバー';

  @override
  String get cityVancouver => 'バンクーバー';

  @override
  String get cityLosAngeles => 'ロサンゼルス';

  @override
  String get cityBrisbane => 'ブリスベン';

  @override
  String get cityBangkok => 'バンコク';

  @override
  String get cityJakarta => 'ジャカルタ';

  @override
  String get cityBerlin => 'ベルリン';

  @override
  String get cityParis => 'パリ';

  @override
  String get cityPhoenix => 'フェニックス';

  @override
  String get cityHonolulu => 'ホノルル';

  @override
  String get cityGuam => 'グアム';

  @override
  String get cityBeijing => '北京';

  @override
  String get cityManila => 'マニラ';

  @override
  String get cityPerth => 'パース';

  @override
  String get citySaoPaulo => 'サンパウロ';

  @override
  String get cityRome => 'ローマ';

  @override
  String get cityMadrid => 'マドリード';

  @override
  String get cityLisbon => 'リスボン';

  @override
  String get cityBuenosAires => 'ブエノスアイレス';

  @override
  String get signInMethods => 'ログイン方法';

  @override
  String get signInMethodPassword => 'メールアドレスとパスワード';

  @override
  String get linkGoogle => 'Google アカウントを連携';

  @override
  String get linkedGoogle => 'Google アカウントを連携しました';

  @override
  String get linkApple => 'Apple アカウントを連携';

  @override
  String get linkedApple => 'Apple アカウントを連携しました';

  @override
  String get unlink => '連携を解除';

  @override
  String unlinkTitle(String method) {
    return '$method の連携を解除しますか？';
  }

  @override
  String unlinkBody(String email) {
    return '$email でこのアカウントにログインできなくなります';
  }

  @override
  String get errCredentialInUse => 'そのアカウントはすでに「マルタ、ひと休み」に登録されています。連携するには、先にそのアカウントでログインして削除してください。';

  @override
  String get onlineRefundHeader => 'オンライン応援の返金';

  @override
  String get onlineRefundFooter => '綠界（ECPay）の管理画面で返金したら、その支払いの加盟店注文番号を入力すると、サーバー費用から差し引かれます';

  @override
  String get onlineRefundAdd => '返金を差し引く';

  @override
  String get onlineRefundOrderNo => '加盟店注文番号（特店訂單編號）';

  @override
  String get onlineRefundApply => '差し引く';

  @override
  String onlineRefunded(String month, String amount) {
    return '$month から $amount を差し引きました';
  }

  @override
  String get onlineRefundNotFound => 'その注文番号のオンライン応援は見つかりません。綠界の管理画面で番号を確かめてください。';

  @override
  String get photoAiTitle => 'AI で奉仕表を読み取る';

  @override
  String get photoAiBody => '奉仕表と教会のメンバー名簿を Google の Gemini に送って読み取ります。Google がこの内容を AI の学習に使うことはありません。';

  @override
  String get photoAiAgree => '同意して続ける';

  @override
  String onlineRefundAlready(String month) {
    return 'この支払いは $month から差し引き済みです';
  }

  @override
  String get identitySmallGroupLead => '小グループリーダー';

  @override
  String identitySmallGroupLeadOf(String group) {
    return '$groupの小グループリーダー';
  }

  @override
  String canSmallGroupLead(String group) {
    return '$groupの行事を管理し、人数を記録し、メンバーを加えたり外したりできる';
  }

  @override
  String get smallGroups => '小グループ';

  @override
  String get addSmallGroup => '小グループを追加';

  @override
  String get smallGroupName => '小グループ名';

  @override
  String smallGroupOfService(String service) {
    return '$serviceの小グループ';
  }

  @override
  String get smallGroupMeets => '集まる日';

  @override
  String get meetsNotSet => '未設定';

  @override
  String meetsWeekly(String weekday) {
    return '毎週$weekday';
  }

  @override
  String meetsBiweekly(String weekday) {
    return '隔週$weekday';
  }

  @override
  String get meetsEveryWeek => '毎週';

  @override
  String get meetsEveryOtherWeek => '隔週';

  @override
  String get meetsEveryMonth => '毎月';

  @override
  String meetsMonthly(String weeks, String weekday) {
    return '毎月第$weeks$weekday';
  }

  @override
  String meetsWeekOfMonth(int n, String weekday) {
    return '第$n$weekday';
  }

  @override
  String get serviceStartWeek => '始まる週';

  @override
  String get thisWeek => '今週';

  @override
  String get nextWeek => '来週';

  @override
  String get weekAfterNext => '再来週';

  @override
  String get nextMeeting => '次の集まり';

  @override
  String get assignSmallGroupLead => 'リーダーを指名';

  @override
  String get smallGroupLeadUnassigned => '未指名';

  @override
  String get deleteSmallGroup => '小グループを削除';

  @override
  String deleteSmallGroupTitle(String name) {
    return '「$name」を削除しますか？';
  }

  @override
  String smallGroupDeleted(String name) {
    return '「$name」を削除しました';
  }

  @override
  String get attendance => '人数の集計';

  @override
  String get attendanceSub => '集まりの日の21時に、人数を記録する人にお知らせします';

  @override
  String get attendanceHeader => '出席人数';

  @override
  String attendanceCount(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString人';
  }

  @override
  String get attendanceMissing => '未記入';

  @override
  String get attendanceNone => '集まりなし';

  @override
  String get attendanceFill => '人数を入力';

  @override
  String get attendanceCountField => '人数';

  @override
  String get attendanceNote => 'メモ';

  @override
  String get attendanceNewcomersField => '新来者';

  @override
  String get attendanceDecisionsField => '決心者';

  @override
  String attendanceNewcomers(int count) {
    return '新来者 $count';
  }

  @override
  String attendanceDecisions(int count) {
    return '決心者 $count';
  }

  @override
  String get attendanceExtrasOver => '人数より多くはできません';

  @override
  String attendanceNoDuty(String duties) {
    return 'この日は$dutiesの割り当てなし';
  }

  @override
  String get attendanceNoMeeting => '今回は集まりなし';

  @override
  String get attendanceNoDays => '記録する集まりはまだありません';

  @override
  String get attendanceNoMeets => '集まりの日時がまだ未設定';

  @override
  String get attendanceOtherDay => '他の日を入力';

  @override
  String get attendanceOff => 'オフ';

  @override
  String get fill => '入力';

  @override
  String get attendanceListedOnDay => '集まりは当日にここに表示されます';

  @override
  String get attendanceSetFillers => '報告する人を設定';

  @override
  String attendanceOverviewMissing(int count) {
    return '未記入が$count件あります';
  }

  @override
  String get attendanceOverviewDone => 'すべて記録済み';

  @override
  String get attendanceTodayWaiting => '今日の分はまだです';

  @override
  String get attendanceRemind => '知らせる';

  @override
  String get attendanceExport => 'エクスポート';

  @override
  String get attendanceCsvFile => '集会人数.csv';

  @override
  String get attendanceCsvGroup => '集会';

  @override
  String get attendanceCsvCount => '人数';

  @override
  String get attendanceCsvNote => 'メモ';

  @override
  String get rosterTable => '表';

  @override
  String get planWholeTable => '奉仕表全体を見る';

  @override
  String get serveCountsTitle => '奉仕回数';

  @override
  String serveCountsMonths(String from, String to) {
    return '$from〜$to';
  }

  @override
  String get serveCountsAll => 'すべての集会と行事';

  @override
  String serveCountsDays(int days) {
    return '$days日';
  }

  @override
  String serveCountsWeeks(int weeks) {
    return '$weeks週連続';
  }

  @override
  String serveCountsTwice(int duties, int days, String more) {
    String _temp0 = intl.Intl.selectLogic(
      more,
      {
        'true': '$duties件、2件以上の日が$days日',
        'other': '$duties件、2件の日が$days日',
      },
    );
    return '$_temp0';
  }

  @override
  String serveCountsBoth(String weeks, String twice) {
    return '$weeks、$twice';
  }

  @override
  String get serveCountsNone => 'まだ誰も入っていません';

  @override
  String get attendanceRemindSent => '知らせました';

  @override
  String attendanceRemindNobody(String names) {
    return '$namesは通知を受け取れる人がいません';
  }

  @override
  String get attendanceRemindNoOne => '通知を受け取れる人がいません';

  @override
  String attendanceRemindSomeNobody(String names) {
    return '知らせました\n$namesは通知を受け取れる人がいません';
  }

  @override
  String attendanceInfoLabel(String name) {
    return '$nameの報告設定';
  }

  @override
  String get attendanceRemindSetup => '設定';

  @override
  String get attendanceTogether => '一緒に集まった小グループ';

  @override
  String attendanceWith(String name) {
    return '$nameと一緒';
  }

  @override
  String attendanceOf(String name) {
    return '$nameの出席人数';
  }

  @override
  String get attendanceFillers => '報告する人';

  @override
  String get ministryAttendanceFillers => '人数を報告する人';

  @override
  String get gatherings => 'その他の集まり';

  @override
  String get addGathering => 'その他の集まりを追加';

  @override
  String get gatheringName => '名前';

  @override
  String get deleteGathering => 'この集まりを削除';

  @override
  String gatheringDeleted(String name) {
    return '「$name」を削除しました';
  }

  @override
  String get attendancePrevWeek => '前の週';

  @override
  String get attendanceNextWeek => '次の週';

  @override
  String get errRemindedToday => '今日はすでに知らせました';

  @override
  String get errCoverAway => 'その日は奉仕できない人です。ほかの人に頼んでください。';

  @override
  String get errTogetherFilled => '選んだ小グループはその日の人数が記録済みです';

  @override
  String get notifAttendance => '人数の集計のお知らせ';

  @override
  String get notifAttendanceSub => '集まりの日と翌日の21時に、まだ誰も記録していないとき';

  @override
  String get churchEntryCanAsk => '参加を申請すると、管理者が承認したときに参加できます。';

  @override
  String get askToJoin => '参加を申請';

  @override
  String askToJoinTitle(String church) {
    return '$churchへの参加を申請';
  }

  @override
  String get joinNoteLabel => '管理者へのメッセージ（任意）';

  @override
  String get joinNoteHint => '例：賛美チームのミンです';

  @override
  String get joinRequestSent => '申請を送信しました';

  @override
  String get joinRequestPending => '申請を送信しました。管理者が承認すると参加できます。';

  @override
  String welcomeAskedToJoin(String church) {
    return '$churchに参加を申請しました。管理者の承認待ちです。';
  }

  @override
  String get withdrawJoinRequest => '申請を取り消す';

  @override
  String get joinRequestWithdrawn => '申請を取り消しました';

  @override
  String get joinRequestRejected => '今回の申請は承認されませんでした。教会に直接お問い合わせください。';

  @override
  String get askAgain => 'もう一度申請';

  @override
  String get joinVerifyFirst => '参加を申請するには、メールアドレスの確認が必要です';

  @override
  String joinRequestsCount(int count) {
    return '$count人が参加を申請';
  }

  @override
  String joinRequestAskedOn(String date) {
    return '$dateに申請';
  }

  @override
  String get allowJoin => '承認';

  @override
  String get declineJoin => '拒否';

  @override
  String allowJoinLabel(String name) {
    return '$nameの参加を承認';
  }

  @override
  String declineJoinLabel(String name) {
    return '$nameの申請を拒否';
  }

  @override
  String joinAllowedToast(String name) {
    return '$nameが参加しました';
  }

  @override
  String joinDeclinedToast(String name) {
    return '$nameの申請を拒否しました';
  }

  @override
  String get errRequestsClosed => 'この教会は参加申請を受け付けていません。管理者に招待リンクをもらってください。';

  @override
  String get errRequestGone => 'この申請は取り消されたか、期限が切れています';

  @override
  String get takesJoinRequests => '参加申請を受け付ける';

  @override
  String get takesJoinRequestsFooter => 'このリンクを知っている人が申請でき、管理者が承認すると参加します';

  @override
  String get joinRequestLink => '参加申請のリンク';

  @override
  String get joinRequestLinkCopied => 'リンクをコピーしました';

  @override
  String get notifJoinRequest => '参加申請';

  @override
  String get notifJoinRequestSub => '誰かが参加を申請したとき';

  @override
  String get notifListEmpty => '過去30日間の通知はありません';

  @override
  String get notifRead => '既読';

  @override
  String get notifMarkAllRead => 'すべて既読にする';

  @override
  String get notifDeleteAll => 'すべて削除';

  @override
  String get notifSettings => '通知設定';

  @override
  String get notifUnread => '未読';

  @override
  String get notifUnreadLabel => '通知、未読あり';

  @override
  String get notifJustNow => 'たった今';

  @override
  String notifMinutesAgo(int count) {
    return '$count分前';
  }

  @override
  String notifHoursAgo(int count) {
    return '$count時間前';
  }

  @override
  String get planWeeksAction => '編集';

  @override
  String get planWeeksTitle => '奉仕を割り当てる';

  @override
  String get planShowPreviousMonth => '前の月を表示';

  @override
  String planWeeksTitleOne(String duty) {
    return '$dutyを割り当てる';
  }

  @override
  String planNotifyAsk(int count) {
    return '$count人に通知しますか？';
  }

  @override
  String planNotifyOff(int count) {
    return '$count人が通知をオンにしていません';
  }

  @override
  String get planNotifyNow => '通知する';

  @override
  String planNotifyAction(int count) {
    return '$count人に通知';
  }

  @override
  String planUndoTip(String shortcut) {
    return '元に戻す（$shortcut）';
  }

  @override
  String planNotified(int count) {
    return '$count人に通知しました';
  }

  @override
  String planNotifiedLater(int count) {
    return '朝7時に$count人に通知します';
  }

  @override
  String planOpenDay(String day) {
    return '$dayを開く';
  }

  @override
  String pickerMonthCount(int count) {
    return '今月ほかに$count回';
  }

  @override
  String pickerWeeksRunning(int count) {
    return '前の$count週ずっと奉仕';
  }

  @override
  String pickerNotFilled(String names) {
    return '$namesは奉仕できない日をまだ入力していません';
  }

  @override
  String planEmptyCells(int count) {
    return '空き$count件';
  }

  @override
  String pickerSameDay(String what) {
    return '同じ日：$what';
  }

  @override
  String planDutiesThatDay(int count) {
    return 'この日 $count 件の奉仕';
  }

  @override
  String pickerSameService(String duties) {
    return '同じ集会：$duties';
  }

  @override
  String gettingStartedAs(String identity) {
    return 'はじめに · $identity';
  }

  @override
  String get gettingStartedArrange => '奉仕表を組む';

  @override
  String get gettingStartedArrangeBody => '数週間分をまとめて組み、最後に一度だけ通知しましょう';

  @override
  String get gettingStartedArrangeByName => 'メンバーが参加する前でも、名前を入力して組めます';

  @override
  String gettingStartedAddStaff(String group) {
    return '$groupにメンバーを加える';
  }

  @override
  String gettingStartedPlan(String service) {
    return '$serviceの奉仕を組む';
  }

  @override
  String gettingStartedMeets(String group) {
    return '$groupの集まる日を決める';
  }

  @override
  String get gettingStartedAddStaffAny => '集会にメンバーを加える';

  @override
  String get gettingStartedSmallGroups => '小グループを作る';

  @override
  String get gettingStartedSmallGroupsBody => '任意 · リーダーが自分のメンバーを加え、人数を報告します';

  @override
  String get gettingStartedLogoBody => '任意 · 招待ページとホームに表示';

  @override
  String get gettingStartedInviteWaiting => '招待済み、メンバーの参加待ち';

  @override
  String get gettingStartedDone => '完了';

  @override
  String gettingStartedNext(String step) {
    return '次へ：$step';
  }

  @override
  String get gettingStartedHide => '今後表示しない';

  @override
  String get guides => '使い方ガイド';

  @override
  String get howToUse => '使い方';

  @override
  String get discardChangesTitle => '変更を破棄しますか？';

  @override
  String get discardChanges => '変更を破棄';

  @override
  String get keepEditing => '編集を続ける';

  @override
  String get ministryEvents => '活動';

  @override
  String get addAnotherLead => 'リーダーをもう一人指名';

  @override
  String get unavailableTitle => '奉仕できない日';

  @override
  String get phoneCalendar => '奉仕をカレンダーに追加';

  @override
  String get phoneCalendarIphone => 'iPhone のカレンダーに追加';

  @override
  String get phoneCalendarMac => 'Mac のカレンダーに追加';

  @override
  String get phoneCalendarGoogle => 'Google カレンダーを使う';

  @override
  String get phoneCalendarFooter => '奉仕表の変更も反映されますが、すぐには表示されません';

  @override
  String get phoneCalendarReset => 'リンクをリセット';

  @override
  String get phoneCalendarResetFooter => 'リンクを知っている人は誰でもあなたの奉仕を見られます。ほかの人に送らないでください。';

  @override
  String get phoneCalendarResetTitle => 'リンクをリセットしますか？';

  @override
  String get phoneCalendarResetMessage => '古いリンクは使えなくなり、カレンダーをもう一度追加する必要があります';

  @override
  String get phoneCalendarResetAction => 'リセット';

  @override
  String get phoneCalendarResetDone => 'リンクをリセットしました';

  @override
  String get linkCopied => 'リンクをコピーしました';

  @override
  String get phoneCalendarStepSend => 'リンクをパソコンに送る';

  @override
  String get phoneCalendarStepOpen => 'パソコンで Google カレンダーを開く';

  @override
  String get phoneCalendarStepAdd => '左側の「他のカレンダー」の横の + をクリックし、「URL で追加」を選ぶ';

  @override
  String get phoneCalendarStepPaste => 'リンクを貼り付けて「カレンダーを追加」をクリック';

  @override
  String get phoneCalendarGoogleFooter =>
      'スマートフォンの Google カレンダーアプリでは追加できません。パソコンを使ってください。追加するとスマートフォンにも表示されます。奉仕表の変更も反映されますが、すぐには表示されません。';

  @override
  String get memberUnavailable => '奉仕できない日';

  @override
  String get unavailableHint => '日をタップして印をつけます。なぞると数日まとめて。奉仕を割り当てる人だけが見られます。';

  @override
  String get unavailableMarked => '行けない日';

  @override
  String get unavailableNote => '理由';

  @override
  String get unavailableNoteHint => '任意（例：旅行）';

  @override
  String get unavailableNoteFooter => '理由は任意です。奉仕を割り当てる人が選ぶときに見えます';

  @override
  String get unavailableAddNote => '理由を書く';

  @override
  String get unavailableAddNoteAndCan => '理由・できる奉仕を書く';

  @override
  String get unavailableCanDay => 'この日でもできる奉仕';

  @override
  String get unavailableCanDays => 'この期間でもできる奉仕';

  @override
  String unavailableCanDo(String duties) {
    return 'できる奉仕：$duties';
  }

  @override
  String unavailableNoteCanDo(String note, String duties) {
    return '$note・できる奉仕：$duties';
  }

  @override
  String get pickerCanDo => 'この奉仕は可';

  @override
  String pickerCanDoBecause(String note) {
    return '$note・この奉仕は可';
  }

  @override
  String unavailableOverviewCan(String duties) {
    return '$dutiesなら可';
  }

  @override
  String unavailableOverviewCanOn(String day, String duties) {
    return '$dayは$dutiesなら可';
  }

  @override
  String unavailableOverviewCanWrap(String text) {
    return '（$text）';
  }

  @override
  String get unavailableServing => 'この日はすでに奉仕が入っています';

  @override
  String get unavailableServingFooter => '奉仕を割り当てる人には、この日は奉仕できないと表示されます';

  @override
  String unavailableServedTitle(String day, String duties) {
    return '$dayは奉仕が入っています\n$duties';
  }

  @override
  String get unavailableServedMessage => 'この日がだめなら、先に代わりを探すか交換してください。';

  @override
  String unavailableDayServing(String day, String duties) {
    return '$day、奉仕：$duties';
  }

  @override
  String get pickerUnavailable => 'この日は不可';

  @override
  String pickerUnavailableBecause(String note) {
    return 'この日は不可：$note';
  }

  @override
  String swapAway(String name, String day) {
    return '$nameは$dayは不可';
  }

  @override
  String swapAwayBecause(String name, String day, String note) {
    return '$nameは$dayは不可：$note';
  }

  @override
  String swapNotDone(String why) {
    return '$whyため、交換できません';
  }

  @override
  String dutyUpdatedUnavailable(String duty, String names) {
    return '$dutyを更新しました・$namesはこの日は不可';
  }

  @override
  String get planAskUnavailable => '奉仕できない日の入力を依頼';

  @override
  String rosterImageTitle(String service, String month) {
    return '$service $month';
  }

  @override
  String rosterImageChanges(String date, int count) {
    return '$dateの共有後に$countか所変更';
  }

  @override
  String rosterImageUpdated(String date) {
    return '$dateに共有したものの更新版';
  }

  @override
  String rosterImageMarkChanges(String date) {
    return '$dateの共有後の変更を示す';
  }

  @override
  String get share => '共有';

  @override
  String get planAskWhich => 'どの月の分を聞きますか？';

  @override
  String get planAskPick => '最初と最後の月をタップ';

  @override
  String get planMonthArranged => '作成済み';

  @override
  String get planAskStart => '開始';

  @override
  String get planAskEnd => '終了';

  @override
  String planAskNotifyMonths(String months) {
    return '$monthsを依頼する';
  }

  @override
  String planAskConfirm(int count, String months) {
    return '$count人のメンバーに$monthsの奉仕できない日の入力を依頼しますか？';
  }

  @override
  String planAskMonths(String from, String to) {
    return '$from〜$to';
  }

  @override
  String get planAskSend => '依頼する';

  @override
  String get homeUnavailableAsked => '奉仕できない日を入力';

  @override
  String unavailableSendMonth(String month) {
    return '$monthを送信';
  }

  @override
  String unavailableMonthAllFree(String month) {
    return '$monthはどの日も奉仕できます';
  }

  @override
  String unavailableMonthSent(String month) {
    return '$monthは送信済み';
  }

  @override
  String unavailableMonthsLeft(String months) {
    return '未送信：$months';
  }

  @override
  String unavailableHomeLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '未送信があと$countか月',
    );
    return '$_temp0';
  }

  @override
  String get unavailableSent => '送信しました';

  @override
  String unavailableAskedMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'この$countか月を入力してください',
      one: 'この月を入力してください',
    );
    return '$_temp0';
  }

  @override
  String get unavailableSendNote => 'わかる日だけで大丈夫です。送信後も変更できます。';

  @override
  String planAskRound(String months, int count) {
    return '$months・未入力 $count人';
  }

  @override
  String planAskRoundDone(String months) {
    return '$months・全員入力済み';
  }

  @override
  String planAskRoundTitle(String months) {
    return '$monthsの奉仕できない日';
  }

  @override
  String planAskWaiting(int count) {
    return '未入力・$count人';
  }

  @override
  String planAskFilledHeader(int count) {
    return '入力済み・$count人';
  }

  @override
  String planAskDaysOff(String days) {
    return '$days は不可';
  }

  @override
  String get unavailableOverviewTitle => '奉仕できない日';

  @override
  String unavailableOverviewOff(int count) {
    return '不可の日あり・$count人';
  }

  @override
  String unavailableOverviewNoAccount(int count) {
    return 'アカウントなし・$count人';
  }

  @override
  String get unavailableChanged => 'ほかの人が変更したので、最新の内容にしました';

  @override
  String get unavailableHintFor => '日をタップして印をつけます。なぞると数日まとめて。';

  @override
  String unavailableOverviewFree(int count) {
    return 'すべて可・$count人';
  }

  @override
  String planAskDaysOffBecause(String days, String note) {
    return '$days は不可：$note';
  }

  @override
  String planAskPartly(String month) {
    return '$monthまで入力済み';
  }

  @override
  String planAskPartlyDaysOff(String month, String days) {
    return '$monthまで入力済み・$days は不可';
  }

  @override
  String planAskDayWeekday(String date, String weekday) {
    return '$date($weekday)';
  }

  @override
  String get planAskAllFree => 'すべて可';

  @override
  String planAskRemind(int count) {
    return 'この$count人にもう一度依頼';
  }

  @override
  String get notifSwap => '代わり・交換';

  @override
  String get notifSwapSub => '代わり・交換・奉仕できない日の入力';

  @override
  String get notifEvent => 'イベント';

  @override
  String get notifEventSub => 'イベントが追加またはキャンセルされたとき';

  @override
  String get notifNightHold => '夜10時以降の通知は、翌朝7時に届きます';

  @override
  String get swapMenu => '代わり・交換';

  @override
  String get myDutyHere => 'あなたの担当';

  @override
  String get swapAskCover => '行けない';

  @override
  String get swapAskCoverSub => 'その日に空いているリストのメンバーに送られ、最初に「引き受ける」を押した人が担当します';

  @override
  String get swapAskSwap => '別の週と交換';

  @override
  String get swapAskSwapSub => '日とその日の人を選び、相手が受けたら交換します';

  @override
  String get swapAskAnyone => '空いている人に頼む';

  @override
  String get swapAskOne => '一人に頼む';

  @override
  String get swapAskOneSub => '一人を選んで頼み、引き受けてもらえたら交代します';

  @override
  String swapSoon(int days) {
    return '奉仕まであと$days日です。リーダーにも直接伝えてください。';
  }

  @override
  String get swapSoonToday => '今日の奉仕です。リーダーにも直接伝えてください。';

  @override
  String swapPickCoverListed(String duty) {
    return '$dutyのメンバー';
  }

  @override
  String get swapNoOne => 'ほかに頼める人がいません';

  @override
  String swapAskedOne(String name) {
    return '$nameさんに頼みました。引き受けてもらえたら交代します。';
  }

  @override
  String swapPendingOne(String name) {
    return '$nameさんに代わりを頼んでいます。まだ返事はありません。';
  }

  @override
  String swapAskedCover(int count) {
    return '$count人のメンバーに頼みました。引き受けた人がいたら通知します。';
  }

  @override
  String swapAskedSwap(String name) {
    return '$nameさんに頼みました。受けてもらえたら交換します。';
  }

  @override
  String swapPickTitle(String duty) {
    return '$dutyを誰と交換しますか？';
  }

  @override
  String get swapNoDays => 'この先、交換できる人はいません';

  @override
  String get swapPendingCover => '代わりを頼んでいます。まだ引き受けた人はいません。';

  @override
  String swapPendingSwap(String name) {
    return '$nameさんに交換を頼んでいます。まだ返事はありません。';
  }

  @override
  String get swapWithdraw => '取り下げる';

  @override
  String get swapWithdrawn => '取り下げました';

  @override
  String get swapRequestTitle => '代わり・交換';

  @override
  String get swapWaitingForYou => 'あなたへの依頼';

  @override
  String swapCoverAsks(String name) {
    return '$nameさんから代わりを頼まれています';
  }

  @override
  String get homeOpenCovers => 'まだ引き受ける人がいません';

  @override
  String homeCoverLooking(String name) {
    return '$nameさんが代わりを探しています';
  }

  @override
  String swapSwapAsks(String name) {
    return '$nameさんが交換を希望しています';
  }

  @override
  String get swapYouGet => 'あなたの担当';

  @override
  String swapTheyGet(String name) {
    return '$nameさんの担当';
  }

  @override
  String get swapTake => '引き受ける';

  @override
  String get swapAccept => '承諾する';

  @override
  String get swapDecline => '都合が悪い';

  @override
  String get swapTook => '引き受けました';

  @override
  String get swapTraded => '交換しました';

  @override
  String get swapDeclined => '都合が悪いと返事しました';

  @override
  String swapStatusTaken(String name) {
    return '$nameさんが引き受けました';
  }

  @override
  String get swapStatusMine => 'あなたが引き受けました';

  @override
  String swapStatusWithdrawn(String name) {
    return '$nameさんがこの依頼を取り下げました';
  }

  @override
  String get swapStatusVoided => 'この依頼は無効になりました。奉仕表が変わったか、日付が過ぎました。';

  @override
  String get swapStatusDeclined => '都合が悪いと返事しました';

  @override
  String get errSwapClosed => 'この依頼はもう終わっています';

  @override
  String get swapOutCover => '代わりを依頼中';

  @override
  String get swapOutTold => '行けないと伝えた';

  @override
  String get swapToldCover => 'リーダーとメンバーに行けないと伝えました';

  @override
  String get swapOutSwap => '交換を依頼中';

  @override
  String get family => '家族';

  @override
  String familyCount(int count) {
    return '$count 人';
  }

  @override
  String get familyAdd => '家族を追加';

  @override
  String familyMe(String name) {
    return '$name（あなた）';
  }

  @override
  String get familyWaiting => '相手の承認待ち';

  @override
  String get familyFooter => '家族の奉仕もホームに表示されます。アカウントのない家族が奉仕に入ったときも通知します。';

  @override
  String familyMoveOutLabel(String name) {
    return '$nameを家族から外す';
  }

  @override
  String get familyWithdraw => '取り下げる';

  @override
  String familyWithdrawLabel(String name) {
    return '$nameへの招待を取り消す';
  }

  @override
  String familyMovedOut(String name) {
    return '$nameを家族から外しました';
  }

  @override
  String familyMoveOutAsk(String name) {
    return '$nameを家族から外しますか？';
  }

  @override
  String familyTakeOutLabel(String name, String family) {
    return '$nameを$familyの家族から外す';
  }

  @override
  String familyTakeOutAsk(String name, String family) {
    return '$nameを$familyの家族から外しますか？';
  }

  @override
  String familyAsksYou(String name) {
    return '$nameがあなたを家族に追加したいと言っています';
  }

  @override
  String get familyDecline => '断る';

  @override
  String familyDeclineLabel(String name) {
    return '$nameの家族の招待を断る';
  }

  @override
  String familyAcceptLabel(String name) {
    return '$nameの家族の招待を受ける';
  }

  @override
  String get myFamilyServicesTitle => '自分と家族のこれからの奉仕';

  @override
  String serviceDutyCount(int count) {
    return '$count件';
  }

  @override
  String serviceItemCount(int count) {
    return '$count件';
  }

  @override
  String get servicePartNone => 'なし';

  @override
  String get noService => '集会なし';

  @override
  String get noServiceDay => 'この日は集会なし';

  @override
  String noServiceAsk(String day) {
    return '$dayは集会なし？';
  }

  @override
  String noServiceTold(int count) {
    return '割り当て済みの $count 人に通知されます';
  }

  @override
  String noServiceDone(String day) {
    return '$dayは集会なし';
  }

  @override
  String get restoreService => '集会を戻す';

  @override
  String get noServiceReason => '理由';

  @override
  String get noServiceReasonTitle => '集会なしの理由';

  @override
  String get noServiceReasonHint => '年末年始のお休み、合同集会…';

  @override
  String noServiceBecause(String reason) {
    return '集会なし・$reason';
  }

  @override
  String get moveDay => '別の日に変更';

  @override
  String moveDayAsk(String day) {
    return '$dayに変更しますか？';
  }

  @override
  String moveTo(String day) {
    return '$dayに変更';
  }

  @override
  String movedTo(String day) {
    return '$dayに変更';
  }

  @override
  String movedFrom(String day) {
    return '$dayから変更';
  }

  @override
  String get moveBack => '元の日に戻す';

  @override
  String movedBack(String day) {
    return '$dayに戻しました';
  }

  @override
  String get dutyOrderChanged => 'この日の順番を変えました';

  @override
  String get dutyOrderReset => 'この日の順番を戻しました';

  @override
  String get dutyOrderResetAction => '集会の順番に戻す';

  @override
  String moveDayTaken(String day) {
    return '$dayにはすでに集会があります';
  }

  @override
  String moveDayPaused(String day) {
    return '$dayは人数の記録を停止中です';
  }

  @override
  String get moveWhich => 'どの集会ですか？';

  @override
  String movedDays(String from, String to) {
    return '$from→$to';
  }

  @override
  String get holdToReorder => '長押しで並べ替え';

  @override
  String dutyLeadName(String service, String duty) {
    return '$serviceの$duty';
  }

  @override
  String canDutyLead(String service, String duty) {
    return '$serviceの$dutyを組み、そのリストも変更できる';
  }

  @override
  String dutyLeadsCan(int count, String leads, String service, String duty) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$leadsは$serviceの$dutyを組み、そのリストも変更できます',
    );
    return '$_temp0';
  }

  @override
  String dutyOnceLeads(String service, String duty) {
    return '指名すると、リーダーは$serviceの$dutyを組み、そのリストも変更できます';
  }

  @override
  String dutyLeadsLine(String leads) {
    return 'リーダー：$leads';
  }

  @override
  String ministryLeadsCanEvents(int count, String leads) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$leadsはこれらの活動を追加・変更し、奉仕を組めます',
    );
    return '$_temp0';
  }

  @override
  String get ministryOnceLeadsEvents => '指名すると、リーダーはこれらの活動を追加・変更し、奉仕を組めます';

  @override
  String get addAnotherSmallGroupLead => 'リーダーをもう一人指名';

  @override
  String get offering => '献金の集計';

  @override
  String get offeringSub => '集会ごとの献金の合計を記録します。個人別には記録しません。';

  @override
  String get offeringSettings => '献金の設定';

  @override
  String get offeringTypes => '献金の種類';

  @override
  String get offeringAddType => '種類を追加';

  @override
  String get offeringTypeName => '種類の名前';

  @override
  String get offeringCurrency => '通貨';

  @override
  String get offeringWho => '閲覧できる人';

  @override
  String get offeringWhoSub => '管理者と牧師は金額を見られます。事務と会計は別に指定します。';

  @override
  String get offeringOfficeSees => '事務も金額を見られる';

  @override
  String get offeringFinance => '会計';

  @override
  String get offeringNobody => 'なし';

  @override
  String get offeringFilled => '入力済み';

  @override
  String get offeringUnfilled => '未入力';

  @override
  String get offeringNone => '献金なし';

  @override
  String get offeringThisNone => '今回は献金なし';

  @override
  String get offeringConfirmedBy => '確認した人';

  @override
  String get offeringTotal => '合計';

  @override
  String get offeringNoTypes => '先に献金の種類を設定してください';

  @override
  String offeringCurrencyName(String code) {
    String _temp0 = intl.Intl.selectLogic(
      code,
      {
        'TWD': '新台湾ドル',
        'CNY': '人民元',
        'USD': '米ドル',
        'JPY': '日本円',
        'KRW': '韓国ウォン',
        'EUR': 'ユーロ',
        'BRL': 'ブラジルレアル',
        'HKD': '香港ドル',
        'MYR': 'マレーシアリンギット',
        'other': '$code',
      },
    );
    return '$_temp0';
  }

  @override
  String get notifOffering => '献金のお知らせ';

  @override
  String get notifOfferingSub => '集まりの日と翌日の21時に、まだ誰も入力していないとき';

  @override
  String get offeringStats => '統計';

  @override
  String get offeringRow => '献金';

  @override
  String offeringOf(String name) {
    return '$nameの献金';
  }

  @override
  String get statsAverage => '1回の平均';

  @override
  String get statsNoData => 'データなし';

  @override
  String offeringRemindLate(String names, int days) {
    return '$namesは知らせていません。報告する人が入力できるのは直近$days日分だけです';
  }

  @override
  String get offeringFill => '献金を入力';

  @override
  String get offeringExport => 'エクスポート';

  @override
  String offeringStatsWeeks(int count) {
    return '直近$count週';
  }

  @override
  String get offeringCsvFile => '献金.csv';

  @override
  String get offeringCsvDate => '日付';

  @override
  String get offeringCsvGroup => '集会';

  @override
  String get offeringCsvType => '種類';

  @override
  String get offeringCsvAmount => '金額';

  @override
  String get offeringCsvBy => '入力した人';

  @override
  String get offeringStatsMonths => '月別';

  @override
  String get offeringStatsYears => '年別';

  @override
  String get offeringDeletedService => '削除された集会';

  @override
  String offeringTypesFull(int count) {
    return '献金の種類は最大$count個です';
  }

  @override
  String get calNationalHolidays => '祝日';

  @override
  String get calNationalHoliday => '祝日';

  @override
  String get calFeasts => 'イスラエルの祭り';

  @override
  String get holidayObserved => '振替休日';

  @override
  String feastSunsets(String from, String to) {
    return '$from 日没 – $to 日没';
  }

  @override
  String get feastPassover => '過越祭';

  @override
  String get feastUnleavenedBread => '種入れぬパンの祭り';

  @override
  String get feastFirstFruits => '初穂の祭り';

  @override
  String get feastPentecost => '五旬節';

  @override
  String get feastTrumpets => 'ラッパの祭り';

  @override
  String get feastAtonement => '贖罪の日';

  @override
  String get feastTabernacles => '仮庵の祭り';

  @override
  String get countryOrRegion => '国または地域';

  @override
  String get countryTW => '台湾';

  @override
  String get countryHK => '香港';

  @override
  String get countryMO => 'マカオ';

  @override
  String get countryCN => '中国本土';

  @override
  String get countrySG => 'シンガポール';

  @override
  String get countryMY => 'マレーシア';

  @override
  String get countryUS => 'アメリカ合衆国';

  @override
  String get countryCA => 'カナダ';

  @override
  String get countryJP => '日本';

  @override
  String get countryKR => '韓国';

  @override
  String get countryDE => 'ドイツ';

  @override
  String get countryGB => 'イギリス';

  @override
  String get countryAU => 'オーストラリア';

  @override
  String get countryOther => 'その他';

  @override
  String get holidaySources => '祝日：台湾 行政院人事行政総処（CC BY 4.0）、holidays（MIT）。イスラエルの祭り：Hebcal（CC BY 4.0）。';

  @override
  String dutyRemoveTitle(String name) {
    return '「$name」を削除';
  }

  @override
  String get dutyRemoveAhead => '今後の奉仕表からも外す';

  @override
  String get dutyRemoveAheadFooter => '今日とそれ以前は変わりません。担当の人には通知が届きます';

  @override
  String dutyRemoveKeptFooter(String name) {
    return '作成済みの奉仕表には「$name」が残ります';
  }

  @override
  String dutyRemoveFromCount(int count) {
    return '明日以降 $count日';
  }

  @override
  String dutyRemovedFromDays(String name, int count) {
    return '$nameを削除し、$count日分の奉仕表からも外しました';
  }

  @override
  String get dutyRemoveUndoChanged => 'その後に奉仕表が変更されたため、元に戻しませんでした';

  @override
  String get planRemoveDuty => '担当を外す';

  @override
  String get planRemoveDutyGone => '設定にはないが、奉仕表に残っている担当';

  @override
  String planRemoveDutySet(String service) {
    return '$serviceの担当';
  }

  @override
  String planRemoveDutyDays(int count) {
    return '$count日';
  }

  @override
  String planRemoveDutyTitle(String name) {
    return '「$name」を外す';
  }

  @override
  String get selectAll => 'すべて選択';

  @override
  String get selectNone => '選択を解除';

  @override
  String get planRemoveDutyHeader => '明日以降の奉仕表';

  @override
  String get planRemoveDutyFooter => '今日とそれ以前の奉仕表は変わりません';

  @override
  String planRemoveDutyFrom(int count) {
    return '$count日分から外す';
  }

  @override
  String planRemovedFromDays(int count, String name) {
    return '$count日分から$nameを外しました';
  }

  @override
  String get planRemoveDutyNone => '明日以降の奉仕表はまだありません';

  @override
  String importDutyRenamed(int count, String from, String to) {
    return '$count日分の「$from」を「$to」にしました';
  }

  @override
  String sharedImages(int count) {
    return '画像$count枚';
  }

  @override
  String sharedImagesExtra(int max) {
    return '一度に$max枚までです。残りは送信されていません。';
  }

  @override
  String sharedImagesUnreadable(int count) {
    return '開けない画像が$count枚あり、送信されていません';
  }

  @override
  String get sharedFileExtra => '一度に読み込めるファイルは1つだけです。残りは送信されていません。';

  @override
  String get sharedImportFor => 'どの集会の奉仕表ですか';

  @override
  String get sharedImportRead => '読み取る';

  @override
  String get sharedImportSignIn => 'ログインすると、さきほどの画像を読み込めます';

  @override
  String get sharedImportSignInFile => 'ログインすると、さきほどのファイルを読み込めます';

  @override
  String get sharedImportCannot => '奉仕表を読み込めるのは、奉仕を割り当てられる人だけです。教会の管理者に連絡してください。';

  @override
  String get sharedImportNoChurch => '奉仕表を読み込むには、先に教会に参加してください。参加したら、もう一度画像を共有してください。';

  @override
  String get sharedImportNoChurchFile => '奉仕表を読み込むには、先に教会に参加してください。参加したら、もう一度ファイルを共有してください。';

  @override
  String get sharedImportJoin => '教会に参加';

  @override
  String get importDutiesNoMatch => '未照合の担当';

  @override
  String importWhichDuty(String name) {
    return '「$name」はどの担当？';
  }

  @override
  String get importOtherDuties => 'ほかの担当';

  @override
  String importOnlyTheseDays(String name) {
    return 'この日だけ「$name」を追加';
  }

  @override
  String get importOnlyTheseNote => 'この日だけ追加';

  @override
  String importDutyAdded(String role, String service) {
    return '「$role」を$serviceの担当に追加しました';
  }

  @override
  String get importReplaces => '今の担当者と入れ替わる';

  @override
  String importMatchedCount(int count) {
    return '$count件';
  }

  @override
  String get importAddedStaff => '新しいメンバー';

  @override
  String get importOnceDetail => '名前だけを記入し、メンバーは追加しません';

  @override
  String importConfirmFirst(int count) {
    return 'あと$count件を確認';
  }

  @override
  String get importPhoto => '写真';

  @override
  String get originalFile => '元のファイル';

  @override
  String get originalFileNoApp => 'このファイルを開けるアプリが見つかりません';

  @override
  String get importUnfinished => '取り込みが未完了です';

  @override
  String get importContinue => '続ける';

  @override
  String get importContinueLast => '前回の取り込みを続ける';

  @override
  String importDateRange(String first, String last) {
    return '$first～$last';
  }

  @override
  String importApplyDays(int days) {
    return '$days日分を取り込む';
  }

  @override
  String importSkipDuty(String name) {
    return '「$name」は取り込まない';
  }

  @override
  String importDutySkipped(int count, String name) {
    return '$count日分の「$name」は取り込みません';
  }

  @override
  String get importDutiesSkipped => '取り込まない担当';

  @override
  String importEventsRead(int count) {
    return '予定を$count件読み取りました';
  }

  @override
  String importPickName(String name) {
    return '$nameを選ぶ';
  }

  @override
  String importPickFor(String from, String to) {
    return '「$from」に$toを選ぶ';
  }

  @override
  String importNameChanged(String from, String to) {
    return '「$from」を「$to」にしました';
  }

  @override
  String get rosterCopyText => 'テキストをコピー';

  @override
  String copyTextTitle(String name) {
    return '$name 奉仕表';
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
  String get copyTextNext => '次回';

  @override
  String get copyTextPickDates => 'カスタム';

  @override
  String get copyTextButton => 'コピー';

  @override
  String get copyTextDone => '奉仕表をコピーしました';

  @override
  String get copyTextNoneThisMonth => '今月の奉仕表はありません';

  @override
  String get copyTextNone => '今後の奉仕表はありません';

  @override
  String get copyTextNothingPicked => '日付が選ばれていません';

  @override
  String get shareRosterTitle => '奉仕表を共有';

  @override
  String get shareRosterImage => '画像';

  @override
  String get shareRosterText => 'テキスト';

  @override
  String get shareRosterTable => '表';

  @override
  String get shareRosterRange => '期間';

  @override
  String shareRosterUntil(String month) {
    return '$monthまで';
  }

  @override
  String get shareRosterPasteHint => 'Excel や Google スプレッドシートに貼り付けられます';

  @override
  String get shareRosterSaveCsv => 'CSV で保存';

  @override
  String get rosterTableDate => '日付';

  @override
  String get rosterTableWeekday => '曜日';

  @override
  String get rosterTableTopic => 'テーマ・特別行事';

  @override
  String shareRosterFileRange(String from, String to) {
    return '$from～$to';
  }

  @override
  String shareRosterNext(String date) {
    return '次回・$date';
  }

  @override
  String get shareRosterNext7Days => 'この先 7 日間';

  @override
  String shareRosterMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countか月',
    );
    return '$_temp0';
  }

  @override
  String shareRosterPrevMonths(int count) {
    return '前の $count か月';
  }

  @override
  String shareRosterNextMonths(int count) {
    return '次の $count か月';
  }

  @override
  String get shareRosterNone => 'この期間の奉仕表はありません';

  @override
  String get shareRosterTooMany => '日数が多すぎます。短い期間を選んでください。';

  @override
  String shareRosterShareCount(int count) {
    return '$count 枚を共有';
  }

  @override
  String rosterImagePart(String range, int part, int count) {
    return '$range（$part/$count）';
  }

  @override
  String rosterImageDates(String from, String to) {
    return '$from～$to';
  }

  @override
  String get shareRosterFullScreen => 'フルスクリーンで表示';

  @override
  String get heardFromQuestion => 'マルタ、ひと休みをどこで知りましたか？';

  @override
  String get heardFromFriend => '友人やほかの教会の紹介';

  @override
  String get heardFromChatGroup => 'LINE や WhatsApp のグループ';

  @override
  String get heardFromSearch => 'Google 検索';

  @override
  String heardFromStoreSearch(String store) {
    String _temp0 = intl.Intl.selectLogic(
      store,
      {
        'appStore': 'App Store の検索',
        'googlePlay': 'Google Play の検索',
        'other': 'App Store や Google Play の検索',
      },
    );
    return '$_temp0';
  }

  @override
  String get heardFromOther => 'その他';

  @override
  String get heardFromSkip => 'スキップ';

  @override
  String get adminHeardFrom => '知ったきっかけ';

  @override
  String homeWidgetInDays(String days) {
    return '$days日後';
  }

  @override
  String homeWidgetMoreDuties(String names, String count, String others) {
    String _temp0 = intl.Intl.selectLogic(
      others,
      {
        'other': '',
      },
    );
    return '$namesなど$count件$_temp0';
  }

  @override
  String homeWidgetOtherDuties(String count) {
    return 'ほか$count件';
  }

  @override
  String get homeWidgetSignedOut => 'ログインして奉仕の予定を確認';

  @override
  String get homeWidgetNoChurch => 'アプリを開いて教会に参加';

  @override
  String get homeWidgetStale => 'アプリを開いて奉仕の予定を更新';
}
