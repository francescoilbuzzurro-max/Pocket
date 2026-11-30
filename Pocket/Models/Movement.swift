import Foundation
import SwiftData

/// Un movimento finanziario: entrata, uscita oppure una delle due operazioni
/// collegate di un trasferimento tra conti.
///
/// `amountCents` è sempre positivo: il segno dipende da `kind`.
/// Gli importi sono memorizzati in centesimi interi per evitare errori di arrotondamento.
@Model
final class Movement {
    var id: UUID = UUID()
    var accountID: UUID? = nil
    var categoryID: UUID? = nil
    var kindRaw: String = "expense"
    var amountCents: Int = 0
    /// Data effettiva del movimento: determina il mese a cui viene attribuito.
    var date: Date = Date()
    /// Descrizione (facoltativa: se vuota viene mostrato il nome della categoria).
    var title: String = ""
    var notes: String = ""
    /// Identificatore comune alle due operazioni di un trasferimento.
    var transferGroupID: UUID? = nil
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    init(
        id: UUID = UUID(),
        kind: MovementKind,
        amountCents: Int,
        accountID: UUID?,
        categoryID: UUID?,
        date: Date,
        title: String = "",
        notes: String = "",
        transferGroupID: UUID? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.kindRaw = kind.rawValue
        self.amountCents = amountCents
        self.accountID = accountID
        self.categoryID = categoryID
        self.date = date
        self.title = title
        self.notes = notes
        self.transferGroupID = transferGroupID
        self.createdAt = createdAt
        self.updatedAt = createdAt
    }

    var kind: MovementKind {
        get { MovementKind(rawValue: kindRaw) ?? .expense }
        set { kindRaw = newValue.rawValue }
    }
}

extension Movement: MovementRecord {}
