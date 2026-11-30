# Pubblicare la versione completa

La versione completa (con il comando per il Terminale, Git e il connettore per gli agenti) si
scarica da GitHub, dalla pagina del sito dopo l'easter egg. Va firmata con il certificato
Developer ID e notarizzata da Apple, altrimenti macOS la blocca all'apertura.

## Una volta sola: le credenziali per la notarizzazione

Servono una password specifica per app, perché la notarizzazione non accetta la password
dell'Apple ID:

1. Apri appleid.apple.com, entra, vai su **Accesso e sicurezza** → **Password specifiche per le
   app** → **+**, chiamala `Difform notarizzazione` e copia la password che appare.
2. Nel Terminale, dalla cartella `app`, incolla questa riga (sostituisci l'indirizzo con il tuo
   Apple ID); quando la chiede, incolla la password del punto 1. Il comando la salva nel
   portachiavi con il nome `difform-notary`, e non serve più ripeterlo:

```
xcrun notarytool store-credentials difform-notary --apple-id "TUO_APPLE_ID" --team-id J6SM3AC6V9
```

## Una volta sola: la chiave degli aggiornamenti

La versione completa si aggiorna da sé con Sparkle, che installa un aggiornamento solo se lo zip
porta la firma della chiave di Difform. La chiave privata vive nel portachiavi del Mac (account
`difform`) e nella tua copia di riserva, mai nel repo; quella pubblica va in `Resources/Info.plist`,
alla voce `SUPublicEDKey`. Senza quella voce l'app non cerca aggiornamenti.

1. Dopo un `make`, nel Terminale, dalla cartella del clone (crea la chiave e stampa quella
   pubblica):

```
.build/artifacts/sparkle/Sparkle/bin/generate_keys --account difform
```

2. La chiave pubblica stampata va in `Resources/Info.plist` come `SUPublicEDKey`.
3. La copia di riserva della privata: `generate_keys --account difform -x difform-sparkle.key`
   scrive il file, che va in uno ZIP protetto nel tuo archivio e poi si cancella dal Mac.

## A ogni versione

1. Aggiorna i numeri in `Resources/Info.plist`: `CFBundleShortVersionString` (per esempio `1.1`)
   e `CFBundleVersion` (un numero più alto del precedente).
2. Nel Terminale, dalla cartella `app`:

```
make release
```

   Firma l'app, i due strumenti e Sparkle con il Developer ID, la manda ad Apple, aspetta la
   risposta (di solito qualche minuto), allega il timbro della notarizzazione e prepara
   `build/Release/Difform-<versione>.zip`. Poi firma lo zip con la chiave degli aggiornamenti e
   scrive `build/Release/appcast-item.xml`, la voce della versione per l'elenco degli
   aggiornamenti.
3. Pubblica la versione su GitHub (sostituisci `1.1` con la versione):

```
gh release create v1.1 build/Release/Difform-1.1.zip --title "Difform 1.1" --notes "Le novità di questa versione."
```

4. La voce di `build/Release/appcast-item.xml` va in cima all'elenco degli aggiornamenti,
   `Difform/appcast.xml` del repo dell'hub, dentro `<channel>`; col push dell'hub le copie
   installate la vedono (al più entro un giorno, o subito con `Controlla aggiornamenti…`). L'elenco
   va pubblicato **dopo** la release di GitHub, perché punta al suo zip.

Il tasto della pagina, dopo l'easter egg, punta da solo all'ultima versione pubblicata: il resto
del sito non va toccato.
