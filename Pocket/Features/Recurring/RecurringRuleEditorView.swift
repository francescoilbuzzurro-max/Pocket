import SwiftUI
import SwiftData

/// Creazione e modifica di un movimento ricorrente.
struct RecurringRuleEditorView: View {
    let rule: RecurringRule?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var appState
    @Query(sort: Account.standardSort) private var accounts: [Account]
    @Query(sort: MovementCategory.standardSort) private var categories: [MovementCategory]

    @State private var type: EditorType = .expense
    @State private var amountText = ""
    @State private var categoryID: UUID?
    @State private var accountID: UUID?
    @State private var toAccountID: UUID?
    @State private var title = ""
    @State private var notes = ""
    @State private var firstDate = Date()
    @State private var hasEnd = false
    @State private var endDate = Date()
    @State private var didLoad = false
    @State private var errorMessage: String?
    @State private var confirmsDeletion = false

    private var amountCents: Int? { Money.parseCents(amountText) }

    private var visibleCategories: [MovementCategory] {
        guard let kind = type.categoryKind else { return [] }
        return categories.filter { $0.kind == kind }
    }

    private var canSave: Bool {
        guard let cents = amountCents, cents > 0, accountID != nil else { return false }
        switch type {
        case .transfer: return toAccountID != nil && toAccountID != accountID
        case .expense, .income: return categoryID != nil
        }
    }

    private var day: Int { Calendar.pocket.component(.day, from: firstDate) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing: Theme.Spacing.l) {
                        TypeSwitcher(selection: $type)
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            TextField("0", text: $amountText)
                                .keyboardType(.decimalPad)
                                .font(.system(size: 44, weight: .bold, design: .rounded))
                                .foregroundStyle(type.color)
                                .multilineTextAlignment(.center)
                                .fixedSize()
                                .accessibilityLabel("Importo in euro")
                            Text("€")
                                .font(.system(size: 26, weight: .semibold, design: .rounded))
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        Text("Ogni mese")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, Theme.Spacing.s)
                }
                .listRowBackground(Color.clear)

                if type == .transfer {
                    Section("Trasferimento") {
                        accountPicker("Da", selection: $accountID)
                        accountPicker("A", selection: $toAccountID)
                    }
                } else {
                    Section("Categoria") {
                        CategoryGrid(categories: visibleCategories, selection: $categoryID)
                    }
                    Section {
                        accountPicker("Conto", selection: $accountID)
                    }
                }

                Section {
                    TextField("Descrizione (es. Affitto, Netflix, Stipendio)", text: $title)
                    TextField("Note facoltative", text: $notes, axis: .vertical)
                        .lineLimit(1...4)
                } header: {
                    Text("Descrizione")
                }

                Section {
                    DatePicker(rule == nil ? "Prima volta" : "A partire dal", selection: $firstDate, displayedComponents: .date)
                    Toggle("Data di fine", isOn: $hasEnd.animation(.snappy))
                    if hasEnd {
                        DatePicker("Ultimo mese", selection: $endDate, in: firstDate..., displayedComponents: .date)
                    }
                } header: {
                    Text("Quando")
                } footer: {
                    Text("Viene registrato da solo ogni mese il giorno \(day)\(day > 28 ? " (nei mesi più corti l'ultimo giorno)" : ""), senza chiedere conferma. Puoi modificarlo o eliminarlo come qualsiasi altro movimento.")
                }

                if rule != nil {
                    Section {
                        Button(role: .destructive) {
                            confirmsDeletion = true
                        } label: {
                            Label("Elimina movimento ricorrente", systemImage: "trash")
                        }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(rule == nil ? "Nuovo ricorrente" : "Modifica ricorrente")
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
            .onAppear(perform: load)
            .onChange(of: amountText) {
                let sanitized = Money.sanitizeInput(amountText)
                if sanitized != amountText { amountText = sanitized }
            }
            .onChange(of: type) {
                if let categoryID, categories.first(where: { $0.id == categoryID })?.kind != type.categoryKind {
                    self.categoryID = nil
                }
                if type == .transfer, toAccountID == nil || toAccountID == accountID {
                    toAccountID = accounts.first { $0.id != accountID }?.id
                }
            }
            .confirmationDialog("Eliminare il movimento ricorrente?", isPresented: $confirmsDeletion, titleVisibility: .visible) {
                Button("Elimina", role: .destructive) { delete() }
            } message: {
                Text("Non verrà più registrato. I movimenti dei mesi passati restano.")
            }
            .alert("Impossibile salvare", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func accountPicker(_ label: String, selection: Binding<UUID?>) -> some View {
        Picker(label, selection: selection) {
            ForEach(accounts) { account in
                Label(account.name, systemImage: account.iconName)
                    .tag(Optional(account.id))
            }
        }
    }

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        if let rule {
            switch rule.kind {
            case .expense: type = .expense
            case .income: type = .income
            case .transfer: type = .transfer
            }
            amountText = Money.inputString(fromCents: rule.amountCents)
            categoryID = rule.categoryID
            accountID = rule.accountID
            toAccountID = rule.toAccountID
            title = rule.title
            notes = rule.notes
            let month = RecurrenceEngine.nextMonth(rule.schedule) ?? MonthKey(rawValue: rule.startMonthRaw) ?? .current
            firstDate = RecurrenceEngine.occurrenceDate(day: rule.dayOfMonth, in: month)
            if let endRaw = rule.endMonthRaw, let end = MonthKey(rawValue: endRaw) {
                hasEnd = true
                endDate = end.startDate()
            }
        } else {
            accountID = appState.resolvedAccount(from: accounts)?.id
            toAccountID = accounts.first { $0.id != accountID }?.id
            endDate = Calendar.pocket.date(byAdding: .year, value: 1, to: Date()) ?? Date()
        }
    }

    private func save() {
        guard let cents = amountCents else { return }
        let kind: RecurringKind
        switch type {
        case .expense: kind = .expense
        case .income: kind = .income
        case .transfer: kind = .transfer
        }
        let draft = RecurringRuleDraft(
            kind: kind,
            amountCents: cents,
            accountID: accountID,
            toAccountID: toAccountID,
            categoryID: categoryID,
            title: title,
            notes: notes,
            firstDate: firstDate,
            endMonth: hasEnd ? MonthKey(date: endDate) : nil
        )
        do {
            if let rule {
                try RecurringRuleService.update(rule, with: draft, in: context)
            } else {
                try RecurringRuleService.create(draft, in: context)
            }
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func delete() {
        guard let rule else { return }
        do {
            try RecurringRuleService.delete(rule, in: context)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

#Preview("Nuovo ricorrente") {
    RecurringRuleEditorView(rule: nil)
        .pocketPreview()
}
