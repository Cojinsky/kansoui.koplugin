# Kanso UI per KOReader

Una Home in italiano per lettori e-ink. Mostra l’ultimo libro, le copertine e gli scaffali ricavati dalle cartelle della libreria. Il ramo `develop` contiene **0.2.0 Alpha 5** per i test. [Installazione, novità e collaudo](LEGGIMI_ALPHA5.txt).

[Scarica la precedente Alpha 2](https://github.com/Cojinsky/kansoui.koplugin/releases/download/v0.2.0-alpha.2/kansoui.koplugin.zip) · [Versioni](https://github.com/Cojinsky/kansoui.koplugin/releases)

## Installazione

1. Salva una copia delle impostazioni di KOReader e delle eventuali citazioni personalizzate.
2. Per Alpha 5 scarica lo ZIP del ramo `develop` ed estrailo. Copia la cartella `kansoui.koplugin` in `koreader/plugins/`. Verifica che il file `koreader/plugins/kansoui.koplugin/main.lua` sia presente.
3. Riavvia KOReader. Dal gestore file apri **Strumenti → Kanso UI · Home**.
4. In **Opzioni → Cartella degli scaffali** tieni premuta la cartella che contiene le sottocartelle della libreria. In **Nome nel saluto** puoi aggiungere il tuo nome.

Con [Storefront](https://github.com/ultimatejimmy/storefront.koplugin), associa un’installazione esistente con **Match with URL** usando il proprietario `Cojinsky` e il repository `kansoui.koplugin`. Per Alpha 5 scegli il ramo **develop**, poi aggiorna e riavvia KOReader. Se il ramo non appare, usa lo [ZIP di develop](https://github.com/Cojinsky/kansoui.koplugin/archive/refs/heads/develop.zip). Il ramo main e la precedente release restano invariati. L’aggiornamento tramite Storefront sul Kindle è da verificare.

## Uso

- Tocca **Riprendi** per aprire il libro. Il tasto ⓘ o una pressione prolungata sulla copertina apre [BookInfo IT](https://github.com/Cojinsky/bookinfoit.koplugin) se attivo, altrimenti la scheda di KOReader.
- Scorri sui nomi per cambiare scaffale o sulle copertine per sfogliare i titoli. **Vedi tutti** apre la cartella selezionata.
- Tocca la citazione per cambiarla o il segnalibro per salvarla. Il file `citazioni.txt` accetta una frase per riga in UTF-8. Conservalo separatamente prima di un aggiornamento.
- **RSS** richiede News Downloader di KOReader. **Trasferisci** rileva le integrazioni disponibili con Calibre, LocalSend e KindleFetch. I plugin di terze parti sono facoltativi e vanno installati a parte.
- Dalla Home Kanso, scorri verso il basso per tornare al gestore file. L’avvio automatico è disattivato inizialmente. Evita di attivare contemporaneamente più Home automatiche.
- Durante la lettura, scorri dal centro del bordo superiore verso il basso per mostrare il pannello rapido Kanso. Tocca fuori o scorri verso l’alto per chiuderlo. Dai pulsanti **Menu KOReader** e **Impost. lettura** accedi ai menu nativi; anche il tocco in alto e lo swipe dal bordo inferiore rimangono nativi. Se hai un conflitto con altri gesti, disattiva lo swipe Kanso da Opzioni o Strumenti → Kanso UI · Impostazioni.
- **Home Kanso** salva attraverso KOReader e usa il suo comando Home, non il comando di uscita. I gesti di lettura non vengono cambiati fuori dal solo bordo superiore; i tasti fisici e il ritaglio restano sotto il controllo di KOReader.
- Le copertine sono conservate localmente in `settings/kanso_covers_v1/` (massimo 160 file e 32 MiB), validate per percorso, dimensioni e data di modifica del file/copertina personalizzata. Le pagine adiacenti vengono precaricate in piccoli lotti senza refresh dello schermo. L’opzione **Svuota solo cache copertine Kanso** non modifica i dati dei libri.

## Pagine e stato del dispositivo

I riferimenti numerici dell’editore negli EPUB hanno la precedenza. Se disponibile, il totale di [Physical Page Sync Pro](https://github.com/yanllsama/koreader-physical-page-sync) consente di stimare la pagina fisica. Il simbolo ≈ indica un valore stimato. Quando numero corrente e totale coincidono, appare solo la riga fisica. In assenza di riferimenti fisici compare la numerazione digitale.

Alpha 2 introduce le icone di luce, batteria e Wi-Fi e lascia liberi gli angoli dello schermo. Il Wi-Fi barrato indica che la radio è spenta. Tocca **Home** per aggiornare lo stato. Alpha 5 mostra la data senza un secondo orologio per impostazione predefinita. Attiva **Orologio Kanso** nelle Opzioni solo se non hai un altro orologio sovrapposto.

## Verifiche e ripristino

Alpha 5 è stata verificata contro le API sorgente dei tag KOReader 2026.07.1/2026.07.2 (stesso commit 9192014) e l’API di BookInfo IT Beta 11. Test LuaJIT locali con simulazioni del ciclo di vita, dei comandi e del rendering, più test dei byte reali della cache:
```sh
luajit tests/test_pagine.lua
luajit tests/test_alpha3.lua
luajit tests/test_covers_alpha5.lua
luajit tests/test_alpha5.lua
```
Il collaudo fisico sui due Kindle Oasis, lo swipe con altri plugin attivi, il consumo e la reattività E-Ink non sono ancora verificati.

Per il rollback, chiudi KOReader e ripristina la cartella Alpha 4 salvata (non i file di lettura o le impostazioni). Per rimuovere Kanso, disabilita l’avvio automatico, chiudi KOReader e sposta la cartella del plugin fuori da `plugins/`. Le impostazioni e i dati di posizione salvati nei file del lettore rimangono disponibili.

## Licenza

[GNU GPL versione 3](LICENSE) · GPL-3.0-only
