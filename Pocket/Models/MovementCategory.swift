import Foundation
import SwiftData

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
}

extension MovementCategory {
    static var standardSort: [SortDescriptor<MovementCategory>] {
        [SortDescriptor(\MovementCategory.sortOrder), SortDescriptor(\MovementCategory.createdAt)]
    }
}
