import Foundation
import Testing
import SwiftData
@testable import Pocket

@Suite("Budget: regole di calcolo")
struct BudgetEngineTests {
    let november = MonthKey(year: 2026, month: 11)

    @Test("Periodo di validità")
    func applies() {
        let recurring = TestBudget(categoryID: nil, limitCents: 100_00, startMonthRaw: 202609)
        #expect(recurring.applies(to: november))
        #expect(!recurring.applies(to: MonthKey(year: 2026, month: 8)))

        let single = TestBudget(categoryID: nil, limitCents: 100_00, startMonthRaw: 202611, repeatsMonthly: false)
        #expect(single.applies(to: november))
        #expect(!single.applies(to: november.next))

        let stopped = TestBudget(categoryID: nil, limitCents: 100_00, startMonthRaw: 202601, endMonthRaw: 202610)
        #expect(stopped.applies(to: MonthKey(year: 2026, month: 10)))
        #expect(!stopped.applies(to: november))

        #expect(recurring.overlaps(startMonthRaw: 202701, lastMonthRaw: nil))
        #expect(!stopped.overlaps(startMonthRaw: 202611, lastMonthRaw: nil))
    }

    @Test("Avviso vicino al limite e superamento", arguments: [
        (50_00, BudgetLevel.normal),
        (79_00, BudgetLevel.normal),
        (80_00, BudgetLevel.warning),
        (100_00, BudgetLevel.warning),
        (100_01, BudgetLevel.exceeded),
    ])
    func levels(spent: Int, expected: BudgetLevel) {
        #expect(BudgetStatus(limitCents: 100_00, spentCents: spent).level == expected)
    }

    @Test("Importo rimanente e superato")
    func remaining() {
        let ok = BudgetStatus(limitCents: 150_00, spentCents: 62_00)
        #expect(ok.remainingCents == 88_00)
        #expect(ok.overspentCents == 0)
        let over = BudgetStatus(limitCents: 150_00, spentCents: 170_00)
        #expect(over.remainingCents == -20_00)
        #expect(over.overspentCents == 20_00)
    }

    @Test("Lo speso considera solo le uscite della categoria e del mese")
    func spent() {
        let food = UUID()
        let other = UUID()
        let movements = [
            TestMovement(amountCents: 30_00, kind: .expense, date: makeDate(2026, 11, 2), categoryID: food),
            TestMovement(amountCents: 20_00, kind: .expense, date: makeDate(2026, 11, 3), categoryID: other),
            TestMovement(amountCents: 99_00, kind: .income, date: makeDate(2026, 11, 3), categoryID: food),
            TestMovement(amountCents: 77_00, kind: .transferOut, date: makeDate(2026, 11, 4)),
            TestMovement(amountCents: 40_00, kind: .expense, date: makeDate(2026, 10, 30), categoryID: food),
        ]
        #expect(BudgetEngine.spentCents(categoryID: food, movements: movements, month: november) == 30_00)
        #expect(BudgetEngine.spentCents(categoryID: nil, movements: movements, month: november) == 50_00)
        // A dicembre il budget riparte da zero.
        #expect(BudgetEngine.spentCents(categoryID: food, movements: movements, month: november.next) == 0)
    }
}

@Suite("Budget: gestione")
@MainActor
struct BudgetServiceTests {
    let store: TestStore
    let november = MonthKey(year: 2026, month: 11)

    init() throws {
        store = try TestStore()
    }

    @Test("Creazione e conflitti")
    func createAndConflict() throws {
        let draft = BudgetDraft(accountID: store.checking.id, categoryID: DefaultCategories.food, limitCents: 150_00, repeatsMonthly: true, startMonth: november)
        try BudgetService.create(draft, in: store.context)
        #expect(throws: PocketError.budgetConflict) {
            try BudgetService.create(draft, in: store.context)
        }
        // Stessa categoria ma su un altro conto: consentito (i conti sono indipendenti).
        var otherAccount = draft
        otherAccount.accountID = store.cash.id
        try BudgetService.create(otherAccount, in: store.context)
        #expect(throws: PocketError.invalidAmount) {
            try BudgetService.create(BudgetDraft(accountID: store.checking.id, categoryID: nil, limitCents: 0, repeatsMonthly: true, startMonth: november), in: store.context)
        }
    }

    @Test("Modificare un budget non altera i mesi precedenti")
    func updateKeepsHistory() throws {
        let september = MonthKey(year: 2026, month: 9)
        let budget = try BudgetService.create(BudgetDraft(accountID: store.checking.id, categoryID: DefaultCategories.food, limitCents: 150_00, repeatsMonthly: true, startMonth: september), in: store.context)
        var draft = BudgetDraft(accountID: store.checking.id, categoryID: DefaultCategories.food, limitCents: 200_00, repeatsMonthly: true, startMonth: september)
        draft.limitCents = 200_00
        let replacement = try BudgetService.update(budget, with: draft, effectiveFrom: november, in: store.context)

        #expect(replacement.id != budget.id)
        #expect(budget.applies(to: MonthKey(year: 2026, month: 10)))
        #expect(!budget.applies(to: november))
        #expect(budget.limitCents == 150_00)
        #expect(replacement.applies(to: november))
        #expect(replacement.limitCents == 200_00)
    }

    @Test("Interrompere un budget ricorrente")
    func stop() throws {
        let budget = try BudgetService.create(BudgetDraft(accountID: store.checking.id, categoryID: nil, limitCents: 500_00, repeatsMonthly: true, startMonth: MonthKey(year: 2026, month: 1)), in: store.context)
        try BudgetService.stop(budget, from: november, in: store.context)
        #expect(budget.applies(to: MonthKey(year: 2026, month: 10)))
        #expect(!budget.applies(to: november))
    }

    @Test("Lo stato del budget si aggiorna con i movimenti")
    func statusFollowsMovements() throws {
        let budget = try BudgetService.create(BudgetDraft(accountID: store.checking.id, categoryID: DefaultCategories.food, limitCents: 100_00, repeatsMonthly: true, startMonth: november), in: store.context)
        let movement = try store.expense(85_00, on: makeDate(2026, 11, 5))
        var status = try BudgetEngine.status(of: budget, movements: store.movements(of: store.checking), month: november)
        #expect(status.level == .warning)

        var draft = MovementDraft(kind: .expense, amountCents: 120_00, accountID: store.checking.id, categoryID: DefaultCategories.food, date: movement.date)
        draft.title = "Spesa grande"
        try MovementService.update(movement, with: draft, in: store.context)
        status = try BudgetEngine.status(of: budget, movements: store.movements(of: store.checking), month: november)
        #expect(status.level == .exceeded)
        #expect(status.overspentCents == 20_00)

        // Le spese di un altro conto non toccano questo budget.
        try store.expense(500_00, on: makeDate(2026, 11, 6), account: store.cash)
        status = try BudgetEngine.status(of: budget, movements: store.movements(of: store.checking), month: november)
        #expect(status.spentCents == 120_00)
    }
}
