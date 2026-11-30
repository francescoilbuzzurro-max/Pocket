import Foundation

/// Identifica un mese di calendario (es. novembre 2026), indipendentemente dal giorno.
/// Tutta l'app è organizzata per mesi: i movimenti vengono attribuiti al mese
/// della loro data effettiva, non al momento in cui vengono inseriti.
struct MonthKey: Hashable, Comparable, Codable, Sendable, Identifiable, CustomStringConvertible {
    let year: Int
    /// 1...12
    let month: Int

    /// Normalizza automaticamente i mesi fuori intervallo (es. mese 13 → gennaio dell'anno dopo).
    init(year: Int, month: Int) {
        let total = year * 12 + (month - 1)
        let normalizedYear = Int((Double(total) / 12).rounded(.down))
        self.year = normalizedYear
        self.month = total - normalizedYear * 12 + 1
    }

    init(date: Date, calendar: Calendar = .pocket) {
        let components = calendar.dateComponents([.year, .month], from: date)
        self.init(year: components.year ?? 2000, month: components.month ?? 1)
    }

    /// Formato yyyymm (es. 202611).
    init?(rawValue: Int) {
        let month = rawValue % 100
        guard rawValue > 0, (1...12).contains(month) else { return nil }
        self.init(year: rawValue / 100, month: month)
    }

    var rawValue: Int { year * 100 + month }
    var id: Int { rawValue }

    static var current: MonthKey { MonthKey(date: Date()) }

    func adding(months: Int) -> MonthKey { MonthKey(year: year, month: month + months) }
    var next: MonthKey { adding(months: 1) }
    var previous: MonthKey { adding(months: -1) }

    /// Numero di mesi da `self` a `other` (positivo se `other` è successivo).
    func distance(to other: MonthKey) -> Int {
        (other.year * 12 + other.month) - (year * 12 + month)
    }

    /// Primo istante del mese.
    func startDate(calendar: Calendar = .pocket) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: 1)) ?? Date(timeIntervalSince1970: 0)
    }

    /// Primo istante del mese successivo (estremo escluso).
    func endDate(calendar: Calendar = .pocket) -> Date {
        next.startDate(calendar: calendar)
    }

    func dateRange(calendar: Calendar = .pocket) -> DateRange {
        DateRange(start: startDate(calendar: calendar), end: endDate(calendar: calendar))
    }

    func contains(_ date: Date, calendar: Calendar = .pocket) -> Bool {
        dateRange(calendar: calendar).contains(date)
    }

    func numberOfDays(calendar: Calendar = .pocket) -> Int {
        calendar.range(of: .day, in: .month, for: startDate(calendar: calendar))?.count ?? 30
    }

    /// Tutti i mesi da `start` a `end` inclusi.
    static func sequence(from start: MonthKey, through end: MonthKey) -> [MonthKey] {
        guard start <= end else { return [] }
        return (0...start.distance(to: end)).map { start.adding(months: $0) }
    }

    static func < (lhs: MonthKey, rhs: MonthKey) -> Bool { lhs.rawValue < rhs.rawValue }

    /// "Novembre 2026" oppure "Novembre".
    func title(includeYear: Bool = true) -> String {
        let style: Date.FormatStyle = includeYear
            ? .dateTime.month(.wide).year().locale(.pocket)
            : .dateTime.month(.wide).locale(.pocket)
        return startDate().formatted(style).capitalizedFirstLetter
    }

    /// "nov"
    var shortTitle: String {
        startDate().formatted(.dateTime.month(.abbreviated).locale(.pocket))
    }

    var description: String { title() }
}

/// Intervallo di date semiaperto: `start` incluso, `end` escluso.
struct DateRange: Equatable, Sendable {
    let start: Date
    let end: Date

    init(start: Date, end: Date) {
        self.start = start
        self.end = max(start, end)
    }

    init(months first: MonthKey, through last: MonthKey, calendar: Calendar = .pocket) {
        self.init(start: first.startDate(calendar: calendar), end: last.endDate(calendar: calendar))
    }

    func contains(_ date: Date) -> Bool { date >= start && date < end }
}
