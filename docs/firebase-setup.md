# Firebase 專案設定

dev、prod 兩個專案都放在 Hans 的**個人 Google 帳號**底下，不放進 dwave.cc organization。

| | 專案 ID | 網址 |
|---|---|---|
| dev | `marthasit-dev` | <https://marthasit-dev.web.app> |
| prod | `marthasit` | <https://marthasit.web.app>（網域買好後換成 `marthasit.app`） |

英文名「Martha, sit」，技術識別一律寫 `marthasit`。prod 不加後綴，因為 ID 會出現在網址和 Google 登入畫面上。

## 一次性準備

```sh
gcloud auth login                              # 個人帳號
gcloud config configurations create martha     # 只給這個專案用的設定
gcloud config set account <個人帳號>
```

Firebase CLI 和管理腳本都透過 `scripts/as-owner.sh` 用這個 gcloud 帳號執行（`scripts/firebase.sh` 是 Firebase CLI 的捷徑），不需要另外 `firebase login`，也不會用到這台機器上 `firebase login` 的其他帳號。

- billing account 只能在 console 建：<https://console.cloud.google.com/billing>
  - 帳戶類型選「個人」。台灣稅務身分：沒有統一編號就選 Unregistered individual，存了不能改。
  - 第一次建會是免費試用（US$300、90 天）。試用結束要按「啟用完整帳戶」，否則 Functions 和 Storage 會停。
- 個人帳號的專案配額滿了的話：
  - 刪掉不用的專案。刪除後要等 30 天才釋出配額。
  - 到 <https://support.google.com/code/contact/project_quota_increase> 申請提高配額。
  - 用另一個 Gmail（不是 Workspace 帳號，否則專案會掛進那個組織）建專案，再把個人帳號加成擁有者。目前兩個專案都是這樣建的，建立者是教會帳號。
    - 另開一個 gcloud 設定給那個帳號，執行腳本時用 `MARTHA_GCLOUD_CONFIG=<設定名稱>` 指定。
    - 擁有者不能用 gcloud 加（`SOLO_MUST_INVITE_OWNERS`）：在 console 的 IAM 頁邀請，個人帳號收信接受。
    - 接受後其餘步驟都用個人帳號，最後把建立者從 IAM 移除（兩個專案都已移除）。

## 建立或補齊專案

```sh
scripts/firebase-project.sh dev  marthasit-dev [BILLING_ACCOUNT_ID]
scripts/firebase-project.sh prod marthasit     [BILLING_ACCOUNT_ID]
```

腳本可以重跑，每一步都會先檢查。加 `--dry-run` 只印出指令。它做的事：
- 建專案，並確認專案沒有 parent organization。
- 連結 billing account（Blaze）。
- 開需要的 API，加入 Firebase。
- 建 Firestore，地區 `asia-east1`。
- 開 email＋密碼登入，設定同一 email 只能有一個帳號。
- 註冊 Web、Android、iOS App，寫出 `app/config/<env>.json`。
- 建 Storage bucket，並給 Storage 的服務帳號 `roles/firebaserules.firestoreServiceAgent`。storage.rules 要讀 Firestore 才知道誰是管理員；少了這個角色，所有上傳 logo 都會被擋。
- 部署 rules 和 indexes。
- 有 billing 時：
  - 開需要付費方案的 API（Functions、Cloud Run、排程、Secret Manager…）。
  - 給 Google 服務帳號 Functions 部署需要的角色。`firebase deploy` 自己加有時會失敗（"We failed to modify the IAM policy"）。
  - 建 Functions 用的 secret，值不會印出來：`CALENDAR_TOKEN_KEY` 隨機產生；行事曆的 OAuth client 先放佔位值，部署和其他功能不受影響，只有連接行事曆會失敗。
  - 照片辨識走 Vertex AI 上的 Gemini，用 Functions 的服務帳號（給 `roles/aiplatform.user`），不用 API key。費用算在專案的 Cloud Billing（試用帳戶也能呼叫）。AI Studio 的 Gemini API 是另外的預付額度，Cloud 試用金明文不能付。
  - 設 budget alert：NT$300 / 月，50%、90%、100% 各通知一次，寄給 billing 擁有者。

腳本最後會列出要手動做的步驟。這些 Google 沒有 API：
- 在 console 開 Google 登入，並把 Web client ID 填到 config 的 `GOOGLE_SERVER_CLIENT_ID`。
- 產生 Web Push 金鑰，填到 `FCM_VAPID_KEY`。
- 設定 OAuth 同意畫面，建一個「網頁應用程式」OAuth client，用 `gcloud secrets versions add` 換掉兩個佔位 secret。

Function 改掉不用某個 secret 時，`firebase deploy` 不會拿掉已部署版本上的 secret 綁定。要先 `scripts/firebase.sh <id> functions:delete <名稱> --region asia-east1` 再部署一次，確認綁定拿掉之後才能刪 secret，不然新的 instance 起不來。

`GOOGLE_SERVER_CLIENT_ID` 和 `FCM_VAPID_KEY` 填過之後，重跑腳本會保留。`GOOGLE_IOS_CLIENT_ID` 由腳本從 iOS app 的 `GoogleService-Info.plist` 讀出來；要先開 Google 登入，Firebase 才會建這個 client，所以開完要重跑一次腳本。iOS 的 Google 登入另外要把它反過來的 `com.googleusercontent.apps.…` 列在 `app/ios/Runner/Info.plist` 的 `CFBundleURLTypes`，dev 和 prod 兩個都列；手機上的 Google 登入不能用時改走瀏覽器（Firebase 的 `signInWithProvider`），回來的網址是 iOS app ID 換成的 `app-1-…-ios-…`，也要列（兩個環境都列），少了 FirebaseAuth 會直接讓 App 關掉（1.0.0 (20) 審查時發生過）。網頁推播還需要 `app/web/firebase-messaging-sw.js`：它從 Hosting 的 `/__/firebase/init.js` 讀專案設定，所以 dev 和 prod 共用同一個檔案。

## 建置

```sh
cd app
flutter build web --dart-define-from-file=config/dev.json
flutter build apk --dart-define-from-file=config/dev.json
```

`config/*.json` 裡放的是專案識別資訊，不是密碼，但也不放進 git。

iOS 要在 Mac 上 build，最低版本是 iOS 15（Firebase 的要求）。Xcode 的「Upload Crashlytics symbols」會把 dSYM 傳到這次 build 的 Firebase app。app ID 從 dart define 讀，所以直接在 Xcode 按 Archive 時，傳去的是最近一次 `flutter build` 用的環境。上架用的 build 用 `shorebird release ios`（見下一節），它一樣跑 Xcode 的 archive，dSYM 照常上傳。上傳用的 `run` 來自 SwiftPM 下載的 firebase-ios-sdk（Flutter 建的在 `app/build/ios/SourcePackages`，Xcode 自己建的在 DerivedData），`app/ios/scripts/crashlytics-symbols.sh` 會自己找，不用手動複製到 Pods；找不到時建置會失敗，錯誤訊息列出找過的路徑。

### 上架與熱更新（Shorebird）

上架的 Android、iOS 版用 Shorebird 建置，之後緊急的 bug 可以直接推修補，不用等商店審查（#79）。Shorebird 的 app 是 `app/shorebird.yaml` 的 `app_id`，帳號是個人的 Shorebird 帳號（`~/.shorebird/bin/shorebird login`）。

上架和推修補前，先寫〈新功能〉。

**上架**：取代 `flutter build appbundle` / `flutter build ipa`，產生的 AAB / IPA 一樣自己上傳到商店。`--flutter-version` 跟本機和 CI 的 Flutter 一樣（`flutter --version`）。修補不能選 Flutter 版本，一律沿用那一版上架時的（1.0.3 到 1.0.5 是 3.41.0，1.0.6 是 3.41.9），所以本機升級不影響已上架版本的修補。2026-11-24 起本機、CI 和網頁用 3.50.1（網頁的 skwasm 文字錯誤，flutter/flutter#197203），1.0.7+34 起的上架版本也用 3.50.1 建。prod 的 `minBuild` 兩個平台都是 35，不再對 3.41 建的舊版（到 1.0.6+33）發修補，CI 也不再檢查程式在 3.41 上編譯得過。待辦：拿掉 `analysis_options.yaml` 裡暫時關掉的 `deprecated_member_use`，換成 material_ui。

```sh
cd app
~/.shorebird/bin/shorebird release android --flutter-version=3.50.1 --dart-define-from-file=config/prod.json
~/.shorebird/bin/shorebird release ios --flutter-version=3.50.1 --export-options-plist=ios/ExportOptions.plist --dart-define-from-file=config/prod.json
```

每一版都要這樣建，之後才能對它推修補；直接用 `flutter build` 上架的版本收不到修補。

**iOS 要能對商店版推修補**，修補時建出來的原生程式要和商店版一模一樣，所以：

- SwiftPM 的套件版本鎖在 `app/ios/Runner.xcworkspace/xcshareddata/swiftpm/Package.resolved`（`Runner.xcodeproj/project.xcworkspace` 底下也有一份），兩份都要進 git。建版後這兩個檔有變，就和 release 一起 commit；沒進 git，之後重建會拿到較新的套件，修補會被判成原生差異（1.0.11+38 就是這樣）。
- 建版時資料夾的絕對路徑會編進主程式，所以 iOS 一律在固定的 `.claude/worktrees/release` 建 release，之後對它推修補時，把那一版的 commit checkout 到同一個路徑再建。換資料夾建，約 1000 個函式會被判成原生差異。
- **1.0.15+42 的修補要在 `.claude/worktrees/ship-1015`（`683690cc`）建**，只把 `app/lib` 換成要發的內容，`app/ios`、`app/android` 維持那個 commit 的。1.0.16 起 main 多了主畫面小工具（#318）的原生檔，直接用 main 建會出現原生差異。
- 1.0.16+43 在 `.claude/worktrees/ship-1016` 建，修補也在那裡建。
- 1.0.11+38 的鎖檔在 `ios-38-package-resolved` 分支，它是在 `.claude/worktrees/release-1.0.11` 建的。

**iOS 簽章與上傳**（不用 Xcode 登入）：Release 用手動簽章，憑證「Apple Distribution: Hsueh Han Lee」和描述檔「Martha sit App Store」都是用 App Store Connect API 金鑰建的（見 `app/ios/ExportOptions.plist`）。私鑰在 Mac 的登入鑰匙圈，備份在 `~/.appstoreconnect/signing/`；換電腦要把那裡的 `distribution.p12` 匯入鑰匙圈，描述檔放進 `~/Library/MobileDevice/Provisioning Profiles/`。第一次簽章時 macOS 會問 codesign 能不能用這把鑰匙，輸入 Mac 密碼按「永遠允許」。用上面的 `shorebird release ios` 建好，再上傳到 TestFlight：

```sh
xcrun altool --upload-app -t ios -f build/ios/ipa/*.ipa --apiKey <金鑰 ID> --apiIssuer <Issuer ID>
```

兩個都在 2027-10 到期，到期前用 API（同一把金鑰簽的 JWT）重建：
1. `openssl genrsa` 產生新私鑰和 CSR，`POST /v1/certificates`（`certificateType: DISTRIBUTION`）拿到憑證，和私鑰包成 `.p12` 用 `security import … -T /usr/bin/codesign` 匯入登入鑰匙圈。鑰匙圈要有 Apple WWDR G3 中繼憑證（apple.com/certificateauthority），否則 `security find-identity -v -p codesigning` 看不到它。
2. `POST /v1/profiles`（`profileType: IOS_APP_STORE`，名稱一樣叫 Martha sit App Store，bundle ID `app.marthasit`，用新憑證），把回傳的描述檔存成 `<UUID>.mobileprovision` 放進上面的資料夾。描述檔要有推播和 Sign in with Apple（App ID 開著，就會帶進去）。

分享圖片進來用的擴充功能（`app/ios/ShareExtension`，#222）和主畫面小工具（`app/ios/HomeWidget`，#318）各是另一個 App ID，也各要自己的描述檔。三個 App ID 都要開 App Groups 並選 `group.app.marthasit`，不然 release 會簽章失敗：

| App ID | 描述檔 | 要開的功能 |
| --- | --- | --- |
| `app.marthasit` | Martha sit App Store | 原有的，加 App Groups |
| `app.marthasit.share` | Martha sit Share App Store | App Groups |
| `app.marthasit.widget` | Martha sit Widget App Store | App Groups |

App Group 要在 developer.apple.com 網頁上建和指定，App Store Connect API 沒有這個端點；描述檔可以用 API 建。憑證換新時三個描述檔都要重建。三個 App ID 和描述檔都已建好（小工具的是 2026-12-29）；換電腦時三個描述檔都要放進上面的資料夾。

API 金鑰放在 `~/.appstoreconnect/private_keys/AuthKey_<金鑰 ID>.p8`，altool 會自己找到。`Info.plist` 寫了 `ITSAppUsesNonExemptEncryption = false`（只用 HTTPS），上傳後不用每次回答出口合規。

**商店截圖**：App Store、Google Play 和官網首頁用同一套畫面、同一個順序：首頁、主日崇拜服事表、行事曆、安排服事。都是網站影片那間示範教會（`DEMO_SHOWCASE=true`），日期固定在 `tools/e2e/demo-today`（月初的週一，示範行事曆的活動都還沒過），三邊、哪天拍都一樣；要換日期只改這個檔。網頁用瀏覽器的假時鐘，模擬器用 `--dart-define=DEMO_TODAY`。示範教會的 logo 是 `app/web/demo-church-logo.png`：網頁版從自己的網址讀，模擬器上的 App 從 marthasit-dev.web.app 讀，所以拍 App Store 前 dev 要已經部署過。

- **App Store**（`store/ios/<語言>-<iphone|ipad>-<n>.png`）：`tools/e2e/ios-shots.sh <iPhone 6.9 吋模擬器> <iPad 13 吋模擬器>` 拍四頁、九種語言（`OUT=<資料夾>` 可以存到別處）。首頁拍完用 `ocr-has.swift` 讀圖，沒有「近期活動」就失敗。示範模式加 `--dart-define=DEMO_ROUTE=<頁面>` 會直接開在那一頁，不用點；腳本每頁用 `flutter run --no-resident` 建一次（`flutter build ios --simulator` 在 Xcode 27 會說 Flutter.framework「does not contain architectures」而失敗），再裝到兩台模擬器。iPhone 6.9 吋（1320×2868，iPhone 18 Pro Max）、iPad 13 吋（2064×2752，iPad Pro 13 吋 M5），狀態列固定在 `demo-today` 的 9:41；每種語言寫 `AppleLanguages` 再重開 App。App 還沒畫出來時拍到的是空白畫面（檔案特別小），腳本會等一下重拍；`simctl io screenshot` 不會蓋掉舊檔，要先刪。Flutter 轉成 Swift Package Manager 的專案檔已經進 git；拍完 `git status` 若看到 `app/ios` 有改動，多半是 Flutter 或套件升版改了專案檔，看過 diff 再和升版一起 commit；為舊版（例如 1.0.13+40）建修補時的改動不要 commit。四頁是 `/home`、`/rosters/sunday/<demo-today 之後的第一個主日>`、`/calendar`、`/rosters/plan/sunday`。用 API 的 `appScreenshotSets`（`APP_IPHONE_67`、`APP_IPAD_PRO_3GEN_129`）上傳；已經上架的版本不能換截圖，要跟下一個版本一起送審。
- **官網首頁**最上面的兩支手機是 iPhone 的第 2、1 張，縮成 660 寬的 jpg：`landing/media/<語言>/phone-service.jpg`、`phone-home.jpg`。
- **Google Play**（`store/screenshots/<語言>-<n>.png`）：`tools/e2e/play-shots.mjs` 用 showcase 網頁版（build 指令在 `tools/e2e/record.mjs` 開頭）拍同樣四頁，360×640、3 倍。build 要多帶 `--dart-define=DEMO_NO_REFRESH=true`（網頁的「重新整理」鈕 Android App 沒有）；首頁沒有「近期活動」或畫面上還有「重新整理」就失敗。等載入畫面消失、字型下載完才拍；第三個參數可以只拍某幾種語言（`ja-JP,ko-KR`）。示範教會的 logo 在 build 的 `WEB_ORIGIN` 上、沒有 CORS，腳本改從 build 目錄供應。和模擬器同時跑機器太忙，載入畫面可能卡住逾時，分開跑。用 API 的 edits images（`phoneScreenshots`）換，commit 後自動送審。

**建好馬上上傳，或先複製一份**：之後跑 `shorebird patch` 會用修補的程式碼重建，蓋掉 `app/build/app/outputs/bundle/release/app-release.aab`。`shorebird preview` 下載到 `~/.shorebird/bin/cache/previews/` 的 AAB 也被改過，Play 會說簽章無效，不能上傳。1.0.0+13 就是這樣作廢的，所以從 +14 開始上架。

**什麼能熱更新**：只有 Dart 程式碼，例如修 bug、改文字、調畫面。圖片、字型、原生程式碼、新套件、權限、App 圖示都要重新上架。主畫面小工具的版面是原生的，也要重新上架；上面的字多半由 Dart 給，能熱更新。只拿來修小 bug：iOS 上修補改到的函式要用直譯器跑，大約慢 100 倍，大改畫面或吃運算的地方會卡。新功能照常上架。

改文字時 `shorebird patch` 會說資源有改動而停下來：`lib/l10n/*.arb` 也列在 pubspec 的 assets，但只有網頁版預載字型時讀（`lib/core/fonts.dart`），手機 App 的文字來自產生的 Dart 程式碼。所以**只有 ARB 改動**時，可以加 `--allow-asset-diffs`；改到其他資源就一定要重新上架。

新增一種語言：ARB、產生的 Dart、示範資料只是 Dart／ARB，修補（加 `--allow-asset-diffs`）就能把 App 裡的文字送到手機；但還有原生的一半，修補改不了：iOS 的 `Info.plist` 的 `CFBundleLocalizations`、`Runner/<語言>.lproj/InfoPlist.strings`、`project.pbxproj`（義、德、西、葡四種語言另加 `pt.lproj`，iOS 找巴西葡語時不會找 pt-PT），`HomeWidget/<語言>.lproj/Localizable.strings`（主畫面小工具），和 Android 的 `res/values-<語言>/strings.xml`（桌面圖示名稱、通知頻道名稱與說明、主畫面小工具）。所以**兩邊都要發新版**才算完整；只發修補的話，App 裡看得到新語言，但 iOS 的語言清單與權限說明、Android 的通知頻道仍是英文（[Shorebird FAQ](https://docs.shorebird.dev/code-push/faq/)、[Flutter 國際化〈Localizing for iOS〉](https://docs.flutter.dev/ui/internationalization)）。

**圖示也是字型**：release 建置只留程式碼用到的圖示（icon tree shaking），修補新用的圖示不在商店版的字型裡，手機上顯示成問號，`--allow-asset-diffs` 也會把這個警告一起略過。照樣可以用新圖示（使用者決定，2026-11-02）：下一個商店版就正常。不關 tree shaking：三個 Material Symbols 字型全帶要多約 34 MB。

**推修補**：先照〈新功能〉加一則再建（清單是程式的一部分，建好才加的要再推一次）。先推到 staging，只有用 `shorebird preview` 裝的手機收得到。preview 裝的版本簽章跟商店版不同，Google 登入會失敗（`invalid-cert-hash`），只能看不用登入的畫面；要測登入後的畫面，改用 Shorebird Console 的百分比推送先給少數人。確認沒問題再改成 stable。App 打開時在背景下載修補，**下一次打開才生效**，所以大家要再開一次 App 才換到修補版：

```sh
~/.shorebird/bin/shorebird patch android --release-version=1.0.0+14 --track=staging --dart-define-from-file=config/prod.json
~/.shorebird/bin/shorebird preview --release-version=1.0.0+14 --track=staging   # 接上測試手機或模擬器
~/.shorebird/bin/shorebird patches set-track --release-version=1.0.0+14 --patch-number=1 --track=stable
```

推錯了：`~/.shorebird/bin/shorebird patches rollback --release-version=… --patch-number=…`，已經套用的人重開 App 後換回來，可能要重開兩次（一次得知撤回、一次生效）。**prod 開了手機的統計同意之後，不能撤回到沒有那段程式的版本**：被關掉的統計不會再打開，見〈手機 App 的統計同意〉。

**注意**：

- Play 封閉測試、TestFlight 的分組沒辦法用來分批推修補，要分批用上面的 staging，或 Shorebird Console 的百分比推送。
- iOS 的修補改到 deferred library 裡的程式時，App 會跳進修補檔執行，被 iOS 以程式簽章（`CODESIGNING`、`Invalid Page`）關掉，Crashlytics 也收不到（1.0.0 (20) 的修補 6 讓後台一開就關）。所以手機版不用 deferred，只有網頁版用（`app/lib/page_code_native.dart`）；之後也別在手機會跑的程式裡加 `deferred as`。
- Shorebird 只支援 Flutter 穩定版，新的季版本最多 5 個工作天才支援。升級 Flutter 前先看 `~/.shorebird/bin/shorebird flutter versions list` 有沒有。
- iOS 不要開 `--obfuscate`，Shorebird 不支援。
- Crashlytics：我們沒有用 `--obfuscate` 或 `--split-debug-info`，Dart 的錯誤堆疊本來就看得懂，修補版不用另外上傳符號。當機報告的 custom key `shorebird_patch_number` 是當時跑的修補（0 是沒有），「設定」的版本也會寫「修正 N」，回報問題時看得出有沒有拿到修補。
- App 每次打開都會連 Shorebird，隱私權政策第 3.8 節寫了送出什麼。
- 網頁版不用 Shorebird，部署完就更新。

### 檢查 Crashlytics 與 GA4

- **Crashlytics**：dev 版「設定」→「開發」→「測試當機」。App 會直接當掉，重開之後才會送出報告，幾分鐘內出現在 Firebase console 的 Crashlytics。
- **GA4**：專案要先在 Firebase console 的「專案設定」→「整合」連結 Google Analytics，`church_id` 才收得到。看 DebugView 要先開除錯模式：
  - Android：`adb shell setprop debug.firebase.analytics.app app.marthasit`
  - iOS：在 Xcode 的 Runner scheme 加上啟動參數 `-FIRDebugEnabled`
- Android 沒有 `google-services.json`，GA4 在 Dart 之前就啟動，讀不到 `main.dart` 給的 Firebase 設定，所以 `android/app/build.gradle.kts` 從 `--dart-define-from-file` 取 `FIREBASE_ANDROID_APP_ID` 寫成 `google_app_id` 資源。少了它 GA4 不會報錯，只在 logcat 寫 `Missing google_app_id. Firebase Analytics disabled`（1.0.0+14 以前的版本都是這樣）。有了 app ID，Android 會在 Dart 之前用這些資源建立預設的 Firebase app，所以 API key、project ID、sender ID、storage bucket 也要一起寫，和 `env.dart` 給的一樣；只寫 app ID 時 `Firebase.initializeApp` 會丟 `duplicate-app`，App 停在啟動畫面（1.0.0+15 就是這樣，沒有上架）。確認：`adb logcat -s FA FA-SVC` 要看到 `Logging event` 和 `upload successful`。

### 收到錯誤信之後

Crashlytics 和 Error Reporting 只在出現**新種類**的錯誤時寄信（寄到 support@marthasit.com），之後同一種再發生不會再寄。所以信少不代表錯誤少，次數和最近一次要回 console 看。

1. **看是哪一種錯、在哪裡發生**：
   - 手機版：Firebase console 的 Crashlytics。custom key `shorebird_patch_number` 是當時跑的修補（見上面的 Shorebird）。
   - 網頁版：Error Reporting 的 `web-client` 服務，或直接查 log：

     ```sh
     gcloud logging read 'jsonPayload.serviceContext.service="web-client"' --project marthasit \
       --format='table(timestamp, jsonPayload.serviceContext.version, jsonPayload.screen, jsonPayload.during, jsonPayload.library, jsonPayload.fatal, jsonPayload.trail, jsonPayload.memory)' --limit 20
     ```

     `screen` 是當時的頁面（路由樣板，同 GA4 的 `screen_view`），`during` 是 Flutter 當時在做什麼（例如 `while dispatching a pointer event`，在 widget 的參數之前截斷），`library` 是丟出錯誤的 Flutter 部分，`fatal` 是 `true` 時沒有任何地方接住它。`trail` 是出錯前最近五個頁面，各是出錯前幾秒出現的（`/rosters 41s → /rosters/event/:id 0.3s`）；`memory` 是當時網頁用的記憶體（`skwasm 64 MB, heap 120 MB`，wasm 引擎和 JavaScript heap，只有 Chrome 系會有）。`serviceContext.version` 是當時跑的版本：最後一個改到 `app/` 的 commit 加上「關於」顯示的 release（`3e4cdab-0123456789abcdef0123`，`-dirty` 是有沒 commit 的改動時部署的），Error Reporting 的版本選單也能篩。沒登入時的錯誤也會記，`uid` 是空的。舊版網頁沒送這些欄位，會是空的。（版本也一樣，2026-11-29 以前的網頁沒有）
   - Functions：Error Reporting 依 function 分組。log 用 function 名字的小寫查：

     ```sh
     gcloud logging read 'resource.type="cloud_run_revision" AND resource.labels.service_name="createchurch" AND severity>=WARNING' \
       --project marthasit --freshness=7d --limit 20
     ```

   - 預設的 gcloud 帳號沒有 marthasit 的權限時，加 `--account <有權限的帳號>`。
2. **找出當時的版本**：網頁版看 `serviceContext.version` 前面的 commit；同一個錯如果只出現在舊版本，多半是還開著的舊分頁，不是新問題。手機版看 Crashlytics 的版本（build number）和 `shorebird_patch_number`。Functions 和沒帶版本的舊網頁，用錯誤的時間對 Hosting／Functions 的部署時間，找出那次部署的 commit。
3. **網頁 wasm 版的堆疊**：部署的 `main.dart.<hash>.wasm` 去掉了函式名字，堆疊只有 `wasm-function[編號]`。`deploy.sh` 把名字存在 `.firebase/wasm-names/<專案>/`（以 hash 命名，只在部署的這台電腦），把 log 的訊息丟進 `node scripts/wasm-names.mjs name .firebase/wasm-names/marthasit` 就換回名字。JS 版（Safari、iOS、Firefox）的堆疊不用這一步。這些名稱檔只有這台電腦有，電腦壞了就再也還原不了已部署版本的堆疊，建議另外備份（例如部署後上傳到 GCS bucket）。
4. **修**：用 `git worktree add -b <分支> <路徑>` 另開 worktree，先寫能重現的測試（`functions/test`、`app/test`），修好再跑全部測試。
5. **上線**：`scripts/deploy.sh prod`；手機版急的用 Shorebird 推修補。合回主要分支並 push，刪掉修正用的分支。
6. **一時找不到原因，或不馬上修的**：開 GitHub issue，寫下錯誤訊息、查詢指令、目前排除了什麼、還在懷疑什麼，不要只留在對話裡。

## 新功能

通知的「新功能」頁籤列出每次更新了什麼（#317）。清單在 `app/lib/domain/whats_new_list.dart`，每次發版或熱更新，有可寫的就在最上面加一則，和程式一起 commit。

- **寫**：看得到的新功能、位置或名稱改了、很多人遇過的問題。
- **不寫**：當機、速度、後端、改字、只有少數人遇到的。整次都是這些就不加。
- **寫法**：一項一個名稱加一句話，名稱用 App 裡那個頁面或動作的字。九種語言都要填，少一種編譯不過。
- **欄位**：`id` 用過就不改也不重用（手機靠它記看過沒有，部署靠它比對）；`date` 是推出那天；`who` 是誰用得到（`WhatsNewFor`），沒有合適的就在 `app/lib/domain/whats_new.dart` 加一種。還沒上線的功能不要列。
- **隱私權政策更新**：項目已經寫好，公告日和生效日沒填就不列；填了也要到公告日（台北時間 00:00）才列出、亮藍點。
  1. 可以提早做：填 `app/lib/domain/whats_new_list.dart` 的 `privacyChange`，例如 `(announced: Day(2027, 1, 4), effective: Day(2027, 1, 18))`，和 `scripts/build-site.mjs` 的 `PRIVACY_NEXT` 同樣的日期（`scripts/test/whats-new.test.mjs` 比對兩邊），推熱更新、部署網頁版。公告日到了 App 自己列出。提早部署時這一項還不算新的 ID，那次沒有別的可寫就加 `WHATS_NEW=none`。
  2. **官網公告日當天要部署一次**（靜態網站，不會自己換；`PRIVACY_NEXT` 提早填、提早部署只會建出現行版），否則 App 點進去看不到公告。當天的部署會把這一項記進 `/whats-new.json`，不用加 `WHATS_NEW=none`。生效日再部署一次，那次要加。
  - 公告日往後改：兩處日期一起改，趕在原公告日前推熱更新、部署。
  - 生效後 `privacyChange` 留著（項目還在清單上），只有 `PRIVACY_NEXT` 改回 `null`。下一次改政策：換掉內文、`privacyId` 和兩個日期。

`scripts/deploy.sh prod` 在建置前把清單和正式站的 `/whats-new.json`（上次部署時寫的 ID）比，沒有新的 ID 就停下來。這次沒有可寫的：`WHATS_NEW=none scripts/deploy.sh prod`。限制：比的是上一次網頁部署，只部署 `--only functions` 不檢查；Shorebird 修補和商店版不經過它，照上面的步驟自己看；`WEB_LIVE_ORIGIN=`（空值）也會跳過。

## 部署

```sh
scripts/deploy.sh dev                  # 建 Web 版，部署 Functions 和 Hosting
scripts/deploy.sh prod --only hosting  # 只更新網頁
```

- 專案取自 `app/config/<env>.json`，所以 dev 的 Web build 不會部署到 prod。
- 新專案第一次部署 Functions，常因 Eventarc 權限還沒生效而失敗。腳本會等 3 分鐘重試一次。Firebase CLI 遇到 Quota Exceeded 有時回 0 卻沒做完，輸出沒有「Deploy complete!」也當失敗重試；Ctrl-C 則直接停。
- `playBillingNotifications` 失敗會自動重試，第一次部署到某個專案時，Firebase CLI 要確認這件事，非互動模式會停下來。先單獨部署它一次：`scripts/firebase.sh <專案> deploy --only functions:playBillingNotifications --non-interactive --force`，再跑 `deploy.sh`。`onConnectorRemoved`（連接 Google 日曆的人離開時中斷連接）也會自動重試，第一次部署照樣先單獨跑一次，名稱換成它。不要直接給 `deploy.sh` 加 `--force`：它也會刪掉程式碼裡沒有的 Functions。
- Functions 的套件（Firestore SDK 等）要 Node 22 以上才會裝。用 ssh 在別台機器執行時，先載入 nvm 選 Node 22+，否則 `npm ci` 會略過這些套件，部署時 TypeScript 編譯失敗。
- 部署後設定 Functions 舊映像的清理規則，不然每月會有一點費用。映像庫第一次部署後才存在，所以放在這裡。
- rules 和 indexes 由 `firebase-project.sh` 部署，或 `scripts/firebase.sh <id> deploy --only firestore,storage`。

Hosting 部署前，`scripts/hosting-predeploy.sh` 用 `scripts/build-site.mjs` 把網站放進 Web build（需要 Node；第一次會在 `landing/` 跑 `npm ci`）。網站各頁共用的頁首、頁尾在 `build-site.mjs` 裡，`landing/` 的頁面用 `<!-- site-header -->`、`<!-- site-footer -->` 標位置。

**安全標頭與 404**：都在 `firebase.json`。App 和官網各有一份 Content-Security-Policy（官網的那份較嚴，寫在後面蓋掉前面的）。標頭每頁相同，放不進每頁不同的 inline script hash，所以仍留 `'unsafe-inline'`；各頁自己的 hash 由 `scripts/csp.mjs` 在部署前寫成 `<meta http-equiv>`，兩份都要通過才會執行。新增第三方服務（SDK、圖片、API）時要把網域加進標頭，不然瀏覽器會擋掉。App 頁新增外部 script 時，`scripts/csp.mjs` 的 `APP_SCRIPTS` 也要一起加。只改標頭也會算成新的 release，已安裝的 App 才會更新到新標頭。App 新增最上層路徑時要加進 `rewrites`，沒列到的網址一律回 404（`404.html`，由 `build-site.mjs` 產生）。`SITE_ANALYTICS=on` 時，官網頁（`/support` 除外）的 `connect-src` 由 `scripts/site-analytics.mjs` 在部署用的設定副本裡換掉，改 `firebase.json` 的官網 `connect-src` 不會反映到這些頁。沒有放行 `www.google.com`：gtag 偶爾多送一份重複的請求到那裡，被擋、在 console 留一行錯誤是預期的。`/.well-known/security.txt` 每次部署重寫，期限 360 天。

字型改寫完成後，`fingerprint-web.mjs` 把 `main.dart.js` 與 deferred JS 改成帶內容 hash 的檔名，並透過 loader 的 `config.assetBase` 指向 `asset-bundles/<內容 hash>/assets/`：同版的字型 manifest、字型、圖片與其他 Flutter assets 一起保留，舊 bootstrap 不會讀到新版少了圖示的字型。asset tree 不變就共用同一個 bundle；歷史 loose 字型不算進新版的 tree。這些版本化檔案快取一年；HTML、`flutter_bootstrap.js`、穩定的 `assets/` 與保留給舊 bootstrap 的 `main.dart.js` 不改網址（manifest 與入口仍 `no-cache`）。`deploy.sh` 用 `flutter build web --wasm`：同一份 build 有 wasm 版與 JS 版，Chrome／Android 跑 wasm，Safari、iOS 上所有瀏覽器與 Firefox 由 Flutter 的 loader 改跑 JS。wasm 版的 `main.dart.wasm` 和它的 JS 模組 `main.dart.mjs` 一樣各自改成帶內容 hash 的檔名、留在 archive，舊名同樣保留給舊 bootstrap；只有 wasm、沒有 JS 版的 build 會在修改產物前被拒絕。`release-web.mjs` 讓 loader 固定用單執行緒的 skwasm（多執行緒要 COOP/COEP，會擋掉 Google 登入彈窗）。App 殼第一次離線安裝時，三個主程式入口和引擎一樣只快取這個瀏覽器用到的那組；手動更新才整版下載。所以同一支手機若之後改跑另一組（例如 WebGL 被停用而退回 JS），在下載到之前離線開不起來。「更新並重新開啟」由頁面告訴 worker 目前的路徑：worker 看得到的分頁網址是分頁一開始開啟的那頁（App 從 `/home` 開始），不是 App 之後切換到的頁面。

**保留 `.firebase/web-assets/`**：每個 Firebase 專案分開累積已準備部署的 hashed JS／wasm 入口、Flutter asset bundles 與相容舊網址的字型，下一次部署一併上傳。新檔案／bundle 先寫到暫存位置並驗證，再原子改名；中斷留下的暫存檔不會發布，重跑也不覆寫已驗證相同的完整檔案。`deploy.sh` 建置前只清掉產物 `app/build/web` 與 Flutter 的建置快取 `app/.dart_tool/flutter_build`，避免 dev／prod 的舊 hash 或舊的產生碼混入（快取曾留下換套件前的 web plugin registrant，部署出舊套件）；archive 不受影響。手動建置／部署也要使用乾淨的 Web 產物；腳本會拒絕沿用另一個專案的產物。失敗或重試不會刪掉舊版本，也不自動清理；空間會隨改版增加。換部署電腦／worktree 時，要先移轉這個目錄；沒有它就無法保留先前部署的 hash。這不是完整網站備份。`hosting-predeploy.sh` 部署前會讀網站目前的 `/release.json`，那一版不在 archive 裡就停下，不改任何東西（11/30 archive 重建過，下一次部署就把之前的版本全從 Hosting 拿掉了）；用 `node scripts/restore-web-archive.mjs .firebase/web-assets --project <id> --origin <網站>` 從網站本身補回那一版再部署（更早的版本已不在網站上，補不回）。`WEB_LIVE_ORIGIN=`（空值）跳過這道檢查。腳本測試：`node --test scripts/test/*.test.mjs`（需現有的 `landing/node_modules`）。

- `/`：landing page。Flutter 的 `index.html` 改名成 `app.html`，App 的路徑（`firebase.json` 的 `rewrites` 逐一列出）rewrite 到它，其他網址回 404，所以網頁版從 `/home` 開始（manifest 的 `start_url`）。舊的 `/about` 轉到 `/`。
- `/support`：支持頁。顯示這個月的雲端費用和每一項費用（不用登入就讀 `platform/funding`），以及網站的線上支持按鈕。線上支持預設關著（只寫「線上支持即將開放」，沒有按鈕），部署時加 `SUPPORT_PAYMENTS=on` 才有選金額和付款，見〈線上支持（綠界）〉。`/support/pay` rewrite 到 `ecpayStart`。
- Cookie 同意框（`landing/consent.js`）：預設關著。Hosting 部署時加 `ANALYTICS_CONSENT=on`（例如 `REGION_SITE=on ANALYTICS_CONSENT=on scripts/deploy.sh dev --only hosting`；`REGION_SITE=on` 的意思和要先建好的網站見〈判斷要不要問統計同意的網站（region）〉）才放進官網和網頁版 App，每次部署都要加。哪些國家會自動跳框由 `/region.json` 決定；沒有這個檔時每個人都會被問。抓取網址預設是同網域的 `/region.json`；放在另一個 Hosting site 時用 `REGION_URL=https://…/region.json` 帶給 `deploy.sh`，它會一起放行該網域的 `connect-src`（`scripts/region-url.mjs`）。那個網站要回 `Access-Control-Allow-Origin`。
- 官網的 GA4（`landing/analytics.js`）：預設關著。Hosting 部署時加 `SITE_ANALYTICS=on`，一定要和 `ANALYTICS_CONSENT=on` 一起，否則 `deploy.sh` 在建置前就停。measurement ID 取自 `app/config/<env>.json` 的 `FIREBASE_MEASUREMENT_ID`，沒有也會停。每次部署都要加，例如 `REGION_SITE=on ANALYTICS_CONSENT=on SITE_ANALYTICS=on SUPPORT_PAYMENTS=on scripts/deploy.sh prod --only hosting`；退回就是不加再部署一次。打開的條件：正式站要等寫明官網統計的新版隱私權政策生效（`build-site.mjs` 的 `PRIVACY_NEXT`，沒生效時 `deploy.sh prod` 在建置前就停，dev 不擋）。打開前先部署 Functions（週報），並在 GA4 後台把 `store`、`page`、`via` 登記成事件範圍的自訂維度：登記前收到的值不會補。
- `/blog/`：教學文章。每篇是 `landing/blog/<網址>.md`，開頭寫 `title`、`date`、`description`，會變成 `/blog/<網址>/`。
- `/privacy`、`/terms`：App 會打開這兩頁，所以它們沒有網站的頁首、頁尾，也不連到首頁，從 App 點不到支持頁（商店不准 App 把人帶去外部付款）。
  - 改隱私權政策：九種語言的 `privacy.html` 用 `<!-- privacy:now -->`（現行）、`privacy:upcoming`（公告）、`privacy:next`（新版）標出各自的段落，結尾是 `<!-- /privacy:… -->`，每個標記自己一行；打錯字或少了一半，建置會失敗。`delete-account.html` 說的和政策第 6 節一樣，也用同樣的 `now`、`next` 標記，同一天換。公告裡列的章節要和實際有改的一致，測試會比對。網站的日期填在 `scripts/build-site.mjs` 的 `PRIVACY_NEXT`（App「新功能」那一項要填同樣的日期，見〈新功能〉），`announced` 是公告上線那天，`effective` 是生效日，至少晚 8 天（中間滿 7 天），少了建置會失敗。這次的新版寫了歐洲的手機 App 會先問同意，要等有同意框的修補在 iOS、Android 還在用的每個版本都推到 stable 才能填（見〈手機 App 的統計同意〉），不用等下一個商店版。生效日起，正式站每次部署都要帶 `REGION_SITE=on ANALYTICS_CONSENT=on`，少一個 `deploy.sh prod` 在建置前就停，直接用 Firebase CLI 部署也會停。兩個都是 `null` 時，公告和新版都不會建出來。公告日起建置出公告加現行內文，生效日起建置出新版；網站是靜態的，兩天都要各部署一次。公告沒有在 `announced` 當天部署的話，兩個日期都要往後改。生效後把 `effective` 移到 `PRIVACY_EFFECTIVE`，`PRIVACY_NEXT` 改回 `null`，只留新版的段落。

本機預覽網站：`node scripts/build-site.mjs <資料夾> --origin http://localhost:8090`，再用任何靜態伺服器打開那個資料夾。

改成這個配置後第一次部署，Functions 與 Hosting 要一起部署（`deploy.sh` 預設就是）。只部署 Hosting 的話，舊版 `churchPage` 會去抓 `index.html`，拿到 landing page；新版只接受 `app.html` 裡的 Flutter 頁。

OAuth 同意畫面的首頁網址填 `/`，隱私權政策填 `/privacy`：Google 不接受只有登入畫面的首頁。

### 判斷要不要問統計同意的網站（region）

每個專案另有一個 Hosting site，只回答一件事：這個訪客要不要先問統計同意。`/region.json` 依訪客 IP 回 `{"ask":true}`（歐洲名單的國家，或判斷不出來）或 `{"ask":false}`。

| | site | 網址 |
|---|---|---|
| dev | `marthasit-region-dev` | <https://marthasit-region-dev.web.app/region.json> |
| prod | `marthasit-region`（2026-12-29 建好） | <https://marthasit-region.web.app/region.json> |

不放在主站，是因為 Hosting 的 [`i18n`](https://firebase.google.com/docs/hosting/i18n-rewrites) 是整個 site 的設定：主站開了，每個檔的 CDN 快取都會依瀏覽器語言和國家拆開。

第一次，每個專案一次：

```sh
scripts/firebase.sh marthasit-dev hosting:sites:create marthasit-region-dev --non-interactive  # 建 site
scripts/deploy.sh dev --only region                                                            # 部署它
REGION_SITE=on scripts/deploy.sh dev --only hosting                                            # 主站改用它
```

- site 名稱全球唯一。名稱被占用就換一個，並改 `scripts/regions.mjs` 的 `SITES`。
- `--only region` 只能單獨用，不建 App，也不動主站。`deploy.sh` 平常不部署它，所以 site 還沒建也不影響主站部署。
- **只有改了 `scripts/regions.mjs`（國家名單、標頭、site 名稱）才要重新部署。** 主站發版不用。
- `REGION_SITE=on` 會把 `REGION_URL` 設成該專案的網址，並在這次部署的 `connect-src` 加上那一個網域（`scripts/region-url.mjs`）。每次部署主站都要加；自己給 `REGION_URL` 時以那個為準。沒加時主站和以前完全一樣，但若同時開了 `ANALYTICS_CONSENT=on` 會印警告，因為每個人都會被問。
- 建置前會先檢查，不對就停：`REGION_SITE` 只能是 `on`、`off` 或空的；`REGION_URL` 不能是另一個專案的 region site；`REGION_SITE=on` 時會先抓一次 `region.json`，要回 200 和正確的內容。
- region 網域會寫進 App 頁面（`<meta name="martha-region">`），所以只換網域也是新的 release，已安裝的 App 會拿到新的 CSP。
- 標頭是 `no-store`、`noindex` 和 `Access-Control-Allow-Origin: *`。Hosting 的標頭是固定的，不能依來源網站改變，而這個標頭只能寫一個網域或 `*`；同一個 site 要給好幾個網域讀，內容又是公開的，所以用 `*`。
- 測別的國家：`curl -b firebase-country-override=de https://marthasit-region-dev.web.app/region.json`。網頁抓的時候不帶 cookie（`credentials: 'omit'`），所以在瀏覽器設這個 cookie 沒有用。

### 手機 App 的統計同意

`app/lib/env.dart` 的 `regionSite` 決定手機 App 要不要先問（#311）。dev 已經有網址；prod 是 null，照舊直接統計、不問。**正式的 region 網站沒回答之前不能填 prod**：抓不到就當成歐洲，全世界的人都會被問。開啟的順序：

1. 建好、部署 `marthasit-region`（上一節），確認 `curl https://marthasit-region.web.app/region.json` 在台灣回 `{"ask":false}`，帶 `-b firebase-country-override=de` 回 `{"ask":true}`。
2. `regionSite` 填上 prod 的網址，改 `app/test/core/region_test.dart` 裡 prod 的那一項，commit。
3. 對還在用的每個版本、兩個平台都發修補：先 staging，驗過再推 stable。沒發到的版本會照舊統計。
   - **推 stable 之後只能往前發修補，不能 `patches rollback`。** SDK 會記住我們關掉統計，舊程式不會再打開，那些手機就永久沒有統計。要停用就把 `regionSite` 改回 null，再發一個新修補：它會把沒按不同意的人重新打開。
4. 下一個商店版再把原生設定預設關閉，擋掉 Dart 啟動前送的 `first_open`、`session_start`。原生檔有改就不能用修補發，所以不要和第 3 步混在一起：
   - iOS：`Info.plist` 加 `FIREBASE_ANALYTICS_COLLECTION_ENABLED`，值 `NO`（[Firebase 文件](https://firebase.google.com/docs/analytics/ios/configure-data-collection)）。
   - Android：`AndroidManifest.xml` 的 `<application>` 加 `<meta-data android:name="firebase_analytics_collection_enabled" android:value="false" />`（[Firebase 文件](https://firebase.google.com/docs/analytics/android/configure-data-collection)）。
   - 要先做完第 2 步。`regionSite` 是 null 時，App 不會呼叫 `setAnalyticsCollectionEnabled(true)`，統計會整個停掉。
   - 兩個平台都上架後，改九種語言隱私權政策第 3.6 節「手機 App」（公告還在的話也改公告）：拿掉「剛安裝的 App，第一次打開時可能還是舊版…」那句；「更新後或選擇失效後第一次打開…」改成只寫「選擇失效後第一次打開…」，因為同意過的手機，SDK 會記住「打開」，失效後第一次啟動仍比我們早送。「還沒更新的舊版會照舊統計」留著。`privacy.test.mjs` 的 `SAYS` 一起改。

### 請求 log 的排除規則

Cloud Run 會自動記下每個請求的網址和 referer。邀請連結的碼、行事曆訂閱的權杖都在網址裡，看得到 log 的人就能用，而 Cloud Logging 只能整筆不留，不能遮一部分。所以 `scripts/log-exclusions.mjs` 在 `_Default` sink 放兩條排除規則（#301）：

| 名稱 | 不留的請求紀錄 |
|---|---|
| `calendarfeed-requests` | `calendarFeed` 的全部請求 |
| `invite-link-requests` | 任何服務，只要網址或 referer 裡有 `/join/`（含 `%2Fjoin%2F` 和多重編碼） |

- `deploy.sh` 部署 Functions 或 Hosting 時，在建置之前先跑它：規則相同就不動，不同或被停用就改回來，沒有就建立。不碰別的排除規則和 sink 自己的 filter。要改規則就改這支腳本，不要在 console 改，下次部署會被改回來。
- 失敗會停下整個部署，這時什麼都還沒發布。帳號要有 `logging.sinks.get` 和 `logging.sinks.update`（擁有者有，或 `roles/logging.configWriter`）。
- Logging API 故障、又有緊急修正要上時，才在指令前加 `SKIP_LOG_EXCLUSIONS=1`（只認 `1`）：這次不檢查也不設定規則，會印出警告。恢復後補跑 `node scripts/log-exclusions.mjs <專案>`。不要設成固定的環境變數。
- 5xx 的請求也不留，因為一樣帶著碼。查邀請頁的錯誤時，看 `churchpage` 自己的 log（stderr）和 Error Reporting；請求數和狀態碼看 Cloud Run 的指標（`run.googleapis.com/request_count`），那不靠 log。例外是沒送到 instance 就被擋掉的請求（例如到了 instance 上限）：這個指標不算它們，邀請連結的這種失敗就查不到。
- 只影響之後的 log，已經寫進去的要到保存期限才會消失。
- 網址新增帶這類代碼的路徑時，這裡、`functions/src/redact.ts`、`app/web/index.html` 要一起加。

### 測試專案不部署排程

Cloud Scheduler 按 job 數收費（暫停的也算），所以 `marthasit-dev` 部署時沒有任何排程函式（`functions/src/index.ts` 的 `scheduled`，看部署時的 `GCLOUD_PROJECT`）。只有專案名稱是 `marthasit-dev` 時才拿掉：正式專案、本機 emulator、其他專案都照舊。

**第一次要先手動刪掉舊的 13 個**，不然 `scripts/deploy.sh dev` 會停下來：`deploy.sh` 用 `--non-interactive`，Firebase CLI 遇到「線上有、程式碼沒有」的函式時不會詢問，直接中止（互動模式才問要不要刪，選 No 會保留並部署其他的）。刪函式會一併刪掉它的 Scheduler job：

```sh
scripts/firebase.sh marthasit-dev functions:delete \
  purgeDeletedChurches fetchChurchLinks sendJoinedPushes sendHeldNotifications dailyStats weeklyReport fundingDaily \
  sendRosterChanges sendWebhookDigests sendWeeklyRosters syncEventRosters sendHeldRosterPushes sendReminders \
  --region asia-east1 --force
gcloud scheduler jobs list --configuration=martha --project=marthasit-dev --location=asia-east1   # 應該是空的
```

不要改用 `deploy.sh` 加 `--force`。

dev 沒有這些排程，代表服事提醒、延後推播、每日清除、匯率與每月目標更新等在 dev 不會自己跑。

**在 dev 驗排程**（沒有部署就沒有東西可以手動觸發，要先暫時部署）：

```sh
touch functions/dev-schedules.on      # 不進 git
scripts/firebase.sh marthasit-dev deploy --only functions:sendReminders --non-interactive
gcloud scheduler jobs run firebase-schedule-sendReminders-asia-east1 --configuration=martha --project=marthasit-dev --location=asia-east1
# 驗完
scripts/firebase.sh marthasit-dev functions:delete sendReminders --region asia-east1 --force
rm functions/dev-schedules.on
```

用 `--only functions:<名字>` 只開要驗的那一個。標記檔留著的話，之後每次部署 dev 都會帶上 13 個排程。用檔案而不是環境變數，是因為部署分析程式碼時讀不到 shell 和 `.env` 的變數。

## 雲端費用進度（商店付款通知）

支持頁的進度條由後端自動加總收入。平台營運者只在「平台後台」→ 存錢筒圖示裡填費用清單，價格變了才需要改。每天 00:10（台北時間）`fundingDaily` 會開新的月份、更新匯率。

- **Apple**（要先付年費，#38）：
  1. App Store Connect → App 資訊 →「App Store 伺服器通知」選 Version 2：
     - 正式環境網址：`https://asia-east1-marthasit.cloudfunctions.net/appStoreNotifications`
     - 沙盒網址：`https://asia-east1-marthasit-dev.cloudfunctions.net/appStoreNotifications`。TestFlight 和沙盒的付款只會進 dev。prod 會拒收 sandbox 通知，dev 也會拒收正式環境的，網址設反了不會把測試的錢算進去。
  2. App Store Connect 上的 Apple ID（`6823826952`）已經填進 `functions/src/fundingApple.ts` 的 `APPLE_APP_ID`。少了它，正式環境的通知驗證會失敗，Apple 會一直重送。
  3. 加入 App Store Small Business Program，抽成才是 15%。收入估算用的是 15%。
- **Google Play**（Play Console 建好 App 之後）：
  1. 部署 prod 時會自動建立 Pub/Sub 主題 `play-billing`。在 GCP console 把 `google-play-developer-notifications@system.gserviceaccount.com` 加成這個主題的「Pub/Sub 發布者」。
  2. Play Console →「營利設定」→「即時開發人員通知」，主題填 `projects/marthasit/topics/play-billing`，按「傳送測試通知」。
  3. Play Console →「使用者和權限」邀請 Functions 的服務帳號（`<專案編號>-compute@developer.gserviceaccount.com`），權限勾「查看財務資料」。查訂單（`orders.get`）要這個權限。
  - 一個 App 只能設一個主題，所以 Google 的通知只進 prod。授權測試帳號的購買會被略過，不算進收入。
- **雲端費用**（GCP 預算通知，支持頁「到目前為止」那一句用，也算進每月目標：公開費用的「Google 雲端」一列，算法見 `docs/design.md`）：
  1. prod 專案要有 Pub/Sub 主題 `cloud-budget`（部署時會自動建立，和 `play-billing` 一樣）。dev 的預算也發到這個主題，函式只在 prod 收。
  2. `firebase-project.sh`（帶 billing account）建預算時就接上這個主題；預算已經在、但沒接通知的也會補上，已經接好的不動。兩個預算的幣別是帳單帳戶的 TWD。主控台的位置是「帳單」→「預算與快訊」→「將通知連結至 Pub/Sub 主題」。
  3. 發布權限不用自己加：接主題的帳號要有該主題的 `pubsub.topics.setIamPolicy`（專案 Owner 有），Cloud Billing 會把發布權限給自己（`billing-budget-alert@system.gserviceaccount.com`）。確認：`gcloud pubsub topics get-iam-policy cloud-budget --configuration=martha --project=marthasit`。
  4. 預算只送接上之後的通知。接上之前的月份（2026-10、2026-11）到 Firestore 的 `fundingMonths/{月份}` 直接填 `cloudSpent`（新台幣整數）。
  - 非 TWD 的通知會記錯誤 log、不算進去。
  - 預算照預設把抵免扣掉（`INCLUDE_ALL_CREDITS`），所以免費試用期間通知裡的花費可能是 0。
  - 官方說明：https://docs.cloud.google.com/billing/docs/how-to/notify 、https://docs.cloud.google.com/billing/docs/how-to/budgets-programmatic-notifications 、https://docs.cloud.google.com/billing/docs/reference/budget/rest/v1/billingAccounts.budgets 、https://docs.cloud.google.com/billing/docs/how-to/budgets
- 匯率來自 `open.er-api.com`，每天抓一次，抓不到就沿用上次的匯率（超過 7 天會記錯誤 log）。免費方案要求在用到匯率的頁面註明來源，支持頁已加上。

## 線上支持（綠界）

網站支持頁的一次性付款，走綠界全方位金流 AIO（規格在綠界開發者網站 developers.ecpay.com.tw：產生訂單 ?p=2862、檢查碼機制 ?p=2902、付款結果通知 ?p=2878、測試介接資訊 ?p=2856）。流程和資料見 `docs/design.md`〈金流〉。三支 Function：

| Function | 網址 | 誰呼叫 |
|---|---|---|
| `ecpayStart` | `<網站>/support/pay`（Hosting rewrite） | 支持頁，開單並拿到要送去綠界的表單 |
| `ecpayNotify` | `https://asia-east1-<專案>.cloudfunctions.net/ecpayNotify` | 綠界在背景通知付款結果（ReturnURL），回 `1\|OK` |
| `ecpayReturn` | `https://asia-east1-<專案>.cloudfunctions.net/ecpayReturn` | 付款人的瀏覽器付完回來（OrderResultURL），轉到 `/support?paid=1` |

綠界的名稱和我們的 Function 對不太上：綠界的 **ReturnURL 是背景通知**（`ecpayNotify`），**OrderResultURL 才是付款人的瀏覽器回來**（`ecpayReturn`）。這兩個和 ClientBackURL（綠界頁面上的「返回商店」，`<網站>/support`，其他語言是 `<網站>/<語言>/support`）每筆交易都由 `ecpayStart` 帶給綠界，不用在綠界後台設定。

設定分三處，三處都齊了才會開單，少一樣 `ecpayStart` 就回「暫時無法使用」：
- **金鑰**（Secret Manager）：`ECPAY_HASH_KEY`、`ECPAY_HASH_IV`（各 16 字元），在綠界廠商後台 → 系統開發管理 → 系統介接設定。`firebase-project.sh` 先建好佔位值；佔位值長度不對，等於關著。
- **特店編號和環境**：`functions/.env.<專案 ID>`（不進 git，部署的那台電腦要有），例如 `functions/.env.marthasit-dev`：
  ```
  ECPAY_MERCHANT_ID=3002607
  ECPAY_ENV=test
  ```
  `ECPAY_ENV` 是 `test`（送到 `payment-stage.ecpay.com.tw`）或 `production`（送到 `payment.ecpay.com.tw`）。prod（`marthasit`）只接受 `production`，測試付款不會算進正式的進度。
- **網站**：Hosting 部署時加 `SUPPORT_PAYMENTS=on`，支持頁才出現選金額和付款按鈕（`hosting-predeploy.sh` → `build-site.mjs --payments on`）。同一個開關也讓網頁版 App 的「設定」出現「支持馬大別忙」，連到網站的支持頁（`deploy.sh` → `--dart-define=SUPPORT_PAYMENTS=on`）。沒加就只寫「線上支持即將開放」、網頁版 App 沒有這一列，每次部署 Hosting 都要加。

**第一次部署前**：Functions 宣告了這兩個 secret，專案裡沒有的話 `firebase deploy` 會停下來。已經建好的專案重跑一次 `scripts/firebase-project.sh`（只會補上缺的佔位 secret），或手動建：
```sh
printf placeholder | gcloud secrets create ECPAY_HASH_KEY --project <專案> --replication-policy=automatic --data-file=-
printf placeholder | gcloud secrets create ECPAY_HASH_IV  --project <專案> --replication-policy=automatic --data-file=-
```

**dev 用綠界公開的測試特店**（大家共用，不是秘密）：特店編號 `3002607`，HashKey、HashIV 在〈測試介接資訊〉（?p=2856）。
1. 換掉佔位 secret（值照抄測試介接資訊）：
   ```sh
   printf %s '<測試 HashKey>' | gcloud secrets versions add ECPAY_HASH_KEY --project marthasit-dev --data-file=-
   printf %s '<測試 HashIV>'  | gcloud secrets versions add ECPAY_HASH_IV  --project marthasit-dev --data-file=-
   ```
2. 寫 `functions/.env.marthasit-dev`（上面的格式）。
3. 部署：`SUPPORT_PAYMENTS=on scripts/deploy.sh dev`。secret 和 `.env` 都是部署時讀的，改了要再部署 Functions。
4. 測試：開 `https://marthasit-dev.web.app/support` 付一筆，測試卡號 `4311-9522-2222-2222`（有效期限要晚於今天、末三碼隨便填，3D 驗證碼 `1234`）。確認：付完回到支持頁顯示謝謝；`fundingPayments/ecpay_<訂單號碼>` 出現；支持頁的金額變多。Function 的 log 搜尋 `ECPay`。綠界測試後台的「模擬付款」送來的通知帶 `SimulatePaid=1`，不算進度。

**正式上線（prod）**：
1. 綠界廠商後台 → 系統開發管理 → 系統介接設定：複製特店編號、HashKey、HashIV。只在自己的終端機貼，不要貼到對話或檔案裡：
   ```sh
   gcloud secrets versions add ECPAY_HASH_KEY --project marthasit --data-file=-
   ```
   （貼上 HashKey，按 Enter 再按 Ctrl-D；HashIV 同樣做一次，名稱換成 `ECPAY_HASH_IV`。）
2. `printf 'ECPAY_MERCHANT_ID=<正式特店編號>\nECPAY_ENV=production\n' > functions/.env.marthasit`
3. `SUPPORT_PAYMENTS=on scripts/deploy.sh prod`
4. 正式付一筆小額確認，再到綠界後台退款（退款不會自動從進度扣掉）。
5. 隱私權政策和服務條款講綠界的段落跟著 `SUPPORT_PAYMENTS=on` 出現（五種語言的 `privacy.html`、`terms.html` 裡的 `payments:on`）。正式打開的那次，把這兩頁五種語言的「最後更新」改成當天。

**從測試換到正式**：測試特店和正式特店的編號和兩把金鑰都不一樣。三樣一起換（secret 加新版本、`.env` 的 `ECPAY_MERCHANT_ID` 和 `ECPAY_ENV=production`），再部署 Functions。

## 週報（Resend）

`weeklyReport` 每週一 9:00 用 Resend 寄週報（`docs/design.md`〈數據與監控〉），只有 prod 寄。`RESEND_API_KEY` 還是 `firebase-project.sh` 建的佔位值時不寄；dev 留著佔位值就好（函式宣告了這個 secret，沒有的話部署會停）。

1. 在 Resend 加網域 `marthasit.com`，照它給的 DNS 紀錄（DKIM 的 TXT、`send` 子網域的 MX 和 SPF TXT）加到 Porkbun，等 Resend 顯示 Verified。
2. 建一把只能寄信（Sending access）的 API key，只在自己的終端機貼：
   ```sh
   gcloud secrets versions add RESEND_API_KEY --project marthasit --data-file=-
   ```
   （貼上 key，按 Enter 再按 Ctrl-D。）
3. GA4 和 Search Console 用 `search-console@marthasit.iam.gserviceaccount.com`（GA4 資源 557570984 的檢視者、Search Console `sc-domain:marthasit.com` 的受限使用者）。Functions 的執行帳號借用它，不用金鑰檔：
   ```sh
   gcloud iam service-accounts add-iam-policy-binding search-console@marthasit.iam.gserviceaccount.com \
     --project marthasit --member=serviceAccount:493104398300-compute@developer.gserviceaccount.com \
     --role=roles/iam.serviceAccountTokenCreator
   ```
   專案要開 `analyticsdata.googleapis.com`、`searchconsole.googleapis.com`、`iamcredentials.googleapis.com`。
4. 寄之前先看：`scripts/as-owner.sh marthasit npx --prefix functions tsx functions/scripts/weekly-report.ts --project marthasit --out reports/weekly.html`（自己的 gcloud 帳號也要能借用 search-console@）。

**從藍新換過來的專案**（2026-10-16 以前建的）：`deploy.sh` 不會自己刪 Function，先刪掉舊的三支再部署，部署完把舊 secret 也刪掉：
```sh
npx --prefix functions firebase functions:delete newebpayStart newebpayNotify newebpayReturn --region asia-east1 --project <專案> --force
gcloud secrets delete NEWEBPAY_HASH_KEY --project <專案> --quiet
gcloud secrets delete NEWEBPAY_HASH_IV --project <專案> --quiet
```
新的 secret 也要先建（見上面的「第一次部署前」）。

關掉線上支持：Hosting 部署時不加 `SUPPORT_PAYMENTS=on`（支持頁回到「線上支持即將開放」）；要連後端一起停，把 `.env` 的 `ECPAY_MERCHANT_ID` 拿掉再部署 Functions。

## 平台營運者

```sh
scripts/as-owner.sh marthasit-dev npx --prefix functions tsx functions/scripts/grant-operator.ts --project marthasit-dev <email>
```

設定後要重新登入才會生效。之後「設定」頁會出現「平台後台」。

## 要求更新（最低版本）

`platform/app` 的 `minBuild.android`、`minBuild.ios` 是商店 App 最低能用的 build number（`pubspec.yaml` 的 `+N`）。比它舊的 App 一打開（或回到前景時）就整個畫面要求更新，按鈕打開 Google Play / App Store。沒有這份文件、或是 0，什麼都不擋。

`minBuild.web` 是網頁版最低能用的版本：建置用的那個 app/ commit 的時間，`yyyyMMddHHmm`（UTC+8），`scripts/deploy.sh` 用 `--dart-define=APP_BUILT` 放進去。比它舊的分頁整頁擋住，按「重新整理」換成新版。網頁版平常自己會更新，只有後端改了、舊分頁不能再用時才調。先部署新版，再設成那個 commit 的時間（之後的 commit 都比它新）：

```sh
TZ=Asia/Taipei git log -1 --format=%cd --date=format-local:%Y%m%d%H%M <commit> -- app
```

沒經過 `deploy.sh` 建的網頁版（`flutter run`）沒有這個時間，不擋。有沒 commit 改動的建置用的是上一個 commit 的時間；從比較舊的分支部署，時間也比較舊：部署的版本要不低於 `minBuild.web`，不然每個分頁重新整理後還是被擋。改的時候只改要改的欄位（`updateMask.fieldPaths=minBuild.web`），用 `minBuild` 會把整個 map 換掉、清掉另外兩個。

先確認新版已經在商店上架、大家更新得到，再調高。`ios` 的按鈕用 `app/lib/state/app_build.dart` 的 `appleAppId`（App Store Connect →「App 資訊」的 Apple ID）打開 App Store，App 上架之前那一頁打不開。


```sh
PROJECT=marthasit   # 或 marthasit-dev
curl -sS -X PATCH \
  -H "Authorization: Bearer $(CLOUDSDK_ACTIVE_CONFIG_NAME=martha gcloud auth print-access-token)" \
  -H 'Content-Type: application/json' \
  "https://firestore.googleapis.com/v1/projects/$PROJECT/databases/(default)/documents/platform/app?updateMask.fieldPaths=minBuild.android&updateMask.fieldPaths=minBuild.ios" \
  -d '{"fields":{"minBuild":{"mapValue":{"fields":{"android":{"integerValue":"12"},"ios":{"integerValue":"12"}}}}}}'
```

網頁版：

```sh
curl -sS -X PATCH \
  -H "Authorization: Bearer $(CLOUDSDK_ACTIVE_CONFIG_NAME=martha gcloud auth print-access-token)" \
  -H 'Content-Type: application/json' \
  "https://firestore.googleapis.com/v1/projects/$PROJECT/databases/(default)/documents/platform/app?updateMask.fieldPaths=minBuild.web" \
  -d '{"fields":{"minBuild":{"mapValue":{"fields":{"web":{"integerValue":"202611291030"}}}}}}'
```

或在 Firebase Console 的 Firestore 直接改。App 不能寫這份文件（`firestore.rules`）。

## iOS 推播與 Sign in with Apple

兩個都要付費開發者帳號（#38）。`app/ios/Runner/Runner.entitlements` 已經有 `aps-environment` 和 `com.apple.developer.applesignin`。Xcode 封存上架時，會自動把 `aps-environment` 換成 `production`。

**推播（APNs）**
1. Apple Developer → Identifiers → `app.marthasit`：勾 Push Notifications、Sign in with Apple。
2. Keys → 新增一把金鑰，勾 Apple Push Notifications service（APNs），下載 `.p8`，記下 Key ID 和 Team ID。`.p8` 只能下載一次，要另外備份，不進 git。
3. 兩個 Firebase 專案 → 專案設定 → Cloud Messaging → Apple 應用程式設定：上傳同一把 `.p8`，填 Key ID、Team ID。
4. 實機測：關掉 App，從另一個帳號改服事表，鎖定畫面要收到通知。模擬器收不到 APNs 推播。

**Sign in with Apple**
1. 兩個 Firebase 專案 → Authentication → 登入方式 → 開 Apple。只用 iOS 原生登入時，這樣就夠了。
2. 網頁和 Android 走 Apple 的網頁登入，還要：
   - Apple Developer → Identifiers → Services IDs：新增一個，例如 `app.marthasit.signin`，勾 Sign in with Apple，Primary App ID 選 `app.marthasit`。Domains 填 `marthasit.com`、`marthasit.firebaseapp.com`、`marthasit-dev.firebaseapp.com`。Return URL 填 `https://<專案>.firebaseapp.com/__/auth/handler`，dev、prod 各一個。登入走 `FIREBASE_AUTH_DOMAIN`（兩邊都是 `<專案>.firebaseapp.com`），網頁版放在 marthasit.com 也一樣，不用加 `https://marthasit.com/__/auth/handler`。
   - Keys → 新增一把金鑰，勾 Sign in with Apple。這把金鑰和 APNs 那把可以是同一把。
   - Firebase 的 Apple 登入：Services ID 欄填 `app.marthasit.signin`；「OAuth 程式碼流程設定」填 Team ID、Key ID 和金鑰內容。iOS 的 bundle ID `app.marthasit` 留著，iOS 原生登入靠它。
   - 填好之後，`app/config/<env>.json` 加 `"APPLE_SIGN_IN": "true"`，網頁和 Android 的登入頁才會出現 Apple 按鈕。iOS 一律會出現。Android 也讀同一個檔，所以下一次修補或上架 Android 也會出現 Apple 按鈕（走 Apple 的網頁登入）。
   - 確認 Services ID 和 Return URL：開 `https://appleid.apple.com/auth/authorize?client_id=app.marthasit.signin&redirect_uri=https%3A%2F%2F<專案>.firebaseapp.com%2F__%2Fauth%2Fhandler&response_type=code&response_mode=form_post&scope=name%20email`。出現 Apple 登入畫面就對了；`invalid_client` 是 Services ID 不對，`Invalid web redirect url` 是 Return URL 沒加。
3. **Apple 的隱藏 email**（`…@privaterelay.appleid.com`）只轉寄 Apple 認得的寄件網域。到 Apple Developer → Services → Sign in with Apple for Email Communication，加入 Firebase 寄信的網域：Authentication → 範本裡的寄件者，預設是 `noreply@<專案>.firebaseapp.com`。Apple 會檢查 SPF，Firebase 的網域本來就有。改用自己的網域寄信時，也要把那個網域加進去。
4. **刪除帳號**：用 Apple 登入的帳號在 iOS 上刪除時，App 會請使用者再用 Apple 確認一次，然後撤銷 Apple 的 token（App Store 5.1.1(v)）。網頁和 Android 不能撤銷（firebase_auth 只在 Apple 平台提供），只刪除帳號。
5. 同一個 email 已經有帳號時，Firebase 會拒絕 Apple 登入（`account-exists-with-different-credential`）。App 請使用者先用原本的方式登入，登入後自動連上 Apple。用隱藏 email 的 Apple 帳號不會撞到其他帳號，會是另一個新帳號。

## App Links / Universal Links（教會網址與邀請連結直接開 App）

開 App 的路徑都在 `/c/` 底下：教會網址 `/c/<教會 id>`，邀請連結 `/c/<教會 id>/join/<邀請碼>`。host 等網域買好後一起換（#37）。

推播點開的連結也是教會網址：`/c/<教會 id>?to=<頁面>`，先切到那間教會再開該頁。網頁推播要完整網址，Functions 用 `APP_URL`（沒設就是 `https://<專案>.web.app`）；換成自己的網域時，記得在 Functions 設 `APP_URL`。

`firebase-messaging-sw.js` 只在 Hosting 上能用（要讀 `/__/firebase/init.js`）。用 `flutter run` 在本機跑時，網頁推播不會註冊成功，這是預期的。

網頁推播的顯示規則寫在這個檔案裡：app 的分頁正在使用（有 focus）時，交給 app 用 toast 顯示；其他情況一律顯示系統通知。不照 Firebase SDK 原本「分頁看得見就不顯示」的規則，否則分頁被別的視窗擋住時，Chrome 會另外跳一則「This site has been updated in the background」。點通知時如果已經有分頁開著，SDK 只會切到那個分頁並傳訊息給它，導頁由 app 處理（`push_clicks_web.dart`）。

用 Playwright 接著瀏覽器測推播時，頁面會一直被當成在前景，要先斷開連線，才能測背景通知。

- Hosting 忽略點開頭的檔案，只放行 `.well-known`。`firebase.json` 的 `ignore` 不支援 `!` 例外，所以用 `**/.!(well-known)`。
- **Android**：`AndroidManifest.xml` 的 intent filter 是 `pathPrefix="/c/"`。網站從 `app/web/.well-known/assetlinks.json` 提供簽章憑證的 SHA-256，dev 和 prod 共用這個檔案。
  - 取得 SHA-256：`keytool -list -v -keystore <keystore>`。debug 金鑰在 `~/.android/debug.keystore`，密碼 `android`。
  - 每台 build 的電腦 debug 金鑰都不同，目前只列了一台開發用的 Mac。
  - 上架用的是上傳金鑰（upload key）：`~/.martha/upload-keystore.jks`，密碼在 `app/android/key.properties`（不進 git）。release build 有這個檔就用它簽，沒有就用 debug 金鑰。金鑰和密碼要另外備份；遺失了要到 Play Console 申請重設上傳金鑰。
  - 上傳金鑰的 SHA 已列在 assetlinks 和兩個專案的 Firebase。從 Play 商店安裝的 App 是 Play App Signing 的金鑰簽的（在 Play Console 的「應用程式完整性」查），它的 SHA-1、SHA-256 也要加進這兩處。
  - 原生 Google 登入也看簽章：同一組 SHA-1、SHA-256 要加到 Firebase 的 Android app（`apps:android:sha:create`）。
- **iOS**：`Runner.entitlements` 的 `com.apple.developer.associated-domains` 列 `applinks:<網域>`，和 Android 的 intent filter 同一組網域（`scripts/test/app-links.test.mjs` 會比對）。
  - 網站從 `app/web/.well-known/apple-app-site-association` 提供 App ID（`VFF5B33QVD.app.marthasit`），`components` 只放 `{"/": "/c/*"}`。這個檔沒有副檔名，`firebase.json` 另外給它 `Content-Type: application/json`。
  - App ID 開了 Associated Domains（2026-10-28 用 API 加的 `ASSOCIATED_DOMAINS`）。改 App ID 的功能後描述檔會失效，要用 API 刪掉重建同名的「Martha sit App Store」，放進 `~/Library/MobileDevice/Provisioning Profiles/`。
  - iPhone 是安裝或更新 App 時，經 Apple 的 CDN 讀這個檔，所以網站要先部署，App 才拿得到。CDN 有快取，改了檔案不會馬上生效；查 CDN 上的版本：`curl https://app-site-association.cdn-apple.com/a/v1/marthasit.com`。
  - 在同一個網域裡點連結（例如 Safari 已經開著教會頁）不會跳 App，從訊息、Email 等其他 App 點才會。LINE 這類用內建瀏覽器開連結的 App 不一定會跳。

## 照片辨識匯入（self-host → 代管）

見 `functions/scripts/import-selfhost.ts` 開頭的說明。順序：
1. 先 `--dry-run`，只看筆數。
2. 匯入 dev，對照筆數和內容。
3. 匯入 prod。
4. 執行 `.local/auth-import.sh` 搬帳號。執行完刪掉這個檔案，裡面有密碼雜湊金鑰。
