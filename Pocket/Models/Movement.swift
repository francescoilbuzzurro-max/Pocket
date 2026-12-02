import Foundation
import SwiftData

/// Origine di un movimento registrato automaticamente da Pocket.
enum AutoSource: String, Codable, Sendable {
    /// Inserito a mano.
    case manual = ""
    /// Generato da un'entrata, uscita o trasferimento ricorrente.
    case recurring
    /// Interessi di un conto deposito.
    case depositInterest
    /// Quota capitale della rata di un prestito (trasferimento).
    case loanPrincipal
    /// Quota interessi della rata di un prestito (uscita).
    case loanInterest
    /// Accredito dell'importo di un prestito (trasferimento).
    case loanDisbursement

    var label: String? {
        switch self {
        case .manual: nil
        case .recurring: "Registrato automaticamente (ricorrente)"
        case .depositInterest: "Interessi accreditati automaticamente"
        case .loanPrincipal, .loanInterest: "Rata del prestito registrata automaticamente"
        case .loanDisbursement: "Erogazione del prestito"
        }
    }
}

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
    /// Regola ricorrente che ha generato il movimento (1.1).
    var recurringRuleID: UUID? = nil
    /// Origine automatica del movimento (1.1); vuoto = inserito a mano.
    var autoSourceRaw: String = ""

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

    var autoSource: AutoSource {
        get { AutoSource(rawValue: autoSourceRaw) ?? .manual }
        set { autoSourceRaw = newValue.rawValue }
    }
}

extension Movement: MovementRecord {}
