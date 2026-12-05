# Feedback Difform

Versione **1.8.0**, cumulativa come hai chiesto: il giro 1.7.0 continua qui, e la 1.8.0 aggiunge il doppio clic su ogni riga in Modalità lettura e l'uscita quando un agente sta ancora lavorando.
Prosegue il giro **1.7.0**.
[il DF](https://difform-feedback.roccobot-b90.workers.dev/feedback).
Commit prodotto su `main`: `8509ab2` (1.8.0, build 16).

Questo è il documento condiviso da tutti gli agenti e le piattaforme.
La [guida di manutenzione](Feedback-maintenance.md) spiega come prenderlo in carico e aggiornarlo.
Giro **1.7.0** e **1.8.0**: le ventidue prove della 1.7.0 e le nove della 1.8.0, nella versione completa 1.8.0 scaricata dall'ultima release di GitHub (o arrivata da sola con `Controlla aggiornamenti…`). La 1.8.0 contiene la 1.7.0: le prove della 1.7.0 si fanno nella 1.8.0. Del giro 1.6.2 le prove 2, 4, 5 e 6 sono superate; la 1, coi salti che restavano, torna nelle prove 1, 18 e 20, e la 3 nella 15; le etichette di quel giro sono approvate. Le prove 3, 6, 8, 16 e 18 le hai già viste a schermo il 2 dicembre: qui le ritrovi nella versione pubblicata.

Nel documento interattivo scegli **Tutto OK**, **Accettabile** o **Non approvato**;
nessuna scelta significa **Non provato**. Un secondo clic sulla scelta la cancella.
Nei commenti: Grassetto, Corsivo, Codice inline (`` ` `` / ⌘M) e Link (Cmd+B/I/M/K).
Su desktop: Altro in colonna laterale, coi conteggi in cima. Sotto il campo di Altro ci sono allegati e
formattazione, e sotto ancora i sei comandi: Azzera tutto, Copia il riepilogo (negli
appunti), Esporta e Importa (uno ZIP con risposte e allegati), Salva, Invia. **Etichette testuali** (se presenti) vanno prima dell'archivio.
Il campo del dispositivo resta come l'hai compilato; Altro e allegati liberi si azzerano, salvo in un documento cumulativo, dove restano quelli del giro che prosegue, e le risposte alle prove chiuse escono dalla bozza.
`Invia` rende leggibile il giro senza avviare lavori.

Le etichette testuali di questo giro sono i nomi delle modalità, gli avvisi del salvataggio, i conteggi, le voci e i testi delle note, i segni e i colori, il passo del tour sulla modifica e, nuovi della 1.8.0, i testi dell'uscita con un agente al lavoro.

Le prove 24-30 vogliono un agente collegato a Difform col connettore `difform`, per esempio Claude Code. Dopo l'aggiornamento ricollegalo (in Claude Code: `/mcp`, `difform`, `Reconnect`).

| Voce | Stato | Commento dell'utente | Azione successiva |
|---|---|---|---|
| 1.7.0-01 | Non provato | | Attendere il collaudo. |
| 1.7.0-02 | Non provato | | Attendere il collaudo. |
| 1.7.0-03 | Non provato | | Attendere il collaudo. |
| 1.7.0-04 | Non provato | | Attendere il collaudo. |
| 1.7.0-05 | Non provato | | Attendere il collaudo. |
| 1.7.0-06 | Non provato | | Attendere il collaudo. |
| 1.7.0-07 | Non provato | | Attendere il collaudo. |
| 1.7.0-08 | Non provato | | Attendere il collaudo. |
| 1.7.0-09 | Non provato | | Attendere il collaudo. |
| 1.7.0-10 | Non provato | | Attendere il collaudo. |
| 1.7.0-11 | Non provato | | Attendere il collaudo. |
| 1.7.0-12 | Non provato | | Attendere il collaudo. |
| 1.7.0-13 | Non provato | | Attendere il collaudo. |
| 1.7.0-14 | Non provato | | Attendere il collaudo. |
| 1.7.0-15 | Non provato | | Attendere il collaudo. |
| 1.7.0-16 | Non provato | | Attendere il collaudo. |
| 1.7.0-17 | Non provato | | Attendere il collaudo. |
| 1.7.0-18 | Non provato | | Attendere il collaudo. |
| 1.7.0-19 | Non provato | | Attendere il collaudo. |
| 1.7.0-20 | Non provato | | Attendere il collaudo. |
| 1.7.0-21 | Non provato | | Attendere il collaudo. |
| 1.7.0-22 | Non provato | | Attendere il collaudo. |
| 1.8.0-01 | Non provato | | Attendere il collaudo. |
| 1.8.0-02 | Non provato | | Attendere il collaudo. |
| 1.8.0-03 | Non provato | | Attendere il collaudo. |
| 1.8.0-04 | Non provato | | Attendere il collaudo. |
| 1.8.0-05 | Non provato | | Attendere il collaudo. |
| 1.8.0-06 | Non provato | | Attendere il collaudo. |
| 1.8.0-07 | Non provato | | Attendere il collaudo. |
| 1.8.0-08 | Non provato | | Attendere il collaudo. |
| 1.8.0-09 | Non provato | | Attendere il collaudo. |

## 1. Il ridimensionamento

Apri un confronto di due file lunghi, scorri fino a metà e allarga e stringi la finestra trascinandone il bordo. Le righe vanno a capo subito, senza animazione, e la riga in cima resta al suo posto. Passa dalla modifica guidata alla modifica libera e torna indietro: le altezze delle righe non si animano.

## 2. ⌘↩ e ⇧⌘↩

Seleziona una differenza e premi `⌘↩`: si apre la modifica guidata di quel blocco. Esci, poi premi `⇧⌘↩`: si apre la modifica libera dei due file interi. Le due scorciatoie sono scambiate rispetto alla 1.6.2.

## 3. I numeri di riga

I numeri di riga ci sono sempre, senza un'opzione per toglierli: monospaziati, più piccoli del testo e centrati sulla riga, in tutti e due i temi e con le righe lunghe che vanno a capo.

## 4. Il menu del clic destro

Fai clic destro su una riga col lucchetto chiuso: il menu ha `Copia`, `Cerca con...` e le voci di Difform. Fai clic destro dentro una riga in modifica: ci sono anche `Taglia` e `Incolla`.

## 5. Il clic su una riga diversa

Fai clic in un punto qualunque di una riga diversa, anche lontano dal testo: la sua differenza è selezionata.

## 6. Il lucchetto

Nella barra degli strumenti ci sono due pulsanti: il lucchetto e la modifica libera. Con tutti e due spenti sei in `Modalità lettura`; col lucchetto attivo in `Modifica guidata`; con la matita attiva in `Modifica libera`. Il suggerimento del lucchetto dice sempre `Modifica guidata`, e la voce del menu dice `Cambia modalità (ora: ...)` con la modalità in corso. Fai doppio clic su una riga: il lucchetto si apre e la riga è modificabile. Fai clic fuori, anche sull'altro lato della stessa riga: la modifica è applicata e il lucchetto si richiude. Riapri la casella, scrivi qualcosa e scorri, poi premi il lucchetto o scambia A e B: quello che hai scritto è applicato; solo `Esc` e `Annulla` lo scartano. Dopo il nome del file modificato, nella barra dei percorsi, c'è un pallino colorato, che sparisce quando salvi; una nota non salvata mette un pallino dopo il titolo della finestra. Premi `⌘S`: in basso compare `File A aggiornato`, `File B aggiornato` o `Entrambi i file aggiornati`, e senza modifiche `Nessuna modifica da salvare`. Anche in un pacchetto `.difform` una modifica mette il pallino e aspetta `⌘S`, che la scrive nel pacchetto insieme alle note e dice `Pacchetto aggiornato`; ogni salvataggio è un passo della cronologia del pacchetto. `⌥⌘A` e `⌥⌘B` salvano solo A o solo B, come `⌥⌘1` e `⌥⌘2`. In basso a destra nella casella c'è un pulsante tondo con la spunta, nel colore della riga: applica come `⌘↩`, e sopra di lui il puntatore è una freccia.

## 7. Una nota per riga

Su una riga senza nota premi `⌘O`: la nota nasce su A, anche dove A non ha righe (sopra il punto in cui la riga manca); `⌘P` la mette su B. Su una riga che ha già una nota, `⌘O` e `⌘P` aprono quella nota, e non ne nasce una seconda.

## 8. Da una nota all'altra

Con almeno due note, nella barra in basso compare `Nota 1 di N` con due frecce accanto a `Differenza N di M`. `⌥⌘↓` e `⌥⌘↑`, le frecce e le due voci del menu `Naviga` passano da una nota all'altra. Nella mini-mappa ogni nota è un pallino ambra semplice, senza anello, al centro fra le due colonne.

## 9. I blocchi

Apri i due file del tour (`Aiuto` › il tour, o un confronto qualunque con più righe diverse di seguito). Nel modo normale le righe diverse consecutive sono una differenza sola: `⌘↓` salta tutto il blocco, e copiarla in A o in B copia l'intero blocco. Attiva `Confronto riga per riga`: ogni riga diventa una differenza.

## 10. I segni e i colori

Una riga che c'è solo in A ha il segno `+` dal lato di A ed è rossa; una che c'è solo in B ha il `+` dal lato di B ed è verde. Passa il puntatore sul segno: il suggerimento dice `riga aggiunta in A: in B non c'è` (o il contrario). In `Impostazioni` › `Colori` le righe dei colori e le descrizioni dei temi parlano di righe aggiunte in A e in B. Nella vista unificata restano `-` e `+`.

## 11. I conteggi in righe

Sotto il titolo: `N righe solo in A, N righe solo in B, N differenze`, dove l'ultimo numero conta le differenze con righe diverse. Attiva `Confronto riga per riga`: l'ultimo diventa `N righe diverse`.

## 12. La modifica libera

Apri la modifica libera (`⇧⌘↩`): i due file hanno i numeri di riga e ogni riga ha il colore del suo tipo, a tutta larghezza. Scrivi una riga nuova: dopo un attimo il colore si aggiorna. Metti il cursore su una riga diversa e premi `⌃⌘→`: la differenza sotto il cursore, tutto il blocco, è copiata in B e il cursore resta dov'era; `⌃⌘←` copia in A. `⌃⌘↓` e `⌃⌘↑` portano il cursore alla differenza successiva e alla precedente, come le frecce della barra in basso, dove compare `Differenza N di M`. Scorri un file: l'altro si porta sulla riga che corrisponde a quella in cima. La mini-mappa mostra le differenze e sposta tutti e due i file; il conteggio sotto il titolo segue quello che scrivi; i numeri di riga delle differenze sono in grassetto, nel colore della differenza; dove all'altro file mancano righe c'è una linea sottile. La riga del cursore ha una fascia chiara e il numero in evidenza, nell'editor che ha la tastiera.

## 13. I recenti coi pacchetti

Salva un confronto come pacchetto (`.difform`) e torna alla schermata iniziale: fra i recenti il pacchetto ha un riquadro suo, con l'icona della scatola, il nome al centro e i due file più piccoli sotto, separati da `↔︎`. Un clic lo riapre come pacchetto. Lo stesso nel menu `File` › `Confronti recenti`.

## 14. I .dre senza note

Salva un confronto con una nota come riferimento (`.dre`), chiudi e riapri il `.dre`: la nota non c'è. La mezza scheda dei riferimenti dice `senza le note`. In un `.dre` aperto aggiungi una nota e chiudi: compare `Vuoi chiudere i file?` con il solo pacchetto.

## 15. La chiusura con note

In un confronto mai salvato aggiungi una nota e chiudi: il sottotitolo va a capo dopo la prima frase, `Annulla` e `Chiudi` rosso sono sopra la scheda, interi, e la scheda propone il solo pacchetto, col pulsante `Salva il pacchetto…` al centro.

## 16. La chat di lato

Apri la chat dell'agente: è sempre di lato, dal lato opposto alla mini-mappa (a sinistra se la mini-mappa è nascosta), e la linea che la separa comincia dall'altezza della barra dei percorsi, senza attraversare la barra del titolo. Trascina quella linea: la chat si allarga e si stringe. Nel campo della chat `⇧⏎` va a capo, `⏎` invia, e `⌘↩` e `⇧⌘↩` non fanno niente. In una finestra ancora senza file la chat arriva sotto la barra del titolo: i messaggi che ci scorrono sotto passano dietro un vetro satinato, e il titolo si legge.

## 17. La mini-mappa nelle Impostazioni

La posizione della mini-mappa (destra, sinistra, nascosta) si sceglie solo in `Impostazioni`: nella barra e nel menu `Vista` non ci sono più il pulsante e le voci per spostarla.

## 18. Le voci delle note nel menu

Fai clic destro su una riga senza nota: c'è `Aggiungi una nota`, che la mette dal lato su cui hai fatto clic. Su una riga con la nota c'è `Modifica la nota`. Non ci sono più `Evidenzia in una nuova nota` né `Aggiungi alla nota`. Aggiungi una nota a metà della finestra, scrivi e premi `⏎`, poi toglila: le righe sopra restano ferme, senza un salto nemmeno per un attimo.

## 19. Niente inserimento automatico

Nel menu `Modifica` e in ogni menu del clic destro non c'è la voce `Inserimento automatico` di macOS.

## 20. Lo scorrimento

Apri un confronto lungo e dai un colpo di trackpad o di rotellina: lo scorrimento inerziale resta fluido fino all'arresto, in su e in giù, anche con la chat aperta.

## 21. Il passo del tour sulla modifica

Apri il tour fino al terzo passo: dice che all'inizio i file sono in modalità lettura, col lucchetto chiuso, e nessuna riga del riquadro comincia o finisce con una parola sola, in italiano e in inglese.

## 22. L'aggiornamento

Nella 1.6.2 scegli `Difform` › `Controlla aggiornamenti…`: la finestra propone la 1.7.0, e le note sono una pagina pulita nella lingua del Mac, senza il piè di pagina di GitHub e senza l'elenco dei file. Installa l'aggiornamento: Difform si riapre nella 1.7.0.

## 23. Il doppio clic su una riga uguale

In `Modalità lettura`, col lucchetto e la matita spenti, fai doppio clic su una riga uguale nei due file: il lucchetto si apre e la riga è modificabile, come succede con una riga diversa. Fai clic fuori: la modifica è applicata e il lucchetto si richiude.

## 24. L'uscita con un agente al lavoro

Chiedi all'agente di lavorare senza finestre (modalità senza finestre) o di aprire un confronto fuori dallo schermo, poi premi `⌘Q`. Le finestre spariscono, l'icona nel Dock se ne va e resta l'icona nella barra dei menu: il suo menu dice `Difform si chiude quando l'agente ha finito, entro 15 minuti` e ha `Esci adesso da Difform`. Chiedi all'agente di chiudere il confronto o di uscire dalla modalità senza finestre: entro pochi secondi Difform si chiude da solo e l'icona nella barra dei menu sparisce.

## 25. Esci adesso da Difform

Ripeti l'uscita della prova 24 e scegli `Esci adesso da Difform` dal menu dell'icona nella barra dei menu: Difform si chiude subito.

## 26. I 15 minuti

Ripeti l'uscita della prova 24 e lascia l'agente al lavoro: dopo 15 minuti Difform si chiude da solo, senza chiedere niente.

## 27. I 15 minuti con la chat aperta

Apri la chat dell'agente, dagli un lavoro lungo e premi `⌘Q`. Dopo 15 minuti, se la chat è ancora aperta, l'icona torna nel Dock e rimbalza, e compare `Vuoi lasciar lavorare l'agente per altri 15 minuti?`, col testo sotto e i pulsanti `Lascialo continuare` e `Esci da Difform`. `Lascialo continuare` fa sparire di nuovo l'icona dal Dock e dà all'agente altri 15 minuti; `Esci da Difform` chiude subito. Se non rispondi, Difform si chiude dopo altri 15 minuti.

## 28. Riaprire Difform durante l'attesa

Ripeti l'uscita della prova 24, poi riapri Difform dal Finder o dal Launchpad prima che si chiuda: torna com'era prima dell'uscita, con l'icona nel Dock e le finestre, e non si chiude più da solo.

## 29. Niente riaperture dopo l'uscita

Esci da Difform con `⌘Q`, senza agenti al lavoro. Chiedi all'agente di aprire un confronto: Difform resta chiuso, e l'agente ti dice che l'hai chiuso tu e ti chiede se riaprirlo. Rispondi di sì: l'agente avvia una sessione (`start_session`) e Difform si riapre. Anche il comando `difform` nel Terminale e il Finder lo riaprono come sempre.

## 30. Il collegamento non apre Difform

Con Difform chiuso, ricollega il connettore nell'agente (in Claude Code: `/mcp`, `difform`, `Reconnect`): il collegamento riesce e Difform resta chiuso.

## 31. La chat su Sonnet

Apri la chat dell'agente e chiedigli quale modello usa: risponde Sonnet.

## Etichette testuali

### e-naviga-note · Le note nella barra e nel menu
<!-- chiavi:
Previous note
Next note
Note %d of %d
1 note
%d notes
-->
Nota precedente
Nota successiva
Nota %d di %d
1 nota
%d note

### e-conteggi · I conteggi in righe
<!-- chiavi:
1 line only in A
%d lines only in A
1 line only in B
%d lines only in B
1 changed line
%d changed lines
-->
1 riga solo in A
%d righe solo in A
1 riga solo in B
%d righe solo in B
1 riga diversa
%d righe diverse

### e-differenze · Il conteggio delle differenze
<!-- chiavi:
1 difference
%d differences
-->
1 differenza
%d differenze

### e-guidata · Le tre modalità
<!-- chiavi:
Read-only mode
Guided editing
Free editing
Guided editing of the selected difference
Change mode (now: %@)
-->
Modalità lettura
Modifica guidata
Modifica libera
Modifica guidata della differenza selezionata
Cambia modalità (ora: %@)

### e-salvataggio · Gli avvisi del salvataggio
<!-- chiavi:
File A updated
File B updated
Both files updated
Package updated
No changes to save
-->
File A aggiornato
File B aggiornato
Entrambi i file aggiornati
Pacchetto aggiornato
Nessuna modifica da salvare

### e-note-menu · Le voci delle note
<!-- chiavi:
Add a note
Edit the note
-->
Aggiungi una nota
Modifica la nota

### e-chat · La larghezza della chat
<!-- chiavi:
Chat width
-->
Larghezza della chat

### e-segni · I suggerimenti del segno +
<!-- chiavi:
%@ line added in A: B doesn't have it
%@ line added in B: A doesn't have it
-->
%@ riga aggiunta in A: in B non c'è
%@ riga aggiunta in B: in A non c'è

### e-colori · Le righe dei colori e i temi
<!-- chiavi:
Line added in A
Line added in B
Teal for changed lines, rose for lines added in A, lime for lines added in B.
Blue for changed lines, red for lines added in A, green for lines added in B.
-->
Riga aggiunta in A
Riga aggiunta in B
Verde acqua per le righe diverse, rosa per quelle aggiunte in A, verde lime per quelle aggiunte in B.
Blu per le righe diverse, rosso per quelle aggiunte in A, verde per quelle aggiunte in B.

### e-riga-per-riga · Il confronto riga per riga e i blocchi
<!-- chiavi:
Every changed line is a difference of its own: three changed lines in a row count as three.
If you want several consecutive different lines to count each as a change of its own instead of one block, turn on the line-by-line comparison. You can also choose how to treat trailing spaces, whether to collapse long runs of equal lines in the view, and whether long lines wrap.
-->
Ogni riga diversa è una differenza a sé: tre righe diverse di seguito contano come tre.
Se vuoi che più righe diverse consecutive contino ciascuna come una modifica a sé anziché come un blocco unico, attiva il confronto riga per riga. Puoi anche decidere come valutare gli spazi in fondo, se comprimere nella vista molte righe uguali, se le righe lunghe devono andare a capo.

### e-tour-modifica · Il passo del tour sulla modifica
<!-- chiavi:
At first both files are in read-only mode, with the lock closed {lock.fill}. Double-click a line or\U00A0press\U00A0%@ to edit it: the lock opens\U00A0{lock.open.fill} and closes again when you're\U00A0done. Click {square.and.pencil} or\U00A0press\U00A0%@ to\U00A0enter free\U00A0editing. %@\U00A0confirms the changes. With\U00A0the\U00A0buttons beside a difference, or %@ %@, you copy A's version into B or\U00A0the\U00A0other way round.
-->
All'inizio i file sono in modalità lettura, col lucchetto chiuso. Con un doppio clic su una riga o %@ la modifichi: il lucchetto si apre e si richiude quando hai finito. Con un clic su (icona) o %@ entri in modalità modifica libera. %@ conferma le modifiche. Con i pulsanti contestuali o %@ %@ copi la versione di A in B o viceversa.

### e-note-pacchetto · Le note solo nel pacchetto
<!-- chiavi:
Notes are temporary jottings and aren't saved in the text files. To keep them from one session to the next, save the comparison as a package (.difform). Click **Save comparison** and choose the package.
The notes won't be saved.\nSave the comparison as a package to keep them.
A small file that stores\nthe paths of A and B, without the notes.
Open %@
-->
Le note sono appunti temporanei e non si salvano nei file di testo. Se vuoi che restino memorizzate tra una sessione e l'altra, salva il confronto come pacchetto (.difform). Clicca su **Salva il confronto** e scegli il pacchetto.
Le note non saranno salvate.
Salva il confronto come pacchetto per mantenerle.
Un piccolo file che memorizza i percorsi di A e B, senza le note.
Apri %@

### e-non-salvato · Il pallino delle modifiche
<!-- chiavi:
Unsaved changes
-->
Modifiche non salvate

### e-uscita · L'uscita con un agente al lavoro
<!-- chiavi:
Let the agent work for another %d minutes?
You quit Difform %d minutes ago, and the agent in the chat hasn't finished. If you quit now, its work stops.
Let it go on
Difform quits when the agent is done, within %d minutes
Quit Difform now
-->
Vuoi lasciar lavorare l'agente per altri %d minuti?
Hai chiuso Difform %d minuti fa e l'agente della chat non ha ancora finito. Se esci adesso, il suo lavoro si interrompe.
Lascialo continuare
Difform si chiude quando l'agente ha finito, entro %d minuti
Esci adesso da Difform

## Prossimi passi

- **Adesso**: le ventidue prove della 1.7.0 e le nove della 1.8.0, nella versione completa 1.8.0, e le etichette testuali.
- **Dopo**: le versioni nuove di Difform passano da qui, una prova per ogni funzione nuova o cambiata, e le etichette dei testi italiani nuovi.
