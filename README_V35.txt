MoRisparmio v35 Ultimate - Casa & Saldi condivisi

BASE
- Partenza dal pacchetto v34 Tasca Personale / Casa integrata.
- Mantiene la separazione dei movimenti privati e condivisi, i conti, l'importazione e le schermate esistenti.
- Nessun movimento storico viene eliminato o riscritto.

NOVITÀ v35
- Nuova schermata Casa · saldi condivisi, raggiungibile dalla tasca Casa.
- Inserimento di una spesa comune con pagante e quote personalizzate per ciascun membro.
- Divisione in parti uguali con un tocco.
- La spesa totale viene inserita una sola volta nei movimenti condivisi di Casa e quindi nelle statistiche Casa.
- Il registro separato calcola automaticamente chi deve e chi deve ricevere.
- Suggerimenti di rimborso semplificati per pareggiare i saldi tra più membri.
- Registrazione dei rimborsi come eventi separati: riducono i debiti ma non vengono conteggiati come nuove entrate o uscite.
- Controlli lato database su appartenenza allo spazio, quote e importi dei rimborsi.

ATTIVAZIONE SUPABASE
1. Conserva una copia del database e dei file v34.
2. Apri il progetto Supabase già configurato.
3. Nel SQL Editor esegui una sola volta MORISPARMIO_V35_CASA.sql.
4. Pubblica i file del pacchetto sul branch main del repository GitHub Pages, sostituendo i file omonimi ma mantenendo gli altri file già presenti.
5. Attendi la pubblicazione, chiudi completamente la PWA e riaprila con connessione.
6. Se la schermata Casa mostra un messaggio di schema non attivo, tocca Aggiorna dopo aver eseguito lo SQL.

COME USARLA
- Apri la tasca Casa e tocca “Apri saldi di Casa”.
- Inserisci descrizione, importo, pagante e la quota di ogni membro. Le quote devono sommare esattamente al totale.
- “Dividi in parti uguali” distribuisce automaticamente i centesimi residui senza perdere importi.
- La spesa condivisa viene aggiunta ai movimenti Casa una sola volta.
- Quando un debito viene pagato, registra il rimborso. La funzione non invia denaro né esegue bonifici.

NOTE IMPORTANTI
- La schermata usa i membri già presenti in household_members; i nomi mostrati derivano dal nome profilo disponibile, senza mostrare le email.
- Le spese aggiunte con il modulo v35 sono integrate nei movimenti e nelle statistiche Casa. Non registrare una seconda volta la stessa spesa dalla schermata Movimenti.
- I rimborsi non generano movimenti di entrata/uscita, per evitare doppio conteggio.
- Lo schema è additivo e non modifica tabelle esistenti. La funzione SQL di inserimento spesa scrive il movimento condiviso e il registro saldi nella stessa transazione.
- Nessun Open Banking e nessun servizio a pagamento sono introdotti.
