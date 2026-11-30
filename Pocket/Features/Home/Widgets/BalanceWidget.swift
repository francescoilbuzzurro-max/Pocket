import SwiftUI
import Charts

/// Widget principale: saldo del conto selezionato.
struct BalanceWidget: View {
    let accountName: String
    let iconName: String
    let colorHex: String
    let data: HomeData
    let showsSparkline: Bool

    private var displayedBalance: Int {
        data.isCurrentMonth ? data.currentBalanceCents : data.monthEndBalanceCents
    }

    var body: some View {
        PocketCard(padding: 20) {
            HStack(spacing: Theme.Spacing.s) {
                CategoryIconView(systemName: iconName, color: Color(hex: colorHex), size: 30)
                Text(accountName)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Spacer()
                Text(data.isCurrentMonth ? "Saldo attuale" : "Saldo a fine \(data.month.title(includeYear: false).lowercased())")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            AmountText(
                cents: displayedBalance,
                style: .balance,
                font: .system(size: 42, weight: .bold, design: .rounded)
            )
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .accessibilityLabel("Saldo \(Money.format(displayedBalance))")

            HStack(spacing: Theme.Spacing.s) {
                ChangePill(cents: data.summary.balanceChangeCents)
                Text("nel mese")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if !data.isCurrentMonth {
                    Text("Oggi: \(Money.format(data.currentBalanceCents))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            if showsSparkline && data.sparkline.count > 1 {
                BalanceSparkline(points: data.sparkline, tint: Color(hex: colorHex))
                    .frame(height: 54)
                    .padding(.top, 2)
            }
        }
    }
}

/// Variazione del saldo in una capsula verde o rossa.
struct ChangePill: View {
    let cents: Int

    var body: some View {
        let color: Color = cents > 0 ? Theme.income : (cents < 0 ? Theme.expense : .secondary)
        HStack(spacing: 3) {
            Image(systemName: cents >= 0 ? "arrow.up.right" : "arrow.down.right")
                .font(.caption2.weight(.bold))
            Text(Money.format(cents, signed: true))
                .font(.caption.weight(.semibold))
                .monospacedDigit()
        }
        .foregroundStyle(color)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(color.opacity(0.12), in: Capsule())
    }
}

/// Mini grafico dell'andamento del saldo negli ultimi mesi.
struct BalanceSparkline: View {
    let points: [BalancePoint]
    let tint: Color

    var body: some View {
        let values = points.map { Money.euros($0.balanceCents) }
        let minValue = values.min() ?? 0
        let maxValue = values.max() ?? 0
        let padding = max((maxValue - minValue) * 0.15, 1)
        let lower = minValue - padding
        let upper = maxValue + padding

        Chart(points) { point in
            AreaMark(
                x: .value("Mese", point.date),
                yStart: .value("Base", lower),
                yEnd: .value("Saldo", Money.euros(point.balanceCents))
            )
            .interpolationMethod(.monotone)
            .foregroundStyle(LinearGradient(colors: [tint.opacity(0.28), tint.opacity(0.02)], startPoint: .top, endPoint: .bottom))

            LineMark(
                x: .value("Mese", point.date),
                y: .value("Saldo", Money.euros(point.balanceCents))
            )
            .interpolationMethod(.monotone)
            .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            .foregroundStyle(tint)
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartYScale(domain: lower...upper)
        .chartLegend(.hidden)
        .accessibilityLabel("Andamento del saldo negli ultimi mesi")
    }
}
