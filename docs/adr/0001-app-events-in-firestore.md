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
- 刪除會留下只有 `deletedAt` 的文件。光看 id 的樣子分不出是不是我們的活動，留記號才不會把以前 Google 活動的服事表誤取消。

## 後續階段要守的

搬到 Google（第 3 階段）之前：

- 「沒連接」和「暫時讀不到 Google」要分開，不能都用 null。現在 `checkEventRosterGroup`、`followTimeZone`、`syncEventRosters`、`calendarFeed`、`weeklyRoster` 都把 `calendarAccess` 的 null 當成沒連接，`isOurs(…, null)` 就把全部活動當成我們的。一旦有活動寫了 `calendarId`，Google 暫時讀不到時會拿舊副本比對，誤刪或誤改服事表。
- 連接期間在 App 改或刪已經在 Google 的活動，要同時更新我們的副本，不然中斷後會退回舊內容。
- 同一個 id 兩邊都有、但還沒寫 `calendarId` 時，讀和寫要用同一份。現在 `withOurs` 顯示 Google 的，`calendarWrite` 改的是我們的。
- 新增到 Google 前，先記下要搬去哪一本，中途失敗才接得回來。
- 存上次同步的基準，才分得出兩邊各改了什麼。
- 刪除記號已經有了；搬移要拿它補刪 Google 那一份，並決定保留多久。

中斷連接（第 4 階段）：

- 查找活動的 id 要收 `_`，因為重複活動某一天的 id 含 `_`。「能不能當 Google 自訂 id」仍用現在嚴格的檢查（`EVENT_ID`），兩個要分開。
- 含 `_` 的活動換到另一本日曆時不能沿用 id，要給新 id，並把服事表接到新的 id。
