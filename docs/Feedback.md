# Feedback Difform

Versione **1.6.0**: le note per te, la griglia dei confronti con `⌥⇥`, l'avviso dei pannelli all'ottava finestra, la finestra di scelta che ha già le scelte chieste all'agente, e la correzione della chiusura con un `.dre` fra due pacchetti.
Prosegue il giro **1.5.1**.
[il DF](https://difform-feedback.roccobot-b90.workers.dev/feedback).
Commit prodotto su `main`: `e23976d` (1.6.0, build 12).

Questo è il documento condiviso da tutti gli agenti e le piattaforme.
La [guida di manutenzione](Feedback-maintenance.md) spiega come prenderlo in carico e aggiornarlo.
Giro **1.6.0**, cumulativo: le quattro prove della 1.5.1 restano con le risposte che hai già dato, e si aggiungono le sette della 1.6.0. Tutte si fanno nella versione completa 1.6.0, scaricata dall'ultima release di GitHub (o arrivata da sola con `Controlla aggiornamenti…`).

Nel documento interattivo scegli **Tutto OK**, **Accettabile** o **Non approvato**;
nessuna scelta significa **Non provato**. Un secondo clic sulla scelta la cancella.
Nei commenti: Grassetto, Corsivo, Codice inline (`` ` `` / ⌘M) e Link (Cmd+B/I/M/K).
Su desktop: Altro in colonna laterale, coi conteggi in cima. Sotto il campo di Altro ci sono allegati e
formattazione, e sotto ancora i sei comandi: Azzera tutto, Copia il riepilogo (negli
appunti), Esporta e Importa (uno ZIP con risposte e allegati), Salva, Invia. **Etichette testuali** (se presenti) vanno prima dell'archivio.
Il campo del dispositivo resta come l'hai compilato; Altro e allegati liberi si azzerano, salvo in un documento cumulativo, dove restano quelli del giro che prosegue, e le risposte alle prove chiuse escono dalla bozza.
`Invia` rende leggibile il giro senza avviare lavori.

Per le prove con un agente serve una sessione di Claude Code collegata a Difform: dopo aver installato la 1.6.0, ricollega il server `difform` con `/mcp` › `difform` › `Reconnect`.

Le etichette testuali di questo giro sono il benvenuto della chat e la voce nuova dei recenti, dalla 1.5.1, e i testi nuovi della 1.6.0: le note, il riquadro della prima nota, la griglia, l'avviso dei pannelli e la riga `Dal vivo` della finestra di scelta.

| Voce | Stato | Commento dell'utente | Azione successiva |
|---|---|---|---|
| 1.5.1-01 | Non provato | | Attendere il collaudo. |
| 1.5.1-02 | Non provato | | Attendere il collaudo. |
| 1.5.1-03 | Non provato | | Attendere il collaudo. |
| 1.5.1-04 | Non provato | | Attendere il collaudo. |
| 1.6.0-01 | Non provato | | Attendere il collaudo. |
| 1.6.0-02 | Non provato | | Attendere il collaudo. |
| 1.6.0-03 | Non provato | | Attendere il collaudo. |
| 1.6.0-04 | Non provato | | Attendere il collaudo. |
| 1.6.0-05 | Non provato | | Attendere il collaudo. |
| 1.6.0-06 | Non provato | | Attendere il collaudo. |
| 1.6.0-07 | Non provato | | Attendere il collaudo. |

## 1. La chat dell'agente

Chiedi a un agente collegato a Difform di aprire o usare Difform, e nella finestra di scelta attiva `Chat integrata` con `Continua questa conversazione`. Quando compare il pannello, il benvenuto dell'agente è già lì: scrivi subito il primo messaggio. L'agente lo riceve e risponde a quello, senza un secondo benvenuto.

## 2. La finestra di scelta

Con un'altra app in primo piano, chiedi a un agente di usare Difform. La finestra di scelta compare al centro dello schermo in cui ti trovi, sopra tutte le altre finestre, e l'icona di Difform rimbalza nel Dock. Una volta davanti è una finestra come le altre: se fai clic su un'altra app, può finirle dietro.

## 3. Le finestre al centro

Con i pannelli disattivati, apri un confronto e poi un secondo e un terzo (`⌘N`): il primo compare al centro dello schermo in cui ti trovi, gli altri un passo più in basso e più a destra ciascuno. Le `Impostazioni` e `Informazioni su Difform` si aprono al centro a ogni apertura, anche se prima le avevi spostate.

## 4. Rimuovi tutti i recenti

Nella schermata iniziale di un confronto nuovo fai clic destro su uno dei confronti recenti: oltre a `Rimuovi dai recenti` c'è `Rimuovi tutti i recenti`. Sceglilo: compare la stessa conferma di `File` › `Confronti recenti` › `Cancella recenti`, e confermando la lista si svuota.

## 5. Una nota con ⌘P

Apri un confronto di due file di testo e scegli una differenza. Premi `⌘P`: sopra la riga compare una nota in ambra, che la incornicia, col simbolo di persona e il nome `Utente`, pronta da scrivere. Scrivi il testo e premi Invio. Alla prima nota compare in alto a destra il riquadro `Note di lavoro`, e il pulsante `Salva il confronto` della barra ha un tondo nel colore d'accento, ben centrato; con `Ho capito` il riquadro sparisce e il tondo pure. Fai doppio clic sul testo per modificarlo, sul nome per cambiarlo, e con la `x` togli la nota.

## 6. Una nota sul numero di riga e sulle parole

Fai clic destro sul numero di una riga e scegli `Aggiungi una nota`. Poi seleziona qualche parola in un'altra riga, fai clic destro e scegli `Aggiungi una nota alla selezione`: le parole si evidenziano nel colore della nota. Seleziona altre parole nella stessa riga e fai clic destro: fra le voci della nota c'è solo `Aggiungi alla nota`, che le evidenzia senza toccare il testo della nota.

## 7. Le note restano nel confronto salvato

Con due o tre note, salva il confronto come riferimento (`.dre`) e poi come pacchetto (`.difform`), chiudi la finestra e riapri i due file: le note sono al loro posto, con le parole evidenziate. In `Impostazioni` › `Generali`, `Il tuo nome nelle note` cambia il nome delle note che aggiungi da lì in poi.

## 8. La griglia dei confronti

Apri quattro o cinque confronti, in finestre o in pannelli. Tieni premuto `⌥` e premi `⇥`: compare la griglia di tutti i confronti aperti, con l'immagine di ognuno e il titolo, e il confronto che usavi prima ha il bordo d'accento. Premi ancora `⇥` per andare avanti e `⇧⇥` per tornare indietro; lasciando `⌥` si apre quello scelto. Con `Esc` la griglia si chiude, e un clic su una scheda la apre subito.

## 9. L'avviso dei pannelli

Con i pannelli disattivati (`Impostazioni` › `Generali`, `Apri i confronti in pannelli della stessa finestra`), apri otto finestre di confronto, per esempio con `⌘N`. All'ottava compare una volta sola `Vuoi attivare i pannelli?`, con `Non ora` e `Sì`; `Sì` attiva l'opzione, e i confronti successivi si aprono come pannelli.

## 10. La finestra di scelta prepara le tue scelte

Chiedi a un agente collegato a Difform, per esempio, di aprire Difform in una copia separata e senza finestre. La finestra di scelta compare con `Una copia separata` e `Senza finestre` già selezionate, e il resto come l'ultima volta. La riga di `Dal vivo` dice ora che la finestra passa in primo piano, con un avviso sulla barra inferiore.

## 11. Pacchetti e riferimenti insieme

Apri un pacchetto `.difform`, poi un riferimento `.dre`, poi un altro pacchetto. Difform resta aperta, e il pulsante `Esporta` compare solo nelle finestre dei due pacchetti.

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

### e-note · Le note
<!-- chiavi:
Add a note
Add a note to the selection
Add to note
Note
Double-click to write the note
User
Your name
Your name on notes
Shown on the notes you add to a comparison.
-->
Aggiungi una nota
Aggiungi una nota alla selezione
Aggiungi alla nota
Nota
Doppio clic per scrivere la nota
Utente
Il tuo nome
Il tuo nome nelle note
Compare sulle note che aggiungi a un confronto.

### e-prima-nota · Il riquadro della prima nota
<!-- chiavi:
Working notes
Notes are temporary jottings and aren't saved in the text files. To keep them from one session to the next, save the comparison as a reference (.dre) or a package (.difform). Click **Save comparison** and choose the format.
Got it
-->
Note di lavoro
Le note sono appunti temporanei e non si salvano nei file di testo. Se vuoi che restino memorizzate tra una sessione e l'altra, salva il confronto come riferimento (.dre) o pacchetto (.difform). Clicca su **Salva il confronto** e scegli il formato.
Ho capito

### e-griglia · La griglia dei confronti
<!-- chiavi:
⌥⇥ next · ⌥⇧⇥ back · let go of ⌥ to open
-->
⌥⇥ avanti · ⌥⇧⇥ indietro · lascia ⌥ per aprire

### e-pannelli · L'avviso dei pannelli
<!-- chiavi:
Turn on panels?
They let you keep several comparisons open at the same time without lots of windows scattered across the screen.
Yes
Not now
-->
Vuoi attivare i pannelli?
Ti permettono di avere più confronti aperti contemporaneamente senza avere tante finestre sparse sullo schermo.
Sì
Non ora

### e-dal-vivo · La riga Dal vivo della finestra di scelta
<!-- chiavi:
The window comes to the front, with a notice in the bottom bar.
-->
La finestra passa in primo piano, con un avviso sulla barra inferiore.

## Prossimi passi

- **Adesso**: le quattro prove della 1.5.1 e le sette della 1.6.0, nella versione completa 1.6.0, e le etichette della 1.5.1 e della 1.6.0.
- **Dopo**: le versioni nuove di Difform passano da qui, una prova per ogni funzione nuova o cambiata, e le etichette dei testi italiani nuovi.
