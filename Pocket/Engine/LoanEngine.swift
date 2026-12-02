import Foundation

/// Parametri di un prestito a rate costanti (ammortamento alla francese).
struct LoanTerms: Equatable, Sendable {
    var principalCents: Int
    /// TAN in centesimi di punto (650 = 6,50%).
    var rateBasisPoints: Int
    var months: Int

    /// Tasso mensile q − 1 = TAN ÷ 12 (es. 6% → 0,005).
    var monthlyRate: Double { Double(rateBasisPoints) / 10_000 / 12 }

    var isValid: Bool { principalCents > 0 && months > 0 && rateBasisPoints >= 0 }
}

/// Una rata del piano di ammortamento.
struct LoanInstallment: Identifiable, Equatable, Sendable {
    /// 1...n
    let number: Int
    let interestCents: Int
    let principalCents: Int
    /// Debito residuo dopo il pagamento della rata.
    let residualCents: Int

    var paymentCents: Int { interestCents + principalCents }
    var id: Int { number }
}

/// Calcoli dei prestiti.
///
/// Con q = 1 + TAN/12 la rata costante è  R = C · (q − 1) / (1 − q⁻ⁿ).
/// Ogni mese gli interessi sono  residuo · (q − 1)  e il resto della rata riduce il debito.
enum LoanEngine {

    /// Rata mensile costante, in centesimi.
    static func monthlyPayment(_ terms: LoanTerms) -> Int {
        guard terms.isValid else { return 0 }
        let rate = terms.monthlyRate
        let principal = Double(terms.principalCents)
        let count = Double(terms.months)
        guard rate > 0 else { return Int((principal / count).rounded()) }
        let payment = principal * rate / (1 - pow(1 + rate, -count))
        return Int(payment.rounded())
    }

    /// Piano di ammortamento completo. L'ultima rata chiude esattamente il debito.
    static func schedule(_ terms: LoanTerms) -> [LoanInstallment] {
        guard terms.isValid else { return [] }
        let payment = monthlyPayment(terms)
        let rate = terms.monthlyRate
        var residual = terms.principalCents
        var result: [LoanInstallment] = []
        result.reserveCapacity(terms.months)
        for number in 1...terms.months {
            let interest = Int((Double(residual) * rate).rounded())
            var principal = max(0, payment - interest)
            if number == terms.months || principal > residual { principal = residual }
            residual -= principal
            result.append(LoanInstallment(number: number, interestCents: interest, principalCents: principal, residualCents: residual))
        }
        return result
    }

    static func totalInterest(_ terms: LoanTerms) -> Int {
        schedule(terms).reduce(0) { $0 + $1.interestCents }
    }

    /// Mese della rata numero `number`: la prima scade il mese dopo l'erogazione.
    static func dueMonth(of number: Int, startDate: Date, calendar: Calendar = .pocket) -> MonthKey {
        MonthKey(date: startDate, calendar: calendar).adding(months: number)
    }

    static func dueDate(of number: Int, startDate: Date, paymentDay: Int, calendar: Calendar = .pocket) -> Date {
        RecurrenceEngine.occurrenceDate(day: paymentDay, in: dueMonth(of: number, startDate: startDate, calendar: calendar), calendar: calendar)
    }

    /// Quante rate sono già scadute alla data indicata.
    static func installmentsDue(by date: Date, terms: LoanTerms, startDate: Date, paymentDay: Int, calendar: Calendar = .pocket) -> Int {
        guard terms.isValid else { return 0 }
        var count = 0
        while count < terms.months,
              RecurrenceEngine.isDue(dueDate(of: count + 1, startDate: startDate, paymentDay: paymentDay, calendar: calendar), now: date, calendar: calendar) {
            count += 1
        }
        return count
    }

    /// Debito residuo dopo `paid` rate.
    static func residual(after paid: Int, terms: LoanTerms) -> Int {
        guard paid > 0 else { return terms.principalCents }
        let plan = schedule(terms)
        guard !plan.isEmpty else { return 0 }
        return plan[min(paid, plan.count) - 1].residualCents
    }
}
