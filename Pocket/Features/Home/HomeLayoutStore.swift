import SwiftUI
import Observation

/// Widget disponibili nella Home.
enum HomeWidgetKind: String, Codable, CaseIterable, Identifiable {
    case balance
    case monthFlow
    case categories
    case budgets
    case recent
    case dailySpending
    case comparison

    var id: String { rawValue }

    var title: String {
        switch self {
        case .balance: "Saldo"
        case .monthFlow: "Entrate e uscite del mese"
        case .categories: "Spese per categoria"
        case .budgets: "Budget mensili"
        case .recent: "Ultimi movimenti"
        case .dailySpending: "Spese giornaliere"
        case .comparison: "Confronto con il mese scorso"
        }
    }

    var summary: String {
        switch self {
        case .balance: "Saldo attuale del conto selezionato"
        case .monthFlow: "Totale entrate e uscite del mese"
        case .categories: "Grafico a ciambella delle uscite"
        case .budgets: "Speso, rimanente e avvisi"
        case .recent: "Gli ultimi movimenti registrati"
        case .dailySpending: "Andamento giorno per giorno e media"
        case .comparison: "Uscite ed entrate rispetto al mese prima"
        }
    }

    var systemImage: String {
        switch self {
        case .balance: "eurosign.circle.fill"
        case .monthFlow: "arrow.up.arrow.down.circle.fill"
        case .categories: "chart.pie.fill"
        case .budgets: "target"
        case .recent: "list.bullet"
        case .dailySpending: "chart.bar.fill"
        case .comparison: "arrow.left.and.right.circle.fill"
        }
    }

    var isVisibleByDefault: Bool {
        switch self {
        case .balance, .monthFlow, .categories, .budgets, .recent: true
        case .dailySpending, .comparison: false
        }
    }
}

struct HomeWidgetConfig: Codable, Equatable, Identifiable {
    var kind: HomeWidgetKind
    var isVisible: Bool

    var id: String { kind.rawValue }
}

/// Preferenze dei widget.
struct HomePreferences: Codable, Equatable {
    /// Numero di movimenti nel widget "Ultimi movimenti".
    var recentCount: Int = 5
    /// Mini grafico dell'andamento nel widget del saldo.
    var showsBalanceSparkline: Bool = true
    /// Categorie elencate accanto al grafico a ciambella (le altre vengono raggruppate).
    var categoryRows: Int = 5
}

/// Disposizione della Home: ordine, visibilità e preferenze dei widget.
/// Le modifiche sono immediate e vengono salvate sul dispositivo.
@MainActor
@Observable
final class HomeLayoutStore {
    private(set) var widgets: [HomeWidgetConfig]
    private(set) var preferences: HomePreferences

    private let defaults: UserDefaults?
    private static let layoutKey = "pocket.home.layout.v1"
    private static let preferencesKey = "pocket.home.preferences.v1"

    init(defaults: UserDefaults? = .standard) {
        self.defaults = defaults
        let decoder = JSONDecoder()
        let storedWidgets = defaults?.data(forKey: Self.layoutKey).flatMap { try? decoder.decode([HomeWidgetConfig].self, from: $0) }
        self.widgets = Self.merged(storedWidgets ?? [])
        self.preferences = defaults?.data(forKey: Self.preferencesKey).flatMap { try? decoder.decode(HomePreferences.self, from: $0) } ?? HomePreferences()
    }

    var visibleKinds: [HomeWidgetKind] {
        widgets.filter(\.isVisible).map(\.kind)
    }

    func isVisible(_ kind: HomeWidgetKind) -> Bool {
        widgets.first { $0.kind == kind }?.isVisible ?? false
    }

    func setVisible(_ kind: HomeWidgetKind, _ visible: Bool) {
        guard let index = widgets.firstIndex(where: { $0.kind == kind }) else { return }
        widgets[index].isVisible = visible
        save()
    }

    func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        widgets.move(fromOffsets: source, toOffset: destination)
        save()
    }

    func updatePreferences(_ change: (inout HomePreferences) -> Void) {
        var updated = preferences
        change(&updated)
        preferences = updated
        save()
    }

    func resetToDefaults() {
        widgets = Self.merged([])
        preferences = HomePreferences()
        save()
    }

    private func save() {
        let encoder = JSONEncoder()
        if let data = try? encoder.encode(widgets) { defaults?.set(data, forKey: Self.layoutKey) }
        if let data = try? encoder.encode(preferences) { defaults?.set(data, forKey: Self.preferencesKey) }
    }

    /// Mantiene l'ordine salvato e aggiunge in fondo gli eventuali widget nuovi.
    private static func merged(_ stored: [HomeWidgetConfig]) -> [HomeWidgetConfig] {
        var result: [HomeWidgetConfig] = []
        for config in stored where !result.contains(where: { $0.kind == config.kind }) {
            result.append(config)
        }
        for kind in HomeWidgetKind.allCases where !result.contains(where: { $0.kind == kind }) {
            result.append(HomeWidgetConfig(kind: kind, isVisible: kind.isVisibleByDefault))
        }
        return result
    }
}
