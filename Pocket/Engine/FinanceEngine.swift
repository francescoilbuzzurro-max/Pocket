import Foundation

/// Dati minimi di un movimento necessari ai calcoli.
/// Il modello SwiftData `Movement` è conforme a questo protocollo: la logica di calcolo
/// resta così separata dalla persistenza ed è facile da testare.
protocol MovementRecord {
    var amountCents: Int { get }
    var kind: MovementKind { get }
    var date: Date { get }
    var categoryID: UUID? { get }
    /// Origine automatica ("" = inserito a mano).
    var autoSourceRaw: String { get }
    /// Regola ricorrente che ha generato il movimento.
    var recurringRuleID: UUID? { get }
}

extension MovementRecord {
    /// Importo con segno: positivo se aumenta il saldo, negativo se lo diminuisce.
    var signedAmountCents: Int { amountCents * kind.sign }

    var autoSourceRaw: String { "" }
    var recurringRuleID: UUID? { nil }

    /// Spesa "variabile": inserita a mano e non legata a una regola ricorrente.
    var isVariableExpense: Bool {
        kind == .expense && autoSourceRaw.isEmpty && recurringRuleID == nil
    }

    var isDepositInterest: Bool { autoSourceRaw == AutoSource.depositInterest.rawValue }
}

/// Riepilogo di un periodo. I trasferimenti sono tenuti separati
/// e non rientrano mai nelle entrate o nelle uscite.
struct PeriodSummary: Equatable, Sendable {
    var incomeCents = 0
    var expenseCents = 0
    var transferInCents = 0
    var transferOutCents = 0
    var movementCount = 0

    /// Entrate − uscite (risparmio del periodo). Esclude i trasferimenti.
    var netCents: Int { incomeCents - expenseCents }

    /// Variazione effettiva del saldo nel periodo, trasferimenti inclusi.
    var balanceChangeCents: Int { netCents + transferInCents - transferOutCents }

    /// Quota delle entrate risparmiata (nil se non ci sono entrate).
    var savingsRate: Double? {
        guard incomeCents > 0 else { return nil }
        return Double(netCents) / Double(incomeCents)
    }

    mutating func add<M: MovementRecord>(_ movement: M) {
        movementCount += 1
        switch movement.kind {
        case .income: incomeCents += movement.amountCents
        case .expense: expenseCents += movement.amountCents
        case .transferIn: transferInCents += movement.amountCents
        case .transferOut: transferOutCents += movement.amountCents
        }
    }
}

/// Saldo effettivo del conto alla fine di un mese.
struct BalancePoint: Identifiable, Equatable, Sendable {
    let month: MonthKey
    let balanceCents: Int
    /// Inizio del mese, usato come coordinata X nei grafici.
    let date: Date

    var id: Int { month.rawValue }
}

/// Totale di una categoria in un periodo e quota sul totale (0...1).
struct CategoryTotal: Identifiable, Equatable, Sendable {
    let categoryID: UUID?
    let cents: Int
    let share: Double

    var id: String { categoryID?.uuidString ?? "senza-categoria" }
}

/// Totale di un singolo giorno.
struct DayTotal: Identifiable, Equatable, Sendable {
    let date: Date
    let day: Int
    let cents: Int

    var id: Int { day }
}

/// Riepilogo di un mese all'interno di un intervallo più lungo.
struct MonthlySummary: Identifiable, Equatable, Sendable {
    let month: MonthKey
    let summary: PeriodSummary
    let date: Date

    var id: Int { month.rawValue }
}

/// Tutti i calcoli finanziari di Pocket. Funzioni pure, senza stato:
/// ricevono i movimenti di UN SOLO conto e restituiscono risultati sempre ricalcolati
/// dai dati reali (nessun valore viene memorizzato e quindi nulla può "disallinearsi").
enum FinanceEngine {

    // MARK: Saldo

    /// Saldo attuale: saldo iniziale + tutti i movimenti registrati.
    static func balance<S: Sequence>(initialCents: Int, movements: S) -> Int where S.Element: MovementRecord {
        movements.reduce(initialCents) { $0 + $1.signedAmountCents }
    }

    /// Saldo considerando solo i movimenti con data precedente a `date`.
    static func balance<S: Sequence>(initialCents: Int, movements: S, before date: Date) -> Int where S.Element: MovementRecord {
        movements.reduce(initialCents) { partial, movement in
            movement.date < date ? partial + movement.signedAmountCents : partial
        }
    }

    /// Saldo all'inizio del mese (= saldo a fine del mese precedente).
    static func openingBalance<S: Sequence>(initialCents: Int, movements: S, month: MonthKey, calendar: Calendar = .pocket) -> Int where S.Element: MovementRecord {
        balance(initialCents: initialCents, movements: movements, before: month.startDate(calendar: calendar))
    }

    /// Saldo alla fine del mese.
    static func closingBalance<S: Sequence>(initialCents: Int, movements: S, month: MonthKey, calendar: Calendar = .pocket) -> Int where S.Element: MovementRecord {
        balance(initialCents: initialCents, movements: movements, before: month.endDate(calendar: calendar))
    }

    /// Saldo a fine mese per ogni mese dell'intervallo: alimenta il grafico storico.
    static func monthEndBalances<S: Sequence>(
        initialCents: Int,
        movements: S,
        from first: MonthKey,
        through last: MonthKey,
        calendar: Calendar = .pocket
    ) -> [BalancePoint] where S.Element: MovementRecord {
        guard first <= last else { return [] }
        let firstStart = first.startDate(calendar: calendar)
        var carriedIn = 0
        var deltaByMonth: [MonthKey: Int] = [:]

        for movement in movements {
            if movement.date < firstStart {
                carriedIn += movement.signedAmountCents
                continue
            }
            let key = MonthKey(date: movement.date, calendar: calendar)
            guard key <= last else { continue }
            deltaByMonth[key, default: 0] += movement.signedAmountCents
        }

        var running = initialCents + carriedIn
        return MonthKey.sequence(from: first, through: last).map { month in
            running += deltaByMonth[month] ?? 0
            return BalancePoint(month: month, balanceCents: running, date: month.startDate(calendar: calendar))
        }
    }

    // MARK: Riepiloghi

    static func summary<S: Sequence>(movements: S, in range: DateRange) -> PeriodSummary where S.Element: MovementRecord {
        var result = PeriodSummary()
        for movement in movements where range.contains(movement.date) {
            result.add(movement)
        }
        return result
    }

    static func summary<S: Sequence>(movements: S, month: MonthKey, calendar: Calendar = .pocket) -> PeriodSummary where S.Element: MovementRecord {
        summary(movements: movements, in: month.dateRange(calendar: calendar))
    }

    /// Riepilogo mese per mese nell'intervallo indicato.
    static func monthlySummaries<S: Sequence>(
        movements: S,
        from first: MonthKey,
        through last: MonthKey,
        calendar: Calendar = .pocket
    ) -> [MonthlySummary] where S.Element: MovementRecord {
        guard first <= last else { return [] }
        let range = DateRange(months: first, through: last, calendar: calendar)
        var byMonth: [MonthKey: PeriodSummary] = [:]
        for movement in movements where range.contains(movement.date) {
            byMonth[MonthKey(date: movement.date, calendar: calendar), default: PeriodSummary()].add(movement)
        }
        return MonthKey.sequence(from: first, through: last).map {
            MonthlySummary(month: $0, summary: byMonth[$0] ?? PeriodSummary(), date: $0.startDate(calendar: calendar))
        }
    }

    // MARK: Categorie

    /// Totali per categoria (solo del tipo indicato, trasferimenti sempre esclusi),
    /// ordinati dal più alto al più basso.
    static func totalsByCategory<S: Sequence>(
        movements: S,
        kind: MovementKind = .expense,
        in range: DateRange
    ) -> [CategoryTotal] where S.Element: MovementRecord {
        precondition(!kind.isTransfer, "I trasferimenti non hanno categoria")
        var totals: [UUID?: Int] = [:]
        for movement in movements where movement.kind == kind && range.contains(movement.date) {
            totals[movement.categoryID, default: 0] += movement.amountCents
        }
        let sum = totals.values.reduce(0, +)
        return totals
            .map { CategoryTotal(categoryID: $0.key, cents: $0.value, share: sum > 0 ? Double($0.value) / Double(sum) : 0) }
            .sorted { lhs, rhs in
                if lhs.cents != rhs.cents { return lhs.cents > rhs.cents }
                return lhs.id < rhs.id
            }
    }

    // MARK: Giorni

    /// Totale per ogni giorno del mese (anche i giorni senza movimenti, con zero).
    static func dailyTotals<S: Sequence>(
        movements: S,
        kind: MovementKind = .expense,
        month: MonthKey,
        calendar: Calendar = .pocket
    ) -> [DayTotal] where S.Element: MovementRecord {
        let range = month.dateRange(calendar: calendar)
        var byDay: [Int: Int] = [:]
        for movement in movements where movement.kind == kind && range.contains(movement.date) {
            byDay[calendar.component(.day, from: movement.date), default: 0] += movement.amountCents
        }
        let start = month.startDate(calendar: calendar)
        return (1...month.numberOfDays(calendar: calendar)).compactMap { day in
            guard let date = calendar.date(byAdding: .day, value: day - 1, to: start) else { return nil }
            return DayTotal(date: date, day: day, cents: byDay[day] ?? 0)
        }
    }

    /// Giorni trascorsi del mese: per il mese corrente fino a oggi, altrimenti tutti.
    static func elapsedDays(in month: MonthKey, now: Date = Date(), calendar: Calendar = .pocket) -> Int {
        if month == MonthKey(date: now, calendar: calendar) {
            return max(1, calendar.component(.day, from: now))
        }
        return month.numberOfDays(calendar: calendar)
    }

    /// Spesa media giornaliera del mese, in centesimi.
    static func averageDailyExpense<S: Sequence>(
        movements: S,
        month: MonthKey,
        now: Date = Date(),
        calendar: Calendar = .pocket
    ) -> Int where S.Element: MovementRecord {
        let total = summary(movements: movements, month: month, calendar: calendar).expenseCents
        let days = elapsedDays(in: month, now: now, calendar: calendar)
        return Int((Double(total) / Double(days)).rounded())
    }

    // MARK: Intervalli

    /// Primo mese da considerare nello storico: il mese di creazione del conto
    /// o quello del movimento più vecchio, se precedente.
    static func firstMonth<S: Sequence>(movements: S, accountCreatedAt: Date, calendar: Calendar = .pocket) -> MonthKey where S.Element: MovementRecord {
        var earliest = accountCreatedAt
        for movement in movements where movement.date < earliest {
            earliest = movement.date
        }
        return MonthKey(date: earliest, calendar: calendar)
    }

    /// Ultimo mese da considerare: il mese corrente o quello del movimento più recente.
    static func lastMonth<S: Sequence>(movements: S, now: Date = Date(), calendar: Calendar = .pocket) -> MonthKey where S.Element: MovementRecord {
        var latest = now
        for movement in movements where movement.date > latest {
            latest = movement.date
        }
        return MonthKey(date: latest, calendar: calendar)
    }

    /// Variazione percentuale tra due valori (nil se il valore precedente è zero).
    static func percentChange(from previous: Int, to current: Int) -> Double? {
        guard previous != 0 else { return nil }
        return Double(current - previous) / Double(abs(previous))
    }
}
