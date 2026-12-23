# Feedback Difform

Versione **1.17.0**: modifiche e salvataggi, differenze non visibili, vista unificata, elenco delle cartelle e tastiera.
[il DF](https://difform-feedback.roccobot-b90.workers.dev/feedback).
Commit prodotto su `main`: `faae022` (1.17.0, build 26).

La [guida di manutenzione](Feedback-maintenance.md) spiega come prendere in carico il giro.
Giro **1.17.0**: otto prove nella versione completa scaricata da GitHub oppure installata con `Controlla aggiornamenti…`.

| Voce | Stato | Commento dell'utente | Azione successiva |
|---|---|---|---|
| 1.17.0-01 | Non provato | | Attendere il collaudo. |
| 1.17.0-02 | Non provato | | Attendere il collaudo. |
| 1.17.0-03 | Non provato | | Attendere il collaudo. |
| 1.17.0-04 | Non provato | | Attendere il collaudo. |
| 1.17.0-05 | Non provato | | Attendere il collaudo. |
| 1.17.0-06 | Non provato | | Attendere il collaudo. |
| 1.17.0-07 | Non provato | | Attendere il collaudo. |
| 1.17.0-08 | Non provato | | Attendere il collaudo. |

## 1. Salvare e annullare in modifica libera

I file di tutte le prove sono in `~/Developer/_TestFiles/Difform/giro-1.17.0`. Copia il percorso, poi nel Finder premi `⌘⇧G`, `⌘V` e Invio.

**1.** Confronta `Mostra-A.txt` e `Mostra-B.txt`, attiva Modifica libera, scrivi una parola in A e premi subito `⌘S`. Apri il file con TextEdit. La parola deve esserci.

**2.** Scrivi in A e, senza salvare, premi `⌘\`. I due testi si scambiano e la parola nuova resta nel suo testo.

**3.** Metti il cursore in una differenza e premi `⌃⌘→`. Il testo di A passa in B. Con `⌘Z` B torna com'era prima della copia.

## 2. Domande prima di chiudere

**1.** In Modifica libera scrivi una parola in B e chiudi la finestra con il pulsante rosso, senza salvare. Difform deve chiederti che cosa fare.

**2.** Scegli Annulla. La parola deve essere ancora al suo posto.

**3.** Ripeti con `⌘Q`. La domanda deve comparire anche in questo caso.

## 3. Differenze che non si vedono

**1.** Confronta `Uguali-A.txt` e `Uguali-B.txt`. Hanno le stesse parole, ma i ritorni a capo sono registrati in due modi diversi. In alto deve comparire l'avviso che i testi non sono identici, e nessuna riga è colorata.

**2.** Confronta `Uguali-A.txt` con `Mostra-A.txt`. Se non hai modificato `Mostra-A.txt`, i due file sono identici e l'avviso non deve comparire.

## 4. Caratteri che un file non può contenere

**1.** Confronta `Codifica-A.txt` e `Codifica-B.txt`, che usano una codifica di vecchi sistemi Windows. In Modifica libera incolla in A questo carattere: `→`. Premi `⌘S`. Il messaggio deve indicare la riga e il carattere e proporre di salvare in UTF-8.

**2.** Scegli Annulla. Il file su disco deve essere rimasto com'era.

**3.** Ripeti e scegli di salvare in UTF-8. Alla riapertura il carattere e le lettere accentate devono essere corretti.

## 5. Modificare nella vista unificata

**1.** Confronta `Mostra-A.txt` e `Mostra-B.txt`, premi `⌘2` e fai doppio clic su una riga presente solo in B. Si apre la casella di modifica su B, uguale a quella della vista affiancata.

**2.** Nella casella aperta fai doppio clic su una parola. Deve selezionarsi solo la parola.

**3.** Fai doppio clic su un'altra riga con la casella aperta. La casella si apre sulla riga cliccata.

## 6. Cartelle con la tastiera

**1.** Confronta `Cartella-A` e `Cartella-B`. I tasti freccia su e giù spostano la selezione nell'elenco, la freccia a destra apre una cartella e quella a sinistra la chiude. La riga selezionata ha una cornice sottile, visibile anche sulle righe colorate.

**2.** Vai su `Sala grande.txt` e premi Invio. Si apre il confronto fra i due file.

**3.** Torna alle cartelle e premi `⌘\`. L'elenco si aggiorna subito, con i due lati scambiati.

## 7. Numeri della differenza selezionata

**1.** Confronta `Mostra-A.txt` e `Mostra-B.txt` e scorri le differenze con `⌘↓`. Numeri di riga e segni della differenza selezionata devono leggersi bene.

**2.** Ripeti con le altre tavolozze in Impostazioni › Colori, nel tema chiaro e in quello scuro.

## 8. Confronto salvato con un file sostituito

**1.** Confronta `Mostra-A.txt` e `Mostra-B.txt` e salva il confronto con `⇧⌘S`, scegliendo i riferimenti ai due file.

**2.** Trascina `Mostra-C.txt` su B e premi di nuovo `⇧⌘S`. Difform deve chiedere un nome nuovo, senza sovrascrivere il confronto di prima.

## Etichette testuali

### e-non-visibili · Testi diversi solo in ciò che non si vede
<!-- chiavi:
No visible differences, but the texts aren't identical
-->
Nessuna differenza visibile, ma i testi non sono identici

### e-codifica · Salvataggio impossibile con la codifica del file
<!-- chiavi:
%@ can't be saved as %@.
Line %d has the character '%@', which this encoding doesn't have.
Save as UTF-8
-->
%@ non può essere salvato in %@.
La riga %d contiene il carattere '%@', che questa codifica non ha.
Salva in UTF-8

### e-esportazione · Esportazione interrotta
<!-- chiavi:
The files couldn't be saved, so they weren't exported.
-->
Non è stato possibile salvare i file, quindi non sono stati esportati.

### e-file-testo · Anteprima di un file di testo
<!-- chiavi:
Text file
-->
File di testo

### e-lettore-comandi · Comandi letti da VoiceOver
<!-- chiavi:
Which files to load
-->
Quali file caricare

### e-lettore-cartelle · Stato di una riga dell'elenco cartelle, letto da VoiceOver
<!-- chiavi:
no differences
with differences
only in A
only in B
a file on one side, a folder on the other
couldn't be read
expanded folder
collapsed folder
-->
nessuna differenza
con differenze
solo in A
solo in B
file da un lato, cartella dall'altro
non leggibile
cartella espansa
cartella compressa

## Aggiornamenti recenti

| Funzione | Voce | Richiesta | Riscontro | Esito |
|---|---|---|---|---|
| Verifica dell'app | 1.17.0-01 | Correggere tutti i rilievi della verifica del codice | | Salvataggi, chiusura, vista unificata, elenco delle cartelle e lettori di schermo |
| Prove prima del rilascio | 1.17.0-01 | Provare l'app su file e cartelle veri | | Corretti sei difetti: etichette del Finder perse al salvataggio, comandi del menu in modifica libera, scrittura lenta nei file grandi, cartelle aperte da un collegamento simbolico, riga selezionata poco visibile nelle cartelle, lato del doppio clic nella vista unificata |
| Recenti e file | 1.16.0-01 | Pannello al centro, nomi e ordine dei file | Giro inviato e non letto, per scelta del titolare | Le sue prove non sono riproposte; resta da confermare la dicitura File di testo |

## Prossimi passi

- **Adesso** prova per prime le voci 1 e 2, che riguardano le modifiche non salvate.
- **Poi** conferma o correggi le etichette. Quelle di VoiceOver sono solo lette ad alta voce.
