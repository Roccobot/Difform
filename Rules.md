# Rules.md: regole del progetto Difform (repo `Roccobot/Difform`)

> **Versione**: 1.10
>
> **Cos'è questo file.** Il testo completo delle regole di **Difform**. Vale per **tutti gli
> agenti**: il nucleo, cioè ogni regola in una riga, vive in `AGENTS.md`, e questo file ne dà il
> perché. Nessun agente lo carica da sé: si legge per intero prima di lavorare su una cosa di cui
> parla. Le regole trasversali vivono nell'hub `Roccobot/roccobot.github.io` (`AGENTS.md` e
> `Rules.md`), quelle universali in `rules/Roccobot.md` di `Roccobot/tools`.

## 🧭 Che cos'è

- **Un'app per macOS nativa che confronta file di testo e cartelle**, scritta in Swift e SwiftUI,
  per Apple Silicon e macOS 26 o successivo. Le funzioni sono elencate nel `README.md`.
- **La 1.0 è pubblicata il 2026-11-29**: release `v1.0` del repo, con `Difform-1.0.zip` firmato
  Developer ID e notarizzato da Apple.
- **Licenza PolyForm Shield 1.0.0** (`LICENSE.md`, SPDX `LicenseRef-PolyForm-Shield-1.0.0`):
  gratuita per chiunque, aziende e uso commerciale compresi; è vietato solo usare il codice
  per creare un prodotto concorrente, anche gratuito. Il codice è source-available, non open
  source OSI.
- **Il clone vive in `~/Developer/Difform`**, accanto agli altri (richiesta di Rocco del
  2026-11-29). È nato nel progetto di Craft Anything (`~/Developer/Craft Anything`), che lo trova
  ancora in `app/`, un collegamento al clone; dal 2026-11-30 Craft Anything non serve più al
  lavoro (sua indicazione). I comandi qui sotto si lanciano dalla radice del clone.
- **Sessione titolare**: `Mac Apps` (fino al 2026-11-30 `Difform | Aomidori`), locale sul Mac di
  Rocco, che segue anche Aomidori (registro del brief).

## 🔒 Che cosa non entra mai nel repo

- ⚠️⚠️ **`MECHANICS.md` e `mechanics.json` restano fuori, e non si pubblicano mai**: sono la scheda
  del comportamento che Craft Anything tiene per l'app, e citano i materiali studiati all'inizio.
  Vivono nella cartella, esclusi da `.gitignore`, e si aggiornano a ogni modifica di una funzione.
  Per lo stesso motivo nessun file del repo, regole comprese, nomina quei materiali.
- ⚠️ **Tutto ciò che riguarda Difform vive nella cartella del clone**, escluso da `.gitignore` se
  privato, con due eccezioni: le chiavi di firma, che restano fuori anche da lì, e i file di prova,
  in `~/Developer/_TestFiles/Difform/` (regola universale, `rules/Roccobot.md` § '🗂️ I file di un
  progetto vivono nel suo clone', nata qui il 2026-11-30). Qui vale per il profilo dello Store, in
  `difform-profiles/`, che `Tools/appstore-pkg.sh` cerca lì, e per la chiave di Sparkle (sezione
  sugli aggiornamenti, più sotto).
- Fuori dal repo anche `Assets/Mockups` (le prove di disegno, circa 30 MB), `build/`, `.build/` e
  `.build-appstore/`, e i file `.DS_Store`.

## 🧰 Build e prove

Dalla radice del clone:

| comando | che cosa fa |
|---|---|
| `make` | la versione completa in `build/Difform.app`, col comando `difform`, la configurazione di Git e il connettore MCP |
| `make appstore` | l'edizione del Mac App Store in `build/AppStore/Difform.app` (bundle id `com.roccobot.macos.difform`, sandbox, senza MCP, comando e Git) |
| `make release` | firma Developer ID, notarizzazione col profilo `difform-notary` del Portachiavi, timbro, zip in `build/Release` (procedura in `Release.md`) |
| `make test` | le prove del motore, `DifformCore` |
| `make glyph`, `make doc-icons` | l'icona dell'app e le icone dei documenti `.dre` e `.difform`, disegnate con Core Graphics |

- **Dopo ogni modifica**: `make`, `make appstore` e `swift test`. La verifica di Craft Anything
  (`rebuild_check`) non si fa più dal 2026-11-30 (indicazione di Rocco).
- **Due edizioni, un codice solo**: le parti escluse dallo Store dipendono da `Edition.isAppStore`,
  vero con `-D APPSTORE`. Mai un secondo file che fa la stessa cosa.
- ⚠️⚠️ **Ogni miglioria o funzione nuova rilevante entra anche negli strumenti e nel manuale del
  connettore MCP** della versione completa (regola di Rocco del 2026-11-30): uno strumento in
  `ToolCatalog.tools`, la sua voce in `methodForTool`, il metodo in `AgentServer`, e una riga nel
  manuale `ToolCatalog.instructions`, che le prove di `MCPSessionTests` confrontano con l'elenco.
  L'edizione dello Store non ha connettore, comando né accesso libero al disco, e per lei non si
  aggiunge niente: riceve le stesse funzioni dell'interfaccia, dallo stesso codice.

## 🧪 Prove sull'app senza disturbare Rocco

Il Mac è il computer personale di Rocco, e le istanze di prova compaiono sul suo schermo.

- ⚠️⚠️ **Nessuna istanza di prova parte senza il suo sì alla domanda a scelta multipla**, nemmeno in
  background (sua regola, ripetuta il 2026-11-30 dopo una prova partita senza chiedere: la domanda
  a scelta multipla è l'unica che gli manda una notifica sul desktop). Vale per ogni `open` di
  `build/Difform.app` e per ogni metodo `debug_*`, che apre e fotografa finestre.
  - **Come**: le prove si raggruppano alla fine del lavoro, le domande che il lavoro può far nascere
    si fanno tutte prima, e poi si chiede una volta sola lo schermo, dicendo quali prove e per quanto
    tempo. Il lavoro che non apre finestre (`make`, `swift test`, regole) continua intanto.
  - ⚠️ **La domanda gli chiede anche come**: senza finestre a schermo (la modalità `headless`, con le
    foto fatte da `screenshot`, `debug_snapshot` e, per il tour, `debug_tour`) oppure con le finestre
    visibili. La sessione non sceglie per lui e poi non presenta la scelta come sua (sua correzione
    del 2026-11-30: *Avresti dovuto chiedermi tu se volevo o no una sessione headless*).
  - **Dopo il sì**: si aspettano almeno 20 secondi prima della prima istanza, si avvia `caffeinate`,
    e non si fanno altre domande fino al resoconto; una scelta che nasce intanto si prende con
    l'opzione consigliata e si scrive nel resoconto. A fine prove `caffeinate` si ferma.
  - ⚠️ **Il sì finisce quando finiscono le prove**: fermato `caffeinate` e dichiarato il lavoro a
    schermo concluso, una prova nuova (anche per una correzione chiesta da Rocco subito dopo) vuole
    una domanda nuova (sua correzione del 2026-11-30).
  - ⚠️ **Dalla 1.4.0 l'istanza di prova è una copia separata, e la copia di Rocco resta aperta**
    (sua richiesta del 2026-12-01): con `DIFFORM_INSTANCE=test` l'istanza ha le sue preferenze (il
    dominio `com.roccobot.difform.instance.test`), i suoi recenti, le sue scorciatoie e la sua
    cartella (`~/Library/Application Support/Difform/Instances/test`, dove scrive il suo file di
    collegamento), quindi non si chiede più di chiudere la sua copia, non la si riapre e le sue
    preferenze non si toccano. La regola è nel nucleo (`Instance`, con le prove). Con una build
    precedente alla 1.4.0 valeva il contrario: copia chiusa con una domanda a parte, e riaperta a
    fine prove perché il connettore MCP restasse collegato a lei.
  - È la stessa regola di Aomidori (`Rules.md` di quel repo, § '💻 Il Mac di Rocco').
- ⚠️⚠️ **I file di prova vivono in `~/Developer/_TestFiles/Difform/`**, mai fra i file di Rocco
  (Download, Documenti, Scrivania), nemmeno in sola lettura (sua regola del 2026-11-30). Una prova
  li crea lì, in una sottocartella col nome del lavoro, e li rimette come erano alla fine.
- **Si avviano in background**: `open -n -g build/Difform.app --env DIFFORM_INSTANCE=test --env
  DIFFORM_DEBUG_KEYS=1` (con `--args --launched-by-agent` per non aprire finestre), e non si
  aprono avvisi modali (una volta li ha chiusi lui mentre lavorava). Chiudere l'ultima finestra
  chiude l'istanza.
- **Con `DIFFORM_DEBUG_KEYS=1` il server locale** (porta e token in `agent-endpoint.json` della
  cartella dell'istanza, `~/Library/Application Support/Difform/Instances/test`) accetta i metodi `debug_snapshot`,
  `debug_settings`, `debug_key`, `debug_about`, `debug_file_menu`, `debug_replace`,
  `debug_recents_menu` e `show_tour`, oltre agli strumenti normali (`POST /v1/<metodo>` o
  `/v1/tool_call`).
- **Dopo le prove**: si chiude l'istanza, e si cancellano la sua cartella (`Instances/test`) e il
  suo dominio di preferenze (`defaults delete com.roccobot.difform.instance.test`); la copia di
  Rocco, i suoi recenti e le sue preferenze non sono mai stati toccati.
- **Non ancora verificati a schermo** (2026-11-29): i trascinamenti veri (sostituzione di un lato,
  più di due file), l'avviso di modifiche in sospeso quando si sostituisce un lato, la voce `Chiudi
  il pannello` con più schede, la sezione delle associazioni dei file in fondo a Integrazioni. Su
  questo Mac l'icona dei `.difform` può apparire generica, perché le copie fissate in `pinned/1` e
  `pinned/2` di Craft Anything dichiarano lo stesso tipo senza icona.

## 🗣️ Lingue

- **Interfaccia bilingue**: i testi sono in inglese nel codice, con `L("...")`, e la traduzione
  italiana in `Resources/it.lproj/Localizable.strings`, senza chiavi doppie.
- **Commenti al codice in inglese**, con le regole di carattere universali.
- **Messaggi di commit in inglese** (decisione della sessione titolare del 2026-11-29, nella
  modalità 'decidi tu' del progetto): la storia del repo, pubblico, è tutta in inglese, come le note
  delle release. Chiudono con la riga `Agent:` e il `Co-Authored-By:`. La chat con Rocco resta in
  italiano.
- **Il `README.md` è bilingue**, con l'inglese per primo; `AppStore.md`, `Release.md` e
  `Marketing/Video.md` sono guide interne, in italiano.

## 🌿 Ramo, versione e pubblicazione

- **Ramo principale `main`**, sincronizzato con `origin`.
- **Versione**: `CFBundleShortVersionString` in `Resources/Info.plist` è la fonte unica, e
  `CFBundleVersion` sale di uno a ogni versione pubblicata, su GitHub o sullo Store. Lo schema è
  **SemVer completo, sempre a tre numeri** (scelta di Rocco del 2026-11-30, dalla 1.2.0): 1.3.0 per
  una versione con funzioni nuove, 1.2.1 per una correzione, 2.0.0 per un cambio che rompe. La 1.0 e
  la 1.1 sono uscite a due numeri, e i loro tag (`v1.0`, `v1.1`) restano come sono.
- ⚠️ **Push e release solo quando li chiede Rocco.**
- **Le due distribuzioni**: la versione completa si scarica dalle release di GitHub (`Release.md`);
  l'edizione del Mac App Store segue `AppStore.md`, e Rocco carica il pacchetto con Transporter.

## 🔔 Gli aggiornamenti della versione completa (Sparkle)

- **La versione completa si aggiorna da sé con Sparkle 2** (richiesta di Rocco del 2026-11-30,
  card `Campanella`), il pacchetto binario ufficiale con la versione fissata in `Package.swift`.
  L'edizione dello Store non lo contiene: Apple non lo ammette, e il Mac App Store aggiorna da sé
  (`DIFFORM_APPSTORE=1` nel `Makefile`, e `make appstore` si ferma se l'app lo collega).
- **Comportamento di serie di Sparkle**: al secondo avvio chiede se cercare gli aggiornamenti da
  sola, poi controlla una volta al giorno; la voce `Controlla aggiornamenti…` è nel menu di
  Difform. Nessuna impostazione in più (decisione della sessione titolare, modalità 'decidi tu':
  la finestra di Sparkle ha già la sua casella).
- **Il nucleo decide se l'aggiornatore parte** (`UpdatePolicy`, con le prove): mai in un'istanza di
  prova (`DIFFORM_DEBUG_KEYS`), che non deve parlare con l'elenco né scrivere le impostazioni di
  Sparkle nelle preferenze di Rocco; mai senza un indirizzo `https` e una chiave pubblica vera.
- **L'elenco degli aggiornamenti** (appcast) è `Difform/appcast.xml` del repo dell'hub, servito da
  <https://roccobot.github.io/Difform/appcast.xml> (`SUFeedURL`); punta agli zip delle release di
  GitHub. La voce di ogni versione la scrive `make release` (`Tools/appcast_item.py`).
- **Le note che la finestra di aggiornamento mostra sono pagine del sito**, `Difform/notes/<versione>-en.html`
  e `-it.html` dell'hub, scritte da `Tools/release_notes.py` con le note della release, e la voce
  le indica tutte e due (`xml:lang="it"` per l'italiano), così Sparkle mostra quella della lingua del
  Mac (segnalazione di Rocco sulla 1.6.2, 2026-12-02: la pagina della release di GitHub, nella
  finestra, aveva il piè di pagina di GitHub e un elenco dei file che non finiva di caricarsi).
- ⚠️⚠️ **La chiave privata EdDSA** vive solo nel portachiavi di Rocco (account `difform`) e nella
  sua copia di riserva: mai nel repo né in chat, e mai lasciata in un file. Una copia installata si
  fida solo della chiave pubblica che contiene: persa la privata, quelle copie non si aggiornano più.
- **Un rilascio firma gli aggiornamenti dal portachiavi** (scelta `Chiavi-01` di Rocco, 2026-11-30):
  `make release` così com'è, e la prima volta Rocco sceglie `Consenti sempre` nella finestra del
  portachiavi. La copia di riserva serve solo per rimettere la chiave su un Mac nuovo e vive
  nell'archivio di Rocco, fuori dal Mac. Fino alla 1.2.2 le release erano firmate dalla copia di
  riserva, letta con `unzip -p` per non mostrare quella finestra.
- **La 1.0 non si aggiorna da sé**: Sparkle vale dalla prima versione che lo contiene.

## 🌐 Il sito

- **La pagina di download vive in `Difform/` del repo dell'hub**, servita da GitHub Pages su
  <https://roccobot.github.io/Difform/> (scelta di Rocco del 2026-11-29, online dallo stesso
  giorno), come quella di Aomidori. Si modifica là, con un commit dell'hub in italiano: è l'unica
  copia, e `Site/`, dove era nata, è uscita da questo repo.
- `APP_STORE_URL` nello script della pagina è provvisorio (una ricerca): si sostituisce col link
  vero quando l'app ha il suo Apple ID su App Store Connect. Sette tocchi sull'icona trasformano il
  pulsante in 'Scarica la versione completa', che porta all'ultima release di GitHub.

## 🔁 Il documento di feedback

- **Il collaudo passa dal documento di feedback** (DF), nato il 2026-11-29 come clone di quello di
  Aomidori (voce `Diorama` del brief, richiesta di Rocco: *per il momento clone di Aomidori*):
  fonte `docs/Feedback.md`, pagina `publish/feedback.html` generata da `scripts/feedback-build.py`,
  servita dal Worker `difform-feedback` (<https://difform-feedback.roccobot-b90.workers.dev/feedback>)
  coi dati nel progetto Supabase che i DF condividono, con nomi che cominciano con `difform_` e
  `difform-`. Come si aggiorna e si pubblica: `docs/Feedback-maintenance.md`; il servizio e la sua
  configurazione: `cloud/feedback/README.md`.
- **Si aggiorna a ogni versione pubblicata**, con una prova per ogni funzione nuova o cambiata, e
  le etichette dei testi italiani nuovi o cambiati: il generatore si ferma se un testo di
  `Resources/it.lproj/Localizable.strings` non è né approvato in `docs/Labels-approved.json` né fra
  le etichette del giro. Il registro parte dai testi della 1.0, già pubblicati.
- **Una modifica al funzionamento del DF vale anche per quelli di AIV e di Aomidori**, e viceversa
  (`Roccobot.md` § '🔁 Il giro del collaudo'): il codice condiviso tiene gli stessi commenti, così
  un confronto fra le copie mostra le sole differenze vere.
- **Il deploy lo fa il flusso `Feedback cloud`** a ogni push su `main` che tocca il DF, dopo le
  verifiche; sulle pull request gira la sola verifica, perché il repo è pubblico e i minuti sono
  gratuiti.

## 🤝 Come si lavora con Rocco

- **La modalità domande del progetto è 'decidi tu'**: quando la sessione decide da sé, la risposta
  comincia con 'Ho deciso:', poi la domanda, la scelta e il perché. Restano a Rocco le decisioni ad
  alto impatto del nucleo universale.
- **Le card vivono nella lista `Difform`** della bacheca Trello.
