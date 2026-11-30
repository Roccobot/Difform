# Rules.md: regole del progetto Difform (repo `Roccobot/Difform`)

> **Versione**: 1.7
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
- **Licenza PolyForm Noncommercial 1.0.0** (`LICENSE.md`): gratuita per l'uso personale e non
  commerciale, codice pubblico.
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
- ⚠️ **Tutto ciò che riguarda Difform vive nella cartella del clone**, mai in una cartella accanto
  (indicazione di Rocco del 2026-11-30): quello che non va pubblicato si esclude da `.gitignore`.
  Il primo caso è il profilo dello Store, in `difform-profiles/`, che `Tools/appstore-pkg.sh` cerca
  lì. Due eccezioni:
  - ⚠️ **le chiavi segrete restano fuori anche dalla cartella**, perché un file escluso da
    `.gitignore` entra comunque in un `git add -f` e in ogni copia della cartella: la chiave
    privata di Sparkle è nel portachiavi, e la sua copia di riserva nell'archivio di Rocco (sezione
    sugli aggiornamenti, più sotto);
  - **i file di prova restano in `~/Developer/_TestFiles/Difform/`** (scelta di Rocco dello stesso
    giorno, sezione sulle prove sull'app).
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
  - **Dopo il sì**: si aspettano almeno 20 secondi prima della prima istanza, si avvia `caffeinate`,
    e non si fanno altre domande fino al resoconto; una scelta che nasce intanto si prende con
    l'opzione consigliata e si scrive nel resoconto. A fine prove `caffeinate` si ferma.
  - ⚠️ **Il sì finisce quando finiscono le prove**: fermato `caffeinate` e dichiarato il lavoro a
    schermo concluso, una prova nuova (anche per una correzione chiesta da Rocco subito dopo) vuole
    una domanda nuova (sua correzione del 2026-11-30).
  - **La copia di Rocco si può chiudere**, se è aperta: lo si chiede con una domanda a scelta
    multipla a parte, accanto a quella dello schermo, e la si chiude come con `Esci` (sua
    autorizzazione del 2026-11-30).
  - **Le istanze si collegano alla copia di Rocco**: per le prove si usa l'istanza di
    `build/Difform.app`, e a fine prove si riapre in background la sua copia,
    `~/Applications/Difform.app`, perché il connettore MCP resti collegato a lei (sua indicazione
    del 2026-11-30).
  - È la stessa regola di Aomidori (`Rules.md` di quel repo, § '💻 Il Mac di Rocco').
- ⚠️⚠️ **I file di prova vivono in `~/Developer/_TestFiles/Difform/`**, mai fra i file di Rocco
  (Download, Documenti, Scrivania), nemmeno in sola lettura (sua regola del 2026-11-30). Una prova
  li crea lì, in una sottocartella col nome del lavoro, e li rimette come erano alla fine.
- **Si avviano in background**: `open -n -g build/Difform.app --env DIFFORM_DEBUG_KEYS=1`, e non si
  aprono avvisi modali (una volta li ha chiusi lui mentre lavorava). Chiudere l'ultima finestra
  chiude l'istanza.
- ⚠️ **Prima si guarda se la copia di Rocco è aperta** (`pgrep -fl Difform.app/Contents/MacOS`):
  il file di collegamento per gli agenti è uno solo, e l'istanza di prova lo sovrascrive, così il
  connettore MCP di Rocco perde la sua copia; chiudendosi, una delle due cancella il file dell'altra
  (2026-11-30). Se è aperta, la domanda dello schermo lo dice. Quel giorno Rocco ha chiuso la sua
  copia per le prove, e alla fine l'ha voluta di nuovo aperta e collegata all'MCP.
- **Con `DIFFORM_DEBUG_KEYS=1` il server locale** (porta e token in
  `~/Library/Application Support/Difform/agent-endpoint.json`) accetta i metodi `debug_snapshot`,
  `debug_settings`, `debug_key`, `debug_about`, `debug_file_menu`, `debug_replace`,
  `debug_recents_menu` e `show_tour`, oltre agli strumenti normali (`POST /v1/<metodo>` o
  `/v1/tool_call`).
- **Dopo le prove**: si chiude l'istanza, si cancella `agent-endpoint.json` se prima non c'era, si
  tolgono dai recenti (`recentPairs2` nel dominio `com.roccobot.difform`) le coppie in
  `_TestFiles`, in `/tmp` o in `Resources` del clone, e le sue preferenze restano come erano.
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

## 🤝 Come si lavora con Rocco

- **La modalità domande del progetto è 'decidi tu'**: quando la sessione decide da sé, la risposta
  comincia con 'Ho deciso:', poi la domanda, la scelta e il perché. Restano a Rocco le decisioni ad
  alto impatto del nucleo universale.
- **Le card vivono nella lista `Difform`** della bacheca Trello.
