# Feedback Difform

Versione **1.6.2**: le righe che restano ferme quando la lista cambia, il salvataggio che aggiorna il confronto già salvato, la domanda alla chiusura con note non salvate, `⇧⌘T` e `⌘T`, le voci della nota assenti durante la modifica e l'icona più nitida nelle Informazioni.
[il DF](https://difform-feedback.roccobot-b90.workers.dev/feedback).
Commit prodotto su `main`: `58c8f1d` (1.6.2, build 14).

Questo è il documento condiviso da tutti gli agenti e le piattaforme.
La [guida di manutenzione](Feedback-maintenance.md) spiega come prenderlo in carico e aggiornarlo.
Giro **1.6.2**, nuovo: le sei prove della 1.6.2, nella versione completa scaricata dall'ultima release di GitHub (o arrivata da sola con `Controlla aggiornamenti…`). Del giro 1.6.1 la prova 5 è superata (l'avviso compare una volta sola, e le finestre raccolte in pannelli erano giuste) e la prova 6, rifatta, l'hai approvata a schermo; le etichette di quel giro sono approvate.

Nel documento interattivo scegli **Tutto OK**, **Accettabile** o **Non approvato**;
nessuna scelta significa **Non provato**. Un secondo clic sulla scelta la cancella.
Nei commenti: Grassetto, Corsivo, Codice inline (`` ` `` / ⌘M) e Link (Cmd+B/I/M/K).
Su desktop: Altro in colonna laterale, coi conteggi in cima. Sotto il campo di Altro ci sono allegati e
formattazione, e sotto ancora i sei comandi: Azzera tutto, Copia il riepilogo (negli
appunti), Esporta e Importa (uno ZIP con risposte e allegati), Salva, Invia. **Etichette testuali** (se presenti) vanno prima dell'archivio.
Il campo del dispositivo resta come l'hai compilato; Altro e allegati liberi si azzerano, salvo in un documento cumulativo, dove restano quelli del giro che prosegue, e le risposte alle prove chiuse escono dalla bozza.
`Invia` rende leggibile il giro senza avviare lavori.

Le etichette testuali di questo giro sono la voce nuova del menu `File` e i testi delle due domande alla chiusura. La spiegazione della prima nota, che adesso compare sotto `Salva confronto`, l'ho provata io a finestra larga e stretta: non c'è una prova perché compare una volta sola, e da te è già comparsa.

| Voce | Stato | Commento dell'utente | Azione successiva |
|---|---|---|---|
| 1.6.2-01 | Non provato | | Attendere il collaudo. |
| 1.6.2-02 | Non provato | | Attendere il collaudo. |
| 1.6.2-03 | Non provato | | Attendere il collaudo. |
| 1.6.2-04 | Non provato | | Attendere il collaudo. |
| 1.6.2-05 | Non provato | | Attendere il collaudo. |
| 1.6.2-06 | Non provato | | Attendere il collaudo. |

## 1. Le righe ferme

Apri un confronto di due file lunghi e scorri fino a metà. Aggiungi una nota con `⌘O`, scrivi qualcosa, poi eliminala. Attiva e disattiva `Confronto riga per riga`. Passa alla `Modifica semi-manuale` e torna alla sola lettura. Ogni volta la riga in cima resta al suo posto, e le righe non saltano né lampeggiano.

## 2. Salvare un confronto già salvato

Apri un `.dre` salvato, aggiungi una nota e premi `⇧⌘S`: nessuna domanda, e il file è aggiornato (chiudi e riapri il `.dre`: la nota c'è). Fai lo stesso con un `.difform`. Poi scegli `File` › `Salva il confronto con nome…` (`⌥⇧⌘S`): la finestra chiede sempre come e dove salvare, anche per un confronto che ha già il suo file.

## 3. La chiusura con note non salvate

In un confronto mai salvato aggiungi una nota e chiudi la finestra: compare `Vuoi chiudere i file?`, coi due modi di salvare e, sotto, `Annulla` e `Chiudi` rosso affiancati al centro, grandi uguali. Apri poi un `.dre` salvato, aggiungi una nota e chiudi: compare la domanda che chiede se salvare le note nel suo file, col nome del file e con `Salva`, `Annulla` e `Non salvare`. `Salva` aggiorna il file e chiude; `Non salvare` chiude e il file resta com'era. Chiudendo un confronto senza note nuove non compare niente.

## 4. ⇧⌘T e ⌘T

Premi `⇧⌘T`: il tema cambia. Premi `⌘T`: si apre un confronto nuovo; con i pannelli attivi, si apre come pannello nuovo della finestra in primo piano.

## 5. La nota mentre modifichi

Entra nella modifica di un blocco, o nella `Modifica completa dei file in Difform`, seleziona del testo e fai clic destro: il menu non ha voci della nota. Esci dalla modifica e scrivi una nota: mentre il cursore è nella nota, `⇧⌘↩` non ha effetto. Chiusa la nota, `⇧⌘↩` torna a funzionare.

## 6. L'icona nelle Informazioni

Apri `Difform` › `Informazioni su Difform`, nel tema chiaro e nel tema scuro. Alla fine dell'animazione l'icona è nitida, con i bordi puliti a qualunque dimensione della finestra.

## Etichette testuali

### e-salva-nome · Il salvataggio con nome
<!-- chiavi:
Save comparison as…
-->
Salva il confronto con nome…

### e-chiudi-file · La chiusura di un confronto mai salvato
<!-- chiavi:
Do you want to close the files?
The notes won't be saved. Save the comparison as a reference or a package to keep them.
-->
Vuoi chiudere i file?
Le note non saranno salvate. Salva il confronto come riferimento o pacchetto per mantenerle.

### e-salva-note · La chiusura di un confronto salvato
<!-- chiavi:
Do you want to save the notes in %@?
If you don't save them, the notes added or changed will be lost.
-->
Vuoi salvare le note in %@?
Se non le salvi, le note aggiunte o modificate andranno perse.

## Prossimi passi

- **Adesso**: le sei prove della 1.6.2, nella versione completa 1.6.2, e le etichette della voce `Salva il confronto con nome…` e delle due domande alla chiusura.
- **Dopo**: le versioni nuove di Difform passano da qui, una prova per ogni funzione nuova o cambiata, e le etichette dei testi italiani nuovi.
