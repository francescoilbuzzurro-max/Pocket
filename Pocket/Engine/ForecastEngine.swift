import Foundation

/// Importo già noto che arriverà entro la fine del mese (rata, affitto, stipendio…).
struct ScheduledAmount: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    /// Con segno: positivo se aumenta il saldo del conto.
    let signedCents: Int
    let date: Date
}

/// Previsione del saldo a fine mese.
struct MonthForecast: Equatable, Sendable {
    let month: MonthKey
    /// Saldo a inizio mese.
    let openingBalanceCents: Int
    /// Saldo considerando i movimenti fino a adesso.
    let balanceNowCents: Int
    /// Movimenti già noti da qui a fine mese (registrati con data futura + scadenze automatiche).
    let scheduled: [ScheduledAmount]
    /// Spesa media giornaliera "variabile" (esclusi movimenti fissi e automatici).
    let averageDailyVariableCents: Int
    /// Giorni rimanenti dopo oggi.
    let remainingDays: Int

    var scheduledCents: Int { scheduled.reduce(0) { $0 + $1.signedCents } }
    var estimatedVariableCents: Int { averageDailyVariableCents * remainingDays }
    var projectedCents: Int { balanceNowCents + scheduledCents - estimatedVariableCents }
    /// Variazione prevista rispetto all'inizio del mese.
    var projectedChangeCents: Int { projectedCents - openingBalanceCents }

    /// Quanto si può spendere al giorno, da qui a fine mese, per non chiudere sotto
    /// il saldo di inizio mese (nil se il mese è finito o se si è già sotto).
    var dailyAllowanceCents: Int? {
        guard remainingDays > 0 else { return nil }
        let room = balanceNowCents + scheduledCents - openingBalanceCents
        guard room > 0 else { return nil }
        return room / remainingDays
    }
}

/// Previsione del saldo di fine mese:
/// saldo di oggi + movimenti già noti − spesa variabile media × giorni rimanenti.
enum ForecastEngine {
    /// Periodo usato per la spesa media giornaliera.
    static let lookbackDays = 90
    /// Con pochi giorni di storico la media viene "ammorbidita" (minimo 7 giorni).
    static let minimumDays = 7

    static func forecast<S: Sequence>(
        initialCents: Int,
        movements: S,
        automatic: [ScheduledAmount],
        accountCreatedAt: Date,
        now: Date = Date(),
        calendar: Calendar = .pocket
    ) -> MonthForecast where S.Element: MovementRecord {
        let month = MonthKey(date: now, calendar: calendar)
        let monthEnd = month.endDate(calendar: calendar)
        let list = Array(movements)

        var scheduled = automatic.filter { $0.date > now && $0.date < monthEnd }
        // Movimenti già registrati con una data futura in questo mese.
        for (offset, movement) in list.enumerated() where movement.date > now && movement.date < monthEnd {
            scheduled.append(ScheduledAmount(id: "registrato-\(offset)", title: "Movimento programmato", signedCents: movement.signedAmountCents, date: movement.date))
        }
        scheduled.sort { $0.date < $1.date }

        let today = calendar.component(.day, from: now)
        return MonthForecast(
            month: month,
            openingBalanceCents: FinanceEngine.openingBalance(initialCents: initialCents, movements: list, month: month, calendar: calendar),
            balanceNowCents: FinanceEngine.balance(initialCents: initialCents, movements: list, before: now.addingTimeInterval(0.001)),
            scheduled: scheduled,
            averageDailyVariableCents: averageDailyVariableExpense(movements: list, accountCreatedAt: accountCreatedAt, now: now, calendar: calendar),
            remainingDays: max(0, month.numberOfDays(calendar: calendar) - today)
        )
    }

    /// Spesa variabile media al giorno negli ultimi 90 giorni (o da quando esiste il conto).
    static func averageDailyVariableExpense<S: Sequence>(
        movements: S,
        accountCreatedAt: Date,
        now: Date = Date(),
        calendar: Calendar = .pocket
    ) -> Int where S.Element: MovementRecord {
        let lookbackStart = calendar.date(byAdding: .day, value: -lookbackDays, to: calendar.startOfDay(for: now)) ?? now
        let windowStart = max(lookbackStart, calendar.startOfDay(for: accountCreatedAt))
        var total = 0
        for movement in movements where movement.isVariableExpense && movement.date >= windowStart && movement.date <= now {
            total += movement.amountCents
        }
        let elapsed = (calendar.dateComponents([.day], from: windowStart, to: calendar.startOfDay(for: now)).day ?? 0) + 1
        let days = max(minimumDays, elapsed)
        return Int((Double(total) / Double(days)).rounded())
    }
}
