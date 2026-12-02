import Foundation

/// Descrizione di una categoria predefinita.
struct DefaultCategoryDefinition: Sendable {
    let id: UUID
    let name: String
    let iconName: String
    let colorHex: String
    let kind: CategoryKind
    let isFallback: Bool
    let sortOrder: Int
}

/// Categorie predefinite con identificatori FISSI.
///
/// Gli identificatori fissi sono essenziali per iCloud: se un nuovo iPhone crea le
/// categorie predefinite prima di aver scaricato i dati, i duplicati hanno lo stesso
/// identificatore e vengono uniti automaticamente (vedi `DataMaintenance`).
enum DefaultCategories {
    // Uscite
    static let food = id("E001")
    static let transport = id("E002")
    static let travel = id("E003")
    static let shopping = id("E004")
    static let entertainment = id("E005")
    static let health = id("E006")
    static let home = id("E007")
    static let technology = id("E008")
    static let education = id("E009")
    static let subscriptions = id("E010")
    static let otherExpense = id("E011")
    /// Interessi pagati sui prestiti (1.1).
    static let interestExpense = id("E012")
    // Entrate
    static let salary = id("A001")
    static let gifts = id("A002")
    static let refunds = id("A003")
    static let sales = id("A004")
    static let otherIncome = id("A005")
    /// Interessi dei conti deposito (1.1).
    static let interestIncome = id("A006")

    static let all: [DefaultCategoryDefinition] = [
        .init(id: food, name: "Cibo e bevande", iconName: "fork.knife", colorHex: "#F59E0B", kind: .expense, isFallback: false, sortOrder: 0),
        .init(id: transport, name: "Trasporti", iconName: "car.fill", colorHex: "#3B82F6", kind: .expense, isFallback: false, sortOrder: 1),
        .init(id: travel, name: "Viaggi e vacanze", iconName: "airplane", colorHex: "#06B6D4", kind: .expense, isFallback: false, sortOrder: 2),
        .init(id: shopping, name: "Shopping", iconName: "bag.fill", colorHex: "#EC4899", kind: .expense, isFallback: false, sortOrder: 3),
        .init(id: entertainment, name: "Intrattenimento", iconName: "gamecontroller.fill", colorHex: "#8B5CF6", kind: .expense, isFallback: false, sortOrder: 4),
        .init(id: health, name: "Salute", iconName: "heart.fill", colorHex: "#14B8A6", kind: .expense, isFallback: false, sortOrder: 5),
        .init(id: home, name: "Casa", iconName: "house.fill", colorHex: "#F97316", kind: .expense, isFallback: false, sortOrder: 6),
        .init(id: technology, name: "Tecnologia", iconName: "laptopcomputer", colorHex: "#6366F1", kind: .expense, isFallback: false, sortOrder: 7),
        .init(id: education, name: "Istruzione", iconName: "graduationcap.fill", colorHex: "#84CC16", kind: .expense, isFallback: false, sortOrder: 8),
        .init(id: subscriptions, name: "Abbonamenti", iconName: "arrow.triangle.2.circlepath", colorHex: "#D946EF", kind: .expense, isFallback: false, sortOrder: 9),
        .init(id: interestExpense, name: "Interessi passivi", iconName: "percent", colorHex: "#B91C1C", kind: .expense, isFallback: false, sortOrder: 10),
        .init(id: otherExpense, name: "Altro", iconName: "ellipsis.circle.fill", colorHex: "#94A3B8", kind: .expense, isFallback: true, sortOrder: 100),

        .init(id: salary, name: "Stipendio", iconName: "briefcase.fill", colorHex: "#22C55E", kind: .income, isFallback: false, sortOrder: 0),
        .init(id: gifts, name: "Regali", iconName: "gift.fill", colorHex: "#F472B6", kind: .income, isFallback: false, sortOrder: 1),
        .init(id: refunds, name: "Rimborsi", iconName: "arrow.uturn.backward.circle.fill", colorHex: "#38BDF8", kind: .income, isFallback: false, sortOrder: 2),
        .init(id: sales, name: "Vendite", iconName: "tag.fill", colorHex: "#EAB308", kind: .income, isFallback: false, sortOrder: 3),
        .init(id: interestIncome, name: "Interessi", iconName: "percent", colorHex: "#10B981", kind: .income, isFallback: false, sortOrder: 4),
        .init(id: otherIncome, name: "Altre entrate", iconName: "plus.circle.fill", colorHex: "#94A3B8", kind: .income, isFallback: true, sortOrder: 100),
    ]

    /// Categorie predefinite considerate "bisogni" nella regola 50/30/20.
    /// Tutte le altre (e quelle nuove) partono come "desideri" e si possono cambiare.
    static let needs: Set<UUID> = [food, transport, health, home, education, interestExpense]

    static func defaultSpendingGroup(for categoryID: UUID) -> SpendingGroup {
        needs.contains(categoryID) ? .need : .want
    }

    /// Categoria che riceve i movimenti di una categoria eliminata.
    static func fallbackID(for kind: CategoryKind) -> UUID {
        kind == .expense ? otherExpense : otherIncome
    }

    private static func id(_ suffix: String) -> UUID {
        guard let uuid = UUID(uuidString: "C0FFEE00-0000-4000-8000-00000000" + suffix) else {
            preconditionFailure("Identificatore di categoria non valido: \(suffix)")
        }
        return uuid
    }
}

extension MovementCategory {
    convenience init(definition: DefaultCategoryDefinition, createdAt: Date = Date()) {
        self.init(
            id: definition.id,
            name: definition.name,
            iconName: definition.iconName,
            colorHex: definition.colorHex,
            kind: definition.kind,
            isDefault: true,
            isFallback: definition.isFallback,
            sortOrder: definition.sortOrder,
            createdAt: createdAt
        )
    }
}
