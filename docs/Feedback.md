# Feedback Difform

Versione **1.4.0**: il caricamento che aspetta un secondo, l'icona animata nelle Informazioni, la mini-mappa in italiano e la copia di prova separata per gli agenti.
[il DF](https://difform-feedback.roccobot-b90.workers.dev/feedback).
Commit prodotto su `main`: `34d4417` (1.4.0, build 8).

Questo è il documento condiviso da tutti gli agenti e le piattaforme.
La [guida di manutenzione](Feedback-maintenance.md) spiega come prenderlo in carico e aggiornarlo.
Giro **1.4.0**, nuovo: le quattro prove della 1.4.0, nella versione completa scaricata dall'ultima release di GitHub (o arrivata da sola con `Controlla aggiornamenti…`). Il giro 1.3.1 era tutto verde.

Nel documento interattivo scegli **Tutto OK**, **Accettabile** o **Non approvato**;
nessuna scelta significa **Non provato**. Un secondo clic sulla scelta la cancella.
Nei commenti: Grassetto, Corsivo, Codice inline (`` ` `` / ⌘M) e Link (Cmd+B/I/M/K).
Su desktop: Altro in colonna laterale, coi conteggi in cima. Sotto il campo di Altro ci sono allegati e
formattazione, e sotto ancora i sei comandi: Azzera tutto, Copia il riepilogo (negli
appunti), Esporta e Importa (uno ZIP con risposte e allegati), Salva, Invia. **Etichette testuali** (se presenti) vanno prima dell'archivio.
Il campo del dispositivo resta come l'hai compilato; Altro e allegati liberi si azzerano, salvo in un documento cumulativo, dove restano quelli del giro che prosegue, e le risposte alle prove chiuse escono dalla bozza.
`Invia` rende leggibile il giro senza avviare lavori.

I file di prova sono in `~/Developer/_TestFiles/Difform/Assenza` e `~/Developer/_TestFiles/Difform/Attesa` (due cartelle con 60.000 file per lato, circa 500 MB: a giro finito si possono cancellare).

Le etichette testuali di questo giro sono i testi italiani della mini-mappa, cambiati su tua richiesta.

| Voce | Stato | Commento dell'utente | Azione successiva |
|---|---|---|---|
| 1.4.0-01 | Non provato | | Attendere il collaudo. |
| 1.4.0-02 | Non provato | | Attendere il collaudo. |
| 1.4.0-03 | Non provato | | Attendere il collaudo. |
| 1.4.0-04 | Non provato | | Attendere il collaudo. |

## 1. Il caricamento che aspetta un secondo

Apri un confronto fra `Lettera.txt` e `Lettera-bozza.txt` di `~/Developer/_TestFiles/Difform/Assenza`. Nel Finder rinomina `Lettera-bozza.txt`, torna su Difform, ridai al file il suo nome e premi `Riprova`: il confronto torna subito, senza nessuna animazione che lampeggia. Poi confronta le due cartelle `cartella-a` e `cartella-b` di `~/Developer/_TestFiles/Difform/Attesa` (ci vogliono alcuni secondi): per il primo secondo la finestra resta vuota, poi compare con una dissolvenza l'animazione del glifo, che parte dal primo tratto. A confronto finito premi `Riprova`: per il primo secondo resta il confronto di prima, che non risponde ai clic, poi torna l'animazione.

## 2. L'icona nelle Informazioni

Nel menu `Difform` scegli `Informazioni su Difform`: in cima il glifo dell'icona si disegna un tratto alla volta, ogni ombra dell'incrocio arriva insieme al suo tratto, poi compare la base e il glifo ci scende sopra rallentando fino a fermarsi; alla fine resta l'icona vera, ferma, senza scatti. Nel tema chiaro il glifo è bianco con un contorno color petrolio, che se ne va quando arriva la base. Rifallo nel tema scuro (`⌘T`) e nella scheda `Informazioni` delle `Impostazioni`, dove l'animazione riparte ogni volta che apri la scheda. Con `Riduci movimento` attivo (Impostazioni di Sistema › Accessibilità › Display) l'icona compare subito ferma.

## 3. La mini-mappa in italiano

Con Difform in italiano, il nome `Mini-mappa` compare nei suggerimenti dei tre pulsanti in alto a destra della finestra di confronto (`Mini-mappa a sinistra`, `Nascondi la mini-mappa`, `Mini-mappa a destra`), nel menu `Vista`, in `Impostazioni` › `Generali` e nel suggerimento della mini-mappa stessa. Le parole esatte sono nelle etichette testuali qui sotto.

## 4. La copia di prova separata

Con la tua copia di Difform aperta, chiedi a un agente collegato a Difform, per esempio Claude Code, di provare qualcosa in una copia di prova separata (`DIFFORM_INSTANCE=test`). La tua copia resta aperta e il tuo agente continua a vederla: chiedigli di elencare i confronti aperti, e ti risponde con quelli della tua copia. Le tue impostazioni e i tuoi confronti recenti restano come erano.

## Etichette testuali

### e-minimappa · La mini-mappa
<!-- chiavi:
Minimap
Minimap on the left
Minimap on the right
Hide minimap
Minimap position
Minimap: click or drag to move through the text
The minimap shows every difference of the text at a glance.
The minimap shows every difference of the text at a glance. Click or drag it to move through the text.
-->
Mini-mappa
Mini-mappa a sinistra
Mini-mappa a destra
Nascondi la mini-mappa
Posizione della mini-mappa
Mini-mappa: fai clic o trascina per spostarti nel testo
La mini-mappa mostra a colpo d'occhio tutte le differenze del testo.
La mini-mappa mostra a colpo d'occhio tutte le differenze del testo. Fai clic o trascina per spostarti nel testo.

## Prossimi passi

- **Adesso**: le quattro prove della 1.4.0, nella versione completa 1.4.0, e l'etichetta dei testi della mini-mappa.
- **Dopo**: le versioni nuove di Difform passano da qui, una prova per ogni funzione nuova o cambiata, e le etichette dei testi italiani nuovi.
