import SwiftUI
import SwiftData

/// Budget mensili del conto: avanzamento, avvisi, creazione e modifica.
struct BudgetsScreen: View {
    let account: Account

    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var appState
    @Query private var budgets: [Budget]
    @Query private var movements: [Movement]
    @Query(sort: MovementCategory.standardSort) private var categories: [MovementCategory]

    @State private var editorTarget: BudgetEditorTarget?
    @State private var pendingDeletion: Budget?
    @State private var errorMessage: String?

    init(account: Account) {
        self.account = account
        let accountID: UUID? = account.id
        _budgets = Query(filter: #Predicate<Budget> { $0.accountID == accountID })
        _movements = Query(filter: #Predicate<Movement> { $0.accountID == accountID })
    }

    var body: some View {
        @Bindable var appState = appState
        let month = appState.selectedMonth
        let lookup = CategoryLookup(categories)
        let items = BudgetItem.items(budgets: budgets, movements: movements, categories: lookup, month: month)
        let categoryItems = items.filter { !$0.isOverall }
        let totalLimit = categoryItems.reduce(0) { $0 + $1.status.limitCents }
        let totalSpent = categoryItems.reduce(0) { $0 + $1.status.spentCents }

        List {
            Section {
                MonthNavigator(month: $appState.selectedMonth)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            }

            if !categoryItems.isEmpty {
                Section {
                    HStack(spacing: Theme.Spacing.s) {
                        StatTile(title: "Budget per categoria", value: Money.format(totalLimit, fractionDigits: 0), systemImage: "target")
                        StatTile(title: "Speso", value: Money.format(totalSpent, fractionDigits: 0), tint: totalSpent > totalLimit ? Theme.expense : .primary, systemImage: "cart.fill")
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
            }

            Section {
                if items.isEmpty {
                    ContentUnavailableView {
                        Label("Nessun budget", systemImage: "target")
                    } description: {
                        Text("Imposta un limite mensile per una categoria o per tutte le spese di «\(account.name)».")
                    } actions: {
                        Button("Crea budget") { editorTarget = BudgetEditorTarget(budget: nil) }
                            .buttonStyle(.borderedProminent)
                    }
                    .listRowBackground(Color.clear)
                }
                ForEach(items) { item in
                    Button {
                        editorTarget = BudgetEditorTarget(budget: item.budget)
                    } label: {
                        BudgetProgressRow(item: item)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button {
                            pendingDeletion = item.budget
                        } label: {
                            Label("Elimina", systemImage: "trash")
                        }
                        .tint(.red)
                    }
                }
            } header: {
                Text("Budget di \(month.title())")
            } footer: {
                Text("All'80% del limite compare un avviso; quando il limite viene superato il budget diventa rosso. I budget ricorrenti ripartono da zero all'inizio di ogni mese.")
            }
        }
        .navigationTitle("Budget")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                VStack(spacing: 0) {
                    Text("Budget").font(.headline)
                    Text(account.name).font(.caption).foregroundStyle(.secondary)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    editorTarget = BudgetEditorTarget(budget: nil)
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Nuovo budget")
            }
        }
        .sheet(item: $editorTarget) { target in
            BudgetEditorView(account: account, budget: target.budget, month: month)
                .pocketAppearance()
        }
        .confirmationDialog(
            "Eliminare il budget?",
            isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } }),
            titleVisibility: .visible,
            presenting: pendingDeletion
        ) { budget in
            if budget.repeatsMonthly && budget.startMonthRaw < month.rawValue {
                Button("Interrompi da \(month.title())", role: .destructive) {
                    perform { try BudgetService.stop(budget, from: month, in: context) }
                }
            }
            Button("Elimina anche lo storico", role: .destructive) {
                perform { try BudgetService.deleteEntirely(budget, in: context) }
            }
        } message: { budget in
            if budget.repeatsMonthly && budget.startMonthRaw < month.rawValue {
                Text("Interrompendolo, i mesi precedenti continueranno a mostrare il budget.")
            } else {
                Text("L'operazione non può essere annullata.")
            }
        }
        .alert("Operazione non riuscita", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func perform(_ action: () throws -> Void) {
        do {
            try action()
        } catch {
            errorMessage = error.localizedDescription
        }
        pendingDeletion = nil
    }
}

struct BudgetEditorTarget: Identifiable {
    let id = UUID()
    let budget: Budget?
}

#Preview("Budget") {
    NavigationStack {
        BudgetsScreen(account: PreviewSupport.sampleAccount())
    }
    .pocketPreview()
}
