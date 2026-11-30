import Foundation

/// Filtri dello storico dei movimenti.
struct MovementFilter: Equatable {
    enum TypeFilter: String, CaseIterable, Identifiable {
        case all
        case income
        case expense
        case transfers

        var id: String { rawValue }

        var title: String {
            switch self {
            case .all: "Tutti"
            case .income: "Entrate"
            case .expense: "Uscite"
            case .transfers: "Trasf."
            }
        }
    }

    var type: TypeFilter = .all
    var categoryIDs: Set<UUID> = []
    /// Primo giorno incluso.
    var startDate: Date?
    /// Ultimo giorno incluso.
    var endDate: Date?

    var isActive: Bool { activeCount > 0 }

    var activeCount: Int {
        (type == .all ? 0 : 1) + (categoryIDs.isEmpty ? 0 : 1) + (startDate == nil && endDate == nil ? 0 : 1)
    }

    /// Movimenti di una categoria in un mese (usato dal grafico a ciambella della Home).
    static func category(_ id: UUID, month: MonthKey) -> MovementFilter {
        let calendar = Calendar.pocket
        let lastDay = calendar.date(byAdding: .day, value: -1, to: month.endDate(calendar: calendar)) ?? month.startDate(calendar: calendar)
        return MovementFilter(type: .all, categoryIDs: [id], startDate: month.startDate(calendar: calendar), endDate: lastDay)
    }

    /// Verifica tipo, categoria, intervallo di date e ricerca (descrizione e note).
    func matches(_ movement: Movement, searchText: String, calendar: Calendar = .pocket) -> Bool {
        switch type {
        case .all: break
        case .income: guard movement.kind == .income else { return false }
        case .expense: guard movement.kind == .expense else { return false }
        case .transfers: guard movement.kind.isTransfer else { return false }
        }

        if !categoryIDs.isEmpty {
            guard let categoryID = movement.categoryID, categoryIDs.contains(categoryID) else { return false }
        }

        if let startDate, movement.date < calendar.startOfDay(for: startDate) {
            return false
        }
        if let endDate,
           let endExclusive = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: endDate)),
           movement.date >= endExclusive {
            return false
        }

        let query = searchText.trimmed
        if !query.isEmpty {
            guard movement.title.localizedStandardContains(query) || movement.notes.localizedStandardContains(query) else {
                return false
            }
        }
        return true
    }
}

/// Movimenti di uno stesso giorno.
struct DaySection: Identifiable {
    let day: Date
    let movements: [Movement]

    var id: Date { day }

    /// Entrate − uscite del giorno (i trasferimenti non sono conteggiati).
    var netCents: Int {
        movements.reduce(0) { partial, movement in
            movement.kind.isTransfer ? partial : partial + movement.signedAmountCents
        }
    }

    static func make(from movements: [Movement], calendar: Calendar = .pocket) -> [DaySection] {
        let groups = Dictionary(grouping: movements) { movement in calendar.startOfDay(for: movement.date) }
        return groups
            .map { entry in
                DaySection(day: entry.key, movements: entry.value.sorted { lhs, rhs in lhs.date > rhs.date })
            }
            .sorted { lhs, rhs in lhs.day > rhs.day }
    }
}
