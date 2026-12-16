---
title: "다른 시스템과 연결: 변경 사항을 LINE 그룹으로 전달"
date: 2026-11-30
description: 캘린더나 봉사표가 바뀌면 마르다의 쉼표가 그 내용을 Webhook 주소로 보내요. n8n으로 받아서 서명을 확인하고 LINE 그룹으로 전달하는 방법이에요.
---

캘린더나 봉사표가 바뀌면 마르다의 쉼표가 바뀐 내용을 정해 둔 주소로 보낼 수 있어요. n8n, Make 같은 도구로 받으면 LINE 그룹 등으로 전달할 수 있어요.

이 글은 n8n을 예로, 받을 주소를 만들고, 알림이 정말 마르다의 쉼표에서 왔는지 확인하고, LINE 그룹으로 보내는 데까지 설명해요. 설정은 관리자만 할 수 있어요.

## 1. n8n에서 받을 주소 만들기

워크플로를 만들고 **Webhook** 노드를 추가하세요.

- HTTP Method: `POST`
- Path: 알아보기 쉬운 이름, 예를 들어 `martha`
- Respond: `Immediately`

위쪽 탭을 "Production URL"로 바꾸고 주소를 복사해요.

![n8n의 Webhook 노드, Production URL 탭을 고른 모습](/media/ko/n8n-webhook.jpg)

"Test URL"은 편집 화면에서 테스트 이벤트를 기다리는 동안에만 받을 수 있어요. 계속 쓰려면 Production URL을 쓰고 워크플로를 게시(활성화)해 두세요.

## 2. 마르다의 쉼표에 주소 넣기

"설정" → "교회 정보" 맨 아래에 "다른 시스템과 연결"이 있어요.

![교회 정보의 "다른 시스템과 연결"](shot:webhook-row)

복사한 주소를 붙여 넣고, 보낼 변경을 고른 뒤 "저장"을 누르세요.

- **캘린더 변경**: 마르다의 쉼표에서 행사를 추가, 수정, 삭제했을 때. Google 캘린더에서 바로 바꾼 것은 보내지 않아요.
- **봉사표 변경**: 몇 분 안의 변경을 하나로 묶어서 5분쯤마다 보내요.
- **매주 봉사표**: 눌러서 켜고 요일, 시간, 어떤 예배인지 고르세요. 그 시간에 앞으로 7일간의 봉사표를 한 번 보내요.

![주소를 넣고 두 스위치를 켠 모습](shot:webhook-setup)

주소는 `https://`로 시작해야 해요.

## 3. 마르다의 쉼표에서 온 알림인지 확인하기

주소만 알면 누구나 보낼 수 있으니, 모든 알림에는 서명이 붙어 있어요. 저장하면 "서명 비밀 키"가 나타나요. "보기"로 내용을 보고 "복사"로 복사하세요.

![서명 비밀 키, 보기와 복사](shot:webhook-secret)

서명은 이렇게 만들어요. `x-martha-timestamp` 헤더, 마침표 하나, 받은 그대로의 body를 이어 붙이고, 비밀 키로 HMAC-SHA256을 계산해 hex로 바꾼 다음 앞에 `sha256=`를 붙여요. 이것이 `x-martha-signature` 헤더의 값이에요.

n8n에서는 노드 두 개로 확인해요.

### Crypto 노드

Webhook 뒤에 **Crypto** 노드를 추가하세요. 처음 쓸 때는 Crypto 자격 증명을 만들고 "Hmac Secret"에 비밀 키를 붙여 넣어요.

- Action: `Hmac`
- Type: `SHA256`
- Value:

  ```
  {{ $json.headers['x-martha-timestamp'] + '.' + JSON.stringify($json.body) }}
  ```

- Property Name: `expected`
- Encoding: `HEX`

![Crypto 노드 설정](/media/ko/n8n-crypto.jpg)

마르다의 쉼표가 보내는 body는 그 자체가 `JSON.stringify`의 결과라서, n8n이 해석한 것을 다시 `JSON.stringify` 하면 똑같은 문자열이 나와요.

### If 노드

이어서 **If** 노드를 추가하고, 두 조건을 모두 만족하도록(AND) 설정하세요.

1. `{{ $json.expected }}`가 `{{ $json.headers['x-martha-signature'].replace('sha256=', '') }}`와 같음
2. `{{ Math.abs($now.toSeconds() - Number($json.headers['x-martha-timestamp'])) }}`가 `300`보다 작음

![If 노드의 두 조건](/media/ko/n8n-if.jpg)

두 번째 조건은 5분보다 오래된 알림을 막아요. 누군가 예전 알림을 저장해 뒀다가 다시 보내도 통과하지 못해요. 뒤의 노드는 모두 true 쪽에 연결하세요.

### 직접 프로그램을 짠다면

Node.js로 받을 때는 **받은 그대로의** body로 계산하세요. 한 번 해석했다가 다시 문자열로 바꾼 것은 안 돼요.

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

## 4. 테스트 보내기

마르다의 쉼표로 돌아가 "테스트 보내기"를 누르세요. `ping` 알림이 가고, 아래 줄에 마지막으로 보낸 시각과 결과가 나와요.

![테스트 보내기 성공](shot:webhook-test)

결과는 다음 중 하나예요.

- **성공**: 상대가 2xx로 응답했어요.
- **응답 404**(또는 다른 숫자): 주소가 틀렸거나 워크플로가 게시되지 않았어요.
- **시간 초과**: 5초 안에 응답이 없었어요.
- **연결 실패**: 주소에 연결할 수 없어요.

알림은 한 번만 보내고, 실패해도 다시 보내지 않아요. 리디렉션 응답도 실패로 봐요.

n8n의 Executions에서 방금 실행을 열어 보세요. Webhook, Crypto, If가 모두 실행되고 If가 true 쪽으로 갔다면 서명이 맞은 거예요.

![n8n 실행 기록, 서명 확인 통과](/media/ko/n8n-execution.jpg)

Webhook 노드를 Immediately로 두면 n8n은 받자마자 성공으로 응답해요. 그래서 마르다의 쉼표에 "성공"이 떠도 서명이 맞았다는 뜻은 아니에요. 서명은 n8n 실행 기록에서 확인하세요.

## 5. 메시지로 정리해서 LINE으로 보내기

If의 true 쪽에 **Code** 노드를 추가해서 알림을 짧은 글로 정리해요. `ping`은 전달할 필요가 없으니 건너뛰어요.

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
    return `${c.date} ${c.serviceName}: ${duties.join(', ')} (${c.actorName})`;
  });
  text = `봉사표 변경\n${lines.join('\n')}`;
} else {
  const verb = { created: '추가', updated: '수정', deleted: '삭제' }[body.action];
  const when = body.allDay ? body.start : body.start.slice(0, 16).replace('T', ' ');
  text = `일정 ${verb}: ${body.title}\n${when}`;
}
return [{ json: { text } }];
```

![Code 노드가 봉사표 변경을 글로 정리한 모습](/media/ko/n8n-code.jpg)

LINE 그룹으로 보내려면 LINE 공식 계정의 Messaging API를 써요(LINE Notify는 서비스가 끝났어요). LINE Developers에서 Messaging API 채널을 만들어 채널 액세스 토큰을 받고, 공식 계정을 그룹에 초대한 뒤 그룹 ID를 알아 두세요.

마지막으로 **HTTP Request** 노드를 추가해요.

- Method: `POST`
- URL: `https://api.line.me/v2/bot/message/push`
- Header: `Authorization`에 `Bearer <채널 액세스 토큰>`
- Body(JSON):

  ```
  {{ { to: '<그룹 ID>', messages: [{ type: 'text', text: $json.text }] } }}
  ```

## 6. 비밀 키 교체, 연결 끊기

비밀 키가 새어 나갔거나 담당자가 바뀌었다면 "비밀 키 교체"를 누르세요. 이전 키는 바로 쓸 수 없게 되니, 새 키를 n8n의 Crypto 자격 증명에 다시 붙여 넣어야 해요. 그렇지 않으면 이후 알림은 모두 서명 확인에서 막혀요.

![비밀 키를 교체하기 전에 확인을 받아요](shot:webhook-rotate)

더 쓰지 않으면 "연결 끊기"를 누르세요. 주소와 비밀 키가 삭제되고, 다시 쓰려면 처음부터 설정해야 해요.

## 알림 내용

알림은 모두 `POST`이고 body는 JSON이에요. 다음 헤더가 붙어요.

- `x-martha-event`: `ping`, `calendar.created`, `calendar.updated`, `calendar.deleted`, `roster.changed`, `roster.weekly` 중 하나
- `x-martha-delivery`: 이 알림의 ID(UUID)
- `x-martha-timestamp`: 보낸 시각(Unix 초)
- `x-martha-signature`: `sha256=`와 서명

body에는 항상 `source`(늘 `martha`), `churchId`, `churchName`, `timeZone`이 있고, `ping`이 아니면 `action`(`created`, `updated`, `deleted`, `changed`, `weekly`)도 있어요.

### 캘린더

```json
{
  "action": "created",
  "source": "martha",
  "churchId": "demo-church",
  "churchName": "은혜교회",
  "timeZone": "Asia/Taipei",
  "id": "evt_1",
  "title": "성탄 찬양 연습",
  "allDay": false,
  "start": "2026-12-19T19:30:00+08:00",
  "end": "2026-12-19T21:00:00+08:00",
  "location": "친교실",
  "description": "",
  "link": null,
  "groups": [{ "key": "church", "name": "恩典之家" }],
  "actorUid": "u1",
  "actorName": "임은혜"
}
```

- 시간이 있는 행사는 `start`, `end`가 교회 시간대의 시각이고 시차가 붙어 있어요.
- 종일 행사는 `YYYY-MM-DD`이고, `end`는 마지막 날(그날 포함)이에요.
- `groups`는 행사가 속한 곳입니다. `key`는 `church`(교회 전체), `service:<모임 ID>`, `ministry:<사역 ID>` 중 하나이고 `name`은 이름입니다. 소그룹 행사는 그 모임에 들어갑니다. "어떤 행사"에서 일부만 체크하면 그것만 보냅니다.
- 삭제할 때는 삭제되기 전의 행사를 보내요.

### 봉사표

```json
{
  "action": "changed",
  "source": "martha",
  "churchId": "demo-church",
  "churchName": "은혜교회",
  "timeZone": "Asia/Taipei",
  "count": 1,
  "imported": false,
  "more": 0,
  "changes": [
    {
      "date": "2026-12-20",
      "serviceId": "sunday",
      "serviceName": "주일예배",
      "eventId": null,
      "title": null,
      "duties": [{ "duty": "반주", "added": ["왕이삭"], "removed": ["임은혜"] }],
      "actorUid": "u1",
      "actorName": "임은혜",
      "via": "swap"
    }
  ]
}
```

- `changes`는 오래된 것부터이고, 알림 하나에 최대 200건이에요. `more`는 목록에 없는 건수이고 넘지 않으면 `0`이에요. `count`가 전체 건수예요.
- 행사의 봉사표는 `serviceId`가 `null`이고, `eventId`와 `title`이 그 행사예요.
- `via`는 어떻게 바뀌었는지예요. 예를 들어 `app`(직접 편집), `swap`(교대), `claim`(자원), `import`(가져오기).

### 매주 봉사표

```json
{
  "action": "weekly",
  "source": "martha",
  "churchId": "demo-church",
  "churchName": "은혜교회",
  "timeZone": "Asia/Taipei",
  "from": "2026-12-14",
  "to": "2026-12-20",
  "services": [
    {
      "date": "2026-12-16",
      "serviceId": "prayer",
      "serviceName": "기도회",
      "noService": true,
      "noServiceReason": "연합 기도회",
      "events": [],
      "theme": null,
      "specialEvents": [],
      "duties": [{ "duty": "반주", "people": [] }]
    },
    {
      "date": "2026-12-20",
      "serviceId": "sunday",
      "serviceName": "주일예배",
      "noService": false,
      "events": ["감사 주일", "성찬"],
      "theme": "감사 주일",
      "specialEvents": ["성찬"],
      "duties": [
        { "duty": "사회", "people": [{ "name": "임은혜", "uid": "u1" }] },
        { "duty": "반주", "people": [] },
        {
          "duty": "안내",
          "people": [{ "name": "왕이삭", "uid": null }, { "name": "진은린", "uid": "u3" }],
          "changed": true
        }
      ]
    }
  ],
  "calendar": [
    {
      "id": "evt_1",
      "title": "성탄 찬양 연습",
      "allDay": false,
      "start": "2026-12-19T19:30:00+08:00",
      "end": "2026-12-19T21:00:00+08:00",
      "location": "친교실",
      "description": "",
      "link": null
    }
  ]
}
```

- 정한 요일, 시간(교회 시간대)에 한 번 보내요. `from`은 보낸 날이고 `to`는 6일 뒤예요.
- `services`는 날짜순이고, 체크한 예배의 예배일마다 하나씩이에요. 그날 예배가 없으면 `noService`가 `true`예요. 사유를 적었다면 `noServiceReason`도 있어요.
- `theme`는 그날의 주제이고, 없으면 `null`이에요. `specialEvents`는 그날의 특별 순서예요. `events`는 둘을 함께 담고(주제가 맨 앞), 이미 쓰는 연동을 위해 남겨 두었어요. 새로 만드는 연동은 `theme`와 `specialEvents`를 쓰세요.
- `people`이 비어 있으면 미정이에요. `uid`는 마르다의 쉼표 계정이고, 계정이 없는 멤버, 소그룹, 직접 입력한 이름은 `null`이에요.
- `changed: true`는 그달에 마지막으로 "이미지로 공유"한 봉사표와 비교해서 누군가 바뀌었거나 빠진 담당이에요. 그달에 아직 공유하지 않았다면 표시하지 않아요.
- `undecided: true`는 봉사를 짜는 사람이 "비워 두기"를 고른 담당이에요(`people`은 비어 있어요).
- `calendar`는 이 7일 동안의 캘린더 행사이고, 항목은 캘린더 변경과 같아요(`actorUid`, `actorName`은 없어요).

## 자주 묻는 질문

**서명이 계속 안 맞아요**

- 비밀 키를 교체하지 않았나요? 새 키를 n8n에 다시 붙여 넣으세요.
- 직접 짠 프로그램에서 body를 해석했다가 다시 문자열로 바꾸지 않았나요? 받은 그대로의 body를 쓰세요.
- 받는 서버의 시계가 맞나요? 5분 넘게 차이 나면 시간 조건에서 막혀요.

**n8n에 아무것도 안 와요**

- Production URL을 쓰고 있고, 워크플로가 게시되어 있나요?
- 해당 스위치가 켜져 있나요? Google 캘린더에서 바로 바꾼 행사는 보내지 않아요.
- 봉사표 변경은 보내기까지 몇 분 걸려요.

**시간이 몇 시간 어긋나요**

`start`, `end`는 교회 시간대의 시각이고 시차(예: `+08:00`)가 붙어 있어요. n8n에서 `new Date()`로 바꾸면 n8n 서버의 시간대가 돼요. 날짜와 시각만 필요하면 위 Code 노드처럼 문자열에서 바로 꺼내 쓰세요. 교회 시간대는 `timeZone`에 있어요.
