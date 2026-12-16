---
title: 串接其他系統：把異動轉到 LINE 群組
date: 2026-11-30
description: 行事曆或服事表有異動時，馬大別忙把內容送到你的 Webhook 網址。這篇用 n8n 接收、驗證簽章，再轉到 LINE 群組。
---

行事曆或服事表有異動時，馬大別忙可以把異動的內容送到一個網址。用 n8n、Make 這類工具接收，就能轉到 LINE 群組或其他地方。

這篇用 n8n 示範，從建立接收網址、驗證通知是馬大別忙送的，到把訊息送進 LINE 群組。只有管理員能設定。

## 1. 在 n8n 建立接收網址

新增一個 workflow，加一個 **Webhook** 節點：

- HTTP Method 選 `POST`
- Path 填一個好認的名字，例如 `martha`
- Respond 選 `Immediately`

上方切到 Production URL，複製這個網址。

![n8n 的 Webhook 節點，切到 Production URL](/media/zh-Hant/n8n-webhook.jpg)

Test URL 只有在編輯畫面按下監聽時才收得到，關掉就沒了。要長期使用，請用 Production URL，並把 workflow 發布（啟用）。

## 2. 在馬大別忙填入網址

到「設定」→「教會資訊」，最下面是「串接其他系統」。

![教會資訊裡的「串接其他系統」](shot:webhook-row)

貼上剛才的網址，選要送哪些異動，按「儲存」。

- **行事曆異動**：在馬大別忙新增、修改、刪除活動。直接在 Google 日曆改的不會送。
- **服事表異動**：幾分鐘內的異動合併成一則，大約每 5 分鐘送一次。
- **每週服事表**：點進去打開，選哪一天、幾點、哪幾個聚會，到時候送一次接下來 7 天的服事表。

![填好網址、打開兩個開關](shot:webhook-setup)

網址必須是 `https://` 開頭。

## 3. 驗證通知是馬大別忙送的

知道網址的人都能送東西過來，所以每則通知都帶簽章。儲存之後，頁面上會出現「簽章密鑰」，按「顯示」可以看到，按「複製」複製起來。

![簽章密鑰，可以顯示和複製](shot:webhook-secret)

簽章的算法：把 `x-martha-timestamp` 標頭、一個英文句點、原始的 body 接起來，用密鑰算 HMAC-SHA256，轉成 hex，前面加上 `sha256=`，就是 `x-martha-signature` 標頭的值。

在 n8n 裡用兩個節點檢查。

### Crypto 節點

在 Webhook 後面加一個 **Crypto** 節點。第一次用要建一個 Crypto 憑證，把密鑰貼進 Hmac Secret。

- Action：`Hmac`
- Type：`SHA256`
- Value：

  ```
  {{ $json.headers['x-martha-timestamp'] + '.' + JSON.stringify($json.body) }}
  ```

- Property Name：`expected`
- Encoding：`HEX`

![Crypto 節點的設定](/media/zh-Hant/n8n-crypto.jpg)

馬大別忙送出的 body 本身就是 `JSON.stringify` 的結果，所以 n8n 解析後再 `JSON.stringify` 一次，會得到一模一樣的字串。

### IF 節點

再加一個 **If** 節點，兩個條件都要成立（AND）：

1. `{{ $json.expected }}` 等於 `{{ $json.headers['x-martha-signature'].replace('sha256=', '') }}`
2. `{{ Math.abs($now.toSeconds() - Number($json.headers['x-martha-timestamp'])) }}` 小於 `300`

![If 節點的兩個條件](/media/zh-Hant/n8n-if.jpg)

第二個條件擋掉 5 分鐘以前的通知，別人就算錄下一則舊通知再送一次也沒用。後面的節點都接在 true 那條線上。

### 自己寫程式的話

用 Node.js 接收時，記得拿**原始的** body 來算，不要先解析再轉回字串：

```js
import { createHmac, timingSafeEqual } from 'node:crypto';

function fromMartha(headers, rawBody, secret) {
  const timestamp = headers['x-martha-timestamp'];
  const signature = headers['x-martha-signature'] ?? '';
  if (Math.abs(Date.now() / 1000 - Number(timestamp)) > 300) return false;
  const expected = 'sha256=' + createHmac('sha256', secret).update(`${timestamp}.${rawBody}`).digest('hex');
  const a = Buffer.from(signature);
  const b = Buffer.from(expected);
  return a.length === b.length && timingSafeEqual(a, b);
}
```

## 4. 傳送測試

回到馬大別忙，按「傳送測試」。馬大別忙會送一則 `ping` 通知，下面一行寫出上次送出的時間和結果。

![傳送測試成功](shot:webhook-test)

結果有這幾種：

- **成功**：對方回應 2xx。
- **對方回應 404**（或其他數字）：網址錯了，或 workflow 沒有發布。
- **逾時**：對方 5 秒內沒有回應。
- **連不上**：網址連不到。

每則通知只送一次，失敗不會重送。對方回應轉址也算失敗。

到 n8n 的 Executions 看剛才那次執行，Webhook、Crypto、If 都跑過，而且 If 走 true 那條，就代表簽章對了。

![n8n 的執行紀錄，簽章檢查通過](/media/zh-Hant/n8n-execution.jpg)

Webhook 節點設成 Immediately 時，n8n 一收到就回應成功，所以馬大別忙這邊顯示「成功」不代表簽章對了。簽章對不對，要看 n8n 的執行紀錄。

## 5. 整理成訊息，送到 LINE

在 If 的 true 後面加一個 **Code** 節點，把通知整理成一段文字。`ping` 不用轉，直接略過：

```js
const { headers, body } = $input.first().json;
const event = headers['x-martha-event'];
if (event === 'ping') return [];

let text;
if (event === 'roster.changed') {
  const lines = body.changes.map((c) => {
    const duties = c.duties.map((d) => {
      const names = [...d.added.map((n) => '+' + n), ...d.removed.map((n) => '-' + n)];
      return `${d.duty} ${names.join(' ')}`;
    });
    return `${c.date} ${c.serviceName}：${duties.join('、')}（${c.actorName}）`;
  });
  text = `服事表異動\n${lines.join('\n')}`;
} else {
  const verb = { created: '新增', updated: '修改', deleted: '刪除' }[body.action];
  const when = body.allDay ? body.start : body.start.slice(0, 16).replace('T', ' ');
  text = `行事曆${verb}：${body.title}\n${when}`;
}
return [{ json: { text } }];
```

![Code 節點把服事表異動整理成一段文字](/media/zh-Hant/n8n-code.jpg)

送到 LINE 群組要用 LINE 官方帳號的 Messaging API（LINE Notify 已經停止服務）。先在 LINE Developers 建一個 Messaging API channel，取得 Channel access token，把官方帳號加進群組，再拿到群組 ID。

最後加一個 **HTTP Request** 節點：

- Method：`POST`
- URL：`https://api.line.me/v2/bot/message/push`
- Header：`Authorization` 填 `Bearer <Channel access token>`
- Body（JSON）：

  ```
  {{ { to: '<群組 ID>', messages: [{ type: 'text', text: $json.text }] } }}
  ```

## 6. 換密鑰、停止串接

密鑰外流，或經手的人換了，就按「換新的密鑰」。舊的密鑰會立刻失效，記得把新的貼到 n8n 的 Crypto 憑證，不然之後的通知都過不了簽章檢查。

![換新的密鑰前會先確認](shot:webhook-rotate)

不用了就按「停止串接」。網址和密鑰都會刪除，之後要用得重新設定。

## 通知的內容

每則通知都是 `POST`，body 是 JSON，帶這些標頭：

- `x-martha-event`：`ping`、`calendar.created`、`calendar.updated`、`calendar.deleted`、`roster.changed` 或 `roster.weekly`
- `x-martha-delivery`：這則通知的 ID（UUID）
- `x-martha-timestamp`：送出的時間（Unix 秒數）
- `x-martha-signature`：`sha256=` 加上簽章

body 一定有 `source`（固定是 `martha`）、`churchId`、`churchName`、`timeZone`，除了 `ping` 都有 `action`（`created`、`updated`、`deleted`、`changed` 或 `weekly`）。

### 行事曆

```json
{
  "action": "created",
  "source": "martha",
  "churchId": "demo-church",
  "churchName": "恩典之家",
  "timeZone": "Asia/Taipei",
  "id": "evt_1",
  "title": "聖誕詩歌練唱",
  "allDay": false,
  "start": "2026-12-19T19:30:00+08:00",
  "end": "2026-12-19T21:00:00+08:00",
  "location": "副堂",
  "description": "",
  "link": null,
  "groups": [{ "key": "church", "name": "恩典之家" }],
  "actorUid": "u1",
  "actorName": "林思恩"
}
```

- 有時間的活動，`start`、`end` 是教會時區的時間，帶時差。
- 整天的活動是 `YYYY-MM-DD`，`end` 是最後一天（包含當天）。
- `groups` 是活動屬於哪裡：`key` 是 `church`（全教會）、`service:<聚會 ID>` 或 `ministry:<事工 ID>`，`name` 是名稱。小組的活動算在它的聚會。在「哪些活動」只勾部分時，只會收到勾了的。
- 刪除時送的是刪除前的活動。

### 服事表

```json
{
  "action": "changed",
  "source": "martha",
  "churchId": "demo-church",
  "churchName": "恩典之家",
  "timeZone": "Asia/Taipei",
  "count": 1,
  "imported": false,
  "more": 0,
  "changes": [
    {
      "date": "2026-12-20",
      "serviceId": "sunday",
      "serviceName": "主日崇拜",
      "eventId": null,
      "title": null,
      "duties": [{ "duty": "司琴", "added": ["王以撒"], "removed": ["林思恩"] }],
      "actorUid": "u1",
      "actorName": "林思恩",
      "via": "swap"
    }
  ]
}
```

- `changes` 由舊到新，一則最多 200 筆。`more` 是沒列出來的筆數，沒超過就是 `0`；`count` 是全部的筆數。
- 活動的服事表，`serviceId` 是 `null`，`eventId` 和 `title` 是那個活動。
- `via` 是怎麼改的，例如 `app`（直接編輯）、`swap`（換班）、`claim`（認領）、`import`（匯入）。

### 每週服事表

```json
{
  "action": "weekly",
  "source": "martha",
  "churchId": "demo-church",
  "churchName": "恩典之家",
  "timeZone": "Asia/Taipei",
  "from": "2026-12-14",
  "to": "2026-12-20",
  "services": [
    {
      "date": "2026-12-16",
      "serviceId": "prayer",
      "serviceName": "禱告會",
      "noService": true,
      "noServiceReason": "聯合禱告",
      "events": [],
      "theme": null,
      "specialEvents": [],
      "duties": [{ "duty": "司琴", "people": [] }]
    },
    {
      "date": "2026-12-20",
      "serviceId": "sunday",
      "serviceName": "主日崇拜",
      "noService": false,
      "events": ["感恩主日", "聖餐"],
      "theme": "感恩主日",
      "specialEvents": ["聖餐"],
      "duties": [
        { "duty": "司會", "people": [{ "name": "林思恩", "uid": "u1" }] },
        { "duty": "司琴", "people": [] },
        {
          "duty": "招待",
          "people": [{ "name": "王以撒", "uid": null }, { "name": "陳以琳", "uid": "u3" }],
          "changed": true
        }
      ]
    }
  ],
  "calendar": [
    {
      "id": "evt_1",
      "title": "聖誕詩歌練唱",
      "allDay": false,
      "start": "2026-12-19T19:30:00+08:00",
      "end": "2026-12-19T21:00:00+08:00",
      "location": "副堂",
      "description": "",
      "link": null
    }
  ]
}
```

- 在設定的那天、那個時間（教會時區）送一次。`from` 是送出那天，`to` 是 6 天後。
- `services` 照日期排，勾了的聚會每個聚會日一筆。那天沒有聚會時，`noService` 是 `true`；寫了原因的，另有 `noServiceReason`。改到別天的，原本那天另有 `movedTo`（新的那天），新的那天另有 `movedFrom`（原本那天）。
- `theme` 是那天的主題，沒有就是 `null`。`specialEvents` 是那天的特別活動。`events` 把兩者併在一起（主題排第一），給舊的串接用，新的串接請用 `theme` 和 `specialEvents`。
- `people` 是空的就是待定。`uid` 是馬大別忙的帳號；沒有帳號的同工、小組和手打的名字是 `null`。
- `changed: true` 表示這一項跟那個月最近一次「分享圖片」的名單比，有人被換掉或拿掉。那個月還沒分享過就不標。
- `undecided: true` 表示這一項排的人按了「先空著」，故意留空（`people` 是空的）。
- `calendar` 是這 7 天行事曆上的活動，欄位和行事曆異動一樣，只是沒有 `actorUid`、`actorName`。

## 常見問題

**簽章一直對不上**

- 密鑰是不是換過？換了要把新的貼到 n8n。
- 自己寫程式時，是不是先把 body 解析成物件再轉回字串？要用原始的 body。
- 接收的伺服器時鐘準不準？差超過 5 分鐘會被時間條件擋掉。

**n8n 什麼都沒收到**

- 用的是 Production URL，而且 workflow 已經發布嗎？
- 對應的開關有打開嗎？直接在 Google 日曆改的活動不會送。
- 服事表異動要等幾分鐘才會送出。

**時間差了幾個小時**

`start`、`end` 已經帶時差（例如 `+08:00`），照教會時區顯示。如果在 n8n 裡用 `new Date()` 轉過，會變成 n8n 伺服器的時區。只要日期和時刻的話，像上面的 Code 節點直接取字串就好。教會時區在 `timeZone`。
