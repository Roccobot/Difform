# Feedback Difform

Versione **1.13.0**: il testo al volo (incollare un testo su A o su B, con le copie temporanee, l'anteprima, l'annullamento e la modifica libera).
[il DF](https://difform-feedback.roccobot-b90.workers.dev/feedback).
Commit prodotto su `main`: `fd01b11` (1.13.0, build 22).

Questo è il documento condiviso da tutti gli agenti e le piattaforme.
La [guida di manutenzione](Feedback-maintenance.md) spiega come prenderlo in carico e aggiornarlo.
Giro **1.13.0**: undici prove, nella versione completa 1.13.0 scaricata dall'ultima release di GitHub (o arrivata da sola con `Controlla aggiornamenti…`). Le prime sette sono del testo al volo. Le ultime quattro (dalla 08 alla 11) sono le quattro prove del giro 1.12.1, che tornano qui perché non ho ancora le tue risposte, con lo stesso testo.

Nel documento interattivo scegli **Tutto OK**, **Accettabile** o **Non approvato**;
nessuna scelta significa **Non provato**. Un secondo clic sulla scelta la cancella.
Nei commenti: Grassetto, Corsivo, Codice inline (`` ` `` / ⌘M) e Link (Cmd+B/I/M/K).
Su desktop: Altro in colonna laterale, coi conteggi in cima. Sotto il campo di Altro ci sono allegati e
formattazione, e sotto ancora i sei comandi: Azzera tutto, Copia il riepilogo (negli
appunti), Esporta e Importa (uno ZIP con risposte e allegati), Salva, Invia. **Etichette testuali** (se presenti) vanno prima dell'archivio.
Il campo del dispositivo resta come l'hai compilato; Altro e allegati liberi si azzerano.
`Invia` rende leggibile il giro senza avviare lavori.

Le etichette testuali di questo giro sono le due righe di Informazioni del giro 1.12.1, ancora da approvare, e i testi nuovi del testo al volo: l'incolla, l'anteprima, l'annullamento, la finestra di chiusura, l'impostazione e il menu dei testi recuperabili.

| Voce | Stato | Commento dell'utente | Azione successiva |
|---|---|---|---|
| 1.13.0-01 | Non provato | | Attendere il collaudo. |
| 1.13.0-02 | Non provato | | Attendere il collaudo. |
| 1.13.0-03 | Non provato | | Attendere il collaudo. |
| 1.13.0-04 | Non provato | | Attendere il collaudo. |
| 1.13.0-05 | Non provato | | Attendere il collaudo. |
| 1.13.0-06 | Non provato | | Attendere il collaudo. |
| 1.13.0-07 | Non provato | | Attendere il collaudo. |
| 1.13.0-08 | Non provato | | Attendere il collaudo. |
| 1.13.0-09 | Non provato | | Attendere il collaudo. |
| 1.13.0-10 | Non provato | | Attendere il collaudo. |
| 1.13.0-11 | Non provato | | Attendere il collaudo. |

## 1. Incollare un testo

Apri una finestra nuova (`⌘N`): sotto `Scegli…`, in ognuno dei due riquadri, c'è una riga con un quadrato arrotondato del colore del badge, il pulsante `Incolla` con il simbolo in negativo, e a fianco un campo piccolo con scritto `Oppure clicca qui e incolla`. Copia un testo qualsiasi (da un'altra app) e prova i tre modi: `⌘V` a finestra vuota (il testo va su A, o sul lato sotto il puntatore), un clic sul pulsante `Incolla` di B, un clic nel campo di A e poi `⌘V` (il campo non mostra mai il testo incollato). Con A già pieno, `⌘V` mette il testo su B e il confronto si apre da solo. Con gli appunti vuoti o senza testo compare `Negli appunti non c'è testo`.

## 2. L'anteprima di un lato

Dopo il primo testo incollato, il lato mostra una piccola scheda verticale con le prime righe in carattere a spaziatura fissa, che sfumano verso il basso, e sotto `Testo incollato` con l'icona degli appunti e il conteggio (per esempio `12 righe · 412 car.`). Con un file di testo su un lato (trascinalo, o `Scegli…`) la scheda è la stessa, ma sotto ci sono l'icona del foglio di testo e il nome del file. Passa il puntatore sulla scheda: compare una `×` che svuota il lato. Riduci l'altezza della finestra: la scheda lascia il posto a un'icona più piccola, senza tagli e con tutto in vista. Dimmi se le due icone (`Testo incollato` e `File di testo`) ti vanno bene, o se ne vuoi altre.

## 3. Sostituire un lato e annullare

Con un testo già su A, incolla un altro testo su A (campo, pulsante o `⌘V` col campo selezionato): il lato cambia e in basso compare per cinque secondi `Il contenuto di A è stato sostituito` con `Annulla`. Clicca `Annulla` (o premi `⌘Z`): il testo di prima torna su A. Fai lo stesso con la `×` dell'anteprima: `A svuotato` con `Annulla`. Dopo i cinque secondi l'annullamento non c'è più.

## 4. Due testi, un confronto in Modifica libera

Incolla un testo su A e uno su B: il confronto si apre subito in `Modifica libera`, pronto a scrivere, con i due testi uguali a quelli incollati. Apri `Impostazioni › Generali`: c'è `Apri i testi incollati in 'Modifica libera'`, acceso. Spegnilo e ripeti: il confronto si apre in sola lettura, e la modifica libera si accende col pulsante della toolbar. Con un testo incollato su un lato e un file di testo sull'altro il confronto si apre allo stesso modo.

## 5. Le copie temporanee e il Cestino

Ogni testo incollato ha una copia in `~/Library/Application Support/Difform/Pasted`, che si chiama `TempA_AAAAMMGGHHMM.txt` (o `TempB_...`, con l'ora di Roma, e `_2`, `_3` se nello stesso minuto ce n'è un'altra). Mentre scrivi in modifica libera la copia si aggiorna dopo circa un secondo. Chiudi la finestra con `Non salvare`: le copie vanno nel Cestino. Salva invece un testo (`⌘S`): diventa un file tuo e la sua copia va nel Cestino. Cambiando lato con `Annulla` non resta nessuna copia in più.

## 6. I testi che non si chiudono bene

Incolla un testo e chiudi Difform a forza (`Monitor Attività`, `Termina`): al riavvio il menu `File` ha `Testi incollati recuperabili`, con `Mostra nel Finder` e `Sposta nel Cestino`. Le copie che nessuno recupera vanno nel Cestino da sole dopo sette giorni. Dimmi se ti basta questa strada per non perdere un testo incollato.

## 7. File e testi che arrivano da fuori

Copia due file di testo nel Finder (`⌘C`) e incolla (`⌘V`) in una finestra vuota: il confronto si apre lì; in una finestra già piena si apre una nuova finestra o scheda, come dice `Impostazioni › Generali`. Con un solo file copiato il file va sul lato vuoto. Trascina un testo selezionato da un'altra app sul riquadro di A o di B: diventa un testo incollato. Prova a incollare un testo con una cartella già su un lato: compare `Un testo si confronta solo con un file di testo`.

## 8. Le quattro righe di Informazioni

Apri `Difform › Informazioni su Difform`: sotto le librerie ci sono, una per riga e al centro, `✦ Utility creata da Rocco 'Roccobot' Casadei, © 2026 ✦`, `Licenza PolyForm Shield 1.0.0`, `roccobot.github.io/Difform` e `roccobot.me`. La riga del copyright di prima non c'è più. Apri anche `Difform › Impostazioni`, scheda `Informazioni`: le stesse quattro righe. Ripeti con Difform in inglese (`✦ Utility made by Rocco 'Roccobot' Casadei, © 2026 ✦`, `License PolyForm Shield 1.0.0`).

## 9. I link come pulsanti

Nelle due schermate di Informazioni, `roccobot.github.io/Difform` e `roccobot.me` sono pulsanti cliccabili, come `roccobot.me` appariva nelle impostazioni: sotto il puntatore il riquadro si scurisce (o si schiarisce nel tema scuro), e un clic apre il rispettivo sito nel browser. Il puntatore diventa una mano.

## 10. L'altro lato vuoto

Apri due tuoi file di testo, premi `Modifica libera` nella toolbar e trascina un terzo file di testo sul riquadro di B: i due testi restano come sono, con le tue modifiche, e si apre un confronto nuovo, in una scheda o in una finestra come dice `Impostazioni › Generali`, con il file trascinato su B e A vuoto, in attesa di un file. Ripeti sul riquadro di A: il file è su A e B è vuoto. Con due file trascinati insieme si apre un confronto a parte coi due file.

## 11. Il pulsante di roccobot.github.io/Difform

Ho deciso di dare a `roccobot.github.io/Difform` lo stesso pulsante con hover di `roccobot.me`, uno sotto l'altro con un po' d'aria in mezzo, perché due link con stili diversi stonerebbero. Dimmi se ti va bene così, o se preferisci il solo `roccobot.me` come pulsante e l'altro come testo semplice.

## Etichette testuali

### e-incolla · Incollare un testo
<!-- chiavi:
Pasted text
Paste the text
Paste the text (⌘V)
Or click here and paste
The clipboard has no text
A text can only be compared with a text file
pasted a text
-->
Testo incollato
Incolla il testo
Incolla il testo (⌘V)
Oppure clicca qui e incolla
Negli appunti non c'è testo
Un testo si confronta solo con un file di testo
ha incollato un testo

### e-sostituzione · Sostituire e svuotare un lato
<!-- chiavi:
The content of %@ was replaced
%@ cleared
Undone
Clear this side
-->
Il contenuto di %@ è stato sostituito
%@ svuotato
Annullato
Svuota questo lato

### e-anteprima · I conteggi dell'anteprima
<!-- chiavi:
1 line · %@ chars
%@ lines · %@ chars
-->
1 riga · %@ car.
%@ righe · %@ car.

### e-impostazione · L'impostazione della modifica libera
<!-- chiavi:
Open pasted texts in 'Free editing'
When at least one side is a pasted text, the comparison opens ready to be edited.
-->
Apri i testi incollati in 'Modifica libera'
Quando almeno un lato è un testo incollato, il confronto si apre già pronto da modificare.

### e-chiusura · La domanda alla chiusura
<!-- chiavi:
Do you want to save the pasted text?
Do you want to save the pasted texts?
If you don't save it, the pasted text will go to the Trash.
If you don't save them, the pasted texts will go to the Trash.
-->
Vuoi salvare il testo incollato?
Vuoi salvare i testi incollati?
Se non lo salvi, il testo incollato finirà nel Cestino.
Se non li salvi, i testi incollati finiranno nel Cestino.

### e-recupero · I testi incollati recuperabili
<!-- chiavi:
Recoverable pasted texts
Recoverable pasted texts (%d)
Move to the Trash
1 pasted text moved to the Trash
%d pasted texts moved to the Trash
-->
Testi incollati recuperabili
Testi incollati recuperabili (%d)
Sposta nel Cestino
1 testo incollato spostato nel Cestino
%d testi incollati spostati nel Cestino

### e-informazioni · Le righe di Informazioni
<!-- chiavi:
✦ Utility made by Rocco 'Roccobot' Casadei, © 2026 ✦
License PolyForm Shield 1.0.0
-->
✦ Utility creata da Rocco 'Roccobot' Casadei, © 2026 ✦
Licenza PolyForm Shield 1.0.0

## Prossimi passi

- **Adesso**: le undici prove della 1.13.0, nella versione completa 1.13.0, e le etichette testuali.
- **Poi**: l'edizione del Mac App Store 1.13.0 non ha il pacchetto per ora, come hai chiesto: si prepara quando lo dici.
- **Dopo**: le versioni nuove di Difform passano da qui, una prova per ogni funzione nuova o cambiata, e le etichette dei testi italiani nuovi.
