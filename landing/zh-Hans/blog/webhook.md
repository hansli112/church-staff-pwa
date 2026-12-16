---
title: 对接其他系统：把变动转到 LINE 群组
date: 2026-11-30
description: 行事历或服事表有变动时，马大别忙把内容发送到你的 Webhook 网址。这篇用 n8n 接收、验证签名，再转到 LINE 群组。
---

行事历或服事表有变动时，马大别忙可以把变动的内容发送到一个网址。用 n8n、Make 这类工具接收，就能转到 LINE 群组或其他地方。

这篇用 n8n 示范，从建立接收网址、验证通知是马大别忙发的，到把消息发进 LINE 群组。只有管理员能设置。

## 1. 在 n8n 建立接收网址

新建一个 workflow，加一个 **Webhook** 节点：

- HTTP Method 选 `POST`
- Path 填一个好认的名字，例如 `martha`
- Respond 选 `Immediately`

上方切到 Production URL，复制这个网址。

![n8n 的 Webhook 节点，切到 Production URL](/media/zh-Hans/n8n-webhook.jpg)

Test URL 只有在编辑界面点了监听时才收得到，关掉就没了。要长期使用，请用 Production URL，并把 workflow 发布（启用）。

## 2. 在马大别忙填入网址

到「设置」→「教会信息」，最下面是「对接其他系统」。

![教会信息里的「对接其他系统」](shot:webhook-row)

粘贴刚才的网址，选要发送哪些变动，点「保存」。

- **行事历变动**：在马大别忙添加、修改、删除活动。直接在 Google 日历改的不会发送。
- **服事表变动**：几分钟内的变动合并成一条，大约每 5 分钟发送一次。
- **每周服事表**：点进去打开，选哪一天、几点、哪几个聚会，到时候发送一次接下来 7 天的服事表。

![填好网址、打开两个开关](shot:webhook-setup)

网址必须以 `https://` 开头。

## 3. 验证通知是马大别忙发的

知道网址的人都能发东西过来，所以每条通知都带签名。保存之后，页面上会出现「签名密钥」，点「显示」可以看到，点「复制」复制下来。

![签名密钥，可以显示和复制](shot:webhook-secret)

签名的算法：把 `x-martha-timestamp` 请求头、一个英文句点、原始的 body 拼起来，用密钥算 HMAC-SHA256，转成 hex，前面加上 `sha256=`，就是 `x-martha-signature` 请求头的值。

在 n8n 里用两个节点检查。

### Crypto 节点

在 Webhook 后面加一个 **Crypto** 节点。第一次用要建一个 Crypto 凭证，把密钥粘贴到 Hmac Secret。

- Action：`Hmac`
- Type：`SHA256`
- Value：

  ```
  {{ $json.headers['x-martha-timestamp'] + '.' + JSON.stringify($json.body) }}
  ```

- Property Name：`expected`
- Encoding：`HEX`

![Crypto 节点的设置](/media/zh-Hans/n8n-crypto.jpg)

马大别忙发出的 body 本身就是 `JSON.stringify` 的结果，所以 n8n 解析后再 `JSON.stringify` 一次，会得到完全一样的字符串。

### IF 节点

再加一个 **If** 节点，两个条件都要成立（AND）：

1. `{{ $json.expected }}` 等于 `{{ $json.headers['x-martha-signature'].replace('sha256=', '') }}`
2. `{{ Math.abs($now.toSeconds() - Number($json.headers['x-martha-timestamp'])) }}` 小于 `300`

![If 节点的两个条件](/media/zh-Hans/n8n-if.jpg)

第二个条件挡掉 5 分钟以前的通知，别人就算录下一条旧通知再发一次也没用。后面的节点都接在 true 那条线上。

### 自己写程序的话

用 Node.js 接收时，记得拿**原始的** body 来算，不要先解析再转回字符串：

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

## 4. 发送测试

回到马大别忙，点「发送测试」。马大别忙会发一条 `ping` 通知，下面一行写出上次发送的时间和结果。

![发送测试成功](shot:webhook-test)

结果有这几种：

- **成功**：对方响应 2xx。
- **对方响应 404**（或其他数字）：网址错了，或 workflow 没有发布。
- **超时**：对方 5 秒内没有响应。
- **连不上**：网址连不到。

每条通知只发一次，失败不会重发。对方响应重定向也算失败。

到 n8n 的 Executions 看刚才那次执行，Webhook、Crypto、If 都跑过，而且 If 走 true 那条，就说明签名对了。

![n8n 的执行记录，签名检查通过](/media/zh-Hans/n8n-execution.jpg)

Webhook 节点设成 Immediately 时，n8n 一收到就响应成功，所以马大别忙这边显示「成功」不代表签名对了。签名对不对，要看 n8n 的执行记录。

## 5. 整理成消息，发到 LINE

在 If 的 true 后面加一个 **Code** 节点，把通知整理成一段文字。`ping` 不用转，直接跳过：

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
  text = `服事表异动\n${lines.join('\n')}`;
} else {
  const verb = { created: '新增', updated: '修改', deleted: '删除' }[body.action];
  const when = body.allDay ? body.start : body.start.slice(0, 16).replace('T', ' ');
  text = `行事历${verb}：${body.title}\n${when}`;
}
return [{ json: { text } }];
```

![Code 节点把服事表变动整理成一段文字](/media/zh-Hans/n8n-code.jpg)

发到 LINE 群组要用 LINE 官方账号的 Messaging API（LINE Notify 已经停止服务）。先在 LINE Developers 建一个 Messaging API channel，取得 Channel access token，把官方账号拉进群组，再拿到群组 ID。

最后加一个 **HTTP Request** 节点：

- Method：`POST`
- URL：`https://api.line.me/v2/bot/message/push`
- Header：`Authorization` 填 `Bearer <Channel access token>`
- Body（JSON）：

  ```
  {{ { to: '<群组 ID>', messages: [{ type: 'text', text: $json.text }] } }}
  ```

## 6. 更换密钥、停止对接

密钥泄露，或经手的人换了，就点「更换新的密钥」。旧的密钥会立刻失效，记得把新的粘贴到 n8n 的 Crypto 凭证，不然之后的通知都过不了签名检查。

![更换密钥前会先确认](shot:webhook-rotate)

不用了就点「停止对接」。网址和密钥都会删除，之后要用得重新设置。

## 通知的内容

每条通知都是 `POST`，body 是 JSON，带这些请求头：

- `x-martha-event`：`ping`、`calendar.created`、`calendar.updated`、`calendar.deleted`、`roster.changed` 或 `roster.weekly`
- `x-martha-delivery`：这条通知的 ID（UUID）
- `x-martha-timestamp`：发送的时间（Unix 秒数）
- `x-martha-signature`：`sha256=` 加上签名

body 一定有 `source`（固定是 `martha`）、`churchId`、`churchName`、`timeZone`，除了 `ping` 都有 `action`（`created`、`updated`、`deleted`、`changed` 或 `weekly`）。

### 行事历

```json
{
  "action": "created",
  "source": "martha",
  "churchId": "demo-church",
  "churchName": "恩典之家",
  "timeZone": "Asia/Taipei",
  "id": "evt_1",
  "title": "圣诞诗歌练唱",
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

- 有时间的活动，`start`、`end` 是教会时区的时间，带时差。
- 全天的活动是 `YYYY-MM-DD`，`end` 是最后一天（包含当天）。
- `groups` 是活动属于哪里：`key` 是 `church`（全教会）、`service:<聚会 ID>` 或 `ministry:<事工 ID>`，`name` 是名称。小组的活动算在它的聚会。在“哪些活动”只勾了部分时，只会收到勾了的。
- 删除时发的是删除前的活动。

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

- `changes` 从旧到新，一条最多 200 笔。`more` 是没列出来的笔数，没超过就是 `0`；`count` 是全部的笔数。
- 活动的服事表，`serviceId` 是 `null`，`eventId` 和 `title` 是那个活动。
- `via` 是怎么改的，例如 `app`（直接编辑）、`swap`（换班）、`claim`（认领）、`import`（导入）。

### 每周服事表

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
      "serviceName": "祷告会",
      "noService": true,
      "noServiceReason": "联合祷告",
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
      "events": ["感恩主日", "圣餐"],
      "theme": "感恩主日",
      "specialEvents": ["圣餐"],
      "duties": [
        { "duty": "司会", "people": [{ "name": "林思恩", "uid": "u1" }] },
        { "duty": "司琴", "people": [] },
        {
          "duty": "招待",
          "people": [{ "name": "王以撒", "uid": null }, { "name": "陈以琳", "uid": "u3" }],
          "changed": true
        }
      ]
    }
  ],
  "calendar": [
    {
      "id": "evt_1",
      "title": "圣诞诗歌练唱",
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

- 在设置的那天、那个时间（教会时区）发送一次。`from` 是发送那天，`to` 是 6 天后。
- `services` 按日期排，勾选的聚会每个聚会日一笔。那天没有聚会时，`noService` 是 `true`；写了原因的，另有 `noServiceReason`。
- `theme` 是那天的主题，没有就是 `null`。`specialEvents` 是那天的特别活动。`events` 把两者合在一起（主题排第一），给旧的对接用，新的对接请用 `theme` 和 `specialEvents`。
- `people` 是空的就是待定。`uid` 是马大别忙的账号；没有账号的同工、小组和手打的名字是 `null`。
- `changed: true` 表示这一项跟那个月最近一次「分享图片」的名单比，有人被换掉或拿掉。那个月还没分享过就不标。
- `undecided: true` 表示这一项排的人按了「先空着」，故意留空（`people` 是空的）。
- `calendar` 是这 7 天行事历上的活动，字段和行事历变动一样，只是没有 `actorUid`、`actorName`。

## 常见问题

**签名一直对不上**

- 密钥是不是换过？换了要把新的粘贴到 n8n。
- 自己写程序时，是不是先把 body 解析成对象再转回字符串？要用原始的 body。
- 接收的服务器时钟准不准？差超过 5 分钟会被时间条件挡掉。

**n8n 什么都没收到**

- 用的是 Production URL，而且 workflow 已经发布了吗？
- 对应的开关有打开吗？直接在 Google 日历改的活动不会发送。
- 服事表变动要等几分钟才会发出。

**时间差了几个小时**

`start`、`end` 已经带时差（例如 `+08:00`），按教会时区显示。如果在 n8n 里用 `new Date()` 转过，会变成 n8n 服务器的时区。只要日期和时刻的话，像上面的 Code 节点直接取字符串就好。教会时区在 `timeZone`。
