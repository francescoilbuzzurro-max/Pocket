import SwiftUI

/// Modello rapido per la creazione di un conto.
struct AccountTemplate: Identifiable, Equatable {
    let id: String
    let name: String
    let iconName: String
    let colorHex: String

    static let cash = AccountTemplate(id: "cash", name: "Contanti", iconName: "banknote.fill", colorHex: "#16A34A")
    static let bank = AccountTemplate(id: "bank", name: "Conto bancario", iconName: "building.columns.fill", colorHex: "#4F46E5")
    static let prepaid = AccountTemplate(id: "prepaid", name: "Carta prepagata", iconName: "creditcard.fill", colorHex: "#EC4899")
    static let savings = AccountTemplate(id: "savings", name: "Risparmi", iconName: "chart.line.uptrend.xyaxis", colorHex: "#F59E0B")
    static let custom = AccountTemplate(id: "custom", name: "", iconName: "wallet.pass.fill", colorHex: "#0EA5E9")

    static let suggestions: [AccountTemplate] = [.bank, .cash, .prepaid, .savings]
}

/// Primo avvio: nessun conto ancora creato.
struct OnboardingView: View {
    @State private var template: AccountTemplate?

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Spacing.xl) {
                Image(systemName: "wallet.pass.fill")
                    .font(.system(size: 44, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 96, height: 96)
                    .background(
                        LinearGradient(colors: [Theme.accent, Theme.accent.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: RoundedRectangle(cornerRadius: 28, style: .continuous)
                    )
                    .shadow(color: Theme.accent.opacity(0.3), radius: 18, y: 8)
                    .padding(.top, 48)

                VStack(spacing: Theme.Spacing.s) {
                    Text("Benvenuto in Pocket")
                        .font(.largeTitle.weight(.bold))
                    Text("Crea il tuo primo conto. Ogni conto ha saldo, movimenti, budget e statistiche completamente indipendenti.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                VStack(spacing: Theme.Spacing.s) {
                    ForEach(AccountTemplate.suggestions) { suggestion in
                        Button {
                            template = suggestion
                        } label: {
                            HStack(spacing: Theme.Spacing.m) {
                                CategoryIconView(systemName: suggestion.iconName, color: Color(hex: suggestion.colorHex), size: 42)
                                Text(suggestion.name)
                                    .font(.headline)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(Theme.Spacing.m)
                            .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous))
                        }
                        .buttonStyle(.pressable)
                        .foregroundStyle(.primary)
                    }

                    Button {
                        template = .custom
                    } label: {
                        Label("Crea un conto personalizzato", systemImage: "plus")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .padding(.top, Theme.Spacing.s)
                }

                Label("Hai già usato Pocket con iCloud? I tuoi dati verranno scaricati automaticamente dopo qualche istante.", systemImage: "icloud")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.bottom, Theme.Spacing.xl)
        }
        .background(Theme.background)
        .sheet(item: $template) { template in
            AccountEditorView(account: nil, template: template)
                .pocketAppearance()
        }
    }
}
