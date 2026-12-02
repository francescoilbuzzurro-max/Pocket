import SwiftUI
import SwiftData

/// Gestione delle categorie, organizzate separatamente per uscite ed entrate.
struct CategoriesView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: MovementCategory.standardSort) private var categories: [MovementCategory]

    @State private var kind: CategoryKind = .expense
    @State private var editorMode: CategoryEditorView.Mode?
    @State private var pendingDeletion: MovementCategory?
    @State private var usage: (movements: Int, budgets: Int) = (0, 0)
    @State private var errorMessage: String?

    var body: some View {
        let visible = categories.filter { $0.kind == kind }

        List {
            Section {
                Picker("Tipo", selection: $kind) {
                    ForEach(CategoryKind.allCases) { kind in
                        Text(kind.displayName).tag(kind)
                    }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            Section {
                ForEach(visible) { category in
                    Button {
                        editorMode = .edit(category)
                    } label: {
                        HStack(spacing: Theme.Spacing.m) {
                            CategoryIconView(systemName: category.iconName, color: Color(hex: category.colorHex), size: 34)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(category.name)
                                    .foregroundStyle(.primary)
                                if category.kind == .expense {
                                    Text(category.spendingGroup.title)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            if category.isDefault {
                                Image(systemName: "lock.fill")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                                    .accessibilityLabel("Categoria predefinita")
                            }
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        if !category.isDefault {
                            Button {
                                usage = CategoryService.usage(of: category, in: context)
                                pendingDeletion = category
                            } label: {
                                Label("Elimina", systemImage: "trash")
                            }
                            .tint(.red)
                        }
                    }
                }
            } footer: {
                Text(kind == .expense
                     ? "Le categorie predefinite (con il lucchetto) si possono personalizzare ma non eliminare. Sotto il nome vedi se contano come bisogni o desideri nella regola 50/30/20: tocca una categoria per cambiarlo."
                     : "Le categorie predefinite (con il lucchetto) si possono personalizzare ma non eliminare. Le nuove categorie compaiono subito nella registrazione, nei filtri, nei grafici e nei budget.")
            }
        }
        .navigationTitle("Categorie")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    editorMode = .create(kind)
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Nuova categoria")
            }
        }
        .sheet(item: $editorMode) { mode in
            CategoryEditorView(mode: mode)
                .pocketAppearance()
        }
        .confirmationDialog(
            "Eliminare «\(pendingDeletion?.name ?? "")»?",
            isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } }),
            titleVisibility: .visible,
            presenting: pendingDeletion
        ) { category in
            Button("Elimina categoria", role: .destructive) { delete(category) }
        } message: { category in
            Text("\(usage.movements) movimenti verranno spostati in «\(category.kind == .expense ? "Altro" : "Altre entrate")» e \(usage.budgets) budget collegati verranno eliminati.")
        }
        .alert("Operazione non riuscita", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func delete(_ category: MovementCategory) {
        do {
            try CategoryService.delete(category, in: context)
        } catch {
            errorMessage = error.localizedDescription
        }
        pendingDeletion = nil
    }
}

#Preview("Categorie") {
    NavigationStack {
        CategoriesView()
    }
    .pocketPreview()
}
