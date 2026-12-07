---
title: "Link der Startseite: jeden Tag neuer Inhalt"
date: 2026-11-19
description: Setze einen Link ganz oben auf die Startseite aller. Lass ihn fest, oder hol jeden Tag Titel, Beschreibung und Link des Tages von einer URL.
---

Admins können einen Link ganz oben auf die Startseite aller setzen: die Seite für Spenden, den Gemeindebrief, eine tägliche Andacht. Du findest ihn unter Einstellungen → Infos zur Gemeinde → Link der Startseite.

## Ein fester Link

Fülle Titel, Beschreibung (optional) und Link aus und tippe dann auf Speichern.

## Jeden Tag neuer Inhalt

Wenn du jeden Tag etwas Neues hast, etwa eine tägliche Andacht, trage die Inhalts-URL ein. Martha, sit holt sie einmal am Tag zu der Zeit, die du festlegst, und ersetzt Titel, Beschreibung und Link durch die des Tages.

Die URL muss JSON wie dieses liefern:

```json
{
  "date": "2026-11-19",
  "title": "Daily bread",
  "body": "May God’s word be your strength each day",
  "link": "https://example.org/daily/2026-11-19"
}
```

- Genau diese vier Felder: `date`, `title`, `body`, `link`.
- `date` ist heute in der Zeitzone der Gemeinde, als `YYYY-MM-DD`. Jeder andere Tag gilt als noch kein Inhalt für heute.
- `title` darf nicht leer sein und wird bis zu 30 Zeichen lang angezeigt; `body` darf leer sein und wird bis zu 120 Zeichen lang angezeigt.
- `link` und die Inhalts-URL brauchen beide `https://`.
- Die Seite muss innerhalb von 15 Sekunden antworten, mit höchstens 64 KB.

Wenn sie sich nicht abrufen lässt oder nicht in diesem Format vorliegt, nennt die Seite den Grund, und du kannst auf Jetzt aktualisieren tippen.

So eine URL baut meist jemand mit n8n, Make oder eigenem Code. Wenn in der Gemeinde niemand programmiert, reicht dir ein fester Link.
