import SwiftUI
import SwiftData

/// Contenitore principale: le quattro schermate e la barra di navigazione personalizzata.
/// Le schermate restano in memoria quando si cambia scheda, così ognuna conserva
/// la propria posizione di scorrimento e navigazione.
struct MainShellView: View {
    @Environment(AppState.self) private var appState
    @Environment(DataStoreController.self) private var store
    @Query(sort: Account.standardSort) private var accounts: [Account]
    @State private var tab: AppTab = .home

    var body: some View {
        @Bindable var appState = appState
        let accountIDs: [UUID] = accounts.map { $0.id }

        Group {
            if accounts.isEmpty {
                OnboardingView()
            } else {
                ZStack {
                    page(.home) { HomeView(onShowAllMovements: { tab = .movements }) }
                    page(.statistics) { StatisticsView() }
                    page(.movements) { MovementsView() }
                    page(.accounts) { AccountsView() }
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    PocketTabBar(
                        selection: $tab,
                        accounts: accounts,
                        selectedAccountID: appState.resolvedAccount(from: accounts)?.id,
                        isDemo: store.mode == .demo,
                        onAdd: { appState.presentComposer(.expense) },
                        onSelectAccount: { id in withAnimation(.snappy) { appState.selectAccount(id) } }
                    )
                }
            }
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .sheet(item: $appState.composer) { request in
            MovementEditorView(mode: .create(request.preset))
                .pocketAppearance()
        }
        .onAppear { appState.ensureValidSelection(in: accounts) }
        .onChange(of: accountIDs) { appState.ensureValidSelection(in: accounts) }
    }

    @ViewBuilder
    private func page<Content: View>(_ target: AppTab, @ViewBuilder content: () -> Content) -> some View {
        let isActive = tab == target
        content()
            .opacity(isActive ? 1 : 0)
            .allowsHitTesting(isActive)
            .accessibilityHidden(!isActive)
            .zIndex(isActive ? 1 : 0)
    }
}

#Preview("App") {
    MainShellView()
        .pocketPreview()
}
