---
title: "Collega altri sistemi: inoltra le modifiche a un gruppo LINE"
date: 2026-11-30
description: Quando il calendario o i turni cambiano, Martha, sit invia i dettagli all’URL del tuo webhook. Questa guida li riceve in n8n, controlla la firma e li pubblica in un gruppo LINE.
---

Quando il calendario o i turni cambiano, Martha, sit può inviare ciò che è cambiato a un URL. Ricevilo con uno strumento come n8n o Make e puoi inoltrarlo a un gruppo LINE o ovunque tu voglia.

Questa guida usa n8n: crea un URL che riceve le notifiche, controlla che arrivino davvero da Martha, sit e le pubblica in un gruppo LINE. Solo gli admin possono configurarlo.

## 1. Crea un webhook in n8n

Crea un workflow e aggiungi un nodo **Webhook**:

- HTTP Method: `POST`
- Path: qualcosa di facile da riconoscere, come `martha`
- Respond: `Immediately`

Passa alla scheda Production URL in alto e copia l’URL.

![Il nodo Webhook di n8n con la scheda Production URL selezionata](/media/en/n8n-webhook.jpg)

Il Test URL funziona solo mentre l’editor è in attesa di un evento di prova. Per l’uso di ogni giorno, prendi il Production URL e pubblica (attiva) il workflow.

## 2. Aggiungi l’URL in Martha, sit

Vai su Impostazioni → Info sulla chiesa. In fondo c’è Collega altri sistemi.

![Collega altri sistemi in Info sulla chiesa](shot:webhook-row)

Incolla l’URL, scegli quali modifiche inviare e tocca Salva.

- **Modifiche al calendario**: eventi aggiunti, modificati o eliminati in Martha, sit. Le modifiche fatte direttamente in Google Calendar non vengono inviate.
- **Modifiche ai turni**: le modifiche fatte nel giro di pochi minuti partono insieme, circa ogni 5 minuti.
- **Turni settimanali**: toccalo per attivarlo e scegli il giorno, l’ora e i culti. A quell’ora invia i turni dei 7 giorni successivi.

![L’URL inserito e i due interruttori attivi](shot:webhook-setup)

L’URL deve iniziare con `https://`.

## 3. Controlla che arrivi da Martha, sit

Chiunque conosca l’URL può inviargli dei dati, quindi ogni notifica è firmata. Dopo aver salvato, la pagina mostra un segreto di firma. Tocca Mostra per vederlo e Copia per copiarlo.

![Il segreto di firma, con Mostra e Copia](shot:webhook-secret)

Ecco come si crea la firma: unisci l’header `x-martha-timestamp`, un punto e il corpo grezzo; calcola un HMAC-SHA256 di questo con il segreto; scrivilo in esadecimale e metti `sha256=` davanti. È il valore dell’header `x-martha-signature`.

In n8n il controllo si fa con due nodi.

### Nodo Crypto

Aggiungi un nodo **Crypto** dopo il Webhook. La prima volta crea una credenziale Crypto e incolla il segreto in Hmac Secret.

- Action: `Hmac`
- Type: `SHA256`
- Value:

  ```
  {{ $json.headers['x-martha-timestamp'] + '.' + JSON.stringify($json.body) }}
  ```

- Property Name: `expected`
- Encoding: `HEX`

![Le impostazioni del nodo Crypto](/media/en/n8n-crypto.jpg)

Il corpo che invia Martha, sit è esso stesso l’output di `JSON.stringify`, quindi applicare `JSON.stringify` a ciò che n8n ha letto restituisce esattamente la stessa stringa.

### Nodo If

Poi aggiungi un nodo **If** in cui devono valere entrambe le condizioni (AND):

1. `{{ $json.expected }}` è uguale a `{{ $json.headers['x-martha-signature'].replace('sha256=', '') }}`
2. `{{ Math.abs($now.toSeconds() - Number($json.headers['x-martha-timestamp'])) }}` è minore di `300`

![Le due condizioni del nodo If](/media/en/n8n-if.jpg)

La seconda condizione rifiuta tutto ciò che ha più di 5 minuti, così una notifica registrata da qualcuno non può essere riproposta più tardi. Collega tutto ciò che viene dopo al ramo true.

### Se scrivi un ricevitore tuo

In Node.js calcola la firma sul corpo **grezzo**, non su uno che hai letto e riconvertito in stringa:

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

## 4. Invia un test

Di nuovo in Martha, sit, tocca Invia un test. Invia un `ping`, e la riga sotto mostra quando è stato inviato l’ultima volta e com’è andata.

![Un test inviato con successo](shot:webhook-test)

Il risultato è uno di questi:

- **Riuscito**: il ricevitore ha risposto con uno stato 2xx.
- **Risposta 404** (o un altro numero): l’URL è sbagliato, oppure il workflow non è pubblicato.
- **Tempo scaduto**: nessuna risposta entro 5 secondi.
- **Connessione non riuscita**: l’URL non è raggiungibile.

Ogni notifica viene inviata una sola volta e non viene mai riprovata. Un reindirizzamento conta come un errore.

In n8n apri Executions e guarda l’esecuzione appena arrivata. Se Webhook, Crypto e If sono stati eseguiti tutti e If ha preso il ramo true, la firma è valida.

![L’esecuzione in n8n, con il controllo della firma superato](/media/en/n8n-execution.jpg)

Con il nodo Webhook impostato su Immediately, n8n risponde appena arriva qualcosa, quindi Riuscito in Martha, sit non significa che la firma fosse corretta. Per verificarlo, controlla l’esecuzione in n8n.

## 5. Trasformalo in un messaggio per LINE

Dopo il ramo true di If aggiungi un nodo **Code** che trasforma la notifica in una riga di testo. Un `ping` non ha nulla da inoltrare, quindi viene saltato:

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

![Il nodo Code che trasforma una modifica ai turni in testo](/media/en/n8n-code.jpg)

Per pubblicare in un gruppo LINE serve un account ufficiale LINE e la Messaging API (LINE Notify ha chiuso). In LINE Developers crea un canale Messaging API, ottieni il suo channel access token, aggiungi l’account ufficiale al tuo gruppo e trova l’ID del gruppo.

Infine aggiungi un nodo **HTTP Request**:

- Method: `POST`
- URL: `https://api.line.me/v2/bot/message/push`
- Header: `Authorization` impostato su `Bearer <channel access token>`
- Body (JSON):

  ```
  {{ { to: '<group ID>', messages: [{ type: 'text', text: $json.text }] } }}
  ```

## 6. Sostituisci il segreto o scollega

Se il segreto è trapelato, o la persona che lo aveva se n’è andata, tocca Sostituisci il segreto. Quello vecchio smette di funzionare subito, quindi incolla il nuovo nella credenziale Crypto di n8n, altrimenti ogni notifica successiva non supererà il controllo.

![Sostituire il segreto chiede prima conferma](shot:webhook-rotate)

Quando non ti serve più, tocca Scollega. L’URL e il segreto vengono eliminati e per usarlo di nuovo dovrai configurarlo da capo.

## Cosa contiene una notifica

Ogni notifica è un `POST` con un corpo JSON e questi header:

- `x-martha-event`: `ping`, `calendar.created`, `calendar.updated`, `calendar.deleted`, `roster.changed` o `roster.weekly`
- `x-martha-delivery`: un ID per questa notifica (un UUID)
- `x-martha-timestamp`: quando è stata inviata, in secondi Unix
- `x-martha-signature`: `sha256=` e la firma

Il corpo ha sempre `source` (sempre `martha`), `churchId`, `churchName` e `timeZone`. Tutto tranne un `ping` ha anche `action`: `created`, `updated`, `deleted`, `changed` o `weekly`.

### Calendario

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

- Per un evento con orario, `start` e `end` sono nel fuso orario della chiesa, con l’offset.
- Per un evento di un’intera giornata sono `YYYY-MM-DD`, e `end` è l’ultimo giorno, incluso.
- `groups` dice a cosa appartiene l’evento: `key` è `church` (tutta la chiesa), `service:<id del culto>` o `ministry:<id del ministero>`, e `name` è il nome. Gli eventi di un piccolo gruppo contano sotto il suo culto. Se in «Quali eventi» ne spunti solo alcuni, ricevi avvisi solo per quelli.
- Un evento eliminato viene inviato com’era prima di essere eliminato.

### Turni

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

- `changes` va dal più vecchio al più recente, fino a 200 in una notifica. `more` è quanti ne sono stati lasciati fuori (`0` se nessuno), e `count` è il numero totale.
- Per i turni di un evento, `serviceId` è `null`, e `eventId` e `title` sono quelli di quell’evento.
- `via` dice come è stata fatta la modifica, per esempio `app` (modificato direttamente), `swap`, `claim` o `import`.

### Turni settimanali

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

- Parte una volta, nel giorno e all’ora che hai impostato, nel fuso orario della chiesa. `from` è il giorno in cui viene inviato e `to` è 6 giorni dopo.
- `services` è in ordine di data, con una voce per ogni giorno in cui si riunisce un culto selezionato. Se un culto non si tiene quel giorno, `noService` è `true`, con `noServiceReason` quando è stato scritto un motivo.
- `theme` è il tema di quel giorno, o `null` se non c’è. `specialEvents` sono le occasioni di quel giorno. `events` elenca entrambi insieme, con il tema per primo, per le integrazioni costruite su di esso; per le nuove usa `theme` e `specialEvents`.
- Un `people` vuoto significa da definire. `uid` è l’account Martha, sit della persona; è `null` per i membri del team senza account, i piccoli gruppi e i nomi scritti a mano.
- `changed: true` significa che qualcuno in quel ruolo è stato sostituito o tolto da quando i turni del mese sono stati condivisi l’ultima volta con Condividi come immagine. Se quel mese non è ancora stato condiviso, non viene segnato nulla.
- `undecided: true` significa che chi organizza i turni ha scelto di lasciare vuoto di proposito (`people` è vuoto).
- `calendar` elenca gli eventi del calendario in quei 7 giorni, con gli stessi campi delle modifiche al calendario, meno `actorUid` e `actorName`.

## Domande

**La firma non corrisponde mai**

- Il segreto è stato sostituito? Incolla quello nuovo in n8n.
- Nel tuo codice hai letto il corpo e lo hai riconvertito in stringa? Usa il corpo grezzo.
- L’orologio del server che riceve è corretto? Con più di 5 minuti di scarto il controllo dell’ora rifiuta la notifica.

**n8n non riceve nulla**

- Stai usando il Production URL e il workflow è pubblicato?
- L’interruttore corrispondente è attivo? Gli eventi modificati direttamente in Google Calendar non vengono inviati.
- Le modifiche ai turni impiegano qualche minuto a partire.

**Gli orari sono sfasati di qualche ora**

`start` e `end` portano già l’offset (come `+08:00`) e sono nel fuso orario della chiesa. Se li converti con `new Date()` in n8n, finiscono nel fuso orario del server di n8n. Se ti servono solo la data e l’ora, prendile direttamente dalla stringa, come fa il nodo Code qui sopra. Il fuso orario della chiesa è in `timeZone`.
