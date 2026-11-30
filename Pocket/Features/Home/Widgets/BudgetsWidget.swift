import SwiftUI

/// Budget del mese per il conto selezionato.
struct BudgetsWidget: View {
    let account: Account
    let items: [BudgetItem]

    var body: some View {
        PocketCard {
            CardHeader(title: "Budget del mese", systemImage: "target") {
                NavigationLink("Gestisci") {
                    BudgetsScreen(account: account)
                }
                .font(.subheadline.weight(.medium))
            }

            if items.isEmpty {
                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    EmptyCardMessage(text: "Nessun budget attivo in questo mese.", systemImage: "target")
                    NavigationLink {
                        BudgetsScreen(account: account)
                    } label: {
                        Label("Crea un budget", systemImage: "plus.circle.fill")
                            .font(.subheadline.weight(.semibold))
                    }
                }
            } else {
                VStack(spacing: Theme.Spacing.l) {
                    ForEach(items) { item in
                        BudgetProgressRow(item: item)
                    }
                }
            }
        }
    }
}

/// Riga di un budget con barra di avanzamento e avvisi.
struct BudgetProgressRow: View {
    let item: BudgetItem

    var body: some View {
        let status = item.status
        let baseColor = Color(hex: item.colorHex)
        let tint = Theme.color(for: status.level, normal: baseColor)

        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: Theme.Spacing.s) {
                CategoryIconView(systemName: item.iconName, color: baseColor, size: 30)
                Text(item.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Spacer(minLength: 4)
                badge(for: status.level)
            }

            ProgressBar(progress: status.progress, tint: tint)

            HStack {
                Text("\(Money.format(status.spentCents)) di \(Money.format(status.limitCents))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                Spacer()
                if status.level == .exceeded {
                    Text("Superato di \(Money.format(status.overspentCents))")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.expense)
                } else {
                    Text("Restano \(Money.format(status.remainingCents))")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(status.level == .warning ? Theme.warning : Color.secondary)
                }
            }
            .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func badge(for level: BudgetLevel) -> some View {
        switch level {
        case .normal:
            Text(item.status.progress.formatted(.percent.precision(.fractionLength(0)).locale(.pocket)))
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .monospacedDigit()
        case .warning:
            Label("Quasi al limite", systemImage: "exclamationmark.triangle.fill")
                .font(.caption2.weight(.bold))
                .foregroundStyle(Theme.warning)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Theme.warning.opacity(0.14), in: Capsule())
        case .exceeded:
            Label("Superato", systemImage: "exclamationmark.octagon.fill")
                .font(.caption2.weight(.bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Theme.expense, in: Capsule())
        }
    }
}
