import Foundation

/// Dati di un budget necessari ai calcoli (il modello `Budget` è conforme).
protocol BudgetRecord {
    var categoryID: UUID? { get }
    var limitCents: Int { get }
    var startMonthRaw: Int { get }
    var endMonthRaw: Int? { get }
    var repeatsMonthly: Bool { get }
}

extension BudgetRecord {
    /// Indica se il budget è attivo nel mese indicato.
    func applies(to month: MonthKey) -> Bool {
        let value = month.rawValue
        guard value >= startMonthRaw else { return false }
        guard repeatsMonthly else { return value == startMonthRaw }
        if let endMonthRaw { return value <= endMonthRaw }
        return true
    }

    /// Ultimo mese di validità (nil = nessuna scadenza).
    var lastMonthRaw: Int? {
        repeatsMonthly ? endMonthRaw : startMonthRaw
    }

    /// Vero se due budget hanno almeno un mese di validità in comune.
    func overlaps(startMonthRaw otherStart: Int, lastMonthRaw otherLast: Int?) -> Bool {
        let selfLast = lastMonthRaw ?? Int.max
        let otherEnd = otherLast ?? Int.max
        return startMonthRaw <= otherEnd && otherStart <= selfLast
    }
}

enum BudgetLevel: Equatable, Sendable {
    /// Sotto la soglia di avviso.
    case normal
    /// Vicino al limite (dall'80%).
    case warning
    /// Limite superato.
    case exceeded
}

/// Stato di un budget in un mese.
struct BudgetStatus: Equatable, Sendable {
    /// Dall'80% del limite il budget mostra un avviso.
    static let warningThreshold = 0.8

    let limitCents: Int
    let spentCents: Int

    /// Negativo se il limite è stato superato.
    var remainingCents: Int { limitCents - spentCents }
    var overspentCents: Int { max(0, spentCents - limitCents) }

    /// Quota spesa (può superare 1).
    var progress: Double {
        guard limitCents > 0 else { return spentCents > 0 ? 1 : 0 }
        return Double(spentCents) / Double(limitCents)
    }

    var level: BudgetLevel {
        if spentCents > limitCents { return .exceeded }
        if progress >= Self.warningThreshold { return .warning }
        return .normal
    }
}

enum BudgetEngine {
    /// Uscite del mese che rientrano nel budget: della categoria indicata,
    /// oppure tutte le uscite se `categoryID` è nil. Entrate e trasferimenti sono esclusi.
    static func spentCents<S: Sequence>(
        categoryID: UUID?,
        movements: S,
        month: MonthKey,
        calendar: Calendar = .pocket
    ) -> Int where S.Element: MovementRecord {
        let range = month.dateRange(calendar: calendar)
        var total = 0
        for movement in movements where movement.kind == .expense && range.contains(movement.date) {
            if let categoryID, movement.categoryID != categoryID { continue }
            total += movement.amountCents
        }
        return total
    }

    static func status<B: BudgetRecord, S: Sequence>(
        of budget: B,
        movements: S,
        month: MonthKey,
        calendar: Calendar = .pocket
    ) -> BudgetStatus where S.Element: MovementRecord {
        BudgetStatus(
            limitCents: budget.limitCents,
            spentCents: spentCents(categoryID: budget.categoryID, movements: movements, month: month, calendar: calendar)
        )
    }
}
