import Foundation
import SwiftData
import os

/// Registra da solo i movimenti automatici, senza chiedere conferma:
/// - entrate, uscite e trasferimenti ricorrenti arrivati alla loro data;
/// - interessi dei conti deposito alla fine di ogni periodo;
/// - rate dei prestiti (quota capitale + interessi) alla scadenza.
///
/// Viene eseguito all'apertura dell'app e ogni volta che torna in primo piano.
/// Recupera anche le scadenze dei giorni in cui l'app non è stata aperta.
/// Ogni movimento ha un identificatore deterministico e ogni regola ricorda l'ultimo
/// mese registrato: nessun doppione, e i movimenti eliminati a mano non ricompaiono.
@MainActor
enum AutomationService {
    private static let logger = Logger(subsystem: "Pocket", category: "Automation")

    struct Report: Equatable {
        var recurring = 0
        var interest = 0
        var installments = 0

        var total: Int { recurring + interest + installments }
    }

    @discardableResult
    static func run(in context: ModelContext, now: Date = Date(), calendar: Calendar = .pocket) -> Report {
        var report = Report()
        do {
            let accounts = try context.fetch(FetchDescriptor<Account>())
            let accountIDs = Set(accounts.map(\.id))
            report.recurring = try runRecurringRules(in: context, accountIDs: accountIDs, now: now, calendar: calendar)
            for account in accounts {
                switch account.kind {
                case .deposit:
                    report.interest += try creditDepositInterest(account, in: context, now: now, calendar: calendar)
                case .loan:
                    report.installments += try registerLoanInstallments(account, accountIDs: accountIDs, in: context, now: now, calendar: calendar)
                case .standard:
                    break
                }
            }
            if context.hasChanges { try context.save() }
            if report.total > 0 {
                logger.info("Movimenti automatici registrati: \(report.total)")
            }
        } catch {
            logger.error("Registrazione automatica non riuscita: \(error.localizedDescription)")
        }
        return report
    }

    // MARK: Ricorrenti

    private static func runRecurringRules(in context: ModelContext, accountIDs: Set<UUID>, now: Date, calendar: Calendar) throws -> Int {
        let rules = try context.fetch(FetchDescriptor<RecurringRule>(sortBy: [SortDescriptor(\RecurringRule.createdAt)]))
        var created = 0
        for rule in rules {
            let months = RecurrenceEngine.dueMonths(rule.schedule, now: now, calendar: calendar)
            guard let lastMonth = months.last else { continue }
            // Il conto è stato eliminato: la regola viene messa in pausa.
            guard let accountID = rule.accountID, accountIDs.contains(accountID) else {
                rule.isActive = false
                continue
            }
            if rule.kind == .transfer {
                guard let toID = rule.toAccountID, accountIDs.contains(toID), toID != accountID else {
                    rule.isActive = false
                    continue
                }
            }
            for month in months {
                created += try insertOccurrence(of: rule, month: month, in: context, calendar: calendar)
            }
            rule.lastGeneratedMonthRaw = lastMonth.rawValue
            try context.save()
        }
        return created
    }

    private static func insertOccurrence(of rule: RecurringRule, month: MonthKey, in context: ModelContext, calendar: Calendar) throws -> Int {
        let date = RecurrenceEngine.occurrenceDate(day: rule.dayOfMonth, in: month, calendar: calendar)
        let monthTag = String(month.rawValue)
        switch rule.kind {
        case .expense, .income:
            let id = StableID.make(rule.id, monthTag)
            guard try !exists(id, in: context) else { return 0 }
            let movement = Movement(
                id: id,
                kind: rule.kind == .income ? .income : .expense,
                amountCents: rule.amountCents,
                accountID: rule.accountID,
                categoryID: rule.categoryID ?? DefaultCategories.fallbackID(for: rule.kind == .income ? .income : .expense),
                date: date,
                title: rule.title,
                notes: rule.notes
            )
            movement.recurringRuleID = rule.id
            movement.autoSource = .recurring
            context.insert(movement)
            return 1
        case .transfer:
            let group = StableID.make(rule.id, monthTag, "gruppo")
            let outID = StableID.make(rule.id, monthTag, "uscita")
            guard try !exists(outID, in: context) else { return 0 }
            insertTransfer(
                outID: outID,
                inID: StableID.make(rule.id, monthTag, "entrata"),
                group: group,
                from: rule.accountID,
                to: rule.toAccountID,
                cents: rule.amountCents,
                date: date,
                title: rule.title,
                notes: rule.notes,
                source: .recurring,
                ruleID: rule.id,
                in: context
            )
            return 1
        }
    }

    // MARK: Conti deposito

    private static func creditDepositInterest(_ account: Account, in context: ModelContext, now: Date, calendar: Calendar) throws -> Int {
        let terms = account.depositTerms
        let target: UUID? = account.id
        var period = DepositEngine.nextPeriod(creditedThroughRaw: account.depositCreditedThroughRaw, startDate: account.depositStartDate, terms: terms, calendar: calendar)
        var created = 0
        var safety = 0
        while period.end(calendar: calendar) <= now && safety < RecurrenceEngine.maxCatchUpMonths {
            safety += 1
            let id = StableID.make(account.id, "interessi", String(period.first.rawValue))
            if terms.rateBasisPoints > 0, try !exists(id, in: context) {
                // Il fetch include anche i movimenti appena inseriti (es. gli interessi del
                // periodo precedente), quindi l'interesse composto è sempre corretto.
                let movements = try context.fetch(FetchDescriptor<Movement>(predicate: #Predicate<Movement> { $0.accountID == target }))
                let interest = DepositEngine.interest(
                    terms: terms,
                    initialCents: account.initialBalanceCents,
                    movements: movements,
                    period: period,
                    accrualStart: account.depositStartDate,
                    calendar: calendar
                )
                if interest.netCents > 0 {
                    let movement = Movement(
                        id: id,
                        kind: .income,
                        amountCents: interest.netCents,
                        accountID: account.id,
                        categoryID: DefaultCategories.interestIncome,
                        date: period.creditDate(calendar: calendar),
                        title: "Interessi \(period.title.lowercased())",
                        notes: interestNotes(interest, terms: terms)
                    )
                    movement.autoSource = .depositInterest
                    context.insert(movement)
                    created += 1
                }
            }
            account.depositCreditedThroughRaw = period.last.rawValue
            // Salvataggio a ogni periodo: il calcolo del periodo successivo legge dall'archivio.
            try context.save()
            period = DepositEngine.nextPeriod(creditedThroughRaw: account.depositCreditedThroughRaw, startDate: account.depositStartDate, terms: terms, calendar: calendar)
        }
        return created
    }

    static func interestNotes(_ interest: DepositInterest, terms: DepositTerms) -> String {
        let rate = Percent.format(basisPoints: terms.rateBasisPoints)
        let kind = terms.isCompound ? "composto" : "semplice"
        if terms.appliesTax {
            return "Tasso \(rate) lordo, interesse \(kind). Lordo \(Money.format(interest.grossCents)), ritenuta 26% \(Money.format(interest.taxCents))."
        }
        return "Tasso \(rate), interesse \(kind)."
    }

    // MARK: Prestiti

    private static func registerLoanInstallments(_ account: Account, accountIDs: Set<UUID>, in context: ModelContext, now: Date, calendar: Calendar) throws -> Int {
        let terms = account.loanTerms
        guard terms.isValid, account.loanInstallmentsDone < terms.months else { return 0 }
        // Senza un conto per i pagamenti le rate non possono essere registrate.
        guard let payer = account.loanPaymentAccountID, accountIDs.contains(payer), payer != account.id else { return 0 }
        let due = LoanEngine.installmentsDue(by: now, terms: terms, startDate: account.loanStartDate, paymentDay: account.loanPaymentDay, calendar: calendar)
        guard due > account.loanInstallmentsDone else { return 0 }
        let plan = LoanEngine.schedule(terms)
        var created = 0
        for number in (account.loanInstallmentsDone + 1)...due {
            let installment = plan[number - 1]
            let date = LoanEngine.dueDate(of: number, startDate: account.loanStartDate, paymentDay: account.loanPaymentDay, calendar: calendar)
            let tag = "rata-\(number)"
            let label = "Rata \(number)/\(terms.months) · \(account.name)"
            if installment.principalCents > 0 {
                let outID = StableID.make(account.id, tag, "capitale-uscita")
                if try !exists(outID, in: context) {
                    insertTransfer(
                        outID: outID,
                        inID: StableID.make(account.id, tag, "capitale-entrata"),
                        group: StableID.make(account.id, tag, "gruppo"),
                        from: payer,
                        to: account.id,
                        cents: installment.principalCents,
                        date: date,
                        title: label,
                        notes: "Quota capitale. Debito residuo dopo la rata: \(Money.format(installment.residualCents)).",
                        source: .loanPrincipal,
                        ruleID: nil,
                        in: context
                    )
                }
            }
            if installment.interestCents > 0 {
                let interestID = StableID.make(account.id, tag, "interessi")
                if try !exists(interestID, in: context) {
                    let movement = Movement(
                        id: interestID,
                        kind: .expense,
                        amountCents: installment.interestCents,
                        accountID: payer,
                        categoryID: DefaultCategories.interestExpense,
                        date: date,
                        title: label,
                        notes: "Quota interessi (TAN \(Percent.format(basisPoints: terms.rateBasisPoints)))."
                    )
                    movement.autoSource = .loanInterest
                    context.insert(movement)
                }
            }
            created += 1
        }
        account.loanInstallmentsDone = due
        try context.save()
        return created
    }

    // MARK: Utilità

    static func insertTransfer(
        outID: UUID,
        inID: UUID,
        group: UUID,
        from: UUID?,
        to: UUID?,
        cents: Int,
        date: Date,
        title: String,
        notes: String,
        source: AutoSource,
        ruleID: UUID?,
        in context: ModelContext
    ) {
        let outgoing = Movement(id: outID, kind: .transferOut, amountCents: cents, accountID: from, categoryID: nil, date: date, title: title, notes: notes, transferGroupID: group)
        let incoming = Movement(id: inID, kind: .transferIn, amountCents: cents, accountID: to, categoryID: nil, date: date, title: title, notes: notes, transferGroupID: group)
        for leg in [outgoing, incoming] {
            leg.autoSource = source
            leg.recurringRuleID = ruleID
            context.insert(leg)
        }
    }

    private static func exists(_ id: UUID, in context: ModelContext) throws -> Bool {
        let target = id
        var descriptor = FetchDescriptor<Movement>(predicate: #Predicate<Movement> { $0.id == target })
        descriptor.fetchLimit = 1
        return try context.fetchCount(descriptor) > 0
    }

}

/// Formattazione dei tassi percentuali.
enum Percent {
    /// 600 → "6%", 525 → "5,25%".
    static func format(basisPoints: Int) -> String {
        let units = basisPoints / 100
        let fraction = abs(basisPoints % 100)
        if fraction == 0 { return "\(units)%" }
        let decimals = fraction % 10 == 0 ? String(fraction / 10) : (fraction < 10 ? "0\(fraction)" : String(fraction))
        return "\(units),\(decimals)%"
    }

    /// Fattore di crescita con 4 decimali: 1.0617 → "1,0617".
    static func factor(_ value: Double, digits: Int = 4) -> String {
        value.formatted(.number.precision(.fractionLength(digits)).locale(.pocket).grouping(.never))
    }

    /// Variazione da un fattore: 1,0617 → "+6,17%".
    static func change(fromFactor factor: Double, digits: Int = 1) -> String {
        let percent = (factor - 1) * 100
        let text = abs(percent).formatted(.number.precision(.fractionLength(digits)).locale(.pocket))
        return (percent < 0 ? "−" : "+") + text + "%"
    }

    /// Tasso in centesimi di punto da un testo ("6" → 600, "5,25" → 525).
    static func parseBasisPoints(_ text: String) -> Int? {
        guard let value = Money.parseCents(text), value >= 0 else { return nil }
        return value
    }
}
