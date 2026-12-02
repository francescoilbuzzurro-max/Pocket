import SwiftUI
import SwiftData

/// Scheda "Conti": elenco dei conti indipendenti, selezione del conto attivo,
/// trasferimenti e accesso a categorie, budget e impostazioni.
///
/// I saldi NON vengono sommati: ogni conto mostra solo i propri dati.
struct AccountsView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context
    @Query(sort: Account.standardSort) private var accounts: [Account]
    @Query private var movements: [Movement]

    @State private var editorTarget: AccountEditorTarget?
    @State private var pendingDeletion: Account?
    @State private var deletionImpact: (movements: Int, budgets: Int) = (0, 0)
    @State private var errorMessage: String?

    var body: some View {
        let grouped = Dictionary(grouping: movements) { movement in movement.accountID }
        let selected = appState.resolvedAccount(from: accounts)

        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.Spacing.m) {
                    Text("Ogni conto è indipendente: tocca un conto per visualizzarne i dati in tutta l'app.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, Theme.Spacing.xs)

                    ForEach(accounts) { account in
                        let accountMovements = grouped[account.id as UUID?] ?? []
                        AccountCard(
                            account: account,
                            balanceCents: FinanceEngine.balance(initialCents: account.initialBalanceCents, movements: accountMovements),
                            monthSummary: FinanceEngine.summary(movements: accountMovements, month: appState.selectedMonth),
                            month: appState.selectedMonth,
                            isSelected: account.id == selected?.id,
                            onEdit: { editorTarget = AccountEditorTarget(account: account) },
                            onDelete: { requestDeletion(of: account) }
                        )
                        .onTapGesture {
                            withAnimation(.snappy) { appState.selectAccount(account.id) }
                        }
                        .accessibilityAddTraits(.isButton)
                    }

                    HStack(spacing: Theme.Spacing.m) {
                        ActionTile(title: "Nuovo conto o prestito", systemImage: "plus.circle.fill", tint: Theme.accent) {
                            editorTarget = AccountEditorTarget(account: nil)
                        }
                        ActionTile(title: "Trasferimento", systemImage: "arrow.left.arrow.right.circle.fill", tint: Theme.transfer) {
                            appState.presentComposer(.transfer)
                        }
                    }
                    .padding(.top, Theme.Spacing.xs)

                    PocketCard(padding: 0) {
                        VStack(spacing: 0) {
                            if let selected {
                                NavigationLink {
                                    BudgetsScreen(account: selected)
                                } label: {
                                    ManagementRow(title: "Budget", subtitle: "Limiti di spesa di «\(selected.name)»", systemImage: "target", tint: Theme.warning)
                                }
                                Divider().padding(.leading, 60)
                            }
                            NavigationLink {
                                RecurringRulesView()
                            } label: {
                                ManagementRow(title: "Movimenti ricorrenti", subtitle: "Spese fisse, abbonamenti, stipendio", systemImage: "arrow.triangle.2.circlepath", tint: Theme.income)
                            }
                            Divider().padding(.leading, 60)
                            NavigationLink {
                                CategoriesView()
                            } label: {
                                ManagementRow(title: "Categorie", subtitle: "Predefinite, personalizzate e regola 50/30/20", systemImage: "square.grid.2x2.fill", tint: Theme.accent)
                            }
                            Divider().padding(.leading, 60)
                            NavigationLink {
                                SettingsView()
                            } label: {
                                ManagementRow(title: "Impostazioni", subtitle: "Tema, iCloud, backup e modalità demo", systemImage: "gearshape.fill", tint: Theme.transfer)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .padding(.top, Theme.Spacing.s)
                }
                .padding(.horizontal, Theme.Spacing.l)
                .padding(.bottom, Theme.Spacing.xl)
            }
            .background(Theme.background)
            .navigationTitle("Conti")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        editorTarget = AccountEditorTarget(account: nil)
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Nuovo conto")
                }
            }
            .sheet(item: $editorTarget) { target in
                AccountEditorView(account: target.account)
                    .pocketAppearance()
            }
            .confirmationDialog(
                "Eliminare «\(pendingDeletion?.name ?? "")»?",
                isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } }),
                titleVisibility: .visible,
                presenting: pendingDeletion
            ) { account in
                Button("Elimina conto", role: .destructive) { delete(account) }
            } message: { _ in
                Text("Verranno eliminati definitivamente \(deletionImpact.movements) movimenti e \(deletionImpact.budgets) budget di questo conto. I trasferimenti già registrati negli altri conti resteranno invariati. L'operazione non può essere annullata.")
            }
            .alert("Operazione non riuscita", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func requestDeletion(of account: Account) {
        deletionImpact = AccountService.deletionImpact(of: account, in: context)
        pendingDeletion = account
    }

    private func delete(_ account: Account) {
        do {
            try AccountService.delete(account, in: context)
        } catch {
            errorMessage = error.localizedDescription
        }
        pendingDeletion = nil
    }
}

/// Identifica il conto da modificare (nil = nuovo conto).
struct AccountEditorTarget: Identifiable {
    let id = UUID()
    let account: Account?
}

/// Pulsante grande a riquadro.
struct ActionTile: View {
    let title: String
    let systemImage: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                Image(systemName: systemImage)
                    .font(.title2)
                    .foregroundStyle(tint)
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Theme.Spacing.l)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous))
        }
        .buttonStyle(.pressable)
    }
}

/// Riga di navigazione nella sezione di gestione.
struct ManagementRow: View {
    let title: String
    let subtitle: String
    let systemImage: String
    let tint: Color

    var body: some View {
        HStack(spacing: Theme.Spacing.m) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(tint, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, Theme.Spacing.l)
        .padding(.vertical, Theme.Spacing.m)
        .contentShape(Rectangle())
    }
}

#Preview("Conti") {
    AccountsView()
        .pocketPreview()
}
