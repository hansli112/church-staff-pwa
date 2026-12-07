---
title: "Enlace de la página de inicio: contenido nuevo cada día"
date: 2026-11-19
description: Pon un enlace arriba en la página de inicio de todos. Déjalo fijo, o recoge cada día de una URL el título, la descripción y el enlace del día.
---

Los administradores pueden poner un enlace arriba en la página de inicio de todos: la página de ofrendas, el boletín, una devoción diaria. Está en Configuración → Información de la iglesia → Enlace de la página de inicio.

## Un enlace fijo

Rellena el título, una descripción (opcional) y el enlace, y toca Guardar.

## Contenido nuevo cada día

Si tienes algo nuevo cada día, como una devoción diaria, rellena la URL del contenido. Martha, sit la recoge una vez al día a la hora que fijes y sustituye el título, la descripción y el enlace por los de ese día.

La URL tiene que devolver un JSON como este:

```json
{
  "date": "2026-11-19",
  "title": "Daily bread",
  "body": "May God’s word be your strength each day",
  "link": "https://example.org/daily/2026-11-19"
}
```

- Exactamente estos cuatro campos: `date`, `title`, `body`, `link`.
- `date` es hoy en la zona horaria de la iglesia, como `YYYY-MM-DD`. Cualquier otro día cuenta como que todavía no hay contenido para hoy.
- `title` no puede estar vacío y se muestra hasta 30 caracteres; `body` puede estar vacío y se muestra hasta 120.
- `link` y la URL del contenido necesitan `https://`.
- El sitio tiene que responder en 15 segundos, con no más de 64 KB.

Si no se puede recoger o no tiene este formato, la página dice por qué y puedes tocar Actualizar ahora.

Una URL así suele hacerla alguien con n8n, Make o código propio. Si nadie en la iglesia programa, te basta con un enlace fijo.
