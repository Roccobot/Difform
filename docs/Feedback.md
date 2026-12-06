# Feedback Difform

Versione **1.10.0**: applica il giro 1.9.0 (prove 03 e 10, note A, B e C) e il controllo della presenza dell'agente.
[il DF](https://difform-feedback.roccobot-b90.workers.dev/feedback).
Commit prodotto su `main`: `358cfbb` (1.10.0, build 18).

Questo è il documento condiviso da tutti gli agenti e le piattaforme.
La [guida di manutenzione](Feedback-maintenance.md) spiega come prenderlo in carico e aggiornarlo.
Giro **1.10.0**: undici prove, nella versione completa 1.10.0 scaricata dall'ultima release di GitHub (o arrivata da sola con `Controlla aggiornamenti…`). Del giro 1.9.0 le prove approvate sono chiuse e le etichette sono approvate; la ricerca (1.9.0-03) e il menu della nota (il commento a 1.9.0-10) tornano qui, riscritti sulle correzioni.

Nel documento interattivo scegli **Tutto OK**, **Accettabile** o **Non approvato**;
nessuna scelta significa **Non provato**. Un secondo clic sulla scelta la cancella.
Nei commenti: Grassetto, Corsivo, Codice inline (`` ` `` / ⌘M) e Link (Cmd+B/I/M/K).
Su desktop: Altro in colonna laterale, coi conteggi in cima. Sotto il campo di Altro ci sono allegati e
formattazione, e sotto ancora i sei comandi: Azzera tutto, Copia il riepilogo (negli
appunti), Esporta e Importa (uno ZIP con risposte e allegati), Salva, Invia. **Etichette testuali** (se presenti) vanno prima dell'archivio.
Il campo del dispositivo resta come l'hai compilato; Altro e allegati liberi si azzerano.
`Invia` rende leggibile il giro senza avviare lavori.

Le etichette testuali di questo giro sono l'avviso dell'agente scollegato e il saluto della chat.

Le prove dalla 5 alla 11 vogliono un agente collegato a Difform col connettore `difform`, per esempio Claude Code. Dopo l'aggiornamento ricollegalo (in Claude Code: `/mcp`, `difform`, `Reconnect`).

| Voce | Stato | Commento dell'utente | Azione successiva |
|---|---|---|---|
| 1.10.0-01 | Non provato | | Attendere il collaudo. |
| 1.10.0-02 | Non provato | | Attendere il collaudo. |
| 1.10.0-03 | Non provato | | Attendere il collaudo. |
| 1.10.0-04 | Non provato | | Attendere il collaudo. |
| 1.10.0-05 | Non provato | | Attendere il collaudo. |
| 1.10.0-06 | Non provato | | Attendere il collaudo. |
| 1.10.0-07 | Non provato | | Attendere il collaudo. |
| 1.10.0-08 | Non provato | | Attendere il collaudo. |
| 1.10.0-09 | Non provato | | Attendere il collaudo. |
| 1.10.0-10 | Non provato | | Attendere il collaudo. |
| 1.10.0-11 | Non provato | | Attendere il collaudo. |

## 1. La ricerca pronta subito

Apri un confronto, clicca in una riga e premi `⌘F`: scrivi subito una parola, senza cliccare. Le lettere vanno nel campo della ricerca, e il documento non cambia. Ripeti in modifica libera (`⇧⌘⏎`) e con una riga in modifica.

## 2. Invio nella ricerca

Cerca una parola che compare in più righe e premi `⏎` più volte: si passa al risultato dopo, e il campo della ricerca non lampeggia. `⇧⏎` torna al risultato prima. Ripeti in modifica libera.

## 3. Esc chiude la ricerca

Con la tastiera nel campo della ricerca premi `Esc`: la barra della ricerca si chiude e la tastiera torna al documento. Prova in lettura, con una riga in modifica e in modifica libera: dopo `Esc`, in modifica, quello che scrivi va nel file. Fai lo stesso col campo `Sostituisci`.

## 4. Il menu della nota

Aggiungi una nota con `⌘O`, scrivi e premi `⏎`. Fai clic destro sulla nota chiusa: il menu ha `Modifica la nota`, che la riapre. Mentre scrivi in una nota, il clic destro mostra solo i comandi del testo, senza `Modifica la nota`. Su una riga che ha già una nota del lato, il menu della riga non offre `Aggiungi una nota`.

## 5. L'agente che se ne va

Collega Claude Code, chiedigli di aprire un confronto con la chat, poi chiudi la sessione nel terminale (`/exit`). Entro una decina di secondi la chat si chiude, compare per qualche secondo `L'agente si è scollegato.` e l'icona nella barra dei menu sparisce.

## 6. La chiusura da sola

Con Difform chiuso, chiedi all'agente di aprire un confronto, senza toccare Difform, poi chiudi la sessione dell'agente. Compare `L'agente si è scollegato. Difform si chiuderà tra 30 secondi.` e dopo trenta secondi Difform si chiude. Ripeti, e questa volta durante i trenta secondi clicca nella finestra o premi un tasto: Difform resta aperto.

## 7. ⌘Q senza agente

Dopo la prova 5, con nessun agente collegato, premi `⌘Q`: Difform si chiude subito, senza l'avviso dell'agente e senza restare nella barra dei menu.

## 8. ⌘Q con l'agente al lavoro

Chiedi all'agente di lavorare senza finestre, poi premi `⌘Q`: compare l'avviso che Difform si chiuderà quando l'agente avrà completato il lavoro. Chiudi la sessione dell'agente: entro una decina di secondi Difform si chiude, senza aspettare i quindici minuti.

## 9. La scelta della chat

Chiedi all'agente di aprire Difform: nella finestra della scelta la chat è accesa. Non c'è la scelta `Nuova conversazione`: la chat, quando è accesa, continua questa conversazione. Spegnila, conferma, poi chiedi all'agente di riaprire Difform: la chat è di nuovo accesa. La copia e la modalità sono quelle dell'ultima volta.

## 10. Il saluto della chat

Con un confronto vuoto (`File` › `Nuovo confronto`, senza file) e la chat aperta, il primo messaggio della chat è `Claude Code è collegato` (col nome dell'agente che ha chiamato). Quando apri i file, il nome compare anche nella barra dei percorsi, come sempre.

## 11. La linea della chat nella barra del titolo

Nello stesso confronto vuoto, con la chat aperta, la linea verticale sul bordo della chat arriva fino in cima alla finestra, nella barra del titolo, senza un tratto mancante sotto i pulsanti della toolbar.

## Etichette testuali

### e-scollegato · L'agente scollegato
<!-- chiavi:
The agent disconnected.
The agent disconnected. Difform will quit in %d seconds.
-->
L'agente si è scollegato.
L'agente si è scollegato. Difform si chiuderà tra %d secondi.

### e-collegato · Il saluto della chat
<!-- chiavi:
%@ is connected
Close the chat
-->
%@ è collegato
Chiudi la chat

## Prossimi passi

- **Adesso**: le undici prove della 1.10.0, nella versione completa 1.10.0, e le etichette testuali.
- **Poi**: l'edizione del Mac App Store 1.10.0, col materiale per la Guideline 2.1 (nota A del giro 1.9.0).
- **Dopo**: le versioni nuove di Difform passano da qui, una prova per ogni funzione nuova o cambiata, e le etichette dei testi italiani nuovi.
