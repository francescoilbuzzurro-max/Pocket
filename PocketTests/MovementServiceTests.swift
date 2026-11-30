import Foundation
import Testing
import SwiftData
@testable import Pocket

@Suite("Movimenti e trasferimenti")
@MainActor
struct MovementServiceTests {
    let store: TestStore
    let november = MonthKey(year: 2026, month: 11)

    init() throws {
        store = try TestStore(initialChecking: 1_000_00, initialCash: 50_00)
    }

    @Test("Registrazione di entrate e uscite")
    func recordIncomeAndExpense() throws {
        try store.income(500_00, on: makeDate(2026, 11, 3))
        try store.expense(200_00, on: makeDate(2026, 11, 9))
        #expect(try store.balance(of: store.checking) == 1_300_00)

        let summary = try FinanceEngine.summary(movements: store.movements(of: store.checking), month: november)
        #expect(summary.incomeCents == 500_00)
        #expect(summary.expenseCents == 200_00)
        let stored = try store.movements(of: store.checking)
        #expect(stored.count == 2)
        #expect(stored.allSatisfy { $0.accountID == store.checking.id })
    }

    @Test("I conti sono indipendenti")
    func accountsAreIndependent() throws {
        try store.expense(30_00, on: makeDate(2026, 11, 3), account: store.cash)
        try store.income(100_00, on: makeDate(2026, 11, 4))
        #expect(try store.balance(of: store.cash) == 20_00)
        #expect(try store.balance(of: store.checking) == 1_100_00)
        #expect(try store.movements(of: store.cash).count == 1)
        #expect(try store.movements(of: store.checking).count == 1)
    }

    @Test("Modifica di un movimento: tutto viene ricalcolato")
    func editMovement() throws {
        let movement = try store.expense(40_00, on: makeDate(2026, 11, 10))
        #expect(try store.balance(of: store.checking) == 960_00)

        let draft = MovementDraft(kind: .income, amountCents: 60_00, accountID: store.cash.id, categoryID: DefaultCategories.gifts, date: makeDate(2026, 10, 2), title: "Regalo", notes: "Compleanno")
        try MovementService.update(movement, with: draft, in: store.context)

        #expect(try store.balance(of: store.checking) == 1_000_00)
        #expect(try store.balance(of: store.cash) == 110_00)
        #expect(movement.kind == .income)
        #expect(movement.notes == "Compleanno")
        #expect(movement.updatedAt >= movement.createdAt)
        let octoberIncome = try FinanceEngine.summary(movements: store.movements(of: store.cash), month: MonthKey(year: 2026, month: 10)).incomeCents
        #expect(octoberIncome == 60_00)
    }

    @Test("Eliminazione di un movimento")
    func deleteMovement() throws {
        let movement = try store.expense(40_00, on: makeDate(2026, 11, 10))
        try store.expense(10_00, on: makeDate(2026, 11, 11))
        try MovementService.delete(movement, in: store.context)
        #expect(try store.balance(of: store.checking) == 990_00)
        #expect(try store.movements(of: store.checking).count == 1)
    }

    @Test("Validazione")
    func validation() throws {
        #expect(throws: PocketError.invalidAmount) {
            try MovementService.create(MovementDraft(kind: .expense, amountCents: 0, accountID: store.checking.id, categoryID: DefaultCategories.food, date: Date()), in: store.context)
        }
        #expect(throws: PocketError.missingCategory) {
            try MovementService.create(MovementDraft(kind: .expense, amountCents: 1_00, accountID: store.checking.id, categoryID: nil, date: Date()), in: store.context)
        }
        #expect(throws: PocketError.missingAccount) {
            try MovementService.create(MovementDraft(kind: .income, amountCents: 1_00, accountID: nil, categoryID: DefaultCategories.salary, date: Date()), in: store.context)
        }
        #expect(throws: PocketError.sameAccount) {
            try MovementService.createTransfer(TransferDraft(fromAccountID: store.checking.id, toAccountID: store.checking.id, amountCents: 1_00, date: Date()), in: store.context)
        }
        #expect(try store.allMovements().isEmpty)
    }

    @Test("Un trasferimento crea due operazioni collegate")
    func createTransfer() throws {
        let legs = try MovementService.createTransfer(TransferDraft(fromAccountID: store.checking.id, toAccountID: store.cash.id, amountCents: 100_00, date: makeDate(2026, 11, 6), title: "Prelievo"), in: store.context)

        #expect(legs.outgoing.transferGroupID != nil)
        #expect(legs.outgoing.transferGroupID == legs.incoming.transferGroupID)
        #expect(legs.outgoing.kind == .transferOut)
        #expect(legs.incoming.kind == .transferIn)
        #expect(try store.balance(of: store.checking) == 900_00)
        #expect(try store.balance(of: store.cash) == 150_00)

        // Non conta come entrata o uscita nelle statistiche.
        let checkingSummary = try FinanceEngine.summary(movements: store.movements(of: store.checking), month: november)
        let cashSummary = try FinanceEngine.summary(movements: store.movements(of: store.cash), month: november)
        #expect(checkingSummary.expenseCents == 0)
        #expect(cashSummary.incomeCents == 0)
        #expect(checkingSummary.transferOutCents == 100_00)
        #expect(MovementService.counterpart(of: legs.outgoing, in: store.context)?.id == legs.incoming.id)
    }

    @Test("Modificare un trasferimento aggiorna entrambe le operazioni")
    func editTransfer() throws {
        let legs = try MovementService.createTransfer(TransferDraft(fromAccountID: store.checking.id, toAccountID: store.cash.id, amountCents: 100_00, date: makeDate(2026, 11, 6)), in: store.context)
        let groupID = try #require(legs.outgoing.transferGroupID)

        // Importo cambiato e direzione invertita.
        try MovementService.updateTransfer(groupID: groupID, with: TransferDraft(fromAccountID: store.cash.id, toAccountID: store.checking.id, amountCents: 20_00, date: makeDate(2026, 11, 8)), in: store.context)

        #expect(try store.balance(of: store.checking) == 1_020_00)
        #expect(try store.balance(of: store.cash) == 30_00)
        #expect(legs.outgoing.amountCents == 20_00)
        #expect(legs.incoming.amountCents == 20_00)
        #expect(legs.outgoing.date == legs.incoming.date)
        let accounts = MovementService.transferAccounts(of: legs.incoming, in: store.context)
        #expect(accounts.from == store.cash.id)
        #expect(accounts.to == store.checking.id)
    }

    @Test("Eliminare un trasferimento elimina entrambe le operazioni")
    func deleteTransfer() throws {
        let legs = try MovementService.createTransfer(TransferDraft(fromAccountID: store.checking.id, toAccountID: store.cash.id, amountCents: 100_00, date: makeDate(2026, 11, 6)), in: store.context)
        try MovementService.delete(legs.incoming, in: store.context)
        #expect(try store.allMovements().isEmpty)
        #expect(try store.balance(of: store.checking) == 1_000_00)
        #expect(try store.balance(of: store.cash) == 50_00)
    }

    @Test("Eliminare un conto conserva il saldo degli altri conti")
    func deleteAccountKeepsOtherBalances() throws {
        try MovementService.createTransfer(TransferDraft(fromAccountID: store.checking.id, toAccountID: store.cash.id, amountCents: 100_00, date: makeDate(2026, 11, 6)), in: store.context)
        try store.expense(10_00, on: makeDate(2026, 11, 7))
        try BudgetService.create(BudgetDraft(accountID: store.checking.id, categoryID: nil, limitCents: 100_00, repeatsMonthly: true, startMonth: november), in: store.context)

        let impact = AccountService.deletionImpact(of: store.checking, in: store.context)
        #expect(impact.movements == 2)
        #expect(impact.budgets == 1)

        try AccountService.delete(store.checking, in: store.context)
        #expect(try store.balance(of: store.cash) == 150_00)
        #expect(try store.allMovements().count == 1)
        #expect(try store.context.fetch(FetchDescriptor<Budget>()).isEmpty)
    }

    @Test("Eliminare una categoria personalizzata sposta i movimenti in «Altro»")
    func deleteCustomCategory() throws {
        let custom = try CategoryService.create(CategoryDraft(name: "Palestra", iconName: "dumbbell.fill", colorHex: "#22C55E", kind: .expense), in: store.context)
        let movement = try store.expense(45_00, on: makeDate(2026, 11, 2), category: custom.id)
        try BudgetService.create(BudgetDraft(accountID: store.checking.id, categoryID: custom.id, limitCents: 50_00, repeatsMonthly: true, startMonth: november), in: store.context)

        try CategoryService.delete(custom, in: store.context)
        #expect(movement.categoryID == DefaultCategories.otherExpense)
        #expect(try store.context.fetch(FetchDescriptor<Budget>()).isEmpty)
        #expect(try store.balance(of: store.checking) == 955_00)

        let defaultCategory = try #require(try store.context.fetch(FetchDescriptor<MovementCategory>()).first { $0.isDefault })
        #expect(throws: PocketError.protectedCategory) {
            try CategoryService.delete(defaultCategory, in: store.context)
        }
    }

    @Test("Saldo iniziale modificato: tutto viene ricalcolato")
    func editInitialBalance() throws {
        try store.expense(100_00, on: makeDate(2026, 11, 2))
        try AccountService.update(store.checking, with: AccountDraft(name: "Conto", iconName: "building.columns.fill", colorHex: "#4F46E5", initialBalanceCents: 2_000_00), in: store.context)
        #expect(try store.balance(of: store.checking) == 1_900_00)
        #expect(throws: PocketError.emptyName) {
            try AccountService.update(store.checking, with: AccountDraft(name: "   ", iconName: "x", colorHex: "#000000", initialBalanceCents: 0), in: store.context)
        }
    }
}
