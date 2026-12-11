# Difform per il Mac App Store

Guida di manutenzione dell'edizione App Store: che cosa la distingue dall'edizione da scaricare,
come si costruisce e come si manda ad Apple.

## Che cosa cambia rispetto all'edizione da scaricare

| | Edizione da scaricare | Edizione App Store |
|---|---|---|
| Bundle ID | `com.roccobot.difform` | `com.roccobot.macos.difform` |
| Sandbox di macOS | no | sì (`Resources/AppStore.entitlements`) |
| Connettore per gli agenti (MCP) e server locale | sì | no |
| Modalità agente interattiva | sì | no |
| Comando `difform` per il Terminale e Git | sì | no |
| Scheda Integrazioni nelle Impostazioni | sì | no |
| Recenti e salvataggi `.dre` | segnalibri normali | segnalibri con accesso della sandbox |

Il codice è lo stesso: le parti escluse dipendono da `Edition.isAppStore`
(`Sources/Difform/Edition.swift`), vero quando si compila con `-D APPSTORE`.

### I permessi della sandbox

- `com.apple.security.app-sandbox`: l'app gira nella sandbox, obbligatoria per l'App Store.
- `com.apple.security.files.user-selected.read-write`: legge e salva i file e le cartelle che la
  persona apre, trascina o sceglie.
- `com.apple.security.files.bookmarks.app-scope`: i segnalibri dei recenti e dei salvataggi `.dre`
  ridanno l'accesso a quei file dopo un riavvio.

Un salvataggio `.dre` aperto su un altro Mac non ha l'accesso ai file: Difform li cerca per
percorso e, se non può leggerli, chiede di sceglierli di nuovo. Il pacchetto `.difform` contiene le
copie, quindi funziona ovunque.

## Costruirla

```
make appstore
```

Il risultato è `build/AppStore/Difform.app`, firmato senza certificato (firma *ad hoc*) con i
permessi della sandbox: si apre su questo Mac per provarla, ma non si può mandare ad Apple.

Le parti comuni alle due edizioni (testi, esempi, icone, `Info.plist` e il manifesto della privacy
`Resources/PrivacyInfo.xcprivacy`) si preparano una volta in `build/Shared` (`make shared`), e
ogni edizione le copia e aggiunge le sue: lo Store il suo eseguibile, la versione completa anche
Sparkle, lo strumento a riga di comando e il connettore per gli agenti.

Il manifesto della privacy dichiara che Difform non traccia e non raccoglie dati, e le ragioni
delle API che Apple chiede di dichiarare: le impostazioni dell'app (`UserDefaults`), le date dei
file e delle cartelle che si aprono, e l'ora di sistema dei tasti che un agente manda a una
finestra. Una funzione nuova che usa un'altra di quelle API la aggiunge al manifesto.

## Mandarla ad Apple

Servono l'iscrizione all'Apple Developer Program (99 dollari l'anno) e Xcode.

1. **Su developer.apple.com** → Certificates, Identifiers & Profiles:
   - un *App ID* con bundle ID `com.roccobot.macos.difform`;
   - i certificati *Apple Distribution* (o *3rd Party Mac Developer Application*) e *Mac Installer
     Distribution*;
   - un *provisioning profile* di tipo Mac App Store per quell'App ID.
2. **Su App Store Connect** → App → `+` → nuova app macOS con lo stesso bundle ID, nome, lingua
   principale e SKU.
3. **Firmare e impacchettare**, dalla radice del clone, con l'albero tutto committato:
   ```
   make appstore-pkg
   ```
   Il risultato è `build/AppStorePkg/Difform-<versione>.pkg`, firmato con *Apple Distribution* e
   *3rd Party Mac Developer Installer* (dal Portachiavi) e col profilo Mac App Store di
   `difform-profiles/com.roccobot.macos.difform.provisionprofile` del clone (la cartella è esclusa
   da git, perché il repo è pubblico); certificati e profilo
   si cambiano con `STORE_IDENTITY`, `STORE_INSTALLER_IDENTITY` e `STORE_PROFILE`. Lo script
   (`Tools/appstore-pkg.sh`) toglie la quarantena al profilo (Apple rifiuta il pacchetto,
   ITMS-91109), aggiunge ai permessi gli identificativi che il profilo concede e le chiavi che Xcode
   scrive in ogni app, e si ferma se l'app non è nella sandbox o contiene Sparkle.
4. **Caricare** `Difform.pkg` con l'app *Transporter* (gratuita sul Mac App Store), poi su App Store
   Connect compilare la scheda (descrizione, schermate a 2560 × 1600 da `Assets/Screenshots/en` e `Assets/Screenshots/it`, categoria Strumenti
   per sviluppatori, privacy: nessun dato raccolto) e mandarla in revisione.

## Prima di ogni invio

- Numero di versione e di build in `Resources/Info.plist` (`CFBundleShortVersionString`,
  `CFBundleVersion`): ogni invio vuole un numero di build nuovo.
- `make appstore`, poi una prova: aprire due file, due cartelle, salvare un `.dre` e un `.difform`,
  chiudere, riaprire dai recenti.
