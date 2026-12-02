import Foundation
import SwiftData

struct AccountDraft: Equatable {
    var name: String
    var iconName: String
    var colorHex: String
    var initialBalanceCents: Int
    var details: String = ""
    /// Solo `.standard` o `.deposit`: i prestiti si creano con `AccountService.createLoan`.
    var kind: AccountKind = .standard
    var deposit: DepositSettings? = nil
}

/// Impostazioni di un conto deposito.
struct DepositSettings: Equatable {
    /// Tasso annuo lordo in centesimi di punto (600 = 6%).
    var rateBasisPoints: Int
    var isCompound: Bool = true
    var frequencyMonths: Int = 1
    var appliesTax: Bool = true
    /// Da quando maturano gli interessi.
    var startDate: Date = Date()
}

/// Dati di un nuovo prestito.
struct LoanDraft: Equatable {
    var name: String
    var iconName: String = "building.columns.fill"
    var colorHex: String = "#DC2626"
    var details: String = ""
    var principalCents: Int
    /// TAN in centesimi di punto (650 = 6,50%).
    var rateBasisPoints: Int
    var months: Int
    /// Data in cui si riceve il denaro: la prima rata scade il mese successivo.
    var startDate: Date
    var paymentDay: Int
    /// Conto da cui escono le rate.
    var paymentAccountID: UUID?
    /// Conto su cui accreditare l'importo ricevuto (nil = già ricevuto in passato).
    var receivingAccountID: UUID?

    var terms: LoanTerms { LoanTerms(principalCents: principalCents, rateBasisPoints: rateBasisPoints, months: months) }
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
        try applyKind(draft, to: account)
        context.insert(account)
        try context.save()
        AutomationService.run(in: context)
        return account
    }

    /// Crea un prestito. Il saldo del conto prestito è il debito residuo (negativo).
    ///
    /// - Se `receivingAccountID` è indicato, l'importo viene accreditato su quel conto
    ///   con un trasferimento alla data di erogazione.
    /// - Se l'importo era già stato ricevuto (nessun conto di accredito), le rate già scadute
    ///   si considerano pagate e NON vengono registrate: il debito di partenza è già ridotto
    ///   della loro quota capitale. Se invece l'erogazione viene registrata in Pocket, viene
    ///   registrata anche tutta la storia delle rate.
    /// - Le rate successive vengono registrate da sole alla scadenza: quota capitale come
    ///   trasferimento dal conto di pagamento al prestito, quota interessi come uscita
    ///   nella categoria «Interessi passivi».
    @discardableResult
    static func createLoan(_ draft: LoanDraft, in context: ModelContext, now: Date = Date(), calendar: Calendar = .pocket) throws -> Account {
        let name = draft.name.trimmed
        guard !name.isEmpty else { throw PocketError.emptyName }
        let terms = draft.terms
        guard terms.isValid, draft.principalCents <= Money.maxCents, (1...600).contains(draft.months) else { throw PocketError.invalidLoan }
        guard (0...10_000).contains(draft.rateBasisPoints) else { throw PocketError.invalidRate }
        guard draft.paymentAccountID != nil else { throw PocketError.missingPaymentAccount }

        let paymentDay = min(max(1, draft.paymentDay), 31)
        let alreadyPaid = draft.receivingAccountID == nil
            ? LoanEngine.installmentsDue(by: now, terms: terms, startDate: draft.startDate, paymentDay: paymentDay, calendar: calendar)
            : 0
        let principalPaid = draft.principalCents - LoanEngine.residual(after: alreadyPaid, terms: terms)

        let existing = try context.fetch(FetchDescriptor<Account>())
        let account = Account(
            name: name,
            iconName: draft.iconName,
            colorHex: draft.colorHex,
            initialBalanceCents: (draft.receivingAccountID == nil ? -draft.principalCents : 0) + principalPaid,
            details: draft.details.trimmed,
            sortOrder: (existing.map(\.sortOrder).max() ?? -1) + 1
        )
        account.kind = .loan
        account.loanPrincipalCents = draft.principalCents
        account.loanRateBasisPoints = draft.rateBasisPoints
        account.loanMonths = draft.months
        account.loanStartDate = draft.startDate
        account.loanPaymentDay = paymentDay
        account.loanPaymentAccountID = draft.paymentAccountID
        account.loanInstallmentsDone = alreadyPaid
        context.insert(account)

        if let receiving = draft.receivingAccountID, receiving != account.id {
            AutomationService.insertTransfer(
                outID: StableID.make(account.id, "erogazione", "uscita"),
                inID: StableID.make(account.id, "erogazione", "entrata"),
                group: StableID.make(account.id, "erogazione", "gruppo"),
                from: account.id,
                to: receiving,
                cents: draft.principalCents,
                date: draft.startDate,
                title: "Erogazione \(name)",
                notes: "Importo del prestito ricevuto.",
                source: .loanDisbursement,
                ruleID: nil,
                in: context
            )
        }
        try context.save()
        AutomationService.run(in: context, now: now, calendar: calendar)
        return account
    }

    /// Modifica conto e giorno di pagamento delle rate di un prestito.
    static func updateLoanPayment(_ account: Account, paymentAccountID: UUID?, paymentDay: Int, in context: ModelContext) throws {
        guard account.kind == .loan else { return }
        guard let paymentAccountID, paymentAccountID != account.id else { throw PocketError.missingPaymentAccount }
        account.loanPaymentAccountID = paymentAccountID
        account.loanPaymentDay = min(max(1, paymentDay), 31)
        try context.save()
    }

    private static func applyKind(_ draft: AccountDraft, to account: Account) throws {
        switch draft.kind {
        case .standard:
            if account.kind != .loan { account.kind = .standard }
        case .deposit:
            guard let settings = draft.deposit else { throw PocketError.invalidRate }
            guard (0...10_000).contains(settings.rateBasisPoints) else { throw PocketError.invalidRate }
            let wasDeposit = account.kind == .deposit
            account.kind = .deposit
            account.depositRateBasisPoints = settings.rateBasisPoints
            account.depositIsCompound = settings.isCompound
            account.depositFrequencyMonths = DepositTerms.allowedFrequencies.contains(settings.frequencyMonths) ? settings.frequencyMonths : 1
            account.depositAppliesTax = settings.appliesTax
            // La data di partenza conta solo finché non è stato accreditato nulla.
            if !wasDeposit || account.depositCreditedThroughRaw == 0 {
                account.depositStartDate = settings.startDate
            }
            if !wasDeposit { account.depositCreditedThroughRaw = 0 }
        case .loan:
            break
        }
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
        if account.kind != .loan {
            try applyKind(draft, to: account)
        }
        try context.save()
        AutomationService.run(in: context)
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
        // I movimenti ricorrenti che usano il conto vengono eliminati (quelli già registrati
        // negli altri conti restano).
        let rules = try context.fetch(FetchDescriptor<RecurringRule>(predicate: #Predicate<RecurringRule> { $0.accountID == target || $0.toAccountID == target }))
        for rule in rules { context.delete(rule) }
        context.delete(account)
        try context.save()
    }
}
