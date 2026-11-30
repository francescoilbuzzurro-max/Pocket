import Foundation
import SwiftData

struct AccountDraft: Equatable {
    var name: String
    var iconName: String
    var colorHex: String
    var initialBalanceCents: Int
    var details: String = ""
}

/// Creazione, modifica ed eliminazione dei conti.
@MainActor
enum AccountService {

    @discardableResult
    static func create(_ draft: AccountDraft, in context: ModelContext) throws -> Account {
        let name = draft.name.trimmed
        guard !name.isEmpty else { throw PocketError.emptyName }
        guard abs(draft.initialBalanceCents) <= Money.maxCents else { throw PocketError.invalidAmount }
        let existing = try context.fetch(FetchDescriptor<Account>())
        let nextOrder = (existing.map(\.sortOrder).max() ?? -1) + 1
        let account = Account(
            name: name,
            iconName: draft.iconName,
            colorHex: draft.colorHex,
            initialBalanceCents: draft.initialBalanceCents,
            details: draft.details.trimmed,
            sortOrder: nextOrder
        )
        context.insert(account)
        try context.save()
        return account
    }

    static func update(_ account: Account, with draft: AccountDraft, in context: ModelContext) throws {
        let name = draft.name.trimmed
        guard !name.isEmpty else { throw PocketError.emptyName }
        guard abs(draft.initialBalanceCents) <= Money.maxCents else { throw PocketError.invalidAmount }
        account.name = name
        account.iconName = draft.iconName
        account.colorHex = draft.colorHex
        account.initialBalanceCents = draft.initialBalanceCents
        account.details = draft.details.trimmed
        try context.save()
    }

    /// Quanti movimenti e budget verrebbero eliminati insieme al conto.
    static func deletionImpact(of account: Account, in context: ModelContext) -> (movements: Int, budgets: Int) {
        let target: UUID? = account.id
        let movements = (try? context.fetchCount(FetchDescriptor<Movement>(predicate: #Predicate<Movement> { $0.accountID == target }))) ?? 0
        let budgets = (try? context.fetchCount(FetchDescriptor<Budget>(predicate: #Predicate<Budget> { $0.accountID == target }))) ?? 0
        return (movements, budgets)
    }

    /// Elimina il conto con tutti i suoi movimenti e budget.
    ///
    /// Le operazioni dei trasferimenti che si trovano in ALTRI conti vengono mantenute:
    /// il denaro è stato davvero spostato, quindi il saldo degli altri conti non cambia.
    static func delete(_ account: Account, in context: ModelContext) throws {
        let target: UUID? = account.id
        let movements = try context.fetch(FetchDescriptor<Movement>(predicate: #Predicate<Movement> { $0.accountID == target }))
        for movement in movements { context.delete(movement) }
        let budgets = try context.fetch(FetchDescriptor<Budget>(predicate: #Predicate<Budget> { $0.accountID == target }))
        for budget in budgets { context.delete(budget) }
        context.delete(account)
        try context.save()
    }
}
