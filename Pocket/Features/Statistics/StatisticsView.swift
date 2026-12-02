import SwiftUI
import SwiftData

/// Periodo delle statistiche.
enum StatsPeriod: String, CaseIterable, Identifiable {
    case month
    case sixMonths
    case year
    case all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .month: "Mese"
        case .sixMonths: "6 mesi"
        case .year: "12 mesi"
        case .all: "Tutto"
        }
    }
}

/// Scheda "Statistiche" del conto selezionato.
struct StatisticsView: View {
    @Environment(AppState.self) private var appState
    @Query(sort: Account.standardSort) private var accounts: [Account]

    var body: some View {
        NavigationStack {
            if let account = appState.resolvedAccount(from: accounts) {
                StatisticsScreen(account: account, showsAccountSwitcher: true, accounts: accounts)
                    .id(account.id)
            } else {
                ContentUnavailableView("Nessun conto", systemImage: "chart.bar")
            }
        }
    }
}

struct StatisticsScreen: View {
    let account: Account
    var showsAccountSwitcher = false
    var accounts: [Account] = []

    @Environment(AppState.self) private var appState
    @Environment(InflationStore.self) private var inflation
    @Query private var movements: [Movement]
    @Query(sort: MovementCategory.standardSort) private var categories: [MovementCategory]
    @State private var period: StatsPeriod = .month

    init(account: Account, showsAccountSwitcher: Bool = false, accounts: [Account] = []) {
        self.account = account
        self.showsAccountSwitcher = showsAccountSwitcher
        self.accounts = accounts
        let accountID: UUID? = account.id
        _movements = Query(filter: #Predicate<Movement> { $0.accountID == accountID }, sort: [SortDescriptor(\Movement.date)])
    }

    var body: some View {
        @Bindable var appState = appState
        let stats = StatisticsData(account: account, movements: movements, categories: CategoryLookup(categories), period: period, anchor: appState.selectedMonth)

        ScrollView {
            VStack(spacing: Theme.Spacing.l) {
                Picker("Periodo", selection: $period.animation(.snappy)) {
                    ForEach(StatsPeriod.allCases) { period in
                        Text(period.title).tag(period)
                    }
                }
                .pickerStyle(.segmented)

                if period != .all {
                    MonthNavigator(month: $appState.selectedMonth)
                }

                Text(stats.rangeDescription)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                PocketCard {
                    CardHeader(title: "Andamento del saldo", systemImage: "chart.xyaxis.line") {
                        Text(period == .month ? "Ultimi 6 mesi" : stats.rangeShortDescription)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if stats.balancePoints.count > 1 {
                        BalanceHistoryChart(points: stats.balancePoints, tint: Color(hex: account.colorHex))
                    } else {
                        EmptyCardMessage(text: "Servono almeno due mesi di storico per disegnare l'andamento.", systemImage: "chart.xyaxis.line")
                    }
                }

                realValueCard(stats)

                summaryCard(stats)

                PocketCard {
                    CardHeader(title: "Distribuzione delle spese", systemImage: "chart.pie.fill")
                    if stats.slices.isEmpty {
                        EmptyCardMessage(text: "Nessuna uscita nel periodo.", systemImage: "chart.pie")
                    } else {
                        DonutWithLegend(slices: stats.slices, totalCents: stats.summary.expenseCents)
                    }
                }

                if period == .month {
                    PocketCard {
                        CardHeader(title: "Uscite giornaliere", systemImage: "chart.bar.fill")
                        if stats.summary.expenseCents == 0 {
                            EmptyCardMessage(text: "Nessuna uscita nel mese.", systemImage: "chart.bar")
                        } else {
                            DailyBarsChart(days: stats.daily, averageCents: stats.averageDailyCents)
                                .frame(height: 180)
                            HStack(spacing: Theme.Spacing.s) {
                                StatTile(title: "Media al giorno", value: Money.format(stats.averageDailyCents), systemImage: "divide")
                                if let peak = stats.peakDay {
                                    StatTile(title: "Giorno più costoso", value: "\(peak.date.pocketShortDay) · \(Money.format(peak.cents, fractionDigits: 0))", tint: Theme.expense, systemImage: "flame.fill")
                                }
                            }
                        }
                    }
                } else {
                    PocketCard {
                        CardHeader(title: "Entrate e uscite per mese", systemImage: "chart.bar.xaxis")
                        MonthlyFlowChart(months: stats.monthly)
                            .frame(height: 200)
                    }
                }

                PocketCard {
                    CardHeader(title: "Confronto tra categorie", systemImage: "list.number")
                    if stats.allSlices.isEmpty {
                        EmptyCardMessage(text: "Nessuna uscita nel periodo.", systemImage: "list.number")
                    } else {
                        CategoryComparisonChart(slices: stats.allSlices)
                        if let top = stats.allSlices.first {
                            Label {
                                Text("La categoria con più spese è **\(top.name)**, con il \(top.share.formatted(.percent.precision(.fractionLength(0)).locale(.pocket))) delle uscite.")
                            } icon: {
                                Image(systemName: "crown.fill").foregroundStyle(Theme.warning)
                            }
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.bottom, Theme.Spacing.xl)
        }
        .background(Theme.background)
        .navigationTitle("Statistiche")
        .toolbar {
            if showsAccountSwitcher {
                ToolbarItem(placement: .topBarLeading) {
                    AccountSwitcherMenu(accounts: accounts, selected: account)
                }
            }
        }
    }

    private func realValueCard(_ stats: StatisticsData) -> some View {
        let real = inflation.index.realBalances(stats.balancePoints)
        let base = stats.balancePoints.first?.month
        let last = stats.balancePoints.last
        let factor = base.flatMap { base in last.flatMap { inflation.index.factor(from: base, to: $0.month) } }

        return PocketCard {
            CardHeader(title: "Valore reale del saldo", systemImage: "cart.fill") {
                Text("Inflazione")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if real.count > 1, let base, let factor, let realLast = real.last {
                RealValueChart(nominal: stats.balancePoints, real: real, tint: Color(hex: account.colorHex))
                    .frame(height: 180)
                Text("In euro di \(base.title().lowercased()): da allora i prezzi sono cambiati di ×\(Percent.factor(factor, digits: 3)) (\(Percent.change(fromFactor: factor))). Saldo reale a fine periodo: **\(Money.format(realLast.balanceCents))**.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if let latest = inflation.index.latestMonth {
                    Text("Fonte: \(InflationStore.sourceName). Ultimo dato: \(latest.title().lowercased()).")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            } else {
                EmptyCardMessage(text: "Servono almeno due mesi di storico per confrontare saldo nominale e reale.", systemImage: "cart")
            }
        }
    }

    private func summaryCard(_ stats: StatisticsData) -> some View {
        PocketCard {
            CardHeader(title: "Riepilogo", systemImage: "sum")

            HStack(spacing: Theme.Spacing.s) {
                StatTile(title: "Entrate", value: Money.format(stats.summary.incomeCents), tint: Theme.income, systemImage: "arrow.down.left")
                StatTile(title: "Uscite", value: Money.format(stats.summary.expenseCents), tint: Theme.expense, systemImage: "arrow.up.right")
            }
            HStack(spacing: Theme.Spacing.s) {
                StatTile(
                    title: "Risparmio",
                    value: Money.format(stats.summary.netCents, signed: true),
                    tint: stats.summary.netCents >= 0 ? Theme.income : Theme.expense,
                    systemImage: "banknote"
                )
                StatTile(
                    title: "Tasso di risparmio",
                    value: stats.summary.savingsRate.map { $0.formatted(.percent.precision(.fractionLength(0)).locale(.pocket)) } ?? "—",
                    systemImage: "percent"
                )
            }

            Divider()

            // Il saldo effettivo è diverso dalla somma di entrate e uscite:
            // include il saldo di partenza e i trasferimenti.
            VStack(spacing: Theme.Spacing.s) {
                summaryLine("Saldo a inizio periodo", cents: stats.openingBalanceCents, style: .balance)
                summaryLine("Entrate − uscite", cents: stats.summary.netCents, style: .signed)
                if stats.summary.transferInCents != 0 || stats.summary.transferOutCents != 0 {
                    summaryLine("Trasferimenti netti", cents: stats.summary.transferInCents - stats.summary.transferOutCents, style: .signed)
                }
                summaryLine("Saldo a fine periodo", cents: stats.closingBalanceCents, style: .balance, emphasized: true)
            }

            if let top = stats.slices.first {
                Label("Categoria con più spese: \(top.name) (\(Money.format(top.cents)))", systemImage: "crown.fill")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func summaryLine(_ title: String, cents: Int, style: AmountText.Style, emphasized: Bool = false) -> some View {
        HStack {
            Text(title)
                .font(emphasized ? Font.subheadline.weight(.semibold) : Font.subheadline)
                .foregroundStyle(emphasized ? Color.primary : Color.secondary)
            Spacer()
            AmountText(cents: cents, style: style, font: emphasized ? Font.subheadline.weight(.bold) : Font.subheadline.weight(.medium))
        }
    }
}

/// Ciambella con legenda completa, usata nelle statistiche.
struct DonutWithLegend: View {
    let slices: [DonutSlice]
    let totalCents: Int
    @State private var selectedID: String?

    var body: some View {
        VStack(spacing: Theme.Spacing.l) {
            CategoryDonutChart(slices: slices, totalCents: totalCents, selectedID: $selectedID)
                .frame(height: 190)
            VStack(spacing: 10) {
                ForEach(slices) { slice in
                    HStack(spacing: Theme.Spacing.s) {
                        Circle().fill(slice.color).frame(width: 10, height: 10)
                        Text(slice.name)
                            .font(.subheadline.weight(selectedID == slice.id ? .bold : .regular))
                        Spacer()
                        Text(Money.format(slice.cents))
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                        Text(slice.share.formatted(.percent.precision(.fractionLength(0)).locale(.pocket)))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                            .frame(width: 42, alignment: .trailing)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        withAnimation(.snappy) { selectedID = selectedID == slice.id ? nil : slice.id }
                    }
                }
            }
        }
    }
}

/// Tutti i valori della schermata Statistiche, ricalcolati dai movimenti del conto.
struct StatisticsData {
    let firstMonth: MonthKey
    let lastMonth: MonthKey
    let summary: PeriodSummary
    let openingBalanceCents: Int
    let closingBalanceCents: Int
    let balancePoints: [BalancePoint]
    /// Al massimo 6 spicchi (le altre categorie sono raggruppate).
    let slices: [DonutSlice]
    /// Tutte le categorie, per il confronto.
    let allSlices: [DonutSlice]
    let daily: [DayTotal]
    let averageDailyCents: Int
    let monthly: [MonthlySummary]

    var peakDay: DayTotal? {
        guard let peak = daily.max(by: { $0.cents < $1.cents }), peak.cents > 0 else { return nil }
        return peak
    }

    var rangeDescription: String {
        if firstMonth == lastMonth { return "Dati di \(firstMonth.title())" }
        return "Dati da \(firstMonth.title()) a \(lastMonth.title())"
    }

    var rangeShortDescription: String {
        "\(firstMonth.shortTitle) \(firstMonth.year) – \(lastMonth.shortTitle) \(lastMonth.year)"
    }

    init(account: Account, movements: [Movement], categories: CategoryLookup, period: StatsPeriod, anchor: MonthKey, now: Date = Date()) {
        let accountStart = FinanceEngine.firstMonth(movements: movements, accountCreatedAt: account.createdAt)
        let latest = FinanceEngine.lastMonth(movements: movements, now: now)

        let first: MonthKey
        let last: MonthKey
        switch period {
        case .month:
            first = anchor
            last = anchor
        case .sixMonths:
            first = anchor.adding(months: -5)
            last = anchor
        case .year:
            first = anchor.adding(months: -11)
            last = anchor
        case .all:
            first = accountStart
            last = latest
        }
        firstMonth = first
        lastMonth = last

        let range = DateRange(months: first, through: last)
        summary = FinanceEngine.summary(movements: movements, in: range)
        openingBalanceCents = FinanceEngine.openingBalance(initialCents: account.initialBalanceCents, movements: movements, month: first)
        closingBalanceCents = FinanceEngine.closingBalance(initialCents: account.initialBalanceCents, movements: movements, month: last)

        // Il grafico del saldo mostra almeno 6 mesi, senza partire prima della creazione del conto.
        let chartStart = max(accountStart, min(first, last.adding(months: -5)))
        balancePoints = FinanceEngine.monthEndBalances(initialCents: account.initialBalanceCents, movements: movements, from: chartStart, through: last)

        let totals = FinanceEngine.totalsByCategory(movements: movements, kind: .expense, in: range)
        slices = DonutSlice.make(from: totals, categories: categories, maxSlices: 6)
        allSlices = DonutSlice.make(from: totals, categories: categories, maxSlices: max(1, totals.count))

        daily = FinanceEngine.dailyTotals(movements: movements, kind: .expense, month: anchor)
        averageDailyCents = FinanceEngine.averageDailyExpense(movements: movements, month: anchor, now: now)
        monthly = FinanceEngine.monthlySummaries(movements: movements, from: first, through: last)
    }
}

#Preview("Statistiche") {
    StatisticsView()
        .pocketPreview()
}
