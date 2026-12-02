import Foundation

// MARK: - Dati della Home

/// Tutti i valori mostrati dai widget della Home, calcolati dai movimenti di UN conto.
/// Viene ricalcolato a ogni modifica: saldo, grafici e budget sono sempre aggiornati.
struct HomeData {
    let month: MonthKey
    let isCurrentMonth: Bool
    let currentBalanceCents: Int
    let monthEndBalanceCents: Int
    let summary: PeriodSummary
    let previousSummary: PeriodSummary
    let categoryTotals: [CategoryTotal]
    let budgetItems: [BudgetItem]
    let recentMovements: [Movement]
    let daily: [DayTotal]
    let averageDailyCents: Int
    let sparkline: [BalancePoint]
    /// Previsione del mese in corso (sempre il mese corrente, anche se se ne guarda un altro).
    let forecast: MonthForecast
    let spendingRule: SpendingRuleSummary
    let realValue: RealValueData

    init(
        account: Account,
        movements: [Movement],
        budgets: [Budget],
        categories: CategoryLookup,
        month: MonthKey,
        preferences: HomePreferences,
        accounts: [Account] = [],
        rules: [RecurringRule] = [],
        priceIndex: PriceIndex = PriceIndex(values: [:]),
        now: Date = Date()
    ) {
        self.month = month
        isCurrentMonth = month == MonthKey(date: now)
        currentBalanceCents = FinanceEngine.balance(initialCents: account.initialBalanceCents, movements: movements)
        monthEndBalanceCents = FinanceEngine.closingBalance(initialCents: account.initialBalanceCents, movements: movements, month: month)
        summary = FinanceEngine.summary(movements: movements, month: month)
        previousSummary = FinanceEngine.summary(movements: movements, month: month.previous)
        categoryTotals = FinanceEngine.totalsByCategory(movements: movements, kind: .expense, in: month.dateRange())
        budgetItems = BudgetItem.items(budgets: budgets, movements: movements, categories: categories, month: month)
        // I movimenti arrivano già ordinati dal più recente.
        recentMovements = Array(movements.prefix(max(1, preferences.recentCount)))
        daily = FinanceEngine.dailyTotals(movements: movements, kind: .expense, month: month)
        averageDailyCents = FinanceEngine.averageDailyExpense(movements: movements, month: month, now: now)

        let first = FinanceEngine.firstMonth(movements: movements, accountCreatedAt: account.createdAt)
        let sparkStart = max(first, month.adding(months: -5))
        sparkline = FinanceEngine.monthEndBalances(initialCents: account.initialBalanceCents, movements: movements, from: sparkStart, through: month)

        forecast = ForecastEngine.forecast(
            initialCents: account.initialBalanceCents,
            movements: movements,
            automatic: ScheduledItems.make(for: account, accounts: accounts, rules: rules, movements: movements, categories: categories, now: now),
            accountCreatedAt: account.createdAt,
            now: now
        )
        spendingRule = SpendingRuleEngine.summary(movements: movements, month: month) { categoryID in
            categories[categoryID]?.spendingGroup ?? .want
        }
        realValue = RealValueData(
            account: account,
            movements: movements,
            firstMonth: first,
            month: month,
            index: priceIndex,
            currentBalanceCents: isCurrentMonth ? currentBalanceCents : monthEndBalanceCents
        )
    }
}

// MARK: - Valore reale

/// Valore reale del saldo: quanto vale in potere d'acquisto, tenendo conto dei prezzi.
struct RealValueData {
    /// Mese di riferimento: il saldo reale è espresso in euro di questo mese.
    let base: MonthKey
    let nominal: [BalancePoint]
    let real: [BalancePoint]
    /// Crescita dei prezzi dal mese base al mese mostrato (1,03 = +3%).
    let priceFactor: Double?
    /// Inflazione degli ultimi 12 mesi disponibili.
    let yearFactor: Double?
    /// Ultimo mese con dati ufficiali.
    let latestIndexMonth: MonthKey?
    let balanceCents: Int
    let realBalanceCents: Int?

    var hasData: Bool { priceFactor != nil }

    /// Valore del saldo tra un anno, se resta fermo e i prezzi crescono come negli ultimi 12 mesi.
    var nextYearValueCents: Int? {
        guard let yearFactor, yearFactor > 0 else { return nil }
        return Int((Double(balanceCents) / yearFactor).rounded())
    }

    init(account: Account, movements: [Movement], firstMonth: MonthKey, month: MonthKey, index: PriceIndex, currentBalanceCents: Int) {
        // Ultimi 12 mesi, senza andare prima dell'apertura del conto.
        let start = max(firstMonth, month.adding(months: -11))
        base = start
        nominal = FinanceEngine.monthEndBalances(initialCents: account.initialBalanceCents, movements: movements, from: start, through: month)
        real = index.realBalances(nominal, base: start)
        priceFactor = index.factor(from: start, to: month)
        yearFactor = index.latestYearFactor
        latestIndexMonth = index.latestMonth
        balanceCents = currentBalanceCents
        realBalanceCents = index.realValue(currentBalanceCents, at: month, base: start)
    }
}

// MARK: - Scadenze automatiche

/// Scadenze automatiche del mese in corso che riguardano un conto:
/// movimenti ricorrenti, rate dei prestiti e interessi del conto deposito.
enum ScheduledItems {
    static func make(
        for account: Account,
        accounts: [Account],
        rules: [RecurringRule],
        movements: [Movement],
        categories: CategoryLookup,
        now: Date,
        calendar: Calendar = .pocket
    ) -> [ScheduledAmount] {
        let month = MonthKey(date: now, calendar: calendar)
        var items: [ScheduledAmount] = []

        for rule in rules {
            guard let date = RecurrenceEngine.pendingDate(rule.schedule, in: month, now: now, calendar: calendar) else { continue }
            let signed: Int
            if rule.accountID == account.id {
                signed = rule.amountCents * rule.kind.sign
            } else if rule.kind == .transfer && rule.toAccountID == account.id {
                signed = rule.amountCents
            } else {
                continue
            }
            let title = rule.title.isEmpty ? (rule.kind == .transfer ? "Trasferimento" : categories.name(for: rule.categoryID)) : rule.title
            items.append(ScheduledAmount(id: "regola-\(rule.id.uuidString)", title: title, signedCents: signed, date: date))
        }

        for loan in accounts where loan.kind == .loan {
            let terms = loan.loanTerms
            guard terms.isValid, loan.loanInstallmentsDone < terms.months else { continue }
            let number = loan.loanInstallmentsDone + 1
            let due = LoanEngine.dueDate(of: number, startDate: loan.loanStartDate, paymentDay: loan.loanPaymentDay, calendar: calendar)
            guard MonthKey(date: due, calendar: calendar) == month, !RecurrenceEngine.isDue(due, now: now, calendar: calendar) else { continue }
            let installment = LoanEngine.schedule(terms)[number - 1]
            let title = "Rata \(number)/\(terms.months) · \(loan.name)"
            if loan.loanPaymentAccountID == account.id {
                items.append(ScheduledAmount(id: "rata-\(loan.id.uuidString)", title: title, signedCents: -installment.paymentCents, date: due))
            } else if loan.id == account.id {
                items.append(ScheduledAmount(id: "rata-\(loan.id.uuidString)", title: title, signedCents: installment.principalCents, date: due))
            }
        }

        if account.kind == .deposit, account.depositRateBasisPoints > 0 {
            let terms = account.depositTerms
            let period = DepositEngine.nextPeriod(creditedThroughRaw: account.depositCreditedThroughRaw, startDate: account.depositStartDate, terms: terms, calendar: calendar)
            if period.last == month {
                let estimate = DepositEngine.interest(
                    terms: terms,
                    initialCents: account.initialBalanceCents,
                    movements: movements,
                    period: period,
                    accrualStart: account.depositStartDate,
                    estimateAfter: now,
                    calendar: calendar
                )
                if estimate.netCents > 0 {
                    items.append(ScheduledAmount(id: "interessi-\(account.id.uuidString)", title: "Interessi (stima)", signedCents: estimate.netCents, date: period.creditDate(calendar: calendar)))
                }
            }
        }
        return items.sorted { $0.date < $1.date }
    }
}
