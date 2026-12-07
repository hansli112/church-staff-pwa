---
title: "Link della home: contenuti nuovi ogni giorno"
date: 2026-11-19
description: Metti un link in cima alla home di tutti. Tienilo fisso, oppure recupera ogni giorno da un URL il titolo, la descrizione e il link del giorno.
---

Gli admin possono mettere un link in cima alla home di tutti: la pagina per le offerte, il foglio degli avvisi, un devozionale quotidiano. Si trova in Impostazioni → Info sulla chiesa → Link della home.

## Un link fisso

Compila il titolo, una descrizione (facoltativa) e il link, poi tocca Salva.

## Contenuti nuovi ogni giorno

Se hai qualcosa di nuovo ogni giorno, come un devozionale quotidiano, compila l’URL dei contenuti. Martha, sit lo recupera una volta al giorno all’ora che imposti e sostituisce titolo, descrizione e link con quelli del giorno.

L’URL deve restituire un JSON come questo:

```json
{
  "date": "2026-11-19",
  "title": "Daily bread",
  "body": "May God’s word be your strength each day",
  "link": "https://example.org/daily/2026-11-19"
}
```

- Esattamente questi quattro campi: `date`, `title`, `body`, `link`.
- `date` è oggi nel fuso orario della chiesa, nel formato `YYYY-MM-DD`. Qualsiasi altro giorno conta come nessun contenuto per oggi.
- `title` non può essere vuoto e ne vengono mostrati fino a 30 caratteri; `body` può essere vuoto e ne vengono mostrati fino a 120.
- Sia `link` sia l’URL dei contenuti devono iniziare con `https://`.
- Il sito deve rispondere entro 15 secondi, con non più di 64 KB.

Se non si riesce a recuperarlo o non è in questo formato, la pagina ne spiega il motivo e puoi toccare Aggiorna ora.

Un URL così di solito lo crea chi usa n8n, Make o un proprio codice. Se in chiesa nessuno scrive codice, ti basta un link fisso.
