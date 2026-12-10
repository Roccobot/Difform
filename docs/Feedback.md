# Feedback Difform

Versione **1.11.0**: applica le note A, B e C del giro 1.10.0 (file di prova, finestra di chiusura, licenza).
[il DF](https://difform-feedback.roccobot-b90.workers.dev/feedback).
Commit prodotto su `main`: `4c24e37` (1.11.0, build 19).

Questo è il documento condiviso da tutti gli agenti e le piattaforme.
La [guida di manutenzione](Feedback-maintenance.md) spiega come prenderlo in carico e aggiornarlo.
Giro **1.11.0**: sette prove, nella versione completa 1.11.0 scaricata dall'ultima release di GitHub (o arrivata da sola con `Controlla aggiornamenti…`). Del giro 1.10.0 le undici prove sono chiuse e le etichette sono approvate.

Nel documento interattivo scegli **Tutto OK**, **Accettabile** o **Non approvato**;
nessuna scelta significa **Non provato**. Un secondo clic sulla scelta la cancella.
Nei commenti: Grassetto, Corsivo, Codice inline (`` ` `` / ⌘M) e Link (Cmd+B/I/M/K).
Su desktop: Altro in colonna laterale, coi conteggi in cima. Sotto il campo di Altro ci sono allegati e
formattazione, e sotto ancora i sei comandi: Azzera tutto, Copia il riepilogo (negli
appunti), Esporta e Importa (uno ZIP con risposte e allegati), Salva, Invia. **Etichette testuali** (se presenti) vanno prima dell'archivio.
Il campo del dispositivo resta come l'hai compilato; Altro e allegati liberi si azzerano.
`Invia` rende leggibile il giro senza avviare lavori.

Questo giro non ha etichette testuali nuove: il toast dei file di prova usa un testo già approvato.

| Voce | Stato | Commento dell'utente | Azione successiva |
|---|---|---|---|
| 1.11.0-01 | Non provato | | Attendere il collaudo. |
| 1.11.0-02 | Non provato | | Attendere il collaudo. |
| 1.11.0-03 | Non provato | | Attendere il collaudo. |
| 1.11.0-04 | Non provato | | Attendere il collaudo. |
| 1.11.0-05 | Non provato | | Attendere il collaudo. |
| 1.11.0-06 | Non provato | | Attendere il collaudo. |
| 1.11.0-07 | Non provato | | Attendere il collaudo. |

## 1. I file di prova senza tracce

Apri `File › Carica i file di prova` e modifica una riga di A e una di B. Accanto ai nomi dei file non compaiono il pallino né il pulsante col dischetto, e il titolo della finestra resta senza pallino. Nel menu `File` sono disattivati `Salva`, `Salva A`, `Salva B`, `Salva il confronto…` e `Salva il confronto con nome…`, e nella toolbar il pulsante `Salva confronto` è spento.

## 2. ⌘S sui file di prova

Sugli stessi file modificati premi `⌘S`: compare per qualche secondo il toast `Non è possibile applicare modifiche ai file di prova.`, senza finestre da chiudere. Lo stesso toast compare anche prima di modificare.

## 3. La chiusura dei file di prova

Sui file di prova modificati aggiungi anche una nota con `⌘O`, poi chiudi la finestra: si chiude e basta, senza proporre di salvare. Riaprili, modificali di nuovo e chiudi Difform con `⌘Q`: anche qui nessuna domanda.

## 4. I recenti senza file di prova

Dopo aver aperto i file di prova, guarda `File › Confronti recenti` e la schermata iniziale: la coppia dei file di prova non c'è, e non c'è più nemmeno quella registrata dalle versioni precedenti.

## 5. Un lato di prova e un tuo file

Apri i file di prova e trascina su B un tuo file di testo. Modifica una riga di B: accanto a B tornano il pallino e il dischetto, e `⌘S` salva B. Una modifica su A resta senza segni e non si salva, e `Salva il confronto…` resta disattivato.

## 6. La finestra di chiusura

Apri un confronto fra due tuoi file, aggiungi una nota, modifica una riga e chiudi la finestra. I tre pulsanti in alto, `Non salvare`, `Annulla` e `Salva solo i file`, hanno il titolo su una riga sola, e `Salva il pacchetto…` è grande e largo come la sua scheda. Ripeti con Difform in inglese (`Save the files only`). Dimmi se il pulsante verde così grande ti piace.

## 7. La licenza

Apri `Difform › Informazioni su Difform`: sotto il nome c'è `Copyright 2026 Roccobot. PolyForm Shield 1.0.0.`, senza più la licenza MIT.

## Prossimi passi

- **Adesso**: le sette prove della 1.11.0, nella versione completa 1.11.0.
- **Poi**: l'edizione del Mac App Store 1.11.0, col pacchetto in `~/Downloads/Difform 1.11.0 App Store/`, da caricare con Transporter.
- **Dopo**: le versioni nuove di Difform passano da qui, una prova per ogni funzione nuova o cambiata, e le etichette dei testi italiani nuovi.
