import Foundation
import SwiftData

/// Tipo di conto.
///
/// - `standard`: conto normale (contanti, conto bancario, carta…).
/// - `deposit`: conto deposito che matura interessi accreditati automaticamente.
/// - `loan`: prestito; il saldo è negativo e rappresenta il debito residuo.
enum AccountKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case standard
    case deposit
    case loan

    var id: String { rawValue }

    var title: String {
        switch self {
        case .standard: "Normale"
        case .deposit: "Deposito"
        case .loan: "Prestito"
        }
    }

    var systemImage: String {
        switch self {
        case .standard: "creditcard.fill"
        case .deposit: "chart.line.uptrend.xyaxis"
        case .loan: "building.columns.fill"
        }
    }
}

/// Un conto è un ambiente finanziario completamente indipendente:
/// ha il proprio saldo, i propri movimenti, budget e statistiche.
///
/// Nota CloudKit: tutte le proprietà hanno un valore predefinito e non ci sono
/// vincoli di unicità né relazioni obbligatorie, come richiesto dalla
/// sincronizzazione iCloud di SwiftData. I collegamenti con movimenti e budget
/// avvengono tramite identificatori (`accountID`), più robusti durante la sincronizzazione.
///
/// Le proprietà aggiunte nella versione 1.1 (tipo di conto, deposito, prestito) hanno
/// tutte un valore predefinito: i conti già esistenti vengono aggiornati automaticamente
/// come conti normali, senza perdere dati.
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

    // MARK: Tipo di conto (1.1)

    var kindRaw: String = "standard"

    // MARK: Conto deposito

    /// Tasso annuo lordo in centesimi di punto: 600 = 6,00%.
    var depositRateBasisPoints: Int = 0
    /// Interesse composto (gli interessi accreditati maturano a loro volta interessi).
    var depositIsCompound: Bool = true
    /// Ogni quanti mesi vengono accreditati gli interessi: 1, 3, 6 o 12.
    var depositFrequencyMonths: Int = 1
    /// Applica la ritenuta fiscale del 26% (accredito netto).
    var depositAppliesTax: Bool = true
    /// Da quando maturano gli interessi.
    var depositStartDate: Date = Date()
    /// Ultimo mese (yyyymm) già coperto da un accredito di interessi (0 = nessuno).
    var depositCreditedThroughRaw: Int = 0

    // MARK: Prestito

    /// Importo ricevuto, in centesimi.
    var loanPrincipalCents: Int = 0
    /// TAN in centesimi di punto: 650 = 6,50%.
    var loanRateBasisPoints: Int = 0
    /// Numero di rate mensili.
    var loanMonths: Int = 0
    /// Data di erogazione: la prima rata scade il mese successivo.
    var loanStartDate: Date = Date()
    /// Giorno del mese in cui viene pagata la rata (1...31).
    var loanPaymentDay: Int = 1
    /// Conto da cui vengono pagate le rate.
    var loanPaymentAccountID: UUID? = nil
    /// Rate già registrate o considerate pagate.
    var loanInstallmentsDone: Int = 0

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

    var kind: AccountKind {
        get { AccountKind(rawValue: kindRaw) ?? .standard }
        set { kindRaw = newValue.rawValue }
    }

    /// Parametri del conto deposito pronti per i calcoli.
    var depositTerms: DepositTerms {
        DepositTerms(
            rateBasisPoints: depositRateBasisPoints,
            isCompound: depositIsCompound,
            frequencyMonths: depositFrequencyMonths,
            appliesTax: depositAppliesTax
        )
    }

    /// Parametri del prestito pronti per i calcoli.
    var loanTerms: LoanTerms {
        LoanTerms(principalCents: loanPrincipalCents, rateBasisPoints: loanRateBasisPoints, months: loanMonths)
    }
}

extension Account {
    /// Ordinamento standard dei conti in tutta l'app.
    static var standardSort: [SortDescriptor<Account>] {
        [SortDescriptor(\Account.sortOrder), SortDescriptor(\Account.createdAt)]
    }
}
