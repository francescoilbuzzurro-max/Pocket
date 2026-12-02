import Foundation
import SwiftData
@testable import Pocket

/// Movimento "semplice" per testare la logica di calcolo senza database.
struct TestMovement: MovementRecord {
    var amountCents: Int
    var kind: MovementKind
    var date: Date
    var categoryID: UUID? = nil
    var autoSourceRaw: String = ""
    var recurringRuleID: UUID? = nil
}

/// Budget "semplice" per testare la logica dei budget senza database.
struct TestBudget: BudgetRecord {
    var categoryID: UUID?
    var limitCents: Int
    var startMonthRaw: Int
    var endMonthRaw: Int? = nil
    var repeatsMonthly: Bool = true
}

/// Data nel calendario usato dall'app.
func makeDate(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
    Calendar.pocket.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
}

/// Database in memoria con categorie predefinite e due conti di prova.
@MainActor
struct TestStore {
    let container: ModelContainer
    let context: ModelContext
    let checking: Account
    let cash: Account

    init(initialChecking: Int = 1_000_00, initialCash: Int = 50_00) throws {
        container = DataStoreController.makeInMemoryContainer()
        context = container.mainContext
        try DataMaintenance.ensureDefaultCategories(in: context)
        checking = try AccountService.create(AccountDraft(name: "Conto", iconName: "building.columns.fill", colorHex: "#4F46E5", initialBalanceCents: initialChecking), in: context)
        cash = try AccountService.create(AccountDraft(name: "Contanti", iconName: "banknote.fill", colorHex: "#16A34A", initialBalanceCents: initialCash), in: context)
    }

    func movements(of account: Account) throws -> [Movement] {
        let target: UUID? = account.id
        return try context.fetch(FetchDescriptor<Movement>(predicate: #Predicate<Movement> { $0.accountID == target }))
    }

    func balance(of account: Account) throws -> Int {
        try FinanceEngine.balance(initialCents: account.initialBalanceCents, movements: movements(of: account))
    }

    func allMovements() throws -> [Movement] {
        try context.fetch(FetchDescriptor<Movement>())
    }

    @discardableResult
    func expense(_ cents: Int, on date: Date, account: Account? = nil, category: UUID = DefaultCategories.food, title: String = "Spesa") throws -> Movement {
        try MovementService.create(MovementDraft(kind: .expense, amountCents: cents, accountID: (account ?? checking).id, categoryID: category, date: date, title: title), in: context)
    }

    @discardableResult
    func income(_ cents: Int, on date: Date, account: Account? = nil, category: UUID = DefaultCategories.salary, title: String = "Entrata") throws -> Movement {
        try MovementService.create(MovementDraft(kind: .income, amountCents: cents, accountID: (account ?? checking).id, categoryID: category, date: date, title: title), in: context)
    }
}
