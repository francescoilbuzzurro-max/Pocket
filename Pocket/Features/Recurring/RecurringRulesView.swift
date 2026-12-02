import SwiftUI
import SwiftData

/// Spese fisse ed entrate ricorrenti: le imposti una volta e Pocket le registra
/// da solo ogni mese, nel giorno indicato, senza chiedere conferma.
struct RecurringRulesView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: [SortDescriptor(\RecurringRule.dayOfMonth), SortDescriptor(\RecurringRule.createdAt)]) private var rules: [RecurringRule]
    @Query(sort: Account.standardSort) private var accounts: [Account]
    @Query(sort: MovementCategory.standardSort) private var categories: [MovementCategory]

    @State private var editorTarget: RecurringEditorTarget?
    @State private var pendingDeletion: RecurringRule?
    @State private var errorMessage: String?

    var body: some View {
        let lookup = CategoryLookup(categories)
        let active = rules.filter { $0.isActive && RecurrenceEngine.nextMonth($0.schedule) != nil }
        let paused = rules.filter { !($0.isActive && RecurrenceEngine.nextMonth($0.schedule) != nil) }
        let monthlyIncome = active.filter { $0.kind == .income }.reduce(0) { $0 + $1.amountCents }
        let monthlyExpense = active.filter { $0.kind == .expense }.reduce(0) { $0 + $1.amountCents }

        List {
            Section {
                HStack(spacing: Theme.Spacing.s) {
                    StatTile(title: "Entrate fisse", value: Money.format(monthlyIncome), tint: Theme.income, systemImage: "arrow.down.left")
                    StatTile(title: "Spese fisse", value: Money.format(monthlyExpense), tint: Theme.expense, systemImage: "arrow.up.right")
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            } footer: {
                Text("Ogni mese, nel giorno indicato, il movimento viene registrato da solo. Se l'app non viene aperta per un po', i mesi arretrati vengono recuperati alla prima apertura.")
            }

            if rules.isEmpty {
                Section {
                    ContentUnavailableView {
                        Label("Nessun movimento ricorrente", systemImage: "arrow.triangle.2.circlepath")
                    } description: {
                        Text("Aggiungi affitto, abbonamenti, stipendio o un accantonamento mensile.")
                    } actions: {
                        Button("Aggiungi") { editorTarget = RecurringEditorTarget(rule: nil) }
                            .buttonStyle(.borderedProminent)
                    }
                }
            }

            if !active.isEmpty {
                Section("Attivi") {
                    ForEach(active) { rule in
                        row(rule, lookup: lookup)
                    }
                }
            }

            if !paused.isEmpty {
                Section("In pausa o terminati") {
                    ForEach(paused) { rule in
                        row(rule, lookup: lookup)
                    }
                }
            }
        }
        .navigationTitle("Movimenti ricorrenti")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    editorTarget = RecurringEditorTarget(rule: nil)
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Nuovo movimento ricorrente")
            }
        }
        .sheet(item: $editorTarget) { target in
            RecurringRuleEditorView(rule: target.rule)
                .pocketAppearance()
        }
        .confirmationDialog(
            "Eliminare «\(pendingDeletion.map { displayTitle($0, lookup: lookup) } ?? "")»?",
            isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } }),
            titleVisibility: .visible,
            presenting: pendingDeletion
        ) { rule in
            Button("Elimina", role: .destructive) { delete(rule) }
        } message: { _ in
            Text("Non verrà più registrato. I movimenti dei mesi passati restano.")
        }
        .alert("Operazione non riuscita", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func row(_ rule: RecurringRule, lookup: CategoryLookup) -> some View {
        let color: Color = rule.kind == .transfer ? Theme.transfer : lookup.color(for: rule.categoryID)
        let icon = rule.kind == .transfer ? "arrow.left.arrow.right" : lookup.icon(for: rule.categoryID)
        let next = RecurrenceEngine.nextDate(rule.schedule)

        return Button {
            editorTarget = RecurringEditorTarget(rule: rule)
        } label: {
            HStack(spacing: Theme.Spacing.m) {
                CategoryIconView(systemName: icon, color: color, size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text(displayTitle(rule, lookup: lookup))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(subtitle(rule, next: next))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer(minLength: Theme.Spacing.s)
                AmountText(
                    cents: rule.kind == .transfer ? rule.amountCents : rule.amountCents * rule.kind.sign,
                    style: rule.kind == .transfer ? .plain : .signed,
                    font: .subheadline.weight(.semibold)
                )
                .opacity(rule.isActive ? 1 : 0.5)
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button {
                pendingDeletion = rule
            } label: {
                Label("Elimina", systemImage: "trash")
            }
            .tint(.red)
            Button {
                setActive(rule, !rule.isActive)
            } label: {
                Label(rule.isActive ? "Pausa" : "Riprendi", systemImage: rule.isActive ? "pause.fill" : "play.fill")
            }
            .tint(rule.isActive ? Theme.warning : Theme.income)
        }
    }

    private func displayTitle(_ rule: RecurringRule, lookup: CategoryLookup) -> String {
        if !rule.title.isEmpty { return rule.title }
        return rule.kind == .transfer ? "Trasferimento" : lookup.name(for: rule.categoryID)
    }

    private func subtitle(_ rule: RecurringRule, next: Date?) -> String {
        let accountName = accounts.first { $0.id == rule.accountID }?.name ?? "Conto eliminato"
        var parts: [String] = []
        if rule.kind == .transfer {
            let destination = accounts.first { $0.id == rule.toAccountID }?.name ?? "conto eliminato"
            parts.append("\(accountName) → \(destination)")
        } else {
            parts.append(accountName)
        }
        parts.append("ogni mese il giorno \(rule.dayOfMonth)")
        if !rule.isActive {
            parts.append("in pausa")
        } else if let next {
            parts.append("prossimo \(next.pocketShortDay)")
        } else {
            parts.append("terminato")
        }
        return parts.joined(separator: " · ")
    }

    private func setActive(_ rule: RecurringRule, _ active: Bool) {
        do {
            try RecurringRuleService.setActive(rule, active, in: context)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func delete(_ rule: RecurringRule) {
        do {
            try RecurringRuleService.delete(rule, in: context)
        } catch {
            errorMessage = error.localizedDescription
        }
        pendingDeletion = nil
    }
}

struct RecurringEditorTarget: Identifiable {
    let id = UUID()
    let rule: RecurringRule?
}

#Preview("Movimenti ricorrenti") {
    NavigationStack {
        RecurringRulesView()
    }
    .pocketPreview()
}
