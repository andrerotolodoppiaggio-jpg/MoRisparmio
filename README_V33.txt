MoRisparmio 33 Ultimate - build iniziale integrata

BASE CONSERVATA
- Derivata dal pacchetto v30 originale.
- I movimenti v30 non vengono eliminati o riscritti. account_id è nullable, quindi lo storico resta valido e non assegnato finché non viene associato manualmente.
- I budget/obiettivi/ricorrenze v30 restano disponibili nella loro schermata e nel loro archivio locale.

NUOVO IN QUESTA BUILD
- Centro finanziario Ultimate.
- Gestione conti personali e condivisi.
- Saldi conto calcolati da saldo iniziale + movimenti associati.
- Possibilità di associare nuovi movimenti a un conto.
- Stima lineare di fine mese esplicitamente marcata come stima.
- Cache locale e sincronizzazione Supabase dei conti quando lo schema SQL v32 è stato applicato.
- Service worker e manifest aggiornati a v32.

ATTIVAZIONE CLOUD
1. Aprire il progetto Supabase già configurato nella v30.
2. Eseguire MORISPARMIO_V31_SUPABASE.sql nel SQL Editor.
3. Ricaricare l'app e accedere.
4. I conti creati successivamente vengono sincronizzati su Supabase; la cache locale resta disponibile.

LIMITI DA COMPLETARE
- Open Banking non è attivo: per collegare le banche serve scegliere e contrattualizzare un provider PSD2/Open Banking, configurare le credenziali lato server e gestire il consenso bancario. Non inserire password bancarie nell'app.
- La sincronizzazione cloud di budget, obiettivi e ricorrenze è prevista nello schema SQL, ma questa build mantiene ancora la loro gestione v30 locale.
- Trasferimenti tra conti, riconciliazione, calendario e sincronizzazione completa multi-dispositivo sono i prossimi moduli da implementare e testare.

Questa è una build tecnica iniziale, non una release certificata né un collegamento bancario live.


AGGIORNAMENTO v32
- Gestione conti spostata nella scheda Conti, insieme all'importazione manuale.
- Rimossa la duplicazione della gestione conti dalla scheda Finanze.
- Corretto il flusso di modifica dei movimenti affinché la data originale non venga sovrascritta.
- Mantenuto lo schema SQL v31 non distruttivo e la compatibilità con i dati già presenti.


v33: aggiunto selettore Tasca Personale / Casa per filtrare movimenti, statistiche, assistente e conti per ambito. Nessuna modifica allo schema Supabase.
