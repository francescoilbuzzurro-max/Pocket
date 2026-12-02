import Foundation
import SwiftData
import os

/// Operazioni di manutenzione dell'archivio: categorie predefinite e duplicati.
@MainActor
enum DataMaintenance {
    private static let logger = Logger(subsystem: "Pocket", category: "DataMaintenance")

    /// Da eseguire all'apertura dell'archivio, al ritorno in primo piano
    /// e dopo ogni importazione da iCloud.
    static func prepare(_ context: ModelContext) {
        do {
            try ensureDefaultCategories(in: context)
            try removeDuplicateCategories(in: context)
            try removeDuplicateAutomaticMovements(in: context)
        } catch {
            logger.error("Manutenzione dell'archivio non riuscita: \(error.localizedDescription)")
        }
    }

    /// Crea le categorie predefinite mancanti (non sovrascrive quelle personalizzate dall'utente).
    static func ensureDefaultCategories(in context: ModelContext) throws {
        let existing = try context.fetch(FetchDescriptor<MovementCategory>())
        let existingIDs = Set<UUID>(existing.map { $0.id })
        var inserted = false
        for definition in DefaultCategories.all where !existingIDs.contains(definition.id) {
            context.insert(MovementCategory(definition: definition))
            inserted = true
        }
        if inserted { try context.save() }
    }

    /// Unisce le categorie duplicate con lo stesso identificatore, conservando la più vecchia
    /// (cioè quella eventualmente già personalizzata dall'utente su un altro dispositivo).
    /// I movimenti fanno riferimento all'identificatore, quindi nessun collegamento va perso.
    @discardableResult
    static func removeDuplicateCategories(in context: ModelContext) throws -> Int {
        let all = try context.fetch(FetchDescriptor<MovementCategory>())
        let groups = Dictionary(grouping: all) { (category: MovementCategory) -> UUID in category.id }
        var removed = 0
        for (_, group) in groups where group.count > 1 {
            let ordered = group.sorted { $0.createdAt < $1.createdAt }
            for duplicate in ordered.dropFirst() {
                context.delete(duplicate)
                removed += 1
            }
        }
        if removed > 0 {
            try context.save()
            logger.info("Rimosse \(removed) categorie duplicate")
        }
        return removed
    }

    /// I movimenti automatici hanno identificatori deterministici: se due dispositivi
    /// registrano la stessa scadenza prima di sincronizzarsi, il doppione viene eliminato.
    @discardableResult
    static func removeDuplicateAutomaticMovements(in context: ModelContext) throws -> Int {
        let automatic = try context.fetch(FetchDescriptor<Movement>(predicate: #Predicate<Movement> { $0.autoSourceRaw != "" }))
        let groups = Dictionary(grouping: automatic) { (movement: Movement) -> UUID in movement.id }
        var removed = 0
        for (_, group) in groups where group.count > 1 {
            let ordered = group.sorted { $0.createdAt < $1.createdAt }
            for duplicate in ordered.dropFirst() {
                context.delete(duplicate)
                removed += 1
            }
        }
        if removed > 0 {
            try context.save()
            logger.info("Rimossi \(removed) movimenti automatici doppi")
        }
        return removed
    }

    /// Cancella tutto il contenuto dell'archivio. Usato SOLO per l'archivio dimostrativo.
    static func deleteAllData(in context: ModelContext) throws {
        try context.delete(model: Movement.self)
        try context.delete(model: Budget.self)
        try context.delete(model: RecurringRule.self)
        try context.delete(model: Account.self)
        try context.delete(model: MovementCategory.self)
        try context.save()
    }
}
