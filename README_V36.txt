MoRisparmio v36 · Conti collegati ai saldi di Casa

1. Fai una copia di sicurezza della versione attuale.
2. In Supabase SQL Editor esegui una sola volta MORISPARMIO_V36_CONTI_CASA.sql. Richiede le migrazioni v31 e v35 già installate.
3. Pubblica su GitHub i file di questa cartella, sostituendo index.html e sw.js e aggiungendo MORISPARMIO_V36_CONTI_CASA.sql. Mantieni gli altri file già presenti.
4. In Conti crea almeno un conto con ambito Condiviso. Per i rimborsi servono due conti condivisi distinti, uno per chi paga e uno per chi riceve.
5. Riapri la PWA e prova prima con importi piccoli.

La registrazione di una spesa condivisa crea un'uscita collegata al conto condiviso scelto. Un rimborso crea un'uscita sul conto condiviso di chi paga e un'entrata sul conto condiviso di chi riceve, oltre ad aggiornare i saldi di Casa. Non esegue bonifici reali.

Le funzioni SQL v36 sono nuove e non sovrascrivono le RPC v35. Non modificano lo storico esistente. Non è stato eseguito alcun SQL sul progetto Supabase e non è stato effettuato alcun deploy GitHub.
