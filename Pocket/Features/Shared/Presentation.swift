import SwiftUI

/// Accesso rapido alle categorie per identificatore.
struct CategoryLookup {
    private let byID: [UUID: MovementCategory]

    init(_ categories: [MovementCategory]) {
        var map: [UUID: MovementCategory] = [:]
        for category in categories where map[category.id] == nil {
            map[category.id] = category
        }
        byID = map
    }

    subscript(id: UUID?) -> MovementCategory? {
        guard let id else { return nil }
        return byID[id]
    }

    func name(for id: UUID?) -> String {
        self[id]?.name ?? "Senza categoria"
    }

    func color(for id: UUID?) -> Color {
        Color(hex: self[id]?.colorHex ?? "#94A3B8")
    }

    func icon(for id: UUID?) -> String {
        self[id]?.iconName ?? "questionmark.circle.fill"
    }
}

/// Dati pronti per mostrare un movimento in una riga.
struct MovementRowModel: Identifiable {
    let id: UUID
    let title: String
    let subtitle: String
    let iconName: String
    let color: Color
    let amountCents: Int
    let kind: MovementKind
    let date: Date
}

/// Contesto per descrivere i movimenti: categorie, nomi dei conti e trasferimenti collegati.
struct MovementContext {
    let categories: CategoryLookup
    private let accountNames: [UUID: String]
    private let transferLegs: [UUID: [Movement]]

    init(categories: [MovementCategory], accounts: [Account], transferLegs: [Movement]) {
        self.categories = CategoryLookup(categories)
        var names: [UUID: String] = [:]
        for account in accounts { names[account.id] = account.name }
        accountNames = names
        var legs: [UUID: [Movement]] = [:]
        for leg in transferLegs {
            guard let groupID = leg.transferGroupID else { continue }
            legs[groupID, default: []].append(leg)
        }
        self.transferLegs = legs
    }

    func accountName(_ id: UUID?) -> String? {
        guard let id else { return nil }
        return accountNames[id]
    }

    /// Nome del conto all'altro capo del trasferimento (nil se è stato eliminato).
    func counterpartAccountName(for movement: Movement) -> String? {
        guard let groupID = movement.transferGroupID,
              let other = transferLegs[groupID]?.first(where: { $0.id != movement.id }) else { return nil }
        return accountName(other.accountID)
    }

    func row(for movement: Movement) -> MovementRowModel {
        let kind = movement.kind
        if kind.isTransfer {
            let other = counterpartAccountName(for: movement) ?? "conto eliminato"
            let direction = kind == .transferOut ? "Verso \(other)" : "Da \(other)"
            return MovementRowModel(
                id: movement.id,
                title: movement.title.isEmpty ? "Trasferimento" : movement.title,
                subtitle: "Trasferimento · \(direction)",
                iconName: "arrow.left.arrow.right",
                color: Theme.transfer,
                amountCents: movement.amountCents,
                kind: kind,
                date: movement.date
            )
        }
        let categoryName = categories.name(for: movement.categoryID)
        return MovementRowModel(
            id: movement.id,
            title: movement.title.isEmpty ? categoryName : movement.title,
            subtitle: categoryName,
            iconName: categories.icon(for: movement.categoryID),
            color: categories.color(for: movement.categoryID),
            amountCents: movement.amountCents,
            kind: kind,
            date: movement.date
        )
    }
}

/// Riga standard di un movimento: icona, descrizione, categoria, data e importo.
struct MovementRow: View {
    let model: MovementRowModel
    var showsDate = true

    var body: some View {
        HStack(spacing: Theme.Spacing.m) {
            CategoryIconView(systemName: model.iconName, color: model.color, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(model.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text(showsDate ? "\(model.subtitle) · \(model.date.pocketShortDay)" : model.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: Theme.Spacing.s)
            AmountText(cents: model.amountCents, style: .kind(model.kind), font: .subheadline.weight(.semibold))
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

/// Riga di un budget pronta per la visualizzazione.
struct BudgetItem: Identifiable {
    let budget: Budget
    let title: String
    let iconName: String
    let colorHex: String
    let status: BudgetStatus
    let isOverall: Bool

    var id: UUID { budget.id }

    /// Budget attivi nel mese, con lo speso calcolato dai movimenti del conto.
    static func items(budgets: [Budget], movements: [Movement], categories: CategoryLookup, month: MonthKey) -> [BudgetItem] {
        budgets
            .filter { $0.applies(to: month) }
            .map { budget in
                let category = categories[budget.categoryID]
                return BudgetItem(
                    budget: budget,
                    title: budget.categoryID == nil ? "Tutte le spese" : (category?.name ?? "Categoria eliminata"),
                    iconName: budget.categoryID == nil ? "square.stack.3d.up.fill" : (category?.iconName ?? "questionmark.circle.fill"),
                    colorHex: budget.categoryID == nil ? "#4F46E5" : (category?.colorHex ?? "#94A3B8"),
                    status: BudgetEngine.status(of: budget, movements: movements, month: month),
                    isOverall: budget.categoryID == nil
                )
            }
            .sorted { lhs, rhs in
                if lhs.isOverall != rhs.isOverall { return lhs.isOverall }
                return (categories[lhs.budget.categoryID]?.sortOrder ?? 0) < (categories[rhs.budget.categoryID]?.sortOrder ?? 0)
            }
    }
}
