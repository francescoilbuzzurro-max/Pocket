import SwiftUI
import Charts

/// Grafico a linee dell'andamento storico del saldo effettivo (un punto per mese).
/// Toccando o trascinando sul grafico si legge il saldo di ogni mese.
struct BalanceHistoryChart: View {
    let points: [BalancePoint]
    var tint: Color = Theme.accent

    @State private var selectedDate: Date?

    private var selectedPoint: BalancePoint? {
        guard let selectedDate, !points.isEmpty else { return nil }
        return points.min { lhs, rhs in
            abs(lhs.date.timeIntervalSince(selectedDate)) < abs(rhs.date.timeIntervalSince(selectedDate))
        }
    }

    var body: some View {
        let values = points.map { Money.euros($0.balanceCents) }
        let minValue = values.min() ?? 0
        let maxValue = values.max() ?? 0
        let padding = max((maxValue - minValue) * 0.18, max(abs(maxValue) * 0.05, 10))
        let lower = minValue - padding
        let upper = maxValue + padding
        let highlighted = selectedPoint ?? points.last

        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            if let highlighted {
                VStack(alignment: .leading, spacing: 2) {
                    Text(selectedPoint == nil ? "Saldo a fine \(highlighted.month.title().lowercased())" : highlighted.month.title())
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    AmountText(cents: highlighted.balanceCents, style: .balance, font: .title2.weight(.bold))
                }
                .animation(.snappy, value: highlighted.id)
            }

            Chart {
                ForEach(points) { point in
                    AreaMark(
                        x: .value("Mese", point.date),
                        yStart: .value("Base", lower),
                        yEnd: .value("Saldo", Money.euros(point.balanceCents))
                    )
                    .interpolationMethod(.monotone)
                    .foregroundStyle(LinearGradient(colors: [tint.opacity(0.25), tint.opacity(0.0)], startPoint: .top, endPoint: .bottom))

                    LineMark(
                        x: .value("Mese", point.date),
                        y: .value("Saldo", Money.euros(point.balanceCents))
                    )
                    .interpolationMethod(.monotone)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    .foregroundStyle(tint)

                    PointMark(
                        x: .value("Mese", point.date),
                        y: .value("Saldo", Money.euros(point.balanceCents))
                    )
                    .symbolSize(highlighted?.id == point.id ? 110 : 28)
                    .foregroundStyle(tint)
                }

                if let selectedPoint {
                    RuleMark(x: .value("Mese", selectedPoint.date))
                        .foregroundStyle(Color.secondary.opacity(0.35))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                }
            }
            .chartYScale(domain: lower...upper)
            .chartXSelection(value: $selectedDate)
            .chartXAxis {
                AxisMarks(values: points.map(\.date)) { value in
                    AxisGridLine().foregroundStyle(Color.secondary.opacity(0.12))
                    AxisValueLabel {
                        if let date = value.as(Date.self), shouldLabel(date) {
                            Text(date.formatted(.dateTime.month(.abbreviated).locale(.pocket)))
                        }
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                    AxisGridLine().foregroundStyle(Color.secondary.opacity(0.12))
                    AxisValueLabel {
                        if let euros = value.as(Double.self) {
                            Text(Money.compactLabel(euros: euros))
                        }
                    }
                }
            }
            .frame(height: 220)
            .accessibilityLabel("Grafico dell'andamento del saldo")
            .accessibilityValue(points.map { "\($0.month.title()): \(Money.format($0.balanceCents))" }.joined(separator: ", "))
        }
    }

    /// Con molti mesi le etichette vengono diradate per restare leggibili.
    private func shouldLabel(_ date: Date) -> Bool {
        guard let index = points.firstIndex(where: { $0.date == date }) else { return false }
        let step = max(1, Int((Double(points.count) / 6).rounded(.up)))
        return (points.count - 1 - index) % step == 0
    }
}
