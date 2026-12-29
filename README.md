<h1 align="center">
<picture>
<source media="(prefers-color-scheme: dark)" srcset="docs/readme/banner-zh-Hant-dark.webp">
<img src="docs/readme/banner-zh-Hant-light.webp" alt="馬大別忙：教會同工的服事表。" width="100%">
</picture>
</h1>

<div align="center">

**服事表一起排、隨時看，排到你就通知你。**

[![CI](https://github.com/hansli112/marthasit/actions/workflows/martha-ci.yml/badge.svg?branch=main)](https://github.com/hansli112/marthasit/actions/workflows/martha-ci.yml) [![License: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

<a href="https://apps.apple.com/app/id6823826952"><img src="landing/media/zh-Hant/app-store.svg" alt="在 App Store 下載" height="44"></a>&nbsp;&nbsp;<a href="https://play.google.com/store/apps/details?id=app.marthasit&amp;hl=zh-TW"><img src="landing/media/zh-Hant/google-play.png" alt="在 Google Play 下載" height="44"></a>

[網頁版](https://marthasit.com/home) ・ [官網](https://marthasit.com) ・ [功能介紹](https://marthasit.com/features) ・ [使用教學](https://marthasit.com/blog/) ・ [English](README.en.md)

</div>

馬大別忙是給教會同工用的 App，支援 iPhone、Android 和網頁。打開就知道自己哪天服事、負責什麼，不用在一堆 LINE 群組裡找訊息。免費，沒有付費功能，也沒有廣告。

<p align="center">
  <a href="https://youtu.be/UhgTnFJtEzA"><img src="docs/readme/video-cover.webp" alt="播放介紹影片：一換人，就不知道哪一份才是最新的" width="480"></a><br>
  <a href="https://youtu.be/UhgTnFJtEzA">看介紹影片（YouTube）</a>
</p>

## 功能

<p align="center">
  <img src="docs/readme/zh-Hant-screens-1.webp" alt="打開就知道哪天服事：首頁列出自己接下來的服事。臨時不行就找人代：服事表上按「我不行」" width="412">
  <img src="docs/readme/zh-Hant-screens-2.webp" alt="好幾週一起排：安排服事的表格。活動都在行事曆：月曆和活動清單" width="412">
</p>

<div align="center">
<table>
<tr>
<td><b>同⁠工</b></td>
<td align="left">
首頁列出接下來的服事<br>
被排進服事表時收到通知，服事前收到提醒<br>
事先標好不能服事的日子<br>
臨時不行可以找人代，也能交換服事
</td>
</tr>
<tr>
<td><b>安⁠排<br>服⁠事</b></td>
<td align="left">
好幾週排成一張表，拖一格就跟別週對調<br>
選人時看得到誰那天不行、這個月排了幾次<br>
服事表拍照，或選 PDF、Word、Excel 檔匯入<br>
把一個月的服事表做成圖片分享
</td>
</tr>
<tr>
<td><b>行⁠事⁠曆<br>和⁠聚⁠會</b></td>
<td align="left">
連接教會的 Google 日曆，在 App 裡查看和編輯活動<br>
聖誕晚會、退修會這類活動也能排服事表<br>
小組長聚會後填人數，忘了填會提醒<br>
奉獻統計（預設關閉），只記每場總額，不記個人
</td>
</tr>
<tr>
<td><b>教⁠會<br>管⁠理</b></td>
<td align="left">
傳邀請連結，同工點開就能加入<br>
管理員、牧者、行政和負責人各有自己的權限<br>
服事表異動可以轉發到教會自己的工具，例如用 n8n 傳到 LINE<br>
管理員可以匯出教會的全部資料
</td>
</tr>
</table>
</div>

可以用 Apple、Google 或 email 登入。每項功能的畫面見[功能介紹](https://marthasit.com/features)，操作方式見[使用教學](https://marthasit.com/blog/)。

> [!NOTE]
> 舊的自架版（教會同工助手）在 [`selfhost`](https://github.com/hansli112/marthasit/tree/selfhost) 分支，已停止更新；要搬過來見[搬家教學](https://marthasit.com/blog/move-from-self-host/)。

## 技術

Flutter（iOS、Android、Web）加 Firebase。所有教會共用同一套服務，資料與權限依教會隔離；虛線是示範與測試用的替代後端。

```mermaid
flowchart TB
  subgraph clients["用戶端與網站"]
    hosting["Firebase Hosting"]
    site["靜態網站<br/>首頁、教學、支持頁"]
    web["Flutter Web / PWA"]
    native["Flutter iOS / Android"]
    ui["共用 Flutter 畫面<br/>Riverpod 狀態與路由"]
    hosting --> site
    hosting --> web
    web --> ui
    native --> ui
  end

  subgraph backend["App 後端邊界"]
    api["Backend<br/>ChurchData / CloudApi"]
    firebase["FirebaseBackend"]
    memory["MemoryBackend<br/>離線示範與流程測試"]
    api --> firebase
    api -.-> memory
  end

  subgraph cloud["Firebase 服務"]
    auth["Authentication<br/>帳號與登入"]
    db[("Firestore<br/>教會、同工、服事表")]
    storage["Storage<br/>教會圖示、搬家檔"]
    functions["Cloud Functions<br/>asia-east1"]
  end

  ui --> api
  firebase --> auth
  firebase -->|Security Rules| db
  firebase -->|Security Rules| storage
  firebase -->|特權操作與外部整合| functions
  functions --> db
  functions --> calendar["Google Calendar<br/>行事曆讀寫"]
```

各元件的分工、登入與通知流程見 [`docs/architecture.md`](docs/architecture.md)。

### 快速開始

不用建 Firebase 專案、不用網路，就能跑記憶體裡的示範教會：

```sh
cd app
flutter run -d chrome --dart-define=MARTHA_ENV=demo
```

接本機 Firebase emulator、跑測試和後端介面的約定見 [`docs/development.md`](docs/development.md)。

### 資料夾

| 路徑 | 內容 |
| --- | --- |
| `app/` | Flutter App（iOS、Android、Web） |
| `functions/` | Cloud Functions（TypeScript，asia-east1） |
| `firestore.rules`、`storage.rules` | 安全規則，測試在 `firestore-tests/` |
| `landing/` | 網站：landing page、支持頁、教學文章（`blog/*.md`）、法律文件草稿 |
| `tools/e2e/` | 瀏覽器 smoke test、截圖、效能量測 |
| `scripts/` | `check.sh`（全部檢查；`check.sh scripts` 只跑 `scripts/test`）、`firebase-project.sh`（建立專案） |
| [`docs/insights/`](docs/insights/README.md) | 使用者分析：目前的結論、每期指標、怎麼重跑 |

其他文件：[設計](docs/design.md)、[資料模型與權限](docs/data-model.md)、[用語](CONTEXT.md)、[介面原則](docs/design-principles.md)。

## 自己部署

代管版是唯一受支援的使用方式。程式碼採 MIT 公開，技術同工可以自己部署，但**不受支援**：沒有安裝精靈、沒有升級指引，問題請自行處理。要離開代管版，管理員可以在「教會資訊 → 匯出資料」下載全部資料。

想自己部署的話，起點在：

- `scripts/firebase-project.sh`：建立 Firebase 專案、開服務、寫 App 設定
- [`docs/firebase-setup.md`](docs/firebase-setup.md)：專案設定步驟與要手動完成的部分

## 授權

程式碼採 [MIT](LICENSE)。「馬大別忙」名稱與圖示不在 MIT 授權範圍內，fork 請改名。

希望每間教會都能免費使用，請勿把它包裝成商業產品販售（這是期望，不是授權條件）。

有問題可以寫信到 [support@marthasit.com](mailto:support@marthasit.com)。
