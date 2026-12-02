import SwiftUI
import SwiftData

/// Creazione e modifica di un conto: tipo (normale, deposito, prestito), nome, icona,
/// colore, saldo iniziale e descrizione.
struct AccountEditorView: View {
    let account: Account?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var appState
    @Query(sort: Account.standardSort) private var accounts: [Account]

    @State private var kind: AccountKind
    @State private var name: String
    @State private var details: String
    @State private var iconName: String
    @State private var colorHex: String
    @State private var balanceText: String
    @State private var isNegative: Bool
    @State private var errorMessage: String?
    @State private var confirmsDeletion = false
    @State private var deletionImpact: (movements: Int, budgets: Int) = (0, 0)

    // Conto deposito
    @State private var rateText: String
    @State private var isCompound: Bool
    @State private var frequencyMonths: Int
    @State private var appliesTax: Bool
    @State private var depositStartDate: Date

    // Prestito
    @State private var loanAmountText = ""
    @State private var loanRateText = ""
    @State private var loanMonths = 60
    @State private var loanStartDate = Date()
    @State private var loanPaymentDay: Int
    @State private var loanPaymentAccountID: UUID?
    @State private var loanReceivingAccountID: UUID?
    @State private var didLoad = false

    private let templateIcon: String
    private let templateColor: String

    init(account: Account?, template: AccountTemplate? = nil) {
        self.account = account
        let base = template ?? .custom
        templateIcon = base.iconName
        templateColor = base.colorHex
        _kind = State(initialValue: account?.kind ?? .standard)
        _name = State(initialValue: account?.name ?? base.name)
        _details = State(initialValue: account?.details ?? "")
        _iconName = State(initialValue: account?.iconName ?? base.iconName)
        _colorHex = State(initialValue: account?.colorHex ?? base.colorHex)
        let initial = account?.initialBalanceCents ?? 0
        _balanceText = State(initialValue: initial == 0 ? "" : Money.inputString(fromCents: initial))
        _isNegative = State(initialValue: initial < 0)

        let rate = account?.kind == .deposit ? account?.depositRateBasisPoints ?? 0 : 0
        _rateText = State(initialValue: rate == 0 ? "" : Money.inputString(fromCents: rate))
        _isCompound = State(initialValue: account?.depositIsCompound ?? true)
        _frequencyMonths = State(initialValue: account?.kind == .deposit ? (account?.depositFrequencyMonths ?? 1) : 1)
        _appliesTax = State(initialValue: account?.kind == .deposit ? (account?.depositAppliesTax ?? true) : true)
        _depositStartDate = State(initialValue: account?.kind == .deposit ? (account?.depositStartDate ?? Date()) : Date())
        _loanPaymentDay = State(initialValue: account?.kind == .loan ? (account?.loanPaymentDay ?? 1) : Calendar.pocket.component(.day, from: Date()))
        _loanPaymentAccountID = State(initialValue: account?.loanPaymentAccountID)
    }

    private var isNew: Bool { account == nil }

    private var initialBalanceCents: Int {
        let value = Money.parseCents(balanceText) ?? 0
        return isNegative ? -abs(value) : abs(value)
    }

    private var rateBasisPoints: Int? { rateText.isEmpty ? 0 : Percent.parseBasisPoints(rateText) }
    private var loanRateBasisPoints: Int? { loanRateText.isEmpty ? 0 : Percent.parseBasisPoints(loanRateText) }

    private var loanTerms: LoanTerms {
        LoanTerms(principalCents: Money.parseCents(loanAmountText) ?? 0, rateBasisPoints: loanRateBasisPoints ?? 0, months: loanMonths)
    }

    /// Conti che possono pagare le rate (non prestiti).
    private var payableAccounts: [Account] {
        accounts.filter { $0.kind != .loan && $0.id != account?.id }
    }

    private var availableKinds: [AccountKind] {
        if let account { return account.kind == .loan ? [.loan] : [.standard, .deposit] }
        return AccountKind.allCases
    }

    private var canSave: Bool {
        guard !name.trimmed.isEmpty else { return false }
        switch kind {
        case .standard:
            return balanceText.isEmpty || Money.parseCents(balanceText) != nil
        case .deposit:
            guard balanceText.isEmpty || Money.parseCents(balanceText) != nil else { return false }
            guard let rate = rateBasisPoints else { return false }
            return rate <= 10_000
        case .loan:
            if !isNew { return loanPaymentAccountID != nil }
            guard let rate = loanRateBasisPoints, rate <= 10_000 else { return false }
            return loanTerms.isValid && loanPaymentAccountID != nil
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: Theme.Spacing.m) {
                        CategoryIconView(systemName: iconName, color: Color(hex: colorHex), size: 56)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(name.trimmed.isEmpty ? (kind == .loan ? "Nuovo prestito" : "Nuovo conto") : name)
                                .font(.headline)
                            Text(headerSubtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .listRowBackground(Color.clear)
                }

                if availableKinds.count > 1 {
                    Section {
                        Picker("Tipo di conto", selection: $kind.animation(.snappy)) {
                            ForEach(availableKinds) { kind in
                                Text(kind.title).tag(kind)
                            }
                        }
                        .pickerStyle(.segmented)
                    } header: {
                        Text("Tipo di conto")
                    } footer: {
                        Text(kindExplanation)
                    }
                }

                Section("Nome") {
                    TextField(kind == .loan ? "Es. Prestito auto, Mutuo…" : "Es. Contanti, Conto bancario…", text: $name)
                        .textInputAutocapitalization(.sentences)
                    TextField("Descrizione (facoltativa)", text: $details, axis: .vertical)
                        .lineLimit(1...3)
                }

                switch kind {
                case .standard:
                    initialBalanceSection
                case .deposit:
                    initialBalanceSection
                    depositSections
                case .loan:
                    if isNew {
                        newLoanSections
                    } else {
                        existingLoanSections
                    }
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
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(isNew ? (kind == .loan ? "Nuovo prestito" : "Nuovo conto") : "Modifica conto")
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
            .onChange(of: balanceText) {
                let sanitized = Money.sanitizeInput(balanceText)
                if sanitized != balanceText { balanceText = sanitized }
            }
            .onChange(of: rateText) {
                let sanitized = Money.sanitizeInput(rateText, maxIntegerDigits: 3)
                if sanitized != rateText { rateText = sanitized }
            }
            .onChange(of: loanRateText) {
                let sanitized = Money.sanitizeInput(loanRateText, maxIntegerDigits: 3)
                if sanitized != loanRateText { loanRateText = sanitized }
            }
            .onChange(of: loanAmountText) {
                let sanitized = Money.sanitizeInput(loanAmountText)
                if sanitized != loanAmountText { loanAmountText = sanitized }
            }
            .onChange(of: kind) {
                guard isNew else { return }
                // Icona e colore suggeriti, se l'utente non li ha già cambiati.
                let suggestedIcons = [templateIcon, "building.columns.fill", "chart.line.uptrend.xyaxis"]
                if suggestedIcons.contains(iconName) {
                    switch kind {
                    case .standard: iconName = templateIcon; colorHex = templateColor
                    case .deposit: iconName = "chart.line.uptrend.xyaxis"; colorHex = "#10B981"
                    case .loan: iconName = "building.columns.fill"; colorHex = "#DC2626"
                    }
                }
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

    // MARK: Testi

    private var headerSubtitle: String {
        switch kind {
        case .standard:
            return "Saldo iniziale \(Money.format(initialBalanceCents))"
        case .deposit:
            return "Conto deposito · \(Percent.format(basisPoints: rateBasisPoints ?? 0)) annuo"
        case .loan:
            let terms = isNew ? loanTerms : (account?.loanTerms ?? loanTerms)
            return "Prestito · rata \(Money.format(LoanEngine.monthlyPayment(terms)))"
        }
    }

    private var kindExplanation: String {
        switch kind {
        case .standard:
            "Contanti, conto corrente, carta: entrate e uscite che registri tu."
        case .deposit:
            "Matura interessi: Pocket li calcola e li accredita da solo alla fine di ogni periodo."
        case .loan:
            "Il saldo è il debito da restituire. Le rate vengono registrate da sole ogni mese."
        }
    }

    // MARK: Sezioni

    private var initialBalanceSection: some View {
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
    }

    @ViewBuilder
    private var depositSections: some View {
        let terms = DepositTerms(rateBasisPoints: rateBasisPoints ?? 0, isCompound: isCompound, frequencyMonths: frequencyMonths, appliesTax: appliesTax)
        let referenceCents = max(initialBalanceCents, 1_000_00)

        Section {
            HStack {
                Text("Tasso annuo lordo")
                Spacer()
                TextField("0", text: $rateText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                    .frame(maxWidth: 90)
                Text("%").foregroundStyle(.secondary)
            }
            Picker("Interesse", selection: $isCompound) {
                Text("Composto").tag(true)
                Text("Semplice").tag(false)
            }
            .pickerStyle(.segmented)
            Picker("Accredito interessi", selection: $frequencyMonths) {
                ForEach(DepositTerms.allowedFrequencies, id: \.self) { months in
                    Text(DepositEngine.frequencyTitle(months)).tag(months)
                }
            }
            Toggle("Ritenuta fiscale 26%", isOn: $appliesTax)
            DatePicker("Maturano dal", selection: $depositStartDate, displayedComponents: .date)
                .disabled((account?.depositCreditedThroughRaw ?? 0) > 0)
        } header: {
            Text("Interessi")
        } footer: {
            Text(depositFooter(terms))
        }

        if terms.rateBasisPoints > 0 {
            Section("Con \(Money.format(referenceCents, fractionDigits: 0)) fermi sul conto") {
                ForEach([1, 5, 10], id: \.self) { years in
                    LabeledContent(years == 1 ? "Tra 1 anno" : "Tra \(years) anni", value: Money.format(DepositEngine.projectedBalance(referenceCents, terms: terms, years: years)))
                }
            }
        }
    }

    private func depositFooter(_ terms: DepositTerms) -> String {
        let periodFactor = 1 + terms.netPeriodRate
        let periodName = terms.safeFrequency == 1 ? "ogni mese" : (terms.safeFrequency == 12 ? "ogni anno" : "ogni \(terms.safeFrequency) mesi")
        var text = "Gli interessi si calcolano sulla giacenza media e vengono accreditati \(periodName) come entrata nella categoria «Interessi»."
        if terms.rateBasisPoints > 0 {
            text += " Fattore per accredito ×\(Percent.factor(periodFactor, digits: 5))"
            text += terms.appliesTax ? " (netto: lordo × 0,74)." : "."
            text += " In un anno: ×\(Percent.factor(terms.annualGrowthFactor)) (\(Percent.change(fromFactor: terms.annualGrowthFactor, digits: 2)))."
        }
        text += terms.isCompound
            ? " Composto: anche gli interessi accreditati producono interessi."
            : " Semplice: gli interessi accreditati non producono altri interessi."
        return text
    }

    @ViewBuilder
    private var newLoanSections: some View {
        let terms = loanTerms
        let payment = LoanEngine.monthlyPayment(terms)
        let interest = LoanEngine.totalInterest(terms)
        let alreadyDue = LoanEngine.installmentsDue(by: Date(), terms: terms, startDate: loanStartDate, paymentDay: loanPaymentDay)
        let pastNote: String = {
            guard alreadyDue > 0 else { return "" }
            return loanReceivingAccountID == nil
                ? " Le \(alreadyDue) rate già scadute si considerano pagate e non vengono registrate."
                : " Verranno registrate anche le \(alreadyDue) rate già scadute."
        }()

        Section {
            HStack {
                Text("Importo")
                Spacer()
                TextField("0", text: $loanAmountText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                    .frame(maxWidth: 140)
                Text("€").foregroundStyle(.secondary)
            }
            HStack {
                Text("TAN")
                Spacer()
                TextField("0", text: $loanRateText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                    .frame(maxWidth: 90)
                Text("%").foregroundStyle(.secondary)
            }
            Stepper(value: $loanMonths, in: 1...600) {
                LabeledContent("Durata", value: loanDurationText)
            }
            DatePicker("Data di erogazione", selection: $loanStartDate, displayedComponents: .date)
        } header: {
            Text("Prestito")
        } footer: {
            Text("La prima rata scade il mese dopo l'erogazione.")
        }

        Section {
            Stepper(value: $loanPaymentDay, in: 1...31) {
                LabeledContent("Giorno della rata", value: "\(loanPaymentDay)")
            }
            Picker("Paga le rate da", selection: $loanPaymentAccountID) {
                Text("Scegli…").tag(UUID?.none)
                ForEach(payableAccounts) { account in
                    Label(account.name, systemImage: account.iconName).tag(Optional(account.id))
                }
            }
            Picker("Accredita l'importo su", selection: $loanReceivingAccountID) {
                Text("Nessuno (già ricevuto)").tag(UUID?.none)
                ForEach(payableAccounts) { account in
                    Label(account.name, systemImage: account.iconName).tag(Optional(account.id))
                }
            }
        } header: {
            Text("Rate")
        } footer: {
            Text("Ogni mese Pocket registra da solo la quota capitale (trasferimento verso il prestito, riduce il debito) e la quota interessi (uscita in «Interessi passivi»).\(pastNote)")
        }

        if terms.isValid {
            Section("Riepilogo") {
                LabeledContent("Rata mensile", value: Money.format(payment))
                LabeledContent("Interessi totali", value: Money.format(interest))
                LabeledContent("Totale da restituire", value: Money.format(terms.principalCents + interest))
            }
        }
    }

    @ViewBuilder
    private var existingLoanSections: some View {
        if let account {
            let terms = account.loanTerms
            Section {
                LabeledContent("Importo", value: Money.format(terms.principalCents))
                LabeledContent("TAN", value: Percent.format(basisPoints: terms.rateBasisPoints))
                LabeledContent("Durata", value: "\(terms.months) mesi")
                LabeledContent("Rata mensile", value: Money.format(LoanEngine.monthlyPayment(terms)))
                LabeledContent("Rate registrate", value: "\(account.loanInstallmentsDone) di \(terms.months)")
                NavigationLink("Piano di ammortamento") {
                    LoanScheduleView(account: account)
                }
            } header: {
                Text("Prestito")
            } footer: {
                Text("Importo, tasso e durata non si possono cambiare dopo la creazione: per un piano diverso elimina il prestito e creane uno nuovo.")
            }

            Section("Rate") {
                Stepper(value: $loanPaymentDay, in: 1...31) {
                    LabeledContent("Giorno della rata", value: "\(loanPaymentDay)")
                }
                Picker("Paga le rate da", selection: $loanPaymentAccountID) {
                    Text("Scegli…").tag(UUID?.none)
                    ForEach(payableAccounts) { payable in
                        Label(payable.name, systemImage: payable.iconName).tag(Optional(payable.id))
                    }
                }
            }
        }
    }

    private var loanDurationText: String {
        let years = loanMonths / 12
        let months = loanMonths % 12
        switch (years, months) {
        case (0, _): return "\(loanMonths) mesi"
        case (_, 0): return "\(loanMonths) mesi (\(years) \(years == 1 ? "anno" : "anni"))"
        default: return "\(loanMonths) mesi"
        }
    }

    // MARK: Azioni

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        if isNew, loanPaymentAccountID == nil {
            loanPaymentAccountID = appState.resolvedAccount(from: accounts.filter { $0.kind != .loan })?.id
        }
    }

    private func save() {
        do {
            switch kind {
            case .loan:
                if let account {
                    let draft = AccountDraft(name: name, iconName: iconName, colorHex: colorHex, initialBalanceCents: account.initialBalanceCents, details: details, kind: .loan)
                    try AccountService.update(account, with: draft, in: context)
                    try AccountService.updateLoanPayment(account, paymentAccountID: loanPaymentAccountID, paymentDay: loanPaymentDay, in: context)
                } else {
                    guard let rate = loanRateBasisPoints else { throw PocketError.invalidRate }
                    let draft = LoanDraft(
                        name: name,
                        iconName: iconName,
                        colorHex: colorHex,
                        details: details,
                        principalCents: Money.parseCents(loanAmountText) ?? 0,
                        rateBasisPoints: rate,
                        months: loanMonths,
                        startDate: loanStartDate,
                        paymentDay: loanPaymentDay,
                        paymentAccountID: loanPaymentAccountID,
                        receivingAccountID: loanReceivingAccountID
                    )
                    let created = try AccountService.createLoan(draft, in: context)
                    appState.selectAccount(created.id)
                }
            case .standard, .deposit:
                var draft = AccountDraft(name: name, iconName: iconName, colorHex: colorHex, initialBalanceCents: initialBalanceCents, details: details, kind: kind)
                if kind == .deposit {
                    guard let rate = rateBasisPoints else { throw PocketError.invalidRate }
                    draft.deposit = DepositSettings(rateBasisPoints: rate, isCompound: isCompound, frequencyMonths: frequencyMonths, appliesTax: appliesTax, startDate: depositStartDate)
                }
                if let account {
                    try AccountService.update(account, with: draft, in: context)
                } else {
                    let created = try AccountService.create(draft, in: context)
                    appState.selectAccount(created.id)
                }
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

#Preview("Nuovo prestito") {
    AccountEditorView(account: nil, template: .custom)
        .pocketPreview()
}
