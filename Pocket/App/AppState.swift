import Foundation
import Observation

/// Richiesta di apertura della schermata di registrazione (pulsante "+" o scorciatoie).
struct ComposerRequest: Identifiable, Equatable {
    enum Preset: Equatable {
        case expense
        case income
        case transfer
    }

    let id = UUID()
    var preset: Preset
}

/// Stato condiviso dell'interfaccia: conto selezionato e mese visualizzato.
///
/// Il conto selezionato viene ricordato separatamente per i dati reali e per quelli
/// dimostrativi, e resta salvato anche dopo la chiusura dell'app.
@MainActor
@Observable
final class AppState {
    /// Mese visualizzato in Home, Statistiche e Budget. All'avvio è sempre il mese corrente.
    var selectedMonth: MonthKey = .current
    private(set) var selectedAccountID: UUID?
    var composer: ComposerRequest?

    @ObservationIgnored private var mode: DataStoreController.Mode
    private let defaults: UserDefaults?

    init(mode: DataStoreController.Mode, defaults: UserDefaults? = .standard) {
        self.mode = mode
        self.defaults = defaults
        self.selectedAccountID = Self.storedSelection(mode: mode, defaults: defaults)
    }

    /// Da chiamare quando si passa tra dati reali e dimostrativi.
    func configure(for mode: DataStoreController.Mode) {
        self.mode = mode
        selectedAccountID = Self.storedSelection(mode: mode, defaults: defaults)
        selectedMonth = .current
        composer = nil
    }

    func selectAccount(_ id: UUID?) {
        guard selectedAccountID != id else { return }
        selectedAccountID = id
        defaults?.set(id?.uuidString, forKey: Self.storageKey(for: mode))
    }

    /// Se il conto selezionato non esiste più (es. eliminato), seleziona il primo disponibile.
    func ensureValidSelection(in accounts: [Account]) {
        guard !accounts.isEmpty else { return }
        if let selectedAccountID, accounts.contains(where: { $0.id == selectedAccountID }) { return }
        selectAccount(accounts.first?.id)
    }

    /// Il conto attivo: tutta l'app mostra esclusivamente i suoi dati.
    func resolvedAccount(from accounts: [Account]) -> Account? {
        if let selectedAccountID, let match = accounts.first(where: { $0.id == selectedAccountID }) {
            return match
        }
        return accounts.first
    }

    func presentComposer(_ preset: ComposerRequest.Preset) {
        composer = ComposerRequest(preset: preset)
    }

    private static func storageKey(for mode: DataStoreController.Mode) -> String {
        "pocket.selectedAccount.\(mode.rawValue)"
    }

    private static func storedSelection(mode: DataStoreController.Mode, defaults: UserDefaults?) -> UUID? {
        guard let raw = defaults?.string(forKey: storageKey(for: mode)) else { return nil }
        return UUID(uuidString: raw)
    }
}
