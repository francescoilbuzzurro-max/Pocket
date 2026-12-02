import Foundation
import Testing
import SwiftData
@testable import Pocket

// MARK: - Calcoli puri

@Suite("Prestiti: rata e ammortamento")
struct LoanEngineTests {

    @Test("Rata costante con q = 1 + TAN/12")
    func monthlyPayment() {
        // 10.000 € al 6% in 12 mesi: q = 1,005 → rata 860,66 €.
        let terms = LoanTerms(principalCents: 10_000_00, rateBasisPoints: 600, months: 12)
        #expect(LoanEngine.monthlyPayment(terms) == 860_66)

        let plan = LoanEngine.schedule(terms)
        #expect(plan.count == 12)
        #expect(plan[0].interestCents == 50_00)             // 10.000 × 0,005
        #expect(plan[0].principalCents == 810_66)
        #expect(plan.last?.residualCents == 0)
        #expect(plan.reduce(0) { $0 + $1.principalCents } == 10_000_00)
        // Interessi totali ≈ 12 × 860,66 − 10.000 (con al massimo pochi centesimi di arrotondamento).
        #expect(abs(LoanEngine.totalInterest(terms) - (12 * 860_66 - 10_000_00)) <= 5)
    }

    @Test("Tasso zero: rate tutte uguali")
    func zeroRate() {
        let terms = LoanTerms(principalCents: 1_200_00, rateBasisPoints: 0, months: 12)
        #expect(LoanEngine.monthlyPayment(terms) == 100_00)
        #expect(LoanEngine.schedule(terms).allSatisfy { $0.interestCents == 0 && $0.principalCents == 100_00 })
    }

    @Test("Scadenze: la prima rata è il mese dopo l'erogazione")
    func dueDates() {
        let start = makeDate(2026, 1, 15)
        #expect(LoanEngine.dueMonth(of: 1, startDate: start) == MonthKey(year: 2026, month: 2))
        let terms = LoanTerms(principalCents: 1_200_00, rateBasisPoints: 0, months: 12)
        #expect(LoanEngine.installmentsDue(by: makeDate(2026, 2, 9), terms: terms, startDate: start, paymentDay: 10) == 0)
        #expect(LoanEngine.installmentsDue(by: makeDate(2026, 2, 10, hour: 0), terms: terms, startDate: start, paymentDay: 10) == 1)
        #expect(LoanEngine.installmentsDue(by: makeDate(2030, 1, 1), terms: terms, startDate: start, paymentDay: 10) == 12)
        #expect(LoanEngine.residual(after: 6, terms: terms) == 600_00)
    }
}

@Suite("Conto deposito: interessi")
struct DepositEngineTests {
    let october = DepositPeriod(first: MonthKey(year: 2026, month: 10), last: MonthKey(year: 2026, month: 10))

    func terms(compound: Bool = true, frequency: Int = 1, tax: Bool = false) -> DepositTerms {
        DepositTerms(rateBasisPoints: 600, isCompound: compound, frequencyMonths: frequency, appliesTax: tax)
    }

    @Test("Saldo costante: 6% annuo → ×1,005 al mese")
    func constantBalance() {
        let gross = DepositEngine.interest(terms: terms(), initialCents: 10_000_00, movements: [TestMovement](), period: october, accrualStart: makeDate(2026, 1, 1))
        #expect(gross.grossCents == 50_00)
        #expect(gross.netCents == 50_00)

        let taxed = DepositEngine.interest(terms: terms(tax: true), initialCents: 10_000_00, movements: [TestMovement](), period: october, accrualStart: makeDate(2026, 1, 1))
        #expect(taxed.grossCents == 50_00)
        #expect(taxed.netCents == 37_00)                 // 50 × 0,74
        #expect(taxed.taxCents == 13_00)
    }

    @Test("Giacenza media: conta quanti giorni restano i soldi sul conto")
    func averageBalance() {
        // 10.000 € versati il 16 ottobre: 16 giorni su 31 → 50 × 16/31 = 25,81 €.
        let deposit = [TestMovement(amountCents: 10_000_00, kind: .income, date: makeDate(2026, 10, 16, hour: 9))]
        let interest = DepositEngine.interest(terms: terms(), initialCents: 0, movements: deposit, period: october, accrualStart: makeDate(2026, 1, 1))
        #expect(interest.grossCents == 25_81)

        // Gli interessi maturano solo dalla data di partenza.
        let fromMidMonth = DepositEngine.interest(terms: terms(), initialCents: 10_000_00, movements: [TestMovement](), period: october, accrualStart: makeDate(2026, 10, 16, hour: 15))
        #expect(fromMidMonth.grossCents == 25_81)
    }

    @Test("Semplice: gli interessi accreditati non producono interessi")
    func simpleVersusCompound() {
        let november = DepositPeriod(first: MonthKey(year: 2026, month: 11), last: MonthKey(year: 2026, month: 11))
        let credited = [TestMovement(amountCents: 50_00, kind: .income, date: makeDate(2026, 10, 31, hour: 23), autoSourceRaw: AutoSource.depositInterest.rawValue)]
        let compound = DepositEngine.interest(terms: terms(compound: true), initialCents: 10_000_00, movements: credited, period: november, accrualStart: makeDate(2026, 1, 1))
        let simple = DepositEngine.interest(terms: terms(compound: false), initialCents: 10_000_00, movements: credited, period: november, accrualStart: makeDate(2026, 1, 1))
        #expect(compound.grossCents == 50_25)            // 10.050 × 0,005
        #expect(simple.grossCents == 50_00)
    }

    @Test("Accredito annuale e proiezioni")
    func yearlyAndProjection() {
        let year = DepositPeriod(first: MonthKey(year: 2026, month: 1), last: MonthKey(year: 2026, month: 12))
        let yearly = DepositEngine.interest(terms: terms(frequency: 12), initialCents: 10_000_00, movements: [TestMovement](), period: year, accrualStart: makeDate(2025, 1, 1))
        #expect(yearly.grossCents == 600_00)

        // Composto mensile senza tasse: 1,005¹² = 1,0617.
        #expect(abs(terms().annualGrowthFactor - 1.0616778) < 0.000001)
        #expect(DepositEngine.projectedBalance(10_000_00, terms: terms(), years: 1) == 10_616_78)
        // Semplice con ritenuta: 1 + 0,06 × 0,74 = 1,0444 all'anno.
        #expect(DepositEngine.projectedBalance(10_000_00, terms: terms(compound: false, tax: true), years: 10) == 14_440_00)
    }

    @Test("Periodi di accredito consecutivi")
    func periods() {
        let quarterly = terms(frequency: 3)
        let first = DepositEngine.nextPeriod(creditedThroughRaw: 0, startDate: makeDate(2026, 11, 20), terms: quarterly)
        #expect(first.first == MonthKey(year: 2026, month: 11))
        #expect(first.last == MonthKey(year: 2027, month: 1))
        let second = DepositEngine.nextPeriod(creditedThroughRaw: first.last.rawValue, startDate: makeDate(2026, 11, 20), terms: quarterly)
        #expect(second.first == MonthKey(year: 2027, month: 2))
    }
}

@Suite("Ricorrenze")
struct RecurrenceEngineTests {

    @Test("Giorno 31 nei mesi più corti")
    func shortMonths() {
        let february = RecurrenceEngine.occurrenceDate(day: 31, in: MonthKey(year: 2027, month: 2))
        #expect(Calendar.pocket.component(.day, from: february) == 28)
    }

    @Test("Mesi da registrare, recupero degli arretrati e fine")
    func dueMonths() {
        var schedule = RecurrenceSchedule(dayOfMonth: 5, startMonthRaw: 202610, endMonthRaw: nil, lastGeneratedMonthRaw: 0, isActive: true)
        let now = makeDate(2026, 12, 4)
        #expect(RecurrenceEngine.dueMonths(schedule, now: now) == [MonthKey(year: 2026, month: 10), MonthKey(year: 2026, month: 11)])
        // Dal giorno stesso della scadenza (anche di mattina) il movimento è dovuto.
        #expect(RecurrenceEngine.dueMonths(schedule, now: makeDate(2026, 12, 5, hour: 7)).count == 3)

        schedule.lastGeneratedMonthRaw = 202611
        #expect(RecurrenceEngine.dueMonths(schedule, now: now).isEmpty)
        #expect(RecurrenceEngine.pendingDate(schedule, in: MonthKey(year: 2026, month: 12), now: now) != nil)

        schedule.endMonthRaw = 202611
        #expect(RecurrenceEngine.nextMonth(schedule) == nil)
        #expect(RecurrenceEngine.pendingDate(schedule, in: MonthKey(year: 2026, month: 12), now: now) == nil)

        schedule.endMonthRaw = nil
        schedule.isActive = false
        #expect(RecurrenceEngine.dueMonths(schedule, now: makeDate(2027, 6, 1)).isEmpty)
    }
}

@Suite("Previsione, regola 50/30/20 e inflazione")
struct ForecastRuleInflationTests {

    @Test("Previsione di fine mese")
    func forecast() {
        let now = makeDate(2026, 11, 15)
        let created = makeDate(2026, 11, 1, hour: 0)
        let movements = [
            TestMovement(amountCents: 100_00, kind: .expense, date: makeDate(2026, 11, 3)),
            TestMovement(amountCents: 50_00, kind: .expense, date: makeDate(2026, 11, 10)),
            // Spesa fissa (generata da una regola): non entra nella media delle spese variabili.
            TestMovement(amountCents: 30_00, kind: .expense, date: makeDate(2026, 11, 5), recurringRuleID: UUID()),
        ]
        let rent = ScheduledAmount(id: "affitto", title: "Affitto", signedCents: -500_00, date: makeDate(2026, 11, 20))
        let forecast = ForecastEngine.forecast(initialCents: 1_000_00, movements: movements, automatic: [rent], accountCreatedAt: created, now: now)

        #expect(forecast.openingBalanceCents == 1_000_00)
        #expect(forecast.balanceNowCents == 820_00)
        #expect(forecast.averageDailyVariableCents == 10_00)    // 150 € in 15 giorni
        #expect(forecast.remainingDays == 15)
        #expect(forecast.scheduledCents == -500_00)
        #expect(forecast.projectedCents == 820_00 - 500_00 - 150_00)
        #expect(forecast.dailyAllowanceCents == nil)             // si chiude sotto il saldo iniziale
    }

    @Test("Previsione con margine di spesa giornaliero")
    func allowance() {
        let now = makeDate(2026, 11, 15)
        let salary = ScheduledAmount(id: "stipendio", title: "Stipendio", signedCents: 1_500_00, date: makeDate(2026, 11, 27))
        let forecast = ForecastEngine.forecast(initialCents: 1_000_00, movements: [TestMovement](), automatic: [salary], accountCreatedAt: makeDate(2026, 1, 1), now: now)
        #expect(forecast.projectedCents == 2_500_00)
        #expect(forecast.dailyAllowanceCents == 100_00)          // 1.500 € in 15 giorni
    }

    @Test("Regola 50/30/20")
    func spendingRule() {
        let need = UUID()
        let want = UUID()
        let movements = [
            TestMovement(amountCents: 2_000_00, kind: .income, date: makeDate(2026, 11, 1)),
            TestMovement(amountCents: 900_00, kind: .expense, date: makeDate(2026, 11, 2), categoryID: need),
            TestMovement(amountCents: 500_00, kind: .expense, date: makeDate(2026, 11, 3), categoryID: want),
            TestMovement(amountCents: 300_00, kind: .transferOut, date: makeDate(2026, 11, 4)),
            TestMovement(amountCents: 999_00, kind: .expense, date: makeDate(2026, 12, 1), categoryID: need),
        ]
        let summary = SpendingRuleEngine.summary(movements: movements, month: MonthKey(year: 2026, month: 11)) { $0 == need ? .need : .want }
        #expect(summary.incomeCents == 2_000_00)
        #expect(summary.needs.cents == 900_00)
        #expect(summary.wants.cents == 500_00)
        #expect(summary.savings.cents == 600_00)                 // il trasferimento resta risparmio
        #expect(summary.needs.isOnTrack && summary.wants.isOnTrack && summary.savings.isOnTrack)
        #expect(summary.needs.targetCents == 1_000_00)

        let defaults = DefaultCategories.defaultSpendingGroup(for: DefaultCategories.home)
        #expect(defaults == .need)
        #expect(DefaultCategories.defaultSpendingGroup(for: DefaultCategories.entertainment) == .want)
    }

    @Test("Valore reale con l'indice dei prezzi")
    func realValue() {
        let index = PriceIndex(values: [202601: 100, 202602: 102, 202701: 103])
        #expect(index.realValue(1_020_00, at: MonthKey(year: 2026, month: 2), base: MonthKey(year: 2026, month: 1)) == 1_000_00)
        // Mese non ancora pubblicato: si usa l'ultimo dato.
        #expect(index.value(for: MonthKey(year: 2027, month: 5)) == 103)
        // Mese mancante: il precedente più vicino.
        #expect(index.value(for: MonthKey(year: 2026, month: 6)) == 102)
        #expect(index.latestYearFactor == 1.03)

        let csv = """
        KEY,FREQ,REF_AREA,ADJUSTMENT,ICP_ITEM,DATA_PROVIDER,ICP_SUFFIX,TIME_PERIOD,OBS_VALUE,TITLE
        HICP.M.IT.N.000000.4D0.INX,M,IT,N,000000,4D0,INX,2026-10,106.2,"Italy, HICP"
        HICP.M.IT.N.000000.4D0.INX,M,IT,N,000000,4D0,INX,2026-11,105.9,"Italy, HICP"
        """
        let parsed = PriceIndex.parseECBCSV(csv)
        #expect(parsed == [202610: 106.2, 202611: 105.9])
        #expect(InflationStore.bundledValues.count >= 140)
    }

    @Test("Percentuali e fattori")
    func percentFormatting() {
        #expect(Percent.format(basisPoints: 600) == "6%")
        #expect(Percent.format(basisPoints: 525) == "5,25%")
        #expect(Percent.format(basisPoints: 550) == "5,5%")
        #expect(Percent.parseBasisPoints("5,25") == 525)
        #expect(Percent.parseBasisPoints("6") == 600)
        #expect(Percent.change(fromFactor: 1.0617, digits: 2) == "+6,17%")
    }

    @Test("Identificatori deterministici")
    func stableIDs() {
        let rule = UUID()
        #expect(StableID.make(rule, "202611") == StableID.make(rule, "202611"))
        #expect(StableID.make(rule, "202611") != StableID.make(rule, "202612"))
    }
}

// MARK: - Registrazione automatica (archivio)

@Suite("Movimenti automatici")
@MainActor
struct AutomationTests {

    @Test("Ricorrenti: registrati da soli, una volta sola, senza ricreare quelli eliminati")
    func recurringRule() throws {
        let store = try TestStore()
        let now = makeDate(2026, 12, 20)
        let draft = RecurringRuleDraft(kind: .expense, amountCents: 500_00, accountID: store.checking.id, toAccountID: nil, categoryID: DefaultCategories.home, title: "Affitto", firstDate: makeDate(2026, 10, 5))
        let rule = try RecurringRuleService.create(draft, in: store.context, now: now)

        var movements = try store.movements(of: store.checking)
        #expect(movements.count == 3)                            // ottobre, novembre, dicembre
        #expect(movements.allSatisfy { $0.recurringRuleID == rule.id && $0.autoSource == .recurring })
        #expect(rule.lastGeneratedMonthRaw == 202612)
        #expect(try store.balance(of: store.checking) == 1_000_00 - 1_500_00)

        // Nessun doppione eseguendo di nuovo.
        AutomationService.run(in: store.context, now: now)
        #expect(try store.movements(of: store.checking).count == 3)

        // Un movimento eliminato a mano non ricompare.
        let november = try #require(movements.first { MonthKey(date: $0.date) == MonthKey(year: 2026, month: 11) })
        try MovementService.delete(november, in: store.context)
        AutomationService.run(in: store.context, now: now)
        movements = try store.movements(of: store.checking)
        #expect(movements.count == 2)

        // Gennaio arriva il giorno 5.
        AutomationService.run(in: store.context, now: makeDate(2027, 1, 4))
        #expect(try store.movements(of: store.checking).count == 2)
        AutomationService.run(in: store.context, now: makeDate(2027, 1, 5, hour: 8))
        #expect(try store.movements(of: store.checking).count == 3)
    }

    @Test("Trasferimento ricorrente: due operazioni, escluse dalle statistiche")
    func recurringTransfer() throws {
        let store = try TestStore()
        let draft = RecurringRuleDraft(kind: .transfer, amountCents: 200_00, accountID: store.checking.id, toAccountID: store.cash.id, categoryID: nil, title: "Accantonamento", firstDate: makeDate(2026, 11, 28))
        try RecurringRuleService.create(draft, in: store.context, now: makeDate(2026, 12, 30))
        #expect(try store.balance(of: store.checking) == 1_000_00 - 400_00)
        #expect(try store.balance(of: store.cash) == 50_00 + 400_00)
        let summary = FinanceEngine.summary(movements: try store.movements(of: store.checking), month: MonthKey(year: 2026, month: 12))
        #expect(summary.expenseCents == 0)
        #expect(summary.transferOutCents == 200_00)
    }

    @Test("«Ripeti ogni mese» dal movimento: dal mese dopo lo registra Pocket")
    func repeatFromMovement() throws {
        let store = try TestStore()
        let movement = try store.expense(12_99, on: makeDate(2026, 11, 15), category: DefaultCategories.subscriptions, title: "Streaming")
        let draft = RecurringRuleDraft(kind: .expense, amountCents: 12_99, accountID: store.checking.id, toAccountID: nil, categoryID: DefaultCategories.subscriptions, title: "Streaming", firstDate: movement.date)
        let rule = try RecurringRuleService.createRepeating(draft, linking: [movement], in: store.context)
        #expect(movement.recurringRuleID == rule.id)

        AutomationService.run(in: store.context, now: makeDate(2026, 11, 30))
        #expect(try store.movements(of: store.checking).count == 1)
        AutomationService.run(in: store.context, now: makeDate(2026, 12, 15))
        #expect(try store.movements(of: store.checking).count == 2)
    }

    @Test("Pausa e ripresa: i mesi saltati non vengono recuperati")
    func pauseAndResume() throws {
        let store = try TestStore()
        let draft = RecurringRuleDraft(kind: .expense, amountCents: 10_00, accountID: store.checking.id, toAccountID: nil, categoryID: DefaultCategories.subscriptions, firstDate: makeDate(2026, 9, 10))
        let rule = try RecurringRuleService.create(draft, in: store.context, now: makeDate(2026, 9, 20))
        #expect(try store.movements(of: store.checking).count == 1)
        try RecurringRuleService.setActive(rule, false, in: store.context, now: makeDate(2026, 9, 21))
        AutomationService.run(in: store.context, now: makeDate(2026, 12, 1))
        #expect(try store.movements(of: store.checking).count == 1)
        try RecurringRuleService.setActive(rule, true, in: store.context, now: makeDate(2026, 12, 1))
        AutomationService.run(in: store.context, now: makeDate(2026, 12, 9))
        #expect(try store.movements(of: store.checking).count == 1)
        AutomationService.run(in: store.context, now: makeDate(2026, 12, 10))
        #expect(try store.movements(of: store.checking).count == 2)
    }

    @Test("Conto deposito: interessi accreditati da soli (composto)")
    func depositInterest() throws {
        let store = try TestStore()
        let deposit = try AccountService.create(AccountDraft(name: "Deposito", iconName: "chart.line.uptrend.xyaxis", colorHex: "#10B981", initialBalanceCents: 10_000_00), in: store.context)
        // Impostazioni scritte direttamente per non dipendere dalla data reale del test.
        deposit.kind = .deposit
        deposit.depositRateBasisPoints = 600
        deposit.depositIsCompound = true
        deposit.depositFrequencyMonths = 1
        deposit.depositAppliesTax = false
        deposit.depositStartDate = makeDate(2026, 10, 1, hour: 0)
        try store.context.save()

        AutomationService.run(in: store.context, now: makeDate(2026, 12, 1, hour: 9))
        let interests = try store.movements(of: deposit).sorted { $0.date < $1.date }
        #expect(interests.count == 2)
        #expect(interests.map(\.amountCents) == [50_00, 50_25])
        #expect(interests.allSatisfy { $0.categoryID == DefaultCategories.interestIncome && $0.autoSource == .depositInterest })
        #expect(MonthKey(date: interests[0].date) == MonthKey(year: 2026, month: 10))
        #expect(deposit.depositCreditedThroughRaw == 202611)

        AutomationService.run(in: store.context, now: makeDate(2026, 12, 20))
        #expect(try store.movements(of: deposit).count == 2)
    }

    @Test("Prestito: erogazione e rate registrate da sole")
    func loan() throws {
        let store = try TestStore()
        let now = makeDate(2026, 12, 15)
        let draft = LoanDraft(name: "Auto", principalCents: 10_000_00, rateBasisPoints: 600, months: 12, startDate: makeDate(2026, 10, 20), paymentDay: 10, paymentAccountID: store.checking.id, receivingAccountID: store.checking.id)
        let loan = try AccountService.createLoan(draft, in: store.context, now: now)

        // Rate di novembre e dicembre.
        #expect(loan.loanInstallmentsDone == 2)
        let plan = LoanEngine.schedule(draft.terms)
        let residual = plan[1].residualCents
        #expect(try store.balance(of: loan) == -residual)
        let paid = plan[0].paymentCents + plan[1].paymentCents
        #expect(try store.balance(of: store.checking) == 1_000_00 + 10_000_00 - paid)

        let checking = try store.movements(of: store.checking)
        let interest = checking.filter { $0.kind == .expense }
        #expect(interest.count == 2)
        #expect(interest.allSatisfy { $0.categoryID == DefaultCategories.interestExpense })
        // L'erogazione e la quota capitale sono trasferimenti: non sono entrate né uscite.
        let summary = FinanceEngine.summary(movements: checking, month: MonthKey(year: 2026, month: 10))
        #expect(summary.incomeCents == 0)

        AutomationService.run(in: store.context, now: now)
        #expect(loan.loanInstallmentsDone == 2)
        #expect(try store.movements(of: store.checking).count == checking.count)
    }

    @Test("Prestito già in corso: le rate passate si considerano pagate")
    func existingLoan() throws {
        let store = try TestStore()
        let draft = LoanDraft(name: "Mutuo", principalCents: 1_200_00, rateBasisPoints: 0, months: 12, startDate: makeDate(2026, 1, 15), paymentDay: 10, paymentAccountID: store.checking.id, receivingAccountID: nil)
        let loan = try AccountService.createLoan(draft, in: store.context, now: makeDate(2026, 12, 15))
        #expect(loan.loanInstallmentsDone == 11)
        #expect(loan.initialBalanceCents == -100_00)
        #expect(try store.movements(of: store.checking).isEmpty)

        AutomationService.run(in: store.context, now: makeDate(2027, 1, 10))
        #expect(try store.balance(of: loan) == 0)
        #expect(try store.balance(of: store.checking) == 1_000_00 - 100_00)
    }

    @Test("Backup con depositi, prestiti, regole e gruppi 50/30/20")
    func backupRoundTrip() throws {
        let source = try TestStore()
        try RecurringRuleService.create(RecurringRuleDraft(kind: .income, amountCents: 1_500_00, accountID: source.checking.id, toAccountID: nil, categoryID: DefaultCategories.salary, title: "Stipendio", firstDate: makeDate(2026, 11, 27)), in: source.context, now: makeDate(2026, 11, 28))
        try AccountService.createLoan(LoanDraft(name: "Prestito", principalCents: 2_000_00, rateBasisPoints: 450, months: 24, startDate: makeDate(2026, 11, 1), paymentDay: 5, paymentAccountID: source.checking.id, receivingAccountID: nil), in: source.context, now: makeDate(2026, 11, 28))
        let category = try #require(try source.context.fetch(FetchDescriptor<MovementCategory>()).first { $0.id == DefaultCategories.travel })
        category.spendingGroup = .need
        try source.context.save()

        let data = try BackupService.jsonData(from: source.context)
        // Il contenitore va tenuto in vita: un ModelContext senza il suo contenitore fa
        // terminare l'app (è quello che faceva fallire questo test).
        let destinationContainer = DataStoreController.makeInMemoryContainer()
        defer { withExtendedLifetime(destinationContainer) {} }
        let destination = destinationContainer.mainContext
        try BackupService.importBackup(data, into: destination)

        #expect(try destination.fetchCount(FetchDescriptor<RecurringRule>()) == 1)
        let accounts = try destination.fetch(FetchDescriptor<Account>())
        let loan = try #require(accounts.first { $0.kind == .loan })
        #expect(loan.loanPrincipalCents == 2_000_00)
        #expect(loan.loanRateBasisPoints == 450)
        let movements = try destination.fetch(FetchDescriptor<Movement>())
        #expect(movements.contains { $0.autoSource == .recurring })
        let travel = try #require(try destination.fetch(FetchDescriptor<MovementCategory>()).first { $0.id == DefaultCategories.travel })
        #expect(travel.spendingGroup == .need)

        // Un backup della versione precedente (senza i campi nuovi) si importa ancora.
        let old = PocketBackup(accounts: [AccountDTO(id: UUID(), name: "Vecchio", iconName: "banknote.fill", colorHex: "#000000", initialBalanceCents: 5_00, details: "", sortOrder: 0, createdAt: Date())], categories: [], movements: [], budgets: [])
        let oldData = try BackupService.encode(old)
        #expect(!String(decoding: oldData, as: UTF8.self).contains("recurringRules"))
        try BackupService.importBackup(oldData, into: destination)
        #expect(try destination.fetch(FetchDescriptor<Account>()).contains { $0.name == "Vecchio" && $0.kind == .standard })
    }

    @Test("Le categorie per gli interessi vengono aggiunte agli archivi esistenti")
    func interestCategories() throws {
        let store = try TestStore()
        let ids = Set(try store.context.fetch(FetchDescriptor<MovementCategory>()).map(\.id))
        #expect(ids.contains(DefaultCategories.interestIncome))
        #expect(ids.contains(DefaultCategories.interestExpense))
    }

    @Test("Nuovi widget inseriti nella posizione giusta per chi aveva già una Home")
    func newWidgetsPlacement() throws {
        let suite = "pocket-test-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        // Disposizione salvata dalla versione 1.0.
        let old: [HomeWidgetKind] = [.balance, .monthFlow, .categories, .budgets, .recent, .dailySpending, .comparison]
        let stored = old.map { HomeWidgetConfig(kind: $0, isVisible: true) }
        defaults.set(try JSONEncoder().encode(stored), forKey: "pocket.home.layout.v1")

        let layout = HomeLayoutStore(defaults: defaults)
        #expect(layout.widgets.map(\.kind) == [.balance, .forecast, .monthFlow, .categories, .budgets, .spendingRule, .realValue, .recent, .dailySpending, .comparison])
        #expect(layout.isVisible(.forecast))
        #expect(layout.isVisible(.comparison))
    }
}
