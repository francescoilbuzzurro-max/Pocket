import Foundation
import SwiftData

/// Un conto è un ambiente finanziario completamente indipendente:
/// ha il proprio saldo, i propri movimenti, budget e statistiche.
///
/// Nota CloudKit: tutte le proprietà hanno un valore predefinito e non ci sono
/// vincoli di unicità né relazioni obbligatorie, come richiesto dalla
/// sincronizzazione iCloud di SwiftData. I collegamenti con movimenti e budget
/// avvengono tramite identificatori (`accountID`), più robusti durante la sincronizzazione.
@Model
final class Account {
    var id: UUID = UUID()
    var name: String = ""
    var iconName: String = "creditcard.fill"
    var colorHex: String = "#4F46E5"
    /// Saldo del conto prima di qualsiasi movimento registrato in Pocket, in centesimi.
    var initialBalanceCents: Int = 0
    /// Descrizione facoltativa.
    var details: String = ""
    var sortOrder: Int = 0
    var createdAt: Date = Date()

    init(
        id: UUID = UUID(),
        name: String,
        iconName: String = "creditcard.fill",
        colorHex: String = "#4F46E5",
        initialBalanceCents: Int = 0,
        details: String = "",
        sortOrder: Int = 0,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.iconName = iconName
        self.colorHex = colorHex
        self.initialBalanceCents = initialBalanceCents
        self.details = details
        self.sortOrder = sortOrder
        self.createdAt = createdAt
    }
}

extension Account {
    /// Ordinamento standard dei conti in tutta l'app.
    static var standardSort: [SortDescriptor<Account>] {
        [SortDescriptor(\Account.sortOrder), SortDescriptor(\Account.createdAt)]
    }
}
