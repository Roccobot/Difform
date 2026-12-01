# Feedback Difform

Versione **1.5.1**: la chat dell'agente che non perde il primo messaggio e ha già il benvenuto, la finestra di scelta in primo piano col rimbalzo nel Dock, le finestre al centro dello schermo, e `Rimuovi tutti i recenti`.
[il DF](https://difform-feedback.roccobot-b90.workers.dev/feedback).
Commit prodotto su `main`: `28762db` (1.5.1, build 11).

Questo è il documento condiviso da tutti gli agenti e le piattaforme.
La [guida di manutenzione](Feedback-maintenance.md) spiega come prenderlo in carico e aggiornarlo.
Giro **1.5.1**, nuovo: le quattro prove della 1.5.1, nella versione completa scaricata dall'ultima release di GitHub (o arrivata da sola con `Controlla aggiornamenti…`). Del giro 1.5.0 la prova 3, non approvata, torna qui rifatta.

Nel documento interattivo scegli **Tutto OK**, **Accettabile** o **Non approvato**;
nessuna scelta significa **Non provato**. Un secondo clic sulla scelta la cancella.
Nei commenti: Grassetto, Corsivo, Codice inline (`` ` `` / ⌘M) e Link (Cmd+B/I/M/K).
Su desktop: Altro in colonna laterale, coi conteggi in cima. Sotto il campo di Altro ci sono allegati e
formattazione, e sotto ancora i sei comandi: Azzera tutto, Copia il riepilogo (negli
appunti), Esporta e Importa (uno ZIP con risposte e allegati), Salva, Invia. **Etichette testuali** (se presenti) vanno prima dell'archivio.
Il campo del dispositivo resta come l'hai compilato; Altro e allegati liberi si azzerano, salvo in un documento cumulativo, dove restano quelli del giro che prosegue, e le risposte alle prove chiuse escono dalla bozza.
`Invia` rende leggibile il giro senza avviare lavori.

Per le prove con un agente serve una sessione di Claude Code collegata a Difform: dopo aver installato la 1.5.1, ricollega il server `difform` con `/mcp` › `difform` › `Reconnect`.

Le etichette testuali di questo giro sono il benvenuto della chat e la voce nuova dei recenti.

| Voce | Stato | Commento dell'utente | Azione successiva |
|---|---|---|---|
| 1.5.1-01 | Non provato | | Attendere il collaudo. |
| 1.5.1-02 | Non provato | | Attendere il collaudo. |
| 1.5.1-03 | Non provato | | Attendere il collaudo. |
| 1.5.1-04 | Non provato | | Attendere il collaudo. |

## 1. La chat dell'agente

Chiedi a un agente collegato a Difform di aprire o usare Difform, e nella finestra di scelta attiva `Chat integrata` con `Continua questa conversazione`. Quando compare il pannello, il benvenuto dell'agente è già lì: scrivi subito il primo messaggio. L'agente lo riceve e risponde a quello, senza un secondo benvenuto.

## 2. La finestra di scelta

Con un'altra app in primo piano, chiedi a un agente di usare Difform. La finestra di scelta compare al centro dello schermo in cui ti trovi, sopra tutte le altre finestre, e l'icona di Difform rimbalza nel Dock. Una volta davanti è una finestra come le altre: se fai clic su un'altra app, può finirle dietro.

## 3. Le finestre al centro

Con i pannelli disattivati, apri un confronto e poi un secondo e un terzo (`⌘N`): il primo compare al centro dello schermo in cui ti trovi, gli altri un passo più in basso e più a destra ciascuno. Le `Impostazioni` e `Informazioni su Difform` si aprono al centro a ogni apertura, anche se prima le avevi spostate.

## 4. Rimuovi tutti i recenti

Nella schermata iniziale di un confronto nuovo fai clic destro su uno dei confronti recenti: oltre a `Rimuovi dai recenti` c'è `Rimuovi tutti i recenti`. Sceglilo: compare la stessa conferma di `File` › `Confronti recenti` › `Cancella recenti`, e confermando la lista si svuota.

## Etichette testuali

### e-benvenuto · Il benvenuto della chat
<!-- chiavi:
Hi! I'm connected to this Difform window. Write here what you want to do.
-->
Ciao! Sono collegato a questa finestra di Difform. Scrivimi qui che cosa vuoi fare.

### e-recenti · Rimuovi tutti i recenti
<!-- chiavi:
Remove all recents
-->
Rimuovi tutti i recenti

## Prossimi passi

- **Adesso**: le quattro prove della 1.5.1, nella versione completa 1.5.1, e le etichette del benvenuto della chat e della voce nuova dei recenti.
- **Dopo**: le versioni nuove di Difform passano da qui, una prova per ogni funzione nuova o cambiata, e le etichette dei testi italiani nuovi.
