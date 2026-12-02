import SwiftUI
import SwiftData

@main
struct PocketApp: App {
    @State private var store: DataStoreController
    @State private var appState: AppState
    @State private var layout: HomeLayoutStore
    @State private var sync: CloudSyncMonitor
    @State private var inflation: InflationStore

    init() {
        let store = DataStoreController()
        let sync = CloudSyncMonitor()
        // Dopo ogni importazione da iCloud si uniscono eventuali categorie duplicate.
        sync.onImportFinished = { [weak store] in store?.runMaintenance() }
        _store = State(initialValue: store)
        _appState = State(initialValue: AppState(mode: store.mode))
        _layout = State(initialValue: HomeLayoutStore())
        _sync = State(initialValue: sync)
        _inflation = State(initialValue: InflationStore(allowsNetwork: store.runtime == .standard))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(appState)
                .environment(layout)
                .environment(sync)
                .environment(inflation)
        }
    }
}
