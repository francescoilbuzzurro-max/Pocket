# Pocket

App personale per iPhone per gestire conti, entrate, uscite, budget e statistiche.
SwiftUI · SwiftData · CloudKit · Swift Charts · iOS 18+.

**Inizia da [GUIDA.md](GUIDA.md)**: spiega passo passo come aprire il progetto in Xcode,
provarlo nel simulatore, eseguire i test e installarlo sul tuo iPhone.

## Avvio rapido (per chi conosce già Xcode)

1. Apri `Pocket.xcodeproj` (Xcode 16 o successivo).
2. Target **Pocket → Signing & Capabilities**: scegli il tuo Team e cambia il Bundle Identifier.
3. Scegli un simulatore iPhone e premi `⌘R`. Test: `⌘U`.
4. Dati di prova: **Impostazioni → Modalità dimostrativa**.

## Senza Mac

Il workflow `.github/workflows/pocket.yml` compila l'app e i test sui Mac di GitHub e produce
`Pocket.ipa` da installare con Sideloadly da Windows: vedi la sezione «Se non hai un Mac» di GUIDA.md.

## Funzioni

- Conti illimitati e indipendenti (saldo, movimenti, budget e statistiche propri; nessuna somma tra conti)
- Registrazione rapida di entrate, uscite e trasferimenti dal pulsante «+»
- Home a widget: saldo, entrate/uscite del mese, ciambella delle spese per categoria, budget,
  ultimi movimenti, spese giornaliere, confronto con il mese precedente; attivabili e riordinabili
- Statistiche: andamento storico del saldo, riepilogo, distribuzione e confronto tra categorie,
  uscite giornaliere, entrate e uscite per mese; per mese, 6 mesi, 12 mesi o tutto lo storico
- Categorie predefinite e personalizzate (icone SF Symbols, colori personalizzabili)
- Budget mensili per categoria o complessivi, ricorrenti, con avvisi e storico
- Storico con ricerca, filtri per tipo, categoria e intervallo di date
- Sincronizzazione iCloud (con account sviluppatore a pagamento), funzionamento offline
- Backup JSON (esportazione e importazione) ed esportazione CSV
- Modalità dimostrativa con archivio separato
- Tema chiaro, scuro o di sistema

### Novità della versione 1.1

- **Movimenti ricorrenti**: entrate, uscite e trasferimenti mensili (affitto, abbonamenti,
  stipendio, accantonamenti) registrati da soli nel giorno indicato, senza conferma.
  Si creano da Conti › Movimenti ricorrenti oppure con «Ripeti ogni mese» nella registrazione.
- **Previsione di fine mese** (widget): saldo di oggi + scadenze note − spese variabili medie.
- **Regola 50/30/20** (widget): bisogni ≤ 50%, desideri ≤ 30%, risparmio ≥ 20% delle entrate;
  ogni categoria di uscita si può segnare come bisogno o desiderio.
- **Valore reale** (widget e statistiche): saldo corretto per l'inflazione con l'indice HICP
  Italia (BCE/Eurostat), aggiornato da solo.
- **Conto deposito**: tasso annuo, interesse semplice o composto, accredito mensile, trimestrale,
  semestrale o annuale, ritenuta del 26%; interessi calcolati sulla giacenza media e accreditati da soli.
- **Prestito**: rata alla francese, piano di ammortamento, rate registrate da sole
  (quota capitale come trasferimento, quota interessi come uscita).
- Nuova icona.
