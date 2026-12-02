import SwiftUI
import SwiftData

/// Ambiente per le SwiftUI Preview: archivio in memoria con i dati dimostrativi.
/// Non tocca mai i dati reali né quelli dimostrativi salvati sul dispositivo.
@MainActor
enum PreviewSupport {
    static let store = DataStoreController(runtime: .preview)
    static let appState: AppState = {
        let state = AppState(mode: .demo, defaults: nil)
        state.selectAccount(DemoDataGenerator.checkingID)
        return state
    }()
    static let layout: HomeLayoutStore = {
        let layout = HomeLayoutStore(defaults: nil)
        layout.setVisible(.dailySpending, true)
        layout.setVisible(.comparison, true)
        return layout
    }()
    static let sync = CloudSyncMonitor()
    static let inflation = InflationStore(defaults: nil, allowsNetwork: false)

    static var context: ModelContext { store.container.mainContext }

    /// Conto dimostrativo (conto corrente).
    static func sampleAccount() -> Account {
        let target = DemoDataGenerator.checkingID
        let descriptor = FetchDescriptor<Account>(predicate: #Predicate<Account> { $0.id == target })
        return (try? context.fetch(descriptor).first) ?? Account(name: "Conto di esempio")
    }

    /// Un movimento dimostrativo recente.
    static func sampleMovement() -> Movement {
        var descriptor = FetchDescriptor<Movement>(sortBy: [SortDescriptor(\Movement.date, order: .reverse)])
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor).first)
            ?? Movement(kind: .expense, amountCents: 12_50, accountID: nil, categoryID: DefaultCategories.food, date: Date(), title: "Pranzo")
    }
}

extension View {
    /// Applica alle anteprime tutto l'ambiente necessario all'app.
    @MainActor
    func pocketPreview() -> some View {
        modelContainer(PreviewSupport.store.container)
            .environment(PreviewSupport.store)
            .environment(PreviewSupport.appState)
            .environment(PreviewSupport.layout)
            .environment(PreviewSupport.sync)
            .environment(PreviewSupport.inflation)
            .environment(\.locale, .pocket)
            .tint(Theme.accent)
    }
}

#Preview("Widget · Saldo") {
    let account = PreviewSupport.sampleAccount()
    let movements = (try? PreviewSupport.context.fetch(FetchDescriptor<Movement>(sortBy: [SortDescriptor(\Movement.date, order: .reverse)]))) ?? []
    let own = movements.filter { $0.accountID == account.id }
    let data = HomeData(
        account: account,
        movements: own,
        budgets: [],
        categories: CategoryLookup([]),
        month: .current,
        preferences: HomePreferences()
    )
    return ScrollView {
        VStack(spacing: 16) {
            BalanceWidget(accountName: account.name, iconName: account.iconName, colorHex: account.colorHex, data: data, showsSparkline: true)
            MonthFlowWidget(summary: data.summary, month: data.month)
            DailySpendingWidget(days: data.daily, averageCents: data.averageDailyCents, month: data.month)
            MonthComparisonWidget(current: data.summary, previous: data.previousSummary, month: data.month)
        }
        .padding()
    }
    .background(Theme.background)
    .pocketPreview()
}

#Preview("Grafico · Saldo storico") {
    let points = (0..<8).map { offset -> BalancePoint in
        let month = MonthKey.current.adding(months: offset - 7)
        let values = [1_000_00, 2_000_00, 1_500_00, 900_00, 1_250_00, 1_480_00, 1_300_00, 1_720_00]
        return BalancePoint(month: month, balanceCents: values[offset], date: month.startDate())
    }
    return PocketCard {
        BalanceHistoryChart(points: points)
    }
    .padding()
    .background(Theme.background)
    .pocketPreview()
}

#Preview("Riga budget") {
    let budget = Budget(accountID: nil, categoryID: DefaultCategories.food, limitCents: 150_00, startMonth: .current)
    let items = [
        BudgetItem(budget: budget, title: "Cibo e bevande", iconName: "fork.knife", colorHex: "#F59E0B", status: BudgetStatus(limitCents: 150_00, spentCents: 62_00), isOverall: false),
        BudgetItem(budget: budget, title: "Trasporti", iconName: "car.fill", colorHex: "#3B82F6", status: BudgetStatus(limitCents: 80_00, spentCents: 71_00), isOverall: false),
        BudgetItem(budget: budget, title: "Intrattenimento", iconName: "gamecontroller.fill", colorHex: "#8B5CF6", status: BudgetStatus(limitCents: 100_00, spentCents: 126_00), isOverall: false),
    ]
    return PocketCard {
        ForEach(items, id: \.title) { item in
            BudgetProgressRow(item: item)
        }
    }
    .padding()
    .background(Theme.background)
    .pocketPreview()
}
