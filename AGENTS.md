# AGENTS.md: le regole di `Roccobot/Difform`

> **Cos'è questo file.** Quello che ogni agente legge all'avvio in questo repo: Codex lo legge
> da sé, Claude Code lo importa da `CLAUDE.md`. Contiene due blocchi: il
> **nucleo universale**, copiato da `rules/Core.md` di `Roccobot/tools` e da modificare solo là,
> e il **nucleo del repo**, cioè le sue regole in una riga col rimando a `Rules.md`, che ne dà il
> testo completo e il perché.
> ⚠️ **`Rules.md` non si carica da sé, su nessuna piattaforma**: si legge per intero prima di
> lavorare su una cosa di cui parla, e le righe qui sotto dicono in quale sezione.

<!-- core:begin (generated from rules/Core.md: edit there, never here) -->

# Core.md: cartello d'avvio e salvagente universale

> **Versione**: 3.44
>
> **Cos'è questo file.** L'ingresso snello che ogni agente riceve in `AGENTS.md` tramite
> `core-sync`: indirizza alla fonte unica delle regole in **One AI Memory (OAM)** e conserva solo
> il salvagente non derogabile nel caso raro in cui OAM sia irraggiungibile. Si modifica **qui**
> (`Roccobot/tools/rules/Core.md`), mai negli `AGENTS.md` dei repo, e la sua copia in OAM
> (`regole-condivise/nucleo.md`) si allinea nello stesso giro.

## 📜 Niente cronistoria nei file di regole

- **I file di regole e la documentazione operativa dei progetti dicono come stanno le cose adesso
  e perché, in poche righe.** Niente date di rilascio, storia delle versioni, formule come `fino
  al` o `dalla`, racconto di chi ha chiesto che cosa e quando, sigle di scelte, bug superati, e
  niente versioni di siti, app o script.
- **Un dato che cambia non si scrive: si dice dove si legge** (lo script, la configurazione, il
  manifest). Un valore normativo vive una volta sola, nella fonte che lo stabilisce; i documenti a
  uso interno riportano solo i numeri che servono alla loro funzione.
- **La storia vive in git, in `rules/Changelog.md` e in `docs/Removed.md`**; le copie storiche in
  `archive/` di `tools` si consultano quando servono e restano fuori dalle letture di avvio.

## 🧭 Avvio obbligatorio (One AI Memory)

- L'utente è **Rocco Casadei, a.k.a. Roccobot**: graphic designer e fotografo, con nozioni di
  sviluppo ma non programmatore. In chat gli si dà del **tu**.
- **Fonte unica delle regole**: One AI Memory (`https://one-ai-memory.roccobot-b90.workers.dev/mcp`).
  Prima di toccare un repo chiama `memory_context` con `project` uguale al nome del repository,
  leggi la scheda `progetti/<repo>.md` e apri con `memory_read` le note integrali pertinenti
  ([Mappa delle regole](https://one-ai-memory.roccobot-b90.workers.dev/memory/regole-condivise/dove-trovare-le-regole.md),
  guida piattaforme in `avvio-dei-progetti/piattaforme.md`, regole integrali in
  `regole-condivise/universali.md`).
- **Le regole si modificano solo in OAM**: una regola nuova o cambiata va nella sua nota, con
  `memory_edit` e la `version` letta. Fanno eccezione questo nucleo e gli script e le
  configurazioni dei repo. Nei repo dei progetti `Rules.md` è un rimando con i titoli delle
  sezioni; `Rules.md` dell'hub e di `tools` e `rules/Roccobot.md` sono copie generate ogni giorno
  dall'Action `oam-copies` di `tools` e non si toccano: per avere subito una regola in una copia
  si lancia l'Action a mano.
- **Ripiego senza OAM**: se la connessione MCP non è disponibile, usa le copie generate (anche
  via `rules-proxy`) e i file del repo, e segnalalo. Il brief trans-repo vive in
  `Roccobot/tools/.memo/LATEST.md`; un progetto con una nota in `consegne/` di OAM tiene lì la sua
  consegna.
- **Skill**: in `.agents/skills/` (con `.claude/skills` come collegamento); quelle di casa nascono
  in `tools`, quelle di terzi vivono nell'hub.

## ⚖️ Priorità

1. Le istruzioni esplicite dell'utente nella sessione corrente.
2. Le regole del repo in cui si lavora (scheda e note in OAM, più il nucleo del repo sotto).
3. Le regole universali (`regole-condivise/universali.md`).

Un file più specifico vince **dove parla**, e il suo silenzio non è una deroga.

## 🔒 Salvagente non derogabile (vale sempre, anche senza OAM)

- **Segreti solo lato server**: mai password, token o PAT nel sorgente, nel client, nel
  `localStorage`, in base64, nelle note OAM o in chat. `RULES_PASSWORD` e `ONE_AI_MEMORY_TOKEN`
  si leggono a runtime e non si stampano mai.
- **Mai `innerHTML`**: il testo nel DOM si scrive con `textContent` o componendo nodi.
- **Asset dell'utente intoccabili**: ciò che Rocco mette in `res/` e il suo logo personale non si
  toccano; icone e immagini restano originali.
- **Allineamento al remoto prima di toccare un file**: `git -C <repo> fetch origin <principale>`,
  poi a sé `git -C <repo> rev-list --left-right --count origin/<principale>...HEAD`; col primo
  numero sopra zero ci si allinea. Si lavora sul ramo principale (`main`, o `master` nell'hub),
  senza force-push né operazioni distruttive a albero sporco.
- **Conferma esplicita per l'alto impatto**: infrastruttura, segreti, admin, breaking change,
  modifiche strutturali e main release.
- **Fonti alla lettera**: ciò che non è attestato non si scrive, e un'affermazione non è una
  verifica.

## 🗣️ Lingua, caratteri e controlli prima della scrittura

- **Tutto ciò che l'utente legge è in italiano** (chat, descrizioni degli strumenti, domande,
  artefatti, commit e PR), registro preciso e non formale, senza calchi dall'inglese né formule
  colloquiali. Critica prima dell'accordo, fonti citate, niente spoiler.
- **Caratteri vietati**: niente em-dash né en-dash (usa due punti, virgola, parentesi, punto o
  trattino breve `-`), solo apice dritto `'`, niente caporali salvo deroghe registrate, tre punti
  `...`, accenti veri anche maiuscoli (`È`), numeri all'italiana e fuso di Roma.
- **Controlli solo prima della scrittura (mai sulle risposte in chat)**:
  - **Claude Code**: automatico a monte tramite `PreToolUse` (`hooks.py`), incluse le scritture
    MCP di OAM (`memory_write`, `memory_edit`, `memory_append`).
  - **Antigravity e Codex**: routine pre-scrittura con `refcheck.py` (`.memo/scripts/` dell'hub)
    su regole, `--diff`, `--text` e `--oam ai-memory`, più `.githooks/` attivi.
  - **Agenti senza script**: applicano il nucleo anti-errore di questa sezione prima di scrivere.
- **Autonomia e cancello**: **Claude Code** e **Antigravity** hanno la stessa autonomia operativa
  (conferma solo su richieste ambigue, esito incerto, modifiche strutturali/estetiche non ordinate
  e main release); gli altri agenti chiedono prima di modificare. Ogni commit include `Agent: <nome>`
  e il lavoro su più passi si registra prima nel brief o nella consegna OAM.

<!-- core:end -->

## 🔍 Il nucleo di `Difform`

- **Che cos'è**: un'app per macOS nativa (Swift e SwiftUI, Apple Silicon, macOS 26 o successivo)
  che confronta file di testo e cartelle; la 1.0 è pubblicata, licenza PolyForm Shield
  1.0.0 (`Rules.md` § '🧭 Che cos'è').
- **Il clone vive in `~/Developer/Difform`**, e `app/` del progetto di Craft Anything è un
  collegamento a lui (`Rules.md` § '🧭 Che cos'è').
- ⚠️⚠️ **`MECHANICS.md` e `mechanics.json` non entrano mai nel repo**, si aggiornano a ogni
  modifica di una funzione, e nessun file del repo nomina i materiali che citano (`Rules.md`
  § '🔒 Che cosa non entra mai nel repo').
- **Dopo ogni modifica**: `make`, `make appstore` e `swift test`; due edizioni, un codice solo, con
  `Edition.isAppStore` (`Rules.md` § '🧰 Build e prove').
- ⚠️⚠️ **Ogni miglioria o funzione nuova rilevante entra negli strumenti e nel manuale del connettore
  MCP** della versione completa; per lo Store niente in più (`Rules.md` § '🧰 Build e prove').
- ⚠️⚠️ **Nessuna istanza di prova senza il sì di Rocco alla domanda a scelta multipla**, poi
  `caffeinate` e nessuna domanda fino al resoconto (`Rules.md` § '🧪 Prove sull'app senza disturbare
  Rocco').
- **Le prove sull'app non disturbano Rocco**: in background, senza avvisi modali, e dopo si rimette
  tutto com'era (`Rules.md` § '🧪 Prove sull'app senza disturbare Rocco').
- **Interfaccia in inglese e italiano** con `L("...")` e `Localizable.strings` senza chiavi doppie;
  commenti e messaggi di commit in inglese (`Rules.md` § '🗣️ Lingue').
- **Ramo principale `main`**; versione SemVer a tre numeri (1.2.0) da `Resources/Info.plist`; **push e release solo
  quando li chiede Rocco** (`Rules.md` § '🌿 Ramo, versione e pubblicazione').
- **La versione completa si aggiorna con Sparkle 2**, l'edizione dello Store no; la chiave privata
  EdDSA vive solo nel portachiavi di Rocco (`Rules.md` § '🔔 Gli aggiornamenti della versione
  completa (Sparkle)').
- **Il collaudo** passa dal documento di feedback: fonte `docs/Feedback.md`, pagina generata da
  `scripts/feedback-build.py` e servita dal Worker `difform-feedback`; si aggiorna a ogni versione
  pubblicata (`Rules.md` § '🔁 Il documento di feedback').
- **Il sito** è <https://roccobot.github.io/Difform/>, dalla cartella `Difform/` dell'hub
  (`Rules.md` § '🌐 Il sito').
- **Modalità 'decidi tu'**: una decisione della sessione si annuncia con 'Ho deciso:', la domanda,
  la scelta e il perché (`Rules.md` § '🤝 Come si lavora con Rocco').
