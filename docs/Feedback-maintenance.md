# Manutenzione del documento di feedback di Difform

Questa guida vale per qualsiasi agente e piattaforma di sviluppo. Il documento condiviso
è [Feedback Difform](https://difform-feedback.roccobot-b90.workers.dev/feedback).
Il sistema è quello di Aomidori, a sua volta copiato da AIV, dove il proprietario ne ha confermato
il funzionamento completo il 1 ottobre 2026; per Difform il primo giro è quello della 1.0.
Gli agenti mantengono lo stesso codice e indirizzo; recuperano il giro completo soltanto
dopo il via esplicito del proprietario in chat.
Non occorre una sessione Claude autenticata per aggiornare questo documento.

## Prima di prendere in carico il lavoro

1. Leggi `AGENTS.md`, `Rules.md` e il brief unico `Roccobot/tools/.memo/LATEST.md`.
   Il brief contiene richieste ancora aperte, priorità e riscontri da elaborare.
2. Allinea `main` con `git fetch origin main` e confronta i ref prima di modificare file.
   Conserva le modifiche già presenti nella copia di lavoro.
3. Leggi questa guida e, se tocchi il servizio, [la guida cloud](../cloud/feedback/README.md).
4. Distingui la manutenzione del documento dal collaudo dell'app: approvare la pagina
   non approva automaticamente le funzioni dell'app. Elabora le risposte solo dopo la
   consegna del giro completo da parte del proprietario.

## Chi se ne occupa

La titolarità segue l'area di competenza (`Roccobot.md` § '📋 Una sessione titolare per repo:
registro e annuncio'). Di norma la manutenzione e gli aggiornamenti del funzionamento sono della
sessione dell'infrastruttura, `Tools`: editor, pagina, generatore, prove, servizio cloud e questa
guida. La pubblicazione dei giri è della sessione del prodotto, qui `Difform | Aomidori`, che
scrive le voci del giro in `Feedback.md`, rigenera, controlla e pubblica il DF della sua versione,
coi passi descritti qui sotto.
- **Una richiesta di Rocco la fa la sessione che la riceve, se è libera**: anche un intervento sul
  funzionamento di questo DF, fatto alla sessione del prodotto, lo fa lei. Passa a `Tools` solo se
  la sessione è impegnata in altre attività o se la modifica riguarda un'altra area (un'altra app,
  un altro sito, un altro servizio).
- **Una modifica al funzionamento vale per tutti i DF**, quelli di AIV, di Aomidori (Mac e Android)
  e di Difform: chi la fa la porta anche negli altri se ne ha gli strumenti, altrimenti la passa a
  `Tools` nello stesso turno (§ 'Un sistema solo per tutti i DF').
- **I ripieghi**: se la sessione titolare è impegnata, non risponde o non è disponibile, agisce
  chi ha gli strumenti e le autorizzazioni giusti; senza nessuno si diagnostica il guasto, perché il
  lavoro torni a lei.

## Fonti e responsabilità

| File | Responsabilità |
|---|---|
| [Feedback.md](Feedback.md) | Prove, identificatori, passi e risultati attesi |
| [feedback-build.py](../scripts/feedback-build.py) | Generatore, struttura della pagina e dati incorporati |
| [feedback.html](../publish/feedback.html) | Documento generato da pubblicare, mai unica fonte di una modifica |
| [feedback-zip.js](../publish/feedback-zip.js) | Scrittura e lettura dello ZIP di `Esporta` e `Importa`, senza librerie |
| [feedback-data.js](../publish/feedback-data.js) | Dati della pagina, bozza, validazione JSON, riepilogo, coda dei salvataggi |
| [feedback-ui.js](../publish/feedback-ui.js) | Tema, messaggi, contatori, riquadri e allegati, Altro, i sei comandi di consegna, il tasto Indietro |
| [feedback-nav.js](../publish/feedback-nav.js) | Striscia, spostamento fra i riquadri, pulsanti flottanti e pressione lunga |
| [feedback-start.js](../publish/feedback-start.js) | Avvio: caricamento della bozza e allineamento con gli altri dispositivi |
| [feedback-format.js](../publish/feedback-format.js) | Editor visivo, Markdown, icone e scorciatoie |
| [feedback.css](../publish/feedback.css) | Aspetto, esiti, evidenze e adattamento dello schermo |
| [feedback-cloud.js](../publish/feedback-cloud.js) | Bozza remota, originali, versioni e accesso lato pagina |
| [feedback-cloud-config.js](../publish/feedback-cloud-config.js) | Configurazione neutra per la pagina aperta fuori dal Worker (file locale, verifiche), sostituita dal Worker sul cloud |
| [worker.mjs](../cloud/feedback/worker.mjs) | Pagina, accesso GitHub, API private, controllo delle scritture e `Content-Security-Policy` della pagina |
| [supabase-store.mjs](../cloud/feedback/supabase-store.mjs) | Database e Storage Supabase, soltanto lato server |
| [supabase-setup.sql](../cloud/feedback/supabase-setup.sql) | Tabelle, revisioni, privilegi e bucket privato |
| [feedback-cloud.yml](../.github/workflows/feedback-cloud.yml) | Verifiche e distribuzione del servizio cloud |

- I quattro script della pagina (`feedback-data.js`, `feedback-ui.js`, `feedback-nav.js`,
  `feedback-start.js`) sono script classici che condividono le variabili globali, caricati
  in quest'ordine; durante il caricamento nessuno chiama le funzioni di un file successivo,
  e l'avvio vive nell'ultimo. Ognuno lo dichiara nell'intestazione. Moduli ES scartati: lo
  stato condiviso andrebbe riscritto, e non si caricano da una pagina aperta come file.
- Le versioni dei file nei link (`?v=`) le calcola `feedback-build.py` dal contenuto di
  ogni file: dopo una modifica a CSS o JS si rigenera la pagina, e `--check` lo ricorda.

### Un sistema solo per tutti i DF

Dal 2026-12-11 (richiesta di Rocco) i DF di AIV, di Aomidori (Mac e Android) e di
Difform hanno gli stessi file, copiati identici da un repo all'altro: il generatore
(`scripts/feedback-build.py`), il modello (`scripts/feedback-page.html.in`), lo stile e gli script della
pagina, le prove (`feedback-check.py`, `feedback-interactive-check.py`, `feedback-cloud-check.py`,
`feedback-release-check.py`, `feedback-read-test.mjs`, `js-tests/feedback-lines.js`), il lettore
dei giri (`scripts/feedback-read.mjs`) e l'hook `.githooks/pre-commit`. Quello che è di un prodotto vive
in un file solo, `scripts/feedback_profiles.py`, accanto al generatore:

- **`PROFILES`**: un profilo per pagina, con la fonte, il registro delle etichette, la pagina, da
  dove si leggono la versione dell'app e i testi italiani (`plist`, `gradle`, `localizable`,
  `android`), il titolo, la classe dell'icona, i segni del sistema, i dispositivi, la riga di
  download (`install`) e il link al DF dell'altra piattaforma (`other`). `semver_only` dice che il
  prodotto non ha mai avuto giri SlimVer (Difform): una versione a due numeri vale allora SemVer
  senza la patch (`1.1` è `1.1.0`). Senza `--profile` il generatore usa il primo profilo.
- **`CHECKS`**: quello che le prove si aspettano dalla pagina di ogni progetto (titolo, dispositivi,
  riga di download, misure dei segni), col nome del progetto come chiave; la prova lo sceglie dal
  progetto scritto nella pagina.

Restano di ogni prodotto anche i testi del DF (fonte, registro, pagina generata), le icone e la
favicon, `publish/feedback-start.js`, che apre la base di dati del browser col nome del prodotto, e
in `cloud/feedback` i nomi (`feedback-name.mjs`) e lo schema delle versioni (`versions.mjs`). Gli
altri file nominano un prodotto solo attraverso il profilo o `spec.project`: anche i nomi delle basi
di dati del browser (`<prodotto>-feedback`, `<prodotto>-feedback-backup`) si ricavano dal progetto
della pagina, perché copiando un file da un DF all'altro non cambino. Le chiavi di un'etichetta sono
quelle del commento `<!-- chiavi: -->`, sulla stessa riga separate da spazi o una per riga (le
chiavi di Difform sono frasi inglesi con gli spazi), e solo senza commento la chiave è l'id senza
`e-`. Una modifica al funzionamento si fa in un repo e si copia negli altri due nello stesso giro:
confrontate dopo aver tolto i nomi dei prodotti e delle cartelle, le copie non hanno differenze.

Il giro della pagina è quello della prima riga di `docs/Feedback.md`, `Versione **x.y**` (o
`x.y.z` per una correzione); `CFBundleShortVersionString` in `Resources/Info.plist`, la fonte unica
della versione di Difform, fa da tetto, e un giro oltre di lei ferma il generatore. Così fra il
cambio di versione e la release la pagina si può rigenerare. Una modifica al documento non produce
una nuova versione dell'app.

Le versioni di Difform sono SemVer: a due numeri fino alla 1.1 (`1.0`, `1.1`), sempre a tre dalla
1.2.0 (`1.3.0`); generatore, Worker, pagina e recupero del giro accettano le due forme.
Le versioni si confrontano numero per numero, come interi, completate a tre numeri (`1.1` vale
`1.1.0`, prima di `1.2.0`): è `semver_only` del profilo (§ 'Un sistema solo per tutti i DF'), che
vale per `round_key` del generatore (il tetto della versione dell'app e l'ordine dei giri), per
`roundOrder` di `publish/feedback-data.js` (il giro cumulativo) e per la prova
`check_cumulative_round`. Letta come SlimVer, cioè come numero decimale, una versione a due numeri
metteva `999.00` prima di `1.3.0`, e la pagina, con `Number('1.3.0')`, che non è un numero, avrebbe
tolto `Altro` e le risposte del giro 1.0 alla prima pagina cumulativa (voce `Diorama`, 2026-11-30).

Il sistema è copiato da quello di Aomidori il 2026-11-29 (`Diorama`, richiesta di Rocco: *prepara
un DF, per il momento clone di Aomidori*) e adattato: un solo dispositivo, il Mac; la build del giro
è la versione completa delle release di GitHub; i testi italiani da
`Resources/it.lproj/Localizable.strings`; nessun profilo Android. Le date, i giri e le sigle citati
in questa guida, nei commenti del codice e nelle prove prima del 2026-11-29 sono quelli di AIV e di
Aomidori, dove le regole sono nate: valgono qui allo stesso modo. Una miglioria al sistema fatta in
uno dei progetti va riportata a mano negli altri, nello stesso giro (`Roccobot.md` § '🔁 Il giro
del collaudo': una divergenza funzionale non deve esistere).

## Convenzioni di contenuto e interfaccia

- Nome ufficiale: **documento di feedback** (DF). Titolo: **Feedback Difform**.
  Intestazione: `Difform · giro della X.Y`, terminata alla versione, senza nome dell'agente.
- ⚠️⚠️ **Il corpo del DF contiene solo feedback sull'app** (norma di Rocco, 2026-10-03).
  L'interfaccia del DF (striscia, Altro, overlay, shell, formattazione, Salva-only mobile,
  casella versione, PP, ...) si discute e si concorda **in chat**, e vive in codice, in questa
  guida e nel brief. **Non** compare nel documento: né come prova di collaudo, né come riga
  di `Aggiornamenti recenti`.
- ⚠️⚠️ **L'introduzione tiene il titolo e la riga di download**, e nient'altro: la riga di
  riepilogo sotto il titolo è tolta dal 2026-11-08 nei tre DF (scelta `Riepilogo-01` di Rocco,
  `docs/Removed.md` del repo di Aomidori). Nel DF di Difform la riga di download è il link
  `Scarica Difform x.y da GitHub` all'ultima release del repo, la versione completa
  (`install` del profilo `mac` in `scripts/feedback_profiles.py`). Un link a un documento esterno (per esempio una proposta di interfaccia)
  va in testa, subito dopo quella riga, **finché serve**: chiusa la decisione che lo riguarda,
  si toglie.
- ⚠️⚠️ **Ogni file che una prova cita ha la sua scorciatoia nel documento** (regola di Rocco,
  2026-10-27, per tutti i DF: `Roccobot.md` § '🔁 Il giro del collaudo'). Una prova che nomina un
  file da usare nel collaudo dice anche come raggiungerlo, a ogni giro e per ogni file, compresi
  quelli già usati nel giro prima.
  - **Sessione cloud (AIV)**: il file si allega e dalla voce lo si raggiunge con un clic; un file
    già pubblicato (l'APK nella GitHub Release, un file di `publish/`) si linka con un indirizzo
    `https`.
  - **Sessione locale (Difform)**: la voce scrive il percorso sul computer di Rocco, completo e
    fra backtick (`~/Developer/Difform/build/Release/Difform-1.0.zip`). Il generatore aggiunge da
    sé, dopo ogni codice che comincia come un percorso (`~/`, `/Users/`, `/Volumes/`,
    `/Applications/`, `/Library/`), il pulsante `Copia`: un clic mette il percorso negli appunti e
    Rocco lo incolla nel Finder (`⌘⇧G`, `⌘V`, Invio). Dal 2026-10-27, scelta `Scorciatoia-01`.
    ⚠️ Un percorso non ha spazi, quindi il generatore lo scrive con un punto di a capo dopo ogni
    `/` (`<wbr>`), e il pulsante copia il percorso intero. È nato il 2026-11-30 col giro 1.3.0 di
    Difform, dove `~/Developer/_TestFiles/Difform/Assenza` (347 px) allargava la pagina a 408 px su
    un telefono da 320, e la prova della navigazione non riusciva più a premere i tasti flottanti;
    è nei tre DF dallo stesso giorno, e `check_path_copy` lo prova con un percorso lungo a 320 px.
  - ⚠️ **Un link a un file locale oggi non funziona da una pagina web**: misurato il 2026-10-27,
    in Chromium un link `file://` cliccato da una pagina `http` non si apre (*Not allowed to load
    local resource*); in Safari non è misurato. In più la pagina (`publish/feedback-format.js`) e il
    generatore (`feedback-build.py`) accettano nei link solo `http` e `https`. Il clic che funziona è
    quindi il pulsante `Copia`, e alla prima occasione si scrivono i clic del Finder. Un indirizzo
    dell'app che apre il file (`Scorciatoia-02`) è stato scartato: chiede una modifica all'app,
    quindi una versione nuova.
  - Il pulsante lo prova `check_path_copy` (`feedback-interactive-check.py`). Non c'è un controllo
    che trovi un file citato senza percorso: si trova rileggendo le voci prima di pubblicare.
- ⚠️⚠️ **La riga di download, dal 2026-10-06** (sue istruzioni): `Scarica Difform x.y da GitHub`
  con accanto la casella sobria `installata`, che vale 'Sì, ho installato questa versione'; a
  destra, sulla stessa riga su desktop e sotto su mobile, `modifica` e il dispositivo
  (`**Mac**: ...`). `modifica` apre una modale con il suo campo,
  `Annulla` e `OK`: solo `OK` scrive la bozza. Il riquadro `I tuoi dispositivi` non c'è più, e
  nemmeno il titolo `Prove sui dispositivi` con la riga delle risposte: dopo la striscia cloud
  viene il primo riquadro delle prove.
  ⚠️ **Nella riga non ci sono altri link, dal 2026-11-06** (sua richiesta, per i due DF): in Aomidori
  dal 2026-10-14 c'era quello al registro di Aomidori Flex, e dal 2026-11-02 quello al `Design
  System`, tolti insieme. Il dispositivo torna a destra del download, anche su desktop.
  ⚠️ **Il titolo `Feedback Difform` comincia con l'icona dell'app** (in Aomidori dal 2026-10-10,
  sua richiesta, col mockup: distingue i DF a colpo d'occhio). L'icona è quella del sito,
  `assets/icon.png`, così com'è, e nel tema scuro `assets/icon-dark.png`, la variante scura di
  `Assets/Icon/Difform.icon` resa da Icon Composer alla stessa misura (`ictool`, `--rendition
  Dark`, 512 px; dal 2026-11-30, su un Mac di GitHub, scelta `Icona-01` di Rocco). Se l'icona
  cambia, le due si rifanno insieme, con la ricetta del `Makefile`. Misure del mockup, in em del titolo: squircle di 1,1167 em, 1,5
  px a sinistra delle righe sotto, 24,5 px dall'inchiostro della F, centrata sulle maiuscole, e la
  riga del titolo resta alta com'era. Il file non ha margine trasparente intorno al riquadro, quindi
  `--df-icon-inset` vale zero (in Aomidori era il margine della griglia Apple, 100 su 1024). Intorno all'icona un'ombra nera,
  larga, sfumata e tenue nel tema scuro (sua correzione: *più sfumata e più tenue*), leggera e discreta nel chiaro. Lo presidia
  `scripts/feedback-interactive-check.py`.
  - ⚠️ **Su mobile, dalla sera del 2026-10-06** (sua richiesta): testo dei dispositivi al 70%;
    icone da 20px al 22,5% dell'inchiostro attenuato, che sullo sfondo chiaro dà circa
    `#d4d8d2`; il bordo destro del **disegno** sulla verticale del lato destro della pillola di
    GitHub (ogni icona si sposta di quanto la sua tela lascia vuoto a destra, `--ink-gap`); il
    centro dell'icona sul centro di una maiuscola della riga (unità `cap`). Le icone non hanno
    gli angoli arrotondati dei pulsanti, che tagliavano ai lati il disegno (in AIV quello del
    tablet, che qui è l'icona del Mac, `changeMac.svg`).
  - ⚠️ **Su desktop, dalla stessa sera**: l'intestazione ha 26px di rientro per lato invece di
    24 (il blocco a sinistra va a destra di 2px, la pillola e i dispositivi a sinistra di 2px), e
    le schede cominciano 30px sotto la riga dei dispositivi.
- ⚠️⚠️ **`Aggiornamenti recenti` è un riepilogo degli ultimi due giri circa, non un changelog**:
  (si chiamava `Riscontri conclusi` fino al 2026-10-03, rinominata da Rocco)
  le righe dei giri più vecchi si tolgono quando entra un giro nuovo. La storia completa vive
  in git. La sezione della pagina la genera `scripts/feedback-build.py` dalla tabella
  `Aggiornamenti recenti` di `Feedback.md` (una frase per giro, il più recente prima): si
  aggiorna la tabella, mai il modello `scripts/feedback-page.html.in`.
- Sigle: **DF** = documento di feedback; **PP** = **Prossimi passi**.
- Ogni DF termina, prima della coda, con una sezione intitolata esattamente **Prossimi passi** (PP): un riepilogo breve e schematico di differiti, accorpati per dopo, voci da decidere e altre voci già nel brief. È una sorta di **mini-brief** per Rocco.
- Dopo aver letto un giro, la release successiva non deve comprendere tutto il backlog. L'agente sceglie liberamente il piano, ma lo comunica proattivamente a Rocco in chat, con ciò che entra e ciò che resta, senza aspettare che Rocco lo ricavi dal DF.
  Gli eventuali riferimenti all'autore nei testi visibili usano `l'agente`.
- ⚠️⚠️ **L'ordine dei blocchi del DF** (istruzione di Rocco, 2026-10-08: *gli unici blocchi
  numerati sono versioni atomiche di funzionalità precisa (1 blocco = 1 serie di controlli)*):
  1. le **prove**, `## N. Titolo`, le sole numerate: una funzione per blocco, con i suoi
     controlli;
  2. le **Domande**, `## Domande`, non numerate (voce qui sotto);
  3. le **Etichette testuali**, non numerate (voce più avanti);
  4. `Aggiornamenti recenti` e `Prossimi passi`.

  Una domanda o un testo da confermare non diventa mai una prova numerata: nel DF della 4.64
  le domande erano entrate come prove `4.64-03`...`4.64-12`, ed è la forma che questa voce
  sostituisce.
- ⚠️ **Nei titoli di prove, domande ed etichette l'unica virgoletta è l'apice dritto `'`** (note di
  Rocco del 2026-10-31, sulla prova 2.94-03 di Aomidori, il cui titolo mostrava i backtick come
  virgolette: *non credo che il codice dovrebbe apparire nei titoli*, e poi *nei titoli si accetta
  SOLO L'APICE SINGOLO DRITTO*, che è la regola universale sui caratteri). Niente accento acuto
  isolato, doppi apici, virgolette curve o caporali, in nessun titolo. **Il backtick vale solo nei
  titoli delle domande** (sua scelta, stesso giorno), perché la pagina li mostra come i paragrafi,
  col codice reso come codice: lì segna un'etichetta o un comando, l'eccezione che la regola
  universale prevede. Nei titoli di prove ed etichette, che la pagina scrive come testo semplice,
  un tasto, un'etichetta di UI o un nome in codice si scrivono in chiaro o fra apici (`## 1. ⌘⇧L e
  lo stile nel Finder`, `## 2. Le versioni nuove di Compose ('Linfa')`). Il generatore si ferma su
  ognuno di quei caratteri (`check_title`, `TITLE_QUOTES`).
- ⚠️ **Nei titoli di prove, domande ed etichette non c'è nessuna emoji** (regola di Rocco del
  2026-12-05, sulla prova 1.7.0-02 di Difform: il titolo `⌘↩ e ⇧⌘↩` mostrava il tasto Invio come
  emoji a colori, e *doveva esserci ⏎*). Un carattere che Unicode segna come emoji, come `↩`
  (`U+21A9`), la pagina lo disegna col font delle emoji, e lo stesso vale per ogni simbolo seguito
  da `U+FE0F`. I tasti di macOS si scrivono coi loro segni testuali: `⌘` `⇧` `⌥` `⌃` `⏎` `⌫` `⎋`
  `⇥`. Il generatore si ferma su ognuno di quegli emoji (`check_title`, `TITLE_EMOJI`). La regola
  è dei soli titoli: i paragrafi e i codici dei passi restano come sono.
- ⚠️⚠️ **Le Domande: quelle ferme nel brief da più di dieci giri, e ogni scelta che spetta a
  Rocco** (regola completa in `Roccobot.md` § '⏳ Dopo dieci giri, una voce ferma nel brief
  torna nel documento di feedback'). Solo quelle di Difform, dei file di regole, delle convenzioni,
  delle impostazioni e del DF stesso: le voci di un altro progetto si ripropongono in chat (sua
  precisazione sul giro della 4.64). Nella fonte:
  - `### d-chiave · titolo`, con la chiave in minuscolo (la stessa con cui la risposta si cita
    nel brief, come `d-cestino-quando`);
  - il testo della domanda; un paragrafo per opzione, che comincia con `**C1**:`; un paragrafo
    che comincia con `Parere:` e nomina in grassetto l'opzione consigliata;
  - una domanda senza opzioni (una richiesta di dati) vive del solo commento.

  La pagina mostra le opzioni come tasti (uno alla volta, un secondo tocco lo toglie), segna
  quella del parere e aggiunge `Rimando`; la risposta si salva in `decisions` della bozza.
  Nessuna risposta vuol dire che la domanda resta aperta nel brief; `Rimando` riparte il conto
  dei dieci giri, col giro scritto accanto alla voce. Il generatore si ferma su una chiave
  doppia, su un parere che non nomina un'opzione, su una domanda senza testo.
- Scrivi testi italiani e prove eseguibili: comandi da raggiungere, azione e risultato
  atteso. Mantieni le prove aperte fra release; archivia soltanto quelle concluse dal
  giro consegnato. Non sostituire riscontri manuali con prove automatiche.
- ⚠️⚠️ **Ogni riquadro ha un riferimento, e un tasto che lo copia** (richiesta di Rocco del
  2026-10-09, col suo mockup e la sua icona: *ogni riquadro di esito abbia un simbolo in alto a
  destra, cliccabile, che copia il riferimento al riquadro stesso (es. `4.90-05`) da inserire in
  un altro commento che necessita una cross-reference*). I riferimenti sono tre famiglie, e sono
  le chiavi che già esistono: la prova `4.90-05`, la domanda `d-velo-pannello`, l'etichetta
  `e-draw_panel`. Il tasto lo aggiunge `refButton` in `publish/feedback-ui.js` a ogni riquadro
  di prova, domanda ed etichetta, e copia il riferimento in minuscolo **come codice in linea**
  (sua seconda richiesta dello stesso giorno: *formattato come codice in linea e che appaia come
  tale quando lo incollo*): fra apici inversi nel testo semplice, e come `<code>` nella copia
  formattata, per le app che la leggono. I campi di commento del DF incollano come codice un testo
  che è tutto fra apici inversi, come lo farebbe il tasto `Codice`. Lo presidia
  `scripts/feedback-interactive-check.py`. Nelle etichette con l'icona del lettore di schermo il
  tasto è alla sua sinistra.
- Conserva gli identificatori esistenti, come `3.13-01`.
  Per una prova nuova usa un identificatore nuovo: rinominare o riutilizzare una chiave
  può associare una risposta a una prova diversa.
- Un blocco numerato è una scheda, con una voce sola nella tabella: la scheda prende la sigla
  dalla tabella per posizione. Nel testo di un blocco compare solo la sua sigla del giro; quelle
  dei giri precedenti restano ammesse. Due prove in un blocco (com'era `1.1.0-06` e `-07` nel
  DF 1.1.0 di AIV) facevano scalare di uno le sigle dei blocchi dopo: il generatore si ferma
  (`Contrassegno`, prova `check_round_identifiers`).
- Ogni verifica mostra `Verifica X/Y`, con X in grassetto; il totale deriva dalle prove.
- Esiti: `Tutto OK`, `Accettabile`, `Non approvato`; nessuna scelta significa `Non provato`.
  Un secondo clic toglie l'esito. Verde, ambra e rosso seguono la scelta; commenti o allegati
  senza esito hanno evidenza neutra. Una risposta presente non equivale ad approvazione.
  ⚠️ **Mentre si trascina un file su un riquadro con un esito, la casella `+` prende una variante
  più carica del colore di quell'esito** (bordo dell'esito, fondo col 16% del suo colore), non il
  verde del riquadro senza esito (sua nota del 2026-10-12, con uno screenshot: verde su un riquadro
  rosso). Lo presidia `scripts/feedback-interactive-check.py`.
  ⚠️ **Il tratteggio della casella `+` è una variante della cornice del suo riquadro, nello
  stato in cui si trova** (sua richiesta del 2026-10-14, con uno screenshot: tratteggio verde su un
  riquadro giallo): con una risposta prende l'inchiostro della cornice al 90% sul fondo del
  riquadro, cioè grigio-azzurro senza esito e verde, ambra o rosso con un esito; un riquadro vuoto,
  `Altro` e il suo pannello restano sul verde di `--border-strong`, la variante forte della loro
  cornice. Il 90% è la dose più chiara, fra 100, 90, 85 e 80%, che tiene 3:1 sul fondo in ogni
  stato e tema (il minimo è 3,03, risposta senza esito, tema chiaro). Il colore vive in `--dash`,
  calcolato da `--frame-ink` e `--frame-ground` su `.card.has-response`; lo presidia la stessa prova.
  ⚠️ **Con una risposta, anche i campi e i tasti di formattazione prendono quel colore** (sua
  richiesta del 2026-10-15): il bordo grigio-verde del campo `Commento` e quello verde dei tasti
  appartengono alla cornice verde del riquadro vuoto, e su un riquadro colorato stonavano. Il
  bordo del campo regge almeno 3:1 sul fondo del campo; un tasto premuto tiene il suo accento. Lo
  presidia la stessa prova, che controlla anche che il riquadro vuoto li tenga com'erano.
- Un campo solo per il Mac: modello e versione di macOS. Una bozza nuova lo lascia vuoto, come
  AIV i suoi due: compilato una volta, resta da un giro all'altro e si modifica dalla modale. Il
  campo già compilato di prima è descritto in `docs/Removed.md`.
- Editor con formattazione visibile, senza anteprima duplicata; icone grassetto, corsivo,
  link con nomi accessibili e suggerimenti. Cmd/Ctrl+B, I, K; Cmd/Ctrl+S salva.
  Il testo normale non è grassetto; da fuori si incolla testo semplice, nessun HTML interpretato.
- ⚠️ **Il testo selezionato in un campo ha i colori di un tasto premuto** (scelta `Selezione-01` di
  Rocco, 2026-11-13): fondo `--accent` e testo `--accent-on`, almeno 4,5:1 nei due temi. La coppia
  arriva a `::selection` da due proprietà registrate come colore (`--selection-ground`,
  `--selection-ink`), che la radice calcola nel suo tema: un `light-dark()` lasciato alla selezione
  può prendere la metà chiara su una pagina scura, come in una prima anteprima. Lo presidia
  `check_selection_colors`, sui pixel di una selezione vera, anche col tema rovesciato da `T`.
- ⚠️⚠️ **Col Tab nessun anello, e il comando cambia come sotto il mouse** (scelta `Tastiera-04` di
  Rocco, 2026-11-13; `Roccobot.md` § '⌨️ La navigazione con la tastiera non si vede'). Ogni
  `:focus-visible` è scritto accanto al suo `:hover` e lì toglie l'`outline`, mai da solo. Un comando senza
  `:hover` prende, per la sola tastiera, il cambio che avrebbe col mouse: i link e `modifica` la
  sottolineatura più spessa, la casella `Installata` l'etichetta a inchiostro pieno, la casella `+`
  il fondo dei tasti sotto il mouse, un tasto premuto il fondo col 14% del colore del suo testo. I
  campi di testo mostrano solo il cursore. Lo presidia `check_keyboard_focus`, col Tab vero su tutta
  la pagina, a 1280 e 390 px e nei due temi.
- ⚠️⚠️ **Ogni stile si annulla, si copia e si salva** (richiesta di Rocco del 2026-10-10: *trasferibile,
  annullabile e persistente*), e lo presidia `scripts/feedback-interactive-check.py`:
  - **annullabile**: ogni campo ha una storia sua, fatta di istantanee del Markdown con la selezione
    prima e dopo ogni passo, e `⌘Z`, `⇧⌘Z`, `Ctrl+Y` e il menu Modifica la percorrono. La storia
    del browser conosceva solo quello che fa `execCommand`, quindi `⌘Z` dopo `Codice` annullava la
    digitazione di prima e lasciava il codice. La digitazione dello stesso tipo entro 1,2 secondi è
    un passo solo; un cambiamento che arriva da fuori (cloud, importazione, etichetta ripristinata)
    fa ripartire la storia;
  - **trasferibile**: copia e taglia da un campo scrivono negli appunti anche il Markdown della
    selezione, come tipo suo e come attributo `data-difform-markdown` della copia HTML, e incolla in un
    campo del DF lo rimette con gli stili. Da un'altra pagina o app si incolla testo semplice, e un
    testo tutto fra apici inversi diventa codice;
  - **persistente**: grassetto e corsivo sul codice, sopra di lui o dentro di lui, si scrivono
    `**`codice`**`. Fino al 2026-10-10 `markdown()` li perdeva, e al salvataggio il codice in
    grassetto tornava normale.
  - **Codice e mono sono la stessa cosa**: il tasto `Codice`, il riferimento copiato dal simbolo di
    un riquadro e il nome di un allegato inserito nel testo fanno tutti lo stesso `<code>`.
    ⚠️ **Un codice non entra mai dentro un altro codice**: incollato col cursore dentro un codice,
    entra come testo di quel codice (`insertNodes`). Prima ne nasceva uno annidato, che prendeva
    il 92% del foglio di stile due volte e risultava più piccolo degli altri nello stesso campo (sua
    nota del 2026-10-15, con due `Imposta carattere…` di misure diverse). Lo presidia
    `scripts/feedback-interactive-check.py`.
  - **Il codice si toglie e si lascia come gli altri stili** (segnalazione di Rocco del
    2026-10-13): `Codice` su una parte di un codice toglie lo stile a quella parte sola, e col
    cursore dentro un codice lo divide lì, quindi quello che si scrive dopo è normale; premuto di
    nuovo prima di scrivere, riunisce le due metà. Fino a quel giorno toglieva lo stile a tutto il
    codice. Il browser può scrivere la prima lettera dentro la metà di sinistra: la funzione
    `plainAfterCode` la sposta fuori all'evento `input`. Un codice vuoto non si scrive e non si
    rilegge: prima diventava due apici inversi, e al caricamento tornava come una pastiglia vuota
    che non si cancellava.
  - **Un a capo dentro o alla fine di un codice comincia una riga di testo normale** (segnalazione
    di Rocco del 2026-10-17, per i due DF): `Invio` e `⇧Invio` vanno a capo, e quello che si scrive
    dopo non è codice. Il browser porta il codice nella riga nuova: alla fine di un codice ne
    portava uno vuoto, che `dropEmptyCodes` toglieva lasciando una riga senza niente dentro e alta
    zero, dove il cursore non restava, e la lettera tornava dentro il codice della riga sopra; a
    metà di un codice la seconda metà resta codice, e la lettera la raggiungeva. `plainNewLine`
    mette nella riga vuota il segnaposto `<br>` del browser, e davanti alla seconda metà il cursore
    come lo lascia `Codice` a cursore fermo. `dropEmptyLines` toglie le righe senza lettere e
    senza `<br>`, che non si vedono ma `markdown()` scriveva come a capo: `⌘A` e `Canc` su un codice
    in una riga a sé lasciavano il campo vuoto salvato come due a capo. Un browser può portare
    nella riga nuova l'aspetto del codice come uno stile suo, non come un codice: uno `span` o un
    `font` col carattere monospazio (segnalazione di Rocco del 2026-10-18, in Vivaldi). Chromium
    lo fa quando due righe si uniscono e si dividono di nuovo: `Backspace` all'inizio della riga
    nuova ne porta le lettere accanto al codice, `Invio` le separa, e le lettere scritte lì
    ricevono carattere, corpo e verde del codice. `dropForeignStyles` toglie a ogni `input` gli
    stili in linea che il DF non usa, tenendo grassetto e corsivo, e uno `span` o un `font`
    rimasto senza niente da dire, lasciando le lettere. Lo presidia
    `scripts/feedback-interactive-check.py` (`check_enter_leaves_code`), con quella sequenza di
    tasti e con la riga costruita come la lascerebbe un altro browser.
  - **Dopo uno stile su una selezione il cursore torna allo stile di partenza** (richieste di
    Rocco del 2026-10-16 e del 2026-10-17): `Grassetto`, `Corsivo`, `Codice` e `Link`, e i tasti
    che li tolgono, lasciano la selezione per mezzo secondo, il tempo di un secondo stile sulla
    stessa parola; poi il cursore va dopo l'ultimo carattere selezionato, con lo stile che il testo
    aveva lì prima del primo tasto. Codice su testo normale ridà testo normale; corsivo su un testo
    in grassetto ridà il solo grassetto. Una lettera scritta o un cursore spostato in quel mezzo
    secondo, e `⌘Z`, lasciano tutto com'è. Senza selezione non cambia niente: lo stile vale per
    quello che si scrive dopo. Lo fa `settle`, in `feedback-format.js`: grassetto e corsivo sono lo
    stato di scrittura del browser, e lì si rimettono come in partenza; un cursore finito dentro un
    codice in cui non era lo lascia come `Codice` a cursore fermo, e il punto in cui resta esce dal
    grassetto e dal corsivo che non c'erano (`leaveStyles`). Chromium scrive dentro l'elemento che
    precede il cursore, un grassetto o un codice, e `plainAfterCode` sposta fuori le lettere; il
    link non chiede niente, perché la lettera scritta subito dopo un link ne esce. ⚠️ Misurato in
    Chromium: Safari e Firefox non si provano da qui. Lo presidia
    `scripts/feedback-interactive-check.py`.
  - **I simboli dei tasti del Mac si scrivono da tastiera e dalla fila sopra Altro** (richieste
    di Rocco del 2026-10-13, la fila dal suo mockup, i tasti come li ha riassegnati la sera): nell'ordine
    della fila, `⌘⇧C` scrive `⌘`; `⌘⇧M` e `⌘⇧S` `⇧`; `⌘⇧O` e `⌘⇧A` `⌥`; `⌘⇧Ì` `⌃`; `⌘⇧T` `⇥` (dal
    2026-10-24, al posto di `⌘⇧Ù` `→`: sua richiesta, e sua scelta di provare `⌘⇧T` anche se il
    browser la tiene per riaprire l'ultima scheda chiusa, perché finora la pagina ha sempre avuto la
    precedenza sul browser; se non arriva alla pagina lo dirà lui, e si cambia la combinazione);
    `⌘⇧⏎` `⏎`; `⌘⇧X` `×`; `⌘⇧K` `✅`; `⌘⇧N` `❌`; `⌘⇧P` `⚠️`. `⌘⇧E` non scrive più `⏎` dalla
    stessa sera, perché lo usa un'altra utility sul Mac di Rocco. La tabella è una sola,
    `SYMBOL_KEYS` in `feedback-format.js`, con simbolo, nome (per il lettore di schermo), tasti e
    scorciatoie da mostrare, e da lì nascono scorciatoie e fila. Ogni combinazione è `⌘⇧` più un
    tasto, riconosciuto dalla sua posizione (`event.code`), perché `⇧` cambia la lettera che il
    browser riporta: su una tastiera italiana ISO `ì` è `Equal`, e per gli altri
    casi valgono anche le sue lettere (`ì` e `^`). Una combinazione che il browser tiene
    per sé non arriva alla pagina, e si vede solo sul Mac.
    - `⌃⌘⌥` più un tasto scrive la scorciatoia `⌘` e quel tasto come codice inline, e poi uno
      spazio normale, così il testo che segue è semplice (richiesta di Rocco del 2026-10-14, scelta
      B1): `⌃⌘⌥C` scrive `⌘C`. Valgono le lettere, maiuscole, e i tasti che ha chiesto lo stesso
      giorno, come li stampa una tastiera italiana ISO: `À`, `È`, `Ì`, `Ò`, `Ù`, `'`, `+`, `\`,
      `,`, `.` e `-`; dal 2026-10-16 anche le cifre, da `⌃⌘⌥0` (`⌘0`) a `⌃⌘⌥9` (`⌘9`), su
      sua richiesta. Con `⇧` in più la scorciatoia diventa `⌘⇧` e il tasto (`⌃⌘⌥⇧C` scrive
      `⌘⇧C`). Come i simboli, vale nei campi con la formattazione, e il tasto si legge dalla sua
      posizione, perché `⌥` cambia il carattere (`shortcutText` e `SHORTCUT_KEYS` in
      `feedback-format.js`). Il tasto a sinistra dell'1 scrive `\` con tutti e due i nomi che macOS
      può dargli su una tastiera ISO (`Backquote` e `IntlBackslash`).
    - `⌘⇧␣` scrive `␣`, il simbolo della barra spaziatrice, e `⌃⌘⇧␣` lo scrive come codice inline
      seguito da uno spazio normale, come una scorciatoia `⌃⌘⌥` (sua richiesta del 2026-10-16). Il
      tasto non è nella fila sopra Altro, che segue il suo mockup (`spaceSymbol` in
      `feedback-format.js`).
    - `⌘⌥⇥` scrive `⇥`, il simbolo del tasto Tab (sua richiesta e sua scelta del 2026-10-16), fuori
      dalla fila come `␣` (`isTabSymbol`). ⚠️ `⌘⇧⇥` era la prima richiesta, ma è di macOS (le app al
      contrario) e la pagina non la riceve. Se anche `⌘⌥⇥` apre il selettore delle app, la prende il
      sistema, e la combinazione va cambiata.
    - La fila vive sopra il campo di Altro, solo su desktop (sotto i 720 px è nascosta): dieci tasti
      quadrati, che prendono la larghezza dalla fila (34,6 px nella colonna laterale di una
      finestra larga), per sua richiesta. La `×` è più grande del 20% (28,8 px) e Roboto la disegna
      bassa: un margine interno di 0,08 em sotto la porta 0,36 px sotto il centro del tasto, dove
      Rocco la voleva (il 2026-10-14, un pixel del suo schermo più in basso del giorno prima).
      Chromium posa il testo a pixel interi, quindi la `×` si sposta a scatti di circa 1 px, e
      ogni margine da 0,07 a 0,09 em dà la stessa posizione. Le tre emoji sono più piccole del
      20% (19,2 px) e all'85% di opacità, sul solo simbolo e non sul bordo del tasto (richiesta di
      Rocco del 2026-10-14); un margine interno di 0,07 em sopra le porta, come la `×`, 0,36 px
      sotto il centro, lo scatto più vicino al centro. La `❌` è più piccola di un altro 15%
      (16,32 px, stessa richiesta): a quel corpo il segno può stare solo 0,48 px sopra o 0,48 px
      sotto il centro, e un margine di 0,16 em sopra lo mette sotto, con le altre emoji. Il tooltip dice solo le
      scorciatoie, a lettere maiuscole e separate da quattro spazi (insecabili, perché un tooltip
      può ridurre gli spazi normali a uno). Un clic scrive il simbolo dove si trova il cursore, in
      qualunque campo: i tasti non prendono il fuoco, e se il fuoco è andato altrove torna
      all'ultimo campo in cui si è scritto, col suo cursore; Altro se non ce n'è uno.
  - **Le emoji sono Noto Color Emoji di Google** (richiesta di Rocco del 2026-10-13), nell'ultima
    versione di Google Fonts: `scripts/feedback-emoji.py` la scarica in `publish/assets/noto-emoji/`
    e riscrive il blocco fra i marcatori `noto-emoji` di `feedback.css`. Si rilancia per
    aggiornarla. Le parti vivono nel repo perché la pagina accetta font solo dal suo indirizzo;
    il browser scarica solo quelle con i caratteri che la pagina mostra. Sono COLRv1, e Safari, che
    non lo legge, salta il font e usa le emoji di sistema.
    - ⚠️ **Il selettore `U+fe0f`, che chiede la forma a colori, è in otto parti su undici**: un solo
      `⚠️` mostrato nella pagina ne fa scaricare quasi tutte, 1,3 MB in Chromium. Il tasto
      dell'avviso sopra Altro mostra `⚠` senza selettore e scrive ancora `⚠️` (in AIV dalla 6.29,
      qui dal 2026-10-17). Un simbolo nuovo nell'interfaccia si scrive senza `U+fe0f`, e la prova
      interattiva controlla che le parti scaricate siano quelle che il testo chiede: con un `⚠️`
      scritto nel testo del giro, come nella 2.10, il browser ne scarica solo alcune fra quelle
      del selettore, e la prova lo accetta.
  Su viewport stretti (≤ 720px) i controlli stanno nell'angolo in basso a destra,
  dentro la cornice del testo, così la barra di selezione di sistema (Taglia/Copia/Incolla),
  che compare sopra il cursore, non li copre. Su desktop restano in riga sopra il campo.
- Navigazione flottante: **una pillola verticale** color accento, ancorata in basso a destra,
  con dall'alto primo non compilato, riquadro precedente, successivo e salvataggio col dischetto
  (richiesta dell'utente, 2026-10-03). Mostra solo i tasti che in quel momento possono agire,
  si allunga e si accorcia con loro, e con un tasto solo è un tondo. Il fondo è opaco al 25% nel tema scuro e al 70% nel chiaro,
  dove le icone bianche ne hanno bisogno per il contrasto 3:1 (sue scelte, con la sfocatura), le icone no, e sotto il fondo la pagina è sfocata come un
  vetro satinato (`backdrop-filter`, sua richiesta); dove il browser non la supporta resta il
  solo fondo. Commento o allegato
  contano come compilazione.
  ⚠️ Il tondo chiaro sotto un tasto della pillola vale solo dove c'è un puntatore vero
  (`@media (hover: hover)`, dal 2026-10-07): su un telefono lo stato `:hover` resta sull'ultimo
  tasto toccato, e l'utente lo leggeva come uno stato di `Salva`. Col Tab il tondo è lo stesso, su
  ogni schermo. Nel tema scuro, dal 2026-11-14, è un passo verso l'accento (`--pill-tint`): il 14%
  dei segni scuri cambiava il fondo di 4-8 livelli per canale, e non si vedeva.
- ⚠️ **Il DF non ha un footer dal 2026-10-03** (*non serve a nulla*): lo spazio sotto l'ultima
  card, che la tiene libera dalla pillola, è del contenuto stesso (`main`).
- **Altro**: su desktop è una colonna laterale reale (preferibilmente a sinistra), sticky,
  sempre pronta, con toolbar di formattazione e allegati (`+` e trascinamento); la colonna
  è circa il 50% più larga del primo taglio laterale. ⚠️ **Su desktop, dal 2026-10-06, la
  striscia dei conteggi vive in cima ad Altro** (sua richiesta: *sparisce del tutto la striscia
  cloud, e il caricatore con le info va a vivere sopra 'Altro', nello stesso riquadro*): la sposta
  `feedback-nav.js`, senza bordo né ombra, e sopra la pagina non c'è più niente di fisso, quindi
  Altro sta a 18px dal bordo e una scheda raggiunta coi tasti di navigazione arriva lì. ⚠️ **Dal
  2026-10-24 la striscia resta ferma in cima ad Altro mentre gli allegati scorrono** (sua richiesta:
  Altro scorre solo quando ha allegati, e la barra di stato non deve andarsene): è `sticky` nell'area
  di scorrimento di Altro, con lo sfondo di Altro che nasconde quello che le passa sotto. A riposo sta
  dov'era, a 25 px dal bordo (bordo e margine interno della scheda, che la striscia riprende con un
  margine negativo); `top` è `-24px` perché un elemento `sticky` si ferma dentro il margine interno
  dell'area che scorre, e con `top: 0` sarebbe sceso di 24 px anche a riposo. Lo presidia
  `check_altro_strip_and_zip`. ⚠️ **E in fondo alla pagina, dal 2026-10-25** (sua nota: arrivando
  in fondo scorreva via anche Altro e la barra spariva di nuovo; misurato in Chromium, bordo alto di
  Altro a -242 px su una finestra di 700): Altro è `sticky` e resta dentro la griglia delle due
  colonne, che sopra il piè di pagina finisce prima del bordo basso della finestra, quindi la
  griglia spingeva in alto Altro, alta quanto la finestra, e con lei la striscia. Ora `reach()` in
  `feedback-ui.js` limita `--altro-max` anche alla fine della griglia (meno il margine basso di
  Altro): nell'ultimo tratto Altro si accorcia dal basso, col bordo alto fermo a 18 px, e la striscia
  resta in vista. La prova scorre la pagina fino in fondo (allungata, come quella vera) e controlla
  che Altro e striscia siano dentro la finestra. Sotto i
  1100px la striscia resta fissa in cima, come prima. Su mobile resta in
  fondo **prima** del PP; la striscia sticky mostra solo i chip semaforo centrati (niente
  hamburger né tasto Altro). Pressione prolungata sul FAB flottante ⇥ **o** su Salva
  (dischetto) apre Altro a pannello overlay (chiudi con `Chiudi` nella prima fila di tasti), sullo stesso campo `notes` del
  riquadro in fondo e con lo stesso salvataggio cloud; il tocco breve resta l'azione del FAB.
  Nell'overlay il campo comincia in cima al pannello, senza titolo né spazio sopra, ed è alto
  269 px, senza anello di selezione: con la tastiera alta dell'utente sopra restano circa
  368 px, e il campo e le due file di tasti entrano in quello spazio (sue scelte, 2026-10-04 e 2026-10-06). Con l'overlay aperto la pagina sotto non scorre.
  ⚠️⚠️ **Il pannello va dalla cima dell'area visibile al fondo dello schermo, e la parte sotto la
  tastiera diventa spazio da scorrere in fondo** (`fitAltroOverlay`, `--altro-keyboard`, dal
  2026-10-12). Si apre col cursore nel campo, quindi su Android la tastiera si apre con lui e
  riduce solo l'area visibile (`visualViewport`): quello spazio in fondo permette di portare
  l'ultimo allegato sopra la tastiera (sua nota del 2026-10-10: misurato con quattro allegati, il
  pannello scorreva di 213 px mentre loro erano circa 700 px più in basso).
  ⚠️⚠️ **Il pannello non si taglia all'area visibile, e il campo resta di 269 px**: con la barra
  degli indirizzi di Chrome in basso la pagina riceve circa 29 px in meno di quelli che mostra
  (341 contro 370, misurati su un suo screenshot del 2026-10-11). Dal 2026-10-10 all'11 il pannello
  era alto quanto l'area visibile e tagliava la seconda fila di tasti; dall'11 al 12 il campo si
  accorciava per farle spazio, e sotto le file restava una fascia vuota di quei 29 px. Prima del
  2026-10-10, col pannello lungo quanto lo schermo, era tutto a posto (sua nota del 2026-10-12).
  ⚠️ **L'overlay copre sempre lo schermo intero con lo sfondo della pagina** (dal 2026-10-11, sua
  nota con uno screenshot: fra i tasti e la tastiera si vedeva una striscia dei riquadri). Quando
  seguiva l'area visibile anche l'overlay, una misura in ritardo sulla tastiera lasciava scoperta
  la pagina sotto di lui. Le tre cose le presidia `feedback-interactive-check.py`. Su mobile la riga di stato del salvataggio è a 12 px, centrata e al 70%. Al tocco Android non disegna nessun riquadro (`-webkit-tap-highlight-color`).
  ⚠️⚠️ **Su desktop la fine di Altro è sempre dentro la finestra** (dal 2026-10-10, sua nota con uno
  screenshot: con la pagina in cima non arrivava a `Rinomina` ed `Elimina` dell'ultimo allegato).
  Finché la pagina non lo porta a 18 px dal bordo, Altro comincia più in basso, e alto quanto la
  finestra meno 36 px finiva sotto il suo bordo: la rotella lo portava fino a una fine invisibile e
  poi si fermava. `feedback-ui.js` ne limita l'altezza (`--altro-max`) allo spazio fra la sua cima e
  il fondo della finestra meno 18 px, e `--df-tail` usa l'altezza che Altro ha quando è fermo in
  cima. Lo presidia `scripts/feedback-interactive-check.py`.
  Il titolo `Altro` è in grigio (`--muted`), non nel colore del testo. ⚠️ **Altro non prende i
  colori di una risposta** (`has-response`, sfondo e bordo grigio-azzurri) quando contiene testo:
  li aveva dal 2026-10-02 e lui l'ha visto diventare blu (2026-10-06); restano alle prove. Non usare un riquadro `position: fixed` staccato dal flusso come unica
  sede di Altro.
- ⚠️ **Il tasto Indietro non lascia il DF senza chiedere** (sua richiesta del 2026-10-16): col
  pannello di Altro aperto su mobile, Indietro lo chiude e la pagina resta; altrimenti apre la
  modale `Vuoi lasciare il documento?`, con `Lascia` e `Resta` (il predefinito) e una riga che dice
  se ci sono modifiche non ancora salvate. La pagina tiene nella cronologia una voce di guardia, e
  una seconda finché il pannello è aperto. Chrome salta col tasto Indietro le voci aggiunte senza un
  gesto dell'utente, quindi `syncHistory` in `feedback-ui.js` le aggiunge solo durante un tocco o un
  tasto, e rimette quella che manca al gesto successivo: prima del primo tocco la guardia non c'è, e
  un Indietro esce senza chiedere, quando non c'è ancora niente da perdere. In una scheda in cui il
  DF è la prima pagina, `Lascia` non ha una pagina a cui tornare, e la scheda la chiude l'Indietro
  successivo. Lo presidia `check_back_button` in `scripts/feedback-interactive-check.py`, che però
  non riproduce il salto delle voci di Chrome: quello si verifica sul telefono.
- ⚠️⚠️ **Etichette testuali: OGNI testo italiano nuovo o cambiato, anche quello scelto da
  Rocco** (sua istruzione, ribadita il 2026-10-08: *tutti i testi nuovi (anche quelli scelti da
  me) mi fossero sottoposti nel DF*). Dal DF 4.02 al 4.64 la sezione non è più comparsa mentre
  l'italiano dell'app riceveva 54 stringhe nuove e 10 cambiate: l'obbligo viveva solo qui, la
  frase si leggeva come rivolta ai testi proposti dall'agente, e una sezione assente non
  dava nessun allarme. Adesso c'è il presidio:
  - **`docs/Labels-approved.json`** è il registro dei testi italiani approvati, chiave per
    chiave (il punto di partenza è l'italiano della 0.60, l'ultima versione i cui testi Rocco ha
    visto prima di questo documento);
  - **`scripts/feedback-build.py` si ferma** se un testo di `Resources/it.lproj/Localizable.strings` è diverso dal
    registro e nessuna etichetta lo copre, e li elenca;
  - un'etichetta copre la chiave del suo id (`e-Colors` copre `Colors`) e quelle di un commento
    `<!-- chiavi: -->`, una per riga sotto `chiavi:` (le chiavi di Difform sono frasi inglesi con
    gli spazi), per raccogliere in una scheda le stringhe della stessa funzione;
  - letto il giro e applicate le sue riscritture, `python3 scripts/feedback-build.py
    --approve-labels` scrive nel registro il testo in vigore di ogni chiave coperta, e le
    etichette escono dal DF successivo;
  - **una chiave che l'app non ha più esce dal registro da sé** (richiesta di Rocco del
    2026-11-14, quando il giro 1.2.0 di AIV ne ha trovate 30, rimaste dopo che le stringhe erano
    state tolte): ogni costruzione della pagina, e `--approve-labels`, la tolgono e la nominano, e
    `--check` si ferma su un registro che ne ha ancora una, quindi un commit del DF non ne
    contiene. Lo prova `check_gone_keys` di `scripts/feedback-interactive-check.py`.

  Quando una feature introduce o aggiorna copy italiano di
  interfaccia (paragrafi, pulsanti, toast, voci, ...), l'agente può redigere la proposta e
  far uscire la versione; il DF deve elencare **ogni** nuova stringa ITA in
  una sezione intitolata esattamente **Etichette testuali**, in basso, dopo le **Domande** e
  **prima** delle sezioni conclusive/archivio (`Aggiornamenti recenti`) e del PP. Ogni sotto-card mostra il
  testo ITA proposto per intero e un campo libero: ciò che l'utente scrive sostituisce la
  proposta al prossimo rilascio utile; campo vuoto = approvato. Non è una sezione di prove
  (niente esiti, fuori dai contatori). Assente o vuota → sezione nascosta.
  ⚠️⚠️ **Dopo la prima conferma un'etichetta esce dal DF**: è risolta (campo vuoto, o testo
  dell'utente applicato), oppure, se servono chiarimenti o modifiche, torna nel brief. Non
  resta in pagina per un secondo giro.
- ⚠️ **Sotto il campo di Altro, nella colonna della pagina, due righe** (istruzione
  dell'utente, 2026-10-03):
  1. la riga divisa **esattamente a metà**: a sinistra il `+` tratteggiato degli allegati, a
     destra i quattro tasti di formattazione, che si dividono la metà in parti uguali;
  2. i sei comandi di consegna come **icone con tooltip**, ognuno largo 1/6 della riga, in
     quest'ordine: `Azzera tutto`, `Copia il riepilogo`, `Esporta`, `Importa`,
     `Salva`, `Invia`. `Copia il riepilogo` copia negli appunti e basta: il testo non compare
     in nessun campo.
  ⚠️⚠️ **Nel pannello mobile le file sono due, sempre visibili, di sei tasti uguali su tutta la
  larghezza, alti 42 px** (sua istruzione del 2026-10-06), in quest'ordine: `Invia`, `Link`,
  `Codice`, `Grassetto`, `Corsivo`, `+`; poi `Azzera tutto`, `Copia il riepilogo`, `Esporta`,
  `Importa`, `Salva`, `Chiudi`. L'ordine lo dà il CSS: nella pagina i tasti restano dove sono. Dal 2026-10-04 era una fila sola a due stati, con
  `Consegna` e `Torna` per passare dall'uno all'altro (mockup `Altro_mobile`): i due commutatori
  non ci sono più. `Chiudi` ha preso il posto della × in alto e di quella in basso a destra.
  Sotto le file ci sono gli allegati di Altro (sua istruzione del 2026-10-06), che con la
  tastiera aperta restano sotto di lei.
  ⚠️ **L'overlay `Consegna e copie` non c'è più dal 2026-10-03**, e con lui la pressione lunga
  su Salva che lo apriva su desktop. I messaggi dei comandi compaiono nella striscia dei
  conteggi (su desktop in cima ad Altro),
  sotto lo stato del salvataggio (`#action-message`). Gli identificativi `#save`, `#copy`...
  sono sui pulsanti della pagina; la copia nel pannello mobile li riconosce da `data-command`.
- ⚠️ **Ritocchi del 2026-10-04 (sue richieste)**: l'introduzione diceva soltanto la riga di
  riepilogo (tolta il 2026-11-08), su mobile non c'era, e dopo il titolo viene subito `Scarica Difform` (sua istruzione, 2026-10-04 sera); `Invia` risponde anche con un toast in basso, e se qualche prova è ancora senza esito il giro parte lo stesso e il toast lo ricorda (*Hai dato riscontro a X punti su Y.* e, a capo, *Completa la verifica prima di inviare.*, con le due righe centrate; sue richieste del 2026-10-11 e del 2026-10-12, testo approvato da lui il 12): contano solo le prove del contatore, non domande, etichette e Altro; il campo in cui
  si scrive non ha il bordo colorato; le miniature degli allegati sono due per riga; il codice
  inline è reso nell'editor come grassetto, corsivo e link; su desktop `Prossimi passi` segue
  l'ultimo riquadro a 18 px e, a fine pagina, finisce dove finisce `Altro` (lo spazio in fondo lo
  calcola `feedback-ui.js`, variabile `--df-tail`); `Esci` ha 7 px a destra; `⌘↑` e `⌘↓`
  (`Ctrl` altrove) portano a inizio e fine pagina fuori dai campi.
- La **B** del grassetto è un tracciato SVG, non testo: ricavata dalla B di Arial Bold
  (Liberation Sans Bold, con le stesse misure), alla stessa dimensione e allo stesso tratto
  della lettera di prima, perché la sua resa non dipenda dai caratteri installati.
- Da scollegati, l'accesso è una pillola sola `Accedi con GitHub`, ancorata a destra della
  riga del titolo.
- La versione di Difform del giro nel DF è testo fisso (`spec.version`); la conferma avviene solo
  con la casella `installata` della riga di download (`installed` = versione del giro o vuoto).
- **Un'immagine incollata resta com'è, dal 2026-10-17** (in AIV dalla 6.29): PNG, JPEG, WebP e
  GIF entrano così come sono negli appunti, gli altri formati diventano PNG; ognuna si chiama
  `appunti-N` col primo numero libero del riquadro. Prima diventavano tutte un PNG chiamato
  `clipboard.png`. Lo presidia `scripts/feedback-interactive-check.py`.
- Allegati mediante selettore e trascinamento nelle verifiche e in Altro:
  PNG, JPG, WebP, GIF, SVG, ZIP, dal 2026-11-08 (`Scaffale`, sua richiesta) EPUB, CBZ, CBR, RAR
  e Markdown (`.md`), e dal 2026-11-13 (`Bobina`, sua scelta) JSON, MP4 e testo semplice (`.txt`).
  Originali interi, nomi conservati, file scaricabili.
  Limiti attuali: 8 MB per file, 20 MB totali, 30 allegati per riquadro. Un file oltre gli 8 MB è
  rifiutato con un messaggio che lo nomina, prima del conto dei 20 MB (le clip MP4 sono il caso
  più probabile).
  I formati senza un'immagine da mostrare hanno al suo posto un rettangolo arrotondato (raggio 12
  px, alto 110 px, sfondo del codice in linea) con l'estensione al centro (`ZIP`, `EPUB`, `CBZ`,
  `CBR`, `RAR`, `MD`, `JSON`, `MP4`, `TXT`; per lo ZIP sua richiesta del 2026-10-24;
  `.file-kind`), sopra il nome e `Scarica` con l'estensione.
  - **L'elenco ha una fonte sola per la pagina**, `fileKinds` di `publish/feedback-data.js`, e una
    per il server, `cloud/feedback/attachment-types.mjs`, che il Worker, il trasferimento dei giri e
    `scripts/feedback-read.mjs` importano (dal 2026-11-13 anche con l'estensione di ogni tipo, che
    dà il nome ai file del giro aperto); le due vanno cambiate insieme, perché il server non legge
    il codice della pagina.
    Quello che il selettore dei file offre, in ogni campo, è `ACCEPT` di `scripts/feedback-build.py`,
    che il modello riceve come `__ACCEPT__` (dal 2026-11-13, rilievo DF-15 del giro `Vaglio`: fino
    ad allora il campo di una prova offriva solo immagini e ZIP); lo presidia
    `check_attachment_kinds`.
  - **Il tipo lo decide l'estensione**: i browser danno a questi formati tipi diversi, o nessuno.
    EPUB e CBZ devono cominciare come uno ZIP, RAR come un RAR (`Rar!`), CBR come l'uno o l'altro,
    perché un CBR può essere uno ZIP rinominato, MP4 con `ftyp` nei byte da 4 a 7; Markdown, JSON e
    testo semplice sono testo e non hanno controlli. Un file con un'altra estensione e il tipo
    `text/plain` entra come testo semplice, e nell'esportazione si chiama `.txt`.
  - Il Worker serve ogni allegato come download (`octet-stream`, `attachment`, `nosniff`), qualunque
    sia il tipo, quindi nessun file caricato si apre nel browser.
- ⚠️ **Un allegato si rinomina e si cita** (richiesta dell'utente, 2026-10-05):
  - `Rinomina` cambia il solo `name`, dentro la scheda: il campo contiene il nome senza
    estensione, l'estensione resta accanto e non si modifica, `Invio` o l'uscita dal campo
    confermano ed `Esc` annulla (sua istruzione del 2026-10-06); un nome scritto con
    l'estensione non ne prende una seconda; l'originale e il suo `storageKey` non cambiano;
  - mentre si scrive in un campo, un clic sull'allegato inserisce al cursore il suo nome con
    l'estensione **come codice inline**, formattato nell'editor (dal 2026-10-06; prima fra apici
    dritti); la pressione è trattenuta, così il campo tiene fuoco e cursore. Su desktop nome e
    miniatura mostrano la mano al passaggio;
  - **solo nell'overlay mobile**, se nessun campo ha il cursore (la tastiera chiusa può
    toglierlo), il tocco copia negli appunti il nome fra backtick (`` `nome.png` ``) e lo dice
    con un avviso (sua istruzione del 2026-10-06);
  - il nome è centrato, a 14px e staccato dalla miniatura e dai tasti; `Rinomina` ed `Elimina`
    (fino alla sera del 2026-10-06 `Rimuovi`) sono su una fila centrata, larghi uguali e alti
    40px. Su mobile sono due icone (matita e cestino), con lo stesso nome per il lettore di
    schermo; sul desktop l'icona viene prima della parola, perché le sole parole a colpo d'occhio
    si confondevano (sue istruzioni del 2026-10-06).
- Collegamenti esterni in nuova scheda con `noopener noreferrer`. La favicon del DF è, come in AIV e
  in Aomidori, il blocco note in `#43B59E` col glifo dell'app intagliato (richiesta di Rocco del
  2026-12-01): `assets/feedback-favicon.svg`, con `assets/feedback-favicon.png` a 32 px per i
  browser che non leggono l'SVG. Il glifo è quello di `Assets/Icon/Difform-glyph-mono.svg`, coi
  tratti uniti in una forma sola, nel riquadro che occupa il glifo di AIV.
- `Azzera tutto` richiede conferma e riguarda la bozza su tutti i dispositivi.
  Un comando disabilitato non indica un caricamento: cursore normale e aspetto coerente,
  anche per il selettore di `Importa`.

## Dati, privacy e compatibilità

Il JSON usa `schema: 1`, `project: Difform`. La bozza contiene:

| Campo | Significato |
|---|---|
| `version`, `installed` | Versione del documento; `installed` vale la stessa stringa solo se Rocco ha spuntato 'Sì, ho installato questa versione', altrimenti stringa vuota (non è più un campo libero) |
| `device` | Il Mac: modello e versione di macOS (il nome della chiave viene dallo schema di AIV) |
| `entries` | Risposte per ID: `status`, `comment`, `images` |
| `decisions` | Decisioni per ID: `choice`, `comment`. Dal 2026-10-08 contiene le risposte al blocco `Domande` (`choice` è la lettera, o `rimando`); dal 2026-10-03 a quel giorno la pagina non ne poneva, e la chiave resta comunque: il Worker la richiede, e una bozza vecchia la conserva intatta |
| `labels` | Etichette testuali per ID: `revision` (campo libero; assente nei JSON vecchi → `{}`) |
| `notes`, `extra.images` | Osservazioni libere e relativi allegati |
| `updated`, `completed` | Data del salvataggio e della preparazione del giro |

`images` è il nome storico anche per gli ZIP: non cambiarlo senza migrazione.
**Al cambio di giro la bozza riparte da capo** (dal 2026-10-16, scelta B1 di Rocco): restano il
Mac e le decisioni; escono `Altro` coi suoi allegati, la conferma della versione installata, e
**tutte** le risposte e le revisioni delle etichette, comprese quelle delle prove riproposte. Il giro
inviato le ha già consegnate, quindi una prova che torna dopo una correzione riparte da `Non
provato`. Dal 2026-10-03 al 2026-10-16 restavano le risposte alle prove ancora in pagina: la pagina
2.10 ha riproposto `1.76-02` e `2.00-10` col loro identificativo, e Rocco le ha ritrovate già su `Non
approvato`, coi commenti del giro 2.01. Prima del 2026-10-03 si accumulavano tutte: un JSON del 3.42
di AIV conteneva 76 risposte dal giro 3.13 in poi, e importato sembrava vuoto. L'importazione dice
quante risposte riguardano prove non più in pagina. Lo presidia
`scripts/feedback-interactive-check.py`, con una bozza di un giro inviato che ha una risposta su una
prova ancora in pagina: col codice di prima fallisce.
⚠️⚠️ **Un DF cumulativo conserva `Altro` del giro che prosegue** (regola di Rocco del 2026-10-12,
`Roccobot.md` § '🚪 Il lavoro nuovo comincia dopo l'invio del giro precedente', e sua scelta A1 del
2026-10-15 per il campo libero): con la deroga la versione nuova si rilascia e il DF cumulativo va in
scena subito, mentre lui sta ancora compilando il giro vecchio. La fonte lo dichiara con una riga sua
sotto quella della versione, `Prosegue il giro **2.00**.`, che il generatore passa alla pagina come
`continues`: una bozza salvata su una pagina qualunque della serie, dal giro nominato a quello prima
della versione in pagina, tiene `Altro` coi suoi allegati e le risposte alle prove ancora in pagina,
e perde solo la conferma della versione installata. ⚠️⚠️ **La riga vale solo finché il giro non è
inviato**: il DF che esce dopo l'invio la toglie, o la pagina terrà `Altro` e le risposte di un giro
già consegnato. È successo con la 2.10, uscita dopo l'invio del giro 2.01 con la riga `Prosegue il
giro **2.00**.` copiata dal DF precedente: Rocco ha ritrovato in `Altro` le note già inviate. La riga nomina sempre il giro da cui la serie è partita, anche dopo più versioni di fila,
e le versioni si confrontano numero per numero, perché qui sono SemVer (`roundOrder`, voce sulle
versioni in testa a questa guida). Il generatore si ferma se il giro
nominato è quello in corso o non ha più prove in pagina. Lo presidia
`scripts/feedback-interactive-check.py`, con una bozza del giro che prosegue e una della pagina di
mezzo: col codice di prima falliva, perché `Altro` restava vuoto.
- ⚠️ **Portato da AIV il 2026-10-15**: AIV lo aveva dal 2026-10-12, e qui la pagina svuotava `Altro` a
  ogni versione nuova, cumulativa o no, senza che la differenza fosse dichiarata. Era una modifica
  non portata (`Roccobot.md` § '🔁 Il giro del collaudo', omologhi). Una serie con un DF solo alla
  fine, come la 1.76-2.00, non ne aveva bisogno: la riga serve quando il DF esce a ogni versione.
**Gli allegati sono file veri**, mai testo: nella pagina e nella bozza del browser un
allegato è `{name, type, size, blob}`, con i byte originali (dal 2026-10-03; prima erano testo
base64, un terzo più pesante e tenuto per intero nella memoria della pagina).

**`Esporta` scrive uno ZIP senza compressione** (`feedback-zip.js`, senza librerie):
`feedback.json` con le risposte, e accanto gli allegati coi nomi corti scelti
dall'utente, cioè la posizione della prova su due cifre più una lettera (`01a.png`, `01b.jpg`,
`02a.webp`), `00` per Altro (`00a.png`), e l'identificativo per le risposte a prove non più in
pagina (`3.40-02a.png`). Ogni allegato in `feedback.json` è `{name, type, size, file}`:
`name` è il nome originale, `file` quello nello ZIP. **`Importa` accetta lo ZIP** (anche
ricompresso da un altro programma) **e i JSON esportati prima del 2026-10-03**, con gli
allegati in base64 (`data`), che il controllo di validità trasforma in file veri.
Sul cloud il JSON contiene riferimenti SHA-256 `storageKey`; gli originali rimangono nel
bucket privato. Il caricamento verifica dimensione e hash prima di ricostruire il JSON
completo. Il servizio carica al massimo tre allegati in parallelo e riusa quelli già presenti.

Una nuova proprietà deve essere mantenuta da validazione, copia della bozza, recupero,
importazione/esportazione, riepilogo e validazione server. Verifica sempre i vecchi JSON
e le risposte già esistenti. Non resettare la bozza per facilitare un aggiornamento.

La pagina servita dal Worker ha una `Content-Security-Policy` (dal 2026-10-03): solo i suoi
script, stili, caratteri e API, e immagini solo da sé o dagli allegati in memoria (`blob:`).
Chi aggiunge una risorsa esterna o uno stile in linea allarga la regola nel Worker, o il browser
la blocca; il controllo cloud fallisce se il browser segnala un blocco.

Le risposte personali e gli allegati non entrano nei commit pubblici, nei log o nel brief.
L'accesso cloud è riservato al proprietario GitHub, ID `10722164`; gli agenti ricevono il
giro reso leggibile con Invio e richiesto esplicitamente in chat. Essere manutentore non autorizza a leggere il suo
database privato. `Invia` rende leggibile una copia del giro, senza avviare lettura o lavorazione.
Il salvataggio della bozza da solo non rende leggibili le nuove modifiche.

## Servizio e gestione degli errori

Cloudflare Workers Free serve pagina e API sulla stessa origine. Supabase Free conserva
PostgreSQL e bucket privato `difform-feedback`. GitHub conserva il codice. R2 non è utilizzato.
Credenziali e token rimangono sul server; la guida cloud descrive i cinque campi Actions,
OAuth, SQL e configurazione. Non chiedere segreti in chat e non metterli nella pagina.

Dal 2026-10-06 la pagina cloud tiene nel browser una **copia di sicurezza** della bozza (scelta
R2 del proprietario, dopo una bozza persa per una sessione scaduta): IndexedDB `difform-feedback-backup`,
scritta prima di ogni salvataggio nel cloud e segnata come arrivata quando il cloud conferma. Una
copia non arrivata e più recente di quella del cloud si offre al caricamento successivo; `Esci` la
cancella. Non è una seconda fonte: il cloud resta la bozza, e la copia serve solo a recuperarla.
Dalla stessa data la sessione si rinnova a ogni uso (un giorno dopo l'ultimo rinnovo, per altri 7
giorni), fino a 60 giorni dall'accesso con GitHub (R1, `worker.mjs`). La copia su
GitHub Pages, che conservava il vecchio salvataggio locale, non è più pubblicata dal
2026-10-03 (decisione del proprietario). Dal 2026-10-15 il sito vive nel repo del sito, e
`publish/` contiene solo la pagina del documento e i suoi file, che il Worker serve come asset. Se una vecchia
bozza servisse, la pagina si recupera dalla storia git e si apre in locale.

Il salvataggio usa una revisione UUID e un confronto atomico in PostgreSQL. Cloudflare
può trasformare `"revisione"` in `W/"revisione"` durante la compressione: client e server
rimuovono il prefisso W/ prima di confrontare la stessa revisione. Conserva questa gestione
sia sul caricamento/salvataggio sia sul controllo HEAD. Non aggirare un vero conflitto
ritentando con la revisione corrente: sovrascriverebbe un altro salvataggio.

La pagina si sincronizza al ritorno nella scheda e ogni 15 secondi, quando non ci sono
modifiche locali. Senza accesso i campi e l'importazione sono disabilitati con un messaggio
esplicito. Un errore o conflitto conserva le modifiche nella scheda e indica `Non salvato`:
esportare prima di chiudere o ricaricare. Attendere `Salvato nel cloud` prima di considerare
confermata la scrittura. La sessione dura sette giorni; la chiave di sessione viene
conservata dai deploy successivi.

Le revisioni precedenti sono conservate nel database, ma non costituiscono un backup
indipendente. Gli originali scollegati non vengono cancellati automaticamente: lo spazio
occupato può superare quello della bozza. La pausa del progetto Supabase non equivale a
cancellazione; limiti, recupero e precauzioni sono nella guida cloud. Non promettere
conservazione illimitata né considerare un dump SQL una copia degli allegati Storage.

## Aggiornare e pubblicare

1. Registra obiettivo e stato nel brief prima di un intervento su più passi.
2. ⚠️ **Prima la build del giro**: il DF di collaudo di una versione esce appena la versione da
   provare è costruita e verificata (regola di Rocco del 2026-10-23 per ogni progetto, salvo una
   release cumulativa scelta con lui: `Roccobot.md` § '🔁 Il giro del collaudo'). Vale quando il DF
   introduce o aggiorna prove di collaudo per una **nuova versione app**. Un ritocco **solo
   UX/documentale** del DF (layout, Altro, controlli, copy di manutenzione) si pubblica subito
   dal Mac **senza** una build nuova. L'intestazione della pagina rimanda all'ultima release
   di GitHub (`install` del profilo `mac` in `scripts/feedback_profiles.py`): se la
   build del giro non è ancora pubblicata là, la voce del giro dice dove trovarla, col percorso e il
   pulsante `Copia`. Per l'edizione del Mac App Store, quando avrà un giro suo, il canale è
   TestFlight, come in Aomidori.
   ⚠️ **Il DF nasce dopo il merge del codice, dal ramo principale** (istruzione di Rocco, 2026-10-25,
   sulla 7.10 di AIV: *doveva già essere così da secoli*; vale per tutti i progetti, e la regola
   omologa è nel manuale di AIV, passo 2 di 'Aggiornare e pubblicare'). Un agente che lavora a una
   versione apre la sola PR del codice; il DF lo prepara chi pubblica, dopo il merge, su un ramo nuovo
   preso da `main`. Con la 7.00 e con la 7.10 di AIV la PR del DF era nata sopra quella del codice
   ancora aperta, quindi conteneva anche il codice e dopo il merge è stata ricostruita a mano, con i
   controlli da rifare.
3. Aggiorna le fonti corrette e conserva tutte le risposte aperte. Se il proprietario sta
   compilando, prepara una bozza senza ripubblicarla, salvo sua richiesta esplicita.
4. Rigenera e verifica dalla radice di Difform:

   ```sh
   python3 scripts/feedback-build.py
   python3 scripts/feedback-build.py --check
   python3 scripts/feedback-check.py publish/feedback.html
   node scripts/js-tests/feedback-lines.js publish/feedback.html
   ```

   Il controllo misura anche le righe vere della pagina, in Chromium (`check_line_ends`), e
   l'ultimo comando le misura in WebKit, il motore di Safari (una volta sola, prima: `npm install
   --prefix scripts/js-tests`; WebKit c'è sul Mac, non nei container del cloud), a 360, 390, 412 e
   1280 px: nessuna riga finisce con una parola di una o due lettere, né con un numero la cui unità
   va a capo (`Legatura`, 2026-10-17). Il generatore lega quelle parole a ciò che segue con uno
   spazio unificatore, anche nel codice e nei titoli delle etichette; il testo proposto di
   un'etichetta resta com'è. Dal 2026-11-13 (rilievi DF-12 e DF-13 del giro `Vaglio`) lega anche i
   segni consequenziali (`→`, `›`, `>`) alla parola prima e a quella dopo, anche nel codice, e
   l'ultima parola di un titolo sotto i dieci caratteri alla precedente (`bind_title`, per prove,
   etichette e domande); i due controlli guardano anche quelli. Una catena lunga legata per intero
   può uscire dalla pagina a 320 e 360 px: si riscrive in due pezzi nella fonte. Lega anche lo
   spazio dopo un grassetto, un corsivo o un link che finisce con una parola corta (`tie_after`: in
   *note A e* seguito da un **B** in grassetto lo spazio dopo la B appartiene al testo che segue,
   dove `bind` non vede la parola), e la frase fissa delle etichette in `scripts/feedback-page.html.in`
   ha i suoi `&nbsp;` scritti a mano, perché il modello non passa dal generatore. Nel foglio di
   stile, `text-wrap: pretty` su tutta la pagina.

   I primi tre comandi, senza quello in WebKit, sono anche il cancello di
   `scripts/feedback-publish.sh`, che non pubblica una pagina diversa dalle fonti o che non supera
   il controllo. Dal 2026-11-13 (scelta `Controllo-01` di Rocco sul rilievo DF-05 del giro `Vaglio`)
   `--check` gira anche nell'hook `.githooks/pre-commit`, per ogni profilo di
   `scripts/feedback_profiles.py`, quando il commit tocca una fonte, un registro delle etichette, una
   pagina, il generatore o i profili: una pagina non rigenerata si ferma al commit.

   Con un giro senza prove aperte il controllo verifica che la pagina parta senza errori e
   senza schede, poi genera una copia temporanea con una prova di sintesi (lo stesso
   generatore, con `--source` e `--output`) e la esercita per intero: la copia non tocca
   `publish/`.

5. Se cambi cloud, protocollo o salvataggio, esegui anche `npm --prefix cloud/feedback test`
   e la prova con due sessioni browser `scripts/feedback-cloud-check.py`, avviando i servizi
   locali come descritto nella guida cloud. Usa esclusivamente chiavi e dati fittizi.
   Il controllo remoto usa il proprietario sintetico `0`, mai la bozza personale.
6. Un difetto segnalato richiede la prova che lo riproduce prima del fix. Mantieni le
   verifiche di concorrenza, intestazioni W/, originali e recupero dopo errori.
7. Se cambi gli asset, aggiorna il parametro di versione dei relativi script/CSS nel
   generatore per evitare una pagina nuova con codice vecchio. Non forzare ricariche.
8. Esegui i controlli del diff e del messaggio con `refcheck.py`, poi commit e push su `main`
   secondo le regole del repository, incluso il footer `Agent` della piattaforma effettiva.
9. Pubblica dal Mac con `scripts/feedback-publish.sh`, dopo il push: rifà i controlli del lavoro
   `check` di `feedback-cloud.yml` (prove node, due dispositivi sul Worker locale, pagina e suoi
   controlli), poi `wrangler deploy` con l'accesso di Wrangler del Mac e la verifica online
   (`cloud/feedback/publish-check.mjs`: dati della pagina, API anonima 401, ogni script e stile
   online uguale al file locale). Non consuma minuti di Actions. Il flusso `Feedback cloud` parte
   solo a mano, per ciò che vuole le chiavi di GitHub e Supabase: i controlli preliminari, il
   candidato temporaneo di `release-check.mjs`, un secret da aggiungere o cambiare.
   Il DF non fa parte del sito, che
   dal 2026-10-15 vive nel repo del sito. Una modifica delle sole istruzioni agli
   agenti non richiede una release nuova.
10. Comunica a Rocco in chat il piano scelto per la release successiva e il riepilogo `Prossimi passi` del DF, poi comunica risultato, verifiche e collaudo da fare; aggiorna il brief con il residuo.
   Non chiudere il collaudo dell'app sulla sola riuscita del documento.

Un agente che non lavora sul Mac può aggiornare il repository e chiedere la pubblicazione a
una sessione sul Mac; il flusso `Feedback cloud` si avvia a mano solo con avviso e stima.
Se non può pubblicare, lascia una modifica concreta e verificata e indica
nel brief il passaggio mancante, senza creare un secondo documento o un nuovo indirizzo.

## Invio e presa in carico: due fasi

1. **Invia rende leggibile il giro**, solo dopo un salvataggio riuscito. Non esegue
   workflow di lettura, non avvisa un agente e non avvia lavori. Il proprietario può
   modificare, salvare e inviare di nuovo liberamente. Il nuovo invio sostituisce
   la versione proposta; le modifiche non ancora inviate restano nella bozza.
2. **La richiesta esplicita in chat autorizza la presa in carico**, per esempio
   `Leggi l'ultimo giro di feedback`. Solo allora l'agente esegue il recupero.
   Nessun monitoraggio automatico di salvataggi o invii, nessuna lettura preventiva.
3. ⚠️⚠️ **Subito dopo il recupero, e prima di qualsiasi lavoro prodotto**, si travasa
   **tutto** nel brief privato `Roccobot/tools/.memo/LATEST.md` (esiti, commenti,
   decisioni con chiave, note del campo libero, ordine di lavoro). Solo dopo si
   tocca il codice. Regola universale: `rules/Roccobot.md` § '📋 Prima cosa: tutto
   nel brief, prima del lavoro prodotto'. Allegati e JSON restano fuori dal repo.
   ⚠️ Le prove 'Tutto OK' non entrano, e quando la versione è pubblicata la sua voce si
   riscrive al solo residuo: `refcheck.py` blocca nel brief il segno ✅ e la formula
   'fatta e pubblicata'.

4. ⚠️⚠️ **Prima di chiudere l'elaborazione del giro: audit obbligatorio contro
   l'export precedente** (`rules/Roccobot.md` § '🔍 Audit obbligatorio').
   **Documento di feedback = sorgente del lavoro aperto; brief = piano d'azione
   documentato + backlog (non archivio/changelog). Una richiesta esce dal DF solo se è
   fatta nel prodotto o scritta nel brief; dal brief esce solo quando è fatta.** Si rilegge il JSON del
   giro **prima** (o l'allegato rimesso in chat) e si verifica che ogni Non
   approvato / Accettabile / nota del campo libero / decisione operativa sia
   *fatta con prova*, *nel brief e/o ancora nel documento*, oppure *cancellata
   esplicitamente*. Mai far sparire una richiesta. Differito resta in sospeso;
   parziale ≠ completo. Il nuovo documento non azzera quei debiti.

**Lettura diretta predefinita**. Usa Node 24 dalla radice del repo. Sul Mac il
lettore usa il Portachiavi. Per la configurazione consulta la guida del Worker in `cloud/feedback/README.md`, sezione `Lettura diretta del giro inviato`.
Ometti `--version` per l'ultimo giro inviato. Per verificare solo l'accesso usa
`--verify-only`. Nessuno di questi comandi avvia GitHub Actions.

```sh
node scripts/feedback-read.mjs --version 1.0 --output /tmp/difform-feedback-1.0.json
```

**Recupero alternativo con GitHub Actions**. Solo su autorizzazione, aggiungi
`--actions` al comando di lettura con GitHub CLI autenticato come proprietario.
Se manca GitHub CLI, prepara la richiesta, avvia manualmente il workflow e scarica
l'artefatto con gli strumenti GitHub della sessione prima del secondo comando.

```sh
node scripts/feedback-read.mjs --prepare --dir /tmp/difform-chiave --version 1.0
node scripts/feedback-read.mjs --open feedback-envelope.zip --dir /tmp/difform-chiave --output /tmp/difform-giro/giro.json
```

Il primo crea la cartella privata con chiave e richiesta e stampa gli ingressi di `feedback-read.yml`
(`request_id`, `public_key`, `requested_at`, `version`, `verify_only`), da passare così come sono;
il secondo apre l'artefatto (ZIP o JSON), scrive il giro e gli allegati accanto (`allegato-1.svg`...),
e solo allora cancella la cartella con la chiave. Un'apertura fallita tiene la chiave, e si riprova
sullo stesso artefatto. Prima di questi due comandi ogni passo si scriveva a mano, ed è lì che i
recuperi del 2026-10-06 sono falliti tre volte. Lo prova `scripts/feedback-read-test.mjs`.

Solo il percorso alternativo usa il workflow `Leggi feedback inviato`, con chiave pubblica temporanea.
Il server recupera dalla storia l'ultima copia inviata entro la data di avvio della
richiesta: nuovi invii mentre il workflow gira non cambiano il giro preso in carico.
Il contenuto e gli originali vengono cifrati con AES-256-GCM; la chiave viene protetta
con RSA-OAEP. Nei log e negli artefatti GitHub non compare feedback in chiaro. La chiave
privata rimane in memoria nella sessione dell'agente. Il risultato decifrato viene scritto
fuori dal repository, con permessi privati; non commetterlo. L'artefatto cifrato viene
rimosso dopo il recupero o scade dopo un giorno. Nessuna chiave Supabase passa all'agente.

Il workflow ammette solo richieste avviate dal proprietario GitHub e non ha trigger su
push, salvataggio o Invio. L'accesso GitHub è necessario: non è una lettura pubblica.
Negli ambienti con rete limitata, il download degli artefatti GitHub richiede anche
`*.blob.core.windows.net`: GitHub usa più server Azure per gli allegati. Aggiungi il
dominio alla configurazione senza rimuovere quelli esistenti e verifica il download
con `--actions --verify-only` prima di dichiarare pronto il collegamento.
Se una piattaforma non può eseguire il comando, lo dichiara; JSON/riepilogo manuali
restano disponibili come alternativa. Registra nel brief la revisione presa in carico
(`cloudRevision`) e il lavoro risultante, senza contenuti o allegati personali.

Per verificare solo il percorso alternativo con Actions e dati sintetici:

```sh
node scripts/feedback-read.mjs --actions --verify-only --output /tmp/difform-feedback-transfer-test.json
```

La prova usa un proprietario sintetico con zero iniziale, dati e SVG fittizi. Verifica
Supabase, selezione della copia inviata, cifratura, artefatto e decifratura, senza aprire
il giro reale. La suite `feedback-transfer-test.mjs` verifica anche modifiche non inviate,
invii successivi, filtro temporale, originali, chiave errata e manomissioni.
