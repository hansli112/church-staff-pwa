---
title: ほかのシステムと連携：変更を LINE グループに転送
date: 2026-11-30
description: カレンダーや奉仕表が変わると、マルタ、ひと休みがその内容を Webhook URL に送ります。n8n で受け取って署名を確かめ、LINE グループに転送する方法です。
---

カレンダーや奉仕表が変わると、マルタ、ひと休みは変更内容を指定の URL に送れます。n8n や Make などのツールで受け取れば、LINE グループなどに転送できます。

この記事では n8n を使い、受信用の URL を作るところから、通知が本当にマルタ、ひと休みから来たかを確かめ、LINE グループに流すところまでを説明します。設定できるのは管理者だけです。

## 1. n8n で受信用の URL を作る

ワークフローを作り、**Webhook** ノードを追加します。

- HTTP Method は `POST`
- Path はわかりやすい名前、たとえば `martha`
- Respond は `Immediately`

上のタブを Production URL に切り替えて、URL をコピーします。

![n8n の Webhook ノード。Production URL を選んだところ](/media/ja/n8n-webhook.jpg)

Test URL は、エディタでテストイベントを待ち受けている間しか受け取れません。ふだん使うなら Production URL を使い、ワークフローを公開（有効化）しておきます。

## 2. マルタ、ひと休みに URL を入れる

「設定」→「教会情報」のいちばん下に「ほかのシステムと連携」があります。

![教会情報の「ほかのシステムと連携」](shot:webhook-row)

さきほどの URL を貼り付け、送る変更を選んで「保存」を押します。

- **カレンダーの変更**：マルタ、ひと休みで行事を追加・変更・削除したとき。Google カレンダーで直接変えたものは送られません。
- **奉仕表の変更**：数分以内の変更を1件にまとめて、5分ごとくらいに送ります。
- **毎週の奉仕表**：タップしてオンにし、曜日・時間・どの集会かを選びます。その時間に、この先7日間の奉仕表を1回送ります。

![URL を入れて、二つのスイッチをオンにしたところ](shot:webhook-setup)

URL は `https://` で始まる必要があります。

## 3. マルタ、ひと休みからの通知か確かめる

URL を知っていれば誰でも送れてしまうので、通知にはすべて署名が付いています。保存すると「署名シークレット」が表示されます。「表示」で中身を見て、「コピー」でコピーします。

![署名シークレット。表示とコピーができる](shot:webhook-secret)

署名の作り方：`x-martha-timestamp` ヘッダー、半角のピリオド、受け取ったままの body をつなげ、シークレットで HMAC-SHA256 を計算して hex にし、先頭に `sha256=` を付けます。これが `x-martha-signature` ヘッダーの値です。

n8n では二つのノードで確かめます。

### Crypto ノード

Webhook の後ろに **Crypto** ノードを追加します。初めて使うときは Crypto の認証情報を作り、Hmac Secret にシークレットを貼り付けます。

- Action：`Hmac`
- Type：`SHA256`
- Value：

  ```
  {{ $json.headers['x-martha-timestamp'] + '.' + JSON.stringify($json.body) }}
  ```

- Property Name：`expected`
- Encoding：`HEX`

![Crypto ノードの設定](/media/ja/n8n-crypto.jpg)

マルタ、ひと休みが送る body は `JSON.stringify` したものなので、n8n が解析したものをもう一度 `JSON.stringify` すれば、まったく同じ文字列に戻ります。

### If ノード

続けて **If** ノードを追加し、二つの条件を両方満たす（AND）ようにします。

1. `{{ $json.expected }}` が `{{ $json.headers['x-martha-signature'].replace('sha256=', '') }}` と等しい
2. `{{ Math.abs($now.toSeconds() - Number($json.headers['x-martha-timestamp'])) }}` が `300` より小さい

![If ノードの二つの条件](/media/ja/n8n-if.jpg)

二つめの条件で5分より古い通知をはじくので、誰かが古い通知を記録して送り直しても通りません。この後のノードはすべて true 側につなぎます。

### 自分でプログラムを書く場合

Node.js で受け取るときは、**受け取ったままの** body で計算してください。一度解析してから文字列に戻したものは使えません。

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

## 4. テスト送信

マルタ、ひと休みに戻って「テスト送信」を押します。`ping` の通知が送られ、その下に前回の送信時刻と結果が表示されます。

![テスト送信に成功したところ](shot:webhook-test)

結果は次のどれかです。

- **成功**：相手が 2xx で応答した。
- **応答 404**（またはほかの数字）：URL が違うか、ワークフローが公開されていない。
- **タイムアウト**：5秒以内に応答がなかった。
- **接続できません**：URL につながらない。

通知は一度だけ送られ、失敗しても再送しません。リダイレクトが返った場合も失敗です。

n8n の Executions で今の実行を開き、Webhook、Crypto、If が動いて If が true 側に進んでいれば、署名は合っています。

![n8n の実行記録。署名の確認に通ったところ](/media/ja/n8n-execution.jpg)

Webhook ノードを Immediately にしていると、n8n は受け取った時点で成功を返します。マルタ、ひと休みで「成功」と出ても、署名が合っているとは限りません。署名は n8n の実行記録で確かめてください。

## 5. メッセージにして LINE に送る

If の true 側に **Code** ノードを追加し、通知を短い文章にまとめます。`ping` は転送しないので飛ばします。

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
  text = `奉仕表の変更\n${lines.join('\n')}`;
} else {
  const verb = { created: '追加', updated: '変更', deleted: '削除' }[body.action];
  const when = body.allDay ? body.start : body.start.slice(0, 16).replace('T', ' ');
  text = `予定の${verb}：${body.title}\n${when}`;
}
return [{ json: { text } }];
```

![Code ノードが奉仕表の変更を文章にしたところ](/media/ja/n8n-code.jpg)

LINE グループへの送信には、LINE 公式アカウントの Messaging API を使います（LINE Notify は終了しました）。LINE Developers で Messaging API チャネルを作ってチャネルアクセストークンを取得し、公式アカウントをグループに招待して、グループ ID を調べておきます。

最後に **HTTP Request** ノードを追加します。

- Method：`POST`
- URL：`https://api.line.me/v2/bot/message/push`
- Header：`Authorization` に `Bearer <チャネルアクセストークン>`
- Body（JSON）：

  ```
  {{ { to: '<グループ ID>', messages: [{ type: 'text', text: $json.text }] } }}
  ```

## 6. シークレットを新しくする・連携をやめる

シークレットが漏れたときや担当者が替わったときは、「シークレットを新しくする」を押します。古いシークレットはすぐに使えなくなるので、新しいものを n8n の Crypto 認証情報に貼り直してください。そうしないと、その後の通知はすべて署名の確認で止まります。

![シークレットを新しくする前に確認が出る](shot:webhook-rotate)

使わなくなったら「連携をやめる」を押します。URL とシークレットは削除され、また使うにはもう一度設定が必要です。

## 通知の中身

通知はすべて `POST` で、body は JSON です。次のヘッダーが付きます。

- `x-martha-event`：`ping`、`calendar.created`、`calendar.updated`、`calendar.deleted`、`roster.changed`、`roster.weekly` のどれか
- `x-martha-delivery`：この通知の ID（UUID）
- `x-martha-timestamp`：送信時刻（Unix 秒）
- `x-martha-signature`：`sha256=` と署名

body には必ず `source`（いつも `martha`）、`churchId`、`churchName`、`timeZone` があり、`ping` 以外には `action`（`created`、`updated`、`deleted`、`changed`、`weekly`）もあります。

### カレンダー

```json
{
  "action": "created",
  "source": "martha",
  "churchId": "demo-church",
  "churchName": "恵みの教会",
  "timeZone": "Asia/Taipei",
  "id": "evt_1",
  "title": "クリスマス聖歌隊練習",
  "allDay": false,
  "start": "2026-12-19T19:30:00+08:00",
  "end": "2026-12-19T21:00:00+08:00",
  "location": "集会室",
  "description": "",
  "link": null,
  "groups": [{ "key": "church", "name": "恩典之家" }],
  "actorUid": "u1",
  "actorName": "林 恵"
}
```

- 時刻のある行事は、`start` と `end` が教会のタイムゾーンの時刻で、時差付きです。
- 終日の行事は `YYYY-MM-DD` で、`end` は最終日（その日を含む）です。
- `groups` は行事の所属です。`key` は `church`（教会全体）、`service:<集会 ID>`、`ministry:<奉仕 ID>` のいずれかで、`name` は名前です。小グループの行事は、その集会に入ります。「どの行事」で一部だけにチェックを入れると、そのぶんだけ送られます。
- 削除のときは、削除される前の行事が送られます。

### 奉仕表

```json
{
  "action": "changed",
  "source": "martha",
  "churchId": "demo-church",
  "churchName": "恵みの教会",
  "timeZone": "Asia/Taipei",
  "count": 1,
  "imported": false,
  "more": 0,
  "changes": [
    {
      "date": "2026-12-20",
      "serviceId": "sunday",
      "serviceName": "主日礼拝",
      "eventId": null,
      "title": null,
      "duties": [{ "duty": "奏楽", "added": ["王 イサク"], "removed": ["林 恵"] }],
      "actorUid": "u1",
      "actorName": "林 恵",
      "via": "swap"
    }
  ]
}
```

- `changes` は古い順で、1件の通知に最大200件です。`more` は載せきれなかった件数で、超えなければ `0` です。`count` が全体の件数です。
- 行事の奉仕表では `serviceId` が `null` で、`eventId` と `title` がその行事です。
- `via` はどうやって変わったかで、たとえば `app`（直接編集）、`swap`（交代）、`claim`（引き受け）、`import`（取り込み）です。

### 毎週の奉仕表

```json
{
  "action": "weekly",
  "source": "martha",
  "churchId": "demo-church",
  "churchName": "恵みの教会",
  "timeZone": "Asia/Taipei",
  "from": "2026-12-14",
  "to": "2026-12-20",
  "services": [
    {
      "date": "2026-12-16",
      "serviceId": "prayer",
      "serviceName": "祈祷会",
      "noService": true,
      "noServiceReason": "合同祈祷会",
      "events": [],
      "theme": null,
      "specialEvents": [],
      "duties": [{ "duty": "奏楽", "people": [] }]
    },
    {
      "date": "2026-12-20",
      "serviceId": "sunday",
      "serviceName": "主日礼拝",
      "noService": false,
      "events": ["感謝主日", "聖餐"],
      "theme": "感謝主日",
      "specialEvents": ["聖餐"],
      "duties": [
        { "duty": "司会", "people": [{ "name": "林 恵", "uid": "u1" }] },
        { "duty": "奏楽", "people": [] },
        {
          "duty": "受付",
          "people": [{ "name": "王 イサク", "uid": null }, { "name": "陳 エリン", "uid": "u3" }],
          "changed": true
        }
      ]
    }
  ],
  "calendar": [
    {
      "id": "evt_1",
      "title": "クリスマス聖歌隊練習",
      "allDay": false,
      "start": "2026-12-19T19:30:00+08:00",
      "end": "2026-12-19T21:00:00+08:00",
      "location": "集会室",
      "description": "",
      "link": null
    }
  ]
}
```

- 設定した曜日・時間（教会のタイムゾーン）に1回送ります。`from` は送った日、`to` はその6日後です。
- `services` は日付順で、チェックした集会の集会日ごとに1件です。その日に集会がないときは `noService` が `true` です。理由が書かれていれば `noServiceReason` もあります。
- `theme` はその日のテーマで、ない場合は `null` です。`specialEvents` はその日の特別行事です。`events` は両方をまとめたもの（テーマが先頭）で、すでに使っている連携のために残してあります。新しく作る連携では `theme` と `specialEvents` を使ってください。
- `people` が空なら未定です。`uid` はマルタ、ひと休みのアカウントで、アカウントのないメンバー・小グループ・手入力の名前は `null` です。
- `changed: true` は、その月に最後に「画像を共有」した奉仕表と比べて、だれかが入れ替わったか外れた担当です。その月にまだ共有していなければ付きません。
- `undecided: true` は、担当を決める人が「空けておく」を選んだ担当です（`people` は空です）。
- `calendar` はこの7日間のカレンダーの行事で、項目はカレンダーの変更と同じです（`actorUid`、`actorName` はありません）。

## よくある質問

**署名がどうしても合わない**

- シークレットを新しくしませんでしたか？新しいものを n8n に貼り直してください。
- 自分のプログラムで、body を一度解析してから文字列に戻していませんか？受け取ったままの body を使ってください。
- 受信側のサーバーの時計は合っていますか？5分以上ずれると時刻の条件ではじかれます。

**n8n に何も届かない**

- Production URL を使っていて、ワークフローは公開されていますか？
- 対応するスイッチはオンですか？Google カレンダーで直接変えた行事は送られません。
- 奉仕表の変更は、送られるまで数分かかります。

**時刻が数時間ずれる**

`start` と `end` は教会のタイムゾーンの時刻で、時差（たとえば `+08:00`）が付いています。n8n で `new Date()` に通すと、n8n のサーバーのタイムゾーンになってしまいます。日付と時刻だけが必要なら、上の Code ノードのように文字列からそのまま取り出してください。教会のタイムゾーンは `timeZone` にあります。
