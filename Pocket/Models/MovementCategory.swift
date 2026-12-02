import Foundation
import SwiftData

/// Gruppo di una categoria di uscita per la regola 50/30/20.
enum SpendingGroup: String, Codable, CaseIterable, Identifiable, Sendable {
    /// Bisogni: spese necessarie (casa, cibo, trasporti, salute…). Obiettivo ≤ 50%.
    case need
    /// Desideri: spese non indispensabili (svago, shopping, viaggi…). Obiettivo ≤ 30%.
    case want

    var id: String { rawValue }

    var title: String {
        switch self {
        case .need: "Bisogni"
        case .want: "Desideri"
        }
    }

    var example: String {
        switch self {
        case .need: "Spese necessarie: casa, cibo, trasporti, salute"
        case .want: "Spese non indispensabili: svago, shopping, viaggi"
        }
    }
}

/// Categoria di entrata o di uscita.
///
/// Le categorie predefinite hanno identificatori fissi (vedi `DefaultCategories`):
/// così, se due dispositivi le creano entrambi prima di sincronizzarsi,
/// i duplicati vengono riconosciuti ed eliminati senza perdere riferimenti.
@Model
final class MovementCategory {
    var id: UUID = UUID()
    var name: String = ""
    var iconName: String = "tag.fill"
    var colorHex: String = "#94A3B8"
    var kindRaw: String = "expense"
    /// Le categorie predefinite possono essere personalizzate ma non eliminate.
    var isDefault: Bool = false
    /// "Altro" e "Altre entrate": ricevono i movimenti delle categorie eliminate.
    var isFallback: Bool = false
    var sortOrder: Int = 0
    var createdAt: Date = Date()
    /// Gruppo per la regola 50/30/20 (1.1). Vuoto = scelta automatica.
    var spendingGroupRaw: String = ""

    init(
        id: UUID = UUID(),
        name: String,
        iconName: String,
        colorHex: String,
        kind: CategoryKind,
        isDefault: Bool = false,
        isFallback: Bool = false,
        sortOrder: Int = 0,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.iconName = iconName
        self.colorHex = colorHex
        self.kindRaw = kind.rawValue
        self.isDefault = isDefault
        self.isFallback = isFallback
        self.sortOrder = sortOrder
        self.createdAt = createdAt
    }

    var kind: CategoryKind {
        get { CategoryKind(rawValue: kindRaw) ?? .expense }
        set { kindRaw = newValue.rawValue }
    }

    /// Gruppo 50/30/20: quello scelto dall'utente oppure quello predefinito.
    var spendingGroup: SpendingGroup {
        get { SpendingGroup(rawValue: spendingGroupRaw) ?? DefaultCategories.defaultSpendingGroup(for: id) }
        set { spendingGroupRaw = newValue.rawValue }
    }
}

extension MovementCategory {
    static var standardSort: [SortDescriptor<MovementCategory>] {
        [SortDescriptor(\MovementCategory.sortOrder), SortDescriptor(\MovementCategory.createdAt)]
    }
}
