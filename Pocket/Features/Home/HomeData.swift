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

    init(
        account: Account,
        movements: [Movement],
        budgets: [Budget],
        categories: CategoryLookup,
        month: MonthKey,
        preferences: HomePreferences,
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
    }
}
