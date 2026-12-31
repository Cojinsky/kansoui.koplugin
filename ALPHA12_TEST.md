# 0.2.0 Alpha 12
Base: develop 89069951bfe9fcaf351eb48b58b968dafcfd9e4e (Alpha 11).
- Chiudi Kanso UI: sospende l'apertura automatica per la sessione, ripristina i gesti del reader quando applicabile. Riapertura da Strumenti > Kanso UI.
- Cache miniature limitata a 24 elementi, conservata tra Home e lettura nella sessione. Non è una nuova cache su disco; dopo riavvio dipende da KOReader.
- Accorpamento aggiornamenti asincroni copertine e conteggi; rimozione richieste full esplicite nelle transizioni; sospensione repaint in apertura se supportata.
- Magnifier invariato: confrontare lo stesso balloon con Kanso chiuso e attivo.
- Verificare chiusura/riapertura, progressi, tasti, gesti, entrambe le preferenze comandi rapidi, refresh e copertine su entrambi gli Oasis. Un refresh completo è un obiettivo, non garantito.
- Backup prima di sostituire la cartella plugin. Ripristinare Alpha 11 se necessario.
- Test locali: sintassi Lua, paginazione e simulazione lifecycle; nessun test hardware.
