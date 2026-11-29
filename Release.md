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

## A ogni versione

1. Aggiorna i numeri in `Resources/Info.plist`: `CFBundleShortVersionString` (per esempio `1.1`)
   e `CFBundleVersion` (un numero più alto del precedente).
2. Nel Terminale, dalla cartella `app`:

```
make release
```

   Firma l'app e i due strumenti con il Developer ID, la manda ad Apple, aspetta la risposta
   (di solito qualche minuto), allega il timbro della notarizzazione e prepara
   `build/Release/Difform-<versione>.zip`.
3. Pubblica la versione su GitHub (sostituisci `1.1` con la versione):

```
gh release create v1.1 build/Release/Difform-1.1.zip --title "Difform 1.1" --notes "Le novità di questa versione."
```

Il tasto della pagina, dopo l'easter egg, punta da solo all'ultima versione pubblicata: il sito
non va toccato.
