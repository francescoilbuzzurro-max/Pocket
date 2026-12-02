import Foundation
import SwiftData

/// Generatore di numeri casuali deterministico (SplitMix64): i dati dimostrativi
/// sono sempre gli stessi, così anteprime e test sono riproducibili.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// Crea dati dimostrativi realistici: cinque conti (tra cui un conto deposito e un
/// prestito), alcuni mesi di movimenti, trasferimenti, movimenti ricorrenti,
/// una categoria personalizzata e alcuni budget.
///
/// Stipendio, affitto, abbonamenti, accantonamento, interessi e rate NON sono nel
/// backup: li registra `AutomationService` dalle regole, esattamente come nell'uso reale.
///
/// I dati vengono inseriti SOLO nell'archivio dimostrativo (vedi `DataStoreController`).
enum DemoDataGenerator {
    static let checkingID = demoID("0001")
    static let cashID = demoID("0002")
    static let savingsID = demoID("0003")
    static let prepaidID = demoID("0004")
    static let loanID = demoID("0005")
    static let petsCategoryID = demoID("00C1")

    static func makeBackup(now: Date = Date(), months: Int = 7, calendar: Calendar = .pocket) -> PocketBackup {
        var rng = SeededGenerator(seed: 2026_11_30)
        let currentMonth = MonthKey(date: now, calendar: calendar)
        let firstMonth = currentMonth.adding(months: -(max(1, months) - 1))
        let accountsCreatedAt = firstMonth.startDate(calendar: calendar).addingTimeInterval(-3600)

        let loanStart = calendar.date(from: DateComponents(year: firstMonth.year, month: firstMonth.month, day: 3, hour: 10)) ?? accountsCreatedAt

        var savings = AccountDTO(id: savingsID, name: "Risparmi", iconName: "chart.line.uptrend.xyaxis", colorHex: "#F59E0B", initialBalanceCents: 3_000_00, details: "Conto deposito per imprevisti e vacanze", sortOrder: 2, createdAt: accountsCreatedAt)
        savings.kind = AccountKind.deposit.rawValue
        savings.depositRateBasisPoints = 300
        savings.depositIsCompound = true
        savings.depositFrequencyMonths = 1
        savings.depositAppliesTax = true
        savings.depositStartDate = firstMonth.startDate(calendar: calendar)
        savings.depositCreditedThrough = 0

        var loan = AccountDTO(id: loanID, name: "Prestito auto", iconName: "car.fill", colorHex: "#DC2626", initialBalanceCents: -4_000_00, details: "Auto usata", sortOrder: 4, createdAt: accountsCreatedAt)
        loan.kind = AccountKind.loan.rawValue
        loan.loanPrincipalCents = 4_000_00
        loan.loanRateBasisPoints = 590
        loan.loanMonths = 36
        loan.loanStartDate = loanStart
        loan.loanPaymentDay = 10
        loan.loanPaymentAccountID = checkingID
        loan.loanInstallmentsDone = 0

        let accounts = [
            AccountDTO(id: checkingID, name: "Conto corrente", iconName: "building.columns.fill", colorHex: "#4F46E5", initialBalanceCents: 2_250_00, details: "Conto principale per stipendio e spese", sortOrder: 0, createdAt: accountsCreatedAt),
            AccountDTO(id: cashID, name: "Contanti", iconName: "banknote.fill", colorHex: "#16A34A", initialBalanceCents: 80_00, details: "Portafoglio", sortOrder: 1, createdAt: accountsCreatedAt),
            savings,
            AccountDTO(id: prepaidID, name: "Carta prepagata", iconName: "creditcard.fill", colorHex: "#EC4899", initialBalanceCents: 40_00, details: "Acquisti online", sortOrder: 3, createdAt: accountsCreatedAt),
            loan,
        ]

        let categories = [
            CategoryDTO(id: petsCategoryID, name: "Animali", iconName: "pawprint.fill", colorHex: "#A16207", kind: CategoryKind.expense.rawValue, isDefault: false, isFallback: false, sortOrder: 10, createdAt: accountsCreatedAt),
        ]

        var movements: [MovementDTO] = []

        func date(_ month: MonthKey, day: Int, hour: Int) -> Date? {
            let safeDay = min(max(1, day), month.numberOfDays(calendar: calendar))
            return calendar.date(from: DateComponents(year: month.year, month: month.month, day: safeDay, hour: hour, minute: Int.random(in: 0...59, using: &rng)))
        }

        func add(_ kind: MovementKind, _ cents: Int, account: UUID, category: UUID?, month: MonthKey, day: Int, hour: Int = 12, title: String, notes: String = "", group: UUID? = nil, at fixedDate: Date? = nil) {
            guard let when = fixedDate ?? date(month, day: day, hour: hour), when <= now else { return }
            movements.append(MovementDTO(
                id: UUID(uuid: makeUUIDBytes(&rng)),
                accountID: account,
                categoryID: category,
                kind: kind.rawValue,
                amountCents: cents,
                date: when,
                title: title,
                notes: notes,
                transferGroupID: group,
                createdAt: when,
                updatedAt: when
            ))
        }

        func transfer(_ cents: Int, from: UUID, to: UUID, month: MonthKey, day: Int, title: String) {
            guard let when = date(month, day: day, hour: 10), when <= now else { return }
            let group = UUID(uuid: makeUUIDBytes(&rng))
            // Le due operazioni di un trasferimento hanno sempre la stessa data.
            add(.transferOut, cents, account: from, category: nil, month: month, day: day, title: title, group: group, at: when)
            add(.transferIn, cents, account: to, category: nil, month: month, day: day, title: title, group: group, at: when)
        }

        func amount(_ range: ClosedRange<Int>) -> Int { Int.random(in: range, using: &rng) }

        let groceries = ["Supermercato", "Spesa settimanale", "Mercato rionale", "Discount"]
        let bars = ["Colazione al bar", "Pranzo fuori", "Pizzeria", "Aperitivo", "Gelateria", "Sushi con amici"]
        let shopping = ["Scarpe da ginnastica", "Maglione", "Regalo compleanno", "Libri", "Profumeria", "Zaino"]
        let fun = ["Cinema", "Concerto", "Videogioco", "Mostra d'arte", "Bowling", "Partita di calcetto"]

        for offset in 0..<max(1, months) {
            let month = firstMonth.adding(months: offset)

            // Entrate (lo stipendio è un movimento ricorrente)
            if offset % 3 == 1 {
                add(.income, amount(40_00...150_00), account: checkingID, category: DefaultCategories.sales, month: month, day: 12, title: "Vendita usato online")
            }
            if offset % 4 == 2 {
                add(.income, amount(20_00...60_00), account: cashID, category: DefaultCategories.gifts, month: month, day: 18, title: "Regalo dei nonni")
            }
            if offset % 5 == 3 {
                add(.income, amount(15_00...45_00), account: prepaidID, category: DefaultCategories.refunds, month: month, day: 9, title: "Rimborso reso online")
            }

            // Spese fisse: affitto e abbonamenti sono movimenti ricorrenti; le bollette cambiano ogni mese.
            add(.expense, amount(55_00...95_00), account: checkingID, category: DefaultCategories.home, month: month, day: 11, title: "Bollette luce e gas")

            // Spesa alimentare settimanale
            for week in 0..<4 {
                add(.expense, amount(32_00...88_00), account: checkingID, category: DefaultCategories.food, month: month, day: 3 + week * 7, hour: 18, title: groceries[amount(0...(groceries.count - 1))])
            }

            // Bar e ristoranti (in parte in contanti)
            for index in 0..<amount(5...9) {
                let payWithCash = index % 2 == 0
                add(.expense, amount(2_50...38_00), account: payWithCash ? cashID : checkingID, category: DefaultCategories.food, month: month, day: amount(1...28), hour: amount(8...21), title: bars[amount(0...(bars.count - 1))])
            }

            // Trasporti variabili
            for _ in 0..<amount(1...2) {
                add(.expense, amount(40_00...65_00), account: checkingID, category: DefaultCategories.transport, month: month, day: amount(4...26), title: "Carburante")
            }
            add(.expense, amount(2_00...6_00), account: cashID, category: DefaultCategories.transport, month: month, day: amount(1...28), title: "Parcheggio")

            // Svago e shopping (in parte con la carta prepagata)
            for _ in 0..<amount(1...3) {
                add(.expense, amount(8_00...45_00), account: checkingID, category: DefaultCategories.entertainment, month: month, day: amount(1...28), hour: 20, title: fun[amount(0...(fun.count - 1))])
            }
            for index in 0..<amount(1...3) {
                add(.expense, amount(15_00...120_00), account: index == 0 ? prepaidID : checkingID, category: DefaultCategories.shopping, month: month, day: amount(1...28), title: shopping[amount(0...(shopping.count - 1))])
            }

            // Altre categorie
            add(.expense, amount(18_00...32_00), account: checkingID, category: petsCategoryID, month: month, day: 14, title: "Cibo per il gatto")
            if offset % 2 == 0 {
                add(.expense, amount(12_00...60_00), account: checkingID, category: DefaultCategories.health, month: month, day: amount(5...25), title: "Farmacia")
            }
            if offset % 3 == 0 {
                add(.expense, amount(10_00...35_00), account: checkingID, category: DefaultCategories.education, month: month, day: amount(5...25), title: "Corso online")
            }
            if offset % 4 == 1 {
                add(.expense, amount(5_00...25_00), account: cashID, category: DefaultCategories.otherExpense, month: month, day: amount(5...25), title: "Varie", notes: "Colletta per un regalo di classe")
            }
            if offset == max(1, months) - 3 {
                add(.expense, 420_00, account: savingsID, category: DefaultCategories.travel, month: month, day: 8, title: "Weekend al mare", notes: "Hotel e treno")
                add(.expense, 95_00, account: savingsID, category: DefaultCategories.travel, month: month, day: 10, title: "Ristorante in vacanza")
            }

            // Trasferimenti tra conti (l'accantonamento mensile è ricorrente)
            transfer(100_00, from: checkingID, to: cashID, month: month, day: 6, title: "Prelievo bancomat")
            transfer(amount(30_00...60_00), from: checkingID, to: prepaidID, month: month, day: 16, title: "Ricarica carta")
        }

        let start = firstMonth.rawValue
        let budgets = [
            BudgetDTO(id: demoID("0B01"), accountID: checkingID, categoryID: nil, limitCents: 1_300_00, startMonth: start, endMonth: nil, repeatsMonthly: true, createdAt: accountsCreatedAt),
            BudgetDTO(id: demoID("0B02"), accountID: checkingID, categoryID: DefaultCategories.food, limitCents: 330_00, startMonth: start, endMonth: nil, repeatsMonthly: true, createdAt: accountsCreatedAt),
            BudgetDTO(id: demoID("0B03"), accountID: checkingID, categoryID: DefaultCategories.transport, limitCents: 110_00, startMonth: start, endMonth: nil, repeatsMonthly: true, createdAt: accountsCreatedAt),
            BudgetDTO(id: demoID("0B04"), accountID: checkingID, categoryID: DefaultCategories.entertainment, limitCents: 60_00, startMonth: start, endMonth: nil, repeatsMonthly: true, createdAt: accountsCreatedAt),
            BudgetDTO(id: demoID("0B05"), accountID: checkingID, categoryID: DefaultCategories.shopping, limitCents: 120_00, startMonth: start, endMonth: nil, repeatsMonthly: true, createdAt: accountsCreatedAt),
            BudgetDTO(id: demoID("0B06"), accountID: cashID, categoryID: DefaultCategories.food, limitCents: 90_00, startMonth: start, endMonth: nil, repeatsMonthly: true, createdAt: accountsCreatedAt),
        ]

        func rule(_ suffix: String, _ kind: RecurringKind, _ cents: Int, account: UUID, to: UUID? = nil, category: UUID?, day: Int, title: String, notes: String = "") -> RecurringRuleDTO {
            RecurringRuleDTO(id: demoID(suffix), kind: kind.rawValue, accountID: account, toAccountID: to, categoryID: category, amountCents: cents, title: title, notes: notes, dayOfMonth: day, startMonth: start, endMonth: nil, lastGeneratedMonth: 0, isActive: true, createdAt: accountsCreatedAt)
        }
        let rules = [
            rule("0A01", .income, 1_650_00, account: checkingID, category: DefaultCategories.salary, day: 27, title: "Stipendio"),
            rule("0A02", .expense, 520_00, account: checkingID, category: DefaultCategories.home, day: 2, title: "Affitto"),
            rule("0A03", .expense, 35_00, account: checkingID, category: DefaultCategories.transport, day: 1, title: "Abbonamento mezzi"),
            rule("0A04", .expense, 12_99, account: checkingID, category: DefaultCategories.subscriptions, day: 5, title: "Servizio di streaming"),
            rule("0A05", .expense, 10_99, account: checkingID, category: DefaultCategories.subscriptions, day: 15, title: "Musica in streaming"),
            rule("0A06", .expense, 9_99, account: checkingID, category: DefaultCategories.technology, day: 20, title: "Spazio cloud", notes: "Piano mensile"),
            rule("0A07", .transfer, 200_00, account: checkingID, to: savingsID, category: nil, day: 28, title: "Accantonamento mensile"),
        ]

        return PocketBackup(
            exportedAt: now,
            accounts: accounts,
            categories: categories,
            movements: movements.sorted { $0.date < $1.date },
            budgets: budgets,
            recurringRules: rules
        )
    }

    private static func makeUUIDBytes(_ rng: inout SeededGenerator) -> uuid_t {
        let a = rng.next()
        let b = rng.next()
        var bytes = [UInt8](repeating: 0, count: 16)
        for index in 0..<8 {
            bytes[index] = UInt8(truncatingIfNeeded: a >> (UInt64(index) * 8))
            bytes[index + 8] = UInt8(truncatingIfNeeded: b >> (UInt64(index) * 8))
        }
        bytes[6] = (bytes[6] & 0x0F) | 0x40 // versione 4
        bytes[8] = (bytes[8] & 0x3F) | 0x80 // variante RFC 4122
        return (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
                bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15])
    }

    private static func demoID(_ suffix: String) -> UUID {
        guard let uuid = UUID(uuidString: "D3E00000-0000-4000-8000-00000000" + suffix) else {
            preconditionFailure("Identificatore demo non valido: \(suffix)")
        }
        return uuid
    }
}

/// Inserisce i dati dimostrativi in un archivio (solo quello dimostrativo o in memoria).
@MainActor
enum DemoSeeder {
    static func seed(into context: ModelContext, now: Date = Date()) throws {
        try DataMaintenance.ensureDefaultCategories(in: context)
        try BackupService.apply(DemoDataGenerator.makeBackup(now: now), to: context)
    }
}
