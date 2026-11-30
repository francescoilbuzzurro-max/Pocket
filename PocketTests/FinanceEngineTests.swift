import Foundation
import Testing
@testable import Pocket

@Suite("Calcoli finanziari")
struct FinanceEngineTests {
    let november = MonthKey(year: 2026, month: 11)
    let december = MonthKey(year: 2026, month: 12)

    /// Esempio della specifica: saldo iniziale 1.000 €, entrate 500 €, uscite 200 € a novembre.
    var specExample: [TestMovement] {
        [
            TestMovement(amountCents: 500_00, kind: .income, date: makeDate(2026, 11, 5)),
            TestMovement(amountCents: 200_00, kind: .expense, date: makeDate(2026, 11, 18)),
        ]
    }

    @Test("Calcolo del saldo")
    func balance() {
        #expect(FinanceEngine.balance(initialCents: 1_000_00, movements: specExample) == 1_300_00)
        #expect(FinanceEngine.balance(initialCents: 0, movements: [TestMovement]()) == 0)
    }

    @Test("Il saldo non si azzera al cambio del mese")
    func monthChangeKeepsBalance() {
        let movements = specExample
        #expect(FinanceEngine.closingBalance(initialCents: 1_000_00, movements: movements, month: november) == 1_300_00)
        #expect(FinanceEngine.openingBalance(initialCents: 1_000_00, movements: movements, month: december) == 1_300_00)

        // Entrate e uscite di dicembre partono da zero.
        let decemberSummary = FinanceEngine.summary(movements: movements, month: december)
        #expect(decemberSummary.incomeCents == 0)
        #expect(decemberSummary.expenseCents == 0)

        // Novembre resta consultabile con tutti i suoi dati.
        let novemberSummary = FinanceEngine.summary(movements: movements, month: november)
        #expect(novemberSummary.incomeCents == 500_00)
        #expect(novemberSummary.expenseCents == 200_00)
        #expect(novemberSummary.netCents == 300_00)
    }

    @Test("I movimenti sono attribuiti al mese della loro data")
    func movementsUseTheirOwnDate() {
        // Registrato a dicembre, ma con data di ottobre.
        let late = TestMovement(amountCents: 40_00, kind: .expense, date: makeDate(2026, 10, 20))
        let movements = specExample + [late]
        #expect(FinanceEngine.summary(movements: movements, month: november).expenseCents == 200_00)
        #expect(FinanceEngine.summary(movements: movements, month: MonthKey(year: 2026, month: 10)).expenseCents == 40_00)
        #expect(FinanceEngine.closingBalance(initialCents: 1_000_00, movements: movements, month: MonthKey(year: 2026, month: 10)) == 960_00)
    }

    @Test("I trasferimenti cambiano il saldo ma non entrate e uscite")
    func transfersAreSeparate() {
        let movements = specExample + [
            TestMovement(amountCents: 100_00, kind: .transferOut, date: makeDate(2026, 11, 20)),
            TestMovement(amountCents: 30_00, kind: .transferIn, date: makeDate(2026, 11, 21)),
        ]
        let summary = FinanceEngine.summary(movements: movements, month: november)
        #expect(summary.incomeCents == 500_00)
        #expect(summary.expenseCents == 200_00)
        #expect(summary.transferOutCents == 100_00)
        #expect(summary.transferInCents == 30_00)
        #expect(summary.balanceChangeCents == 230_00)
        #expect(FinanceEngine.balance(initialCents: 1_000_00, movements: movements) == 1_230_00)
        #expect(FinanceEngine.totalsByCategory(movements: movements, kind: .expense, in: november.dateRange()).reduce(0) { $0 + $1.cents } == 200_00)
    }

    @Test("Andamento storico del saldo (esempio della specifica)")
    func monthEndBalances() {
        // Agosto 1.000 → settembre 2.000 → ottobre 1.500 → novembre 900
        let movements = [
            TestMovement(amountCents: 1_000_00, kind: .income, date: makeDate(2026, 9, 10)),
            TestMovement(amountCents: 500_00, kind: .expense, date: makeDate(2026, 10, 3)),
            TestMovement(amountCents: 600_00, kind: .expense, date: makeDate(2026, 11, 12)),
        ]
        let points = FinanceEngine.monthEndBalances(
            initialCents: 1_000_00,
            movements: movements,
            from: MonthKey(year: 2026, month: 8),
            through: november
        )
        #expect(points.map(\.balanceCents) == [1_000_00, 2_000_00, 1_500_00, 900_00])
        #expect(points.map(\.month) == MonthKey.sequence(from: MonthKey(year: 2026, month: 8), through: november))
    }

    @Test("Lo storico include i movimenti precedenti all'intervallo")
    func monthEndBalancesCarryEarlierMovements() {
        let movements = [
            TestMovement(amountCents: 300_00, kind: .income, date: makeDate(2026, 1, 10)),
            TestMovement(amountCents: 100_00, kind: .expense, date: makeDate(2026, 11, 2)),
        ]
        let points = FinanceEngine.monthEndBalances(initialCents: 0, movements: movements, from: december.previous, through: december)
        #expect(points.map(\.balanceCents) == [200_00, 200_00])
    }

    @Test("Distribuzione per categoria")
    func categoryTotals() throws {
        let food = UUID()
        let travel = UUID()
        let movements = [
            TestMovement(amountCents: 35_00, kind: .expense, date: makeDate(2026, 11, 1), categoryID: food),
            TestMovement(amountCents: 25_00, kind: .expense, date: makeDate(2026, 11, 2), categoryID: travel),
            TestMovement(amountCents: 40_00, kind: .expense, date: makeDate(2026, 11, 3), categoryID: travel),
            TestMovement(amountCents: 999_00, kind: .income, date: makeDate(2026, 11, 3), categoryID: food),
            TestMovement(amountCents: 50_00, kind: .expense, date: makeDate(2026, 12, 1), categoryID: food),
        ]
        let totals = FinanceEngine.totalsByCategory(movements: movements, kind: .expense, in: november.dateRange())
        #expect(totals.count == 2)
        let first = try #require(totals.first)
        #expect(first.categoryID == travel)
        #expect(first.cents == 65_00)
        #expect(abs(first.share - 0.65) < 0.0001)
        #expect(abs(totals.reduce(0) { $0 + $1.share } - 1) < 0.0001)
    }

    @Test("Uscite giornaliere e media")
    func dailyTotals() {
        let movements = [
            TestMovement(amountCents: 10_00, kind: .expense, date: makeDate(2026, 11, 1, hour: 9)),
            TestMovement(amountCents: 15_00, kind: .expense, date: makeDate(2026, 11, 1, hour: 20)),
            TestMovement(amountCents: 30_00, kind: .expense, date: makeDate(2026, 11, 30)),
            TestMovement(amountCents: 500_00, kind: .transferOut, date: makeDate(2026, 11, 15)),
        ]
        let days = FinanceEngine.dailyTotals(movements: movements, kind: .expense, month: november)
        #expect(days.count == 30)
        #expect(days.first?.cents == 25_00)
        #expect(days.last?.cents == 30_00)
        #expect(days[14].cents == 0)
        // Mese passato: media su tutti i 30 giorni.
        #expect(FinanceEngine.averageDailyExpense(movements: movements, month: november, now: makeDate(2027, 1, 10)) == Int((55_00.0 / 30).rounded()))
        // Mese in corso: media sui giorni trascorsi (10).
        #expect(FinanceEngine.averageDailyExpense(movements: movements, month: november, now: makeDate(2026, 11, 10)) == Int((55_00.0 / 10).rounded()))
    }

    @Test("Primo e ultimo mese dello storico")
    func historyBounds() {
        let movements = [
            TestMovement(amountCents: 1, kind: .expense, date: makeDate(2026, 3, 1)),
            TestMovement(amountCents: 1, kind: .expense, date: makeDate(2027, 2, 1)),
        ]
        #expect(FinanceEngine.firstMonth(movements: movements, accountCreatedAt: makeDate(2026, 6, 1)) == MonthKey(year: 2026, month: 3))
        #expect(FinanceEngine.lastMonth(movements: movements, now: makeDate(2026, 11, 30)) == MonthKey(year: 2027, month: 2))
        #expect(FinanceEngine.percentChange(from: 100, to: 150) == 0.5)
        #expect(FinanceEngine.percentChange(from: 0, to: 150) == nil)
    }
}
