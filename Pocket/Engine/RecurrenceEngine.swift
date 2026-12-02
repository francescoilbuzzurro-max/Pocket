import Foundation

/// Calendario di una regola ricorrente (il modello `RecurringRule` lo fornisce).
struct RecurrenceSchedule: Equatable, Sendable {
    var dayOfMonth: Int
    var startMonthRaw: Int
    var endMonthRaw: Int?
    var lastGeneratedMonthRaw: Int
    var isActive: Bool
}

/// Regole di calcolo delle scadenze mensili (movimenti ricorrenti e rate dei prestiti).
enum RecurrenceEngine {
    /// Limite di sicurezza: al massimo 50 anni di mesi arretrati in una volta.
    static let maxCatchUpMonths = 600

    /// Data di una scadenza: il giorno indicato alle 12:00. Se il mese è più corto
    /// (es. giorno 31 a febbraio) si usa l'ultimo giorno del mese.
    static func occurrenceDate(day: Int, in month: MonthKey, calendar: Calendar = .pocket) -> Date {
        let safeDay = min(max(1, day), month.numberOfDays(calendar: calendar))
        return calendar.date(from: DateComponents(year: month.year, month: month.month, day: safeDay, hour: 12))
            ?? month.startDate(calendar: calendar)
    }

    /// Una scadenza è "arrivata" dall'inizio del suo giorno.
    static func isDue(_ occurrence: Date, now: Date, calendar: Calendar = .pocket) -> Bool {
        calendar.startOfDay(for: occurrence) <= now
    }

    /// Primo mese non ancora registrato (nil se la regola è terminata).
    static func nextMonth(_ schedule: RecurrenceSchedule) -> MonthKey? {
        guard let start = MonthKey(rawValue: schedule.startMonthRaw) else { return nil }
        var month = start
        if let last = MonthKey(rawValue: schedule.lastGeneratedMonthRaw), last >= start {
            month = last.next
        }
        if let endRaw = schedule.endMonthRaw, let end = MonthKey(rawValue: endRaw), month > end {
            return nil
        }
        return month
    }

    /// Mesi da registrare adesso: dal primo non ancora registrato fino all'ultimo
    /// la cui data è già arrivata. Recupera anche i mesi in cui l'app non è stata aperta.
    static func dueMonths(_ schedule: RecurrenceSchedule, now: Date, calendar: Calendar = .pocket) -> [MonthKey] {
        guard schedule.isActive, var month = nextMonth(schedule) else { return [] }
        let end = schedule.endMonthRaw.flatMap { MonthKey(rawValue: $0) }
        var result: [MonthKey] = []
        while result.count < maxCatchUpMonths {
            if let end, month > end { break }
            guard isDue(occurrenceDate(day: schedule.dayOfMonth, in: month, calendar: calendar), now: now, calendar: calendar) else { break }
            result.append(month)
            month = month.next
        }
        return result
    }

    /// Prossima data prevista (nil se la regola è in pausa o terminata).
    static func nextDate(_ schedule: RecurrenceSchedule, calendar: Calendar = .pocket) -> Date? {
        guard schedule.isActive, let month = nextMonth(schedule) else { return nil }
        return occurrenceDate(day: schedule.dayOfMonth, in: month, calendar: calendar)
    }

    /// Scadenza nel mese indicato non ancora registrata e successiva a `now`
    /// (usata dalla previsione di fine mese).
    static func pendingDate(_ schedule: RecurrenceSchedule, in month: MonthKey, now: Date, calendar: Calendar = .pocket) -> Date? {
        guard schedule.isActive,
              month.rawValue >= schedule.startMonthRaw,
              month.rawValue > schedule.lastGeneratedMonthRaw else { return nil }
        if let endRaw = schedule.endMonthRaw, month.rawValue > endRaw { return nil }
        let date = occurrenceDate(day: schedule.dayOfMonth, in: month, calendar: calendar)
        return isDue(date, now: now, calendar: calendar) ? nil : date
    }

    /// Mese di partenza proposto per una nuova regola: questo mese se il giorno
    /// non è ancora passato, altrimenti il prossimo.
    static func suggestedStartMonth(day: Int, now: Date = Date(), calendar: Calendar = .pocket) -> MonthKey {
        let current = MonthKey(date: now, calendar: calendar)
        let thisMonth = occurrenceDate(day: day, in: current, calendar: calendar)
        return calendar.startOfDay(for: thisMonth) >= calendar.startOfDay(for: now) ? current : current.next
    }
}
