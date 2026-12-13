# Feedback Difform

Versione **1.15.0**: confronti recenti nella barra degli strumenti e margini con un solo lato caricato.
[il DF](https://difform-feedback.roccobot-b90.workers.dev/feedback).
Commit prodotto su `main`: `c4c593a` (1.15.0, build 24).

La [guida di manutenzione](Feedback-maintenance.md) spiega come prendere in carico il giro.
Giro **1.15.0**: quattro prove nella versione completa scaricata da GitHub oppure installata con `Controlla aggiornamenti…`.
Le etichette dei giri precedenti restano disponibili per la conferma.

| Voce | Stato | Commento dell'utente | Azione successiva |
|---|---|---|---|
| 1.15.0-01 | Non provato | | Attendere il collaudo. |
| 1.15.0-02 | Non provato | | Attendere il collaudo. |
| 1.15.0-03 | Non provato | | Attendere il collaudo. |
| 1.15.0-04 | Non provato | | Attendere il collaudo. |

## 1. Schermata iniziale e pulsante Recenti

Apri un confronto vuoto con `⌘N`. La schermata mostra i due riquadri e le frecce centrali. Clicca sul pulsante Recenti nella barra degli strumenti. L'elenco compare sotto la barra. Clicca fuori per chiuderlo, poi riaprilo e scegli una coppia. Se la finestra è vuota, il confronto si apre lì. Anche File › Confronti recenti apre i confronti.

## 2. Larghezza e azioni dell'elenco

Confronta due file che abbiano nomi brevi. Riapri l'elenco, poi aggiungi un confronto con nomi più lunghi e guarda quanto si allarga. In una finestra stretta, i nomi lunghi possono accorciarsi, lasciando leggibile la fine. Con un clic destro puoi rimuovere una coppia. Se scegli di rimuovere tutti i recenti, la finestra chiede conferma.

## 3. Margini con un solo lato caricato

Carica un solo file di testo in A e verifica la distanza tra la barra dei percorsi e l'inizio dei riquadri. Deve corrispondere alla distanza tra la fine dei riquadri e la barra inferiore. Ripeti con un testo incollato in B. Riduci l'altezza della finestra e controlla che i riquadri restino centrati.

## 4. Riaprire un recente dal connettore

Con una sessione su richiesta attiva, chiedi all'agente di elencare i confronti recenti e riaprirne uno, anche salvato come pacchetto. Il connettore apre il confronto nella modalità che hai scelto all'inizio della sessione.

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

### e-recenti-barra · Pulsante della barra degli strumenti
<!-- chiavi:
Recents
-->
Recenti

## Aggiornamenti recenti

| Funzione | Voce | Richiesta | Riscontro | Esito |
|---|---|---|---|---|
| Nuovo confronto e connettore | 1.14.0-01 | | Tutte le sette prove approvate | Recenti spostati nella barra e margini corretti con un solo lato |

## Prossimi passi

- **Adesso** verifica il nuovo elenco dei recenti, la centratura con un solo lato e la riapertura di un recente dal connettore.
- **Poi** restano da confermare le etichette testuali dei giri precedenti.
