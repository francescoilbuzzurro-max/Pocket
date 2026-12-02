import SwiftUI
import SwiftData

/// Dettaglio di un movimento, con modifica ed eliminazione.
struct MovementDetailView: View {
    let movement: Movement

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: MovementCategory.standardSort) private var categories: [MovementCategory]
    @Query(sort: Account.standardSort) private var accounts: [Account]

    @State private var showsEditor = false
    @State private var confirmsDeletion = false
    @State private var errorMessage: String?

    var body: some View {
        // Dopo l'eliminazione il modello non è più valido: non va più letto.
        if movement.modelContext == nil || movement.isDeleted {
            Color.clear
                .onAppear { dismiss() }
        } else {
            content
        }
    }

    private var content: some View {
        let lookup = CategoryLookup(categories)
        let kind = movement.kind
        let isTransfer = kind.isTransfer
        let category = lookup[movement.categoryID]
        let accountName = accounts.first { $0.id == movement.accountID }?.name ?? "Conto eliminato"
        let counterpartID = isTransfer ? MovementService.counterpart(of: movement, in: context)?.accountID : nil
        let counterpartName = counterpartID.flatMap { id in accounts.first { $0.id == id }?.name } ?? "Conto eliminato"
        let iconName = isTransfer ? "arrow.left.arrow.right" : (category?.iconName ?? "questionmark.circle.fill")
        let color = isTransfer ? Theme.transfer : Color(hex: category?.colorHex ?? "#94A3B8")
        let headline = movement.title.isEmpty ? (isTransfer ? "Trasferimento" : (category?.name ?? "Movimento")) : movement.title

        return List {
            Section {
                VStack(spacing: Theme.Spacing.m) {
                    CategoryIconView(systemName: iconName, color: color, size: 68)
                    Text(headline)
                        .font(.title3.weight(.semibold))
                        .multilineTextAlignment(.center)
                    AmountText(cents: movement.amountCents, style: .kind(kind), font: .system(size: 36, weight: .bold, design: .rounded))
                    Text(kind.displayName)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.color(for: kind))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Theme.color(for: kind).opacity(0.12), in: Capsule())
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, Theme.Spacing.s)
                .listRowBackground(Color.clear)
            }

            Section {
                if isTransfer {
                    LabeledContent(kind == .transferOut ? "Da" : "A", value: accountName)
                    LabeledContent(kind == .transferOut ? "Verso" : "Proveniente da", value: counterpartName)
                } else {
                    LabeledContent("Categoria") {
                        Label(category?.name ?? "Senza categoria", systemImage: iconName)
                            .foregroundStyle(color)
                    }
                    LabeledContent("Conto", value: accountName)
                }
                LabeledContent("Data", value: movement.date.pocketLongDate)
            }

            if !movement.notes.isEmpty {
                Section("Note") {
                    Text(movement.notes)
                        .textSelection(.enabled)
                }
            }

            Section {
                if let label = movement.autoSource.label {
                    Label(label, systemImage: "gearshape.2.fill")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else if movement.recurringRuleID != nil {
                    Label("Movimento ricorrente", systemImage: "arrow.triangle.2.circlepath")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                LabeledContent("Registrato", value: movement.createdAt.pocketDateTime)
                if movement.updatedAt.timeIntervalSince(movement.createdAt) > 1 {
                    LabeledContent("Ultima modifica", value: movement.updatedAt.pocketDateTime)
                }
            } footer: {
                if isTransfer {
                    Text("I trasferimenti spostano denaro tra i tuoi conti: modificano i saldi ma non sono conteggiati come entrate o uscite.")
                }
            }

            Section {
                Button {
                    showsEditor = true
                } label: {
                    Label("Modifica", systemImage: "pencil")
                }
                Button(role: .destructive) {
                    confirmsDeletion = true
                } label: {
                    Label(isTransfer ? "Elimina trasferimento" : "Elimina movimento", systemImage: "trash")
                }
            }
        }
        .navigationTitle("Dettaglio")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Modifica") { showsEditor = true }
            }
        }
        .sheet(isPresented: $showsEditor) {
            MovementEditorView(mode: .edit(movement))
                .pocketAppearance()
        }
        .confirmationDialog(isTransfer ? "Eliminare il trasferimento?" : "Eliminare il movimento?", isPresented: $confirmsDeletion, titleVisibility: .visible) {
            Button("Elimina", role: .destructive) { deleteMovement() }
        } message: {
            Text(isTransfer ? "Verranno eliminate entrambe le operazioni collegate." : "L'operazione non può essere annullata.")
        }
        .alert("Operazione non riuscita", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func deleteMovement() {
        do {
            try MovementService.delete(movement, in: context)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

#Preview("Dettaglio movimento") {
    NavigationStack {
        MovementDetailView(movement: PreviewSupport.sampleMovement())
    }
    .pocketPreview()
}
