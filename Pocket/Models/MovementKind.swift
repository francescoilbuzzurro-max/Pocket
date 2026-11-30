import Foundation

/// Tipologia di un movimento.
///
/// I trasferimenti tra conti hanno due tipologie dedicate (`transferIn` e `transferOut`)
/// così da modificare il saldo senza essere mai conteggiati come entrate o uscite
/// nelle statistiche, nei grafici e nei budget.
enum MovementKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case income
    case expense
    case transferIn
    case transferOut

    var id: String { rawValue }

    var isTransfer: Bool { self == .transferIn || self == .transferOut }

    /// +1 se il movimento aumenta il saldo del conto, -1 se lo diminuisce.
    var sign: Int {
        switch self {
        case .income, .transferIn: 1
        case .expense, .transferOut: -1
        }
    }

    var displayName: String {
        switch self {
        case .income: "Entrata"
        case .expense: "Uscita"
        case .transferIn: "Trasferimento in entrata"
        case .transferOut: "Trasferimento in uscita"
        }
    }

    /// Tipo di categoria compatibile con il movimento (nil per i trasferimenti).
    var categoryKind: CategoryKind? {
        switch self {
        case .income: .income
        case .expense: .expense
        case .transferIn, .transferOut: nil
        }
    }
}

/// Le categorie sono organizzate separatamente per entrate e uscite.
enum CategoryKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case expense
    case income

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .expense: "Uscite"
        case .income: "Entrate"
        }
    }
}
