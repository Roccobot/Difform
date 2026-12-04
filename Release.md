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

## La chiave degli aggiornamenti

La versione completa si aggiorna da sé con Sparkle, che installa un aggiornamento solo se lo zip
porta la firma della chiave di Difform. La chiave c'è dal 30 novembre 2026: la privata vive nel
portachiavi del Mac (account `difform`) e nella tua copia di riserva, `difform-sparkle-key.zip`,
mai nel repo; la pubblica è in `Resources/Info.plist`, alla voce `SUPublicEDKey`. Se la privata
sparisce dal portachiavi (un Mac nuovo), si rimette dalla copia di riserva, dalla cartella del
clone dopo un `make`:

```
.build/artifacts/sparkle/Sparkle/bin/generate_keys --account difform -f difform-sparkle-private.key
```

Senza la chiave, `make release` si ferma alla firma dello zip.

## A ogni versione

1. Aggiorna i numeri in `Resources/Info.plist`: `CFBundleShortVersionString` (per esempio `1.3.0`, sempre a tre numeri)
   e `CFBundleVersion` (un numero più alto del precedente).
2. Nel Terminale, dalla cartella `app`:

```
make release
```

   La chiave degli aggiornamenti si prende dal portachiavi: al primo rilascio macOS chiede il
   permesso, e tu scegli `Consenti sempre`. Solo se il portachiavi non l'ha (un Mac nuovo, prima di
   rimetterla), si firma con la copia di riserva, presa dal tuo archivio:

```
unzip -p difform-sparkle-key.zip difform-sparkle-private.key | make release SPARKLE_KEY="--ed-key-file -"
```

   Firma l'app, i due strumenti e Sparkle con il Developer ID, la manda ad Apple, aspetta la
   risposta (di solito qualche minuto), allega il timbro della notarizzazione e prepara
   `build/Release/Difform-<versione>.zip`. Poi firma lo zip con la chiave degli aggiornamenti e
   scrive `build/Release/appcast-item.xml`, la voce della versione per l'elenco degli
   aggiornamenti.
3. Pubblica la versione su GitHub (sostituisci `1.3.0` con la versione):

```
gh release create v1.3.0 build/Release/Difform-1.3.0.zip --title "Difform 1.3.0" --notes "Le novità di questa versione."
```

4. Le stesse note diventano due pagine del sito, inglese e italiano, quelle che la finestra di
   aggiornamento di Sparkle mostra nella lingua del Mac (la pagina della release di GitHub, lì
   dentro, mostrava il piè di pagina di GitHub e un elenco dei file che non finiva di caricarsi).
   Le note vanno in un file, inglese sopra, una riga `---`, italiano sotto, lo stesso testo di
   `--notes`:

```
python3 Tools/release_notes.py 1.3.0 note.md ../roccobot.github.io/Difform/notes
```

   Il generatore lega con spazi unificatori l'inizio e la fine di ogni frase finché il gruppo ha
   almeno 10 caratteri, e tiene intere le parole col trattino, così nella finestra di Sparkle
   nessuna parola resta sola a un capo della frase (`rules/Roccobot.md`, 'Caratteri'). Le sue
   prove si lanciano dopo ogni modifica al generatore:

```
python3 -m unittest discover -s Tools -p 'test_*.py'
```

5. La voce di `build/Release/appcast-item.xml` va in cima all'elenco degli aggiornamenti,
   `Difform/appcast.xml` del repo dell'hub, dentro `<channel>`; col push dell'hub le copie
   installate la vedono (al più entro un giorno, o subito con `Controlla aggiornamenti…`). L'elenco
   va pubblicato **dopo** la release di GitHub, perché punta al suo zip, e insieme alle due pagine
   delle note, a cui punta la voce.

Il tasto della pagina, dopo l'easter egg, punta da solo all'ultima versione pubblicata: il resto
del sito non va toccato.
