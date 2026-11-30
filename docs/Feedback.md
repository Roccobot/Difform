# Feedback Difform

Versione **1.3.1**: il passo 3 del tour più largo e coi lucchetti centrati; dalla 1.3.0 restano gli aggiornamenti automatici, un file che sparisce, la scheda `Colori`, la matita della modifica libera, il tour di benvenuto, e gli agenti che lavorano senza finestre o fotografano Difform.
Prosegue il giro **1.0**.
[il DF](https://difform-feedback.roccobot-b90.workers.dev/feedback).
Commit prodotto su `main`: `57b46d9` (1.3.1, build 7).

Questo è il documento condiviso da tutti gli agenti e le piattaforme.
La [guida di manutenzione](Feedback-maintenance.md) spiega come prenderlo in carico e aggiornarlo.
Giro **1.3.1**, cumulativo: una prova della 1.3.1, le sette delle versioni dalla 1.1 alla 1.3.0 e le quattro della 1.0 ancora aperte, nella versione completa scaricata dall'ultima release di GitHub.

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
| 1.3.1-01 | Non provato | | Attendere il collaudo. |
| 1.3.0-01 | Non provato | | Attendere il collaudo. |
| 1.3.0-02 | Non provato | | Attendere il collaudo. |
| 1.3.0-03 | Non provato | | Attendere il collaudo. |
| 1.3.0-04 | Non provato | | Attendere il collaudo. |
| 1.3.0-05 | Non provato | | Attendere il collaudo. |
| 1.3.0-06 | Non provato | | Attendere il collaudo. |
| 1.3.0-07 | Non provato | | Attendere il collaudo. |
| 1.0-01 | Non provato | | Attendere il collaudo. |
| 1.0-02 | Non provato | | Attendere il collaudo. |
| 1.0-03 | Non provato | | Attendere il collaudo. |
| 1.0-04 | Non provato | | Attendere il collaudo. |

## 1. Il passo 3 del tour

Nel menu `Aiuto` scegli `Mostra il tour` e vai al passo 3, in italiano e in inglese (la lingua si cambia con `⇧⌘L`). Il riquadro è più largo degli altri passi: la prima riga italiana arriva a `aperto 🔓 o ⇧⌘↩`, quella inglese a `⇧⌘↩`. I due lucchetti sono centrati sul testo come la matita e i tasti. Il testo italiano è un paragrafo solo, senza a capo prima di `Con i pulsanti contestuali`, e i due tasti di copia sono sulla stessa riga.

## 2. Gli aggiornamenti automatici

La tua copia è già passata da sola dalla 1.2.2 alla 1.3.0: qui resta il comando a mano. Nel menu `Difform` scegli `Controlla aggiornamenti…`: si apre la finestra degli aggiornamenti, che dice che hai già l'ultima versione.

## 3. Un file che sparisce

Apri un confronto fra i due file della cartella `~/Developer/_TestFiles/Difform/Assenza`, `Lettera.txt` e `Lettera-bozza.txt`, trascinandoli insieme sulla finestra. Poi nel Finder rinomina `Lettera-bozza.txt` e torna su Difform: `Lettera.txt` resta aperto sulla sua metà, e l'altra metà, vuota, dice `Il file 'Lettera-bozza.txt' non è più disponibile.` col pulsante `Riprova`. Ridai al file il suo nome e premi `Riprova`: il confronto torna com'era. Se vuoi, prova lo stesso con una delle due cartelle di `~/Developer/_TestFiles/Difform/Cartelle`, confrontate fra loro.

## 4. La scheda Colori

In `Impostazioni` la scheda che fino alla 1.0 si chiamava `Tema` ora si chiama `Colori`, e in cima ha il paragrafo che la spiega. Scegli un'altra combinazione di colori e muovi il suo selettore di intensità: cambiano i colori dell'interfaccia e delle righe evidenziate nella finestra di confronto.

## 5. La matita della modifica libera

Nella barra in alto della finestra di confronto, accanto ai due lucchetti, il pulsante della modifica libera mostra un quadrato con una matita, con lo stesso peso dei lucchetti. Premilo: entri in modalità modifica libera.

## 6. Il tour di benvenuto

Nel menu `Aiuto` scegli `Mostra il tour`. I riquadri dei passi sono più larghi; il terzo passo si legge come un paragrafo solo, con le icone dei lucchetti e della matita e i tasti accanto alle parole che li nominano; il quarto non copre gli interruttori che spiega. Poi usa solo la tastiera: Invio passa al passo successivo; Tab e Maiusc-Tab si spostano fra `Chiudi`, `Indietro` e `Avanti`, e Invio o la barra spaziatrice premono quello scelto. Ogni passo parte da `Avanti`.

## 7. Un agente che lavora senza finestre

Chiedi a un agente collegato a Difform, per esempio Claude Code, di confrontare i due file di `~/Developer/_TestFiles/Difform/Assenza`. Prima di cominciare ti chiede come vuoi lavorare: scegli la modalità senza finestre. Il confronto non compare sullo schermo, e nella barra dei menu compare l'icona di Difform. Il suo menu dice `Un agente sta usando Difform senza finestre` ed elenca il confronto: sceglilo, oppure scegli `Mostra e segui dal vivo`. Il confronto viene davanti, e l'agente prosegue dal vivo, con `Un agente è al lavoro: non fare modifiche manuali.` nella barra in basso. Quando l'agente ha finito, l'icona sparisce.

## 8. Le fotografie e gli strumenti nuovi degli agenti

Chiedi all'agente, anche in modalità senza finestre, di fotografare il confronto e la scheda `Colori` delle Impostazioni: le immagini corrispondono a quello che vedresti a schermo. Poi chiedigli di ricaricare il confronto, come fa `Riprova` (lo strumento `reload_comparison`), e di controllare gli aggiornamenti (`check_for_updates`): si apre la finestra degli aggiornamenti.

## 9. Sostituire un lato

Apri un confronto fra due file, poi trascina un terzo file di testo dal Finder su uno dei due lati: il file nuovo prende il posto di quello, e l'altro lato resta com'era. Poi modifica un lato senza salvare (sblocca il file col lucchetto o con la matita) e trascina un altro file su quel lato: prima della sostituzione compare l'avviso `Stai per aggiungere ... al posto di ..., che sarà chiuso: vuoi salvare le sue modifiche?`. Prova le sue scelte: salvando, il file modificato su disco ha le tue modifiche; senza salvare, resta com'era.

## 10. Più di due file trascinati insieme

Trascina tre file di testo insieme sulla finestra: di serie non si carica niente, e compare `Nessun file caricato. Trascina solo 1 o 2 file per volta.`. Poi in `Impostazioni` › `Generali`, alla voce `Trascinamento di più di due file`, scegli `Carica i primi 2 file` e rifallo: si caricano due file come A e B, scelti secondo il secondo menu della voce (`Selezione`, `Nome` o `Data`), e il terzo resta fuori.

## 11. Chiudere un pannello

In `Impostazioni` › `Generali` accendi `Apri i confronti in pannelli della stessa finestra` e apri due confronti: finiscono nella stessa finestra, come pannelli. Apri il menu `File`: la voce con `⌘W` si chiama `Chiudi il pannello`, e chiude solo il pannello in primo piano. Con un pannello solo la stessa voce si chiama `Chiudi la finestra`. Con più pannelli c'è anche `Chiudi la finestra` con `⇧⌘W`, che li chiude tutti.

## 12. Le associazioni dei file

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
All'inizio i file sono in sola lettura 🔒. Con un clic sul lucchetto aperto 🔓 o [tasto] passi alla modalità semi-manuale. Con un clic su ✏️ o [tasto] entri in modalità modifica libera. [tasto] conferma le modifiche. Con i pulsanti contestuali o [tasto] [tasto] copi la versione di A in B o viceversa.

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

- **Adesso**: la prova della 1.3.1, le sette della 1.3.0 e le quattro della 1.0, nella versione completa 1.3.1, e le etichette dei testi italiani nuovi dalla 1.1 alla 1.3.0.
- **Dopo**: le versioni nuove di Difform passano da qui, una prova per ogni funzione nuova o cambiata, e le etichette dei testi italiani nuovi.
