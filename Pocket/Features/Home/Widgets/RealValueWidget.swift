import SwiftUI
import Charts

/// Valore reale del saldo: quanto vale davvero, tenendo conto dell'aumento dei prezzi.
struct RealValueWidget: View {
    let data: RealValueData
    let month: MonthKey
    var tint: Color = Theme.accent

    var body: some View {
        PocketCard {
            CardHeader(title: "Valore reale", systemImage: "cart.fill") {
                Text("Inflazione")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if !data.hasData {
                EmptyCardMessage(text: "Dati sull'inflazione non disponibili: si aggiornano appena c'è connessione.", systemImage: "wifi.slash")
            } else {
                if data.base < month, let real = data.realBalanceCents, let factor = data.priceFactor {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Il saldo in euro di \(data.base.title().lowercased())")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        AmountText(cents: real, style: .balance, font: .title2.weight(.bold))
                    }

                    HStack(spacing: Theme.Spacing.s) {
                        StatTile(title: "Saldo nominale", value: Money.format(data.balanceCents), systemImage: "eurosign")
                        StatTile(
                            title: "Prezzi da \(data.base.shortTitle) \(data.base.year)",
                            value: "×\(Percent.factor(factor, digits: 3)) (\(Percent.change(fromFactor: factor)))",
                            tint: factor > 1 ? Theme.expense : Theme.income,
                            systemImage: "tag.fill"
                        )
                    }

                    if data.real.count > 1 {
                        RealValueChart(nominal: data.nominal, real: data.real, tint: tint)
                            .frame(height: 130)
                    }
                } else {
                    Text("Il confronto mese per mese comparirà dal prossimo mese di utilizzo del conto.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                if let year = data.yearFactor, let next = data.nextYearValueCents {
                    Label {
                        Text("Inflazione annua \(Percent.change(fromFactor: year)) (×\(Percent.factor(year, digits: 3))): se il saldo resta fermo, tra un anno \(Money.format(data.balanceCents, fractionDigits: 0)) compreranno quanto **\(Money.format(next, fractionDigits: 0))** di oggi.")
                    } icon: {
                        Image(systemName: "chart.line.downtrend.xyaxis").foregroundStyle(Theme.warning)
                    }
                    .font(.footnote)
                }

                if let latest = data.latestIndexMonth {
                    Text("Fonte: \(InflationStore.sourceName). Ultimo dato: \(latest.title().lowercased()).")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
        }
    }
}

/// Saldo nominale e saldo reale sullo stesso grafico.
struct RealValueChart: View {
    let nominal: [BalancePoint]
    let real: [BalancePoint]
    var tint: Color = Theme.accent

    private struct Point: Identifiable {
        let series: String
        let date: Date
        let euros: Double
        var id: String { "\(series)-\(date.timeIntervalSince1970)" }
    }

    var body: some View {
        let points = nominal.map { Point(series: "Nominale", date: $0.date, euros: Money.euros($0.balanceCents)) }
            + real.map { Point(series: "Reale", date: $0.date, euros: Money.euros($0.balanceCents)) }
        let values = points.map(\.euros)
        let minValue = values.min() ?? 0
        let maxValue = values.max() ?? 0
        let padding = max((maxValue - minValue) * 0.2, max(abs(maxValue) * 0.02, 5))

        Chart(points) { point in
            LineMark(
                x: .value("Mese", point.date),
                y: .value("Saldo", point.euros)
            )
            .foregroundStyle(by: .value("Serie", point.series))
            .lineStyle(StrokeStyle(lineWidth: point.series == "Reale" ? 2.5 : 1.5, lineCap: .round, lineJoin: .round, dash: point.series == "Reale" ? [] : [4, 3]))
            .interpolationMethod(.monotone)
        }
        .chartForegroundStyleScale(["Nominale": Color.secondary, "Reale": tint])
        .chartYScale(domain: (minValue - padding)...(maxValue + padding))
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { value in
                AxisValueLabel {
                    if let date = value.as(Date.self) {
                        Text(date.formatted(.dateTime.month(.abbreviated).locale(.pocket)))
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                AxisGridLine().foregroundStyle(Color.secondary.opacity(0.12))
                AxisValueLabel {
                    if let euros = value.as(Double.self) {
                        Text(Money.compactLabel(euros: euros))
                    }
                }
            }
        }
        .chartLegend(position: .top, alignment: .leading)
        .accessibilityLabel("Saldo nominale e saldo reale")
    }
}
