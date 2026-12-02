import Foundation
import SwiftData

// MARK: - Formato del backup

struct AccountDTO: Codable, Equatable, Sendable {
    var id: UUID
    var name: String
    var iconName: String
    var colorHex: String
    var initialBalanceCents: Int
    var details: String
    var sortOrder: Int
    var createdAt: Date
    // Versione 1.1 (campi facoltativi: i backup precedenti restano compatibili).
    var kind: String?
    var depositRateBasisPoints: Int?
    var depositIsCompound: Bool?
    var depositFrequencyMonths: Int?
    var depositAppliesTax: Bool?
    var depositStartDate: Date?
    var depositCreditedThrough: Int?
    var loanPrincipalCents: Int?
    var loanRateBasisPoints: Int?
    var loanMonths: Int?
    var loanStartDate: Date?
    var loanPaymentDay: Int?
    var loanPaymentAccountID: UUID?
    var loanInstallmentsDone: Int?
}

struct CategoryDTO: Codable, Equatable, Sendable {
    var id: UUID
    var name: String
    var iconName: String
    var colorHex: String
    var kind: String
    var isDefault: Bool
    var isFallback: Bool
    var sortOrder: Int
    var createdAt: Date
    var spendingGroup: String?
}

struct MovementDTO: Codable, Equatable, Sendable {
    var id: UUID
    var accountID: UUID?
    var categoryID: UUID?
    var kind: String
    var amountCents: Int
    var date: Date
    var title: String
    var notes: String
    var transferGroupID: UUID?
    var createdAt: Date
    var updatedAt: Date
    var recurringRuleID: UUID?
    var autoSource: String?
}

struct BudgetDTO: Codable, Equatable, Sendable {
    var id: UUID
    var accountID: UUID?
    var categoryID: UUID?
    var limitCents: Int
    var startMonth: Int
    var endMonth: Int?
    var repeatsMonthly: Bool
    var createdAt: Date
}

struct RecurringRuleDTO: Codable, Equatable, Sendable {
    var id: UUID
    var kind: String
    var accountID: UUID?
    var toAccountID: UUID?
    var categoryID: UUID?
    var amountCents: Int
    var title: String
    var notes: String
    var dayOfMonth: Int
    var startMonth: Int
    var endMonth: Int?
    var lastGeneratedMonth: Int
    var isActive: Bool
    var createdAt: Date
}

/// Backup completo di Pocket (file JSON leggibile e reimportabile).
struct PocketBackup: Codable, Equatable, Sendable {
    static let formatIdentifier = "pocket-backup"
    static let currentVersion = 1

    var format: String
    var version: Int
    var exportedAt: Date
    var accounts: [AccountDTO]
    var categories: [CategoryDTO]
    var movements: [MovementDTO]
    var budgets: [BudgetDTO]
    /// Movimenti ricorrenti (1.1). Assente nei backup precedenti.
    var recurringRules: [RecurringRuleDTO]?

    init(
        exportedAt: Date = Date(),
        accounts: [AccountDTO],
        categories: [CategoryDTO],
        movements: [MovementDTO],
        budgets: [BudgetDTO],
        recurringRules: [RecurringRuleDTO] = []
    ) {
        self.format = Self.formatIdentifier
        self.version = Self.currentVersion
        self.exportedAt = exportedAt
        self.accounts = accounts
        self.categories = categories
        self.movements = movements
        self.budgets = budgets
        self.recurringRules = recurringRules.isEmpty ? nil : recurringRules
    }
}

struct ImportSummary: Equatable, Sendable {
    var inserted = 0
    var updated = 0
}

// MARK: - Conversioni modello ↔ DTO

extension Account {
    var dto: AccountDTO {
        var dto = AccountDTO(id: id, name: name, iconName: iconName, colorHex: colorHex, initialBalanceCents: initialBalanceCents, details: details, sortOrder: sortOrder, createdAt: createdAt)
        switch kind {
        case .standard:
            break
        case .deposit:
            dto.kind = kindRaw
            dto.depositRateBasisPoints = depositRateBasisPoints
            dto.depositIsCompound = depositIsCompound
            dto.depositFrequencyMonths = depositFrequencyMonths
            dto.depositAppliesTax = depositAppliesTax
            dto.depositStartDate = depositStartDate
            dto.depositCreditedThrough = depositCreditedThroughRaw
        case .loan:
            dto.kind = kindRaw
            dto.loanPrincipalCents = loanPrincipalCents
            dto.loanRateBasisPoints = loanRateBasisPoints
            dto.loanMonths = loanMonths
            dto.loanStartDate = loanStartDate
            dto.loanPaymentDay = loanPaymentDay
            dto.loanPaymentAccountID = loanPaymentAccountID
            dto.loanInstallmentsDone = loanInstallmentsDone
        }
        return dto
    }

    func apply(_ dto: AccountDTO) {
        name = dto.name
        iconName = dto.iconName
        colorHex = dto.colorHex
        initialBalanceCents = dto.initialBalanceCents
        details = dto.details
        sortOrder = dto.sortOrder
        createdAt = dto.createdAt
        if let value = dto.kind { kindRaw = value }
        if let value = dto.depositRateBasisPoints { depositRateBasisPoints = value }
        if let value = dto.depositIsCompound { depositIsCompound = value }
        if let value = dto.depositFrequencyMonths { depositFrequencyMonths = value }
        if let value = dto.depositAppliesTax { depositAppliesTax = value }
        if let value = dto.depositStartDate { depositStartDate = value }
        if let value = dto.depositCreditedThrough { depositCreditedThroughRaw = value }
        if let value = dto.loanPrincipalCents { loanPrincipalCents = value }
        if let value = dto.loanRateBasisPoints { loanRateBasisPoints = value }
        if let value = dto.loanMonths { loanMonths = value }
        if let value = dto.loanStartDate { loanStartDate = value }
        if let value = dto.loanPaymentDay { loanPaymentDay = value }
        if let value = dto.loanPaymentAccountID { loanPaymentAccountID = value }
        if let value = dto.loanInstallmentsDone { loanInstallmentsDone = value }
    }
}

extension MovementCategory {
    var dto: CategoryDTO {
        CategoryDTO(id: id, name: name, iconName: iconName, colorHex: colorHex, kind: kindRaw, isDefault: isDefault, isFallback: isFallback, sortOrder: sortOrder, createdAt: createdAt, spendingGroup: spendingGroupRaw.isEmpty ? nil : spendingGroupRaw)
    }

    func apply(_ dto: CategoryDTO) {
        name = dto.name
        iconName = dto.iconName
        colorHex = dto.colorHex
        kindRaw = dto.kind
        isDefault = dto.isDefault
        isFallback = dto.isFallback
        sortOrder = dto.sortOrder
        if let value = dto.spendingGroup { spendingGroupRaw = value }
    }
}

extension Movement {
    var dto: MovementDTO {
        MovementDTO(id: id, accountID: accountID, categoryID: categoryID, kind: kindRaw, amountCents: amountCents, date: date, title: title, notes: notes, transferGroupID: transferGroupID, createdAt: createdAt, updatedAt: updatedAt, recurringRuleID: recurringRuleID, autoSource: autoSourceRaw.isEmpty ? nil : autoSourceRaw)
    }

    func apply(_ dto: MovementDTO) {
        accountID = dto.accountID
        categoryID = dto.categoryID
        kindRaw = dto.kind
        amountCents = dto.amountCents
        date = dto.date
        title = dto.title
        notes = dto.notes
        transferGroupID = dto.transferGroupID
        createdAt = dto.createdAt
        updatedAt = dto.updatedAt
        recurringRuleID = dto.recurringRuleID
        autoSourceRaw = dto.autoSource ?? ""
    }
}

extension Budget {
    var dto: BudgetDTO {
        BudgetDTO(id: id, accountID: accountID, categoryID: categoryID, limitCents: limitCents, startMonth: startMonthRaw, endMonth: endMonthRaw, repeatsMonthly: repeatsMonthly, createdAt: createdAt)
    }

    func apply(_ dto: BudgetDTO) {
        accountID = dto.accountID
        categoryID = dto.categoryID
        limitCents = dto.limitCents
        startMonthRaw = dto.startMonth
        endMonthRaw = dto.endMonth
        repeatsMonthly = dto.repeatsMonthly
        createdAt = dto.createdAt
    }
}

extension RecurringRule {
    var dto: RecurringRuleDTO {
        RecurringRuleDTO(id: id, kind: kindRaw, accountID: accountID, toAccountID: toAccountID, categoryID: categoryID, amountCents: amountCents, title: title, notes: notes, dayOfMonth: dayOfMonth, startMonth: startMonthRaw, endMonth: endMonthRaw, lastGeneratedMonth: lastGeneratedMonthRaw, isActive: isActive, createdAt: createdAt)
    }

    func apply(_ dto: RecurringRuleDTO) {
        kindRaw = dto.kind
        accountID = dto.accountID
        toAccountID = dto.toAccountID
        categoryID = dto.categoryID
        amountCents = dto.amountCents
        title = dto.title
        notes = dto.notes
        dayOfMonth = dto.dayOfMonth
        startMonthRaw = dto.startMonth
        endMonthRaw = dto.endMonth
        // Non si torna mai indietro: i mesi già registrati su questo iPhone restano registrati.
        lastGeneratedMonthRaw = max(lastGeneratedMonthRaw, dto.lastGeneratedMonth)
        isActive = dto.isActive
        createdAt = dto.createdAt
    }
}

// MARK: - Servizio

/// Esportazione (JSON e CSV) e importazione dei dati.
@MainActor
enum BackupService {

    static func makeBackup(from context: ModelContext) throws -> PocketBackup {
        let accounts = try context.fetch(FetchDescriptor<Account>(sortBy: Account.standardSort))
        let categories = try context.fetch(FetchDescriptor<MovementCategory>(sortBy: MovementCategory.standardSort))
        let movements = try context.fetch(FetchDescriptor<Movement>(sortBy: [SortDescriptor(\Movement.date)]))
        let budgets = try context.fetch(FetchDescriptor<Budget>(sortBy: [SortDescriptor(\Budget.startMonthRaw)]))
        let rules = try context.fetch(FetchDescriptor<RecurringRule>(sortBy: [SortDescriptor(\RecurringRule.createdAt)]))
        return PocketBackup(
            accounts: accounts.map(\.dto),
            categories: categories.map(\.dto),
            movements: movements.map(\.dto),
            budgets: budgets.map(\.dto),
            recurringRules: rules.map(\.dto)
        )
    }

    static func jsonData(from context: ModelContext) throws -> Data {
        try encode(makeBackup(from: context))
    }

    static func encode(_ backup: PocketBackup) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(backup)
    }

    static func decode(_ data: Data) throws -> PocketBackup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let backup: PocketBackup
        do {
            backup = try decoder.decode(PocketBackup.self, from: data)
        } catch {
            throw PocketError.invalidBackup
        }
        guard backup.format == PocketBackup.formatIdentifier else { throw PocketError.invalidBackup }
        guard backup.version <= PocketBackup.currentVersion else { throw PocketError.unsupportedBackupVersion(backup.version) }
        return backup
    }

    /// Importa un backup unendolo ai dati esistenti: gli elementi con lo stesso
    /// identificatore vengono aggiornati, quelli nuovi aggiunti. Nulla viene eliminato.
    @discardableResult
    static func importBackup(_ data: Data, into context: ModelContext) throws -> ImportSummary {
        try apply(decode(data), to: context)
    }

    @discardableResult
    static func apply(_ backup: PocketBackup, to context: ModelContext) throws -> ImportSummary {
        var summary = ImportSummary()

        let accounts = try index(context.fetch(FetchDescriptor<Account>()), by: \.id)
        for dto in backup.accounts {
            if let existing = accounts[dto.id] {
                existing.apply(dto)
                summary.updated += 1
            } else {
                let account = Account(id: dto.id, name: dto.name)
                account.apply(dto)
                context.insert(account)
                summary.inserted += 1
            }
        }

        let categories = try index(context.fetch(FetchDescriptor<MovementCategory>()), by: \.id)
        for dto in backup.categories {
            if let existing = categories[dto.id] {
                existing.apply(dto)
                summary.updated += 1
            } else {
                let category = MovementCategory(id: dto.id, name: dto.name, iconName: dto.iconName, colorHex: dto.colorHex, kind: .expense, createdAt: dto.createdAt)
                category.apply(dto)
                context.insert(category)
                summary.inserted += 1
            }
        }

        let movements = try index(context.fetch(FetchDescriptor<Movement>()), by: \.id)
        for dto in backup.movements {
            if let existing = movements[dto.id] {
                existing.apply(dto)
                summary.updated += 1
            } else {
                let movement = Movement(id: dto.id, kind: .expense, amountCents: dto.amountCents, accountID: dto.accountID, categoryID: dto.categoryID, date: dto.date)
                movement.apply(dto)
                context.insert(movement)
                summary.inserted += 1
            }
        }

        let budgets = try index(context.fetch(FetchDescriptor<Budget>()), by: \.id)
        for dto in backup.budgets {
            if let existing = budgets[dto.id] {
                existing.apply(dto)
                summary.updated += 1
            } else {
                let budget = Budget(id: dto.id, accountID: dto.accountID, categoryID: dto.categoryID, limitCents: dto.limitCents, startMonth: MonthKey(rawValue: dto.startMonth) ?? .current)
                budget.apply(dto)
                context.insert(budget)
                summary.inserted += 1
            }
        }

        let rules = try index(context.fetch(FetchDescriptor<RecurringRule>()), by: \.id)
        for dto in backup.recurringRules ?? [] {
            if let existing = rules[dto.id] {
                existing.apply(dto)
                summary.updated += 1
            } else {
                let rule = RecurringRule(id: dto.id, kind: .expense, accountID: dto.accountID, categoryID: dto.categoryID, amountCents: dto.amountCents, dayOfMonth: dto.dayOfMonth, startMonth: MonthKey(rawValue: dto.startMonth) ?? .current)
                rule.apply(dto)
                context.insert(rule)
                summary.inserted += 1
            }
        }

        try context.save()
        return summary
    }

    // MARK: CSV

    /// Elenco di tutti i movimenti in formato CSV (separatore ";" e virgola decimale,
    /// compatibile con Excel e Numbers in italiano).
    static func csvData(from context: ModelContext) throws -> Data {
        let accounts = try index(context.fetch(FetchDescriptor<Account>()), by: \.id)
        let categories = try index(context.fetch(FetchDescriptor<MovementCategory>()), by: \.id)
        let movements = try context.fetch(FetchDescriptor<Movement>(sortBy: [SortDescriptor(\Movement.date)]))
        return Data(csvText(movements: movements.map(\.dto), accounts: accounts.mapValues(\.name), categories: categories.mapValues(\.name)).utf8)
    }

    static func csvText(movements: [MovementDTO], accounts: [UUID: String], categories: [UUID: String]) -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.timeZone = .autoupdatingCurrent
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let timeFormatter = DateFormatter()
        timeFormatter.locale = Locale(identifier: "en_US_POSIX")
        timeFormatter.timeZone = .autoupdatingCurrent
        timeFormatter.dateFormat = "HH:mm"

        var lines = ["Data;Ora;Conto;Tipo;Categoria;Descrizione;Note;Importo;ID trasferimento"]
        for movement in movements {
            let kind = MovementKind(rawValue: movement.kind) ?? .expense
            let signed = movement.amountCents * kind.sign
            let fields = [
                dateFormatter.string(from: movement.date),
                timeFormatter.string(from: movement.date),
                movement.accountID.flatMap { accounts[$0] } ?? "Conto eliminato",
                kind.displayName,
                movement.categoryID.flatMap { categories[$0] } ?? "",
                movement.title,
                movement.notes,
                Money.plainDecimalString(signed),
                movement.transferGroupID?.uuidString ?? "",
            ]
            lines.append(fields.map(csvField).joined(separator: ";"))
        }
        // BOM iniziale: Excel riconosce così la codifica UTF-8 (lettere accentate corrette).
        return "\u{FEFF}" + lines.joined(separator: "\r\n") + "\r\n"
    }

    static func csvField(_ value: String) -> String {
        let needsQuotes = value.contains(";") || value.contains("\"") || value.contains("\n") || value.contains("\r")
        guard needsQuotes else { return value }
        return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    // MARK: Utilità

    /// Dizionario per identificatore che tollera eventuali duplicati (tiene il primo).
    private static func index<T>(_ items: [T], by key: KeyPath<T, UUID>) -> [UUID: T] {
        var result: [UUID: T] = [:]
        for item in items where result[item[keyPath: key]] == nil {
            result[item[keyPath: key]] = item
        }
        return result
    }
}
