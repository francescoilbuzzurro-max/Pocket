# Pocket — Guida completa: sviluppo, test e installazione

Questa guida parte da zero: non serve aver mai usato Xcode. Seguila in ordine.

> **Importante, da leggere subito.** Il progetto è stato scritto in un ambiente senza Mac,
> quindi **non è stato ancora compilato né eseguito**. Il codice è stato controllato
> per errori di sintassi e il file di progetto è stato validato, ma la prima compilazione
> in Xcode potrebbe segnalare qualche errore. È normale: nella sezione
> [«Se qualcosa non funziona»](#se-qualcosa-non-funziona) trovi come copiare gli errori
> e inviarmeli, così li correggo.

---

## Indice

1. [Cosa serve](#1-cosa-serve)
2. [Fase A — Preparazione](#fase-a--preparazione)
3. [Fase B — Provare l'app nel simulatore](#fase-b--provare-lapp-nel-simulatore)
4. [Fase C — Installare Pocket sul tuo iPhone](#fase-c--installare-pocket-sul-tuo-iphone)
5. [Attivare iCloud (solo con account sviluppatore a pagamento)](#attivare-icloud-solo-con-account-sviluppatore-a-pagamento)
6. [Se non hai un Mac (gratis da Windows)](#se-non-hai-un-mac)
7. [Fase D — Aggiornamenti futuri](#fase-d--aggiornamenti-futuri)
8. [Se qualcosa non funziona](#se-qualcosa-non-funziona)
9. [Come è fatto il progetto](#come-è-fatto-il-progetto)

---

## 1. Cosa serve

| Cosa | Note |
|---|---|
| **Un Mac** | Serve per compilare: Xcode, il programma per creare app iPhone, esiste solo per Mac. Se hai solo Windows puoi usare gratis i Mac nel cloud di GitHub: vedi [Se non hai un Mac](#se-non-hai-un-mac). |
| **Xcode** (gratis) | Xcode 27 funziona solo su Mac con chip Apple (M1 o successivi) e macOS Tahoe 26.6 o successivo. Su Mac meno recenti puoi usare Xcode 26 (serve almeno macOS Sequoia 15.6). Il progetto richiede **Xcode 16 o successivo**. |
| **Un Apple Account** | Quello che usi già sull'iPhone va benissimo. Non serve creare un account per Pocket. |
| **Un iPhone con iOS 18 o successivo** | Per l'installazione finale (iPhone XS / XR o più recenti). |
| **Un cavo** USB‑C o Lightning | Per collegare l'iPhone al Mac la prima volta. |
| *(Facoltativo)* **Apple Developer Program** | 99 USD l'anno. Serve solo per la sincronizzazione iCloud, per installazioni che durano un anno e per esportare un file IPA firmato. Senza, l'app funziona lo stesso (vedi sotto le differenze). |

### Account gratuito o a pagamento?

| | Account gratuito («Personal Team») | Apple Developer Program |
|---|---|---|
| Provare l'app nel simulatore | ✅ | ✅ |
| Installare sul tuo iPhone da Xcode | ✅ | ✅ |
| Durata dell'installazione | **7 giorni**, poi l'app non si apre finché non la reinstalli da Xcode (i dati restano) | 1 anno |
| App installabili così | Massimo 3 per iPhone | Nessun limite pratico |
| **Sincronizzazione iCloud** | ❌ Non disponibile | ✅ |
| Esportare un file **IPA** firmato | ❌ In pratica no | ✅ |
| Backup manuale JSON/CSV | ✅ | ✅ |

Il mio consiglio: **parti con l'account gratuito**. Se l'app ti piace e vuoi iCloud e niente scadenza settimanale, passi in seguito al programma a pagamento: basta cambiare un'impostazione, i dati non si perdono.

---

## Fase A — Preparazione

### A1. Installare Xcode

1. Sul Mac apri l'**App Store**, cerca **Xcode** e premi **Ottieni** / **Installa**. Sono diversi GB: può volerci più di un'ora.
2. Apri Xcode dalla cartella **Applicazioni**. Al primo avvio:
   - accetta la licenza e inserisci la password del Mac se richiesta;
   - nella finestra che chiede quali piattaforme scaricare, assicurati che **iOS** sia selezionato e premi **Download & Install**. Questo scarica anche il simulatore di iPhone.
3. Se hai saltato quel passaggio: menu **Xcode → Settings… → Components** (nelle versioni vecchie si chiama *Platforms*) e scarica **iOS**.

### A2. Collegare il tuo Apple Account a Xcode

1. Menu **Xcode → Settings…** (oppure `⌘,`).
2. Scheda **Accounts** → pulsante **+** in basso a sinistra → **Apple Account** → inserisci le tue credenziali.
3. Nell'elenco compare il tuo nome con il team **«(Personal Team)»**: è l'account gratuito, va benissimo.

### A3. Aprire il progetto

1. Estrai lo zip `Pocket.zip` (doppio clic) in una cartella comoda, per esempio **Documenti/Pocket**.
2. Dentro trovi `Pocket.xcodeproj`: **doppio clic** per aprirlo in Xcode.
   - Se macOS avvisa che il file è stato scaricato da Internet, scegli **Apri**.
3. La finestra di Xcode ha tre zone:
   - a **sinistra** il *Navigator* con l'elenco dei file (si apre/chiude con `⌘0`);
   - al **centro** l'editor del codice;
   - a **destra** l'*Inspector* (si apre/chiude con `⌥⌘0`).
4. Attendi che finisca l'indicizzazione (barra di avanzamento in alto al centro).

### A4. Configurare la firma (una volta sola)

1. Nel Navigator a sinistra clicca sulla prima voce in alto, l'icona blu **Pocket**.
2. Al centro, sotto **TARGETS**, seleziona **Pocket** (non *PocketTests*).
3. Apri la scheda **Signing & Capabilities**.
4. Lascia attivo **Automatically manage signing**.
5. In **Team** scegli il tuo nome **(Personal Team)**.
6. In **Bundle Identifier** sostituisci il valore con uno tuo, unico al mondo, per esempio `com.tuonome.pocket` (solo lettere minuscole, numeri, punti e trattini; niente spazi né accenti).
7. Se compare un errore rosso tipo *«Failed to register bundle identifier»*, quell'identificatore è già usato da qualcun altro: aggiungi qualcosa, per esempio `com.tuonome.pocket2026`.
8. Ripeti i punti 2–5 per il target **PocketTests** (serve solo per eseguire i test su un iPhone reale; per il simulatore non è necessario).

### A5. SwiftData e CloudKit

- **SwiftData** (il database) **non richiede nessuna configurazione**: è già tutto nel codice. I dati vengono salvati sull'iPhone a ogni operazione.
- **CloudKit/iCloud** richiede l'account a pagamento. Con l'account gratuito l'app funziona in locale e lo segnala nelle Impostazioni («Solo su questo iPhone»). Quando vorrai attivarlo segui [Attivare iCloud](#attivare-icloud-solo-con-account-sviluppatore-a-pagamento). **Non aggiungere la capacità iCloud con l'account gratuito**: Xcode non riuscirebbe a firmare l'app.

### A6. Scegliere il simulatore

1. Nella barra in alto, a destra del pulsante ▶︎, c'è il selettore **Pocket › nome dispositivo**.
2. Cliccaci e scegli **iPhone 17 Pro Max** (o il modello più recente disponibile, sotto *iOS Simulators*).
3. Se non vedi nessun iPhone: menu **Window → Devices and Simulators** → scheda **Simulators** → **+** in basso → scegli il modello e premi **Create**.

---

## Fase B — Provare l'app nel simulatore

### B1. Avviare l'app

- Premi il pulsante **▶︎ (Run)** in alto a sinistra, oppure `⌘R`.
- La prima compilazione dura qualche minuto. Poi si apre il **Simulator** con l'iPhone virtuale e Pocket si avvia.
- Per fermare l'app: pulsante **■** accanto a ▶︎, oppure `⌘.`.

> Se la compilazione fallisce, a sinistra compare l'elenco degli errori (in rosso).
> Vai a [Se qualcosa non funziona](#se-qualcosa-non-funziona).

### B2. Provare subito con i dati dimostrativi

Al primo avvio Pocket chiede di creare un conto. Per avere subito grafici pieni:

1. Crea un conto qualsiasi (es. tocca **Conto bancario** → **Salva**).
2. Vai in **Conti → Impostazioni** (oppure l'icona ⚙︎ in alto a destra nella Home).
3. Attiva **Modalità dimostrativa** e conferma.

Compaiono 4 conti, 7 mesi di movimenti, trasferimenti, budget e una categoria personalizzata. In alto appare l'etichetta arancione **«Modalità demo»**.

- I dati dimostrativi stanno in un **archivio separato**: non toccano i tuoi dati reali e **non vengono mai sincronizzati con iCloud**.
- **Ripristina i dati dimostrativi** (nella stessa sezione) annulla le modifiche fatte ai dati di prova.
- Disattivando la modalità ritrovi i tuoi dati reali esattamente com'erano.

### B3. Cosa provare

| Azione | Come |
|---|---|
| Registrare un movimento | Pulsante **+** centrale → scegli Uscita/Entrata/Trasferimento → importo → categoria → **Salva** |
| Cambiare conto | Tocca il nome del conto in alto a sinistra, **oppure** tieni premuto **Conti** nella barra in basso, **oppure** tocca una scheda nella pagina Conti |
| Cambiare mese | Frecce ‹ › in alto nella Home (tocca il nome del mese per saltare) |
| Personalizzare la Home | Pulsante **Personalizza Home** in fondo alla Home: attiva, disattiva e trascina i widget |
| Nascondere un widget | Tieni premuto il widget → **Nascondi widget** |
| Vedere i movimenti di una categoria | Nel widget a ciambella tocca il nome della categoria |
| Leggere il saldo di un mese nel grafico | **Statistiche** → tocca o trascina il dito sul grafico del saldo |
| Modificare/eliminare un movimento | **Movimenti** → scorri la riga verso sinistra, oppure tocca il movimento |
| Cercare e filtrare | **Movimenti** → campo di ricerca in alto e icona del filtro |
| Budget | **Conti → Budget**, oppure **Gestisci** nel widget dei budget |
| Categorie personalizzate | **Conti → Categorie → +** |
| Tema chiaro/scuro | In Pocket: **Impostazioni → Aspetto**. Oppure nel Simulator: menu **Features → Toggle Appearance** (`⇧⌘A`) |
| Esportare i dati | **Impostazioni → Dati e backup** |

Trucchi del Simulator:
- La tastiera virtuale non compare? Menu **I/O → Keyboard → Toggle Software Keyboard** (`⌘K`).
- Per ricominciare da zero: menu **Device → Erase All Content and Settings…**.

### B4. Modificare il codice

1. Nel Navigator (`⌘1`) apri un file, per esempio `Pocket/DesignSystem/Theme.swift`.
2. Cambia un valore, per esempio il colore `accent` da `0x4F46E5` a `0x0EA5E9`.
3. Premi `⌘S` per salvare e `⌘R` per rilanciare l'app.

### B5. Usare le SwiftUI Preview (anteprime istantanee)

Le anteprime mostrano una schermata mentre modifichi il codice, senza avviare l'app.

1. Apri un file con anteprime, per esempio `Features/Home/HomeView.swift`.
2. Se a destra non vedi l'anteprima: menu **Editor → Canvas** (`⌥⌘↩`).
3. Se l'anteprima è in pausa premi **Resume** (o `⌥⌘P`).
4. In alto nel canvas puoi scegliere l'anteprima (ogni `#Preview` ha un nome) e il dispositivo.
5. Le anteprime sono interattive: puoi toccare pulsanti e scorrere.

Anteprime disponibili:

| File | Anteprime |
|---|---|
| `Home/HomeView.swift` | Home completa |
| `DemoData/PreviewSupport.swift` | Widget saldo, entrate/uscite, spese giornaliere, confronto; grafico storico; righe dei budget |
| `Home/WidgetCustomizationView.swift` | Personalizzazione dei widget |
| `Movements/MovementEditorView.swift` | Nuovo movimento, nuovo trasferimento |
| `Movements/MovementsView.swift` | Storico |
| `Movements/MovementDetailView.swift` | Dettaglio di un movimento |
| `Accounts/AccountsView.swift`, `AccountEditorView.swift` | Conti, nuovo conto |
| `Statistics/StatisticsView.swift` | Statistiche e grafici |
| `Budgets/BudgetsScreen.swift`, `BudgetEditorView.swift` | Budget |
| `Categories/…` | Categorie |
| `Settings/SettingsView.swift` | Impostazioni |
| `Navigation/MainShellView.swift` | App intera con barra di navigazione |

Le anteprime usano sempre dati dimostrativi in memoria: non toccano mai i dati veri.

### B6. Eseguire i test automatici

1. Premi `⌘U` (oppure menu **Product → Test**).
2. Apri il **Test navigator** (`⌘6`) per vedere l'elenco: accanto a ogni test compare ✅ o ❌.
3. Puoi eseguire un singolo test con il rombo ◇ accanto al suo nome.

I test controllano: calcolo del saldo, entrate, uscite, modifica ed eliminazione dei movimenti, trasferimenti (collegati, modificati, eliminati), calcoli mensili (il saldo non si azzera), budget (avvisi, superamento, storico), statistiche e categorie, persistenza su disco, backup JSON/CSV, dati dimostrativi e preferenze dei widget.

---

## Fase C — Installare Pocket sul tuo iPhone

### C1. Collegare l'iPhone

1. Collega l'iPhone al Mac con il cavo e **sbloccalo**.
2. Sull'iPhone compare **«Autorizzare questo computer?»** → **Autorizza** e inserisci il codice.
3. In Xcode apri il selettore del dispositivo (in alto, accanto a ▶︎): il tuo iPhone compare in cima. Selezionalo.
4. La prima volta Xcode prepara l'iPhone («Preparing…», «Copying shared cache…»): **aspetta** che finisca, anche alcuni minuti.

### C2. Attivare la Modalità sviluppatore sull'iPhone

1. iPhone: **Impostazioni → Privacy e sicurezza → Modalità sviluppatore** (in fondo).
   La voce compare solo dopo aver collegato l'iPhone a Xcode almeno una volta.
2. Attivala, conferma il **riavvio**, e dopo il riavvio conferma ancora **Attiva**.

### C3. Installare

1. Controlla che in **Signing & Capabilities** ci sia il tuo Team (vedi A4).
2. Con l'iPhone selezionato premi **▶︎** (`⌘R`).
3. Al primo avvio l'iPhone può dire **«Sviluppatore non autorizzato»**. Allora:
   **Impostazioni → Generali → VPN e gestione dispositivi** → tocca il tuo Apple Account sotto *App sviluppatore* → **Autorizza**.
4. Premi di nuovo ▶︎ in Xcode, oppure apri Pocket dalla schermata Home dell'iPhone.

Dalla seconda volta puoi anche installare **senza cavo**: in **Window → Devices and Simulators** seleziona l'iPhone e attiva **Connect via network** (Mac e iPhone sulla stessa rete Wi‑Fi).

### C4. Verificare che funzioni

1. Crea un conto e registra un paio di movimenti.
2. Chiudi completamente l'app (scorri verso l'alto dalla barra in basso e chiudila).
3. Riaprila: conti e movimenti devono esserci ancora, saldo compreso.
4. In **Impostazioni** controlla la sezione **iCloud**: con l'account gratuito indica «Solo su questo iPhone».

### C5. Limitazioni della firma gratuita (da sapere)

- **Dopo 7 giorni l'app non si apre più.** I dati però restano: collega l'iPhone, apri il progetto e premi ▶︎. L'app torna a funzionare con tutti i dati.
- ⚠️ **Non eliminare mai l'app dall'iPhone**: eliminandola si cancellano anche i dati (senza iCloud non c'è copia altrove). Per sicurezza fai ogni tanto **Impostazioni → Esporta backup completo (JSON)** e salvalo in File / iCloud Drive.
- Massimo 3 app installate così per iPhone, e massimo 10 identificatori di app nuovi ogni 7 giorni: non cambiare il Bundle Identifier di continuo.
- Niente iCloud e niente file IPA esportabile (vedi sotto).

### C6. Generare un file IPA firmato

> **Serve un Mac.** Il file IPA si crea solo con Xcode.

**Con l'account gratuito** Xcode non permette di esportare un IPA dall'Organizer: per un *Personal Team* le opzioni di distribuzione non sono disponibili. Il metodo previsto è installare direttamente con ▶︎ (Fase C3), che fa esattamente la stessa cosa.

**Con l'Apple Developer Program:**

1. Collega l'iPhone almeno una volta (Xcode lo registra automaticamente tra i tuoi dispositivi).
2. Nel selettore in alto scegli **Any iOS Device (arm64)**.
3. Menu **Product → Archive**. Al termine si apre l'**Organizer**.
4. Seleziona l'archivio → **Distribute App** → scegli **Debugging** (firma di sviluppo) oppure **Release Testing** (firma Ad Hoc) → **Distribute** → **Export** e scegli una cartella.
5. Nella cartella trovi `Pocket.ipa`.
6. Per installarlo: **Window → Devices and Simulators** → seleziona l'iPhone → nella sezione *Installed Apps* premi **+** e scegli il file `.ipa`. In alternativa puoi usare l'app gratuita **Apple Configurator** (Mac App Store): trascina l'IPA sull'iPhone.

L'IPA funziona solo sugli iPhone registrati nel tuo account e, con il programma a pagamento, resta valido fino a un anno.

> **iCloud e IPA:** se usi iCloud e installi tramite IPA *Release Testing*, prima devi pubblicare lo schema dei dati: vedi il punto 8 della sezione iCloud.

---

## Attivare iCloud (solo con account sviluppatore a pagamento)

Con iCloud i dati si sincronizzano tra i tuoi dispositivi e li ritrovi su un nuovo iPhone. Non serve nessun account Pocket: si usa il tuo Apple Account.

1. Iscriviti all'**Apple Developer Program** su developer.apple.com (99 USD l'anno; l'attivazione può richiedere da qualche ora a qualche giorno).
2. In Xcode → **Settings → Accounts** controlla che compaia il nuovo team (senza la scritta *Personal Team*).
3. Target **Pocket → Signing & Capabilities** → **Team**: scegli il team a pagamento.
4. Premi **+ Capability** (in alto a sinistra nella scheda) → doppio clic su **iCloud**.
5. Nel riquadro iCloud spunta **CloudKit**. In **Containers** premi **+** e scrivi `iCloud.` seguito dal tuo Bundle Identifier, per esempio `iCloud.com.tuonome.pocket`. Controlla che il contenitore sia spuntato.
6. Controlla che compaiano anche:
   - **Push Notifications** (Xcode la aggiunge da solo con CloudKit; se manca: + Capability → Push Notifications);
   - **Background Modes** con **Remote notifications** spuntato (è già impostato nel progetto).
7. Apri `Config/Info.plist` (nel Navigator, cartella *Config*) e nella riga **PocketCloudKitContainer** scrivi lo stesso identificatore del punto 5 (es. `iCloud.com.tuonome.pocket`). Serve a Pocket per mostrarti lo stato dell'account iCloud.
8. Ambienti di CloudKit, da sapere:
   - le app installate con ▶︎ o con IPA *Debugging* usano l'ambiente **Development**;
   - le app installate con IPA *Release Testing*, TestFlight o App Store usano l'ambiente **Production**;
   - sono **due database separati**: i dati dell'uno non compaiono nell'altro.
   - Prima di usare l'ambiente Production: apri **icloud.developer.apple.com** → CloudKit Database → il tuo contenitore → **Deploy Schema Changes…** → **Deploy**.
   - Consiglio: scegli un solo metodo di installazione e restaci. Se cambi, esporta un backup JSON prima e reimportalo dopo.
9. Sull'iPhone controlla di aver effettuato l'accesso a iCloud (**Impostazioni → [il tuo nome]**).
10. Premi ▶︎. In Pocket → **Impostazioni → iCloud** dovresti vedere **Attiva** e, dopo qualche minuto, l'orario dell'ultima sincronizzazione.

**Nuovo iPhone:** accedi con lo stesso Apple Account, installa Pocket e aprilo. Nella schermata di benvenuto attendi qualche istante: i conti vengono scaricati da iCloud. Se nel frattempo compaiono categorie doppie, Pocket le unisce da solo.

**Come si comporta la sincronizzazione:** ogni modifica viene salvata subito sull'iPhone e inviata a iCloud appena c'è connessione; senza Internet l'app funziona normalmente. Se modifichi lo stesso movimento su due dispositivi contemporaneamente, vale l'ultima modifica sincronizzata. Errori come «spazio iCloud esaurito» o «nessuna connessione» vengono mostrati nelle Impostazioni.

---

## Se non hai un Mac

Per **compilare** l'app serve macOS, ma non deve essere per forza il tuo: GitHub mette a disposizione gratis dei Mac nel cloud. La strada completamente gratuita da Windows è quindi:

1. **GitHub** compila il progetto su un Mac nel cloud e ti dà il file `Pocket.ipa` (non firmato).
2. **Sideloadly**, su Windows, firma l'IPA con il tuo Apple Account gratuito e lo installa sull'iPhone via cavo.

Dall'**iPhone da solo**, invece, non si può: Xcode non esiste per iPhone, e Swift Playgrounds (l'unica app Apple che crea app) è disponibile solo per iPad e Mac. Dall'iPhone puoi al massimo seguire le compilazioni su GitHub dal browser, ma per installare e rinnovare l'app serve il PC.

### Cosa perdi rispetto a un Mac

- Niente simulatore e niente anteprime SwiftUI: provi l'app direttamente sull'iPhone.
- Ogni modifica richiede una compilazione nel cloud (circa 10 minuti) e una nuova installazione.
- Valgono i limiti della firma gratuita: l'app va reinstallata ogni 7 giorni (i dati restano), niente iCloud. Fai spesso il backup JSON da **Impostazioni → Dati e backup**.

### W1. Pubblicare il progetto su GitHub (una volta)

1. Crea un account gratuito su **github.com**.
2. Installa **GitHub Desktop** (gratis, da desktop.github.com) e accedi con l'account appena creato.
3. Estrai `Pocket.zip` in una cartella, per esempio `Documenti\Pocket`. Controlla che dentro ci sia la cartella `.github`: contiene le istruzioni per la compilazione.
4. In GitHub Desktop: **File → Add local repository…** → scegli la cartella `Pocket`.
   Comparirà «This directory does not appear to be a Git repository»: clicca **create a repository**, poi **Create repository**.
5. Clicca **Publish repository**.
   - **Togli la spunta a «Keep this code private»**: sui repository **pubblici** i Mac di GitHub sono gratis senza limiti. Il codice sarà visibile a tutti, ma non contiene nessun tuo dato: conti e movimenti restano solo sull'iPhone.
   - Se preferisci un repository privato, il piano gratuito include un credito mensile che basta per circa 190 minuti di Mac al mese, cioè una decina di compilazioni.
6. La pubblicazione avvia subito la prima compilazione.

### W2. Scaricare l'IPA

1. Su github.com apri il tuo repository → scheda **Actions**.
2. Clicca sull'ultima esecuzione **«Pocket - compila e testa»**. Contiene due lavori: **Compila Pocket.ipa** e **Test automatici**. Aspetta che finiscano (10–15 minuti).
3. **Spunta verde** ✅: in fondo alla pagina, nella sezione **Artifacts**, scarica **Pocket-ipa**. Arriva uno zip: estrailo e trovi `Pocket.ipa`.
4. **Croce rossa** ❌: nella stessa pagina, il riquadro **«Errori di compilazione»** (o **«Test automatici»**) contiene il testo da copiare. Incollalo nella chat: ti mando i file corretti. Dato che il progetto non è mai stato compilato, alla prima esecuzione è probabile che succeda.

### W3. Preparare Windows e l'iPhone (una volta)

1. Installa **iTunes** e **iCloud per Windows** scaricandoli **dal sito di Apple**, non dal Microsoft Store: Sideloadly funziona solo con le versioni dal sito. Se hai già quelle del Microsoft Store, prima disinstallale.
2. Installa **Sideloadly** dal sito ufficiale **sideloadly.io** (gratis).
3. Collega l'iPhone con il cavo, sbloccalo e tocca **Autorizza** quando chiede se fidarsi del computer.

### W4. Installare Pocket

1. Apri Sideloadly: in alto deve comparire il tuo iPhone.
2. Trascina `Pocket.ipa` nella finestra (o clicca l'icona IPA e selezionalo).
3. In **Apple account** scrivi l'email del tuo Apple Account, poi premi **Start**. Inserisci la password e, se richiesto, il codice di verifica che arriva sui tuoi dispositivi.
   - Sideloadly non è un programma di Apple: puoi usare anche un Apple Account secondario creato apposta.
   - Se compare un errore sull'identificatore dell'app (*bundle identifier*), nelle opzioni avanzate di Sideloadly attiva il cambio del bundle ID e riprova. Ricorda poi di usare sempre la stessa impostazione.
4. Sull'iPhone attiva la **Modalità sviluppatore**: **Impostazioni → Privacy e sicurezza → Modalità sviluppatore** → attiva → riavvia → conferma **Attiva**.
5. Autorizza il certificato: **Impostazioni → Generali → VPN e gestione dispositivi** → il tuo Apple Account → **Autorizza**.
6. Apri Pocket. Per provarla subito: **Conti → Impostazioni → Modalità dimostrativa**.

### W5. Ogni 7 giorni

Dopo 7 giorni l'app non si apre più. I dati però restano: collega l'iPhone, trascina **lo stesso** `Pocket.ipa` in Sideloadly e premi Start. ⚠️ **Non eliminare mai l'app** prima di reinstallarla, altrimenti perdi i dati.

Sideloadly può anche rinnovare l'app da solo: lascia attiva l'opzione di aggiornamento automatico, con il PC acceso e iPhone e PC sulla stessa rete Wi‑Fi.

### W6. Aggiornare l'app

1. Copia i file nuovi che ti mando nella cartella del progetto, sovrascrivendo quelli vecchi.
2. In GitHub Desktop scrivi una breve descrizione in basso a sinistra (es. «Correzioni») → **Commit to main** → **Push origin**.
3. Su GitHub → **Actions** aspetta la nuova compilazione e scarica il nuovo `Pocket.ipa`.
4. Installalo con Sideloadly **sopra** l'app esistente, con lo stesso Apple Account: i dati restano.

### Altre strade (meno pratiche)

- **Un Mac di qualcun altro** (amico, famiglia, scuola) per le Fasi A–C: con l'account gratuito però serve rifare ▶︎ ogni 7 giorni.
- **Un Mac noleggiato nel cloud**: a pagamento, e senza collegamento via cavo dell'iPhone.
- **AltStore** al posto di Sideloadly: funziona in modo simile.

## Fase D — Aggiornamenti futuri

### D1. Dal codice modificato all'app aggiornata

1. Modifica il codice (o sostituisci i file che ti mando io).
2. Prova nel simulatore: `⌘R`. Esegui i test: `⌘U`.
3. Collega l'iPhone, selezionalo e premi ▶︎: l'app viene **aggiornata** mantenendo tutti i dati, purché il **Bundle Identifier non cambi**.
4. Con il programma a pagamento e un IPA: rifai *Product → Archive → Distribute App* e installa il nuovo IPA sopra quello vecchio.

### D2. Numero di versione

Target **Pocket → General → Identity**: aumenta **Version** (es. 1.0 → 1.1) per i cambiamenti visibili e **Build** (1 → 2) a ogni installazione. Lo vedi in **Impostazioni → Informazioni**.

### D3. Regole per non perdere dati quando cambia il database

Con iCloud attivo lo schema dei dati può solo crescere. Quando aggiungiamo funzioni:
- ✅ si possono **aggiungere** nuove proprietà ai modelli (`Models/`) purché abbiano un **valore predefinito** (es. `var preferito: Bool = false`);
- ❌ non si devono rinominare né eliminare proprietà esistenti, né cambiarne il tipo;
- prima di ogni aggiornamento importante: **Impostazioni → Esporta backup completo (JSON)**.

Questo progetto è già scritto rispettando queste regole.

### D4. Tenere traccia delle versioni (consigliato)

Menu **Integrate → New Git Repository…** (in alcune versioni: *Source Control → New Git Repository*). Dopo ogni modifica che funziona: **Integrate → Commit…**. Così puoi sempre tornare a una versione precedente.

---

## Se qualcosa non funziona

### Errori di compilazione (la cosa più probabile al primo avvio)

1. Apri l'**Issue navigator** (`⌘5`): ci sono tutti gli errori rossi.
2. Seleziona gli errori (clic sul primo, `⇧`+clic sull'ultimo) → tasto destro → **Copy**.
3. Incollameli nella chat: li correggo e ti mando i file aggiornati.
4. Prima di riprovare: **Product → Clean Build Folder** (`⇧⌘K`), poi `⌘R`.

### Problemi frequenti

| Messaggio | Soluzione |
|---|---|
| *Signing for "Pocket" requires a development team* | Scegli il Team in Signing & Capabilities (A4) |
| *Failed to register bundle identifier* | Cambia il Bundle Identifier con uno più personale (A4) |
| *Personal development teams do not support the iCloud capability* | Con l'account gratuito rimuovi la capacità iCloud: nella scheda Signing & Capabilities premi la **×** accanto a *iCloud* |
| *Developer Mode disabled* | Attiva la Modalità sviluppatore (C2) |
| *Sviluppatore non autorizzato* / *Untrusted Developer* | Autorizza il profilo sull'iPhone (C3, punto 3) |
| *The device is locked* | Sblocca l'iPhone e riprova |
| L'app non si apre più dopo una settimana | Normale con l'account gratuito: ▶︎ di nuovo da Xcode (C5) |
| Il canvas delle anteprime dà errore | Prima fai funzionare `⌘R`; poi `⇧⌘K` e **Resume** (`⌥⌘P`). Le anteprime funzionano solo se il progetto compila |
| Manca l'iPhone 17 Pro Max | Crealo da Window → Devices and Simulators → Simulators → + |

---

## Come è fatto il progetto

```
Pocket/
├── .github/workflows/        Compilazione e test automatici sui Mac di GitHub (strada da Windows)
├── Pocket.xcodeproj          Progetto Xcode (con schema condiviso per Run e Test)
├── Config/
│   ├── Info.plist            Impostazioni aggiuntive (contenitore iCloud, notifiche remote)
│   └── Pocket.entitlements   Capacità dell'app (vuoto finché non attivi iCloud)
├── Pocket/
│   ├── App/                  Avvio, stato condiviso (conto e mese selezionati), tema
│   ├── Models/               Modelli SwiftData: Account, Movement, MovementCategory, Budget
│   ├── Engine/               Calcoli puri: saldo, mesi, budget, statistiche, importi
│   ├── Persistence/          Archivio dati, categorie predefinite, manutenzione
│   ├── Services/             Logica di business: movimenti, trasferimenti, conti,
│   │                         categorie, budget, backup, stato di iCloud
│   ├── DemoData/             Dati dimostrativi e ambiente per le anteprime
│   ├── DesignSystem/         Colori, componenti riutilizzabili, icone, selettori
│   ├── Features/             Schermate: Home e widget, Movimenti, Conti, Categorie,
│   │                         Budget, Statistiche e grafici, Impostazioni, navigazione
│   └── Resources/            Icona dell'app e colore principale
└── PocketTests/              Test automatici (Swift Testing)
```

Il gruppo `Pocket/` è una **cartella sincronizzata**: se aggiungi un file `.swift` nella cartella dal Finder, Xcode lo include automaticamente.

### Scelte su punti che la specifica lasciava aperti

| Punto | Scelta | Perché |
|---|---|---|
| Importi | Salvati in **centesimi interi**, solo in euro | Nessun errore di arrotondamento |
| Saldo iniziale | È il saldo **prima di qualsiasi movimento** registrato in Pocket | Coerente con l'esempio della specifica (1.000 + 500 − 200 = 1.300) |
| Saldo attuale | Comprende **tutti** i movimenti, anche quelli con data futura | Si aggiorna subito al salvataggio. Nei mesi passati la Home mostra il «saldo a fine mese» |
| Totale dei conti | **Non esiste da nessuna parte** | Ogni conto è un ambiente indipendente |
| Trasferimenti | Due operazioni collegate con tipologia propria | Cambiano i saldi ma non entrano in entrate, uscite, grafici e budget |
| Eliminare un conto con trasferimenti | L'operazione nell'altro conto resta | Il denaro è stato davvero spostato: il saldo dell'altro conto non cambia |
| Categorie predefinite | Modificabili (nome, icona, colore) ma **non eliminabili** | Evita eliminazioni accidentali; «Altro» c'è sempre |
| Eliminare una categoria personalizzata | I movimenti passano ad «Altro» / «Altre entrate» | Nessun movimento si perde |
| Budget | Per categoria **o per tutte le spese**; «Ripeti ogni mese» configurabile | Modificare un budget non altera i mesi precedenti |
| Avviso budget | Dall'**80%** arancione, oltre il 100% rosso | |
| Mese visualizzato | Condiviso tra Home, Statistiche e Budget; all'avvio è sempre il mese corrente | |
| Preferenze dei widget | Salvate sul dispositivo (non su iCloud) | Ogni dispositivo può avere la sua Home |
| Dati dimostrativi | Archivio separato, mai sincronizzato | Impossibile mescolarli ai dati reali |
| Modifiche simultanee su più dispositivi | Vale l'ultima modifica sincronizzata | Comportamento standard di CloudKit |
| Widget extra | «Spese giornaliere» e «Confronto con il mese scorso», nascosti all'inizio | Utili ma non indispensabili: la Home resta pulita |
| iOS minimo | iOS 18 | Necessario per SwiftData e Swift Charts moderni |
