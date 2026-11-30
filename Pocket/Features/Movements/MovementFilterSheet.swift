import SwiftUI

/// Filtri dello storico: tipo, categorie e intervallo di date.
struct MovementFilterSheet: View {
    @Binding var filter: MovementFilter
    let categories: [MovementCategory]

    @Environment(\.dismiss) private var dismiss
    @State private var draft: MovementFilter

    init(filter: Binding<MovementFilter>, categories: [MovementCategory]) {
        _filter = filter
        self.categories = categories
        _draft = State(initialValue: filter.wrappedValue)
    }

    private var visibleCategories: [MovementCategory] {
        switch draft.type {
        case .all: categories
        case .income: categories.filter { $0.kind == .income }
        case .expense: categories.filter { $0.kind == .expense }
        case .transfers: []
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Tipo") {
                    Picker("Tipo", selection: $draft.type) {
                        ForEach(MovementFilter.TypeFilter.allCases) { type in
                            Text(type.title).tag(type)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }

                Section {
                    Toggle("Intervallo di date", isOn: Binding(
                        get: { draft.startDate != nil || draft.endDate != nil },
                        set: { enabled in
                            if enabled {
                                let month = MonthKey.current
                                draft.startDate = month.startDate()
                                draft.endDate = Date()
                            } else {
                                draft.startDate = nil
                                draft.endDate = nil
                            }
                        }
                    ))
                    if let start = draft.startDate {
                        DatePicker("Dal", selection: Binding(
                            get: { start },
                            set: { draft.startDate = $0 }
                        ), displayedComponents: .date)
                        DatePicker("Al", selection: Binding(
                            get: { max(draft.endDate ?? start, start) },
                            set: { draft.endDate = $0 }
                        ), in: start..., displayedComponents: .date)
                    }
                } header: {
                    Text("Periodo")
                }

                if !visibleCategories.isEmpty {
                    Section {
                        ForEach(visibleCategories) { category in
                            Button {
                                toggle(category.id)
                            } label: {
                                HStack(spacing: Theme.Spacing.m) {
                                    CategoryIconView(systemName: category.iconName, color: Color(hex: category.colorHex), size: 30)
                                    Text(category.name)
                                        .foregroundStyle(.primary)
                                    Spacer()
                                    if draft.categoryIDs.contains(category.id) {
                                        Image(systemName: "checkmark")
                                            .font(.body.weight(.semibold))
                                            .foregroundStyle(Theme.accent)
                                    }
                                }
                            }
                        }
                    } header: {
                        Text("Categorie")
                    } footer: {
                        Text(draft.categoryIDs.isEmpty ? "Nessuna categoria selezionata: vengono mostrate tutte." : "\(draft.categoryIDs.count) categorie selezionate.")
                    }
                }

                Section {
                    Button("Azzera tutti i filtri", role: .destructive) {
                        withAnimation(.snappy) { draft = MovementFilter() }
                    }
                    .disabled(!draft.isActive)
                }
            }
            .navigationTitle("Filtri")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Applica") {
                        filter = draft
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onChange(of: draft.type) {
                // Rimuove le categorie che non corrispondono più al tipo scelto.
                let allowed = Set<UUID>(visibleCategories.map { $0.id })
                draft.categoryIDs = draft.categoryIDs.intersection(allowed)
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func toggle(_ id: UUID) {
        if draft.categoryIDs.contains(id) {
            draft.categoryIDs.remove(id)
        } else {
            draft.categoryIDs.insert(id)
        }
    }
}
