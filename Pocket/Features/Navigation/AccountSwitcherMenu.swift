import SwiftUI

/// Selettore del conto attivo, sempre visibile in alto nelle schermate principali.
struct AccountSwitcherMenu: View {
    let accounts: [Account]
    let selected: Account
    @Environment(AppState.self) private var appState

    var body: some View {
        Menu {
            Section("Conto visualizzato") {
                ForEach(accounts) { account in
                    Button {
                        withAnimation(.snappy) { appState.selectAccount(account.id) }
                    } label: {
                        if account.id == selected.id {
                            Label(account.name, systemImage: "checkmark")
                        } else {
                            Label(account.name, systemImage: account.iconName)
                        }
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Circle()
                    .fill(Color(hex: selected.colorHex))
                    .frame(width: 9, height: 9)
                Text(selected.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
            }
            .foregroundStyle(.primary)
            .padding(.horizontal, 4)
        }
        .accessibilityLabel("Conto selezionato: \(selected.name). Tocca per cambiare conto.")
    }
}
