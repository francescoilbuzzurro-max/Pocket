import SwiftUI

enum AppTab: String, CaseIterable, Identifiable {
    case home
    case statistics
    case movements
    case accounts

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: "Home"
        case .statistics: "Statistiche"
        case .movements: "Movimenti"
        case .accounts: "Conti"
        }
    }

    var icon: String {
        switch self {
        case .home: "house"
        case .statistics: "chart.bar"
        case .movements: "list.bullet.rectangle"
        case .accounts: "creditcard"
        }
    }

    var selectedIcon: String { icon + ".fill" }
}

/// Barra di navigazione inferiore con cinque elementi: il pulsante "+" centrale
/// è più grande e in evidenza. Tenendo premuto "Conti" si cambia conto al volo.
struct PocketTabBar: View {
    @Binding var selection: AppTab
    let accounts: [Account]
    let selectedAccountID: UUID?
    let isDemo: Bool
    var onAdd: () -> Void
    var onSelectAccount: (UUID) -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 0) {
            tabButton(.home)
            tabButton(.statistics)
            addButton
            tabButton(.movements)
            tabButton(.accounts)
                .contextMenu {
                    Section("Cambia conto") {
                        ForEach(accounts) { account in
                            Button {
                                onSelectAccount(account.id)
                            } label: {
                                if account.id == selectedAccountID {
                                    Label(account.name, systemImage: "checkmark")
                                } else {
                                    Label(account.name, systemImage: account.iconName)
                                }
                            }
                        }
                    }
                }
        }
        .padding(.horizontal, Theme.Spacing.s)
        .padding(.top, 6)
        .padding(.bottom, 2)
        .background {
            Rectangle()
                .fill(.bar)
                .overlay(alignment: .top) { Divider() }
                .ignoresSafeArea(edges: .bottom)
        }
        .overlay(alignment: .topLeading) {
            if isDemo {
                DemoBadge()
                    .scaleEffect(0.85, anchor: .leading)
                    .offset(x: 10, y: -26)
                    .allowsHitTesting(false)
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func tabButton(_ tab: AppTab) -> some View {
        let isSelected = selection == tab
        return Button {
            selection = tab
        } label: {
            VStack(spacing: 3) {
                Image(systemName: isSelected ? tab.selectedIcon : tab.icon)
                    .font(.system(size: 19, weight: .semibold))
                    .symbolEffect(.bounce, value: isSelected)
                    .frame(height: 24)
                Text(tab.title)
                    .font(.caption2.weight(.medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .foregroundStyle(isSelected ? Color.primary : Color.secondary)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
    }

    private var addButton: some View {
        Button(action: onAdd) {
            ZStack {
                Circle()
                    .fill(LinearGradient(colors: [Theme.accent, Theme.accent.opacity(0.78)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 60, height: 60)
                    .shadow(color: Theme.accent.opacity(0.35), radius: 10, y: 5)
                Image(systemName: "plus")
                    .font(.system(size: 25, weight: .bold))
                    .foregroundStyle(.white)
            }
            .offset(y: -16)
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .accessibilityLabel("Nuovo movimento")
        .accessibilityHint("Registra una nuova entrata, uscita o un trasferimento")
    }
}
