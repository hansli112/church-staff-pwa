# 匯出資料的格式

管理員在「教會資訊 → 匯出資料」下載一個 zip，裡面有兩個檔案；開著回報人數時有三個。產生的程式在 `app/lib/domain/export.dart`，測試在 `app/test/domain/export_test.dart`。

這份文件給想把資料搬到自己部署的人參考。目前沒有把匯出檔再匯入回來的工具。

## `服事表.csv`

檔名和欄位名照匯出的管理員的 App 語言：繁中是 `服事表.csv`，英文是 `Schedules.csv`（欄位 `Date`、`Service or event`、`Role`、`Team members`，同工用「, 」連接）。下面以繁中為例。

- UTF-8，開頭有 BOM，Excel 直接打開中文不會亂碼。
- 換行是 CRLF。欄位有逗號、雙引號或換行時用雙引號包起來，裡面的雙引號寫兩次。
- 每一列是某一天某個服事的一個服事項目：

| 欄位 | 內容 |
| --- | --- |
| 日期 | `YYYY-MM-DD` |
| 服事 | 服事名稱，例如「主日崇拜」；活動的服事表是活動名稱，例如「聖誕晚會」 |
| 服事項目 | 例如「司琴」 |
| 同工 | 這一格的同工，好幾個人用「、」連接；沒有人就是空的 |

只有存過的服事表會出現，包括過去的日子。日期由舊到新，同一天依服事設定的順序，活動的服事表排在最後。跨好幾天的活動只在第一天出現。隨活動一起刪掉（取消）的不會出現。

## `聚會人數.csv`

開著回報人數才有。「回報人數」右上角的「匯出」也是這個檔案，那裡只有自己看得到的聚會。檔名和欄位名照 App 語言（英文是 `Attendance.csv`，欄位 `Date`、`Meeting`、`Attendance`、`Note`），編碼、換行、引號和 `服事表.csv` 一樣。

每一列是一次聚會：

| 欄位 | 內容 |
| --- | --- |
| 日期 | `YYYY-MM-DD` |
| 聚會 | 聚會、小組或其他聚會的名稱 |
| 人數 | 只有數字，例如 `120`；這次沒聚會是「沒聚會」，聯合小組是「和喜樂小組一起」，沒有人填是「未填」 |
| 備註 | 填人數時寫的備註 |

從開始回報那天（或更早就填過的第一天）到今天，由舊到新；同一天依聚會、小組、其他聚會的順序。「未填」只列最近 12 週（和 App 裡看得到的一樣），更早的只有填過的日子。暫停的期間不會出現。

## `奉獻.csv`

開著奉獻統計才有，只有看得到金額的人（管理員、牧者（只有自己負責的聚會）、財務，行政在設定裡打開後）能下載：「奉獻統計 → 統計」右上角的「匯出」。不在 zip 裡。檔名和欄位名照 App 語言（英文是 `Offerings.csv`，欄位 `Date`、`Meeting`、`Type`、`Amount`、`Filled in by`），編碼、換行、引號和 `服事表.csv` 一樣。

每一列是一次聚會的一個奉獻類型：

| 欄位 | 內容 |
| --- | --- |
| 日期 | `YYYY-MM-DD` |
| 聚會 | 聚會名稱，例如「主日崇拜」；已刪掉的聚會，記的奉獻照列，名稱是「已刪除的聚會」（英文 `Deleted service`），排在最後 |
| 類型 | 奉獻類型的名稱（刪掉的類型用舊名稱）；這次沒收奉獻是「沒收奉獻」，金額留空 |
| 金額 | 只有數字，沒有幣別符號和千分位，有小數才寫小數，例如 `1000`、`250.50`，Excel 直接加總；幣別是教會設定的那一種 |
| 填寫人 | 填這筆的人的名字，不知道是空的 |

從開始記的第一天到今天，由舊到新；同一天依聚會的順序，再依奉獻類型的順序。沒有記的日子不會出現。

## `martha-export.json`

```jsonc
{
  "format": "martha-church-export",  // 固定
  "version": 2,                       // 格式改了會加一。2：加上活動的服事表
  "exportedAt": "2026-10-04T02:30:00.000Z",

  // timeZone 是教會的時區（IANA 名稱），舊的匯出沒有這個欄位，當台北。
  "church": { "id": "…", "name": "恩典堂", "homeName": "恩典", "logoUrl": "https://…", "timeZone": "Asia/Taipei" },

  // 服事設定。ids 是用過的所有服事 id，只增不減。
  "services": {
    "services": [
      {
        "id": "sunday", "name": "主日崇拜",
        "weekday": 7,                      // 1 = 週一 … 7 = 週日；聚會好幾天時是第一天
                                           // 聚會好幾天時另有 "weekdays": [1, 2, 3, 4, 5]
        "duties": ["司會", "司琴"],         // 服事表的範本
        "events": [{ "name": "聖餐", "color": 0 }],  // color：0 紅、1 橘、2 黃、3 綠、4 藍、5 紫
        "manyDuties": ["招待"]             // 多人服事的服事項目；管理員沒設過就沒有這個欄位
      }
    ],
    "ids": ["sunday"]
  },

  // 同工。groups：roster-editors、calendar-editors。zones 是屬於的牧區（聚會別）和在那裡的服事項目，服事項目可以是空的。
  "members": [
    {
      "uid": "…", "name": "李美玉", "email": "mei@example.com",
      "role": "staff",                   // admin、leader、staff、member
      "groups": ["roster-editors"],
      "zones": [{ "serviceType": "sunday", "duties": ["司琴"] }],
      "joinedAt": "2026-09-01T00:00:00.000Z"
    }
  ],

  // 從舊版搬來、還沒登入的同工。服事表的 uids 可能指向這裡的 id（沿用舊 uid）。
  "pendingMembers": [
    { "id": "<舊 uid>", "name": "陳志豪", "email": "hao@example.com", "role": "staff", "groups": [], "zones": [] }
  ],

  // 同工排序：服事 id → 服事項目 → 依序的名字。
  "staffOrders": { "sunday": { "司琴": ["李美玉", "陳志豪"] } },

  // 所有存過的服事表。people 是顯示的名字；uids 只列出是同工（或待認領同工）的人。
  // 交給小組的服事另有 groups（名字 → 小組 id），沒有就沒有這個欄位。
  // 活動的服事表（掛在行事曆活動上）沒有 serviceId，改用 eventId（Google 日曆的活動 id）
  // 和 title（活動名稱）；endDate 是活動的最後一天。一般服事表的 eventId、title 是 null，
  // endDate 和 date 相同。
  "rosters": [
    {
      "id": "2026-10-04_sunday", "date": "2026-10-04", "endDate": "2026-10-04",
      "serviceId": "sunday", "eventId": null, "title": null,
      "duties": [{ "duty": "司琴", "people": ["李美玉"], "uids": { "李美玉": "…" } }],
      "events": [{ "name": "聖餐", "color": 0 }]
    },
    {
      "id": "ev_…", "date": "2026-12-24", "endDate": "2026-12-24",
      "serviceId": null, "eventId": "…", "title": "聖誕晚會",
      "duties": [{ "duty": "主持", "people": ["李美玉"], "uids": { "李美玉": "…" } }],
      "events": []
    }
  ],

  // 行事曆：只有有沒有連接、連的是哪本。沒有授權。
  "calendar": { "connected": true, "calendarName": "教會行事曆" },

  // 首頁連結。fetchMinute 是教會時區午夜後的分鐘數。
  "churchLink": { "title": "奉獻", "body": "", "url": "https://…", "source": null, "fetchMinute": 270 },

  // Webhook：網址與開了哪些事件，每週服事表哪天幾點送、哪些聚會不送，`digestHour` 是每天幾點把一天的異動合成一則送（教會時區的 0–23 點，`null` 是立即送），`calendarGroups` 是行事曆異動只送哪些活動（`church`、`service:<id>`、`ministry:<id>`，`null` 是全部）。沒有密鑰。
  "webhook": {
    "url": "https://…",
    "events": { "calendar": true, "roster": false, "weekly": true },
    "digestHour": 21,
    "calendarGroups": ["church", "service:sunday"],
    "weekly": { "weekday": 1, "hour": 19, "skip": [] }
  }
}
```

沒有設定的部分是 `null`（`calendar`、`churchLink`、`webhook`），清單是空的 `[]`。

## 不包含

- 推播 token、行事曆的 Google 授權、Webhook的密鑰、邀請碼。
- App 自己的活動（內建行事曆，`calendarEvents`），目前還沒有匯出。
- 其他教會的任何資料。
- 帳號本身（登入方式、密碼）。同工在新的地方要重新註冊。
