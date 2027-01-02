# Kanso UI per KOReader

Una Home in italiano per lettori e-ink. Mostra l’ultimo libro, le copertine e gli scaffali ricavati dalle cartelle della libreria. Il ramo `develop` contiene **0.2.0 Alpha 19.8.20** per i test. [Storico delle versioni develop](DEVELOP_VERSIONS.md).

[Scarica la precedente Alpha 2](https://github.com/Cojinsky/kansoui.koplugin/releases/download/v0.2.0-alpha.2/kansoui.koplugin.zip) · [Versioni](https://github.com/Cojinsky/kansoui.koplugin/releases)

## Installazione

1. Salva una copia delle impostazioni di KOReader e delle eventuali citazioni personalizzate.
2. Per la versione develop scarica lo ZIP del ramo `develop` ed estrailo. Copia la cartella `kansoui.koplugin` in `koreader/plugins/`. Verifica che il file `koreader/plugins/kansoui.koplugin/main.lua` sia presente.
3. Riavvia KOReader. Dal gestore file apri **Strumenti → Kanso UI · Home**.
4. In **Opzioni → Cartella degli scaffali** tieni premuta la cartella che contiene le sottocartelle della libreria. In **Nome nel saluto** puoi aggiungere il tuo nome.

Con [Storefront](https://github.com/ultimatejimmy/storefront.koplugin), associa un’installazione esistente con **Match with URL** usando il proprietario `Cojinsky` e il repository `kansoui.koplugin`. In **Versions** abilita la visualizzazione delle pre-release e scegli `v0.2.0-alpha.2`. La disponibilità nel catalogo automatico e l’aggiornamento sul dispositivo sono da verificare.

## Uso

- Tocca **Riprendi** per aprire il libro. Il tasto ⓘ o una pressione prolungata sulla copertina apre [BookInfo IT](https://github.com/Cojinsky/bookinfoit.koplugin) se attivo, altrimenti la scheda di KOReader.
- Scorri sui nomi per cambiare scaffale o sulle copertine per sfogliare i titoli. **Vedi tutti** apre la cartella selezionata.
- Tocca la citazione per cambiarla o il segnalibro per salvarla. Il file `citazioni.txt` accetta una frase per riga in UTF-8. Conservalo separatamente prima di un aggiornamento.
- **RSS** richiede News Downloader di KOReader. **Trasferisci** rileva le integrazioni disponibili con Calibre, LocalSend e KindleFetch. I plugin di terze parti sono facoltativi e vanno installati a parte.
- Usa Chiudi Kanso UI nelle opzioni per tornare a KOReader. L’avvio automatico è disattivato inizialmente. Evita di attivare contemporaneamente più Home automatiche.

## Pagine e stato del dispositivo

I riferimenti numerici dell’editore negli EPUB hanno la precedenza. Se disponibile, il totale di [Physical Page Sync Pro](https://github.com/yanllsama/koreader-physical-page-sync) consente di stimare la pagina fisica. Il simbolo ≈ indica un valore stimato. Quando numero corrente e totale coincidono, appare solo la riga fisica. In assenza di riferimenti fisici compare la numerazione digitale.

Alpha 2 introduce le icone di luce, batteria e Wi-Fi e lascia liberi gli angoli dello schermo. Il Wi-Fi barrato indica che la radio è spenta. Tocca **Home** per aggiornare lo stato.

## Verifiche e ripristino

Prove su KOReader Linux 2026.07.1. Per controllare la numerazione dalla radice del progetto esegui `luajit tests/test_pagine.lua`. Le prestazioni su Kindle, la sospensione e le integrazioni di rete richiedono ulteriori prove.

Per rimuovere Kanso, disabilita l’avvio automatico, chiudi KOReader e sposta la cartella del plugin fuori da `plugins/`. Le impostazioni e i dati di posizione salvati nei file del lettore rimangono disponibili.

## Licenza

[GNU GPL versione 3](LICENSE) · GPL-3.0-only

## Kanso UI First

Preferire le viste integrate quando esiste un equivalente funzionale. Vedi tutti, apertura libreria dalla Home e da Trasferisci usano la libreria integrata. Conservare il ritorno al menu padre nei sottomenu. Mantenere accesso esplicito a KOReader e delegare ai plugin esterni le funzioni non ancora integrate. Evitare hook invasivi nei menu nativi.

### Pannelli integrati
Un solo pannello attivo, superficie pulita sopra il Dock, refresh completo alle transizioni, touch del pannello precedente invalidato e ritorno al padre. I dialoghi esterni restano gestiti da KOReader.

Solar Mono integration: install the original solariconpack.koplugin alongside Kanso UI. Icons by pxlflux, based on Solar by 480 Design. Original Kanso logo and fallback icons retained.
