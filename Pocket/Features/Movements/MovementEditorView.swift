import SwiftUI
import SwiftData

/// Registrazione e modifica di entrate, uscite e trasferimenti.
/// Si apre dal pulsante "+" centrale ed è pensata per essere velocissima:
/// importo già attivo, categorie a griglia, conto e data preimpostati.
struct MovementEditorView: View {
    enum Mode {
        case create(ComposerRequest.Preset)
        case edit(Movement)
    }

    private enum Field: Hashable {
        case amount
        case title
        case notes
    }

    let mode: Mode

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var appState
    @Query(sort: Account.standardSort) private var accounts: [Account]
    @Query(sort: MovementCategory.standardSort) private var categories: [MovementCategory]

    @State private var type: EditorType = .expense
    @State private var amountText = ""
    @State private var categoryID: UUID?
    @State private var date = Date()
    @State private var title = ""
    @State private var notes = ""
    @State private var accountID: UUID?
    @State private var toAccountID: UUID?
    @State private var isOrphanTransfer = false
    @State private var didLoad = false
    @State private var errorMessage: String?
    @State private var showsNewCategory = false
    @State private var confirmsDeletion = false
    @State private var saveCount = 0
    @State private var repeatsMonthly = false
    @FocusState private var focus: Field?

    private var editingMovement: Movement? {
        if case .edit(let movement) = mode { return movement }
        return nil
    }

    private var amountCents: Int? { Money.parseCents(amountText) }

    private var availableTypes: [EditorType] {
        guard let movement = editingMovement else { return EditorType.allCases }
        return movement.kind.isTransfer ? [.transfer] : [.expense, .income]
    }

    private var visibleCategories: [MovementCategory] {
        guard let kind = type.categoryKind else { return [] }
        return categories.filter { $0.kind == kind }
    }

    private var selectedCategory: MovementCategory? {
        guard let categoryID else { return nil }
        return categories.first { $0.id == categoryID }
    }

    private var canSave: Bool {
        guard let cents = amountCents, cents > 0 else { return false }
        switch type {
        case .transfer:
            if isOrphanTransfer { return true }
            guard let accountID, let toAccountID else { return false }
            return accountID != toAccountID
        case .expense, .income:
            return accountID != nil && categoryID != nil
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    amountHeader
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))

                if type == .transfer {
                    transferSections
                } else {
                    movementSections
                }

                if editingMovement == nil {
                    repeatSection
                } else if editingMovement?.recurringRuleID != nil {
                    Section {
                        Label("Fa parte di un movimento ricorrente: le modifiche valgono solo per questo mese. Per cambiare i prossimi mesi vai in Conti › Movimenti ricorrenti.", systemImage: "arrow.triangle.2.circlepath")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                if editingMovement != nil {
                    Section {
                        Button(role: .destructive) {
                            confirmsDeletion = true
                        } label: {
                            Label(type == .transfer ? "Elimina trasferimento" : "Elimina movimento", systemImage: "trash")
                        }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(editingMovement == nil ? "Nuovo movimento" : "Modifica")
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
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Fine") { focus = nil }
                }
            }
            .onAppear(perform: loadIfNeeded)
            .task {
                // Il campo importo si attiva da solo per una registrazione rapida.
                guard editingMovement == nil else { return }
                try? await Task.sleep(for: .milliseconds(450))
                focus = .amount
            }
            .onChange(of: type) {
                if let selectedCategory, selectedCategory.kind != type.categoryKind {
                    categoryID = nil
                }
                if type == .transfer, toAccountID == nil || toAccountID == accountID {
                    toAccountID = accounts.first { $0.id != accountID }?.id
                }
            }
            .onChange(of: amountText) {
                let sanitized = Money.sanitizeInput(amountText)
                if sanitized != amountText { amountText = sanitized }
            }
            .sheet(isPresented: $showsNewCategory) {
                CategoryEditorView(mode: .create(type.categoryKind ?? .expense)) { newCategory in
                    categoryID = newCategory.id
                }
                .pocketAppearance()
            }
            .confirmationDialog("Eliminare definitivamente?", isPresented: $confirmsDeletion, titleVisibility: .visible) {
                Button("Elimina", role: .destructive) { deleteMovement() }
            } message: {
                Text(type == .transfer ? "Verranno eliminate entrambe le operazioni del trasferimento." : "Il saldo e le statistiche verranno ricalcolati.")
            }
            .alert("Impossibile salvare", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
            .sensoryFeedback(.success, trigger: saveCount)
        }
    }

    // MARK: Sezioni

    private var amountHeader: some View {
        VStack(spacing: Theme.Spacing.l) {
            TypeSwitcher(selection: $type, available: availableTypes)
                .padding(.horizontal, Theme.Spacing.l)

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(type == .expense ? "−" : (type == .income ? "+" : ""))
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .foregroundStyle(type.color)
                TextField("0", text: $amountText)
                    .keyboardType(.decimalPad)
                    .focused($focus, equals: .amount)
                    .font(.system(size: amountText.count > 8 ? 40 : 54, weight: .bold, design: .rounded))
                    .foregroundStyle(type.color)
                    .multilineTextAlignment(.center)
                    .fixedSize()
                    .accessibilityLabel("Importo in euro")
                Text("€")
                    .font(.system(size: 30, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .onTapGesture { focus = .amount }
            .animation(.snappy, value: type)

            Text(type == .transfer ? "Sposta denaro tra due dei tuoi conti" : "Tocca l'importo per modificarlo")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, Theme.Spacing.s)
    }

    @ViewBuilder
    private var movementSections: some View {
        Section {
            CategoryGrid(categories: visibleCategories, selection: $categoryID)
            Button {
                showsNewCategory = true
            } label: {
                Label("Nuova categoria", systemImage: "plus.circle")
            }
        } header: {
            Text("Categoria")
        } footer: {
            if categoryID == nil {
                Text("Scegli una categoria per salvare.")
            }
        }

        Section {
            Picker("Conto", selection: $accountID) {
                ForEach(accounts) { account in
                    Label(account.name, systemImage: account.iconName)
                        .tag(Optional(account.id))
                }
            }
            DatePicker("Data", selection: $date, displayedComponents: .date)
            TextField("Descrizione", text: $title)
                .focused($focus, equals: .title)
                .submitLabel(.next)
                .onSubmit { focus = .notes }
        } header: {
            Text("Dettagli")
        }

        Section {
            TextField(selectedCategory?.isFallback == true ? "Specifica il motivo della spesa" : "Note facoltative", text: $notes, axis: .vertical)
                .lineLimit(2...6)
                .focused($focus, equals: .notes)
        } header: {
            Text("Note")
        } footer: {
            if selectedCategory?.isFallback == true {
                Text("Per le spese in «\(selectedCategory?.name ?? "Altro")» usa le note per ricordare il motivo.")
            }
        }
    }

    @ViewBuilder
    private var transferSections: some View {
        if accounts.count < 2 && !isOrphanTransfer {
            Section {
                Label("Per fare un trasferimento servono almeno due conti. Creane un altro dalla scheda Conti.", systemImage: "info.circle")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }

        Section {
            if isOrphanTransfer {
                LabeledContent("Conto", value: accounts.first { $0.id == accountID }?.name ?? "—")
            } else {
                Picker("Da", selection: $accountID) {
                    ForEach(accounts) { account in
                        Label(account.name, systemImage: account.iconName)
                            .tag(Optional(account.id))
                    }
                }
                Picker("A", selection: $toAccountID) {
                    ForEach(accounts) { account in
                        Label(account.name, systemImage: account.iconName)
                            .tag(Optional(account.id))
                    }
                }
                Button {
                    let previousFrom = accountID
                    accountID = toAccountID
                    toAccountID = previousFrom
                } label: {
                    Label("Inverti i conti", systemImage: "arrow.up.arrow.down")
                }
            }
            DatePicker("Data", selection: $date, displayedComponents: .date)
            TextField("Descrizione (facoltativa)", text: $title)
                .focused($focus, equals: .title)
        } header: {
            Text("Trasferimento")
        } footer: {
            if isOrphanTransfer {
                Text("Il conto collegato a questo trasferimento è stato eliminato: puoi modificare solo questa operazione.")
            } else if let accountID, accountID == toAccountID {
                Text("Scegli due conti diversi.")
                    .foregroundStyle(Theme.expense)
            } else {
                Text("L'importo viene tolto dal primo conto e aggiunto al secondo. Non viene conteggiato tra entrate e uscite.")
            }
        }

        Section("Note") {
            TextField("Note facoltative", text: $notes, axis: .vertical)
                .lineLimit(2...6)
                .focused($focus, equals: .notes)
        }
    }

    private var repeatSection: some View {
        let day = Calendar.pocket.component(.day, from: date)
        return Section {
            Toggle(isOn: $repeatsMonthly.animation(.snappy)) {
                Label("Ripeti ogni mese", systemImage: "arrow.triangle.2.circlepath")
            }
        } footer: {
            if repeatsMonthly {
                Text("Dal prossimo mese Pocket lo registra da solo il giorno \(day)\(day > 28 ? " (nei mesi più corti l'ultimo giorno)" : ""). Lo trovi in Conti › Movimenti ricorrenti.")
            } else {
                Text("Per spese e entrate fisse: affitto, abbonamenti, stipendio, accantonamenti.")
            }
        }
    }

    // MARK: Azioni

    private func loadIfNeeded() {
        guard !didLoad else { return }
        didLoad = true

        switch mode {
        case .create(let preset):
            type = EditorType(preset)
            accountID = appState.resolvedAccount(from: accounts)?.id
            if preset == .transfer {
                toAccountID = accounts.first { $0.id != accountID }?.id
            }
        case .edit(let movement):
            amountText = Money.inputString(fromCents: movement.amountCents)
            date = movement.date
            title = movement.title
            notes = movement.notes
            if movement.kind.isTransfer {
                type = .transfer
                let pair = MovementService.transferAccounts(of: movement, in: context)
                if let from = pair.from, let to = pair.to {
                    accountID = from
                    toAccountID = to
                } else {
                    isOrphanTransfer = true
                    accountID = movement.accountID
                }
            } else {
                type = movement.kind == .income ? .income : .expense
                categoryID = movement.categoryID
                accountID = movement.accountID
            }
        }
    }

    private func save() {
        guard let cents = amountCents, cents > 0 else {
            errorMessage = PocketError.invalidAmount.errorDescription
            return
        }
        do {
            switch type {
            case .transfer:
                let draft = TransferDraft(fromAccountID: accountID, toAccountID: toAccountID, amountCents: cents, date: date, title: title, notes: notes)
                if let movement = editingMovement {
                    if isOrphanTransfer {
                        try MovementService.updateOrphanTransferLeg(movement, amountCents: cents, date: date, title: title, notes: notes, in: context)
                    } else if let groupID = movement.transferGroupID {
                        try MovementService.updateTransfer(groupID: groupID, with: draft, in: context)
                    }
                } else {
                    let legs = try MovementService.createTransfer(draft, in: context)
                    if repeatsMonthly {
                        try RecurringRuleService.createRepeating(
                            RecurringRuleDraft(kind: .transfer, amountCents: cents, accountID: accountID, toAccountID: toAccountID, categoryID: nil, title: title, notes: notes, firstDate: date),
                            linking: [legs.outgoing, legs.incoming],
                            in: context
                        )
                    }
                }
            case .expense, .income:
                let draft = MovementDraft(
                    kind: type == .income ? .income : .expense,
                    amountCents: cents,
                    accountID: accountID,
                    categoryID: categoryID,
                    date: date,
                    title: title,
                    notes: notes
                )
                if let movement = editingMovement {
                    try MovementService.update(movement, with: draft, in: context)
                } else {
                    let created = try MovementService.create(draft, in: context)
                    if repeatsMonthly {
                        try RecurringRuleService.createRepeating(
                            RecurringRuleDraft(kind: type == .income ? .income : .expense, amountCents: cents, accountID: accountID, toAccountID: nil, categoryID: categoryID, title: title, notes: notes, firstDate: date),
                            linking: [created],
                            in: context
                        )
                    }
                }
            }
            saveCount += 1
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func deleteMovement() {
        guard let movement = editingMovement else { return }
        do {
            try MovementService.delete(movement, in: context)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

#Preview("Nuovo movimento") {
    MovementEditorView(mode: .create(.expense))
        .pocketPreview()
}

#Preview("Nuovo trasferimento") {
    MovementEditorView(mode: .create(.transfer))
        .pocketPreview()
}
