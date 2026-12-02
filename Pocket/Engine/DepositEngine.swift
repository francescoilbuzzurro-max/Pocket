import Foundation

/// Parametri di un conto deposito.
struct DepositTerms: Equatable, Sendable {
    /// Tasso annuo lordo in centesimi di punto (600 = 6,00%).
    var rateBasisPoints: Int
    /// Composto: gli interessi accreditati maturano a loro volta interessi.
    var isCompound: Bool
    /// Ogni quanti mesi vengono accreditati gli interessi (1, 3, 6, 12).
    var frequencyMonths: Int
    /// Ritenuta fiscale del 26%.
    var appliesTax: Bool

    static let allowedFrequencies = [1, 3, 6, 12]
    /// Ritenuta sugli interessi dei conti deposito in Italia.
    static let taxRate = 0.26

    var annualRate: Double { Double(rateBasisPoints) / 10_000 }
    var safeFrequency: Int { Self.allowedFrequencies.contains(frequencyMonths) ? frequencyMonths : 1 }
    /// 0,74 con la ritenuta, 1 senza.
    var taxFactor: Double { appliesTax ? 1 - Self.taxRate : 1 }

    /// Tasso netto di un periodo di accredito (es. 6% mensile netto → 0,005 × 0,74 = 0,0037).
    var netPeriodRate: Double { annualRate * Double(safeFrequency) / 12 * taxFactor }

    /// Fattore di crescita in un anno con saldo costante
    /// (composto mensile al 6% senza tasse: 1,005¹² = 1,0617).
    var annualGrowthFactor: Double {
        if isCompound {
            return pow(1 + netPeriodRate, 12 / Double(safeFrequency))
        }
        return 1 + annualRate * taxFactor
    }
}

/// Periodo di maturazione degli interessi (mesi interi).
struct DepositPeriod: Equatable, Sendable {
    let first: MonthKey
    let last: MonthKey

    var months: Int { first.distance(to: last) + 1 }
    func start(calendar: Calendar = .pocket) -> Date { first.startDate(calendar: calendar) }
    /// Fine del periodo (estremo escluso).
    func end(calendar: Calendar = .pocket) -> Date { last.endDate(calendar: calendar) }
    /// Data dell'accredito: ultimo giorno del periodo.
    func creditDate(calendar: Calendar = .pocket) -> Date {
        calendar.date(byAdding: .hour, value: -1, to: end(calendar: calendar)) ?? end(calendar: calendar)
    }

    var title: String {
        if first == last { return first.title() }
        if first.year == last.year {
            return "\(first.title(includeYear: false)) – \(last.title())"
        }
        return "\(first.title()) – \(last.title())"
    }
}

/// Interessi maturati in un periodo.
struct DepositInterest: Equatable, Sendable {
    let grossCents: Int
    let netCents: Int
    var taxCents: Int { grossCents - netCents }
}

/// Calcolo degli interessi dei conti deposito.
///
/// Gli interessi si calcolano sulla giacenza media del periodo: ogni giorno conta
/// il saldo di fine giornata. Con saldo costante B e accredito mensile al 6%:
/// interessi lordi = B × 0,06 ÷ 12 = B × 0,005 (il saldo cresce di ×1,005).
///
/// - Composto: il saldo comprende gli interessi già accreditati.
/// - Semplice: gli interessi già accreditati non producono altri interessi.
enum DepositEngine {

    /// Prossimo periodo da accreditare.
    static func nextPeriod(creditedThroughRaw: Int, startDate: Date, terms: DepositTerms, calendar: Calendar = .pocket) -> DepositPeriod {
        let first: MonthKey
        if let credited = MonthKey(rawValue: creditedThroughRaw) {
            first = credited.next
        } else {
            first = MonthKey(date: startDate, calendar: calendar)
        }
        return DepositPeriod(first: first, last: first.adding(months: terms.safeFrequency - 1))
    }

    /// Interessi di un periodo.
    ///
    /// - Parameters:
    ///   - accrualStart: data da cui maturano gli interessi (i giorni precedenti non contano).
    ///   - estimateAfter: per una stima, i giorni successivi a questa data usano il saldo
    ///     di quel momento (i movimenti futuri sono ignorati).
    static func interest<S: Sequence>(
        terms: DepositTerms,
        initialCents: Int,
        movements: S,
        period: DepositPeriod,
        accrualStart: Date,
        estimateAfter: Date? = nil,
        calendar: Calendar = .pocket
    ) -> DepositInterest where S.Element: MovementRecord {
        guard terms.rateBasisPoints > 0 else { return DepositInterest(grossCents: 0, netCents: 0) }
        let periodStart = period.start(calendar: calendar)
        let periodEnd = period.end(calendar: calendar)
        let totalDays = max(1, calendar.dateComponents([.day], from: periodStart, to: periodEnd).day ?? 1)

        let relevant = movements
            .filter { terms.isCompound || !$0.isDepositInterest }
            .filter { movement in estimateAfter.map { movement.date <= $0 } ?? true }
            .map { (date: $0.date, cents: $0.signedAmountCents) }
            .sorted { $0.date < $1.date }

        var balance = initialCents
        var index = 0
        var day = max(periodStart, calendar.startOfDay(for: accrualStart))
        var balanceDays = 0.0
        while day < periodEnd {
            guard let nextDay = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            // Saldo a fine giornata.
            while index < relevant.count && relevant[index].date < nextDay {
                balance += relevant[index].cents
                index += 1
            }
            balanceDays += Double(max(0, balance))
            day = nextDay
        }

        // Quota del tasso annuo per ogni "giorno di saldo": tasso × mesi/12 ÷ giorni del periodo.
        let perBalanceDay = terms.annualRate * Double(period.months) / 12 / Double(totalDays)
        let gross = balanceDays * perBalanceDay
        let grossCents = Int(gross.rounded())
        let netCents = Int((gross * terms.taxFactor).rounded())
        return DepositInterest(grossCents: grossCents, netCents: netCents)
    }

    /// Saldo stimato dopo `years` anni senza altri movimenti.
    static func projectedBalance(_ balanceCents: Int, terms: DepositTerms, years: Int) -> Int {
        guard balanceCents > 0, years > 0 else { return balanceCents }
        let value: Double
        if terms.isCompound {
            let periods = Double(years * 12 / terms.safeFrequency)
            value = Double(balanceCents) * pow(1 + terms.netPeriodRate, periods)
        } else {
            value = Double(balanceCents) * (1 + terms.annualRate * terms.taxFactor * Double(years))
        }
        return Int(value.rounded())
    }

    static func frequencyTitle(_ months: Int) -> String {
        switch months {
        case 1: "Ogni mese"
        case 3: "Ogni 3 mesi"
        case 6: "Ogni 6 mesi"
        case 12: "Ogni anno"
        default: "Ogni \(months) mesi"
        }
    }
}
