import SwiftUI

extension SpendingRuleBucket.Kind {
    var color: Color {
        switch self {
        case .needs: Color(light: 0x2563EB, dark: 0x60A5FA)
        case .wants: Color(light: 0xDB2777, dark: 0xF472B6)
        case .savings: Theme.income
        }
    }

    var systemImage: String {
        switch self {
        case .needs: "house.fill"
        case .wants: "sparkles"
        case .savings: "banknote.fill"
        }
    }
}

/// Regola 50/30/20: bisogni ≤ 50%, desideri ≤ 30%, risparmio ≥ 20% delle entrate.
struct SpendingRuleWidget: View {
    let summary: SpendingRuleSummary
    let month: MonthKey

    var body: some View {
        PocketCard {
            CardHeader(title: "Regola 50/30/20", systemImage: "chart.bar.doc.horizontal.fill") {
                Text(month.title(includeYear: false))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if !summary.hasIncome {
                EmptyCardMessage(text: "Registra le entrate del mese per confrontare le spese con la regola 50/30/20.", systemImage: "arrow.down.left.circle")
            } else {
                SpendingRuleBar(summary: summary)
                    .frame(height: 14)

                VStack(spacing: Theme.Spacing.m) {
                    ForEach(summary.buckets) { bucket in
                        SpendingRuleRow(bucket: bucket)
                    }
                }

                Text("Su \(Money.format(summary.incomeCents)) di entrate: al massimo metà per i bisogni, il 30% per i desideri e almeno il 20% da mettere da parte. I trasferimenti verso altri conti contano come risparmio.")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            NavigationLink {
                CategoriesView()
            } label: {
                Label("Scegli cosa è bisogno e cosa desiderio", systemImage: "slider.horizontal.3")
                    .font(.footnote.weight(.medium))
            }
        }
    }
}

/// Barra unica divisa nelle tre parti (in proporzione alle entrate).
struct SpendingRuleBar: View {
    let summary: SpendingRuleSummary

    var body: some View {
        GeometryReader { geometry in
            let parts = summary.buckets.map { max(0, $0.share) }
            let total = max(1, parts.reduce(0, +))
            HStack(spacing: 2) {
                ForEach(Array(summary.buckets.enumerated()), id: \.element.id) { index, bucket in
                    let width = geometry.size.width * parts[index] / total
                    if width > 0.5 {
                        Rectangle()
                            .fill(bucket.kind.color.gradient)
                            .frame(width: max(0, width - 2))
                    }
                }
                Spacer(minLength: 0)
            }
            .clipShape(Capsule())
            .background(Capsule().fill(Theme.subtleFill))
        }
        .accessibilityHidden(true)
    }
}

struct SpendingRuleRow: View {
    let bucket: SpendingRuleBucket

    var body: some View {
        let percent = bucket.share.formatted(.percent.precision(.fractionLength(0)).locale(.pocket))
        let target = bucket.target.formatted(.percent.precision(.fractionLength(0)).locale(.pocket))

        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: Theme.Spacing.s) {
                Image(systemName: bucket.kind.systemImage)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(bucket.kind.color)
                    .frame(width: 18)
                Text(bucket.title)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                AmountText(cents: bucket.cents, style: bucket.kind == .savings ? .signed : .plain, font: .subheadline.weight(.semibold))
                Text(percent)
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(bucket.isOnTrack ? Color.secondary : Theme.expense)
                    .frame(width: 40, alignment: .trailing)
            }

            ZStack(alignment: .leading) {
                ProgressBar(progress: bucket.share, tint: bucket.kind.color, height: 6)
                GeometryReader { geometry in
                    Rectangle()
                        .fill(Color.primary.opacity(0.55))
                        .frame(width: 2, height: 12)
                        .offset(x: geometry.size.width * bucket.target - 1, y: -3)
                }
                .frame(height: 6)
            }

            HStack(spacing: 4) {
                Image(systemName: bucket.isOnTrack ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                    .foregroundStyle(bucket.isOnTrack ? Theme.income : Theme.warning)
                Text(statusText(target: target))
                    .foregroundStyle(.secondary)
            }
            .font(.caption)
        }
        .accessibilityElement(children: .combine)
    }

    private func statusText(target: String) -> String {
        switch bucket.kind {
        case .needs, .wants:
            let difference = bucket.targetCents - bucket.cents
            return difference >= 0
                ? "Obiettivo ≤ \(target) · margine \(Money.format(difference, fractionDigits: 0))"
                : "Obiettivo ≤ \(target) · oltre di \(Money.format(-difference, fractionDigits: 0))"
        case .savings:
            let difference = bucket.cents - bucket.targetCents
            return difference >= 0
                ? "Obiettivo ≥ \(target) · \(Money.format(difference, fractionDigits: 0)) in più"
                : "Obiettivo ≥ \(target) · mancano \(Money.format(-difference, fractionDigits: 0))"
        }
    }
}
