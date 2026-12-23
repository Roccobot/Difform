# Difform

[![M8ven Score](https://m8ven.ai/badge/mcp/roccobot/difform)](https://m8ven.ai/mcp/roccobot/difform?s=readme)

A fast, native macOS app (Apple Silicon, macOS 26 or later) for comparing text files and folders,
written in Swift and SwiftUI. Free for everyone, including companies and commercial use. The
source code is available under the PolyForm Shield License 1.0.0 (`LICENSE.md`, SPDX
`LicenseRef-PolyForm-Shield-1.0.0`): source-available, not OSI open source. The only restriction
is using the code to build a product that competes with Difform; the license also counts free
competing products.

External contributions need Rocco's agreement (a contributor license agreement) to be included
in the Mac App Store edition.

## English

### Features
- Side-by-side and unified text comparison, with changed words highlighted.
- A minimap with every difference at a glance, on the left or on the right.
- Folder comparison: different, equal and unmatched items, name filter.
- Drop two files on the Dock icon, or on the window, to compare them; a single file dropped on A
  or B takes that side's place (in free editing, where your texts stay as they are, it opens on
  its side in a new tab or window, with the other side empty). Which of two files opens as A is set in Settings › General (the
  older one, the first by name, or the smaller one); more than two files are refused with a
  notice, or cut to the first two, as you choose there. Only text files and folders are taken.
- Paste a text on A or B (⌘V, the Paste button or the field under each drop area): a text on
  the clipboard fills the empty side, and with both sides filled the comparison opens ready
  to edit in free editing (Settings › General can turn that off). A small sheet previews what a
  side holds, pasted text or text file; replacing a side offers Undo for five seconds. Pasted
  texts live as `TempA_...txt` / `TempB_...txt` backups until you save them or close, then go
  to the Trash; after a crash File › Recoverable pasted texts shows them.
- Recents opens a panel in the center of the window with the last three comparisons. Right-click a pair to
  remove it. File › Recent comparisons lists the last ten pairs. File › Load test files opens
  the two sample files as they ship, with no entry in recents or changes saved.
- Huge folders: contents compared in parallel on every core, with an animation while it works and
  a Cancel button (50,000 files a side in about two seconds).
- Edit either side by hand and resolve differences: ⌘← copies B into A, ⌘→ copies A into B,
  or keep both versions. Undo with ⌘Z, save with ⌘S.
- Customizable shortcuts: ⌘↓ next difference, ⌘↑ previous difference, ⌘\ or ⌃⇥ swap A and B.
- Save a comparison: references to the two files (.dre, found again after a move or rename), or
  a package with copies of both and a history of every change (.difform), whose files are
  exported with ⌘E. The originals are never touched by a package.
- A short tour on the first launch, over two sample files of English proverbs (Help › Show the
  tour opens it again). Difform › About Difform shows the version, what Difform is built with,
  who made it, its license and its links.
- .dre and .difform files have their own icons and open in Difform; Settings › Integrations ›
  Check associations makes sure of it.
- `difform` command for Terminal and `git difftool`.
- An MCP connector, so an AI agent such as Claude Code can open comparisons, read differences,
  move the view, leave notes in the window, edit and save, save comparisons, replace a side, use
  the recent comparisons, load the sample files, check the file associations and change the
  settings, the theme and the language, and take screenshots of a comparison or of Settings. Three ways to work with
  it: headless (out of sight, with an icon in the menu bar and in the windows' toolbar while it is in use), live (every
  step in front of you) and the integrated chat (the person talks to the same agent in a panel in the window). When the
  agent's connector goes away, Difform notices within about ten seconds: the chat closes with a notice, and
  a Difform the agent opened and nobody used quits after 30 seconds.

### Build
```
make            # builds build/Difform.app
make test       # runs the engine's tests
make install    # copies the app to /Applications
```

### Editions
- **Download** (`make`): everything above, including the command line tool and the agent connector.
  It updates itself with Sparkle (`Check for updates…` in the Difform menu).
- **Mac App Store** (`make appstore`, bundle id `com.roccobot.macos.difform`): runs in Apple's
  sandbox, without the command line tool, Git setup and the agent connector. See `AppStore.md`.

The download page is <https://roccobot.github.io/Difform/>.

### Command line
```
difform a.txt b.txt              # open in Difform
difform --wait a.txt b.txt       # wait until the window is closed
difform --print a.txt b.txt      # unified diff in Terminal
difform git-setup                # use Difform for git difftool
```
Install the command from the Difform menu, 'Install command line tool…'.

### AI agents
Open Settings, Integrations, and copy the command that starts one Claude Code session with
Difform enabled. The command uses `--mcp-config` for that session instead of registering Difform
for all sessions. For the integrated chat, use the separate command shown there.

Other clients can use the JSON in Settings for a session opened for Difform. The connector
requires the `--session` argument. A registration without it (a global `claude mcp add`, for
example) gets an error that says so, and the connector closes. Remove it, then start the session
with the command in Settings, which looks like this:
```
claude mcp remove difform
claude --mcp-config '{"mcpServers":{"difform":{"command":"/Applications/Difform.app/Contents/Helpers/difform-mcp","args":["--session"]}}}'
```
Discovery uses the bundled catalog without waking the app. `start_session` asks the person
which copy and mode to use. `end_session` closes the connector. If no tool is called for
two minutes, the helper also exits and Difform closes the local listener once it is idle.

What you write in Difform's chat panel then reaches the session by itself, and the agent answers
there without you writing in the terminal. Without it the agent reads the panel only while it is
working on a request of yours.
Channels are a research preview of Claude Code that Anthropic turns on per account: if Claude Code
says 'Channels are not currently available', they are not on for yours yet, and Difform falls back
to the agent reading the panel while it works.

## Italiano

Gratuita per chiunque, aziende e uso commerciale compresi. Il codice sorgente è
disponibile con la licenza PolyForm Shield 1.0.0 (`LICENSE.md`, SPDX
`LicenseRef-PolyForm-Shield-1.0.0`): è source-available, non open source OSI. L'unico
divieto è usare il codice per creare un prodotto che fa concorrenza a Difform; la licenza
vale anche per i prodotti concorrenti gratuiti.

Un contributo esterno entra nell'edizione del Mac App Store solo con l'accordo di Rocco
(un accordo di licenza del contributore).

### Funzioni
- Confronto di testi affiancato e unificato, con le parole cambiate evidenziate.
- Una mini-mappa con tutte le differenze a colpo d'occhio, a sinistra o a destra.
- Confronto di cartelle: elementi diversi, uguali e senza corrispondenza, filtro per nome.
- Trascina due file sull'icona nel Dock, o nella finestra, per confrontarli; un solo file
  trascinato su A o su B prende il posto di quel lato (nella modifica libera, dove i tuoi testi
  restano come sono, si apre su quel lato in una nuova scheda o finestra, con l'altro lato vuoto). Quale dei due file si apre come A si
  sceglie in Impostazioni › Generali (il meno recente, il primo per nome o il più piccolo); più
  di due file sono rifiutati con un avviso, oppure ridotti ai primi due, come scegli lì. Sono
  accettati solo file di testo e cartelle.
- Incolla un testo su A o su B (⌘V, il pulsante Incolla o il campo sotto ogni area di rilascio): un
  testo negli appunti riempie il lato vuoto, e coi due lati pieni il confronto si apre già pronto
  da modificare, in modifica libera (si spegne in Impostazioni › Generali). Una piccola scheda
  mostra l'anteprima di ciò che un lato contiene, testo incollato o file di testo; sostituire un lato
  offre Annulla per cinque secondi. I testi incollati vivono come copie `TempA_...txt` /
  `TempB_...txt` finché non li salvi o chiudi, poi vanno nel Cestino; dopo un arresto anomalo
  File › Testi incollati recuperabili li mostra.
- Recenti mostra gli ultimi tre confronti al centro della finestra. Per rimuovere una coppia,
  apri il suo menu con un clic destro. File › Confronti recenti elenca le ultime dieci coppie.
  File › Carica i file di prova apre i due file di esempio come sono stati distribuiti, senza
  aggiungerli ai recenti o salvarne le modifiche.
- Cartelle enormi: contenuti confrontati in parallelo su tutti i core, con un'animazione mentre
  lavora e il pulsante Annulla (50.000 file per lato in circa due secondi).
- Modifica a mano ciascun lato e risolvi le differenze: ⌘← copia B in A, ⌘→ copia A in B,
  oppure tieni entrambe le versioni. ⌘Z annulla, ⌘S salva.
- Scorciatoie personalizzabili: ⌘↓ differenza successiva, ⌘↑ precedente, ⌘\ o ⌃⇥ scambia A e B.
- Salva un confronto: riferimenti ai due file (.dre, che li ritrova anche dopo uno spostamento
  o un cambio di nome), oppure un pacchetto con la copia di entrambi e la cronologia di ogni
  modifica (.difform), i cui file si esportano con ⌘E. Un pacchetto non tocca mai gli originali.
- Un breve tour al primo avvio, su due file di esempio con proverbi inglesi (Aiuto › Mostra il
  tour lo riapre). Difform › Informazioni su Difform mostra la versione, con che cosa è fatta,
  chi l'ha fatta, la licenza e i link.
- I file .dre e .difform hanno le loro icone e si aprono in Difform; Impostazioni › Integrazioni
  › Verifica associazioni se ne accerta.
- Comando `difform` per il Terminale e per `git difftool`.
- Un connettore MCP su richiesta: un agente apre confronti, legge le differenze
  e usa la chat integrata nella versione completa.
- In Impostazioni › Integrazioni copia il comando per la sola sessione di Claude Code,
  oppure il JSON per una sessione di un altro client. Il connettore richiede `--session`
  e termina con `end_session` o dopo due minuti senza chiamate. Il server locale di
  Difform si attiva quando serve e si chiude alla fine della sessione.
- Una registrazione senza `--session` (un `claude mcp add` globale, per esempio) riceve un errore
  che lo spiega, e il connettore si chiude. Si toglie, poi si apre la sessione col comando delle
  Impostazioni, che ha questa forma:
  ```
  claude mcp remove difform
  claude --mcp-config '{"mcpServers":{"difform":{"command":"/Applications/Difform.app/Contents/Helpers/difform-mcp","args":["--session"]}}}'
  ```
- Per la chat continua in modalità agente, usa il comando dedicato in Impostazioni ›
  Integrazioni. Quello che scrivi nel pannello
  di Difform arriva da solo alla sessione e l'agente risponde lì, senza passare dal terminale.
  I canali sono un'anteprima di Claude Code che Anthropic attiva account per account: se Claude
  Code dice 'Channels are not currently available', sul tuo non sono ancora attivi, e l'agente legge
  il pannello solo mentre lavora.

### Edizioni
- **Da scaricare** (`make`): tutto quanto sopra, comando per il Terminale e connettore per gli
  agenti compresi. Si aggiorna da sé con Sparkle (`Controlla aggiornamenti…` nel menu Difform).
- **Mac App Store** (`make appstore`, bundle id `com.roccobot.macos.difform`): gira nella sandbox
  di Apple, senza comando per il Terminale, configurazione di Git e connettore per gli agenti.
  I dettagli sono in `AppStore.md`.

La pagina di download è <https://roccobot.github.io/Difform/>.

### Compilazione
`make` crea `build/Difform.app`, `make install` la copia in Applicazioni.
