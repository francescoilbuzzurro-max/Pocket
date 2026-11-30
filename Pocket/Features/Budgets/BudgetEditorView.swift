import SwiftUI
import SwiftData

/// Creazione e modifica di un budget mensile.
struct BudgetEditorView: View {
    private enum Target: Hashable {
        case overall
        case category(UUID)

        var categoryID: UUID? {
            switch self {
            case .overall: nil
            case .category(let id): id
            }
        }
    }

    let account: Account
    let budget: Budget?
    /// Mese visualizzato: le modifiche valgono da questo mese in poi.
    let month: MonthKey

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: MovementCategory.standardSort) private var categories: [MovementCategory]

    @State private var target: Target
    @State private var amountText: String
    @State private var repeatsMonthly: Bool
    @State private var startMonth: MonthKey
    @State private var errorMessage: String?
    @State private var confirmsDeletion = false

    init(account: Account, budget: Budget?, month: MonthKey) {
        self.account = account
        self.budget = budget
        self.month = month
        if let budget {
            _target = State(initialValue: budget.categoryID.map { Target.category($0) } ?? .overall)
            _amountText = State(initialValue: Money.inputString(fromCents: budget.limitCents))
            _repeatsMonthly = State(initialValue: budget.repeatsMonthly)
            _startMonth = State(initialValue: budget.startMonth)
        } else {
            _target = State(initialValue: .overall)
            _amountText = State(initialValue: "")
            _repeatsMonthly = State(initialValue: true)
            _startMonth = State(initialValue: month)
        }
    }

    private var expenseCategories: [MovementCategory] {
        categories.filter { $0.kind == .expense }
    }

    private var limitCents: Int? { Money.parseCents(amountText) }

    /// Il budget era già attivo prima del mese visualizzato: il suo storico va preservato.
    private var hasHistory: Bool {
        guard let budget else { return false }
        return budget.startMonthRaw < month.rawValue
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Categoria") {
                    Picker("Applica a", selection: $target) {
                        Label("Tutte le spese", systemImage: "square.stack.3d.up.fill")
                            .tag(Target.overall)
                        ForEach(expenseCategories) { category in
                            Label(category.name, systemImage: category.iconName)
                                .tag(Target.category(category.id))
                        }
                    }
                    .pickerStyle(.navigationLink)
                }

                Section {
                    HStack {
                        TextField("0,00", text: $amountText)
                            .keyboardType(.decimalPad)
                            .font(.title2.weight(.bold))
                            .fontDesign(.rounded)
                            .monospacedDigit()
                        Text("€")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Limite mensile")
                }

                Section {
                    Toggle("Ripeti ogni mese", isOn: $repeatsMonthly)
                    if hasHistory {
                        LabeledContent("Modifiche valide da", value: month.title())
                    } else {
                        HStack {
                            Text(repeatsMonthly ? "A partire da" : "Mese")
                            Spacer()
                            MonthStepper(month: $startMonth)
                        }
                    }
                } header: {
                    Text("Periodo")
                } footer: {
                    if hasHistory {
                        Text("Il budget era già attivo nei mesi precedenti: quei mesi conservano il limite originale, le modifiche valgono da \(month.title()) in poi.")
                    } else if repeatsMonthly {
                        Text("Il budget si rinnova automaticamente all'inizio di ogni mese e lo speso riparte da zero.")
                    } else {
                        Text("Il budget vale solo per il mese indicato.")
                    }
                }

                if budget != nil {
                    Section {
                        Button(role: .destructive) {
                            confirmsDeletion = true
                        } label: {
                            Label("Elimina budget", systemImage: "trash")
                        }
                    }
                }
            }
            .navigationTitle(budget == nil ? "Nuovo budget" : "Modifica budget")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") { save() }
                        .fontWeight(.semibold)
                        .disabled((limitCents ?? 0) <= 0)
                }
            }
            .onChange(of: amountText) {
                let sanitized = Money.sanitizeInput(amountText)
                if sanitized != amountText { amountText = sanitized }
            }
            .confirmationDialog("Eliminare il budget?", isPresented: $confirmsDeletion, titleVisibility: .visible) {
                if let budget, hasHistory, budget.repeatsMonthly {
                    Button("Interrompi da \(month.title())", role: .destructive) {
                        run { try BudgetService.stop(budget, from: month, in: context) }
                    }
                }
                Button("Elimina anche lo storico", role: .destructive) {
                    if let budget {
                        run { try BudgetService.deleteEntirely(budget, in: context) }
                    }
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
        guard let limitCents, limitCents > 0 else {
            errorMessage = PocketError.invalidAmount.errorDescription
            return
        }
        let draft = BudgetDraft(
            accountID: account.id,
            categoryID: target.categoryID,
            limitCents: limitCents,
            repeatsMonthly: repeatsMonthly,
            startMonth: startMonth
        )
        run {
            if let budget {
                _ = try BudgetService.update(budget, with: draft, effectiveFrom: month, in: context)
            } else {
                _ = try BudgetService.create(draft, in: context)
            }
        }
    }

    private func run(_ action: () throws -> Void) {
        do {
            try action()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// Piccolo selettore del mese con frecce.
struct MonthStepper: View {
    @Binding var month: MonthKey

    var body: some View {
        HStack(spacing: Theme.Spacing.s) {
            Button {
                month = month.previous
            } label: {
                Image(systemName: "chevron.left")
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Mese precedente")

            Text(month.title())
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .frame(minWidth: 110)

            Button {
                month = month.next
            } label: {
                Image(systemName: "chevron.right")
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Mese successivo")
        }
    }
}

#Preview("Nuovo budget") {
    BudgetEditorView(account: PreviewSupport.sampleAccount(), budget: nil, month: .current)
        .pocketPreview()
}
