import Foundation
import SwiftData

struct CategoryDraft: Equatable {
    var name: String
    var iconName: String
    var colorHex: String
    var kind: CategoryKind
    /// Regola 50/30/20 (solo uscite). Nil = scelta automatica.
    var spendingGroup: SpendingGroup? = nil
}

/// Gestione delle categorie personalizzate.
@MainActor
enum CategoryService {

    @discardableResult
    static func create(_ draft: CategoryDraft, in context: ModelContext) throws -> MovementCategory {
        let name = draft.name.trimmed
        guard !name.isEmpty else { throw PocketError.emptyName }
        let kindRaw = draft.kind.rawValue
        let sameKind = try context.fetch(FetchDescriptor<MovementCategory>(predicate: #Predicate<MovementCategory> { $0.kindRaw == kindRaw }))
        // Le nuove categorie vanno prima di "Altro" (che ha ordine 100).
        let customOrders = sameKind.filter { !$0.isFallback }.map(\.sortOrder)
        let nextOrder = min((customOrders.max() ?? -1) + 1, 99)
        let category = MovementCategory(
            name: name,
            iconName: draft.iconName,
            colorHex: draft.colorHex,
            kind: draft.kind,
            sortOrder: nextOrder
        )
        if draft.kind == .expense, let group = draft.spendingGroup {
            category.spendingGroup = group
        }
        context.insert(category)
        try context.save()
        return category
    }

    /// Nome, icona e colore sono modificabili anche per le categorie predefinite.
    static func update(_ category: MovementCategory, with draft: CategoryDraft, in context: ModelContext) throws {
        let name = draft.name.trimmed
        guard !name.isEmpty else { throw PocketError.emptyName }
        category.name = name
        category.iconName = draft.iconName
        category.colorHex = draft.colorHex
        if category.kind == .expense, let group = draft.spendingGroup {
            category.spendingGroup = group
        }
        try context.save()
    }

    static func usage(of category: MovementCategory, in context: ModelContext) -> (movements: Int, budgets: Int) {
        let target: UUID? = category.id
        let movements = (try? context.fetchCount(FetchDescriptor<Movement>(predicate: #Predicate<Movement> { $0.categoryID == target }))) ?? 0
        let budgets = (try? context.fetchCount(FetchDescriptor<Budget>(predicate: #Predicate<Budget> { $0.categoryID == target }))) ?? 0
        return (movements, budgets)
    }

    /// Elimina una categoria personalizzata: i suoi movimenti passano ad "Altro"
    /// (o "Altre entrate") e i budget collegati vengono eliminati.
    static func delete(_ category: MovementCategory, in context: ModelContext) throws {
        guard !category.isDefault else { throw PocketError.protectedCategory }
        let target: UUID? = category.id
        let fallback = DefaultCategories.fallbackID(for: category.kind)
        let movements = try context.fetch(FetchDescriptor<Movement>(predicate: #Predicate<Movement> { $0.categoryID == target }))
        let now = Date()
        for movement in movements {
            movement.categoryID = fallback
            movement.updatedAt = now
        }
        let budgets = try context.fetch(FetchDescriptor<Budget>(predicate: #Predicate<Budget> { $0.categoryID == target }))
        for budget in budgets { context.delete(budget) }
        // Anche i movimenti ricorrenti passano ad "Altro".
        let rules = try context.fetch(FetchDescriptor<RecurringRule>(predicate: #Predicate<RecurringRule> { $0.categoryID == target }))
        for rule in rules { rule.categoryID = fallback }
        context.delete(category)
        try context.save()
    }
}
