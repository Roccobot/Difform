# Feedback Difform

Versione **1.5.0**: la finestra in cui scegli come lavora un agente, la chat dell'agente con la linea laterale intera e il titolo nuovo, l'animazione delle Informazioni più veloce, e gli strumenti dell'agente che rispettano la modalità senza finestre (dalla 1.4.1, mai pubblicata da sola).
[il DF](https://difform-feedback.roccobot-b90.workers.dev/feedback).
Commit prodotto su `main`: `b77dc0a` (1.5.0, build 10).

Questo è il documento condiviso da tutti gli agenti e le piattaforme.
La [guida di manutenzione](Feedback-maintenance.md) spiega come prenderlo in carico e aggiornarlo.
Giro **1.5.0**, nuovo: le cinque prove della 1.5.0, nella versione completa scaricata dall'ultima release di GitHub (o arrivata da sola con `Controlla aggiornamenti…`). Del giro 1.4.0 le prove 2 e 4 tornano qui, rifatte.

Nel documento interattivo scegli **Tutto OK**, **Accettabile** o **Non approvato**;
nessuna scelta significa **Non provato**. Un secondo clic sulla scelta la cancella.
Nei commenti: Grassetto, Corsivo, Codice inline (`` ` `` / ⌘M) e Link (Cmd+B/I/M/K).
Su desktop: Altro in colonna laterale, coi conteggi in cima. Sotto il campo di Altro ci sono allegati e
formattazione, e sotto ancora i sei comandi: Azzera tutto, Copia il riepilogo (negli
appunti), Esporta e Importa (uno ZIP con risposte e allegati), Salva, Invia. **Etichette testuali** (se presenti) vanno prima dell'archivio.
Il campo del dispositivo resta come l'hai compilato; Altro e allegati liberi si azzerano, salvo in un documento cumulativo, dove restano quelli del giro che prosegue, e le risposte alle prove chiuse escono dalla bozza.
`Invia` rende leggibile il giro senza avviare lavori.

Per le prove con un agente serve una sessione di Claude Code collegata a Difform: dopo aver installato la 1.5.0, ricollega il server `difform` con `/mcp` › `difform` › `Reconnect`, perché cambia anche il connettore. I file di prova sono in `~/Developer/_TestFiles/Difform/Assenza`.

Le etichette testuali di questo giro sono i testi della finestra di scelta e il titolo nuovo della chat.

| Voce | Stato | Commento dell'utente | Azione successiva |
|---|---|---|---|
| 1.5.0-01 | Non provato | | Attendere il collaudo. |
| 1.5.0-02 | Non provato | | Attendere il collaudo. |
| 1.5.0-03 | Non provato | | Attendere il collaudo. |
| 1.5.0-04 | Non provato | | Attendere il collaudo. |
| 1.5.0-05 | Non provato | | Attendere il collaudo. |

## 1. La finestra di scelta

Chiedi a un agente collegato a Difform, con le parole che vuoi, di aprire o usare Difform. Compare al centro dello schermo la finestra `Claude Code vuole usare Difform`, con le ultime scelte già selezionate. Prova `Questa copia` con ciascuna delle tre modalità: `Normale` apre le finestre come le tue, `Dal vivo` porta davanti ogni finestra su cui l'agente lavora con l'avviso in basso, `Senza finestre` lavora fuori dallo schermo con l'icona di Difform nella barra dei menu. Con `Senza finestre` la chat diventa grigia e spiega perché. `Esc` o la chiusura della finestra annullano, e l'agente ti chiede che cosa vuoi fare.

## 2. La copia separata

Nella finestra di scelta scegli `Una copia separata`. Parte una seconda Difform, con una sua icona nel Dock e con le tue impostazioni: chiedi all'agente di aprire i file di prova e di cambiare un'impostazione, per esempio il tema. La tua copia resta com'era, coi suoi confronti e le sue impostazioni. Poi richiedi all'agente di usare Difform e scegli `Questa copia`: l'agente torna a lavorare sulla tua.

## 3. La chat integrata

Nella finestra di scelta attiva `Chat integrata` e scegli `Continua questa conversazione`: nella finestra di Difform compare il pannello `Agente collegato: Claude Code`, e quello che scrivi lì arriva all'agente con cui stai già parlando. Sposta il pannello di lato col pulsante in basso a sinistra: la linea verticale che lo separa dal testo va dal bordo superiore della finestra fino alla barra in basso. Se vuoi, prova anche `Nuova conversazione`, che avvia una sessione nuova di Claude Code collegata alla chat.

## 4. L'icona nelle Informazioni

Nel menu `Difform` scegli `Informazioni su Difform`: l'animazione dell'icona è più veloce di prima. Chiudi la finestra e riaprila: l'animazione riparte, come nella scheda `Informazioni` delle `Impostazioni`.

## 5. I file di prova senza finestre

Chiedi all'agente di lavorare senza finestre e poi di caricare i file di prova di Difform (lo strumento `load_test_files`): il confronto non compare sullo schermo, e lo trovi nel menu dell'icona di Difform nella barra dei menu.

## Etichette testuali

### e-scelta · La finestra di scelta
<!-- chiavi:
%@ wants to use Difform
Choose where and how it works.
Copy of Difform
This copy
It works on the windows and comparisons you already have open.
A separate copy
A second Difform with your settings: what it does there doesn't change yours.
Mode
Normal
Its windows open like yours.
Live
Each window it works on comes to the front, with a notice in the bottom bar.
Out of sight
It works off the screen; Difform's icon in the menu bar shows it is at work.
Start
-->
'nome' vuole usare Difform
Scegli dove e come lavora.
Copia di Difform
Questa copia
Lavora sulle finestre e sui confronti che hai già aperto.
Una copia separata
Una seconda copia di Difform con le tue impostazioni: quello che fa lì non cambia la tua.
Modalità
Normale
Le sue finestre si aprono come le tue.
Dal vivo
Ogni finestra su cui lavora viene davanti, con un avviso nella barra in basso.
Senza finestre
Lavora fuori dallo schermo; l'icona di Difform nella barra dei menu dice che è al lavoro.
Inizia

### e-chat · La chat integrata
<!-- chiavi:
Chat
Integrated chat
Talk with the agent in the integrated chat panel.
Not available out of sight: the chat needs a window visible on the screen.
Continue this conversation
New conversation
In the chat you answer the agent you're already talking to.
Difform starts a new Claude Code session, connected to the chat.
Connected agent: %@
Connected agent
-->
Chat
Chat integrata
Dialoga con l'agente usando il pannello chat integrato.
Non disponibile senza finestre: la chat ha bisogno di una finestra visibile sullo schermo.
Continua questa conversazione
Nuova conversazione
Nella chat rispondi all'agente con cui stai già parlando.
Difform avvia una nuova sessione di Claude Code, collegata alla chat.
Agente collegato: 'nome'
Agente collegato

## Prossimi passi

- **Adesso**: le cinque prove della 1.5.0, nella versione completa 1.5.0, e le etichette dei testi della finestra di scelta e della chat.
- **Dopo**: le versioni nuove di Difform passano da qui, una prova per ogni funzione nuova o cambiata, e le etichette dei testi italiani nuovi.
