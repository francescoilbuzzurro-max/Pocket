import SwiftUI

/// Confronto di entrate e uscite con il mese precedente.
struct MonthComparisonWidget: View {
    let current: PeriodSummary
    let previous: PeriodSummary
    let month: MonthKey

    var body: some View {
        PocketCard {
            CardHeader(title: "Rispetto a \(month.previous.title(includeYear: false).lowercased())", systemImage: "arrow.left.and.right.circle.fill")

            ComparisonRow(
                title: "Uscite",
                current: current.expenseCents,
                previous: previous.expenseCents,
                increaseIsGood: false
            )
            Divider()
            ComparisonRow(
                title: "Entrate",
                current: current.incomeCents,
                previous: previous.incomeCents,
                increaseIsGood: true
            )
        }
    }
}

private struct ComparisonRow: View {
    let title: String
    let current: Int
    let previous: Int
    let increaseIsGood: Bool

    var body: some View {
        let change = FinanceEngine.percentChange(from: previous, to: current)
        let difference = current - previous
        let isGood = difference == 0 ? true : (difference > 0) == increaseIsGood
        let color: Color = difference == 0 ? .secondary : (isGood ? Theme.income : Theme.expense)

        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text("Mese scorso: \(Money.format(previous))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(Money.format(current))
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                HStack(spacing: 3) {
                    Image(systemName: difference >= 0 ? "arrow.up" : "arrow.down")
                        .font(.caption2.weight(.bold))
                    if let change {
                        Text(abs(change).formatted(.percent.precision(.fractionLength(0)).locale(.pocket)))
                    } else {
                        Text(Money.format(difference, signed: true))
                    }
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(color)
                .monospacedDigit()
            }
        }
        .accessibilityElement(children: .combine)
    }
}
