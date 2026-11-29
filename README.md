# Difform

A fast, native macOS app (Apple Silicon, macOS 26 or later) for comparing text files and folders,
written in Swift and SwiftUI. Free for personal and non-commercial use: the source code is
published under the PolyForm Noncommercial License 1.0.0 (`LICENSE.md`).

## English

### Features
- Side-by-side and unified text comparison, with changed words highlighted.
- A minimap with every difference at a glance, on the left or on the right.
- Folder comparison: different, equal and unmatched items, name filter.
- Drop two files on the Dock icon, or on the window, to compare them.
- Edit either side by hand and resolve differences: ⌘← copies B into A, ⌘→ copies A into B,
  or keep both versions. Undo with ⌘Z, save with ⌘S.
- Customizable shortcuts: ⌘↓ next difference, ⌘↑ previous difference, ⌘\ or ⌃⇥ swap A and B.
- Save a comparison: references to the two files (.dre, found again after a move or rename), or
  a package with copies of both and a history of every change (.difform), whose files are
  exported with ⌘E. The originals are never touched by a package.
- A short tour on the first launch, over two sample files of English proverbs (Help › Show the
  tour opens it again).
- `difform` command for Terminal and `git difftool`.
- An MCP connector, so an AI agent such as Claude Code can open comparisons, read differences,
  move the view, leave notes in the window, edit and save, save comparisons, and change theme
  and language. Two ways to work with it: agent mode (it shows its work in Difform while you
  watch) and interactive agent mode (a chat panel in Difform, answered by a separate Claude Code
  session that Difform starts).

### Build
```
make            # builds build/Difform.app
make test       # runs the engine's tests
make install    # copies the app to /Applications
```

### Editions
- **Download** (`make`): everything above, including the command line tool and the agent connector.
- **Mac App Store** (`make appstore`, bundle id `com.roccobot.macos.difform`): runs in Apple's
  sandbox, without the command line tool, Git setup and the agent connector. See `AppStore.md`.

The download page is in `Site/` (a single static page).

### Command line
```
difform a.txt b.txt              # open in Difform
difform --wait a.txt b.txt       # wait until the window is closed
difform --print a.txt b.txt      # unified diff in Terminal
difform git-setup                # use Difform for git difftool
```
Install the command from the Difform menu, 'Install command line tool…'.

### AI agents
In Settings, Integrations, copy the line for Claude Code:
```
claude mcp add --scope user difform -- "/Applications/Difform.app/Contents/Helpers/difform-mcp"
```

The connector keeps no list of tools: it asks the running app for them, and when Difform
restarts with a different set it tells the agent, which reloads the list on its own. A session
that is already open sees the tools of a new build without reconnecting. Only a change to the
connector itself (`difform-mcp`) needs a reconnection: `/mcp` in Claude Code.

For a continuous chat in agent mode, start Claude Code with Difform as a channel:
```
claude --dangerously-load-development-channels server:difform
```
What you write in Difform's chat panel then reaches the session by itself, and the agent answers
there without you writing in the terminal. Without it the agent reads the panel only while it is
working on a request of yours.
Channels are a research preview of Claude Code that Anthropic turns on per account: if Claude Code
says 'Channels are not currently available', they are not on for yours yet, and Difform falls back
to the agent reading the panel while it works.

## Italiano

Gratuita per l'uso personale e non commerciale: il codice sorgente è pubblicato con la
licenza PolyForm Noncommercial 1.0.0 (`LICENSE.md`).

### Funzioni
- Confronto di testi affiancato e unificato, con le parole cambiate evidenziate.
- Una minimap con tutte le differenze a colpo d'occhio, a sinistra o a destra.
- Confronto di cartelle: elementi diversi, uguali e senza corrispondenza, filtro per nome.
- Trascina due file sull'icona nel Dock, o nella finestra, per confrontarli.
- Modifica a mano ciascun lato e risolvi le differenze: ⌘← copia B in A, ⌘→ copia A in B,
  oppure tieni entrambe le versioni. ⌘Z annulla, ⌘S salva.
- Scorciatoie personalizzabili: ⌘↓ differenza successiva, ⌘↑ precedente, ⌘\ o ⌃⇥ scambia A e B.
- Salva un confronto: riferimenti ai due file (.dre, che li ritrova anche dopo uno spostamento
  o un cambio di nome), oppure un pacchetto con la copia di entrambi e la cronologia di ogni
  modifica (.difform), i cui file si esportano con ⌘E. Un pacchetto non tocca mai gli originali.
- Un breve tour al primo avvio, su due file di esempio con proverbi inglesi (Aiuto › Mostra il
  tour lo riapre).
- Comando `difform` per il Terminale e per `git difftool`.
- Un connettore MCP: un agente AI come Claude Code apre confronti, legge le differenze, sposta la
  vista, lascia note nella finestra, modifica e salva, salva i confronti e cambia tema e lingua.
  Si lavora in due modi: modalità agente (mostra il lavoro in Difform mentre lo guardi) e
  modalità agente interattiva (un pannello di chat in Difform, a cui risponde una sessione di
  Claude Code separata, avviata da Difform). Il connettore chiede gli strumenti all'app aperta e, quando
  Difform riparte con strumenti diversi, avvisa l'agente, che rilegge l'elenco da solo: una
  sessione già aperta vede gli strumenti di una versione nuova senza ricollegarsi. Serve ancora
  ricollegarsi (`/mcp` in Claude Code) solo se cambia il connettore stesso, `difform-mcp`.
- Chat continua in modalità agente: avvia Claude Code con
  `claude --dangerously-load-development-channels server:difform`. Quello che scrivi nel pannello
  di Difform arriva da solo alla sessione e l'agente risponde lì, senza passare dal terminale.
  I canali sono un'anteprima di Claude Code che Anthropic attiva account per account: se Claude
  Code dice 'Channels are not currently available', sul tuo non sono ancora attivi, e l'agente legge
  il pannello solo mentre lavora.

### Edizioni
- **Da scaricare** (`make`): tutto quanto sopra, comando per il Terminale e connettore per gli
  agenti compresi.
- **Mac App Store** (`make appstore`, bundle id `com.roccobot.macos.difform`): gira nella sandbox
  di Apple, senza comando per il Terminale, configurazione di Git e connettore per gli agenti.
  I dettagli sono in `AppStore.md`.

La pagina di download è in `Site/` (una pagina statica).

### Compilazione
`make` crea `build/Difform.app`, `make install` la copia in Applicazioni.
