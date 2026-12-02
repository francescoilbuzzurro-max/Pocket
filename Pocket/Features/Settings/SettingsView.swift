import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// Impostazioni: tema, widget, iCloud, backup e modalità dimostrativa.
struct SettingsView: View {
    @Environment(DataStoreController.self) private var store
    @Environment(CloudSyncMonitor.self) private var sync
    @Environment(InflationStore.self) private var inflation
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context
    @AppStorage(AppearancePreference.storageKey) private var appearance: AppearancePreference = .system

    @State private var exportDocument: ExportDocument?
    @State private var exportType: UTType = .json
    @State private var exportFilename = "Pocket"
    @State private var isExporting = false
    @State private var isImporting = false
    @State private var confirmsDemoSwitch = false
    @State private var confirmsDemoReset = false
    @State private var message: String?

    var body: some View {
        Form {
            if let warning = store.storeWarning {
                Section {
                    Label(warning, systemImage: "exclamationmark.triangle.fill")
                        .font(.subheadline)
                        .foregroundStyle(Theme.warning)
                }
            }

            Section("Aspetto") {
                Picker("Tema", selection: $appearance) {
                    ForEach(AppearancePreference.allCases) { option in
                        Text(option.title).tag(option)
                    }
                }
                .pickerStyle(.segmented)
            }

            Section("Personalizzazione") {
                NavigationLink {
                    WidgetCustomizationView()
                } label: {
                    Label("Widget della Home", systemImage: "square.grid.2x2")
                }
                NavigationLink {
                    CategoriesView()
                } label: {
                    Label("Categorie", systemImage: "tag")
                }
                NavigationLink {
                    RecurringRulesView()
                } label: {
                    Label("Movimenti ricorrenti", systemImage: "arrow.triangle.2.circlepath")
                }
            }

            inflationSection

            iCloudSection

            Section {
                Button {
                    export(json: true)
                } label: {
                    Label("Esporta backup completo (JSON)", systemImage: "square.and.arrow.up")
                }
                Button {
                    export(json: false)
                } label: {
                    Label("Esporta movimenti (CSV)", systemImage: "tablecells")
                }
                Button {
                    isImporting = true
                } label: {
                    Label("Importa backup JSON", systemImage: "square.and.arrow.down")
                }
            } header: {
                Text("Dati e backup")
            } footer: {
                Text("Il backup JSON contiene conti (anche depositi e prestiti), categorie, movimenti, budget e movimenti ricorrenti. L'importazione aggiunge o aggiorna i dati senza eliminare nulla. Il CSV si apre con Numbers o Excel.")
            }

            Section {
                Toggle("Modalità dimostrativa", isOn: Binding(
                    get: { store.mode == .demo },
                    set: { _ in confirmsDemoSwitch = true }
                ))
                if store.mode == .demo {
                    Button("Ripristina i dati dimostrativi", role: .destructive) {
                        confirmsDemoReset = true
                    }
                }
            } header: {
                Text("Modalità dimostrativa")
            } footer: {
                Text("I dati dimostrativi sono salvati in un archivio separato, non vengono mai sincronizzati con iCloud e non toccano i tuoi conti reali. Disattivando la modalità ritrovi i tuoi dati esattamente com'erano.")
            }

            Section("Informazioni") {
                LabeledContent("Versione", value: Self.versionString)
                LabeledContent("Archivio in uso", value: store.mode == .demo ? "Dimostrativo" : "Personale")
            }
        }
        .navigationTitle("Impostazioni")
        .fileExporter(isPresented: $isExporting, document: exportDocument, contentType: exportType, defaultFilename: exportFilename) { result in
            switch result {
            case .success: message = "File esportato correttamente."
            case .failure(let error): message = "Esportazione non riuscita: \(error.localizedDescription)"
            }
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.json]) { result in
            importBackup(result)
        }
        .confirmationDialog(
            store.mode == .demo ? "Tornare ai tuoi dati reali?" : "Attivare la modalità dimostrativa?",
            isPresented: $confirmsDemoSwitch,
            titleVisibility: .visible
        ) {
            Button(store.mode == .demo ? "Torna ai dati reali" : "Attiva modalità demo") {
                store.setDemoMode(store.mode != .demo)
                appState.configure(for: store.mode)
            }
        } message: {
            Text(store.mode == .demo
                 ? "I dati dimostrativi resteranno disponibili per la prossima volta."
                 : "L'app mostrerà conti e movimenti di prova. I tuoi dati reali restano al sicuro e separati.")
        }
        .confirmationDialog("Ripristinare i dati dimostrativi?", isPresented: $confirmsDemoReset, titleVisibility: .visible) {
            Button("Ripristina", role: .destructive) {
                do {
                    try store.resetDemoData()
                    message = "Dati dimostrativi ripristinati."
                } catch {
                    message = "Ripristino non riuscito: \(error.localizedDescription)"
                }
            }
        } message: {
            Text("Tutte le modifiche fatte ai dati di prova verranno annullate. I dati reali non vengono toccati.")
        }
        .alert("Pocket", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message ?? "")
        }
        .task {
            await sync.refreshAccountStatus()
        }
    }

    // MARK: Inflazione

    private var inflationSection: some View {
        Section {
            if let latest = inflation.index.latestMonth {
                LabeledContent("Ultimo dato disponibile", value: latest.title())
            }
            if let year = inflation.index.latestYearFactor {
                LabeledContent("Inflazione su 12 mesi", value: "\(Percent.change(fromFactor: year)) (×\(Percent.factor(year, digits: 3)))")
            }
            if let updated = inflation.lastUpdated {
                LabeledContent("Aggiornato", value: updated.formatted(.relative(presentation: .named).locale(.pocket)))
            }
            Button {
                Task { await inflation.refresh() }
            } label: {
                HStack {
                    Label("Aggiorna ora", systemImage: "arrow.clockwise")
                    if inflation.isLoading {
                        Spacer()
                        ProgressView()
                    }
                }
            }
            .disabled(inflation.isLoading)
            if let error = inflation.lastError {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(Theme.warning)
            }
            Link(destination: InflationStore.sourceWebsite) {
                Label("Fonte ufficiale: BCE Data Portal", systemImage: "safari")
            }
        } header: {
            Text("Inflazione")
        } footer: {
            Text("Indice armonizzato dei prezzi al consumo (HICP) per l'Italia, pubblicato da Eurostat e dalla Banca Centrale Europea. Pocket lo aggiorna da solo; senza connessione usa l'ultimo dato salvato.")
        }
    }

    // MARK: iCloud

    private var iCloudSection: some View {
        Section {
            LabeledContent("Stato") {
                Label(syncStatus.text, systemImage: syncStatus.icon)
                    .foregroundStyle(syncStatus.color)
                    .multilineTextAlignment(.trailing)
            }
            if sync.isSyncing {
                HStack {
                    ProgressView()
                    Text("Sincronizzazione in corso…")
                        .foregroundStyle(.secondary)
                }
            }
            if let date = sync.lastSyncDate {
                LabeledContent("Ultima sincronizzazione", value: date.formatted(.relative(presentation: .named).locale(.pocket)))
            }
            if let error = sync.lastErrorMessage {
                Label(error, systemImage: "exclamationmark.icloud")
                    .font(.footnote)
                    .foregroundStyle(Theme.warning)
            }
        } header: {
            Text("iCloud")
        } footer: {
            Text(iCloudFooter)
        }
    }

    private var syncStatus: (text: String, icon: String, color: Color) {
        if store.mode == .demo {
            return ("Disattivata in modalità demo", "icloud.slash", Color.secondary)
        }
        if !store.isCloudSyncEnabled {
            return ("Non disponibile", "icloud.slash", Theme.warning)
        }
        if sync.lastSyncDate != nil {
            return ("Attiva", "checkmark.icloud.fill", Theme.income)
        }
        switch sync.accountState {
        case .available: return ("Attiva", "checkmark.icloud.fill", Theme.income)
        case .noAccount: return ("Nessun account iCloud", "person.crop.circle.badge.exclamationmark", Theme.warning)
        case .restricted: return ("Limitata", "lock.icloud", Theme.warning)
        case .temporarilyUnavailable: return ("Temporaneamente non disponibile", "icloud.slash", Theme.warning)
        case .notConfigured: return ("Solo su questo iPhone", "iphone", Color.secondary)
        case .error: return ("Errore", "exclamationmark.icloud", Theme.warning)
        case .unknown: return ("In verifica…", "icloud", Color.secondary)
        }
    }

    private var iCloudFooter: String {
        if store.mode == .demo {
            return "I dati dimostrativi non vengono mai sincronizzati."
        }
        switch sync.accountState {
        case .noAccount:
            return "Accedi a iCloud nelle Impostazioni di iOS per sincronizzare i dati tra i tuoi dispositivi. Nel frattempo tutto viene salvato sull'iPhone."
        case .notConfigured where sync.lastSyncDate == nil:
            return "In questa versione dell'app la capacità iCloud non è configurata: i dati sono salvati solo sull'iPhone. Usa il backup JSON per conservarli, oppure segui la guida (sezione iCloud) per attivare la sincronizzazione."
        default:
            return "I dati vengono salvati subito sull'iPhone e sincronizzati con il tuo account iCloud quando è disponibile una connessione. Non serve alcun account Pocket."
        }
    }

    // MARK: Azioni

    private func export(json: Bool) {
        do {
            let data = try (json ? BackupService.jsonData(from: context) : BackupService.csvData(from: context))
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "yyyy-MM-dd"
            let dateStamp = formatter.string(from: Date())
            let prefix = store.mode == .demo ? "Pocket-DEMO" : "Pocket"
            exportFilename = json ? "\(prefix)-backup-\(dateStamp)" : "\(prefix)-movimenti-\(dateStamp)"
            exportType = json ? .json : .commaSeparatedText
            exportDocument = ExportDocument(data: data)
            isExporting = true
        } catch {
            message = "Esportazione non riuscita: \(error.localizedDescription)"
        }
    }

    private func importBackup(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            let accessing = url.startAccessingSecurityScopedResource()
            defer { if accessing { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                let summary = try BackupService.importBackup(data, into: context)
                DataMaintenance.prepare(context)
                message = "Importazione completata: \(summary.inserted) elementi aggiunti, \(summary.updated) aggiornati."
            } catch {
                message = error.localizedDescription
            }
        case .failure(let error):
            message = "Impossibile aprire il file: \(error.localizedDescription)"
        }
    }

    private static var versionString: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}

#Preview("Impostazioni") {
    NavigationStack {
        SettingsView()
    }
    .pocketPreview()
}
