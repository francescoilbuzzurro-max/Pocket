import Foundation
import Testing
import SwiftData
@testable import Pocket

@Suite("Persistenza, backup e dati dimostrativi")
@MainActor
struct PersistenceTests {

    @Test("I dati restano salvati dopo la chiusura dell'archivio")
    func dataSurvivesReopening() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "PocketTest-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Test.store")
        let schema = DataStoreController.schema

        var accountID: UUID?
        do {
            let container = try ModelContainer(for: schema, configurations: [ModelConfiguration("Test", schema: schema, url: url, cloudKitDatabase: .none)])
            let context = container.mainContext
            let account = try AccountService.create(AccountDraft(name: "Persistente", iconName: "banknote.fill", colorHex: "#16A34A", initialBalanceCents: 10_00), in: context)
            try MovementService.create(MovementDraft(kind: .income, amountCents: 5_00, accountID: account.id, categoryID: DefaultCategories.salary, date: makeDate(2026, 11, 1)), in: context)
            accountID = account.id
        }

        let reopened = try ModelContainer(for: schema, configurations: [ModelConfiguration("Test", schema: schema, url: url, cloudKitDatabase: .none)])
        let accounts = try reopened.mainContext.fetch(FetchDescriptor<Account>())
        let movements = try reopened.mainContext.fetch(FetchDescriptor<Movement>())
        #expect(accounts.count == 1)
        #expect(accounts.first?.id == accountID)
        #expect(movements.count == 1)
        #expect(FinanceEngine.balance(initialCents: accounts[0].initialBalanceCents, movements: movements) == 15_00)
    }

    @Test("Categorie predefinite: create una sola volta, duplicati uniti")
    func defaultCategories() throws {
        let container = DataStoreController.makeInMemoryContainer()
        let context = container.mainContext
        try DataMaintenance.ensureDefaultCategories(in: context)
        try DataMaintenance.ensureDefaultCategories(in: context)
        #expect(try context.fetchCount(FetchDescriptor<MovementCategory>()) == DefaultCategories.all.count)

        // Simula la stessa categoria arrivata da iCloud, già personalizzata e più vecchia.
        let synced = MovementCategory(id: DefaultCategories.food, name: "Spesa", iconName: "cart.fill", colorHex: "#000000", kind: .expense, isDefault: true, createdAt: Date(timeIntervalSince1970: 0))
        context.insert(synced)
        try context.save()

        let removed = try DataMaintenance.removeDuplicateCategories(in: context)
        #expect(removed == 1)
        let food = try context.fetch(FetchDescriptor<MovementCategory>()).filter { $0.id == DefaultCategories.food }
        #expect(food.count == 1)
        #expect(food.first?.name == "Spesa")
        #expect(try context.fetchCount(FetchDescriptor<MovementCategory>()) == DefaultCategories.all.count)
    }

    @Test("Backup JSON: esportazione e reimportazione senza duplicati")
    func jsonRoundTrip() throws {
        let source = try TestStore()
        try source.income(1_000_00, on: makeDate(2026, 11, 1))
        try source.expense(123_45, on: makeDate(2026, 11, 2), title: "Cena; con \"amici\"")
        try MovementService.createTransfer(TransferDraft(fromAccountID: source.checking.id, toAccountID: source.cash.id, amountCents: 50_00, date: makeDate(2026, 11, 3)), in: source.context)
        try BudgetService.create(BudgetDraft(accountID: source.checking.id, categoryID: DefaultCategories.food, limitCents: 200_00, repeatsMonthly: true, startMonth: MonthKey(year: 2026, month: 11)), in: source.context)
        let data = try BackupService.jsonData(from: source.context)

        let destination = DataStoreController.makeInMemoryContainer()
        let context = destination.mainContext
        let first = try BackupService.importBackup(data, into: context)
        #expect(first.inserted > 0)
        let second = try BackupService.importBackup(data, into: context)
        #expect(second.inserted == 0)

        #expect(try context.fetchCount(FetchDescriptor<Account>()) == 2)
        #expect(try context.fetchCount(FetchDescriptor<Movement>()) == 4)
        #expect(try context.fetchCount(FetchDescriptor<Budget>()) == 1)

        let target: UUID? = source.checking.id
        let restored = try context.fetch(FetchDescriptor<Movement>(predicate: #Predicate<Movement> { $0.accountID == target }))
        let expectedBalance = try source.balance(of: source.checking)
        #expect(FinanceEngine.balance(initialCents: source.checking.initialBalanceCents, movements: restored) == expectedBalance)
    }

    @Test("Un file non valido non viene importato")
    func invalidBackup() throws {
        let container = DataStoreController.makeInMemoryContainer()
        #expect(throws: PocketError.invalidBackup) {
            try BackupService.importBackup(Data("{\"ciao\": 1}".utf8), into: container.mainContext)
        }
    }

    @Test("Esportazione CSV")
    func csvExport() {
        let accountID = UUID()
        let movement = MovementDTO(id: UUID(), accountID: accountID, categoryID: nil, kind: MovementKind.expense.rawValue, amountCents: 12_50, date: makeDate(2026, 11, 30, hour: 14), title: "Pizza; bibite", notes: "Con \"Marco\"", transferGroupID: nil, createdAt: Date(), updatedAt: Date())
        let text = BackupService.csvText(movements: [movement], accounts: [accountID: "Contanti"], categories: [:])
        let lines = text.replacingOccurrences(of: "\u{FEFF}", with: "").components(separatedBy: "\r\n")
        #expect(lines[0].hasPrefix("Data;Ora;Conto;Tipo"))
        #expect(lines[1].hasPrefix("2026-11-30;14:00;Contanti;Uscita;"))
        #expect(lines[1].contains("\"Pizza; bibite\""))
        #expect(lines[1].contains("\"Con \"\"Marco\"\"\""))
        #expect(lines[1].contains(";-12,50;"))
    }

    @Test("Dati dimostrativi realistici e riproducibili")
    func demoData() throws {
        let now = makeDate(2026, 11, 30, hour: 18)
        let first = DemoDataGenerator.makeBackup(now: now)
        let second = DemoDataGenerator.makeBackup(now: now)
        #expect(first == second)
        #expect(first.accounts.count == 5)
        #expect(first.accounts.contains { $0.kind == AccountKind.deposit.rawValue })
        #expect(first.accounts.contains { $0.kind == AccountKind.loan.rawValue })
        #expect(first.recurringRules?.count == 7)
        #expect(!first.budgets.isEmpty)
        #expect(first.movements.allSatisfy { $0.date <= now })

        let months = Set(first.movements.map { MonthKey(date: $0.date) })
        #expect(months.count >= 6)

        // Ogni trasferimento ha due operazioni opposte con lo stesso importo e la stessa data.
        let transfers = Dictionary(grouping: first.movements.filter { $0.transferGroupID != nil }) { $0.transferGroupID! }
        #expect(!transfers.isEmpty)
        for (_, legs) in transfers {
            #expect(legs.count == 2)
            #expect(Set(legs.map(\.kind)) == [MovementKind.transferIn.rawValue, MovementKind.transferOut.rawValue])
            #expect(legs[0].amountCents == legs[1].amountCents)
            #expect(legs[0].date == legs[1].date)
        }

        let container = DataStoreController.makeInMemoryContainer()
        try DemoSeeder.seed(into: container.mainContext, now: now)
        #expect(try container.mainContext.fetchCount(FetchDescriptor<Account>()) == 5)
        #expect(try container.mainContext.fetchCount(FetchDescriptor<Movement>()) == first.movements.count)

        // Le regole registrano stipendio, affitto, interessi e rate dei mesi passati.
        let report = AutomationService.run(in: container.mainContext, now: now)
        #expect(report.recurring > 0)
        #expect(report.interest > 0)
        #expect(report.installments > 0)
        let again = AutomationService.run(in: container.mainContext, now: now)
        #expect(again.total == 0)
    }

    @Test("Preferenze dei widget salvate")
    func widgetPreferences() throws {
        let suite = "pocket-test-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let layout = HomeLayoutStore(defaults: defaults)
        #expect(layout.visibleKinds.first == .balance)
        #expect(!layout.isVisible(.comparison))
        layout.setVisible(.comparison, true)
        layout.setVisible(.recent, false)
        layout.move(fromOffsets: IndexSet(integer: 0), toOffset: layout.widgets.count)
        layout.updatePreferences { $0.recentCount = 8 }

        let reloaded = HomeLayoutStore(defaults: defaults)
        #expect(reloaded.isVisible(.comparison))
        #expect(!reloaded.isVisible(.recent))
        #expect(reloaded.widgets.last?.kind == .balance)
        #expect(reloaded.preferences.recentCount == 8)
        #expect(reloaded.widgets.count == HomeWidgetKind.allCases.count)
    }
}
