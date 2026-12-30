MoRisparmio 31 Ultimate - build incrementale 31.1

BASE CONSERVATA
- Derivata dal pacchetto v30 originale.
- I movimenti v30 non vengono eliminati o riscritti. account_id resta nullable: lo storico non assegnato rimane valido.
- Budget, obiettivi e ricorrenze v30 restano disponibili nel loro archivio locale.

FUNZIONI PRESENTI
- Centro finanziario Ultimate.
- Gestione conti personali e condivisi.
- Saldi conto calcolati da saldo iniziale + movimenti associati.
- Assegnazione conto durante la creazione o modifica di un movimento.
- Cache locale e sincronizzazione Supabase dei conti quando lo schema SQL v31 è attivo.
- Modifica dei conti esistenti (nome, istituto, tipo, saldo iniziale e ambito).
- Azioni di modifica/eliminazione mostrate al proprietario; un membro che vede un conto condiviso altrui non può tentare di modificarlo dall'interfaccia.
- Stima lineare di fine mese esplicitamente marcata come stima.
- Service worker e manifest v31.

DATABASE
- Lo schema SQL incluso è quello della migrazione v31 iniziale. Non è stato modificato in questa build incrementale.
- La migrazione conserva i movimenti esistenti e aggiunge account_id nullable a transactions.
- Prima di eseguire o rieseguire SQL in produzione, verificare che sia lo script v31 già applicato al progetto corretto.

LIMITI ANCORA PRESENTI
- Open Banking non è attivo: serve un provider PSD2/Open Banking, credenziali lato server e consenso bancario. Non inserire password bancarie nell'app.
- Budget, obiettivi e ricorrenze restano locali in questa build.
- Trasferimenti tra conti, riconciliazione, calendario e sincronizzazione completa multi-dispositivo sono ancora da implementare.
- L'importazione bancaria manuale esistente non assegna automaticamente i movimenti ai conti.

VERIFICA DI QUESTA BUILD
- Controllo sintattico JavaScript inline completato con Node.js --check.
- Non è stato eseguito un test end-to-end con credenziali o database Supabase dell'utente.
- Non è un deploy remoto né una release certificata.


AGGIORNAMENTO v31.2 - ASSEGNAZIONE MOVIMENTI STORICI
- Aggiunta assegnazione in blocco dei movimenti non ancora associati, con selezione del conto per ciascun movimento (anche conti diversi nella stessa operazione).
- L’operazione agisce solo sui movimenti creati dall’utente autenticato e mantiene invariati importi, date, categorie e descrizioni.
- Richiede la colonna transactions.account_id creata dalla migrazione SQL v31.
- I movimenti creati da altri membri non vengono inclusi.
- Non vengono creati trasferimenti automatici e non vengono alterati i saldi storici.


MORISPARMIO v32 ULTIMATE FREE
=============================
Questa versione mantiene il progetto v31.2 e aggiunge i trasferimenti tra conti.
- I trasferimenti sono registrati in financial_transfers, separatamente da transactions.
- Non entrano nei totali di entrate/uscite e aggiornano i saldi dei conti origine/destinazione.
- L'eliminazione di un trasferimento ricalcola il saldo senza cancellare movimenti.
- L'assegnazione multipla dello storico resta disponibile.
- Budget, obiettivi e ricorrenze della versione base restano gestiti localmente nel dispositivo.
- Importazione manuale CSV/Excel/PDF resta disponibile.
- Open Banking e AI remota non sono attivi; non sono richieste credenziali o abbonamenti.
- La sincronizzazione cloud richiede di applicare il file MORISPARMIO_V32_SUPABASE.sql nel progetto Supabase.
- Nessun test su un progetto Supabase reale è stato eseguito da questo ambiente.
