---
title: Dal church-staff-pwa self-hosted a Martha, sit
date: 2026-11-10
description: Il church-staff-pwa self-hosted non viene più aggiornato. Porta i tuoi membri del team, i turni e i culti in Martha, sit in una decina di minuti.
---

Il church-staff-pwa self-hosted non viene più aggiornato. Martha, sit è la stessa app per i turni, ma ospitata per te: niente Firebase o Cloudflare da gestire, e ci sono le app per il telefono. Questa guida è per l’admin che ha messo su il sito della tua chiesa e richiede circa dieci minuti.

Il trasferimento legge soltanto i dati del vecchio sito. Lì non viene cambiato né eliminato nulla, quindi tutti possono continuare a usare il vecchio sito finché non hai finito.

Usa un computer. Il file di trasferimento si crea e si scarica sul computer, quindi è più semplice caricarlo dallo stesso.

## Cosa viene trasferito

- Nomi, email, permessi, culti e piccoli gruppi dei membri del team
- Tutti i turni, le occasioni e l’ordine dei membri del team
- Culti, ruoli e le tue occasioni abituali

Le password, le notifiche push, le notifiche LINE, il devozionale quotidiano e il collegamento al calendario non vengono trasferiti. I membri del team che entrano in Martha, sit con la stessa email ritrovano i propri dati. Dopo il trasferimento collega di nuovo il calendario.

## 1. Crea il file di trasferimento

Accedi con l’account Google che ha installato il tuo sito e [apri Cloud Shell](https://shell.cloud.google.com/cloudshell/editor?cloudshell_git_repo=https%3A%2F%2Fgithub.com%2Fhansli112%2Fchurch-staff-pwa&cloudshell_git_branch=selfhost&cloudshell_workspace=.&cloudshell_tutorial=docs%2Fmove-to-martha.md&show=terminal). Se il tuo browser è collegato con un altro account, aprilo comunque: puoi cambiare dopo l’esecuzione, come spiegato sotto. Quando **Open in Cloud Shell** lo chiede, spunta **Trust repo** e fai clic su **Confirm**. Quando compare **Authorize Cloud Shell**, fai clic su **Authorize**: è una finestra di Google, che permette a Cloud Shell di leggere i dati del tuo vecchio sito con il tuo account. Fai di nuovo clic su **Authorize** ogni volta che ricompare.

A destra si apre una guida (in cinese tradizionale). Fai clic sull’icona del terminale in alto a destra del comando del passaggio 1, poi premi Invio nel terminale in basso.

Quando ha finito, dice quanti membri del team e quanti turni ha trovato. Controlla i numeri.

- Se dice di aver trovato più progetti (找到好幾個同工助手的專案), aggiungi `--project PROJECT_ID` prima di `--out move.json` alla fine del comando e rilancialo, con uno degli ID di progetto che elenca.
- Se dice di non trovare un progetto (找不到同工助手的專案) o di non riuscire a leggerne uno (讀不到), Cloud Shell non sta usando l’account Google che ha installato il tuo sito. Passa a quello:
  1. Scrivi `gcloud auth login` nel terminale e premi Invio.
  2. Quando chiede se continuare (`Y/n`), scrivi `Y` e premi Invio.
  3. Fai clic sul link nel terminale, accedi con l’account che ha installato il tuo sito (scegli **Use another account** se non è nell’elenco), poi fai clic su **Allow**.
  4. Copia il codice sulla pagina, incollalo nel terminale e premi Invio.
  5. Fai di nuovo clic sull’icona del terminale al passaggio 1 della guida e premi Invio nel terminale.

## 2. Scarica il file di trasferimento

Esegui questo nel terminale:

```sh
cloudshell download "$HOME/move.json"
```

Il browser scarica `move.json`. Contiene nomi ed email dei tuoi membri del team, quindi non pubblicarlo in un gruppo né mandarlo a nessuno. Eliminalo dopo averlo caricato.

## 3. Caricalo in Martha, sit

1. <span data-from-app="hide">Apri la [versione web](/home) e </span>accedi con Google o con l’email. Se ti registri con l’email, apri prima il link nell’email di verifica.
2. In **Unisciti alla tua chiesa** scegli **Crea una nuova chiesa**, poi tocca **Trasferisci dalla vecchia versione** in basso.
3. Tocca **Scegli il file di trasferimento** e scegli il `move.json` che hai scaricato.
4. Controlla il numero di membri del team e di turni.
5. In **Quale sei tu?** scegli te stesso per portare i tuoi turni e i tuoi piccoli gruppi dal vecchio sito al tuo account. Chi ha l’email con cui hai fatto l’accesso è già scelto.
6. Compila **Nome della chiesa** in basso e tocca **Crea la chiesa e trasferisci**. Chi carica il file è l’admin della nuova chiesa.

![Scegli il file di trasferimento, controlla cosa contiene, compila il nome della chiesa e tocca Crea la chiesa e trasferisci](media:move)

## 4. Fai entrare il tuo team

Finché non accedono, i membri del team trasferiti sono elencati sotto **Senza account** in fondo a **Impostazioni** → **Membri del team**, e puoi comunque metterli nei turni. Vai su **Impostazioni** → **Inviti**, crea un link d’invito e mandalo al gruppo del tuo team.

- Ai membri del team che accedono con la stessa email del vecchio sito viene chiesto se unirsi alla tua chiesa. Toccando **Unisciti** si portano dietro i loro turni.
- Le vecchie password non funzionano. Chi accedeva con email e password deve registrarsi di nuovo con la stessa email, oppure accedere con Google.
- Ai membri del team che sul vecchio sito non avevano un’email viene chiesto se un nome è il loro quando entrano con il link d’invito usando lo stesso nome dei turni.
- Per chi usa un’altra email, l’admin tocca **Unisci a un membro del team senza account** nella pagina di quella persona.

## Dopo il trasferimento

Il trasferimento avviene una volta sola. Le modifiche fatte dopo sul vecchio sito non vengono trasferite, quindi scegli un giorno e di’ al tuo team di usare Martha, sit da quel momento.

Puoi tenere il vecchio sito come copia di sicurezza, oppure eliminarlo tu stesso dalle console di Firebase e Cloudflare.

Per configurare il resto, vedi [Per iniziare: crea la tua chiesa e invita il tuo team](/it/blog/getting-started/) e [Pianifica i turni: più settimane insieme, trascina per scambiare](/it/blog/plan-weeks/).
