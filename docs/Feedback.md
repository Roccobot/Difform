# Feedback Difform

Versione **1.14.0**: schermata del nuovo confronto e connettore su richiesta.
[il DF](https://difform-feedback.roccobot-b90.workers.dev/feedback).
Commit prodotto su `main`: `385484d` (1.14.0, build 23).

Questo è il documento condiviso da tutti gli agenti e le piattaforme.
La [guida di manutenzione](Feedback-maintenance.md) spiega come prenderlo in carico e aggiornarlo.
Giro **1.14.0**: sette prove nella versione completa scaricata da GitHub oppure installata con `Controlla aggiornamenti…`.
Le etichette del giro precedente restano disponibili per la conferma.

| Voce | Stato | Commento dell'utente | Azione successiva |
|---|---|---|---|
| 1.14.0-01 | Non provato | | Attendere il collaudo. |
| 1.14.0-02 | Non provato | | Attendere il collaudo. |
| 1.14.0-03 | Non provato | | Attendere il collaudo. |
| 1.14.0-04 | Non provato | | Attendere il collaudo. |
| 1.14.0-05 | Non provato | | Attendere il collaudo. |
| 1.14.0-06 | Non provato | | Attendere il collaudo. |
| 1.14.0-07 | Non provato | | Attendere il collaudo. |

## 1. Riquadri e confronto recente

Apri un confronto vuoto con `⌘N`. Controlla che il badge di A sia blu, quello di B viola e i confronti recenti petrolio. Passa il puntatore su ciascun riquadro. Cambia la superficie interna, mentre il bordo resta neutro fino al clic. Dopo il clic il bordo diventa più spesso e più vivo. Ripeti in tema chiaro e scuro.

## 2. Ridimensionare la finestra

Parti dalla schermata vuota e riduci prima la larghezza e poi l'altezza della finestra. I due riquadri mantengono lo stesso margine laterale e le due frecce restano al centro. I comandi per scegliere e incollare restano accessibili anche quando la disposizione si compatta.

## 3. Scegliere il lato per incollare

Copia una riga di testo da un'altra app. In un confronto vuoto clicca sulla superficie di B, porta il puntatore sulla superficie di A e premi `⌘V`. Il testo va su B. In un altro confronto vuoto ripeti con A selezionato e il puntatore su B. Poi clicca nel campo di un lato e fuori dal campo. Il bordo del campo perde il segno di fuoco, mentre il riquadro cliccato indica la destinazione dell'incolla.

## 4. Trascinare uno o due file

Trascina un file di testo dal Finder sul riquadro B. La sua anteprima compare su B. Apri un confronto vuoto e trascina insieme due file di testo, prima su un riquadro e poi sull'icona di Difform nel Dock. In entrambi i casi si apre il confronto tra i due file. Puoi usare due file tuoi oppure crearne due di prova.

## 5. Riconoscere i lati nel confronto

Apri due testi con una riga in comune e una diversa, anche incollandoli. Controlla i colori del testo in vista affiancata e unificata, poi apri un editor in modifica limitata e uno in modifica libera. Il testo riprende il colore del lato. Gli sfondi delle aggiunte e delle rimozioni restano leggibili in tema chiaro e scuro.

## 6. Aprire il connettore su richiesta

Con Difform appena aperta, cerca `difform-mcp` in Monitoraggio Attività. Poi apri Impostazioni, Integrazioni, e usa il comando della singola sessione Claude Code, oppure avvia il client configurato per Difform. Chiedi all'agente di aprire una sessione. Difform ti lascia scegliere copia e modalità. Prova anche la copia separata e verifica che la tua finestra rimanga al suo posto.

## 7. Chiudere il connettore

Con una sessione attiva, chiedi all'agente di terminarla. Il processo `difform-mcp` scompare da Monitoraggio Attività. Ripeti chiudendo il client direttamente. Puoi avviare un'altra sessione su richiesta. Se lasci semplicemente inattivo un connettore, attendi due minuti dall'ultimo comando per vederlo uscire.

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

### e-nuovo-confronto · Trascinare insieme due file
<!-- chiavi:
Two files at once also work here or on the Dock icon.
-->
Anche due file insieme, qui o sull'icona nel Dock.

## Aggiornamenti recenti

| Funzione | Voce | Richiesta | Riscontro | Esito |
|---|---|---|---|---|
| Testo al volo e ritocchi precedenti | 1.13.0-01 | | Tutte le undici prove approvate | |

## Prossimi passi

- **Adesso** verifica la schermata del nuovo confronto e il ciclo del connettore su richiesta.
- **Poi** restano da confermare le etichette testuali dei due giri.
