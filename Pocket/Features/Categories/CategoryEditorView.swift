import SwiftUI
import SwiftData

/// Creazione e modifica di una categoria: nome, icona (SF Symbols) e colore.
struct CategoryEditorView: View {
    enum Mode: Identifiable {
        case create(CategoryKind)
        case edit(MovementCategory)

        var id: String {
            switch self {
            case .create(let kind): "nuova-\(kind.rawValue)"
            case .edit(let category): category.id.uuidString
            }
        }
    }

    let mode: Mode
    var onSaved: ((MovementCategory) -> Void)?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var iconName: String
    @State private var colorHex: String
    @State private var spendingGroup: SpendingGroup
    @State private var errorMessage: String?

    init(mode: Mode, onSaved: ((MovementCategory) -> Void)? = nil) {
        self.mode = mode
        self.onSaved = onSaved
        switch mode {
        case .create(let kind):
            _name = State(initialValue: "")
            _iconName = State(initialValue: kind == .expense ? "tag.fill" : "plus.circle.fill")
            _colorHex = State(initialValue: kind == .expense ? "#0EA5E9" : "#16A34A")
            _spendingGroup = State(initialValue: .want)
        case .edit(let category):
            _name = State(initialValue: category.name)
            _iconName = State(initialValue: category.iconName)
            _colorHex = State(initialValue: category.colorHex)
            _spendingGroup = State(initialValue: category.spendingGroup)
        }
    }

    private var kind: CategoryKind {
        switch mode {
        case .create(let kind): kind
        case .edit(let category): category.kind
        }
    }

    private var editedCategory: MovementCategory? {
        if case .edit(let category) = mode { return category }
        return nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: Theme.Spacing.m) {
                        CategoryIconView(systemName: iconName, color: Color(hex: colorHex), size: 56)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(name.trimmed.isEmpty ? "Nuova categoria" : name)
                                .font(.headline)
                            Text(kind == .expense ? "Categoria di uscita" : "Categoria di entrata")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .listRowBackground(Color.clear)
                }

                Section {
                    TextField("Nome della categoria", text: $name)
                } header: {
                    Text("Nome")
                } footer: {
                    if editedCategory?.isDefault == true {
                        Text("È una categoria predefinita: puoi personalizzarla, ma non eliminarla.")
                    }
                }

                if kind == .expense {
                    Section {
                        Picker("Regola 50/30/20", selection: $spendingGroup) {
                            ForEach(SpendingGroup.allCases) { group in
                                Text(group.title).tag(group)
                            }
                        }
                        .pickerStyle(.segmented)
                    } header: {
                        Text("Regola 50/30/20")
                    } footer: {
                        Text("\(spendingGroup.example). Bisogni al massimo 50% delle entrate, desideri al massimo 30%.")
                    }
                }

                Section("Colore") {
                    ColorSwatchPicker(hex: $colorHex)
                }

                ForEach(IconCatalog.sections) { section in
                    Section(section.title) {
                        SymbolPickerGrid(symbols: section.symbols, selection: $iconName, tint: Color(hex: colorHex))
                    }
                }
            }
            .navigationTitle(editedCategory == nil ? "Nuova categoria" : "Modifica categoria")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") { save() }
                        .fontWeight(.semibold)
                        .disabled(name.trimmed.isEmpty)
                }
            }
            .alert("Impossibile salvare", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func save() {
        let draft = CategoryDraft(name: name, iconName: iconName, colorHex: colorHex, kind: kind, spendingGroup: kind == .expense ? spendingGroup : nil)
        do {
            if let editedCategory {
                try CategoryService.update(editedCategory, with: draft, in: context)
                onSaved?(editedCategory)
            } else {
                let created = try CategoryService.create(draft, in: context)
                onSaved?(created)
            }
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

#Preview("Nuova categoria") {
    CategoryEditorView(mode: .create(.expense))
        .pocketPreview()
}
