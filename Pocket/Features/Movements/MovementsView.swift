import SwiftUI
import SwiftData

/// Scheda "Movimenti": storico completo del conto selezionato.
struct MovementsView: View {
    @Environment(AppState.self) private var appState
    @Query(sort: Account.standardSort) private var accounts: [Account]

    var body: some View {
        NavigationStack {
            if let account = appState.resolvedAccount(from: accounts) {
                MovementsScreen(account: account, isRoot: true)
                    .id(account.id)
            } else {
                ContentUnavailableView("Nessun conto", systemImage: "creditcard")
            }
        }
    }
}

/// Elenco dei movimenti raggruppati per giorno, con ricerca e filtri.
struct MovementsScreen: View {
    let account: Account
    let title: String
    let isRoot: Bool

    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var appState
    @Query private var movements: [Movement]
    @Query private var transferLegs: [Movement]
    @Query(sort: MovementCategory.standardSort) private var categories: [MovementCategory]
    @Query(sort: Account.standardSort) private var accounts: [Account]

    @State private var filter: MovementFilter
    @State private var searchText = ""
    @State private var showsFilters = false
    @State private var editing: Movement?
    @State private var pendingDeletion: Movement?
    @State private var errorMessage: String?

    init(account: Account, title: String = "Movimenti", initialFilter: MovementFilter = MovementFilter(), isRoot: Bool = false) {
        self.account = account
        self.title = title
        self.isRoot = isRoot
        _filter = State(initialValue: initialFilter)
        let accountID: UUID? = account.id
        _movements = Query(
            filter: #Predicate<Movement> { $0.accountID == accountID },
            sort: [SortDescriptor(\Movement.date, order: .reverse), SortDescriptor(\Movement.createdAt, order: .reverse)]
        )
        _transferLegs = Query(filter: #Predicate<Movement> { $0.transferGroupID != nil })
    }

    var body: some View {
        let movementContext = MovementContext(categories: categories, accounts: accounts, transferLegs: transferLegs)
        let filtered = movements.filter { filter.matches($0, searchText: searchText) }
        let sections = DaySection.make(from: filtered)

        List {
            if filter.isActive {
                Section {
                    activeFilterSummary(count: filtered.count)
                }
            }

            if sections.isEmpty {
                Section {
                    emptyState
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                }
            }

            ForEach(sections) { section in
                Section {
                    ForEach(section.movements) { movement in
                        NavigationLink {
                            MovementDetailView(movement: movement)
                        } label: {
                            MovementRow(model: movementContext.row(for: movement), showsDate: false)
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button {
                                pendingDeletion = movement
                            } label: {
                                Label("Elimina", systemImage: "trash")
                            }
                            .tint(.red)

                            Button {
                                editing = movement
                            } label: {
                                Label("Modifica", systemImage: "pencil")
                            }
                            .tint(Theme.accent)
                        }
                    }
                } header: {
                    HStack {
                        Text(section.day.pocketDayHeader)
                        Spacer()
                        if section.netCents != 0 {
                            Text(Money.format(section.netCents, signed: true))
                                .monospacedDigit()
                        }
                    }
                    .font(.footnote.weight(.semibold))
                    .textCase(nil)
                }
            }
        }
        .listStyle(.insetGrouped)
        .searchable(text: $searchText, prompt: "Cerca nelle descrizioni e nelle note")
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(isRoot ? .large : .inline)
        .toolbar {
            if isRoot {
                ToolbarItem(placement: .topBarLeading) {
                    AccountSwitcherMenu(accounts: accounts, selected: account)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showsFilters = true
                } label: {
                    Image(systemName: filter.isActive ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                }
                .accessibilityLabel(filter.isActive ? "Filtri attivi: \(filter.activeCount)" : "Filtri")
            }
        }
        .sheet(isPresented: $showsFilters) {
            MovementFilterSheet(filter: $filter, categories: categories)
                .pocketAppearance()
        }
        .sheet(item: $editing) { movement in
            MovementEditorView(mode: .edit(movement))
                .pocketAppearance()
        }
        .confirmationDialog(
            pendingDeletion?.kind.isTransfer == true ? "Eliminare il trasferimento?" : "Eliminare il movimento?",
            isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } }),
            titleVisibility: .visible,
            presenting: pendingDeletion
        ) { movement in
            Button("Elimina", role: .destructive) { delete(movement) }
        } message: { movement in
            Text(movement.kind.isTransfer
                 ? "Verranno eliminate entrambe le operazioni collegate e i saldi dei due conti verranno ricalcolati."
                 : "Il saldo e le statistiche verranno ricalcolati. L'operazione non può essere annullata.")
        }
        .alert("Operazione non riuscita", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        if !searchText.trimmed.isEmpty {
            ContentUnavailableView.search(text: searchText)
        } else if filter.isActive {
            ContentUnavailableView("Nessun risultato", systemImage: "line.3.horizontal.decrease.circle", description: Text("Nessun movimento corrisponde ai filtri selezionati."))
        } else {
            ContentUnavailableView {
                Label("Nessun movimento", systemImage: "tray")
            } description: {
                Text("Registra la prima entrata o uscita di «\(account.name)».")
            } actions: {
                Button("Nuovo movimento") { appState.presentComposer(.expense) }
                    .buttonStyle(.borderedProminent)
            }
        }
    }

    private func activeFilterSummary(count: Int) -> some View {
        HStack {
            Label("\(count) movimenti · \(filter.activeCount) filtri attivi", systemImage: "line.3.horizontal.decrease.circle.fill")
                .font(.subheadline)
                .foregroundStyle(Theme.accent)
            Spacer()
            Button("Azzera") {
                withAnimation(.snappy) { filter = MovementFilter() }
            }
            .font(.subheadline.weight(.semibold))
            .buttonStyle(.borderless)
        }
    }

    private func delete(_ movement: Movement) {
        do {
            try MovementService.delete(movement, in: context)
        } catch {
            errorMessage = error.localizedDescription
        }
        pendingDeletion = nil
    }
}

#Preview("Movimenti") {
    MovementsView()
        .pocketPreview()
}
