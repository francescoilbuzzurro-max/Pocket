import SwiftUI

/// Gli ultimi movimenti del conto selezionato.
struct RecentMovementsWidget: View {
    let account: Account
    let movements: [Movement]
    let context: MovementContext
    var onShowAll: () -> Void

    var body: some View {
        PocketCard {
            CardHeader(title: "Ultimi movimenti", systemImage: "list.bullet") {
                Button("Vedi tutti", action: onShowAll)
                    .font(.subheadline.weight(.medium))
            }

            if movements.isEmpty {
                EmptyCardMessage(text: "Nessun movimento. Tocca + per registrarne uno.", systemImage: "plus.circle")
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(movements.enumerated()), id: \.offset) { index, movement in
                        NavigationLink {
                            MovementDetailView(movement: movement)
                        } label: {
                            MovementRow(model: context.row(for: movement))
                                .padding(.vertical, 8)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if index < movements.count - 1 {
                            Divider().padding(.leading, 52)
                        }
                    }
                }
            }
        }
    }
}
