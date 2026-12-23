# Video di presentazione di Difform

Copione di un video breve, del tipo che si vede su r/MacApps, e gli strumenti con cui si fa.

## Come sono fatti quei video

Quasi nessuno è generato da un'intelligenza artificiale dall'inizio alla fine. Sono **registrazioni
dello schermo vere** passate in strumenti che fanno automaticamente quello che prima richiedeva un
montatore; l'intelligenza artificiale entra in alcuni passaggi.

| Effetto che si vede | Come si ottiene | Strumenti |
|---|---|---|
| Lo zoom che segue il puntatore, il cursore morbido e ingrandito, lo sfondo colorato con l'ombra attorno alla finestra | Si registra lo schermo normalmente; il programma sa dove hai cliccato e genera da solo zoom e movimenti di camera | **Screen Studio** (il più usato, a pagamento), **Cap** (open source, gratuito), FocuSee, Tella |
| Il Mac o l'iPhone in 3D che ruota con l'app dentro | Modelli 3D dei dispositivi in cui si incolla lo screencast | **Rotato**, Shots.so (immagini statiche) |
| Titoli animati, testi che entrano a tempo | Montaggio con modelli pronti | **Keynote** (Magic Move), Final Cut, CapCut, DaVinci Resolve (gratuito), **Remotion** (video scritti in codice) |
| Voce fuori campo naturale | Sintesi vocale | **ElevenLabs** (voce IA), oppure la propria voce pulita con Adobe Podcast Enhance |
| Musica | Librerie senza diritti o musica generata | Artlist, Epidemic Sound, **Suno** (IA) |
| Sottotitoli a parole che si accendono | Trascrizione automatica | CapCut, Descript, Submagic |
| Inquadrature "girate" impossibili (scrivanie, luci) | Video generati | Runway, Kling, Veo (di rado nei video di app) |

Il caso più comune su r/MacApps: **Screen Studio + musica di libreria + titoli in Keynote o CapCut**.
Durata tipica: 20-45 secondi, formato 16:9 per Reddit e il sito, 9:16 per i social verticali.

## Copione (30 secondi)

Testi a schermo in inglese (il pubblico di r/MacApps); la traduzione è accanto. Nessuna voce
fuori campo: musica e testi bastano, e il video si capisce anche senza audio, che su Reddit parte
spento.

| # | Secondi | Sullo schermo | Testo a schermo | Note di regia |
|---|---|---|---|---|
| 1 | 0-3 | L'icona di Difform al centro su fondo color petrolio, che si disegna con l'animazione di caricamento (`Assets/Loading`) | **Difform** · *See what changed. Instantly.* (Vedi cosa è cambiato. Subito.) | Taglio netto al battere della musica |
| 2 | 3-7 | Si trascinano due file sull'icona nel Dock; si apre il confronto (i file di esempio) | *Drop two files.* (Trascina due file.) | Zoom sul Dock, poi sulla finestra |
| 3 | 7-12 | Si preme ↓ più volte: la selezione salta di differenza in differenza, la minimappa segue | *Jump between differences with ↓ ↑* | Zoom sulla minimappa a metà |
| 4 | 12-16 | ⌘→ copia una riga di A in B; il blocco diventa uguale | *Merge with ⌘← ⌘→* (Unisci con ⌘← ⌘→) | Zoom sulle frecce al centro |
| 5 | 16-20 | Si apre il confronto di due cartelle grandi: l'animazione, poi l'elenco | *Folders too. 50,000 files in 2 seconds.* (Anche cartelle. 50.000 file in 2 secondi.) | Il caricamento in tempo reale, senza accelerare |
| 6 | 20-24 | ⇧⌘T: il tema passa da chiaro a scuro; la vista passa a unificata (⌘2) | *Light, dark, side by side, unified.* | Due tagli rapidi |
| 7 | 24-27 | Il terminale: `difform a.txt b.txt` apre la finestra | *From Terminal and Git, too.* (Anche dal Terminale e da Git.) | Facoltativo per la versione App Store |
| 8 | 27-30 | Icona e indirizzo del sito | **Difform** · *Free for macOS* · indirizzo del sito | Si tiene fermo 2 secondi |

## Come registrarlo

1. **Preparare il Mac**: risoluzione dello schermo "più spazio" spenta (testo più grande nel
   video), Dock pulito, sfondo neutro, notifiche disattivate (Non disturbare), finestra di Difform
   1440 × 900 circa. Usare i file `Resources/Samples` e due cartelle grandi di prova.
2. **Registrare con Screen Studio** (o Cap) una ripresa per scena, rifacendola finché è pulita:
   movimenti del mouse lenti e decisi, pause di mezzo secondo prima di ogni azione. Lo zoom
   automatico va poi ritoccato a mano dove inquadra male.
3. **Esportare** da Screen Studio ogni scena a 60 fotogrammi al secondo, in 4K se possibile.
4. **Montare** in CapCut, DaVinci Resolve o Final Cut: scene in ordine, testi del copione (carattere
   SF Pro, bianco su una striscia color petrolio o direttamente sullo sfondo), tagli a tempo di
   musica.
5. **Musica**: un brano elettronico leggero, 110-125 battiti al minuto, da Artlist o Epidemic Sound,
   oppure generato con Suno descrivendo lo stile ("minimal upbeat electronic, product demo, no
   vocals, 30 seconds").
6. **Esportare** due versioni: 16:9 (1920 × 1080) per Reddit, il sito e YouTube; 9:16
   (1080 × 1920) ricomponendo le inquadrature per i social verticali.

## Per il post su r/MacApps

- Titolo: *Difform: a free, native diff app for macOS (files and folders)*.
- Nel testo: che cosa fa, perché è diversa, il link al sito e al repository, che è gratuita.
- Video caricato direttamente su Reddit (parte da solo nel feed), non come link a YouTube.
