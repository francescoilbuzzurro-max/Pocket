import Foundation
import SwiftData
import Observation

/// Gestisce l'archivio dei dati (SwiftData) e il passaggio tra dati reali e dimostrativi.
///
/// - Archivio personale: `Pocket.store`, sincronizzato con iCloud quando l'app è
///   firmata con la capacità iCloud/CloudKit (vedi GUIDA.md). Senza quella capacità
///   funziona comunque, solo in locale.
/// - Archivio dimostrativo: `PocketDemo.store`, un file separato che NON viene mai
///   sincronizzato con iCloud. I dati di prova non possono quindi finire nei conti reali.
@MainActor
@Observable
final class DataStoreController {
    enum Mode: String, Sendable {
        case personal
        case demo
    }

    /// Contesto di esecuzione: test automatici e anteprime usano archivi in memoria.
    enum Runtime: Sendable {
        case standard
        case testing
        case preview

        static func detect() -> Runtime {
            let environment = ProcessInfo.processInfo.environment
            if environment["XCTestConfigurationFilePath"] != nil || environment["XCTestBundlePath"] != nil {
                return .testing
            }
            if environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1" {
                return .preview
            }
            return .standard
        }
    }

    /// Il modello `RecurringRule` e i nuovi campi della versione 1.1 hanno valori
    /// predefiniti: l'archivio esistente viene aggiornato automaticamente (migrazione
    /// leggera di SwiftData) senza perdere dati.
    static let schema = Schema([Account.self, Movement.self, MovementCategory.self, Budget.self, RecurringRule.self])
    static let demoModeKey = "pocket.demoMode"

    private(set) var mode: Mode
    private(set) var container: ModelContainer
    /// Messaggio da mostrare all'utente se l'archivio non è stato aperto nel modo previsto.
    private(set) var storeWarning: String?
    /// Vero se l'archivio è stato aperto con la sincronizzazione iCloud abilitata
    /// (diventa effettiva solo se l'app è firmata con la capacità iCloud).
    private(set) var isCloudSyncEnabled: Bool
    let runtime: Runtime

    init(runtime: Runtime = .detect()) {
        self.runtime = runtime
        let initialMode: Mode
        switch runtime {
        case .standard:
            initialMode = UserDefaults.standard.bool(forKey: Self.demoModeKey) ? .demo : .personal
        case .testing:
            initialMode = .personal
        case .preview:
            initialMode = .demo
        }
        let build = Self.buildContainer(for: initialMode, runtime: runtime)
        self.mode = initialMode
        self.container = build.container
        self.storeWarning = build.warning
        self.isCloudSyncEnabled = build.isCloudSyncEnabled
        prepareStore()
    }

    // MARK: Modalità dimostrativa

    func setDemoMode(_ enabled: Bool) {
        let newMode: Mode = enabled ? .demo : .personal
        guard newMode != mode else { return }
        try? container.mainContext.save()
        let build = Self.buildContainer(for: newMode, runtime: runtime)
        container = build.container
        storeWarning = build.warning
        isCloudSyncEnabled = build.isCloudSyncEnabled
        mode = newMode
        if runtime == .standard {
            UserDefaults.standard.set(enabled, forKey: Self.demoModeKey)
        }
        prepareStore()
    }

    /// Cancella e ricrea i dati dimostrativi. Non fa nulla se non si è in modalità demo.
    func resetDemoData() throws {
        guard mode == .demo else { return }
        let context = container.mainContext
        try DataMaintenance.deleteAllData(in: context)
        try DemoSeeder.seed(into: context)
        runAutomations()
    }

    // MARK: Manutenzione

    func runMaintenance() {
        DataMaintenance.prepare(container.mainContext)
        runAutomations()
    }

    /// Registra i movimenti ricorrenti, gli interessi e le rate arrivati a scadenza.
    /// Nei test automatici non viene eseguito da solo (i test lo chiamano esplicitamente).
    func runAutomations(now: Date = Date()) {
        guard runtime != .testing else { return }
        AutomationService.run(in: container.mainContext, now: now)
    }

    func saveIfNeeded() {
        let context = container.mainContext
        if context.hasChanges { try? context.save() }
    }

    private func prepareStore() {
        let context = container.mainContext
        DataMaintenance.prepare(context)
        if mode == .demo {
            let count = (try? context.fetchCount(FetchDescriptor<Account>())) ?? 0
            if count == 0 { try? DemoSeeder.seed(into: context) }
        }
        runAutomations()
    }

    // MARK: Creazione dei contenitori

    private struct Build {
        let container: ModelContainer
        let warning: String?
        let isCloudSyncEnabled: Bool
    }

    private static func buildContainer(for mode: Mode, runtime: Runtime) -> Build {
        guard runtime == .standard else {
            return Build(container: makeInMemoryContainer(), warning: nil, isCloudSyncEnabled: false)
        }

        switch mode {
        case .personal:
            let url = storeURL(fileName: "Pocket.store")
            do {
                // `.automatic`: usa CloudKit se l'app ha la capacità iCloud, altrimenti resta locale.
                let configuration = ModelConfiguration("Pocket", schema: schema, url: url, cloudKitDatabase: .automatic)
                let container = try ModelContainer(for: schema, configurations: [configuration])
                return Build(container: container, warning: nil, isCloudSyncEnabled: true)
            } catch {
                let cloudError = error
                do {
                    let configuration = ModelConfiguration("Pocket", schema: schema, url: url, cloudKitDatabase: .none)
                    let container = try ModelContainer(for: schema, configurations: [configuration])
                    return Build(
                        container: container,
                        warning: "La sincronizzazione iCloud non è disponibile (\(cloudError.localizedDescription)). I dati vengono salvati solo su questo iPhone.",
                        isCloudSyncEnabled: false
                    )
                } catch {
                    return Build(
                        container: makeInMemoryContainer(),
                        warning: "Impossibile aprire l'archivio dei dati (\(error.localizedDescription)). Le modifiche di questa sessione non verranno salvate. Non eliminare l'app: aggiornala per recuperare i dati.",
                        isCloudSyncEnabled: false
                    )
                }
            }

        case .demo:
            let url = storeURL(fileName: "PocketDemo.store")
            do {
                // L'archivio dimostrativo non viene MAI sincronizzato con iCloud.
                let configuration = ModelConfiguration("PocketDemo", schema: schema, url: url, cloudKitDatabase: .none)
                let container = try ModelContainer(for: schema, configurations: [configuration])
                return Build(container: container, warning: nil, isCloudSyncEnabled: false)
            } catch {
                return Build(
                    container: makeInMemoryContainer(),
                    warning: "Archivio dimostrativo non disponibile: viene usato un archivio temporaneo.",
                    isCloudSyncEnabled: false
                )
            }
        }
    }

    /// Archivio in memoria, usato da test automatici e anteprime.
    static func makeInMemoryContainer() -> ModelContainer {
        let configuration = ModelConfiguration(
            UUID().uuidString,
            schema: schema,
            isStoredInMemoryOnly: true,
            cloudKitDatabase: .none
        )
        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Impossibile creare l'archivio in memoria: \(error)")
        }
    }

    static func storeURL(fileName: String) -> URL {
        let directory = URL.applicationSupportDirectory.appending(path: "Pocket", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appending(path: fileName, directoryHint: .notDirectory)
    }
}
