---
title: "Ligar outros sistemas: passar as alterações a um grupo do LINE"
date: 2026-11-30
description: Quando o calendário ou a escala mudam, o Martha, sit envia os detalhes para o URL do seu webhook. Este guia recebe-os no n8n, verifica a assinatura e publica-os num grupo do LINE.
---

Quando o calendário ou a escala mudam, o Martha, sit pode enviar o que mudou para um URL. Receba-o com uma ferramenta como o n8n ou o Make e pode passá-lo a um grupo do LINE ou a qualquer outro lado.

Este guia usa o n8n: criar um URL que receba as notificações, verificar que vêm mesmo do Martha, sit e publicá-las num grupo do LINE. Só os administradores o podem configurar.

## 1. Criar um webhook no n8n

Crie um workflow e adicione um nó **Webhook**:

- HTTP Method: `POST`
- Path: algo fácil de reconhecer, como `martha`
- Respond: `Immediately`

Mude no topo para o separador Production URL e copie o URL.

![O nó Webhook do n8n com o separador Production URL selecionado](/media/en/n8n-webhook.jpg)

O Test URL só funciona enquanto o editor está à espera de um evento de teste. Para o uso diário, use o Production URL e publique (ative) o workflow.

## 2. Adicionar o URL no Martha, sit

Vá a Definições → Informação da igreja. Ligar outros sistemas está no fim.

![Ligar outros sistemas em Informação da igreja](shot:webhook-row)

Cole o URL, escolha que alterações enviar e toque em Guardar.

- **Alterações no calendário**: eventos adicionados, editados ou eliminados no Martha, sit. As alterações feitas diretamente no Google Calendar não são enviadas.
- **Alterações na escala**: as alterações feitas em poucos minutos seguem juntas, cerca de 5 em 5 minutos.
- **Escala semanal**: toque para a ativar e escolha o dia, a hora e os cultos. A essa hora envia as escalas dos 7 dias seguintes.

![O URL preenchido e os dois interruptores ligados](shot:webhook-setup)

O URL tem de começar por `https://`.

## 3. Verificar que vem do Martha, sit

Qualquer pessoa que conheça o URL lhe pode enviar coisas, por isso cada notificação vai assinada. Depois de guardar, a página mostra um segredo de assinatura. Toque em Mostrar para o ver e em Copiar para o copiar.

![O segredo de assinatura, com Mostrar e Copiar](shot:webhook-secret)

Assim se faz a assinatura: junte o cabeçalho `x-martha-timestamp`, um ponto e o corpo em bruto; calcule um HMAC-SHA256 disso com o segredo; escreva-o em hexadecimal e ponha `sha256=` à frente. Esse é o valor do cabeçalho `x-martha-signature`.

No n8n, a verificação é feita por dois nós.

### Nó Crypto

Adicione um nó **Crypto** depois do Webhook. Da primeira vez, crie uma credencial Crypto e cole o segredo em Hmac Secret.

- Action: `Hmac`
- Type: `SHA256`
- Value:

  ```
  {{ $json.headers['x-martha-timestamp'] + '.' + JSON.stringify($json.body) }}
  ```

- Property Name: `expected`
- Encoding: `HEX`

![As definições do nó Crypto](/media/en/n8n-crypto.jpg)

O corpo que o Martha, sit envia é ele próprio o resultado de `JSON.stringify`, pelo que aplicar `JSON.stringify` ao que o n8n interpretou devolve exatamente a mesma cadeia.

### Nó If

Depois adicione um nó **If** em que as duas condições têm de se verificar (AND):

1. `{{ $json.expected }}` é igual a `{{ $json.headers['x-martha-signature'].replace('sha256=', '') }}`
2. `{{ Math.abs($now.toSeconds() - Number($json.headers['x-martha-timestamp'])) }}` é menor que `300`

![As duas condições do nó If](/media/en/n8n-if.jpg)

A segunda condição rejeita tudo o que tenha mais de 5 minutos, para que uma notificação gravada por alguém não possa ser reenviada mais tarde. Ligue tudo o que vem a seguir ao ramo true.

### Se escrever o seu próprio recetor

Em Node.js, calcule a assinatura sobre o corpo **em bruto**, não sobre um que tenha interpretado e voltado a converter em cadeia:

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

## 4. Enviar um teste

De volta ao Martha, sit, toque em Enviar teste. Envia um `ping`, e a linha por baixo mostra quando foi enviado pela última vez e como correu.

![Um teste enviado com êxito](shot:webhook-test)

O resultado é um destes:

- **Com êxito**: o recetor respondeu com um estado 2xx.
- **Respondeu 404** (ou outro número): o URL está errado, ou o workflow não está publicado.
- **Tempo esgotado**: sem resposta em 5 segundos.
- **Não foi possível ligar**: o URL não é acessível.

Cada notificação é enviada uma vez e nunca é repetida. Um redirecionamento conta como falha.

No n8n, abra Executions e veja a execução que acabou de chegar. Se Webhook, Crypto e If foram todos executados e o If seguiu o ramo true, a assinatura está certa.

![A execução no n8n, com a verificação da assinatura aprovada](/media/en/n8n-execution.jpg)

Com o nó Webhook em Immediately, o n8n responde assim que chega qualquer coisa, pelo que Com êxito no Martha, sit não significa que a assinatura tenha coincidido. Para o ver, consulte a execução no n8n.

## 5. Transformar numa mensagem para o LINE

Depois do ramo true do If, adicione um nó **Code** que transforma a notificação numa linha de texto. Um `ping` não tem nada a passar, por isso é ignorado:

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
  text = `Roster changes\n${lines.join('\n')}`;
} else {
  const verb = { created: 'added', updated: 'changed', deleted: 'deleted' }[body.action];
  const when = body.allDay ? body.start : body.start.slice(0, 16).replace('T', ' ');
  text = `Event ${verb}: ${body.title}\n${when}`;
}
return [{ json: { text } }];
```

![O nó Code a transformar uma alteração da escala em texto](/media/en/n8n-code.jpg)

Publicar num grupo do LINE passa por uma conta oficial do LINE e pela Messaging API (o LINE Notify terminou). No LINE Developers, crie um canal da Messaging API, obtenha o seu channel access token, adicione a conta oficial ao seu grupo e descubra o ID do grupo.

Por fim, adicione um nó **HTTP Request**:

- Method: `POST`
- URL: `https://api.line.me/v2/bot/message/push`
- Header: `Authorization` com o valor `Bearer <channel access token>`
- Body (JSON):

  ```
  {{ { to: '<group ID>', messages: [{ type: 'text', text: $json.text }] } }}
  ```

## 6. Substituir o segredo ou desligar

Se o segredo vazou, ou a pessoa que o tinha já não está, toque em Substituir o segredo. O antigo deixa de funcionar logo, por isso cole o novo na credencial Crypto do n8n, ou todas as notificações seguintes falharão a verificação.

![Substituir o segredo pede confirmação primeiro](shot:webhook-rotate)

Quando já não precisar dele, toque em Desligar. O URL e o segredo são eliminados, e terá de o configurar de novo para o usar.

## O que contém uma notificação

Cada notificação é um `POST` com um corpo JSON e estes cabeçalhos:

- `x-martha-event`: `ping`, `calendar.created`, `calendar.updated`, `calendar.deleted`, `roster.changed` ou `roster.weekly`
- `x-martha-delivery`: um ID desta notificação (um UUID)
- `x-martha-timestamp`: quando foi enviada, em segundos Unix
- `x-martha-signature`: `sha256=` e a assinatura

O corpo tem sempre `source` (sempre `martha`), `churchId`, `churchName` e `timeZone`. Tudo exceto um `ping` tem também `action`: `created`, `updated`, `deleted`, `changed` ou `weekly`.

### Calendário

```json
{
  "action": "created",
  "source": "martha",
  "churchId": "demo-church",
  "churchName": "Grace Community Church",
  "timeZone": "Asia/Taipei",
  "id": "evt_1",
  "title": "Christmas choir practice",
  "allDay": false,
  "start": "2026-12-19T19:30:00+08:00",
  "end": "2026-12-19T21:00:00+08:00",
  "location": "Fellowship Hall",
  "description": "",
  "link": null,
  "groups": [{ "key": "church", "name": "恩典之家" }],
  "actorUid": "u1",
  "actorName": "Grace Lin"
}
```

- Num evento com hora, `start` e `end` estão no fuso horário da igreja, com o desvio.
- Num evento de dia inteiro são `YYYY-MM-DD`, e `end` é o último dia, inclusive.
- `groups` indica a que o evento pertence: `key` é `church` (toda a igreja), `service:<id do culto>` ou `ministry:<id do ministério>`, e `name` é o nome. Os eventos de um grupo pequeno contam no seu culto. Se em «Quais eventos» marcar só alguns, só recebe avisos desses.
- Um evento eliminado é enviado como estava antes de ser eliminado.

### Escalas

```json
{
  "action": "changed",
  "source": "martha",
  "churchId": "demo-church",
  "churchName": "Grace Community Church",
  "timeZone": "Asia/Taipei",
  "count": 1,
  "imported": false,
  "more": 0,
  "changes": [
    {
      "date": "2026-12-20",
      "serviceId": "sunday",
      "serviceName": "Sunday Service",
      "eventId": null,
      "title": null,
      "duties": [{ "duty": "Piano", "added": ["Isaac Wang"], "removed": ["Grace Lin"] }],
      "actorUid": "u1",
      "actorName": "Grace Lin",
      "via": "swap"
    }
  ]
}
```

- `changes` vai do mais antigo para o mais recente, até 200 numa notificação. `more` é quantos ficaram de fora (`0` se nenhum), e `count` é o número total.
- Na escala de um evento, `serviceId` é `null`, e `eventId` e `title` são os desse evento.
- `via` diz como a alteração foi feita, por exemplo `app` (editado diretamente), `swap`, `claim` ou `import`.

### Escala semanal

```json
{
  "action": "weekly",
  "source": "martha",
  "churchId": "demo-church",
  "churchName": "Grace Community Church",
  "timeZone": "Asia/Taipei",
  "from": "2026-12-14",
  "to": "2026-12-20",
  "services": [
    {
      "date": "2026-12-16",
      "serviceId": "prayer",
      "serviceName": "Prayer Meeting",
      "noService": true,
      "noServiceReason": "Joint prayer",
      "events": [],
      "theme": null,
      "specialEvents": [],
      "duties": [{ "duty": "Piano", "people": [] }]
    },
    {
      "date": "2026-12-20",
      "serviceId": "sunday",
      "serviceName": "Sunday Service",
      "noService": false,
      "events": ["Thanksgiving Sunday", "Communion"],
      "theme": "Thanksgiving Sunday",
      "specialEvents": ["Communion"],
      "duties": [
        { "duty": "Host", "people": [{ "name": "Grace Lin", "uid": "u1" }] },
        { "duty": "Piano", "people": [] },
        {
          "duty": "Usher",
          "people": [{ "name": "Isaac Wang", "uid": null }, { "name": "Elaine Chen", "uid": "u3" }],
          "changed": true
        }
      ]
    }
  ],
  "calendar": [
    {
      "id": "evt_1",
      "title": "Christmas choir practice",
      "allDay": false,
      "start": "2026-12-19T19:30:00+08:00",
      "end": "2026-12-19T21:00:00+08:00",
      "location": "Fellowship Hall",
      "description": "",
      "link": null
    }
  ]
}
```

- Segue uma vez, no dia e à hora que definiu, no fuso horário da igreja. `from` é o dia em que é enviada e `to` é 6 dias depois.
- `services` está por ordem de data, com uma entrada por cada dia em que se reúne um culto selecionado. Se um culto não se realiza nesse dia, `noService` é `true`, com `noServiceReason` quando foi escrito um motivo.
- `theme` é o tema desse dia, ou `null` se não houver. `specialEvents` são as ocasiões desse dia. `events` lista ambos juntos, com o tema primeiro, para as integrações construídas sobre ele; para as novas use `theme` e `specialEvents`.
- Um `people` vazio significa por definir. `uid` é a conta do Martha, sit da pessoa; é `null` para colaboradores sem conta, pequenos grupos e nomes escritos à mão.
- `changed: true` significa que alguém dessa função foi substituído ou retirado desde a última vez que a escala do mês foi partilhada com Partilhar imagem. Se esse mês ainda não foi partilhado, não se marca nada.
- `undecided: true` significa que quem organiza escolheu deixar vazio de propósito (`people` está vazio).
- `calendar` lista os eventos do calendário nesses 7 dias, com os mesmos campos das alterações no calendário, menos `actorUid` e `actorName`.

## Perguntas

**A assinatura nunca coincide**

- O segredo foi substituído? Cole o novo no n8n.
- No seu próprio código, interpretou o corpo e voltou a convertê-lo em cadeia? Use o corpo em bruto.
- O relógio do servidor recetor está certo? Com mais de 5 minutos de diferença, a verificação da hora rejeita-o.

**O n8n não recebe nada**

- Está a usar o Production URL e o workflow está publicado?
- O interruptor correspondente está ligado? Os eventos editados diretamente no Google Calendar não são enviados.
- As alterações na escala demoram alguns minutos a seguir.

**As horas estão desfasadas algumas horas**

`start` e `end` já trazem o desvio (como `+08:00`) e estão no fuso horário da igreja. Se os converter com `new Date()` no n8n, acabam no fuso horário do servidor do n8n. Se só precisar da data e da hora, tire-as diretamente da cadeia, como faz o nó Code acima. O fuso horário da igreja está em `timeZone`.
