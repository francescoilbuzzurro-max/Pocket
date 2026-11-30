import SwiftUI
import SwiftData

/// Creazione e modifica di un conto: nome, icona, colore, saldo iniziale e descrizione.
struct AccountEditorView: View {
    let account: Account?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var appState

    @State private var name: String
    @State private var details: String
    @State private var iconName: String
    @State private var colorHex: String
    @State private var balanceText: String
    @State private var isNegative: Bool
    @State private var errorMessage: String?
    @State private var confirmsDeletion = false
    @State private var deletionImpact: (movements: Int, budgets: Int) = (0, 0)

    init(account: Account?, template: AccountTemplate? = nil) {
        self.account = account
        let base = template ?? .custom
        _name = State(initialValue: account?.name ?? base.name)
        _details = State(initialValue: account?.details ?? "")
        _iconName = State(initialValue: account?.iconName ?? base.iconName)
        _colorHex = State(initialValue: account?.colorHex ?? base.colorHex)
        let initial = account?.initialBalanceCents ?? 0
        _balanceText = State(initialValue: initial == 0 ? "" : Money.inputString(fromCents: initial))
        _isNegative = State(initialValue: initial < 0)
    }

    private var initialBalanceCents: Int {
        let value = Money.parseCents(balanceText) ?? 0
        return isNegative ? -abs(value) : abs(value)
    }

    private var canSave: Bool {
        !name.trimmed.isEmpty && (balanceText.isEmpty || Money.parseCents(balanceText) != nil)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: Theme.Spacing.m) {
                        CategoryIconView(systemName: iconName, color: Color(hex: colorHex), size: 56)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(name.trimmed.isEmpty ? "Nuovo conto" : name)
                                .font(.headline)
                            Text("Saldo iniziale \(Money.format(initialBalanceCents))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .listRowBackground(Color.clear)
                }

                Section("Nome") {
                    TextField("Es. Contanti, Conto bancario…", text: $name)
                        .textInputAutocapitalization(.sentences)
                    TextField("Descrizione (facoltativa)", text: $details, axis: .vertical)
                        .lineLimit(1...3)
                }

                Section {
                    HStack {
                        TextField("0,00", text: $balanceText)
                            .keyboardType(.decimalPad)
                            .font(.title3.weight(.semibold))
                            .fontDesign(.rounded)
                            .monospacedDigit()
                        Text("€").foregroundStyle(.secondary)
                    }
                    Toggle("Saldo negativo", isOn: $isNegative)
                } header: {
                    Text("Saldo iniziale")
                } footer: {
                    Text("È il saldo del conto prima di qualsiasi movimento registrato in Pocket. Modificandolo, saldi e grafici vengono ricalcolati.")
                }

                Section("Colore") {
                    ColorSwatchPicker(hex: $colorHex)
                }

                Section("Icona") {
                    SymbolPickerGrid(symbols: IconCatalog.accountSymbols, selection: $iconName, tint: Color(hex: colorHex))
                }

                if account != nil {
                    Section {
                        Button(role: .destructive) {
                            if let account {
                                deletionImpact = AccountService.deletionImpact(of: account, in: context)
                            }
                            confirmsDeletion = true
                        } label: {
                            Label("Elimina conto", systemImage: "trash")
                        }
                    }
                }
            }
            .navigationTitle(account == nil ? "Nuovo conto" : "Modifica conto")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") { save() }
                        .fontWeight(.semibold)
                        .disabled(!canSave)
                }
            }
            .onChange(of: balanceText) {
                let sanitized = Money.sanitizeInput(balanceText)
                if sanitized != balanceText { balanceText = sanitized }
            }
            .confirmationDialog("Eliminare il conto?", isPresented: $confirmsDeletion, titleVisibility: .visible) {
                Button("Elimina definitivamente", role: .destructive) { deleteAccount() }
            } message: {
                Text("Verranno eliminati \(deletionImpact.movements) movimenti e \(deletionImpact.budgets) budget. L'operazione non può essere annullata.")
            }
            .alert("Impossibile salvare", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func save() {
        let draft = AccountDraft(name: name, iconName: iconName, colorHex: colorHex, initialBalanceCents: initialBalanceCents, details: details)
        do {
            if let account {
                try AccountService.update(account, with: draft, in: context)
            } else {
                let created = try AccountService.create(draft, in: context)
                appState.selectAccount(created.id)
            }
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func deleteAccount() {
        guard let account else { return }
        do {
            try AccountService.delete(account, in: context)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

#Preview("Nuovo conto") {
    AccountEditorView(account: nil, template: .cash)
        .pocketPreview()
}
