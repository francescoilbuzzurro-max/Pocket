import SwiftUI

/// Totale delle entrate (verde) e delle uscite (rosso) del mese.
struct MonthFlowWidget: View {
    let summary: PeriodSummary
    let month: MonthKey

    var body: some View {
        PocketCard {
            CardHeader(title: "Entrate e uscite", systemImage: "arrow.up.arrow.down") {
                Text(month.title(includeYear: false))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: Theme.Spacing.m) {
                FlowTile(title: "Entrate", cents: summary.incomeCents, color: Theme.income, systemImage: "arrow.down.left")
                FlowTile(title: "Uscite", cents: summary.expenseCents, color: Theme.expense, systemImage: "arrow.up.right")
            }

            RatioBar(income: summary.incomeCents, expense: summary.expenseCents)

            HStack {
                Text("Risparmio del mese")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                AmountText(cents: summary.netCents, style: .signed, font: .subheadline.weight(.semibold))
            }
        }
    }
}

struct FlowTile: View {
    let title: String
    let cents: Int
    let color: Color
    let systemImage: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(color)
                    .frame(width: 24, height: 24)
                    .background(color.opacity(0.15), in: Circle())
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            Text(Money.format(cents))
                .font(.title3.weight(.bold))
                .fontDesign(.rounded)
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText(value: Double(cents)))
                .animation(.snappy, value: cents)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Spacing.m)
        .background(color.opacity(0.07), in: RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// Barra che confronta visivamente entrate e uscite.
struct RatioBar: View {
    let income: Int
    let expense: Int

    var body: some View {
        GeometryReader { geometry in
            let total = max(income + expense, 1)
            let incomeWidth = geometry.size.width * CGFloat(income) / CGFloat(total)
            HStack(spacing: income > 0 && expense > 0 ? 3 : 0) {
                if income > 0 {
                    Capsule().fill(Theme.income).frame(width: max(incomeWidth - 1.5, 4))
                }
                if expense > 0 {
                    Capsule().fill(Theme.expense)
                }
                if income == 0 && expense == 0 {
                    Capsule().fill(Theme.subtleFill)
                }
            }
        }
        .frame(height: 6)
        .animation(.snappy, value: income)
        .animation(.snappy, value: expense)
        .accessibilityHidden(true)
    }
}
