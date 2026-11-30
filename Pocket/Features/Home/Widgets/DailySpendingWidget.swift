import SwiftUI

/// Uscite giorno per giorno nel mese, con media e giorno più costoso.
struct DailySpendingWidget: View {
    let days: [DayTotal]
    let averageCents: Int
    let month: MonthKey

    var body: some View {
        let peak = days.max { $0.cents < $1.cents }

        PocketCard {
            CardHeader(title: "Spese giornaliere", systemImage: "chart.bar.fill") {
                Text(month.title(includeYear: false))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if (peak?.cents ?? 0) == 0 {
                EmptyCardMessage(text: "Nessuna uscita registrata in questo mese.", systemImage: "chart.bar")
            } else {
                DailyBarsChart(days: days, averageCents: averageCents, compact: true)
                    .frame(height: 120)

                HStack(spacing: Theme.Spacing.s) {
                    StatTile(title: "Media al giorno", value: Money.format(averageCents), systemImage: "divide")
                    if let peak {
                        StatTile(
                            title: "Giorno più costoso",
                            value: "\(peak.date.pocketShortDay) · \(Money.format(peak.cents, fractionDigits: 0))",
                            tint: Theme.expense,
                            systemImage: "flame.fill"
                        )
                    }
                }
            }
        }
    }
}
