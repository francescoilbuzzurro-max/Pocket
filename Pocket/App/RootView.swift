import SwiftUI
import SwiftData

/// Radice dell'interfaccia: collega l'archivio dati attivo (reale o dimostrativo).
struct RootView: View {
    @Environment(DataStoreController.self) private var store
    @Environment(AppState.self) private var appState
    @Environment(CloudSyncMonitor.self) private var sync
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        MainShellView()
            // Cambiando archivio (reale ↔ demo) l'interfaccia riparte da zero.
            .id(store.mode)
            .modelContainer(store.container)
            .environment(\.locale, .pocket)
            .tint(Theme.accent)
            .pocketAppearance()
            .onChange(of: store.mode) {
                appState.configure(for: store.mode)
            }
            .onChange(of: scenePhase) {
                switch scenePhase {
                case .active:
                    store.runMaintenance()
                    Task { await sync.refreshAccountStatus() }
                case .background:
                    // Salvataggio di sicurezza quando l'app va in background.
                    store.saveIfNeeded()
                default:
                    break
                }
            }
            .task {
                await sync.refreshAccountStatus()
            }
    }
}
