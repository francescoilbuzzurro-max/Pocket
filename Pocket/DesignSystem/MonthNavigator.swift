import SwiftUI

/// Selettore del mese con frecce: tutta l'app è organizzata per mesi.
struct MonthNavigator: View {
    @Binding var month: MonthKey
    /// Quanti mesi futuri si possono visualizzare (utile per movimenti con data futura).
    var futureLimit: Int = 12

    private var current: MonthKey { .current }

    var body: some View {
        HStack(spacing: Theme.Spacing.s) {
            arrow("chevron.left", label: "Mese precedente") {
                month = month.previous
            }

            Spacer(minLength: 0)

            Menu {
                Button {
                    month = current
                } label: {
                    Label("Mese corrente", systemImage: "calendar")
                }
                Divider()
                ForEach(0..<12, id: \.self) { offset in
                    let candidate = current.adding(months: -offset)
                    Button(candidate.title()) { month = candidate }
                }
            } label: {
                VStack(spacing: 1) {
                    Text(month.title())
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .contentTransition(.numericText())
                    Text(month == current ? "Mese corrente" : "Tocca per cambiare")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .frame(minWidth: 160)
            }
            .accessibilityLabel("Mese visualizzato: \(month.title())")

            Spacer(minLength: 0)

            arrow("chevron.right", label: "Mese successivo") {
                month = month.next
            }
            .disabled(month >= current.adding(months: futureLimit))
        }
        .animation(.snappy, value: month)
        .sensoryFeedback(.selection, trigger: month)
    }

    private func arrow(_ systemName: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.subheadline.weight(.bold))
                .frame(width: 38, height: 38)
                .background(Theme.card, in: Circle())
        }
        .buttonStyle(.pressable)
        .foregroundStyle(.primary)
        .accessibilityLabel(label)
    }
}
