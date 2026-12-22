# App 自己的活動存在 Firestore，id 用 Google 收的格式

日期：2026-12-22（#228）

教會不連 Google 日曆也要能排活動。我們把活動存在 `churches/{cid}/calendarEvents`，讀的時候由後端和 Google 的合成一份；一間教會只有一個來源，有連接 Google 就以 Google 為準。id 從一開始就是 Google 日曆收的自訂 id（base32hex 的字元，UUID 去掉連字號），因為 id 只能在新增時指定，而服事表用活動 id 當自己的 id：這樣之後搬到 Google 時，服事表不用搬。

## 考慮過的做法

- 所有活動都存一份在 Firestore，和 Google 雙向同步：兩邊同時改會衝突，已連接的教會也要跟著搬資料，所以不做。
- App 直接讀 Firestore，自己和 Google 的合併：省一次後端呼叫，但合併和去重要在 App 再寫一份，舊版 App 也改不到。
- 用 `settings/calendar` 記「用內建行事曆」：舊版 App 看它判斷有沒有連接，會誤判，所以改由請求帶 `appEvents: true`。

## 影響

- 已連接的教會，讀取多一次 Firestore 查詢，回應不變。
- 查詢只用 `until` 一個欄位，不用先部署複合索引；看很久以前的月份會多讀之後的活動。
