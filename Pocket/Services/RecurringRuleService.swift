import Foundation
import SwiftData

/// Dati di un movimento ricorrente da creare o modificare.
struct RecurringRuleDraft: Equatable {
    var kind: RecurringKind
    var amountCents: Int
    var accountID: UUID?
    var toAccountID: UUID?
    var categoryID: UUID?
    var title: String = ""
    var notes: String = ""
    /// Data della prima registrazione: il giorno del mese resta lo stesso ogni mese.
    var firstDate: Date
    /// Ultimo mese incluso (nil = senza scadenza).
    var endMonth: MonthKey?
}

/// Gestione dei movimenti ricorrenti (spese fisse, abbonamenti, stipendio…).
@MainActor
enum RecurringRuleService {

    @discardableResult
    static func create(_ draft: RecurringRuleDraft, in context: ModelContext, now: Date = Date(), calendar: Calendar = .pocket) throws -> RecurringRule {
        try validate(draft)
        let rule = RecurringRule(
            kind: draft.kind,
            accountID: draft.accountID,
            toAccountID: draft.kind == .transfer ? draft.toAccountID : nil,
            categoryID: draft.kind == .transfer ? nil : draft.categoryID,
            amountCents: draft.amountCents,
            title: draft.title.trimmed,
            notes: draft.notes.trimmed,
            dayOfMonth: calendar.component(.day, from: draft.firstDate),
            startMonth: MonthKey(date: draft.firstDate, calendar: calendar),
            endMonth: draft.endMonth
        )
        context.insert(rule)
        try context.save()
        // Se la prima data è già arrivata, il movimento viene registrato subito.
        AutomationService.run(in: context, now: now, calendar: calendar)
        return rule
    }

    /// Rende ricorrente un movimento appena registrato a mano: il movimento resta quello
    /// del primo mese e dal mese successivo Pocket lo registra da solo.
    @discardableResult
    static func createRepeating(_ draft: RecurringRuleDraft, linking movements: [Movement], in context: ModelContext, calendar: Calendar = .pocket) throws -> RecurringRule {
        try validate(draft)
        let firstMonth = MonthKey(date: draft.firstDate, calendar: calendar)
        let rule = RecurringRule(
            kind: draft.kind,
            accountID: draft.accountID,
            toAccountID: draft.kind == .transfer ? draft.toAccountID : nil,
            categoryID: draft.kind == .transfer ? nil : draft.categoryID,
            amountCents: draft.amountCents,
            title: draft.title.trimmed,
            notes: draft.notes.trimmed,
            dayOfMonth: calendar.component(.day, from: draft.firstDate),
            startMonth: firstMonth,
            endMonth: draft.endMonth,
            lastGeneratedMonthRaw: firstMonth.rawValue
        )
        context.insert(rule)
        for movement in movements {
            movement.recurringRuleID = rule.id
        }
        try context.save()
        return rule
    }

    /// Le modifiche valgono per i prossimi mesi: i movimenti già registrati non cambiano.
    static func update(_ rule: RecurringRule, with draft: RecurringRuleDraft, in context: ModelContext, now: Date = Date(), calendar: Calendar = .pocket) throws {
        try validate(draft)
        rule.kind = draft.kind
        rule.amountCents = draft.amountCents
        rule.accountID = draft.accountID
        rule.toAccountID = draft.kind == .transfer ? draft.toAccountID : nil
        rule.categoryID = draft.kind == .transfer ? nil : draft.categoryID
        rule.title = draft.title.trimmed
        rule.notes = draft.notes.trimmed
        rule.dayOfMonth = calendar.component(.day, from: draft.firstDate)
        rule.startMonthRaw = MonthKey(date: draft.firstDate, calendar: calendar).rawValue
        rule.endMonthRaw = draft.endMonth?.rawValue
        try context.save()
        AutomationService.run(in: context, now: now, calendar: calendar)
    }

    /// Pausa e ripresa. Alla ripresa i mesi saltati NON vengono recuperati:
    /// si riparte dalla prossima scadenza.
    static func setActive(_ rule: RecurringRule, _ active: Bool, in context: ModelContext, now: Date = Date(), calendar: Calendar = .pocket) throws {
        guard rule.isActive != active else { return }
        if active {
            let current = MonthKey(date: now, calendar: calendar)
            let thisMonth = RecurrenceEngine.occurrenceDate(day: rule.dayOfMonth, in: current, calendar: calendar)
            let skipThrough = RecurrenceEngine.isDue(thisMonth, now: now, calendar: calendar) ? current : current.previous
            rule.lastGeneratedMonthRaw = max(rule.lastGeneratedMonthRaw, skipThrough.rawValue)
        }
        rule.isActive = active
        try context.save()
    }

    /// Elimina la regola. I movimenti già registrati restano.
    static func delete(_ rule: RecurringRule, in context: ModelContext) throws {
        context.delete(rule)
        try context.save()
    }

    static func validate(_ draft: RecurringRuleDraft) throws {
        guard draft.amountCents > 0, draft.amountCents <= Money.maxCents else { throw PocketError.invalidAmount }
        guard let from = draft.accountID else { throw PocketError.missingAccount }
        switch draft.kind {
        case .transfer:
            guard let to = draft.toAccountID else { throw PocketError.missingAccount }
            guard to != from else { throw PocketError.sameAccount }
        case .expense, .income:
            guard draft.categoryID != nil else { throw PocketError.missingCategory }
        }
        if let end = draft.endMonth, end < MonthKey(date: draft.firstDate) {
            throw PocketError.invalidPeriod
        }
    }
}
