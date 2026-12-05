# Feedback Difform

Versione **1.9.0**: applica il report allegato al giro 1.8.0, le note da A a G e i commenti alle prove 1.7.0-07, -08, -10, -15, -19, -20 e 1.8.0-02.
[il DF](https://difform-feedback.roccobot-b90.workers.dev/feedback).
Commit prodotto su `main`: `e9a9829` (1.9.0, build 17).

Questo è il documento condiviso da tutti gli agenti e le piattaforme.
La [guida di manutenzione](Feedback-maintenance.md) spiega come prenderlo in carico e aggiornarlo.
Giro **1.9.0**: diciannove prove, nella versione completa 1.9.0 scaricata dall'ultima release di GitHub (o arrivata da sola con `Controlla aggiornamenti…`). Del giro 1.8.0 le prove approvate sono chiuse e le etichette sono approvate, con le tue riscritture applicate; le prove che avevi segnato Accettabile o Non approvato tornano qui, riscritte sulle correzioni.

Nel documento interattivo scegli **Tutto OK**, **Accettabile** o **Non approvato**;
nessuna scelta significa **Non provato**. Un secondo clic sulla scelta la cancella.
Nei commenti: Grassetto, Corsivo, Codice inline (`` ` `` / ⌘M) e Link (Cmd+B/I/M/K).
Su desktop: Altro in colonna laterale, coi conteggi in cima. Sotto il campo di Altro ci sono allegati e
formattazione, e sotto ancora i sei comandi: Azzera tutto, Copia il riepilogo (negli
appunti), Esporta e Importa (uno ZIP con risposte e allegati), Salva, Invia. **Etichette testuali** (se presenti) vanno prima dell'archivio.
Il campo del dispositivo resta come l'hai compilato; Altro e allegati liberi si azzerano.
`Invia` rende leggibile il giro senza avviare lavori.

Le etichette testuali di questo giro sono le righe con differenze, l'avviso dell'uscita, i file di prova, la chat dell'agente, la cronologia del pacchetto, i file non leggibili e l'avviso di chiusura.

Le prove 11, 13, 14, 15 e 18 vogliono un agente collegato a Difform col connettore `difform`, per esempio Claude Code. Dopo l'aggiornamento ricollegalo (in Claude Code: `/mcp`, `difform`, `Reconnect`).

| Voce | Stato | Commento dell'utente | Azione successiva |
|---|---|---|---|
| 1.9.0-01 | Non provato | | Attendere il collaudo. |
| 1.9.0-02 | Non provato | | Attendere il collaudo. |
| 1.9.0-03 | Non provato | | Attendere il collaudo. |
| 1.9.0-04 | Non provato | | Attendere il collaudo. |
| 1.9.0-05 | Non provato | | Attendere il collaudo. |
| 1.9.0-06 | Non provato | | Attendere il collaudo. |
| 1.9.0-07 | Non provato | | Attendere il collaudo. |
| 1.9.0-08 | Non provato | | Attendere il collaudo. |
| 1.9.0-09 | Non provato | | Attendere il collaudo. |
| 1.9.0-10 | Non provato | | Attendere il collaudo. |
| 1.9.0-11 | Non provato | | Attendere il collaudo. |
| 1.9.0-12 | Non provato | | Attendere il collaudo. |
| 1.9.0-13 | Non provato | | Attendere il collaudo. |
| 1.9.0-14 | Non provato | | Attendere il collaudo. |
| 1.9.0-15 | Non provato | | Attendere il collaudo. |
| 1.9.0-16 | Non provato | | Attendere il collaudo. |
| 1.9.0-17 | Non provato | | Attendere il collaudo. |
| 1.9.0-18 | Non provato | | Attendere il collaudo. |
| 1.9.0-19 | Non provato | | Attendere il collaudo. |

## 1. La ricerca: pulsanti e conteggio

Apri un confronto e premi `⌘F`. Premi `.*` e `Aa`: attivi sono pieni del colore d'accento col testo bianco, spenti hanno solo il contorno. Restringi la finestra e scrivi una parola che c'è e una che non c'è: il conteggio (`N righe` o `Nessun risultato`) occupa sempre lo stesso spazio, e la riga della ricerca non si sposta.

## 2. I risultati evidenziati

Cerca una parola che compare in più righe: ogni occorrenza ha uno sfondo giallo col testo nero, quelle della riga corrente sono arancioni e la riga corrente ha una barra arancione a sinistra. Passa da un risultato all'altro con le frecce della ricerca: l'arancione si sposta.

## 3. La ricerca in modifica libera

Apri la modifica libera (`⇧⌘⏎`) e cerca una parola: il conteggio conta le righe di A e di B, e le occorrenze sono evidenziate nei due file. Le frecce della ricerca passano da una riga all'altra, prima A e poi B per la stessa riga, e la riga trovata compare un po' sotto il bordo in alto, con la tastiera che resta nel campo della ricerca. Scrivi nei file: le evidenziature seguono il testo. `Sostituisci tutto` cambia il testo nei due file, e la modifica si applica come le altre.

## 4. La modifica libera senza barre

Apri la modifica libera con la mini-mappa visibile: né A né B hanno la barra di scorrimento, e lo scorrimento resta sincronizzato. In `Impostazioni` nascondi la mini-mappa: le due barre tornano.

## 5. Una nota per lato

Su una riga senza note premi `⌘O`, scrivi e premi `⏎`, poi sulla stessa riga premi `⌘P`: nasce la nota di B, e le due note stanno affiancate sopra la stessa riga, ciascuna nella sua metà. Hanno la stessa altezza, lasciano visibili le righe successive e la barra in basso conta due note. Premi di nuovo `⌘O` o `⌘P`: si apre la nota di quel lato, e non ne nasce una terza. Nella vista unificata le due note restano una sopra l'altra.

## 6. Scrivere subito nella nota

Aggiungi quattro o cinque note di seguito con `⌘O` e `⌘P`, su righe diverse e anche lontane: dopo ogni scorciatoia puoi scrivere subito dentro la nota, senza cliccarci.

## 7. La nota attiva

Con tre note in pagina, clicca in una: ha il riempimento più intenso e il contorno più spesso delle altre. Clicca in un'altra nota: l'evidenza passa a quella.

## 8. Le righe nelle diciture

Passa il puntatore sul segno `+` di una riga presente soltanto nel file A. Il suggerimento dice `riga presente solo in A`. Ripeti sul file B e controlla che il suggerimento indichi il lato corretto. Sul segno `~` di una riga modificata compare `riga con differenze tra A e B`.

Apri `Impostazioni` › `Colori` e controlla le tre etichette: `Riga con differenze tra A e B`, `Riga presente solo in A`, `Riga presente solo in B`.

Le descrizioni dei temi distinguono le righe presenti solo nel file A da quelle presenti solo nel file B. Spegni entrambi i pulsanti di modifica e controlla la voce del menu `Cambia modalità (ora: Lettura)`.

## 9. La chiusura con note e modifiche

In un confronto mai salvato aggiungi una nota, modifica una riga senza salvare e chiudi la finestra: compare una scheda sola. Il testo in alto dice che ci sono modifiche in sospeso e che le note si tengono nel pacchetto; la scheda del pacchetto ha il distintivo `Consigliato` e il pulsante `Salva il pacchetto…` al centro; sotto c'è la nota sul pacchetto; sopra la scheda ci sono, da sinistra, `Non salvare` rosso, `Annulla` e `Salva solo i file` giallo. Prova le tre strade: `Salva il pacchetto…` salva e chiude senza altre domande, `Salva solo i file` salva i due file e chiude, `Non salvare` chiude senza salvare niente. Con una nota e nessuna modifica, `Salva solo i file` non c'è.

## 10. Niente inserimento automatico

Fai clic destro in ogni campo di testo che trovi: la ricerca, una nota, la chat, il campo `Vai alla riga`, una riga in modifica, la modifica libera. Guarda anche il menu `Modifica` con la tastiera in ognuno di quei campi: `Inserimento automatico` non c'è mai.

## 11. Lo scorrimento

Apri un confronto lungo, anche solo un centinaio di righe con molte differenze, e dai un colpo di trackpad o di rotellina, in su e in giù, anche con la chat aperta: lo scorrimento inerziale resta fluido fino all'arresto. Il suggerimento sul segno di una riga c'è ancora.

## 12. L'avviso dell'uscita

Chiedi all'agente di lavorare senza finestre, poi premi `⌘Q`. Sotto l'icona nella barra dei menu compare per qualche secondo un fumetto che punta all'icona, con l'avviso in un riquadro colorato: `Difform si chiuderà quando l'agente avrà completato il lavoro in corso (al massimo entro 15 minuti).` Apri il menu dell'icona: il fumetto si chiude, e in fondo al menu c'è lo stesso avviso, nello stesso riquadro, sopra `Esci adesso da Difform`.

## 13. I file di prova

Apri il tour (`Aiuto` › il tour) e passa al confronto dei due file di prova. Modifica una riga e premi `⌘S`: compare `Non è possibile applicare modifiche ai file di prova.`, e i file restano com'erano. Chiudi e riapri il tour: i due file sono quelli originali. Chiedi all'agente di salvare quei file: risponde con un errore.

## 14. Il nome dell'agente

Collega Claude Code e apri la chat: sopra c'è `Agente: Claude Code`. Se puoi, ripeti con Codex: dice `Agente: Codex`.

## 15. La chat in tutte le finestre

Con due confronti aperti in due finestre, chiedi all'agente di aprire la chat: la chat è in tutte e due le finestre, con gli stessi messaggi. Scrivi da una finestra: il messaggio compare anche nell'altra.

## 16. La chiusura della chat

Premi la × della chat: compare `Vuoi davvero terminare la sessione con l'agente?` con `Termina la sessione` e `Annulla`. `Annulla` lascia la chat com'era; `Termina la sessione` la chiude e scollega l'agente.

## 17. La cartella non leggibile

Crea due cartelle: in una metti un file, l'altra lasciala vuota. Sulla cartella col file scegli nel Finder `Archivio` › `Ottieni informazioni` e in `Condivisione e permessi` metti `Nessun accesso` per te. Confronta le due cartelle: la cartella illeggibile è segnata come errore, e il riepilogo dice `1 non leggibile`, mai che le cartelle sono uguali. Rimetti i permessi com'erano.

## 18. L'agente e le note per lato

Chiedi all'agente di aggiungere due note sulla stessa riga dello stesso lato: la seconda è rifiutata, e l'agente lo dice. Chiedigli una nota per lato sulla stessa riga: le due note compaiono affiancate.

## 19. Il salvataggio del pacchetto

Apri un pacchetto `.difform`, modifica una riga, aggiungi una nota e premi `⌘S`: compare `Pacchetto aggiornato`. Chiudi e riapri il pacchetto: la modifica e la nota ci sono, e nella cronologia c'è il passo nuovo.

## Etichette testuali

### e-righe · Le righe con differenze
<!-- chiavi:
~ line with differences between A and B
Line with differences between A and B
Teal for lines that differ, rose for lines only in A, lime for lines only in B.
Blue for lines that differ, red for lines only in A, green for lines only in B.
-->
~ riga con differenze tra A e B
Riga con differenze tra A e B
Verde acqua per le righe diverse, rosa per quelle presenti solo in A, verde lime per quelle presenti solo in B.
Blu per le righe diverse, rosso per quelle presenti solo in A, verde per quelle presenti solo in B.

### e-avviso-uscita · L'avviso dell'uscita
<!-- chiavi:
Difform will quit once the agent finishes its current work (within %d minutes at most).
-->
Difform si chiuderà quando l'agente avrà completato il lavoro in corso (al massimo entro %d minuti).

### e-file-prova · I file di prova
<!-- chiavi:
You can't apply changes to the sample files.
-->
Non è possibile applicare modifiche ai file di prova.

### e-agente · La chat dell'agente
<!-- chiavi:
Agent: %@
Do you really want to end the session with the agent?
End session
-->
Agente: %@
Vuoi davvero terminare la sessione con l'agente?
Termina la sessione

### e-cronologia · La cronologia del pacchetto
<!-- chiavi:
The files are saved, but the package history couldn't be updated.
-->
I file sono salvati, ma non è stato possibile aggiornare la cronologia del pacchetto.

### e-non-leggibili · I file non leggibili
<!-- chiavi:
1 couldn't be read
%d couldn't be read
-->
1 non leggibile
%d non leggibili

### e-chiusura · L'avviso di chiusura
<!-- chiavi:
There are pending changes: choose whether to apply them. Also, notes aren't stored in your documents: save the comparison as a package to keep them.
Recommended
The whole history of edits is applied to the copies in the package, together with the notes.
The original files are never changed.
You can export the copies whenever you like (%@).
The package keeps the notes and the history of the comparison.
Save the files only
-->
Ci sono delle modifiche in sospeso: scegli se applicarle. Inoltre, le note non restano memorizzate nei tuoi documenti: salva il confronto come pacchetto per mantenerle.
Consigliato
L'intera cronologia delle modifiche è applicata alle copie nel pacchetto, insieme alle note.
I file originali non vengono mai modificati.
Puoi esportare le copie quando vuoi (%@).
Il pacchetto conserva le note e la cronologia del confronto.
Salva solo i file

## Prossimi passi

- **Adesso**: le diciannove prove della 1.9.0, nella versione completa 1.9.0, e le etichette testuali.
- **Dopo**: le versioni nuove di Difform passano da qui, una prova per ogni funzione nuova o cambiata, e le etichette dei testi italiani nuovi.
