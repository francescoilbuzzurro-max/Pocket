import SwiftUI

/// Attiva, disattiva e riordina i widget della Home. Le modifiche sono immediate.
struct WidgetCustomizationView: View {
    @Environment(HomeLayoutStore.self) private var layout
    @Environment(\.dismiss) private var dismiss
    @State private var confirmsReset = false

    var body: some View {
        List {
            Section {
                ForEach(layout.widgets) { config in
                    HStack(spacing: Theme.Spacing.m) {
                        Image(systemName: config.kind.systemImage)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(config.isVisible ? Theme.accent : Color.secondary)
                            .frame(width: 28)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(config.kind.title)
                                .font(.subheadline.weight(.semibold))
                            Text(config.kind.summary)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Toggle(config.kind.title, isOn: Binding(
                            get: { layout.isVisible(config.kind) },
                            set: { newValue in withAnimation(.snappy) { layout.setVisible(config.kind, newValue) } }
                        ))
                        .labelsHidden()
                    }
                }
                .onMove { source, destination in
                    layout.move(fromOffsets: source, toOffset: destination)
                }
            } header: {
                Text("Widget")
            } footer: {
                Text("Trascina le maniglie per cambiare l'ordine. Puoi nascondere un widget anche tenendolo premuto nella Home.")
            }

            Section("Preferenze") {
                Picker("Ultimi movimenti mostrati", selection: Binding(
                    get: { layout.preferences.recentCount },
                    set: { value in layout.updatePreferences { $0.recentCount = value } }
                )) {
                    ForEach([3, 5, 8, 10], id: \.self) { Text("\($0)").tag($0) }
                }

                Picker("Categorie nel grafico", selection: Binding(
                    get: { layout.preferences.categoryRows },
                    set: { value in layout.updatePreferences { $0.categoryRows = value } }
                )) {
                    ForEach([3, 4, 5, 6], id: \.self) { Text("\($0)").tag($0) }
                }

                Toggle("Mini grafico nel saldo", isOn: Binding(
                    get: { layout.preferences.showsBalanceSparkline },
                    set: { value in layout.updatePreferences { $0.showsBalanceSparkline = value } }
                ))
            }

            Section {
                Button("Ripristina disposizione predefinita", role: .destructive) {
                    confirmsReset = true
                }
            }
        }
        .environment(\.editMode, .constant(.active))
        .navigationTitle("Personalizza Home")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Fine") { dismiss() }
            }
        }
        .confirmationDialog("Ripristinare la disposizione predefinita?", isPresented: $confirmsReset, titleVisibility: .visible) {
            Button("Ripristina", role: .destructive) {
                withAnimation(.snappy) { layout.resetToDefaults() }
            }
        }
    }
}

#Preview("Personalizza Home") {
    NavigationStack {
        WidgetCustomizationView()
    }
    .pocketPreview()
}
