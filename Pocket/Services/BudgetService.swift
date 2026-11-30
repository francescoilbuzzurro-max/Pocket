import Foundation
import SwiftData

struct BudgetDraft: Equatable {
    var accountID: UUID
    /// nil = budget complessivo su tutte le uscite del conto.
    var categoryID: UUID?
    var limitCents: Int
    var repeatsMonthly: Bool
    var startMonth: MonthKey
}

/// Gestione dei budget mensili. Ogni budget appartiene a un solo conto.
@MainActor
enum BudgetService {

    @discardableResult
    static func create(_ draft: BudgetDraft, in context: ModelContext) throws -> Budget {
        try validate(draft)
        try checkConflicts(for: draft, excluding: [], in: context)
        let budget = Budget(
            accountID: draft.accountID,
            categoryID: draft.categoryID,
            limitCents: draft.limitCents,
            startMonth: draft.startMonth,
            repeatsMonthly: draft.repeatsMonthly
        )
        context.insert(budget)
        try context.save()
        return budget
    }

    /// Modifica un budget a partire dal mese indicato.
    ///
    /// Se il budget era già attivo nei mesi precedenti, quei mesi conservano il limite
    /// originale: il budget viene "chiuso" al mese precedente e ne viene creato uno nuovo.
    @discardableResult
    static func update(_ budget: Budget, with draft: BudgetDraft, effectiveFrom month: MonthKey, in context: ModelContext) throws -> Budget {
        try validate(draft)
        let startedBefore = budget.startMonthRaw < month.rawValue
        let changed = budget.limitCents != draft.limitCents
            || budget.categoryID != draft.categoryID
            || budget.repeatsMonthly != draft.repeatsMonthly

        if startedBefore && changed && budget.applies(to: month) {
            var newDraft = draft
            newDraft.startMonth = month
            try checkConflicts(for: newDraft, excluding: [budget.id], in: context)
            budget.endMonthRaw = month.previous.rawValue
            let replacement = Budget(
                accountID: newDraft.accountID,
                categoryID: newDraft.categoryID,
                limitCents: newDraft.limitCents,
                startMonth: month,
                repeatsMonthly: newDraft.repeatsMonthly
            )
            context.insert(replacement)
            try context.save()
            return replacement
        }

        try checkConflicts(for: draft, excluding: [budget.id], in: context)
        budget.categoryID = draft.categoryID
        budget.limitCents = draft.limitCents
        budget.repeatsMonthly = draft.repeatsMonthly
        if !startedBefore { budget.startMonthRaw = draft.startMonth.rawValue }
        if !draft.repeatsMonthly { budget.endMonthRaw = nil }
        try context.save()
        return budget
    }

    /// Interrompe un budget ricorrente dal mese indicato (lo storico precedente resta visibile).
    /// Se il budget inizia proprio in quel mese, viene eliminato.
    static func stop(_ budget: Budget, from month: MonthKey, in context: ModelContext) throws {
        if budget.repeatsMonthly && budget.startMonthRaw < month.rawValue {
            budget.endMonthRaw = month.previous.rawValue
        } else {
            context.delete(budget)
        }
        try context.save()
    }

    /// Elimina il budget e tutto il suo storico.
    static func deleteEntirely(_ budget: Budget, in context: ModelContext) throws {
        context.delete(budget)
        try context.save()
    }

    // MARK: Regole

    static func validate(_ draft: BudgetDraft) throws {
        guard draft.limitCents > 0, draft.limitCents <= Money.maxCents else { throw PocketError.invalidAmount }
    }

    /// Impedisce due budget per la stessa categoria dello stesso conto nello stesso mese.
    static func checkConflicts(for draft: BudgetDraft, excluding excludedIDs: Set<UUID>, in context: ModelContext) throws {
        let account: UUID? = draft.accountID
        let existing = try context.fetch(FetchDescriptor<Budget>(predicate: #Predicate<Budget> { $0.accountID == account }))
        let draftStart = draft.startMonth.rawValue
        let draftLast: Int? = draft.repeatsMonthly ? nil : draftStart
        let conflict = existing.contains { budget in
            !excludedIDs.contains(budget.id)
                && budget.categoryID == draft.categoryID
                && budget.overlaps(startMonthRaw: draftStart, lastMonthRaw: draftLast)
        }
        if conflict { throw PocketError.budgetConflict }
    }
}
