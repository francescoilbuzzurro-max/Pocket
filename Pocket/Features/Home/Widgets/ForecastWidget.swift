import SwiftUI

/// Previsione del saldo a fine mese: saldo di oggi + scadenze note − spese variabili stimate.
struct ForecastWidget: View {
    let forecast: MonthForecast
    /// Vero se nella Home si sta guardando un mese diverso da quello in corso.
    let isOtherMonthSelected: Bool

    @State private var showsSchedule = false

    var body: some View {
        PocketCard {
            CardHeader(title: "Previsione di fine mese", systemImage: "wand.and.stars") {
                Text(forecast.month.title(includeYear: false))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack(alignment: .firstTextBaseline) {
                AmountText(cents: forecast.projectedCents, style: .balance, font: .system(size: 30, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Spacer(minLength: Theme.Spacing.s)
                ChangePill(cents: forecast.projectedChangeCents)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Saldo previsto a fine mese \(Money.format(forecast.projectedCents))")

            Text(forecast.remainingDays > 0
                 ? "Saldo stimato a fine mese · variazione rispetto all'inizio del mese"
                 : "Ultimo giorno del mese: la stima coincide quasi con il saldo")
                .font(.caption)
                .foregroundStyle(.secondary)

            VStack(spacing: Theme.Spacing.s) {
                line("Saldo di oggi", cents: forecast.balanceNowCents, style: .balance)
                if !forecast.scheduled.isEmpty {
                    line("Movimenti fissi in arrivo", cents: forecast.scheduledCents, style: .signed)
                }
                if forecast.remainingDays > 0 {
                    line("Spese variabili stimate", cents: -forecast.estimatedVariableCents, style: .signed)
                }
            }
            .padding(Theme.Spacing.m)
            .background(Theme.subtleFill.opacity(0.6), in: RoundedRectangle(cornerRadius: Theme.Radius.chip, style: .continuous))

            if let allowance = forecast.dailyAllowanceCents {
                Label {
                    Text("Per chiudere il mese in pari puoi spendere circa **\(Money.format(allowance, fractionDigits: 0)) al giorno** (ora ne spendi in media \(Money.format(forecast.averageDailyVariableCents, fractionDigits: 0))).")
                } icon: {
                    Image(systemName: "lightbulb.fill").foregroundStyle(Theme.warning)
                }
                .font(.footnote)
            } else if forecast.remainingDays > 0 {
                Label {
                    Text("Con le scadenze di questo mese chiuderai sotto il saldo di inizio mese: prova a limitare le spese variabili.")
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.expense)
                }
                .font(.footnote)
            }

            if !forecast.scheduled.isEmpty {
                DisclosureGroup(isExpanded: $showsSchedule.animation(.snappy)) {
                    VStack(spacing: Theme.Spacing.s) {
                        ForEach(forecast.scheduled) { item in
                            HStack(spacing: Theme.Spacing.s) {
                                Text(item.date.pocketShortDay)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 48, alignment: .leading)
                                Text(item.title)
                                    .font(.subheadline)
                                    .lineLimit(1)
                                Spacer()
                                AmountText(cents: item.signedCents, style: .signed, font: .subheadline.weight(.semibold))
                            }
                        }
                    }
                    .padding(.top, Theme.Spacing.s)
                } label: {
                    Text("Scadenze del mese (\(forecast.scheduled.count))")
                        .font(.subheadline.weight(.medium))
                }
            }

            Text(isOtherMonthSelected
                 ? "La previsione riguarda sempre il mese in corso. Spese variabili: media degli ultimi 90 giorni."
                 : "Spese variabili: media degli ultimi 90 giorni, esclusi i movimenti fissi e automatici.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
    }

    private func line(_ title: String, cents: Int, style: AmountText.Style) -> some View {
        HStack {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            AmountText(cents: cents, style: style, font: .subheadline.weight(.semibold))
        }
    }
}
