import SwiftUI

/// Scheda di un conto: saldo, entrate e uscite del mese, stato di selezione.
struct AccountCard: View {
    let account: Account
    let balanceCents: Int
    let monthSummary: PeriodSummary
    let month: MonthKey
    let isSelected: Bool
    var onEdit: () -> Void = {}
    var onDelete: () -> Void = {}

    var body: some View {
        let color = Color(hex: account.colorHex)

        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack(alignment: .top, spacing: Theme.Spacing.m) {
                CategoryIconView(systemName: account.iconName, color: color, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(account.name)
                            .font(.headline)
                            .lineLimit(1)
                        if account.kind != .standard {
                            Text(kindBadge)
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(color)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(color.opacity(0.14), in: Capsule())
                        }
                    }
                    if !account.details.isEmpty {
                        Text(account.details)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: Theme.Spacing.s)
                if isSelected {
                    Label("Selezionato", systemImage: "checkmark.circle.fill")
                        .labelStyle(.iconOnly)
                        .font(.title3)
                        .foregroundStyle(Theme.accent)
                        .transition(.scale.combined(with: .opacity))
                }
                Menu {
                    Button(action: onEdit) {
                        Label("Modifica conto", systemImage: "pencil")
                    }
                    Button(role: .destructive, action: onDelete) {
                        Label("Elimina conto", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 32, height: 32)
                        .background(Theme.subtleFill, in: Circle())
                }
                .accessibilityLabel("Opzioni per \(account.name)")
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(account.kind == .loan ? "Debito residuo" : "Saldo")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if account.kind == .loan {
                    Text(Money.format(max(0, -balanceCents)))
                        .font(.title2.weight(.bold))
                        .fontDesign(.rounded)
                        .monospacedDigit()
                        .foregroundStyle(balanceCents < 0 ? Theme.expense : Theme.income)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                } else {
                    AmountText(cents: balanceCents, style: .balance, font: .title2.weight(.bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }

            HStack(spacing: Theme.Spacing.l) {
                miniFlow(systemImage: "arrow.down.left", cents: monthSummary.incomeCents, color: Theme.income)
                miniFlow(systemImage: "arrow.up.right", cents: monthSummary.expenseCents, color: Theme.expense)
                Spacer()
                Text(month.title(includeYear: false))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(Theme.Spacing.l)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .strokeBorder(isSelected ? Theme.accent : Color.clear, lineWidth: 2)
        }
        .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        .animation(.snappy, value: isSelected)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(account.name), saldo \(Money.format(balanceCents))\(isSelected ? ", selezionato" : "")")
    }

    private var kindBadge: String {
        switch account.kind {
        case .standard: ""
        case .deposit: "DEPOSITO \(Percent.format(basisPoints: account.depositRateBasisPoints))"
        case .loan: "PRESTITO"
        }
    }

    private func miniFlow(systemImage: String, cents: Int, color: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: systemImage)
                .font(.caption2.weight(.bold))
            Text(Money.format(cents))
                .font(.caption.weight(.semibold))
                .monospacedDigit()
        }
        .foregroundStyle(color)
    }
}
