import SwiftUI
import SwiftData

/// Schermata Home: widget del conto selezionato.
struct HomeView: View {
    @Environment(AppState.self) private var appState
    @Query(sort: Account.standardSort) private var accounts: [Account]
    var onShowAllMovements: () -> Void = {}

    var body: some View {
        NavigationStack {
            if let account = appState.resolvedAccount(from: accounts) {
                HomeDashboard(account: account, accounts: accounts, onShowAllMovements: onShowAllMovements)
                    .id(account.id)
            } else {
                ContentUnavailableView("Nessun conto", systemImage: "creditcard", description: Text("Crea un conto dalla sezione Conti."))
            }
        }
    }
}

struct HomeDashboard: View {
    let account: Account
    let accounts: [Account]
    var onShowAllMovements: () -> Void

    @Environment(AppState.self) private var appState
    @Environment(HomeLayoutStore.self) private var layout
    @Query private var movements: [Movement]
    @Query private var budgets: [Budget]
    @Query private var transferLegs: [Movement]
    @Query(sort: MovementCategory.standardSort) private var categories: [MovementCategory]

    @State private var showsCustomization = false
    @State private var showsSettings = false

    init(account: Account, accounts: [Account], onShowAllMovements: @escaping () -> Void) {
        self.account = account
        self.accounts = accounts
        self.onShowAllMovements = onShowAllMovements
        let accountID: UUID? = account.id
        _movements = Query(
            filter: #Predicate<Movement> { $0.accountID == accountID },
            sort: [SortDescriptor(\Movement.date, order: .reverse), SortDescriptor(\Movement.createdAt, order: .reverse)]
        )
        _budgets = Query(filter: #Predicate<Budget> { $0.accountID == accountID })
        _transferLegs = Query(filter: #Predicate<Movement> { $0.transferGroupID != nil })
    }

    var body: some View {
        @Bindable var appState = appState
        let lookup = CategoryLookup(categories)
        let data = HomeData(
            account: account,
            movements: movements,
            budgets: budgets,
            categories: lookup,
            month: appState.selectedMonth,
            preferences: layout.preferences
        )
        let movementContext = MovementContext(categories: categories, accounts: accounts, transferLegs: transferLegs)

        ScrollView {
            VStack(spacing: Theme.Spacing.l) {
                MonthNavigator(month: $appState.selectedMonth)
                    .padding(.top, Theme.Spacing.xs)

                ForEach(layout.visibleKinds) { kind in
                    widget(kind, data: data, lookup: lookup, movementContext: movementContext)
                        .contextMenu {
                            Button {
                                withAnimation(.snappy) { layout.setVisible(kind, false) }
                            } label: {
                                Label("Nascondi widget", systemImage: "eye.slash")
                            }
                            Button {
                                showsCustomization = true
                            } label: {
                                Label("Personalizza Home", systemImage: "slider.horizontal.3")
                            }
                        }
                        .transition(.opacity.combined(with: .scale(scale: 0.97)))
                }

                if layout.visibleKinds.isEmpty {
                    EmptyCardMessage(text: "Tutti i widget sono nascosti.", systemImage: "eye.slash")
                }

                Button {
                    showsCustomization = true
                } label: {
                    Label("Personalizza Home", systemImage: "slider.horizontal.3")
                        .font(.subheadline.weight(.medium))
                        .padding(.horizontal, Theme.Spacing.l)
                        .padding(.vertical, 10)
                        .background(Theme.card, in: Capsule())
                }
                .buttonStyle(.pressable)
                .padding(.top, Theme.Spacing.xs)
            }
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.bottom, Theme.Spacing.xl)
            .animation(.snappy, value: layout.visibleKinds)
        }
        .background(Theme.background)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                AccountSwitcherMenu(accounts: accounts, selected: account)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showsSettings = true
                } label: {
                    Image(systemName: "gearshape")
                }
                .accessibilityLabel("Impostazioni")
            }
        }
        .sheet(isPresented: $showsCustomization) {
            NavigationStack {
                WidgetCustomizationView()
            }
            .pocketAppearance()
        }
        .sheet(isPresented: $showsSettings) {
            NavigationStack {
                SettingsView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Fine") { showsSettings = false }
                        }
                    }
            }
            .pocketAppearance()
        }
    }

    @ViewBuilder
    private func widget(_ kind: HomeWidgetKind, data: HomeData, lookup: CategoryLookup, movementContext: MovementContext) -> some View {
        switch kind {
        case .balance:
            BalanceWidget(
                accountName: account.name,
                iconName: account.iconName,
                colorHex: account.colorHex,
                data: data,
                showsSparkline: layout.preferences.showsBalanceSparkline
            )
        case .monthFlow:
            MonthFlowWidget(summary: data.summary, month: data.month)
        case .categories:
            CategorySpendingWidget(
                account: account,
                totals: data.categoryTotals,
                categories: lookup,
                month: data.month,
                maxRows: layout.preferences.categoryRows
            )
        case .budgets:
            BudgetsWidget(account: account, items: data.budgetItems)
        case .recent:
            RecentMovementsWidget(
                account: account,
                movements: data.recentMovements,
                context: movementContext,
                onShowAll: onShowAllMovements
            )
        case .dailySpending:
            DailySpendingWidget(days: data.daily, averageCents: data.averageDailyCents, month: data.month)
        case .comparison:
            MonthComparisonWidget(current: data.summary, previous: data.previousSummary, month: data.month)
        }
    }
}

#Preview("Home") {
    HomeView()
        .pocketPreview()
}
