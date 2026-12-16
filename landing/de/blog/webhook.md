---
title: "Andere Systeme verbinden: Änderungen an eine LINE-Gruppe weitergeben"
date: 2026-11-30
description: Wenn sich der Kalender oder der Dienstplan ändert, schickt Martha, sit die Details an die URL deines Webhooks. Diese Anleitung empfängt sie in n8n, prüft die Signatur und postet sie in eine LINE-Gruppe.
---

Wenn sich der Kalender oder der Dienstplan ändert, kann Martha, sit schicken, was sich geändert hat, und zwar an eine URL. Empfange es mit einem Werkzeug wie n8n oder Make, dann kannst du es an eine LINE-Gruppe oder sonst wohin weitergeben.

Diese Anleitung nutzt n8n: eine URL einrichten, die Benachrichtigungen empfängt, prüfen, dass sie wirklich von Martha, sit kommen, und sie in eine LINE-Gruppe posten. Einrichten können das nur Admins.

## 1. Einen Webhook in n8n anlegen

Lege einen Workflow an und füge einen **Webhook**-Node hinzu:

- HTTP Method: `POST`
- Path: etwas, das du leicht erkennst, zum Beispiel `martha`
- Respond: `Immediately`

Wechsle oben auf den Tab Production URL und kopiere die URL.

![Der Webhook-Node von n8n mit ausgewähltem Tab Production URL](/media/en/n8n-webhook.jpg)

Die Test URL funktioniert nur, solange der Editor auf ein Testereignis wartet. Für den Alltag nimmst du die Production URL und veröffentlichst (aktivierst) den Workflow.

## 2. Die URL in Martha, sit eintragen

Geh zu Einstellungen → Infos zur Gemeinde. Ganz unten steht Andere Systeme verbinden.

![Andere Systeme verbinden in den Infos zur Gemeinde](shot:webhook-row)

Füge die URL ein, wähle, welche Änderungen gesendet werden sollen, und tippe auf Speichern.

- **Kalenderänderungen**: in Martha, sit hinzugefügte, bearbeitete oder gelöschte Termine. Änderungen, die direkt in Google Kalender gemacht werden, werden nicht gesendet.
- **Dienstplanänderungen**: Änderungen innerhalb weniger Minuten gehen zusammen raus, etwa alle 5 Minuten.
- **Wöchentlicher Dienstplan**: tippe darauf, um ihn einzuschalten, und wähle den Tag, die Uhrzeit und die Gottesdienste. Zu dieser Zeit sendet er die Dienstpläne der nächsten 7 Tage.

![Die eingetragene URL und beide Schalter an](shot:webhook-setup)

Die URL muss mit `https://` beginnen.

## 3. Prüfen, dass es von Martha, sit kommt

Jeder, der die URL kennt, kann etwas an sie schicken, deshalb ist jede Benachrichtigung signiert. Nach dem Speichern zeigt die Seite ein Signatur-Geheimnis. Tippe auf Anzeigen, um es zu sehen, und auf Kopieren, um es zu kopieren.

![Das Signatur-Geheimnis, mit Anzeigen und Kopieren](shot:webhook-secret)

So entsteht die Signatur: Verbinde den Header `x-martha-timestamp`, einen Punkt und den rohen Body; berechne davon ein HMAC-SHA256 mit dem Geheimnis; schreibe es hexadezimal und setze `sha256=` davor. Das ist der Wert des Headers `x-martha-signature`.

In n8n übernehmen zwei Nodes die Prüfung.

### Crypto-Node

Füge nach dem Webhook einen **Crypto**-Node hinzu. Lege beim ersten Mal eine Crypto-Zugangsdaten-Eintragung an und füge das Geheimnis bei Hmac Secret ein.

- Action: `Hmac`
- Type: `SHA256`
- Value:

  ```
  {{ $json.headers['x-martha-timestamp'] + '.' + JSON.stringify($json.body) }}
  ```

- Property Name: `expected`
- Encoding: `HEX`

![Die Einstellungen des Crypto-Nodes](/media/en/n8n-crypto.jpg)

Der Body, den Martha, sit schickt, ist selbst die Ausgabe von `JSON.stringify`. Wendest du `JSON.stringify` also auf das an, was n8n eingelesen hat, kommt genau derselbe String heraus.

### If-Node

Füge dann einen **If**-Node hinzu, bei dem beide Bedingungen gelten müssen (AND):

1. `{{ $json.expected }}` ist gleich `{{ $json.headers['x-martha-signature'].replace('sha256=', '') }}`
2. `{{ Math.abs($now.toSeconds() - Number($json.headers['x-martha-timestamp'])) }}` ist kleiner als `300`

![Die zwei Bedingungen des If-Nodes](/media/en/n8n-if.jpg)

Die zweite Bedingung weist alles ab, was älter als 5 Minuten ist, damit eine mitgeschnittene Benachrichtigung nicht später erneut abgespielt werden kann. Verbinde alles, was danach kommt, mit dem true-Zweig.

### Wenn du einen eigenen Empfänger schreibst

Berechne die Signatur in Node.js über den **rohen** Body, nicht über einen, den du eingelesen und wieder in einen String umgewandelt hast:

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

## 4. Einen Test senden

Tippe zurück in Martha, sit auf Test senden. Das sendet einen `ping`, und die Zeile darunter zeigt, wann zuletzt gesendet wurde und wie es lief.

![Ein erfolgreich gesendeter Test](shot:webhook-test)

Das Ergebnis ist eines von diesen:

- **Erfolgreich**: Der Empfänger hat mit einem 2xx-Status geantwortet.
- **Antwort 404** (oder eine andere Zahl): Die URL ist falsch, oder der Workflow ist nicht veröffentlicht.
- **Zeitüberschreitung**: Innerhalb von 5 Sekunden kam keine Antwort.
- **Verbindung fehlgeschlagen**: Die URL ist nicht erreichbar.

Jede Benachrichtigung wird einmal gesendet und nie wiederholt. Eine Weiterleitung zählt als Fehler.

Öffne in n8n die Executions und sieh dir den Durchlauf an, der gerade hereingekommen ist. Wenn Webhook, Crypto und If alle gelaufen sind und If den true-Zweig genommen hat, stimmt die Signatur.

![Die Ausführung in n8n, mit bestandener Signaturprüfung](/media/en/n8n-execution.jpg)

Ist der Webhook-Node auf Immediately gestellt, antwortet n8n, sobald irgendetwas ankommt. Erfolgreich in Martha, sit heißt also nicht, dass die Signatur gestimmt hat. Um das zu sehen, sieh dir die Ausführung in n8n an.

## 5. Eine Nachricht für LINE daraus machen

Füge nach dem true-Zweig von If einen **Code**-Node hinzu, der aus der Benachrichtigung eine Textzeile macht. Ein `ping` hat nichts weiterzugeben und wird übersprungen:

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

![Der Code-Node, der eine Dienstplanänderung in Text verwandelt](/media/en/n8n-code.jpg)

Das Posten in eine LINE-Gruppe läuft über ein LINE Official Account und die Messaging API (LINE Notify wurde eingestellt). Lege in LINE Developers einen Messaging-API-Kanal an, hole dir sein Channel Access Token, füge das Official Account deiner Gruppe hinzu und finde die ID der Gruppe heraus.

Füge zum Schluss einen **HTTP Request**-Node hinzu:

- Method: `POST`
- URL: `https://api.line.me/v2/bot/message/push`
- Header: `Authorization` gesetzt auf `Bearer <channel access token>`
- Body (JSON):

  ```
  {{ { to: '<group ID>', messages: [{ type: 'text', text: $json.text }] } }}
  ```

## 6. Das Geheimnis ersetzen oder trennen

Wenn das Geheimnis abgeflossen ist oder die Person, die es hatte, nicht mehr dabei ist, tippe auf Geheimnis ersetzen. Das alte funktioniert sofort nicht mehr, füge das neue also in die Crypto-Zugangsdaten in n8n ein, sonst besteht jede weitere Benachrichtigung die Prüfung nicht.

![Beim Ersetzen des Geheimnisses wird vorher nachgefragt](shot:webhook-rotate)

Wenn du es nicht mehr brauchst, tippe auf Trennen. Die URL und das Geheimnis werden gelöscht, und zum erneuten Nutzen musst du alles neu einrichten.

## Was eine Benachrichtigung enthält

Jede Benachrichtigung ist ein `POST` mit einem JSON-Body und diesen Headern:

- `x-martha-event`: `ping`, `calendar.created`, `calendar.updated`, `calendar.deleted`, `roster.changed` oder `roster.weekly`
- `x-martha-delivery`: eine ID für diese Benachrichtigung (eine UUID)
- `x-martha-timestamp`: wann sie gesendet wurde, in Unix-Sekunden
- `x-martha-signature`: `sha256=` und die Signatur

Der Body hat immer `source` (immer `martha`), `churchId`, `churchName` und `timeZone`. Alles außer einem `ping` hat außerdem `action`: `created`, `updated`, `deleted`, `changed` oder `weekly`.

### Kalender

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

- Bei einem Termin mit Uhrzeit stehen `start` und `end` in der Zeitzone der Gemeinde, mit Offset.
- Bei einem ganztägigen Termin sind sie `YYYY-MM-DD`, und `end` ist der letzte Tag, einschließlich.
- `groups` sagt, wozu der Termin gehört: `key` ist `church` (ganze Gemeinde), `service:<Gottesdienst-ID>` oder `ministry:<Dienstbereich-ID>`, `name` ist der Name. Die Termine einer Kleingruppe zählen zu ihrem Gottesdienst. Sind unter „Welche Termine“ nur einige angehakt, kommen nur dafür Benachrichtigungen.
- Ein gelöschter Termin wird so gesendet, wie er vor dem Löschen war.

### Dienstpläne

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

- `changes` läuft vom ältesten zum neuesten, bis zu 200 in einer Benachrichtigung. `more` ist, wie viele weggelassen wurden (`0`, wenn keine), und `count` ist die Gesamtzahl.
- Beim Dienstplan eines Termins ist `serviceId` gleich `null`, und `eventId` und `title` gehören zu diesem Termin.
- `via` sagt, wie die Änderung gemacht wurde, etwa `app` (direkt bearbeitet), `swap`, `claim` oder `import`.

### Wöchentlicher Dienstplan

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

- Er geht einmal raus, an dem Tag und zu der Uhrzeit, die du eingestellt hast, in der Zeitzone der Gemeinde. `from` ist der Tag, an dem er gesendet wird, und `to` liegt 6 Tage später.
- `services` ist nach Datum geordnet, mit einem Eintrag für jeden Tag, an dem ein angehakter Gottesdienst stattfindet. Findet ein Gottesdienst an dem Tag nicht statt, ist `noService` gleich `true`, mit `noServiceReason`, wenn ein Grund eingetragen wurde.
- `theme` ist das Thema des Tages oder `null`, wenn es keins gibt. `specialEvents` sind die Anlässe des Tages. `events` listet beides zusammen auf, das Thema zuerst, für Integrationen, die darauf aufbauen; nimm für neue `theme` und `specialEvents`.
- Ein leeres `people` heißt offen. `uid` ist das Martha, sit-Konto der Person; bei Mitarbeitenden ohne Konto, Kleingruppen und eingetippten Namen ist es `null`.
- `changed: true` heißt, dass seit dem letzten Teilen des Dienstplans dieses Monats mit Als Bild teilen jemand in diesem Dienst ersetzt oder herausgenommen wurde. Wurde der Monat noch nicht geteilt, wird nichts markiert.
- `undecided: true` heißt, dass die Person, die einteilt, bewusst leer gelassen hat (`people` ist leer).
- `calendar` listet die Termine des Kalenders in diesen 7 Tagen auf, mit denselben Feldern wie die Kalenderänderungen, ohne `actorUid` und `actorName`.

## Fragen

**Die Signatur stimmt nie**

- Wurde das Geheimnis ersetzt? Füge das neue in n8n ein.
- Hast du in deinem eigenen Code den Body eingelesen und wieder in einen String umgewandelt? Nimm den rohen Body.
- Geht die Uhr des empfangenden Servers richtig? Bei mehr als 5 Minuten Abweichung weist die Zeitprüfung ab.

**n8n empfängt nichts**

- Nutzt du die Production URL, und ist der Workflow veröffentlicht?
- Ist der passende Schalter an? Direkt in Google Kalender bearbeitete Termine werden nicht gesendet.
- Dienstplanänderungen brauchen ein paar Minuten, bis sie rausgehen.

**Die Zeiten sind um ein paar Stunden verschoben**

`start` und `end` tragen den Offset (wie `+08:00`) schon in sich und stehen in der Zeitzone der Gemeinde. Wenn du sie in n8n mit `new Date()` umwandelst, landen sie in der Zeitzone des n8n-Servers. Brauchst du nur das Datum und die Uhrzeit, nimm sie direkt aus dem String, wie es der Code-Node oben macht. Die Zeitzone der Gemeinde steht in `timeZone`.
