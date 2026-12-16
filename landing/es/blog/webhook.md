---
title: "Conectar otros sistemas: pasar los cambios a un grupo de LINE"
date: 2026-11-30
description: Cuando cambia el calendario o la programación, Martha, sit envía los detalles a la URL de tu webhook. Esta guía los recibe en n8n, comprueba la firma y los publica en un grupo de LINE.
---

Cuando cambia el calendario o la programación, Martha, sit puede enviar lo que cambió a una URL. Recíbelo con una herramienta como n8n o Make y podrás pasarlo a un grupo de LINE o a cualquier otro sitio.

Esta guía usa n8n: crear una URL que reciba las notificaciones, comprobar que de verdad vienen de Martha, sit y publicarlas en un grupo de LINE. Solo los administradores pueden configurarlo.

## 1. Crear un webhook en n8n

Crea un workflow y añade un nodo **Webhook**:

- HTTP Method: `POST`
- Path: algo fácil de reconocer, como `martha`
- Respond: `Immediately`

Cambia arriba a la pestaña Production URL y copia la URL.

![El nodo Webhook de n8n con la pestaña Production URL seleccionada](/media/en/n8n-webhook.jpg)

La Test URL solo funciona mientras el editor está esperando un evento de prueba. Para el uso diario, toma la Production URL y publica (activa) el workflow.

## 2. Añadir la URL en Martha, sit

Ve a Configuración → Información de la iglesia. Conectar otros sistemas está al final.

![Conectar otros sistemas en Información de la iglesia](shot:webhook-row)

Pega la URL, elige qué cambios enviar y toca Guardar.

- **Cambios en el calendario**: eventos añadidos, editados o eliminados en Martha, sit. Los cambios hechos directamente en Google Calendar no se envían.
- **Cambios en la programación**: los cambios hechos en unos pocos minutos salen juntos, más o menos cada 5 minutos.
- **Programación semanal**: tócala para activarla y elige el día, la hora y los cultos. A esa hora envía las programaciones de los 7 días siguientes.

![La URL rellenada y los dos interruptores activados](shot:webhook-setup)

La URL tiene que empezar por `https://`.

## 3. Comprobar que viene de Martha, sit

Cualquiera que conozca la URL puede enviarle cosas, así que cada notificación va firmada. Cuando guardes, la página muestra un secreto de firma. Toca Mostrar para verlo y Copiar para copiarlo.

![El secreto de firma, con Mostrar y Copiar](shot:webhook-secret)

Así se hace la firma: une el encabezado `x-martha-timestamp`, un punto y el cuerpo sin procesar; calcula un HMAC-SHA256 de eso con el secreto; escríbelo en hexadecimal y ponle `sha256=` delante. Ese es el valor del encabezado `x-martha-signature`.

En n8n, la comprobación la hacen dos nodos.

### Nodo Crypto

Añade un nodo **Crypto** después del Webhook. La primera vez, crea una credencial Crypto y pega el secreto en Hmac Secret.

- Action: `Hmac`
- Type: `SHA256`
- Value:

  ```
  {{ $json.headers['x-martha-timestamp'] + '.' + JSON.stringify($json.body) }}
  ```

- Property Name: `expected`
- Encoding: `HEX`

![Los ajustes del nodo Crypto](/media/en/n8n-crypto.jpg)

El cuerpo que envía Martha, sit es en sí mismo la salida de `JSON.stringify`, así que aplicar `JSON.stringify` a lo que n8n ha interpretado devuelve exactamente la misma cadena.

### Nodo If

Después añade un nodo **If** en el que se deben cumplir las dos condiciones (AND):

1. `{{ $json.expected }}` es igual a `{{ $json.headers['x-martha-signature'].replace('sha256=', '') }}`
2. `{{ Math.abs($now.toSeconds() - Number($json.headers['x-martha-timestamp'])) }}` es menor que `300`

![Las dos condiciones del nodo If](/media/en/n8n-if.jpg)

La segunda condición rechaza todo lo que tenga más de 5 minutos, de modo que una notificación grabada por alguien no se pueda reenviar más tarde. Conecta todo lo que venga después a la rama true.

### Si escribes tu propio receptor

En Node.js, calcula la firma sobre el cuerpo **sin procesar**, no sobre uno que hayas interpretado y vuelto a convertir en cadena:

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

## 4. Enviar una prueba

De vuelta en Martha, sit, toca Enviar prueba. Envía un `ping`, y la línea de debajo muestra cuándo se envió por última vez y cómo fue.

![Una prueba enviada con éxito](shot:webhook-test)

El resultado es uno de estos:

- **Correcto**: el receptor respondió con un estado 2xx.
- **Respondió 404** (u otro número): la URL es incorrecta, o el workflow no está publicado.
- **Se agotó el tiempo**: no hubo respuesta en 5 segundos.
- **No se pudo conectar**: no se puede acceder a la URL.

Cada notificación se envía una vez y nunca se reintenta. Una redirección cuenta como fallo.

En n8n, abre Executions y mira la ejecución que acaba de entrar. Si Webhook, Crypto e If se ejecutaron y If tomó la rama true, la firma es correcta.

![La ejecución en n8n, con la comprobación de la firma superada](/media/en/n8n-execution.jpg)

Con el nodo Webhook en Immediately, n8n responde en cuanto llega cualquier cosa, así que Correcto en Martha, sit no significa que la firma coincidiera. Para verlo, mira la ejecución en n8n.

## 5. Convertirlo en un mensaje para LINE

Después de la rama true de If, añade un nodo **Code** que convierta la notificación en una línea de texto. Un `ping` no tiene nada que pasar, así que se omite:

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

![El nodo Code convirtiendo un cambio de programación en texto](/media/en/n8n-code.jpg)

Publicar en un grupo de LINE pasa por una cuenta oficial de LINE y la Messaging API (LINE Notify ha cerrado). En LINE Developers, crea un canal de Messaging API, consigue su channel access token, añade la cuenta oficial a tu grupo y averigua el ID del grupo.

Por último, añade un nodo **HTTP Request**:

- Method: `POST`
- URL: `https://api.line.me/v2/bot/message/push`
- Header: `Authorization` con el valor `Bearer <channel access token>`
- Body (JSON):

  ```
  {{ { to: '<group ID>', messages: [{ type: 'text', text: $json.text }] } }}
  ```

## 6. Cambiar el secreto o desconectar

Si el secreto se ha filtrado, o la persona que lo tenía ya no está, toca Cambiar el secreto. El anterior deja de funcionar enseguida, así que pega el nuevo en la credencial Crypto de n8n, o todas las notificaciones siguientes fallarán la comprobación.

![Cambiar el secreto pide confirmación antes](shot:webhook-rotate)

Cuando ya no lo necesites, toca Desconectar. La URL y el secreto se eliminan, y tendrás que configurarlo de nuevo para usarlo.

## Qué contiene una notificación

Cada notificación es un `POST` con un cuerpo JSON y estos encabezados:

- `x-martha-event`: `ping`, `calendar.created`, `calendar.updated`, `calendar.deleted`, `roster.changed` o `roster.weekly`
- `x-martha-delivery`: un ID de esta notificación (un UUID)
- `x-martha-timestamp`: cuándo se envió, en segundos Unix
- `x-martha-signature`: `sha256=` y la firma

El cuerpo siempre tiene `source` (siempre `martha`), `churchId`, `churchName` y `timeZone`. Todo salvo un `ping` tiene además `action`: `created`, `updated`, `deleted`, `changed` o `weekly`.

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

- En un evento con hora, `start` y `end` están en la zona horaria de la iglesia, con el desfase.
- En un evento de todo el día son `YYYY-MM-DD`, y `end` es el último día, incluido.
- `groups` indica a qué pertenece el evento: `key` es `church` (toda la iglesia), `service:<id del culto>` o `ministry:<id del ministerio>`, y `name` es su nombre. Los eventos de un grupo pequeño cuentan en su culto. Si en «Qué eventos» solo marcas algunos, solo recibes avisos de esos.
- Un evento eliminado se envía tal como estaba antes de eliminarlo.

### Programaciones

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

- `changes` va del más antiguo al más reciente, hasta 200 en una notificación. `more` es cuántos se dejaron fuera (`0` si ninguno), y `count` es el número total.
- En la programación de un evento, `serviceId` es `null`, y `eventId` y `title` son los de ese evento.
- `via` dice cómo se hizo el cambio, como `app` (editado directamente), `swap`, `claim` o `import`.

### Programación semanal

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

- Se envía una vez, el día y a la hora que configuraste, en la zona horaria de la iglesia. `from` es el día en que se envía y `to` es 6 días después.
- `services` va en orden de fecha, con una entrada por cada día en que se reúne un culto marcado. Si un culto no se celebra ese día, `noService` es `true`, con `noServiceReason` cuando se escribió un motivo.
- `theme` es el tema de ese día, o `null` si no hay. `specialEvents` son las ocasiones de ese día. `events` enumera ambos juntos, con el tema primero, para las integraciones construidas sobre él; para las nuevas usa `theme` y `specialEvents`.
- Un `people` vacío significa pendiente. `uid` es la cuenta de Martha, sit de la persona; es `null` para las personas del equipo sin cuenta, los grupos pequeños y los nombres escritos a mano.
- `changed: true` significa que alguien de esa función fue sustituido o retirado desde la última vez que se compartió la programación del mes con Compartir imagen. Si ese mes aún no se ha compartido, no se marca nada.
- `undecided: true` significa que quien organiza eligió dejarlo vacío a propósito (`people` está vacío).
- `calendar` enumera los eventos del calendario en esos 7 días, con los mismos campos que los cambios en el calendario, menos `actorUid` y `actorName`.

## Preguntas

**La firma nunca coincide**

- ¿Se cambió el secreto? Pega el nuevo en n8n.
- En tu propio código, ¿interpretaste el cuerpo y lo volviste a convertir en cadena? Usa el cuerpo sin procesar.
- ¿Está bien el reloj del servidor receptor? Con más de 5 minutos de diferencia, la comprobación de la hora lo rechaza.

**n8n no recibe nada**

- ¿Estás usando la Production URL y está publicado el workflow?
- ¿Está activado el interruptor correspondiente? Los eventos editados directamente en Google Calendar no se envían.
- Los cambios en la programación tardan unos minutos en salir.

**Las horas se desfasan unas horas**

`start` y `end` ya llevan el desfase (como `+08:00`) y están en la zona horaria de la iglesia. Si los conviertes con `new Date()` en n8n, acaban en la zona horaria del servidor de n8n. Si solo necesitas la fecha y la hora, tómalas directamente de la cadena, como hace el nodo Code de arriba. La zona horaria de la iglesia está en `timeZone`.
