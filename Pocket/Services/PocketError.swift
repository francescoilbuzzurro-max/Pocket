import Foundation

/// Errori mostrati all'utente, con messaggi in italiano.
enum PocketError: LocalizedError, Equatable {
    case invalidAmount
    case missingAccount
    case missingCategory
    case sameAccount
    case emptyName
    case protectedCategory
    case budgetConflict
    case notFound
    case invalidBackup
    case unsupportedBackupVersion(Int)
    case invalidPeriod
    case invalidRate
    case invalidLoan
    case missingPaymentAccount

    var errorDescription: String? {
        switch self {
        case .invalidAmount: "Inserisci un importo maggiore di zero."
        case .missingAccount: "Seleziona un conto."
        case .missingCategory: "Seleziona una categoria."
        case .sameAccount: "Il conto di origine e quello di destinazione devono essere diversi."
        case .emptyName: "Inserisci un nome."
        case .protectedCategory: "Le categorie predefinite non possono essere eliminate."
        case .budgetConflict: "Esiste già un budget per questa categoria nello stesso periodo."
        case .notFound: "L'elemento non esiste più."
        case .invalidBackup: "Il file selezionato non è un backup di Pocket valido."
        case .unsupportedBackupVersion(let version): "Questo backup (versione \(version)) è stato creato da una versione più recente di Pocket."
        case .invalidPeriod: "L'ultimo mese non può essere precedente al primo."
        case .invalidRate: "Inserisci un tasso valido (da 0 a 100%)."
        case .invalidLoan: "Inserisci importo, tasso e durata del prestito."
        case .missingPaymentAccount: "Scegli il conto da cui pagare le rate (diverso dal prestito)."
        }
    }
}
