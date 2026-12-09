# 資料模型與權限規格

這份是規格，`firestore.rules` 是它的實作，`firestore-tests/rules.test.js` 是驗收。
三者不一致時以這份為準，再回頭改另外兩個。之後若搬離 Firestore，照這份重寫權限。

## 路徑

| 路徑 | 內容 |
|---|---|
| `users/{uid}` | 全域個資：`name`、`email`、`locale`（自己選的語言，跟隨系統時沒有）、`appLocale`（App 實際顯示的語言：推播照它寫；建教會、搬家沒說語言時，預設內容和「待定」也照它）、`fcm`（`{deviceId: token}`）、`photoAiConsentAt`（同意照片辨識把照片和同工名單送到 Gemini 的時間，只能本人寫）、`notificationsSeenAt`（`{cid: 看過的最新一則通知的時間}`，通知列表的已讀，到毫秒；只能本人寫，最多 100 間）、`seenOn`（最後一次打開 App 的日期，UTC+8 的 `YYYY-MM-DD`，App 每天第一次打開時寫，只能本人寫；給平台統計的「7 天內打開過的人」）、`createdAt`、`updatedAt` |
| `users/{uid}/notifications/{id}` | 通知列表（#89），只有本人讀、本人可以刪（通知列表左滑刪除，2026-12-09）、只有後端寫（建立和修改）：每一則推播（`functions/src/push.ts` 的 `notifyMembers`）都替收件的同工存一筆，關掉那種通知的也存，只是不推播。`cid`、`kind`（通知種類）、`title`、`body`（照收件人的 `appLocale`）、`link`（App 路由，和推播點開的一樣）、`at`（送出時間，後端的時間）。同一則推播在每個人的列表用同一個 id，推播的連結帶著它（`/c/{cid}?to=…&notification={id}`），點了 App 就把那則算已讀。30 天後每天清掉（`forgetOldNotifications`）；退出或被移出教會時刪掉那間教會的（`onMemberDeleted`），刪帳號時整個刪掉 |
| `churches/{cid}` | `attendanceSince`（回報人數開的那天，`YYYY-MM-DD`；關著沒有這個欄位，#85）、`joinRequestsClosed`（`true`：不開放申請加入；開著沒有這個欄位，#88）、`name`（不能是網址：以 `scheme://`、`www.` 或 `marthasit.com` 開頭的，`createChurch`、`renameChurch` 回 `invalid-argument`，detail `nameIsUrl`，2026-12-07；可以和別的教會同名，管理員經 `renameChurch` 改；2026-11-23 前建立的另有 `nameKey`，以前同名檢查用，已經沒用到）、`status`（`active` / `suspended` / `deleted`）、`createdBy`、`createdAt`、`deletedAt`、`logoVersion`（logo 的 Storage generation）、`homeName`（主畫面名稱，選填，最多 8 字）、`timeZone`（教會的時區，IANA 名稱，限 `functions/src/timeZones.ts` 的 32 個；建立時照建立者手機的時區，之後管理員經 `setChurchTimeZone` 改；沒有這個欄位的是 #73 之前建立的，一律當 `Asia/Taipei`） |
| `churches/{cid}/members/{uid}` | `uid`（= doc id，collection group 查詢用）、`name`、`email`、`role`、`groups`、`zones`（每個 `{serviceType, duties, smallGroups}`）、`zoneTypes`、`identities`（身分，見〈角色與群組〉）、`leadTypes`、`leadMinistries`、`leadSmallGroups`、`leadDuties`、`smallGroups`、`ministryStaff`（所在事工的 ID，2026-12-06）、`notificationPrefs`（`muted`：關掉的通知種類；`reminderTiming`：服事提醒哪天，`weekly`（每週一）／`dayBefore`（服事前幾天）／`both`，沒有就是 `weekly`；`reminderDays`：服事前幾天，1–14，沒有就是 1；`reminderHour`：幾點提醒，教會時區的 6–22 整點，沒有就是 19）、`joinedAt`、`identitiesBy`（後端改身分時記誰要改的，`{uid, at}`：給身分的推播不發給他本人；只看這次寫入有沒有換過；改服事項目名稱時另有 `dutyRenamed: {service, from, to}`，這一項的負責人不算多了身分，不推播） |
| `churches/{cid}/rosters/{id}` | 服事表，`type` 是聚會別 ID，`dateKey` 是 `YYYY-MM-DD`，id 是 `<dateKey>_<type>`。活動的服事表（掛在行事曆活動上）的 id 是 `ev_<活動 id>`，沒有 `type`，改成 `kind: 'event'`、`eventId`、`title`（活動名稱）、`dateKey` 與 `endDateKey`（活動的第一天、最後一天，教會的時區）。名稱和日期由 `calendarWrite`（在 App 改的）和 `syncEventRosters`（各教會當地每天 6:30、12:30、18:30，在 Google 日曆直接改的；教會改時區時也立刻照新時區重算一次，不發通知）照活動更新。另外記 `group`（活動屬於哪個群組，`service:<id>` 或 `ministry:<id>`，全教會的沒有這個欄位；#84）、`calendarId`（活動在哪本行事曆）、重複活動的 `recurringEventId` 與 `originalStart`，建立時 App 寫，之後只有後端改。活動刪掉時後端加上 `cancelledAt`（取消：不顯示、不提醒，留著給復原；30 天內活動回來就恢復，過了就刪掉），只有後端寫這個欄位。聚會的某一天沒有聚會時記 `noService: true`（這天沒有聚會，2026-11-24），寫的時候同時把每一項的人清掉，被移出的人收到「12/27 主日崇拜 沒有聚會」；恢復聚會就拿掉這個欄位，人不會回來。沒有聚會時可以另記 `noServiceReason`（原因，選填，去掉頭尾空白，最多 30 字，2026-12-01；規則擋字串、120 個 UTF-16 單位），和標「沒有聚會」同一批人寫（排得到整天的人，那天還沒過）；只在 `noService` 時有意義，空的不寫，恢復聚會一起拿掉。每週服事表的 webhook 有原因時帶 `noServiceReason`。改到別天（#93，2026-12-09）：原本那天記 `noService: true` 加 `movedTo`（新的那天，`YYYY-MM-DD`），人和特別活動清空；新的那天建一份 `<新 dateKey>_<type>`，帶原本的人和特別活動，另記 `movedFrom`（原本那天）。兩份由 App 在同一個 batch 寫（不經 callable）；新的那天不能是過去、不能是原本那天、不能是那個聚會本來就有聚會或已經存了服事表的日子。改回：原本那天拿回新那天的人和特別活動、拿掉 `noService` 和 `movedTo`，新那天的服事表刪掉。規則只檢查 `movedTo` 是日期、只在 `noService` 時有、不是自己那天，`movedFrom` 是日期、不是自己那天。原本那天被移出的人收到「10/4 主日崇拜 改到 10/10（週六）」；新那天的寫入（`movedFrom` 出現、改變或拿掉）照寫的內容通知（不併進那天的延後推播）。每週服事表的 webhook 帶 `movedTo`（只在 `noService` 時）和 `movedFrom`；行事曆不動。服事交給小組時，那一項的 `people` 照樣寫小組的名字（舊版 App 看到的就是這個名字），另記 `groups`（名字 → 小組 id，只有交給小組的服事才有這個欄位）：小組裡的每個人（同工和沒有帳號的同工，照當下的 `smallGroups`）都算排到這一項，收到服事提醒、排進移出的通知（「你被排進 12/27 主日崇拜：招待（喜樂小組）」），「我接下來的服事」也有；不能找人代。小組改名時後端（`editSmallGroup`）把每天服事表上的名字一起改；小組刪掉後只剩名字，不再算任何人。排的人在選人畫面按「先空著」故意留空的那一項記 `undecided: true`（待定，2026-12-01）：只在 `people` 是空的時候有，排進人就拿掉，沒按過的空格沒有這個欄位；安排服事的「N 格空著」和「已排好」把它當排好了，每週服事表的 webhook 那一項帶 `undecided: true`。規則讀不到每一項裡面，服事項目負責人經 `editLedDuties` 寫，後端只收布林、只改得到他負責的那幾項。服事項目負責人透過後端（`editLedDuties`）改的，另記 `editedBy`（`{uid, at}`，`at` 和這次的 `updatedAt` 同一個時間）：觸發器沒有登入的寫入者，靠它認出是誰改的，不通知他本人；之後後端的其他寫入時間對不上，就不算他的。特別活動存在 `events`（`{name, color}`，`color` 是六色的 0–5）；沒有 `color` 的是那天的每週主題（2026-12-01），只在那一天、不進聚會的常用特別活動，存的時候排在最前面；App 在主題自己的 sheet 寫，一天一個，最多 30 字（規則不擋）；舊版 App 讀成第一色（紅）。每週服事表的 webhook 把它們分開送（2026-12-04）：每個 service 的 `theme`（沒有 `color` 的名字，兩個以上照 App 用「 · 」接起來，沒有是 `null`）和 `specialEvents`（有 `color` 的名字，照存的順序），舊的 `events` 照舊，是全部的名字、主題在前，給已經接上的串接用；沒有名字的不算。匯入時沒有 `color` 的也是主題（匯出再匯入不變），有的話要是 0–5；照片辨識（2026-12-09）也一樣，而且一天只給一個每週主題：課名、服裝顏色（沒有課名的整列合併特別日就用它的名稱）合成一個沒有 `color` 的名字，用「 · 」接（例如「1. 上帝的禮物 · 白」），節期標籤等特別活動才給顏色 |
| `churches/{cid}/smallGroups/{id}` | 小組（#85）：`name`、`service`（屬於哪個聚會）、`weekday`（1 是週一…7 是週日）、`every`（1 每週、2 隔週）、`monthWeeks`（每月第幾個 `weekday`，1–4，有這個就不看 `every`）、`startsOn`（從這天起聚會，要是 `weekday` 那天；隔週照它算哪幾週）。後面幾個只有回報人數用到，可以沒有。`order`：在那個聚會的小組裡排第幾（0 起，拖曳排序時後端一次寫那個聚會的全部小組；沒有的排最後，照名字；改小組時後端留著，換到別的聚會就清掉）。只有後端寫（`editSmallGroup`），同工都讀得到 |
| `churches/{cid}/gatherings/{id}` | 其他聚會：只為了回報人數的聚會（禱告會、長者共餐）。`name`，聚會時間和小組一樣（`weekday`、`every`、`monthWeeks`、`startsOn`）。`order`：在其他聚會裡排第幾（0–199，拖曳排序時一次寫全部，有人剛新增或刪掉就算衝突；沒有的排最後，照名字；改名或聚會時間時留著）。同工都讀得到（填的人要看名字），管理員和行政直接寫、刪；刪了填過的人數留著 |
| `churches/{cid}/settings/smallGroups` | 只有後端寫：`ids`，用過的小組 ID，只增不減 |
| `churches/{cid}/attendance/{群組}` | 回報人數（#85），`{群組}` 是 `service:<id>`、`small:<id>`、`gathering:<id>` 或 `ministry:<id>`（事工，#74）：`fillers`（負責回報，uid，最多 20 個）、`fillerDuties`（負責回報的服事項目名稱，最多 20 個，只有 `service:` 有；當天排在那個項目上的人可以填那天的人數，2026-12-06）、聚會以前的聚會時間（`everyWeek` 每週，或 `every: 2` 加 `startsOn` 隔週，或 `monthWeeks` 加 `startsOn` 每月；2026-11-26 起不再寫，只有 `everyWeek` 和它的 `startsOn` 還決定那天之前哪幾週要填）、`pauses`（暫停，每段 `{from, until}`：從 `from` 到 `until` 前一天不算；結束了也留著，那幾週才不會變成「未填」，最多 50 段）、`moves`（改到別天，#93：`{原本那天: 新的那天}`，只有 `small:`、`gathering:`、`ministry:` 有，聚會別的改到別天記在服事表上；原本那天不用填、新的那天要填；App 寫的時候丟掉兩天都早於人數總覽範圍的，最多 50 筆）。事工的聚會時間放在這裡（`ministry:` 才有，和小組、其他聚會一樣是 `weekday`、`every`、`monthWeeks`、`startsOn`，規則照樣檢查 `startsOn` 要是 `weekday` 那天；沒有 `weekday` 就是沒設、不用填），由事工負責人、管理員和行政寫，App 一次整組換掉（#74）；不放在 `settings/ministries`，因為那份只有管理員寫、拖曳排序時整個陣列重寫，舊版 App 會把不認得的欄位丟掉。底下 `days/{dateKey}` 是那次聚會的人數：`count`（0–100000）加選填的 `note`（最多 500 字，可以換行）、選填的 `newcomers`（新朋友）和 `decisions`（決志，2026-12-06）：只記人數不記名字，算在 `count` 裡面，所以都是 0 到 `count` 的整數（規則和後端 `fillAttendanceTogether`、`fillAttendanceByDuty` 都驗），沒填就沒有這個欄位；或 `none: true`（這次沒聚會）；`by` 是填的人。聯合小組（#93）：填的那個小組多 `together`（一起聚會的小組，最多 20 個），被勾到的小組那天只有 `with`（填的那個小組）；這兩個欄位只有後端寫（`fillAttendanceTogether`） |
| `churches/{cid}/attendanceAsks/{群組}` | 人數總覽的「提醒」（#93）上次按的：`on`（教會當地哪一天按的，一天一次）、`day`（哪次聚會）、`by`、`at`。只有後端讀寫（`remindAttendance`） |
| `churches/{cid}/unavailable/{uid}` | 不能服事的日子（#91）：`spans`（每段 `{from, to, note}`，`YYYY-MM-DD`，兩頭都算；`note` 選填，最多 30 字；最多 100 段；別人替他填的那段另有 `by`（填的人的 uid）和 `byName`（他當時的名字，本人那頁寫「林豪佳填的」用：一般同工讀不到同工名單），本人填的沒有）、`updatedAt`（上次存的時間，後端寫成比前一次晚至少 1 毫秒的 Timestamp；存的時候帶上看到的那個版本，見下面）；文件 id 是同工的 uid，沒有帳號的同工是 `pendingMembers` 的 id；`asked`（請同工填問了他什麼：`{at, from, to}`，月份 `YYYY-MM`，只問他還沒送的月份：`from` 跳過從 `from` 起送過的那一段，`to` 往前跳過到 `to` 為止送過的那一段；還沒送完、月份還沒全過又被通知時月份接成一段，過了的月份不算）、`sentAt`（上次按「送出」或「都可以服事」）、`sentMonths`（送過哪些月份，`[{from, to}]`，月份 `YYYY-MM`，兩頭都算，照 `from` 排、互相不重疊也不相連；送出時把當時的 `asked.from`–`asked.to` 併進原本的，重疊或相連的接成一段，沒被問過就送出不寫；兩段中間沒被問過的月份不算送過，2026-12-07 #122）、`sentThrough`（送過的最後一個月，`YYYY-MM`，送出時和 `sentMonths` 一起寫；現在只為還沒更新的舊版 App 相容，新版只讀 `sentMonths`。舊版把它當成「到這個月以前都送過」，所以寫 `asked` 時，如果它不早於 `asked.from`，後端把它降到 `asked.from` 的前一個月，舊版才會把中間沒送的月份顯示成要填；沒有 `sentMonths` 的舊文件要降的話，同一次把原本的寫成 `sentMonths`：`[{2000-01, 原 sentThrough}]`，2026-12-07 #122）。誰填了看選的每個月是不是都在 `sentMonths` 的同一段裡，總覽的「這個月還沒填」看這個月在不在 `sentMonths` 裡（只送過以後的月份，這個月仍算還沒填），本人那頁的「已送出」和首頁那列看 `asked.from`–`asked.to` 是不是都送過；改過日子（`updatedAt`）不算。沒有 `sentMonths` 的舊文件，讀成從很早（2000-01）到 `sentThrough` 的一段，意思和以前一樣；下次送出才寫 `sentMonths`（`testdata/church_rules.json` 的 `sentMonthsRead`、`sentOnSend`、`sentCovers`）。2026-11-29 前送出的只有 `sentAt`，用 `functions/scripts/backfill-sent-through.ts` 補（補的是 `sentThrough`）。`spans` 經 `saveUnavailableDays` 寫（規則看不到清單裡面，由後端檢查每一段和原因的長度；合併寫入，`asked`、`sentAt`、`sentMonths`、`sentThrough` 不動）：本人寫自己的；管理員和行政可以替任何人寫（`uid`），其他排服事表的人（聚會負責人和牧者、事工負責人、服事項目的負責人）只能替沒有帳號的同工寫（`testdata/church_rules.json` 的 `unavailableWriting`）。和存之前一樣的那段（同樣的起訖和原因）保留原本的 `by`，其他的算這次存的人的：本人存的沒有 `by`，別人存的寫他（`testdata/callables.json` 的 `saveUnavailable`）；所以本人改過一段，那段就變回自己的。版本檢查：App 帶 `since`（改的時候看到的 `updatedAt`，毫秒；還沒有文件是 `null`），在 transaction 裡和現在的 `updatedAt` 比，不一樣就拒絕（`conflict`），App 顯示「剛有人改過，已經換成最新的」，換成讀回來的再讓人改；回答這次的 `updatedAt`，接著存的下一筆用它。舊版 App 不帶 `since`，照舊直接寫。替人填不算送出：`sentMonths` 只有本人按「送出」才寫，請同工填照樣問他。不通知本人。`sendUnavailableDays` 只寫本人的；`asked` 由 `askUnavailable`、`remindUnavailable` 寫，兩個都只寫給選的月份還沒全送過的人；本人和排服事表的人（admin、行政、聚會負責人和牧者、事工負責人，`testdata/church_rules.json` 的 `unavailableReading`）讀得到。一律整天、全部聚會。過了的那段在本人下次存的時候拿掉；退出或被移出教會時刪掉（`onMemberDeleted`）。沒有帳號的同工被認領或合併時，搬到新帳號那份（`moveUnavailable`，在刪 pending 之前）：和他自己的段落併在一起，重疊或相連的接成一段，原因取先寫了的那個，兩段都是別人填的才留 `by`；他的 `asked`、`sentMonths`、`sentThrough` 不動。沒有帳號的同工被刪掉時一起刪（`onPendingMemberDeleted` 的 `dropUnavailable`） |
| `churches/{cid}/unavailableAsks/{聚會別}` | 不再使用（2026-11-29）：以前記上次通知同工填的 `at`、`by`、`from`、`to`、`told`，誰填了改看每個人的 `sentMonths`。後端不再寫，規則不給讀寫；留著的舊文件只給 `backfill-sent-through.ts` 讀 |
| `churches/{cid}/rosterNotes/{rosterId}` | 服事表的備註，一天一則（`rosterId` 就是那天服事表的 id，活動的是 `ev_<活動 id>`）：`text`（最多 500 字）、`files`（最多 5 個，每個 `{id, name, type, size, url}`：什麼檔案都可以，20MB 以內，檔案在 Storage 的 `churches/{cid}/rosterNotes/{rosterId}/{id}`，`url` 是下載網址）、`dateKey`（服事表的最後一天）、`by`、`updatedAt`。同工都讀得到；只有後端寫（`saveRosterNote`）：排得到那天任何一項的人（管理員、行政、聚會負責人和牧者、那個聚會服事項目的負責人（`leadDuties`，只限聚會的服事表，不含活動）；活動的照 `Member.arrangesEvent`），活動的服事表要已經存了：還沒存過的活動，App 寫備註時先把畫面上的服事表（重複的活動連預設帶入的上一次服事項目）存下來，成功了才存備註。新的檔案要先上傳到那個路徑，`url` 要是 Storage 給那個檔案的下載網址，大小和類型由後端從 Storage 讀。最後一天在 UTC 已經過了一天以上的不能再改。拿掉的檔案由 `onRosterNoteWritten` 刪；`dateKey` 過了 30 天（活動改到更晚的，照服事表新的最後一天），每天的清理（`purgeDeletedChurches` 裡的 `forgetOldRosterNotes`）連檔案一起刪，上傳了沒存的檔案一天後也刪 |
| `churches/{cid}/shareSnapshots/{聚會別}_{YYYY-MM}` | 分享成圖片上次傳出去的那張（2026-11-28），下一次分享照它標出異動；一個聚會每月一份，誰分享都蓋掉同一份。`type`（聚會別）、`month`（`YYYY-MM`，和 id 對得上）、`duties`（圖上有列的服事項目，最多 200 項）、`days`（圖上的每一天，最多 31 天：`{date, duties: [{role, people: [{name, id}]}]}`，只放有人的格子；`id` 是 uid 或沒有帳號的同工 id，小組是 `group:<小組 id>`，打字的名字沒有 `id`，比對時照名字）、`sharedAt`（伺服器時間）、`by`（分享的人，只能是自己）。App 在「分享」成功後直接寫，圖上沒有的服事項目（服事項目的負責人只分享他的）留著上次的；不刪 |
| `churches/{cid}/swapRequests/{id}` | 找人代／交換（#92），只有後端寫（`askCover`、`askSwap`、`answerSwap`、`undoSwap`、`withdrawSwap`，`functions/src/swaps.ts`）：`kind`（`cover` 請人代／`swap` 交換）、`serviceId`、`dateKey`、`rosterId`、`duty`、`from`、`fromName`（問的人和他在服事表上的名字）；請人代另有 `asked`（問了誰：名單上那天有空的人，`testdata/swaps.json` 的 `coverAsked`；空的是沒人可問，改告訴負責人和那天服事表上的人，`nudged` 一開始就是 `true`）、`passed`（說不方便的）、`nudged`（三天前告訴負責人了）；交換另有 `to`、`toName`、`toDateKey`、`toRosterId`；`askSwap` 不收標了問的人那天不行的 `to`（detail `away`），也不收問的人標了不行的 `toDateKey`。找一位同工代（`to` 不必在名單上，2026-12-06：`coverCandidates` 回 `people` 名單上的、`others` 名單外的；仍不收那天已排同一項、標了不能服事的人）、和別週交換能問誰由後端算（`coverCandidates`、`swapCandidates`，`testdata/swaps.json` 的 `coverAsked`、`swapPartners`）：同工讀不到別人不能服事的日子。`status`：`open`、`taken`（`taker`、`takerName`、`answeredAt`）、`declined`、`withdrawn`、`voided`（服事表改了、日子過了）；`sendAt`（夜裡問的，7:00 送；送了是 `null`）、`fromAt`（夜裡回的，7:00 告訴問的人）、`leadsAt`／`leadsTold`（夜裡接手的，7:00 告訴負責人）、`createdAt`。問的人、`asked` 裡的人、`to` 讀得到。接手時後端改服事表，寫 `via: 'swap'` |
| `churches/{cid}/households/{id}` | 家人，只有後端寫（`addFamily`、`answerFamily`、`removeFamily`，管理員的 `removeFromHousehold`，`functions/src/family.ts`）：`people`（在裡面的人：uid 和沒有帳號的同工 id）、`noAccount`（`people` 裡沒有帳號的）、`invited`（問了、還沒回的 uid）、`invitedBy`（uid → 誰問的）、`names`（每個人在這間教會的名字：一般同工讀不到同工名單）。沒有帳號的直接加進 `people`；有帳號的先進 `invited`、推播問他（`family` 這一種，App 的通知設定裡沒有、關不掉），接受時他在的其他家併進來、刪掉；他已經在兩個以上的家時不併，只加入這一個。有帳號的不剩、或只剩一個人就刪。有帳號的一般只在一個家；沒有帳號的可以在好幾個家（爸媽各自加了才連起來），認領後照樣留在每個家（`repointFamily`）。同工退出、沒有帳號的同工刪掉時拿掉，他問的人也一起收回（`leaveFamilies`）；改名照 `renameInChurch` 一起改。服事表異動、安排服事的通知和服事提醒，沒有帳號的人照 `noAccount` 找家裡有帳號的人通知（`notifyAbout`、`familiesOf`），排的人自己不通知 |
| `churches/{cid}/pendingMembers/{舊 uid 或自動 id}` | 沒有帳號的同工（畫面上寫「沒有帳號」）：從舊版搬來的（id 是舊 uid），或聚會的同工頁打名字新增的（`addByName`，自動 id，沒有 email，另有 `addedBy`、`addedAt`；管理員、行政或那個聚會的負責人，不能和教會裡任何人同名）。`name`、`email`、`emailHash`、`role`、`groups`、`zones`、`zoneTypes`、`smallGroups`（在這裡放進的小組 id；搬來時的小組是 `zones` 裡的名稱）、`ministryStaff`（事工 ID，同上）、`identities`（管理員先替他設好、認領後帶過去的身分，只能是管理員、牧者、行政，2026-12-09 #107；規則只讓管理員改這一個欄位，App 經 `setPendingIdentities` 寫；只有 email 驗證過的認領、管理員允許的認領和合併（`takeWaiting`、`answerClaim`、`mergePending`）會帶，打名字認領不帶，合併前確認會列出會多哪些身分；後端 `presetIdentities` 只留這三種，帶過去時併進同工的 `identities` 再照 `withIdentities` 攤平）、`notificationPrefs`、`rosterIds`（搬家時記下有他名字的服事表）、`heardBy`（他每個家裡有帳號的人的 uid，會收到他的通知；`households` 寫入時的觸發器 `onHouseholdWritten` 維持，排的人讀不到家人，安排服事算 N 用它：只有按的人自己會收到就不算；之前的家用 `functions/scripts/backfill-heard-by.ts` 補一次）。後端建立，管理員可以刪；服事項目、聚會、小組和同工一樣由 `setDuty`、`setGroupMember` 改（後端找不到同工就找這裡）；服事表可以排他，`uids` 連到這個 id，通知同工不算他。用它的 email（驗證過）經 `redeemInvite` 加入、或申請被 `answerJoinRequest` 允許時，直接認領（`takeWaiting`）。認領或合併時偏好與小組併入同工，所有連到這個 id 的服事表（`rosterIds` 和之後排的）都改連到新帳號，排的人替他填的不能服事的日子（`unavailable/{這個 id}`）也搬過去 |
| `churches/{cid}/joinRequests/{uid}` | 申請加入（#88）：`uid`、`name`、`email`（申請時帳號的）、`note`（選填，最多 100 字）、`createdAt`、`rejectedAt`（管理員拒絕的時間）。只有後端寫（`requestToJoin`、`withdrawJoinRequest`、`answerJoinRequest`），只有 admin 讀得到；申請的人從 `churchPreview` 知道自己的申請怎麼了。這台裝置的教會清單沒跟上、其實已經是同工時：`churchPreview` 回 `member: true`，App 一打開這頁就重讀教會清單、直接進教會（重讀一次，還是沒有就留在這頁）；這時按申請也不寫申請，`requestToJoin` 回 `member: true`，一樣重讀。`createdAt` 滿 30 天就算沒有，每天清掉 |
| `churches/{cid}/joinRequestPushes/{uid}` | 只有後端讀寫：`uid`、`at`（上次為這個人的申請推播給管理員的時間）。同一個人一天內只推播一次，取消再申請也不會一直響；超過一天的每天清掉 |
| `pendingIndex/{email 的 SHA-256}` | 只有後端讀寫：`churches`（教會 id → 待認領同工 id） |
| `invites/{邀請碼}` | `cid`、`churchName`、`expiresAt`（31 天內）、`revoked`、`createdBy`、`createdAt`、`zoneTypes`（選填，加入後屬於的牧區，最多 20 個；加入時只留教會還有的聚會別，不帶服事項目）。管理員建立、撤回；還有效的可以把 `expiresAt` 重新算（同樣的聚會再建立時，31 天內），撤回或過期的不行。加入經 `redeemInvite` |
| `churches/{cid}/staff_orders/{type}` | 各聚會別的同工排序 |
| `churches/{cid}/settings/{doc}` | `services`（聚會別，`ids` 只增不減；刪除聚會就是從 `services` 拿掉，可以刪到一個都不剩，`ids` 留著，它的服事表、小組照舊存著但不顯示、不提醒、不算進排了幾次和匯出；舊資料 `enabled: false`（以前的停用）當作已刪除，App 下次存時拿掉，新寫的一律 `enabled: true` 給舊版 App 和 `editService` 讀；每個聚會的 `weekday` 是星期幾（1 是週一…7 是週日），一週聚會好幾天的另有 `weekdays`（兩天以上、照順序，第一天就是 `weekday`，舊版 App 只讀 `weekday`），每一天各一張服事表；只聚會一天的可以隔週（`every: 2` 加 `startsOn`，從那天起每兩週一次，`startsOn` 是那個星期幾）或每月第幾個（`monthWeeks`，1–4 照順序），空白的服事表只排在那幾天，`editService` 檢查（testdata/church_rules.json serviceTime）；有一週好幾天的聚會時寫 `severalDays: true`、有隔週或每月的時寫 `repeats: true`，firestore.rules 擋掉沒寫這兩個欄位的舊版 App 整份覆蓋；舊版 App 改單一聚會（`editService`）時送來的 `before` 少了這些欄位，比對不符一律回「剛被別人改過」，更新 App 才改得了；每個聚會的 `manyDuties` 是多人服事的服事項目，管理員第一次設之前沒有這個欄位，App 照前 8 週猜；`editService` 檢查都在 `duties` 裡，服事項目改名時跟著改）、`ministries`（事工：`ministries` 每個 `{id, name, color?}`，最多 50 個，陣列順序就是畫面上的順序（2026-12-07，管理員在聚會與事工按住拖曳排序，直接重寫整個陣列，`ids` 不動；舊資料照原本的陣列順序）；`color` 是 0–5（紅橘黃綠藍紫，2026-12-06），活動顯示的顏色，新增事工時自動給一個還沒用的，管理員直接寫、負責人走 `setMinistryColor`（只改這個欄位），沒有的（舊事工）App 依它在 `ids` 裡的順序取 `index % 6`；`ids` 只增不減；2026-11-26 前的另有 `duties`、`addedIn`，不再讀）、`roster_templates` 等 |
| `churches/{cid}/settings/link` | 首頁連結：`title`（1–30 字）、`body`（最多 120 字）、`url`（限 `https`）；`source`（每日內容來源，`https`）與 `fetchMinute`（每天抓取時間，教會時區午夜後的分鐘數，15 分鐘為單位）只能經 `setLinkSource` 設定 |
| `churches/{cid}/settings/linkContent` | 只有後端寫，兩種形狀擇一：成功時 `source`、`date`（教會的今天，`YYYY-MM-DD`）、`title`、`body`、`link`、`fetchedAt`；失敗時只有 `source`、`error`、`errorStatus`、`errorAt`，不保留之前的內容 |
| `churches/{cid}/settings/shared` | 只有後端寫（`onSettingsWritten`）：`services`、`ministries`、`calendar`、`link`、`linkContent` 各一份副本，沒有的是 `null`。App 打開時讀這一份，不用接五個；少了哪個 key 就單獨讀那份，自己剛改過的也單獨讀 |
| `linkSources/{cid}` | 只有後端讀寫：內容來源的排程，`source`、`fetchMinute`、`epoch`（設定每變一次就換，晚到的結果不能寫回）、`nextAt`、`lastAttemptDay`（排程這天試過了）、`lastDay`（最後成功的那天）、`attemptId`（抓取中才有） |
| `churches/{cid}/settings/webhook` | Webhook，只有後端寫、只有管理員讀：`url`（`https`）、`events`（`calendar`、`roster`、`weekly`）、`weekly`（每週服事表，2026-11-30：`weekday` 1 是週一…7 是週日、`hour` 教會時區的 6–22 整點，沒設過是週一 19 點；`skip` 不送的聚會 id，最多 20 個，之後新增的聚會照送）、`weeklySentOn`（每週服事表上次送出那天，教會時區的 `YYYY-MM-DD`；同一天不再送，存設定時留著）、`weeklyNowAt`（立即發送正在送的時間，送完刪掉；30 秒內再按會被拒）、`digestHour`（什麼時候送通知，2026-12-02：教會時區的 0–23 整點，收的多半是系統，半夜也能送；沒有這個欄位是立即；有的話行事曆和服事表的異動都先存起來，到這個整點合成一則 `digest.daily` 送出）、`digestSentOn`（每天一則上次送出那天，教會時區的 `YYYY-MM-DD`，同一天不再送，存設定時留著）、`lastDelivery`（`at`、`event`、`ok`、`status`、`error`）。`webhookSave` 沒帶 `events.weekly`、`weekly` 或 `digestHour`（舊版 App）時留著原本的；`digestHour` 帶 `null` 是改回立即，帶 -1 或 24 這種範圍外的拒絕。每小時的 `sendWeeklyRosters` 用 collection group 查 `events.weekly == true`（`firestore.indexes.json` 有這個欄位的 collection group 索引），到了教會時區設定的星期和整點才送 `roster.weekly`。管理員按「立即發送」走 `sendWeeklyNow`：從教會時區的今天起 7 天、照 `skip`，回傳那次的遞送結果，不寫 `weeklySentOn`；沒開每週服事表或沒網址時拒絕 |
| `webhookSecrets/{cid}` | 只有後端讀寫：Webhook的密鑰，用行事曆 token 的金鑰以 AES-256-GCM 加密。第一次設定時後端產生；管理員用 `webhookSecret` 讀回原文，`webhookRotateSecret` 換新的 |
| `webhookOutbox/{cid}/rosterChanges/{eventId}` | 只有後端讀寫：還沒送出的服事表異動，每 5 分鐘合併成一則Webhook後刪除；設了 `digestHour` 的教會留到那個整點，和行事曆異動一起送 |
| `webhookOutbox/{cid}/calendarChanges/{id}` | 只有後端讀寫：設了 `digestHour` 的教會，行事曆每改一筆先存在這裡（`action`、`details`、`at`），到整點由 `sendDigests`（每小時）和服事表異動合成一則 `digest.daily` 送出後刪除；改回立即時，下一次 5 分鐘的 `sendQueued` 把還留著的一起送掉。沒開行事曆異動的教會不存 |
| `plannedPushes/{cid}_{rosterId}_{uid}` | 安排服事（#90）等著「完成」通知的服事表異動（`functions/src/rosterNewsQueue.ts`），只有後端寫：在那頁排（`via: 'plan'`）時，每個被排進或移出的人（排的人自己除外）一筆。`cid`、`rosterId`、`uid`、`roles`（第一筆之前這個人在那天的服事項目；之後照常通知過的、他自己改的、匯入的異動會併進來）、`dateKey`、`serviceId`、`serviceName`、`sendAt`（還沒按是 `null`；夜裡按的是 7:00，另記 `by` 誰按的、`scope` 他排的服事項目，`null` 是整個聚會；同一晚別人再按，`scope` 加上他的）。按「完成」後答「通知」（`notifyPlanned`，能排這個聚會的人）時，那個聚會 `sendAt == null` 的每人合成一則：比對當下的服事表，只說淨變了什麼，過去的日子不說。只送按的人排的範圍：管理員、行政、聚會負責人是整個聚會；服事項目的負責人只有他負責的那幾項，別的項目留著（`roles` 裡他那幾項改成現在的樣子），等排得到的人按（`testdata/roster_changes.json` 的 `told`，App 算 N 也用同一套）。按的人自己不送，他在範圍內的也算知道了；沒有帳號的同工家裡只有按的人有帳號，也沒有人收到，不算在送出的人數裡。送完的刪除，送不出去的整筆留著。這個人又變回原本的樣子（排進又移出，或照常通知過）就刪掉；每小時也刪掉日子在各地都已過去的。答「先不要」就一直留著（過了的日子除外），不會自己送。讀名單的人（admin、行政、負責人）查得到自己教會的，「完成」用它和這次改的（包括這頁之前為了點日期、照片匯入先存的）算出要問「通知 N 位同工？」的 N；沒有帳號的同工看 `pendingMembers` 的 `heardBy`。給管理的人的（2026-11-28，`functions/src/rosterOversight.ts`）id 是 `{cid}_{rosterId}_o`、`role: 'overseer'`、沒有 `uid`（App 數 N 時看 `role` 略過）：每天一筆，`dutiesBefore`（第一筆之前整天的 `duties`；之後照常通知過的、匯入的併進來）、`baseAt`（送過一部分後是 `null`，不再退回更早的版本）、`editedBy`（服事項目 → 在那頁改它的人）、`sendAt`（夜裡按的另記 `pressedBy`：按的人 → 他按的範圍，和 `scope`）。按「通知」時跟著同工的一起送，送過的範圍改成送出時的樣子，都送了就刪；送不出去的不重送（和 `heldPushes` 的一樣） |
| `plannedSeen/{cid}_{rosterId}` | 安排服事按「完成」才一次存起來（2026-11-24），存完問了、答「通知」才通知；後端觸發器讀過那天（`via: 'plan'`）就記下那次的 `updatedAt`，`notifyPlanned` 收到 `rosterIds` 時等這些天都讀過（最多 20 秒）才找 `plannedPushes`。`cid`、`updatedAt`、`at`（記下的時間，一天後每小時的工作刪掉）。只有後端讀寫 |
| `joinedPushes/{cid}` | 只有後端讀寫：用邀請加入的人還沒推播給管理員的。`cid`、`lastAt`（上次推播）、`names`（之後加入的名字，依序；2026-11-16 前只有第一個，存在 `first`，送出時照樣讀）、`uids`（之後加入的人）、`count`（之後加入幾人）、`sendAt`（什麼時候合成一則送，沒有等著的是 `null`）。一小時最多推播一次，22:00–7:00 等到 7:00；每 15 分鐘的排程送出，教會刪除時一起刪 |
| `heldNotifications/{自動 id}` | 只有後端讀寫（`functions/src/nightHold.ts`，2026-12-06）：教會當地 22:00–7:00 發的推播（服事提醒、回報人數除外，`notifyMembers`）先存在這裡，等 7:00 再送。`cid`、`uids`（收件人）、`kind`（通知種類）、`texts`（每種語言各一份 `{title, body, link}`，存的時候就寫好）、`sendAt`（那天或隔天 7:00，教會時區，Timestamp）。每 15 分鐘的排程送出 `sendAt` 已到的：先刪再送，送出時才寫進每人的通知列表、比對當下是否還是同工、有沒有關掉這個種類。教會被清除時一併刪掉 |
| `heldPushes/{cid}_{rosterId}_{uid}` | 只有後端讀寫（`functions/src/rosterNewsQueue.ts`）：還沒送出的服事表異動推播（`via` 是 `app`、`calendar` 的），等那天改完再送。`cid`、`rosterId`、`uid`、`roles`（第一筆延後的異動之前，這個人在那天的服事項目；他自己改的、匯入的異動會併進來，不算消息）、`dateKey`（那時的日期，活動改期看得出來）、`serviceId`、`serviceName`、`event`、`baseAt`（`roles` 讀自的那一版寫入的時間；觸發器不照順序到，更早一版的異動晚到時改用它的 `roles`）、`noService`（是被標成沒有聚會的那筆移出的，送出時那天還是沒有聚會就說「沒有聚會」）、`firstAt`（第一筆異動的時間）、`lastAt`（那天最後一筆異動的時間，改到別人也算）、`sendAt`（`lastAt` 加 15 分鐘，最晚是第一筆異動的一小時後，這一小時碰到夜裡就從 7:00 重算；落在教會當地 22:00–7:00 的延到 7:00）、`by`（這段時間改的人，後端是 `''`；只有一個人改的，不通知他這個家人）。每 5 分鐘的排程送出 `sendAt` 已到的：比對當下的服事表，只說這段時間淨變了什麼，推播和通知列表一起寫，沒變就都不寫；先刪（讀到之後又有異動、`sendAt` 又往後延的不刪，留給下次）再送。2026-11-27 前只有夜裡的才寫在這裡、沒有 `firstAt`、`lastAt`，之後再有異動時當作第一筆。給管理的人的（`functions/src/rosterOversight.ts`，2026-11-28）id 是 `{cid}_{rosterId}_{uid}_o`、`role: 'overseer'`：每位管理那天的人（`functions/src/overseers.ts`）一筆，`dutiesBefore`（第一筆異動之前整天的 `duties`）、`noServiceBefore`、`group`（活動的群組）代替 `roles`、`noService`，其他欄位和時機一樣；送出時比對當下整天的服事表，只講他看得到的那幾項的淨變化，已經以本人或家人身分收到被排進／移出的，不列那幾項（剩下沒有就不送）；匯入、認領、安排服事、找人代／交換的異動併進 `dutiesBefore` |
| `platform/funding` | 雲端費用進度，誰都讀得到（網站的支持頁不用登入）、只有後端寫：`month`（`YYYY-MM`）、`target`、`received`、`carried`、`monthsLeft`、`balance`（從 2026-10 起的累計收支，十元為單位，負的是還差，差距不到 100 是 0）、`balanceMonths`（多出的錢還夠用幾個月，不滿 1 個月是 0；`balance` 和它在舊版後端沒有）（金額都是新台幣整數）、`costs`（每一項費用公開給大家看：`name`、`names`（有填才有）、`perMonth` 每月新台幣、`per`；`target` 是 `perMonth` 加總；沒有匯率時沿用上一次的）、`updatedAt` |
| `platform/app` | App 最低能用的版本，誰都讀得到（沒登入也要擋）、App 不能寫，營運者在 Console 或 REST 改：`minBuild`（`android`、`ios` 是商店 build number；`web` 是網頁版建置用的 app/ commit 時間 `yyyyMMddHHmm`，UTC+8；沒有或 0 就不擋）。比它舊的 App 整個畫面要求更新（`docs/firebase-setup.md`〈要求更新（最低版本）〉） |
| `platform/fundingCosts` | 只有後端讀寫（營運者經 `adminSetFundingCosts` 改）：`items`（`name` 繁中名稱、`names` 其他語言的名稱（`en`、`zh-Hans`、`ja`、`ko`，選填，沒填的不存）、`amount`、`currency` 為 `TWD` / `USD`、`per` 為 `month` / `year` / `once`、`paidMonth` 選填，`YYYY-MM`：每月的是起算月，每年的是第一次付的月，一次性的是付款月；沒填當作 2026-10）。支持頁（網站和 App）照語言顯示：簡中沒填顯示繁中，其他語言沒填顯示英文，英文也沒填顯示繁中 |
| `platform/fxRates` | 只有後端讀寫：`rates`（一元台幣換多少外幣）、`fetchedOn` |
| `fundingMonths/{YYYY-MM}` | 只有後端讀寫：該月 `received`、`target`（月份過了就不再改）、`cloud`（`{預算 ID: {amount, at}}`，GCP 預算通知的最新一則）、`cloudSpent`（這個月的雲端費用，各預算相加；也可由營運者直接填補接上之前的月份） |
| `fundingPayments/{商店_交易 id}` | 只有後端讀寫：`store`（`apple` / `google` / `ecpay`）、`productId`（網站付款是 `web_once`）、`amount`、`currency`、`amountTwd`、`refundedTwd`、`month`、`at`。id 是 `apple_<交易 id>`、`google_<訂單 id>`、`ecpay_<訂單號碼>`。退款比付款先到時，先只有 `store`、`refundShare`（退了幾成），付款到了再補上其他欄位。綠界後台退款不會通知後端，由營運者在平台後台填訂單號碼（`adminRefundOnlineSupport`）整筆扣回，可復原。不記帳號或名字 |
| `ecpayOrders/{訂單號碼}` | 只有後端讀寫：網站線上支持（綠界）的訂單。訂單號碼（MerchantTradeNo）由後端產生，`YYYYMMDD` 加 12 個十六進位字元。開單時 `amount`（新台幣整數，30–1,000）、`status`（`pending`）、`createdAt`、`expiresAt`；付款通知到了改成 `status: paid`，加上 `tradeNo`（綠界交易編號）、`paymentType`、`paidAt`，拿掉 `expiresAt`。沒付款的過了 `expiresAt`（3 天）就刪掉。不記卡號、email 或名字 |
| `platform/ecpayRate` | 只有後端讀寫：這個小時開了幾張綠界訂單，`hour`（UTC 的 `YYYY-MM-DDTHH`）、`count`。全站每小時最多 60 張 |

- 一個教會的所有資料都在 `churches/{cid}` 底下，可以整棵匯出。
- 推播 token 放在 `users/{uid}`，只有本人和 Cloud Functions 讀得到。self-host 版的 roster editor 讀得到全部 token，這裡改掉了。
- 教會內顯示的名字來自 member doc，不讀 `users/{uid}`。本人改帳號名字時抄到每一間教會（`syncProfileName`）；管理員和行政可以只改自己教會的（`renameMember`，沒有帳號的同工是 `renamePending`），服事表上的名字一起改；不能改成教會裡別人的名字（服事表和選人都用名字分人，沒有帳號的同工還會被當成同一個人）。帳號名字本來就可能一樣，那是本人取的。之後本人再改帳號名字，照樣蓋過去。
- 服事表上誰是誰只看 `duties[].uids`（名字 → uid），和交給小組的 `duties[].groups`（名字 → 小組 id）。名字沒有 uid 就是無帳號，即使和某位同工同名；提醒、異動通知、「我接下來的服事」、搬家都不以名字補 uid。舊資料要補 uid 時用 `functions/scripts/backfill-roster-uids.ts`：預設只預覽，只對沒有 `uids` 欄位的服事、名字和唯一一位同工完全相同時自動補；明確的空 `uids` 只能靠人工確認的對應檔補。
- `zones[].smallGroups` 是舊的小組名稱，自架版和 #85 之前留下的；現在的小組在 `smallGroups`（同工所在的小組 ID）。`functions/scripts/migrate-small-groups.ts` 把名稱轉成小組一次，搬家和認領時也照名稱轉。
- 每日內容來源只接受一種 JSON：`{"date":"YYYY-MM-DD","title":"…","body":"…","link":"https://…"}`，四個欄位都要有，`date` 必須是教會的今天（照教會的時區）。抓不到、格式不對或不是今天，都記成失敗，首頁說明原因，不改顯示舊內容或固定連結；管理員可以重抓目前設定的來源。
- 行事曆活動的時間一律照教會的時區顯示與分日，不看手機在哪裡。後端送給 App 的時間是教會當地的時刻加上當時的時差（`calendar.ts` 的 `inZone`），App 只取時刻；沒有時差的時間視為錯誤資料。App 送出的時間是教會當地的時刻、不帶時差，由後端照教會的時區換算（舊版 App 送的帶時差的時間照原樣收）。行事曆的月份快取也照教會的時區分月，記下當時的時區，時區改了就重抓。
- 上面的「字」都是[長度上限](#長度上限)說的字。

## 長度上限

文字欄位的上限算「字」：人看到的一個字（grapheme cluster），「🙏」「👨‍👩‍👧」「🇹🇼」都是一個字。App 的輸入框（Flutter `maxLength` 本來就這樣算）、`MemoryBackend`、Cloud Functions（`Intl.Segmenter`）都這樣數。

| 上限 | 字 | 誰檢查 | 規則的 UTF-16 上限 |
|---|---|---|---|
| 教會名稱 `churchName` | 60 | App、Functions（建立、搬家、改名） | — |
| 主畫面名稱 `homeName` | 8 | App | 32 |
| 首頁連結標題 `linkTitle` | 30 | App；抓來的內容由 Functions 截斷 | 120 |
| 首頁連結敘述 `linkBody` | 120 | App；抓來的內容由 Functions 截斷 | 480 |
| 雲端費用項目 `costName` | 40 | App、Functions | — |
| 個人名字 `profileName`（個人資料、同工名單上的名字） | 40 | App（Google 帳號的名字也截到 40 字）；Functions 從別處抄來的名字（登入名稱、搬家檔、個人資料）截到 40 字 | 160 |
| 活動的服事表名稱 `eventTitle` | 200 | App、Functions 從行事曆抄來時截斷 | 800 |
| 服事表的備註 `rosterNote` | 500 | App、Functions（`saveRosterNote`） | — |

`firestore.rules` 的 `size()` 算的是 UTF-16 code unit，數不了字，所以規則只擋濫用：上限 × 4。Functions 數字之前也先擋同一個 × 4。一般的字（中文 1 單位、emoji 2–4 單位）到上限都過得了；一個字超過 4 單位的（組合的家庭 emoji、帶 tag 的旗子）可能字數沒到就先碰到 × 4。介於上限和 × 4 之間的直接寫入規則會放行，這段由 App 擋。

其他上限每一邊單位都一樣：網址（首頁連結、內容來源、Webhook）500 個 UTF-16 單位，服事最多 20 種。

數字在三個地方：`app/lib/domain/limits.dart`、`functions/src/limits.ts`、`firestore.rules`。`functions/test/limits.test.ts`（CI 的 backend job）讀這三個檔，任何一個數字對不上就失敗；規則裡新加一個 `size() <=` 也要在那裡登記。

線上支持的金額（30–1,000 元）只有網站和 Functions 檢查，不在 App 裡：`functions/src/limits.ts` 的 `SUPPORT_AMOUNT` 和 `landing/support.html` 金額欄位的 `min`、`max`，同一個測試比對。

比對教會名稱、搜尋同工的正規化（`app/lib/domain/text.dart` ↔ `functions/src/text.ts`）和數字的方法，兩邊的測試都跑 `testdata/text_rules.json` 的每一列；要改規則先在那裡加一列。

App 與 Functions 各寫一次的教會資料規則也一樣：新教會的預設聚會、服事項目改名（只能原地改名，其他服事項目不變）、服事表上誰是誰（名字連到 uid 且還在名單上才算，一個服事項目只算一次）、搬家時舊同工資料的轉換，兩邊的測試都跑 `testdata/church_rules.json`。

服事表異動也一樣（`app/lib/domain/roster_news.dart` ↔ `functions/src/rosterNews.ts`，兩邊都跑 `testdata/roster_changes.json`）：服事表上的 `via` 說這次從哪裡寫的、要告訴誰。App 只寫 `app`（照常通知）、`plan`（安排服事，等「完成」）、`import`（匯入，只送Webhook），`firestore.rules` 和 `editLedDuties` 只收這三種；`calendar`、`restore`、`relink`、`timeZone` 只有後端寫（`functions/src/eventRosters.ts`），`swap` 也是（找人代／交換接手時，`functions/src/swaps.ts`，#92）。`claim` 也是：認領或合併沒有帳號的同工時，服事表上他的 id 換成帳號的 uid（`functions/src/claim.ts`），同一個人排在同樣的日子，不推播、不寫通知列表、不進 `heldPushes`，只送Webhook（和匯入一樣）。等「完成」的那筆（`plannedPushes`）怎麼跟著後來的異動變，也在這份表裡。

活動的服事表一生的規則（`app/lib/domain/event_roster.dart` ↔ `functions/src/eventRosters.ts` ↔ `firestore.rules`）寫在 `testdata/event_rosters.json`：活動改了、刪了、復原、在 Google 還在或不見了時，服事表跟著、取消、搬到復原的活動上，或重新開啟（`fates`，App 做的那幾種 MemoryBackend 也照做）；App 能怎麼寫它（`appWrites`：名稱、日期、屬於都是行事曆的，只有建立時寫；只有後端能取消；和一般服事表不能互換），規則測試也跑同一份。

## 角色與群組

權限都從身分來（#82）。一般同工什麼都沒有；要管事的人有一個或幾個身分，每個身分照下表給權限：

| 身分（`identities` 裡的一項） | 存法 | 能做什麼 |
|---|---|---|
| 管理員 | `{kind: 'admin'}`，`role: 'admin'` | 全部 |
| 全教會 牧者 | `{kind: 'pastor'}`，`groups` 有 `pastors` | 每個聚會的負責人（之後新增的聚會也算，所以也改每個聚會的服事項目），另外看得到所有群組的人數（其他聚會只看不填）；不能給身分、改其他設定、邀請、允許申請加入、合併和移除同工，不收管理員的推播；「每個聚會的服事表異動」預設關（2026-12-01，以前是 `role: 'admin'`，見下面的轉換） |
| 某幾個聚會的 牧者（「主日崇拜、青年崇拜 牧者」） | `{kind: 'pastor', services: [...]}`，那幾個進 `leadTypes` | 等於那幾個聚會的負責人 |
| 行政 | `{kind: 'office'}`，`groups` 是 `roster-editors` 和 `calendar-editors` | 排所有服事表（含活動的）、改所有活動、改每個服事項目的名單（2026-11-19 起）；改管理員以外的同工的名字、聚會和小組（`renameMember`、`setGroupMember`，2026-11-23 起）；不能給身分、合併、移除同工，不能改設定 |
| 聚會負責人 | `{kind: 'lead', service}`，進 `leadTypes` | 排那個聚會的服事表、加入和移出它的同工、改它每個服事項目的名單；新增、改名、排序、刪除它的服事項目，設多人服事（經 `editService`，2026-12-02） |
| 事工負責人 | `{kind: 'lead', ministry}`，進 `leadMinistries` | 新增、修改事工的活動，排它們的服事表（2026-11-26 起事工不連服事項目）；回報人數開著時設事工的聚會時間、負責回報，填人數（#74） |
| 服事項目的負責人（「主日崇拜攝影 負責人」） | `{kind: 'dutyLead', service, duty}`，進 `leadDuties`（`<聚會 ID>/<服事項目>`；聚會 ID 沒有 `/`）。舊版 App 不認得這一種，不會當成聚會負責人 | 排那個聚會的這一項（經 `editLedDuties`）、改它的名單；活動的服事表不排（2026-11-26） |
| 小組長 | `{kind: 'lead', smallGroup}`，進 `leadSmallGroups` | 管那個小組的活動、回報人數、設小組什麼時候聚會、加入和移出它的同工（#85） |

- `identities` 是同工頁顯示和編輯的；規則讀不到裡面，所以 App 同時寫攤平的 `role`、`groups`（行政是 `roster-editors` 和 `calendar-editors`，全教會的牧者是 `pastors`）、`leadTypes`、`leadMinistries`、`leadSmallGroups`、`leadDuties`（`Member.withIdentities`），舊版 App 也照舊讀 `role` 和 `groups`。只有管理員能寫這些欄位。沒有 `identities` 的舊資料：`role: 'admin'` 算管理員，`roster-editors`、`calendar-editors` 算行政，`pastors` 算全教會的牧者。全教會的牧者不寫進 `leadTypes`：規則、後端（`functions/src/powers.ts` 的 `leadsService`）和 App（`Member.leadsService`）看 `pastors` 群組，當成每個聚會的負責人，所以新增聚會不用改同工資料；誰收某個聚會的服事表異動（`functions/src/overseers.ts`）也另外查 `groups` 有 `pastors` 的。舊版 App 讀不懂 `pastors`，全教會的牧者在舊版只是一般同工。
- 2026-12-01 前全教會的牧者是 `role: 'admin'`。還是這樣的（`identities` 有全教會牧者、沒有管理員）讀起來是「管理員」加「全教會 牧者」，規則也照樣當管理員；用 `functions/scripts/migrate-pastors.ts` 轉一次（預設只列出，`--apply` 才寫）：照他的身分重寫 `role`、`groups`、`leadTypes`（`withIdentities`），`notificationPrefs.muted` 加上 `rosterOversight`；轉完會沒有 `role: 'admin'` 的教會整間不轉，列出來。同時有管理員身分的不動。規則上線後要馬上跑。之後新給的由 App 和後端照新的方式寫；成為全教會的牧者（又不是管理員或行政）時，後端（`onPastorMade`）把 `rosterOversight` 加進 `muted`，本人可以在「設定 → 通知」打開。
- 只有管理員能給身分。行政可以加入、移出管理員以外的任何人；負責人只能加入、移出自己群組的一般同工（沒有身分、不是管理員、不在權限群組的；`setGroupMember`，規則在 `testdata/church_rules.json` 的 `groupMembership`），看得到全教會的同工名單。教會至少要有一位 `role: 'admin'`。
- `role` 另外的 `leader`、`staff`、`member` 是舊的身分標示，不再顯示；`leader` 的同工在轉換時變成他那幾個小組的小組長。
- 小組（#85）屬於一個聚會，由管理員或那個聚會的負責人、牧者開、改名、刪除，也由他們指派小組長，可以好幾位（常是夫妻一起帶，2026-11-26；經 `editSmallGroup`，規則在 `testdata/church_rules.json` 的 `smallGroupEditing`）。小組長只能設小組什麼時候聚會（`smallGroupScheduling`）。改小組或換小組長時帶上畫面上看到的樣子，有人先改過就拒絕（衝突），復原也一樣，不會蓋掉別人的。開小組的人可以排那個聚會的小組順序（`editSmallGroup` 的 `order`，要列出那個聚會現在全部的小組，不然算衝突）；比對「畫面上看到的樣子」時不看順序，舊版 App 不會因為別人排過就被拒絕。小組的同工（`smallGroups`）由管理員、小組長和那個聚會的負責人加、移；沒有帳號的組員不記。刪除小組時小組長和同工都移出，填過的人數留著。
- `zones`：同工屬於的聚會（程式裡叫 zone，畫面上只說「○○的同工」，#94），每個帶他在那裡的服事項目，可以是空的。服事項目的名單就是這些：誰的 `zones` 裡那個聚會有這項，誰就在名單上。聚會的同工從這裡來；安排服事表時選了不是這個聚會同工的人，只排這一次，不會加進來（#82）。服事表分頁顯示自己的牧區、負責的聚會和負責的服事項目所在的聚會，admin 和行政看全部；這只是讓畫面清爽，規則照樣讓所有同工讀所有服事表。
- `zoneTypes`：`zones` 攤平後的聚會別 ID 清單；規則讀不到 `zones` 裡面，所以另存一份。
- 名單（#94）：誰在一個服事項目的名單上，經 `setDuty` 加、拿掉（一次一人一項）：管理員和行政任何一項、聚會負責人和牧者那個聚會的、服事項目的負責人那一項的（`testdata/church_rules.json` 的 `dutyListEditing`）。名單不給權限，所以有身分的人也能被放上去。加上去時他不是那個聚會的同工就順便變成同工；拿掉只拿掉那一項，仍是同工。只能加聚會現有的服事項目，拿掉不限（改名、刪掉前留下的）。
- 事工不連服事項目（#94，2026-11-26）。以前連的，用 `functions/scripts/migrate-duty-leads.ts` 搬一次：事工的負責人變成它連到、聚會還有的每一項的負責人，事工留著、拿掉 `duties` 和 `addedIn`；連到活動（沒有聚會）的不搬。同工的舊 `ministries` 欄位不再讀寫，也不轉成 `ministryStaff`；`functions/scripts/clear-legacy-ministries.ts`（預設只列出，`--apply` 才寫）把它清掉。
- 事工有自己的同工名單（2026-12-06；#94 時沒有）：同工的 `ministryStaff` 放事工 ID，和小組的 `smallGroups` 一樣經 `setGroupMember`（`ministry`）寫，沒有帳號的同工在 `pendingMembers`，認領或合併時併在一起。管理員能動任何人，行政能動管理員以外的人，那個事工的負責人只能動沒有身分的一般同工。`addByName` 的 `ministry` 讓他們加沒有帳號的同工。規則看 `ministryIds(cid)`（`settings/ministries` 的 `ids`，只增不減），`testdata/callables.json`、`testdata/church_rules.json` 有對照。
- 負責人也是同工（2026-12-08）：指派聚會、事工、服事項目負責人或小組長時，後端 `withIdentities`（`identities.ts`）和 App 的 `Member.withIdentities` 同時把他放進 `zones`（聚會，沒有服事項目；服事項目負責人加在那個聚會 zone 的 `duties`，聚會不在就一併加）、`ministryStaff`、`smallGroups`，已經在就不重複；只補新增的負責人身分，拿掉負責人不移出、被移出同工後不會因為改別的身分放回。牧者不套用。舊資料用 `functions/scripts/backfill-lead-staff.ts` 補（預覽、`--apply`，只加不減）。
- 舊的權限群組換成身分：`calendar-editors` 併進行政；只有 `roster-editors` 的（以前只能排自己的牧區）變成他牧區的聚會負責人。從自架版搬來的同工在認領或合併時換（`claimedGroups`），現有的同工用 `functions/scripts/migrate-leads.ts` 換一次；規則上線後要馬上跑，不然 `roster-editors` 會變成能排所有聚會。

## 權限

「同工」= 該教會有 member doc，**且**教會 `status == 'active'`。所有判斷只看路徑裡那間教會。

| 動作 | 誰可以 |
|---|---|
| 讀 `churches/{cid}` | 有 member doc 的人（停用中也可以，用來顯示「教會已停用」） |
| 建立、改名、改狀態、刪除教會 | 只有 Cloud Functions |
| 改主畫面名稱（`homeName`） | admin，只能動這個欄位 |
| 查自己屬於哪些教會 | 本人（collection group `members`，`where uid == 自己`） |
| 改回報人數的開關（`attendanceSince`） | admin |
| 關掉、打開申請加入（`joinRequestsClosed`，只能是 `true` 或拿掉） | admin |
| 讀申請加入 | admin；寫入都是後端 |
| 讀 member | 本人、admin、行政、負責人（`leadTypes`、`leadMinistries`、`leadSmallGroups` 或 `leadDuties` 不是空的，或 `groups` 有 `pastors`） |
| 讀待認領同工 | admin、行政、負責人；只有 admin 能刪，其他寫入都是後端 |
| 加入教會（建立 member） | 只有 Cloud Functions（邀請、管理員允許申請加入） |
| 改 member | admin（不能改 `uid`、不能把自己降級）；本人只能改 `notificationPrefs`。改到 `notificationPrefs` 時，`muted` 只能是 `reminder`、`rosterChange`、`memberLeft`、`attendance`、`joinRequest`、`identity`、`swap`、`memberJoined`、`family`、`event`（事工活動新增、取消，2026-12-06）、`rosterOversight`（管理的人收的服事表異動、找人代／交換、同工退出；App 的開關「每個聚會的服事表異動」給管理員、行政和全教會的牧者，2026-12-01），`reminderTiming` 只能是 `weekly`、`dayBefore`、`both`，`reminderHour` 只能是 6–22 的整數，`reminderDays` 只能是 1–14 的整數。只檢查這次改到的欄位，因為從 self-host 搬來的可能有舊的種類，App 也是一次寫一個欄位 |
| 刪 member | admin 刪別人；非 admin 可以自己退出。admin 要先被別的 admin 降級才能走 |
| 讀服事表、排序、設定 | 同工 |
| 寫服事表、排序 | admin、行政（任何已設定的聚會別）；全教會的牧者（`pastors`，任何已設定的聚會別）；聚會負責人和牧者（只限 `leadTypes` 裡的聚會別，移動時新舊聚會別都要有）。服事項目的負責人不能直接寫，經 `editLedDuties` 只改他負責的那幾項：其他服事項目、特別活動不能動，不能刪整天；還沒存過的那天可以照範本建立，但要有他的服事項目、其他服事項目要沒有人（`testdata/church_rules.json` 的 `ledDuties`） |
| 讀、寫分享成圖片的上次那張（`shareSnapshots`） | 能排那個聚會的人（`Member.arranges`）：admin、行政、聚會負責人和牧者（`leadTypes`），和那個聚會服事項目的負責人（`leadDuties` 有 `<聚會別>/…`）；聚會要是教會設定過的。不能刪 |
| 寫活動的服事表 | admin、行政，和活動所屬群組的負責人（服事表的 `group`，由後端照活動寫；App 建立時帶活動的，之後改不了）。服事項目的負責人不排活動的服事表。一般服事表和活動的服事表不能互相改過去；取消了的不能再改，只能刪 |
| 讀、寫回報人數（`attendance`，#85） | 照 `testdata/church_rules.json` 的 `attendanceAccess`：admin 和行政全部，其他聚會也是（行政做週報要看、要代填，#93）；聚會的負責人和牧者那個聚會和底下的小組（全教會的牧者每個聚會和小組，其他聚會只讀）；小組長自己的小組；事工負責人自己的事工（#74，全教會的牧者只讀）；`fillers` 裡的人那個群組（只能填人數，用 `fillers` 查自己要填哪些）。可以補填、改、清掉；暫停、聚會時間、負責回報由前面那批人設。聯合小組寫別的小組那天，經後端（`fillAttendanceTogether`）。`fillerDuties` 點名的服事項目：規則算不了當天服事表（1000 個運算式的上限），所以只放寬讀（任何同工都讀得到 `service:` 的 attendance 文件，不管有沒有點名，被拒絕的監聽不會再聽，App 開著時管理員才點名就收不到；點名之後也讀得到那個聚會的人數），寫由後端 `fillAttendanceByDuty` 看服事表（`roster.duties[].people`、`uids` 還在、不含交給小組的）認人；`fillers` 的人照舊直接寫 |
| 讀不能服事的日子（`unavailable`，#91） | 本人讀自己的；排服事表的人（admin、行政、全教會的牧者、`leadTypes`、`leadMinistries` 或 `leadDuties` 不是空的）讀全部：他們選人時可以選全教會的人，所以看得到每個人的。小組長不算 |
| 寫不能服事的日子 | 經後端（`saveUnavailableDays`），規則不讓 App 直接寫（管理員也一樣）：本人自己的；管理員、行政任何人的；其他排服事表的人（全教會的牧者也是）只有沒有帳號的同工的（`unavailableWriting`） |
| 讀找人代／交換（`swapRequests`，#92） | 問的人、被問的人（請人代的 `asked`、交換的 `to`）；寫入都是後端 |
| 讀家人（`households`） | `people` 或 `invited` 裡的人（App 用 `array-contains` 自己的 uid 查），和管理員（同工頁用 `array-contains` 那個人查）；寫入都是後端 |
| 讀小組 | 同工；寫只有 Cloud Functions（`editSmallGroup`） |
| 寫設定 | admin；`services` 的 `ids` 只增不減，不能刪；`calendar`、`linkContent`、`webhook`、`smallGroups`、`shared` 只有 Cloud Functions 能寫。服事項目改名要連同工的牧區與同工排序一起改，經 `editService`（比對改名前的那一個聚會，其他聚會照現在的保留；超過 500 筆寫入整筆拒絕）。`editService` 也給聚會負責人和牧者（全教會的牧者每個聚會）改自己聚會的 `duties` 和 `manyDuties`：新增、改名、排序、刪除服事項目、多人服事；後端比對前後哪些欄位變了，除了這兩個以外有變（名稱、聚會時間、常用特別活動、刪除聚會），或不是他負責的聚會，一律拒絕；改名連帶改的同工牧區、同工排序、那一項的負責人也只動那個聚會的（`testdata/church_rules.json` 的 `serviceDutyEditing`，2026-12-02）。規則逐筆擋不住，所以負責人不能直接寫 `settings/services`。指派服事項目的負責人照舊只有管理員 |
| 讀寫 `users/{uid}` | 本人（限上列欄位，`fcm` 最多 50 支裝置）；刪除由 Cloud Functions 處理 |
| 讀 `users/{uid}/notifications` | 只有本人；建立、修改只有後端；刪除只有本人 |

## 回報人數（#85）

管理員在「管理教會」打開，記下打開那天（`attendanceSince`），之前的聚會不算。

- 一個群組的回報人數可以關掉一段時間：在 `pauses` 加一段從那天起、到 `9999-12-31` 的暫停；打開時那段的結束改成那天（同一天開關就拿掉），關掉的那幾週一直不算未填。
- 什麼時候要填：聚會從 2026-11-26（`EVERY_MEETING_FROM`、`everyMeetingFrom`）起，照聚會設定的星期幾（好幾天的每一天）和哪幾週（隔週、每月第幾個），每次都要填，不管有沒有服事表；那天的服事表標了「沒有聚會」（`noService`）就不用；不在那幾週、但那天存了服事表的照樣要填。那天之前照舊：那天有服事表才要填，設了每週（`everyWeek`）的從它的 `startsOn` 起每週都要。小組和其他聚會照它們的聚會時間：每週或隔週（從 `startsOn` 算），或每月第幾個 `weekday`（`monthWeeks`）；`startsOn` 之前不算，所以剛設好的不會有一排之前的未填。沒設星期幾的不提醒。改到別天的（服事表的 `movedTo`／`movedFrom`，小組、其他聚會、事工的 `moves`）原本那天不用填、新的那天要填。暫停的期間不算（`testdata/church_rules.json` 的 `attendanceDue`）。
- 提醒：每小時跑一次，教會當地 21:00 那次給還沒人填的群組推播：聚會當天一次，隔天還沒填再一次（「還沒填」，#93），之後不再推（`functions/src/attendance.ts`）。聚會給它的負責人（`lead` 身分；牧者看得到人數、能填，但不提醒，`testdata/church_rules.json` 的 `attendanceReminded`），小組給小組長，事工給事工負責人（#74），再加上那個群組 `fillers` 裡的人；聚會的 `fillerDuties` 點名的服事項目，當天排在上面的人也加進去（當天沒人排就只剩負責人，負責人本來就會被提醒，`testdata/church_rules.json` 的 `dutyFillers`）；其他聚會只給 `fillers`。首頁的「填寫人數」也只給會被提醒的人。有人填了、按了「這次沒聚會」、或和別的小組一起聚會了就不推。點推播直接開那次聚會的填寫畫面（`/home?fill=<群組>&day=<dateKey>`）。同工可以在「設定 → 通知」關掉「回報人數提醒」（`attendance`）。
- 人數總覽（#93、#95）：在「設定」→「回報人數」頁（回報人數開著時）。管理員和行政看全部群組；全教會的牧者從「我負責的」進去，也看全部群組，其他聚會只看、不能點開填，「提醒」也不問其他聚會；聚會負責人和牧者從「我負責的」進去，只看自己的聚會和它的小組（能填人數的群組，`writesAttendance`）。一次一週，星期日到星期六，最早到回報人數開始那週（最多 12 週前），打開是最近一個有人填過的週。每個聚會一區（那個聚會和它的小組），有聚會時間的事工一區（#74，沒設的不列），其他聚會一區放最後；每次聚會一列，寫人數、「未填」或「沒聚會」，區裡照日期由舊到新、同一天聚會在小組前，沒聚會的在後面；今天的有人填了才列；這週還沒到的聚會列最後，寫聚會時間，沒設聚會時間的小組寫「還沒設聚會時間」，暫停中（回報人數關掉，或舊版設的暫停）不列。最上面寫還有幾個未填或都填好了，不加總人數。管理員和行政在最下面看到每個其他聚會和它的聚會時間（這週不聚會的也找得到），和「新增其他聚會」。未填的那列有「提醒」，推給和自動提醒同一批人，同一個群組一天一次，能填那個群組人數的人都能按（`remindAttendance`、`attendanceAsks`）。點一列開那一次的填寫畫面，行政也能代填；畫面最下面到那個群組的人數頁。
- 聯合小組（#93）：填小組人數時可以勾「和其他小組一起」：同一個聚會、那天也要聚會、還沒人填的小組。總人數記在填的小組（`together`），勾到的那天記成「和○○小組一起」（`with`），不算未填、不提醒；不蓋掉已經填好的（`togetherFilled`）。之後取消勾選的會清掉，除非那組自己改填過；被勾到的小組長可以直接改成自己的人數。聚會合併不用這個，用「這次沒聚會」加備註。
- 首頁：會被提醒的人，最近兩週（含今天）每一次還沒人填的聚會各一列「填寫人數」，填了才消失，不會因為下一次聚會到了就不見。管理員和行政有未填時多一列「聚會人數・還有 N 個未填」（最近兩週、不含今天），點了到人數總覽。
- 群組頁列最近 12 週要填的聚會：填了的寫人數，「這次沒聚會」的寫「沒聚會」，沒人填的寫「未填」，不當成 0；點了可以補填或改。
- 回報人數關著時，小組只是名字：沒有聚會時間、人數，也沒有提醒和首頁的「填寫人數」。
- 事工（#74）：回報人數開著時，事工頁有一列，事工自己的回報人數預設關（2026-12-08：沒設聚會時間就不會要人填，開著只是看起來開；prod 54 個事工開著、有聚會時間的 0 個），關著寫「回報人數　未開啟」，打開了才寫「誰回報人數」（負責人和負責回報的人）。點進去是和聚會、小組一樣的人數頁：關著只有一個開關，打開時馬上選聚會時間，取消就維持關；設好才有聚會時間和負責回報。開關開著的條件是設了聚會時間（有 `weekday`）而且今天沒被暫停，所以沒有 attendance 文件、只指定了負責回報、或暫停中的舊事工都顯示未開啟，不用搬資料；關掉照舊寫暫停，聚會時間留著，再打開不用重選。看得到它人數的人（`readsAttendance`）才有這列；事工頁本來只有管理員、行政、事工負責人和全教會的牧者打得開，只被指定回報的同工和聚會的招待一樣從首頁「填寫人數」填。設了聚會時間才提醒、才進人數總覽和匯出。

## 行事曆活動的歸屬（#84）

活動屬於全教會，或屬於一個群組，存在 Google 活動的 `extendedProperties.private.marthaGroup`（`''` 是全教會，`service:<id>`、`ministry:<id>`、`small:<id>` 是群組的；小組的活動由小組長管，#85），在 Google 日曆改活動也留著；直接在 Google 建的是全教會的。活動沒有自己的顏色：App 顯示所屬事工的顏色（2026-12-06，見下面 `settings/ministries` 的 `color`），全教會、聚會、小組的活動是灰色；`calendarWrite` 不再收也不改 `colorId`，Google 上原有的顏色留著。`calendarWrite` 照 Google 上現在的歸屬判斷（`testdata/church_rules.json` 的 `eventWriting`）：admin 和行政（`calendar-editors`）全部；群組的負責人只能建、改、刪自己群組的活動，不能動全教會的，也不能把活動移到全教會或別的群組；其他同工連行事曆都不會被問。

活動可以屬於多個群組（#87，2026-12-08）：Google 活動多存 `extendedProperties.private.marthaGroups`（JSON 陣列，全教會是 `[]`），`marthaGroup` 照舊寫第一個、兩個一起寫。讀時先看 `marthaGroups`，沒有就用 `marthaGroup`（舊資料、舊版 App 寫的、直接在 Google 改的都照樣讀）。寫入 `calendarWrite` 收 `groups`（陣列）或舊的 `group`：兩個都有以 `groups` 為準；只有 `group` 的是舊版 App，它若等於活動現在的第一個群組就保留其餘群組不動。全教會（`''`）只能單獨出現，重複的去掉，最多 10 個（Google 擴充屬性整個活動上限 32kB、300 個，沒有單一值上限；10 個遠低於）。權限：管理員和行政不受限；負責人要負責「改之前的每一個群組」和「改之後的每一個群組」，全教會不算自己的；重複活動的套用範圍同樣照整組群組判斷。活動服事表文件：全教會沒有 `group` 也沒有 `groups`；一個群組只寫 `group`；兩個以上寫 `group`（第一個）加 `groups`；規則允許寫的群組必須是活動群組的子集。排服事（`arrangesEvent`）：任一個群組的負責人都能排。推播：每個群組的事工同工和負責人合併、去重，每人一則。篩選：活動任一個群組符合就顯示；顏色：底色用第一個群組的，列表日期框由上到下等分各群組的顏色、月曆長條下緣加分段色線（最多四個，全是灰的不分段）。

- 沒帶 `group` 的寫入（還不認得群組的舊版 App）：改活動就照 Google 上原本的歸屬，新活動算全教會的。
- 重複活動的套用範圍（#87，推翻「重複活動照系列存」）：`calendarWrite` 的 upsert、delete 多收 `scope: 'this' | 'following' | 'all'`，沒帶＝`this`（舊版 App 行為不變，只動傳進來的那一天）。`this`：只 PATCH 那天的 instance（成為例外），改「屬於」也只換那天。`all`：PATCH 系列主活動（`recurringEventId`）的名稱、地點、說明、屬於和時間（幾點與多長，日期不動），沒個別改過的天跟著；按的那天若是例外，另外 PATCH 它；刪除則刪主活動。`following`：原系列的 RRULE 改成 UNTIL 前一刻（COUNT 拿掉），另建新系列（RRULE 照舊，COUNT 扣掉已過的），後面單獨改過或取消的例外 PATCH 到新系列同一天再刪掉舊的；刪除只加 UNTIL。系列第一天的 `following` 當 `all`。範圍由 `recurScope(powers, requested, seriesGroup, after)` 決定（`testdata/event_writes.json` 的 `recurScope`，App `domain/event_writes.dart` 同一組列）：不是 admin／行政的，要對系列在 Google 上現在的群組和之後的群組（刪除是 null）都有 `eventWriting` 才給 `all`／`following`，不然降成 `this`；讀不到或已取消的系列也是 `this`。同一次寫入就把系列這些天還沒過的服事表的 `title`、日期、`group` 照 Google 上每一天改好（`followSeriesWrite`；換了 id 的天用 `relinkTo` 找回，`following` 的新系列 id 以 `also` 帶入），不等 `syncEventRosters`；刪除則取消這些服事表。`all`、`following` 動到的月份很多，一律清掉整份行事曆快取。
- 活動的服事表上的 `group` 是規則判斷負責人能不能排的依據，但規則查不到 Google：負責人建服事表時寫的 `group` 由後端（`onEventRosterCreated`）回頭對 Google，對不上（或活動已刪）就把這張服事表刪掉；不是 admin 或行政的人復原刪除時，也只能帶回自己群組活動的服事表。
- 群組的活動不推播（活動本來就沒有推播），但教會的 webhook 照樣收到 `calendar.*`，跟全教會的一樣。

## 交給 Cloud Functions 的（M2）

規則做不到的檢查都放在後端：建立教會（email 已驗證）、邀請加入、帳號刪除、平台後台（改名、設為／取消管理員、停用）、改單一聚會（`editService`：管理員全部，聚會負責人和牧者只有自己聚會的服事項目；服事項目改名連同那一項的負責人）、服事項目的負責人排服事表（`editLedDuties`）、負責人加入和移出群組的同工（`setGroupMember`）、改服事項目的名單（`setDuty`）。

行事曆連接完成時（`calendarCallback`），在向 Google 換 token 前後都重新確認這位仍是這間啟用中教會的管理員；中途被降級、移除或教會停用，就撤銷剛拿到的授權、不寫入。連接中的 `calendarStates/{state}` 帶後端專用的 `exchanging`，避免同一個 state 被用兩次。

在某間教會裡做事的 Function 都先經過 `functions/src/access.ts`，判斷和上表的規則一樣，依序：

1. 不是這間教會的同工 → `permission-denied`（reason `permissionDenied`），不透露教會的狀態。
2. 教會停用（`suspended` 或 `deleted`）→ `failed-precondition`、reason `churchClosed`，不管這位同工原本能做什麼；App 顯示「這間教會已停用」。只有還原教會（`restoreChurch`）放行停用中的教會，而且只還原 30 天內刪除的；營運者停用的、刪除超過 30 天的一樣是 `churchClosed`。
3. 權限不夠 → `permissionDenied`。等級有同工、權限群組（admin 都算）、admin，以及 roster editor：教會有過這個聚會別（`settings/services` 的 `ids`），而且是 admin、行政（roster-editors），或 `leadTypes` 有它；照片匯入另外讓這個聚會服事項目的負責人用（`arranges`）。

例外：邀請停用教會的回 `inviteInvalid`，教會預覽回 `notFound`（給還不是同工的人看）；排程和觸發器遇到停用的教會直接略過。Firestore 直接讀寫被規則擋下時，規則分不出原因，一律是 permission-denied。

App 看不到這個差別：在一間教會裡做的事，不管是 Firestore、Storage 還是 Function，都在那間教會的 `ChurchData`（`app/lib/data/backend.dart`）上（行事曆、首頁連結、Webhook、照片匯入、回報人數、匯出資料各是它底下的一個介面，`church.calendar.save(...)` 這樣用），被擋下一律是 `CloudException`。規則擋下的讀寫和 Function 一樣是 `permissionDenied`，所以畫面說的是同一句「沒有權限」。原樣送給某個 callable 的寫入是一個 `ChurchCall`（`app/lib/data/church_calls.dart`）：名稱、送的資料、回的東西都寫在那裡，`ChurchData.run` 送出，畫面還是照名字叫（`church.askSwap(...)`）。記憶體版照 `functions/src` 一個檔一個 part 做（`app/lib/data/memory/`）。

`previewInvite` 不用登入：邀請連結開的登入頁要能顯示是哪間教會邀請。沒登入時只回教會名稱；登入後才回教會 id 和到期日。邀請碼本身就是秘密，拿到碼就能註冊加入，所以這不多露出什麼。

## Storage

| 路徑 | 誰可以 |
|---|---|
| `churches/{cid}/logo.png` | 同工讀；管理員寫，1MB 以內的圖片 |
| `churches/{cid}/logo-{版本}-*.png` | 只有後端（主畫面 icon，經教會頁 Function 提供） |
| `churches/{cid}/rosterNotes/{rosterId}/{id}` | 同工讀；管理員、行政和各種負責人（含服事項目的負責人，`leadDuties`，2026-12-03 起；之前傳不上去）上傳 20MB 以內的檔案（什麼類型都可以），要帶 `uploader`（自己的 uid），每個檔案一個新名字、不能蓋掉已經在的；PDF、圖片（SVG 除外）、聲音、影片、純文字以外的要設成下載（`contentDisposition: attachment`），免得有人放的網頁從 bucket 打開。上傳的人（還在教會的話）可以收回自己的；其他由後端刪（見上面 `rosterNotes`） |
| `moves/{uid}/*` | 只有上傳者本人讀寫，20MB 以內（搬家檔，用完即刪；沒搬的一天後由 bucket 的生命週期規則刪掉，`storage-lifecycle.json`） |
