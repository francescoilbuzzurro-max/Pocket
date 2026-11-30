import SwiftUI
import Charts

/// Barre delle uscite giornaliere, con la linea della media.
struct DailyBarsChart: View {
    let days: [DayTotal]
    let averageCents: Int
    var compact = false

    var body: some View {
        Chart {
            ForEach(days) { day in
                BarMark(
                    x: .value("Giorno", day.date, unit: .day),
                    y: .value("Uscite", Money.euros(day.cents))
                )
                .foregroundStyle(Theme.expense.gradient)
                .cornerRadius(3)
            }
            if averageCents > 0 {
                RuleMark(y: .value("Media", Money.euros(averageCents)))
                    .foregroundStyle(Color.secondary.opacity(0.7))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .annotation(position: .top, alignment: .leading) {
                        Text("media")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
            }
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .day, count: compact ? 10 : 7)) { _ in
                AxisValueLabel(format: .dateTime.day(), centered: true)
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: compact ? 3 : 4)) { value in
                AxisGridLine().foregroundStyle(Color.secondary.opacity(0.12))
                AxisValueLabel {
                    if let euros = value.as(Double.self) {
                        Text(Money.compactLabel(euros: euros))
                    }
                }
            }
        }
        .accessibilityLabel("Uscite giornaliere")
    }
}

/// Entrate e uscite mese per mese (per i periodi più lunghi di un mese).
struct MonthlyFlowChart: View {
    let months: [MonthlySummary]

    private struct Bar: Identifiable {
        let id: String
        let date: Date
        let type: String
        let euros: Double
    }

    var body: some View {
        let bars = months.flatMap { item in
            [
                Bar(id: "\(item.id)-in", date: item.date, type: "Entrate", euros: Money.euros(item.summary.incomeCents)),
                Bar(id: "\(item.id)-out", date: item.date, type: "Uscite", euros: Money.euros(item.summary.expenseCents)),
            ]
        }

        Chart(bars) { bar in
            BarMark(
                x: .value("Mese", bar.date, unit: .month),
                y: .value("Importo", bar.euros)
            )
            .foregroundStyle(by: .value("Tipo", bar.type))
            .position(by: .value("Tipo", bar.type))
            .cornerRadius(3)
        }
        .chartForegroundStyleScale(["Entrate": Theme.income, "Uscite": Theme.expense])
        .chartLegend(position: .top, alignment: .leading)
        .chartXAxis {
            AxisMarks(values: .stride(by: .month, count: months.count > 8 ? 2 : 1)) { _ in
                AxisValueLabel(format: .dateTime.month(.narrow), centered: true)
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
        .accessibilityLabel("Entrate e uscite per mese")
    }
}

/// Confronto tra categorie: barre orizzontali ordinate per importo.
struct CategoryComparisonChart: View {
    let slices: [DonutSlice]

    var body: some View {
        Chart(slices) { slice in
            BarMark(
                x: .value("Importo", Money.euros(slice.cents)),
                y: .value("Categoria", slice.name)
            )
            .foregroundStyle(slice.color.gradient)
            .cornerRadius(4)
            .annotation(position: .trailing, alignment: .leading, spacing: 4) {
                Text(Money.format(slice.cents, fractionDigits: 0))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .chartXAxis(.hidden)
        .chartYAxis {
            AxisMarks { _ in
                AxisValueLabel()
            }
        }
        .chartXScale(range: .plotDimension(endPadding: 56))
        .frame(height: CGFloat(max(slices.count, 1)) * 34)
        .accessibilityLabel("Confronto tra categorie")
    }
}
