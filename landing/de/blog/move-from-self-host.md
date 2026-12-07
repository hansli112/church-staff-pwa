---
title: Vom selbst gehosteten church-staff-pwa zu Martha, sit umziehen
date: 2026-11-10
description: Das selbst gehostete church-staff-pwa wird nicht mehr aktualisiert. Zieh deine Mitarbeitenden, Dienstpläne und Gottesdienste in etwa zehn Minuten zu Martha, sit um.
---

Das selbst gehostete church-staff-pwa wird nicht mehr aktualisiert. Martha, sit ist dieselbe Dienstplan-App, nur für dich gehostet: Du musst dich nicht um Firebase oder Cloudflare kümmern, und es gibt Apps fürs Handy. Diese Anleitung ist für die Admin-Person, die die Website deiner Gemeinde eingerichtet hat, und dauert etwa zehn Minuten.

Der Umzug liest nur die Daten deiner alten Website. Dort wird nichts verändert oder gelöscht, alle können die alte Website also weiter nutzen, bis du fertig bist.

Nimm einen Computer. Die Umzugsdatei wird auf deinem Computer erstellt und heruntergeladen, deshalb lädst du sie am einfachsten von demselben aus hoch.

## Was mitkommt

- Namen, E-Mail-Adressen, Berechtigungen, Gottesdienste und Kleingruppen der Mitarbeitenden
- Alle Dienstpläne, Anlässe und die Reihenfolge der Mitarbeitenden
- Gottesdienste, Dienste und deine üblichen Anlässe

Passwörter, Push-Benachrichtigungen, LINE-Benachrichtigungen, die tägliche Andacht und die Kalenderverbindung kommen nicht mit. Mitarbeitende, die sich mit derselben E-Mail-Adresse bei Martha, sit anmelden, bekommen ihre eigenen Daten zurück. Verbinde deinen Kalender nach dem Umzug erneut.

## 1. Die Umzugsdatei erstellen

Melde dich mit dem Google-Konto an, mit dem deine Website eingerichtet wurde, und [öffne Cloud Shell](https://shell.cloud.google.com/cloudshell/editor?cloudshell_git_repo=https%3A%2F%2Fgithub.com%2Fhansli112%2Fchurch-staff-pwa&cloudshell_git_branch=selfhost&cloudshell_workspace=.&cloudshell_tutorial=docs%2Fmove-to-martha.md&show=terminal). Wenn dein Browser mit einem anderen Konto angemeldet ist, öffne es trotzdem; du kannst nach dem Start wechseln, wie unten beschrieben. Wenn **Open in Cloud Shell** nachfragt, setze den Haken bei **Trust repo** und klicke auf **Confirm**. Wenn **Authorize Cloud Shell** erscheint, klicke auf **Authorize**: Das ist ein Fenster von Google und erlaubt Cloud Shell, die Daten deiner alten Website mit deinem Konto zu lesen. Klicke jedes Mal wieder auf **Authorize**, wenn es erneut erscheint.

Rechts öffnet sich eine Anleitung (auf Traditionellem Chinesisch). Klicke oben rechts neben dem Befehl in Schritt 1 auf das Terminal-Symbol und drücke dann im Terminal unten die Eingabetaste.

Wenn es fertig ist, steht dort, wie viele Mitarbeitende und Dienstpläne es gefunden hat. Prüfe die Zahlen.

- Wenn dort steht, dass es mehrere Projekte gefunden hat (找到好幾個同工助手的專案), füge am Ende des Befehls vor `--out move.json` ein `--project PROJECT_ID` ein und führe ihn noch einmal aus, mit einer der aufgelisteten Projekt-IDs.
- Wenn dort steht, dass es kein Projekt findet (找不到同工助手的專案) oder keines lesen kann (讀不到), nutzt Cloud Shell nicht das Google-Konto, mit dem deine Website eingerichtet wurde. Wechsle dorthin:
  1. Tippe `gcloud auth login` ins Terminal und drücke die Eingabetaste.
  2. Wenn es fragt, ob es weitergehen soll (`Y/n`), tippe `Y` und drücke die Eingabetaste.
  3. Klicke auf den Link im Terminal, melde dich mit dem Konto an, mit dem deine Website eingerichtet wurde (wähle **Use another account**, wenn es nicht aufgelistet ist), und klicke dann auf **Allow**.
  4. Kopiere den Code auf der Seite, füge ihn ins Terminal ein und drücke die Eingabetaste.
  5. Klicke in Schritt 1 der Anleitung noch einmal auf das Terminal-Symbol und drücke im Terminal die Eingabetaste.

## 2. Die Umzugsdatei herunterladen

Führe das im Terminal aus:

```sh
cloudshell download "$HOME/move.json"
```

Dein Browser lädt `move.json` herunter. Sie enthält die Namen und E-Mail-Adressen deiner Mitarbeitenden, also poste sie nicht in eine Gruppe und schick sie an niemanden. Lösche sie, sobald sie hochgeladen ist.

## 3. Bei Martha, sit hochladen

1. <span data-from-app="hide">Öffne die [Web-App](/home) und </span>melde dich mit Google oder E-Mail an. Wenn du dich mit E-Mail registrierst, öffne zuerst den Link in der Bestätigungs-E-Mail.
2. Wähle bei **Tritt deiner Gemeinde bei** **Neue Gemeinde anlegen** und tippe unten auf **Von der alten Version umziehen**.
3. Tippe auf **Umzugsdatei wählen** und wähle die `move.json`, die du heruntergeladen hast.
4. Prüfe die Zahl der Mitarbeitenden und Dienstpläne.
5. Wähle bei **Welche Person bist du?** dich selbst aus, um deine Dienste und Kleingruppen von der alten Website in dein Konto zu holen. Wer die E-Mail-Adresse hat, mit der du dich angemeldet hast, ist schon ausgewählt.
6. Fülle unten **Name der Gemeinde** aus und tippe auf **Gemeinde anlegen und umziehen**. Wer die Datei hochlädt, wird Admin der neuen Gemeinde.

![Umzugsdatei wählen, prüfen, was darin ist, den Namen der Gemeinde eintragen und auf Gemeinde anlegen und umziehen tippen](media:move)

## 4. Dein Team beitreten lassen

Bis sie sich anmelden, stehen die mitgekommenen Mitarbeitenden unten in **Einstellungen** → **Mitarbeitende** unter **Kein Konto**, und du kannst sie trotzdem im Dienstplan einteilen. Geh zu **Einstellungen** → **Einladungen**, erstelle einen Einladungslink und schick ihn an die Gruppe deines Teams.

- Mitarbeitende, die sich mit derselben E-Mail-Adresse wie auf der alten Website anmelden, werden gefragt, ob sie deiner Gemeinde beitreten wollen. Tippen sie auf **Beitreten**, bringen sie ihre Dienste mit.
- Alte Passwörter funktionieren nicht. Wer sich mit E-Mail und Passwort angemeldet hat, registriert sich mit derselben E-Mail-Adresse neu oder meldet sich mit Google an.
- Mitarbeitende, die auf der alten Website keine E-Mail-Adresse hatten, werden beim Beitritt mit dem Einladungslink und demselben Namen wie im Dienstplan gefragt, ob ein Name zu ihnen gehört.
- Bei jemandem mit einer anderen E-Mail-Adresse tippt die Admin-Person auf der Seite dieser Person auf **Mit Mitarbeitenden ohne Konto zusammenführen**.

## Nach dem Umzug

Der Umzug passiert einmal. Änderungen, die danach auf der alten Website gemacht werden, kommen nicht mit. Such dir also einen Tag aus und sag deinem Team, dass es ab dann Martha, sit nutzen soll.

Du kannst die alte Website als Sicherung behalten oder sie selbst in den Konsolen von Firebase und Cloudflare löschen.

Für den Rest der Einrichtung siehe [Erste Schritte: Gemeinde anlegen und dein Team einladen](/de/blog/getting-started/) und [Dienste einteilen: mehrere Wochen auf einmal, zum Tauschen ziehen](/de/blog/plan-weeks/).
