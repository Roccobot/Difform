# Feedback Difform

Versione **1.0**, il primo giro: quattro funzioni della 1.0 che nessuno ha ancora visto a schermo.
[il DF](https://difform-feedback.roccobot-b90.workers.dev/feedback).

Questo è il documento condiviso da tutti gli agenti e le piattaforme.
La [guida di manutenzione](Feedback-maintenance.md) spiega come prenderlo in carico e aggiornarlo.
Giro **1.0**: quattro prove, nella versione completa scaricata dall'ultima release di GitHub.

Nel documento interattivo scegli **Tutto OK**, **Accettabile** o **Non approvato**;
nessuna scelta significa **Non provato**. Un secondo clic sulla scelta la cancella.
Nei commenti: Grassetto, Corsivo, Codice inline (`` ` `` / ⌘M) e Link (Cmd+B/I/M/K).
Su desktop: Altro in colonna laterale, coi conteggi in cima. Sotto il campo di Altro ci sono allegati e
formattazione, e sotto ancora i sei comandi: Azzera tutto, Copia il riepilogo (negli
appunti), Esporta e Importa (uno ZIP con risposte e allegati), Salva, Invia. **Etichette testuali** (se presenti) vanno prima dell'archivio.
Il campo del dispositivo resta come l'hai compilato; Altro e allegati liberi si azzerano, salvo in un documento cumulativo, dove restano quelli del giro che prosegue, e le risposte alle prove chiuse escono dalla bozza.
`Invia` rende leggibile il giro senza avviare lavori.

Per avere subito un confronto aperto c'è `File` › `Carica i file di prova`. Per le prove coi trascinamenti servono anche tre o quattro file di testo qualsiasi, nel Finder.

Le etichette testuali di questo giro sono i testi italiani nuovi o cambiati dalla 1.1 alla 1.3.0, già pubblicati e mai passati da qui.

| Voce | Stato | Commento dell'utente | Azione successiva |
|---|---|---|---|
| 1.0-01 | Non provato | | Attendere il collaudo. |
| 1.0-02 | Non provato | | Attendere il collaudo. |
| 1.0-03 | Non provato | | Attendere il collaudo. |
| 1.0-04 | Non provato | | Attendere il collaudo. |

## 1. Sostituire un lato

Apri un confronto fra due file, poi trascina un terzo file di testo dal Finder su uno dei due lati: il file nuovo prende il posto di quello, e l'altro lato resta com'era. Poi modifica un lato senza salvare (sblocca il file col lucchetto o con la matita) e trascina un altro file su quel lato: prima della sostituzione compare l'avviso `Stai per aggiungere ... al posto di ..., che sarà chiuso: vuoi salvare le sue modifiche?`. Prova le sue scelte: salvando, il file modificato su disco ha le tue modifiche; senza salvare, resta com'era.

## 2. Più di due file trascinati insieme

Trascina tre file di testo insieme sulla finestra: di serie non si carica niente, e compare `Nessun file caricato. Trascina solo 1 o 2 file per volta.`. Poi in `Impostazioni` › `Generali`, alla voce `Trascinamento di più di due file`, scegli `Carica i primi 2 file` e rifallo: si caricano due file come A e B, scelti secondo il secondo menu della voce (`Selezione`, `Nome` o `Data`), e il terzo resta fuori.

## 3. Chiudere un pannello

In `Impostazioni` › `Generali` accendi `Apri i confronti in pannelli della stessa finestra` e apri due confronti: finiscono nella stessa finestra, come pannelli. Apri il menu `File`: la voce con `⌘W` si chiama `Chiudi il pannello`, e chiude solo il pannello in primo piano. Con un pannello solo la stessa voce si chiama `Chiudi la finestra`. Con più pannelli c'è anche `Chiudi la finestra` con `⇧⌘W`, che li chiude tutti.

## 4. Le associazioni dei file

In `Impostazioni` › `Integrazioni`, in fondo, c'è la sezione `Associazioni dei file`. Premi `Verifica associazioni`: dice se i file `.dre` e `.difform` si aprono con Difform, o con quale altra app. Se un tipo si apre con un'altra app, `Usa Difform` lo riporta a Difform, e un doppio clic su un file di quel tipo nel Finder lo apre in Difform. Dimmi anche se nel Finder l'icona dei file `.difform` è quella di Difform o una generica.

## Etichette testuali

### e-Colors · I colori dell'interfaccia
<!-- chiavi:
Choose the color scheme for Difform's interface and for the highlighted lines. Each scheme has its own intensity slider.
-->
Colori
Scegli la combinazione di colori per l'interfaccia di Difform e per le righe evidenziate. Ogni combinazione ha il proprio selettore di intensità.

### e-Agent · L'agente che usa Difform
<!-- chiavi:
An agent is using Difform out of sight
Show and watch live
-->
Agente
Un agente sta usando Difform senza finestre
Mostra e segui dal vivo

### e-aggiornamenti · Il controllo degli aggiornamenti
<!-- chiavi:
Check for updates…
-->
Controlla aggiornamenti…

### e-modifica · La spiegazione dei modi di modifica
<!-- chiavi:
At first both files are read-only {lock.fill}. Click the open lock\U00A0{lock.open.fill} or\U00A0press\U00A0%@ to switch to semi-manual\U00A0mode. Click {square.and.pencil} or\U00A0press\U00A0%@ to\U00A0enter free\U00A0editing. %@\U00A0confirms the changes. With\U00A0the\U00A0buttons beside a difference, or %@ %@, you copy A's version into B or\U00A0the\U00A0other way round.
-->
All'inizio i file sono in sola lettura 🔒. Con un clic sul lucchetto aperto 🔓 o [tasto] passi alla modalità semi-manuale. Con un clic su ✏️ o [tasto] entri in modalità modifica libera. [tasto] conferma le modifiche.
Con i pulsanti contestuali o [tasto] [tasto] copi la versione di A in B o viceversa.

### e-file · Gli avvisi sui file
<!-- chiavi:
%@ seems to be unreadable.\nCheck that you have access to the file and to the folder that contains it.
The file %@ is no longer available.
The folder %@ is no longer available.
The text encoding of %@ couldn't be detected.
-->
'nome' sembra illeggibile.
Verifica di avere accesso al file e alla cartella che lo contiene.
Il file 'nome' non è più disponibile.
La cartella 'nome' non è più disponibile.
Non è stato possibile rilevare la codifica del testo di 'nome'.

## Prossimi passi

- **Adesso**: le quattro prove di questo giro, nella versione completa 1.0.
- **Dopo**: le versioni nuove di Difform passano da qui, una prova per ogni funzione nuova o cambiata, e le etichette dei testi italiani nuovi.
