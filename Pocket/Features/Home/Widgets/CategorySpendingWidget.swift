import SwiftUI

/// Spicchio del grafico a ciambella.
struct DonutSlice: Identifiable, Equatable {
    let id: String
    let categoryID: UUID?
    let name: String
    let color: Color
    let cents: Int
    let share: Double

    /// Raggruppa le categorie oltre `maxSlices` in un unico spicchio "Altre categorie".
    static func make(from totals: [CategoryTotal], categories: CategoryLookup, maxSlices: Int) -> [DonutSlice] {
        let limit = max(1, maxSlices)
        var slices = totals.prefix(limit).map { total in
            DonutSlice(
                id: total.id,
                categoryID: total.categoryID,
                name: categories.name(for: total.categoryID),
                color: categories.color(for: total.categoryID),
                cents: total.cents,
                share: total.share
            )
        }
        let rest = totals.dropFirst(limit)
        if !rest.isEmpty {
            slices.append(DonutSlice(
                id: "altre-categorie",
                categoryID: nil,
                name: "Altre categorie",
                color: Color(uiColor: .systemGray3),
                cents: rest.reduce(0) { $0 + $1.cents },
                share: rest.reduce(0) { $0 + $1.share }
            ))
        }
        return slices
    }
}

/// Distribuzione delle uscite del mese per categoria (grafico a ciambella).
/// Toccando una categoria si aprono i relativi movimenti.
struct CategorySpendingWidget: View {
    let account: Account
    let totals: [CategoryTotal]
    let categories: CategoryLookup
    let month: MonthKey
    let maxRows: Int

    @State private var selectedSliceID: String?

    var body: some View {
        let slices = DonutSlice.make(from: totals, categories: categories, maxSlices: maxRows)
        let totalCents = totals.reduce(0) { $0 + $1.cents }

        PocketCard {
            CardHeader(title: "Spese per categoria", systemImage: "chart.pie.fill") {
                Text(month.title(includeYear: false))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if slices.isEmpty {
                EmptyCardMessage(text: "Nessuna uscita registrata in questo mese.", systemImage: "chart.pie")
            } else {
                HStack(alignment: .center, spacing: Theme.Spacing.l) {
                    CategoryDonutChart(slices: slices, totalCents: totalCents, selectedID: $selectedSliceID)
                        .frame(width: 132, height: 132)

                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(slices) { slice in
                            legendRow(slice)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func legendRow(_ slice: DonutSlice) -> some View {
        let row = HStack(spacing: Theme.Spacing.s) {
            Circle()
                .fill(slice.color)
                .frame(width: 9, height: 9)
            Text(slice.name)
                .font(.caption.weight(selectedSliceID == slice.id ? .bold : .medium))
                .lineLimit(1)
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 0) {
                Text(Money.format(slice.cents))
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                Text(slice.share.formatted(.percent.precision(.fractionLength(0)).locale(.pocket)))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .contentShape(Rectangle())

        if let categoryID = slice.categoryID {
            NavigationLink {
                MovementsScreen(
                    account: account,
                    title: slice.name,
                    initialFilter: MovementFilter.category(categoryID, month: month)
                )
            } label: {
                row
            }
            .buttonStyle(.plain)
        } else {
            NavigationLink {
                StatisticsScreen(account: account)
            } label: {
                row
            }
            .buttonStyle(.plain)
        }
    }
}
