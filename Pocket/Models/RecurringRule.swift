import Foundation
import SwiftData

/// Tipo di movimento ricorrente.
enum RecurringKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case expense
    case income
    case transfer

    var id: String { rawValue }

    var title: String {
        switch self {
        case .expense: "Uscita"
        case .income: "Entrata"
        case .transfer: "Trasferimento"
        }
    }

    /// Segno sul conto principale della regola.
    var sign: Int {
        switch self {
        case .income: 1
        case .expense, .transfer: -1
        }
    }

    var categoryKind: CategoryKind? {
        switch self {
        case .expense: .expense
        case .income: .income
        case .transfer: nil
        }
    }
}

/// Entrata, uscita o trasferimento che si ripete ogni mese (affitto, stipendio,
/// abbonamenti, accantonamento…). Pocket lo registra da solo, senza chiedere conferma,
/// quando arriva il giorno previsto.
///
/// Nota CloudKit: tutte le proprietà hanno un valore predefinito, nessuna relazione.
@Model
final class RecurringRule {
    var id: UUID = UUID()
    var kindRaw: String = "expense"
    /// Conto su cui viene registrato il movimento (per i trasferimenti: conto di origine).
    var accountID: UUID? = nil
    /// Solo per i trasferimenti: conto di destinazione.
    var toAccountID: UUID? = nil
    var categoryID: UUID? = nil
    var amountCents: Int = 0
    var title: String = ""
    var notes: String = ""
    /// Giorno del mese (1...31). Nei mesi più corti si usa l'ultimo giorno.
    var dayOfMonth: Int = 1
    /// Primo mese (yyyymm).
    var startMonthRaw: Int = 0
    /// Ultimo mese incluso (nil = senza scadenza).
    var endMonthRaw: Int? = nil
    /// Ultimo mese già registrato (0 = nessuno). Evita doppioni e non ricrea
    /// i movimenti che l'utente ha eliminato.
    var lastGeneratedMonthRaw: Int = 0
    var isActive: Bool = true
    var createdAt: Date = Date()

    init(
        id: UUID = UUID(),
        kind: RecurringKind,
        accountID: UUID?,
        toAccountID: UUID? = nil,
        categoryID: UUID?,
        amountCents: Int,
        title: String = "",
        notes: String = "",
        dayOfMonth: Int,
        startMonth: MonthKey,
        endMonth: MonthKey? = nil,
        lastGeneratedMonthRaw: Int = 0,
        isActive: Bool = true,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.kindRaw = kind.rawValue
        self.accountID = accountID
        self.toAccountID = toAccountID
        self.categoryID = categoryID
        self.amountCents = amountCents
        self.title = title
        self.notes = notes
        self.dayOfMonth = dayOfMonth
        self.startMonthRaw = startMonth.rawValue
        self.endMonthRaw = endMonth?.rawValue
        self.lastGeneratedMonthRaw = lastGeneratedMonthRaw
        self.isActive = isActive
        self.createdAt = createdAt
    }

    var kind: RecurringKind {
        get { RecurringKind(rawValue: kindRaw) ?? .expense }
        set { kindRaw = newValue.rawValue }
    }

    var schedule: RecurrenceSchedule {
        RecurrenceSchedule(
            dayOfMonth: dayOfMonth,
            startMonthRaw: startMonthRaw,
            endMonthRaw: endMonthRaw,
            lastGeneratedMonthRaw: lastGeneratedMonthRaw,
            isActive: isActive
        )
    }
}
