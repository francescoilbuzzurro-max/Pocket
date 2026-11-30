import Foundation
import SwiftData

/// Dati di un'entrata o di un'uscita da creare o modificare.
struct MovementDraft: Equatable {
    var kind: MovementKind
    var amountCents: Int
    var accountID: UUID?
    var categoryID: UUID?
    var date: Date
    var title: String = ""
    var notes: String = ""
}

/// Dati di un trasferimento tra due conti.
struct TransferDraft: Equatable {
    var fromAccountID: UUID?
    var toAccountID: UUID?
    var amountCents: Int
    var date: Date
    var title: String = ""
    var notes: String = ""
}

/// Registrazione, modifica ed eliminazione dei movimenti.
///
/// Ogni operazione salva immediatamente: saldi, statistiche, grafici e budget non
/// vengono memorizzati ma ricalcolati sempre dai movimenti, quindi si aggiornano
/// automaticamente e restano coerenti anche dopo modifiche ed eliminazioni.
@MainActor
enum MovementService {

    // MARK: Entrate e uscite

    @discardableResult
    static func create(_ draft: MovementDraft, in context: ModelContext) throws -> Movement {
        try validate(draft)
        let movement = Movement(
            kind: draft.kind,
            amountCents: draft.amountCents,
            accountID: draft.accountID,
            categoryID: draft.categoryID,
            date: draft.date,
            title: draft.title.trimmed,
            notes: draft.notes.trimmed
        )
        context.insert(movement)
        try context.save()
        return movement
    }

    static func update(_ movement: Movement, with draft: MovementDraft, in context: ModelContext) throws {
        guard !movement.kind.isTransfer else {
            preconditionFailure("Usa updateTransfer per modificare un trasferimento")
        }
        try validate(draft)
        movement.kind = draft.kind
        movement.amountCents = draft.amountCents
        movement.accountID = draft.accountID
        movement.categoryID = draft.categoryID
        movement.date = draft.date
        movement.title = draft.title.trimmed
        movement.notes = draft.notes.trimmed
        movement.updatedAt = Date()
        try context.save()
    }

    // MARK: Trasferimenti

    /// Crea le due operazioni collegate di un trasferimento.
    @discardableResult
    static func createTransfer(_ draft: TransferDraft, in context: ModelContext) throws -> (outgoing: Movement, incoming: Movement) {
        try validate(draft)
        let groupID = UUID()
        let now = Date()
        let outgoing = Movement(
            kind: .transferOut,
            amountCents: draft.amountCents,
            accountID: draft.fromAccountID,
            categoryID: nil,
            date: draft.date,
            title: draft.title.trimmed,
            notes: draft.notes.trimmed,
            transferGroupID: groupID,
            createdAt: now
        )
        let incoming = Movement(
            kind: .transferIn,
            amountCents: draft.amountCents,
            accountID: draft.toAccountID,
            categoryID: nil,
            date: draft.date,
            title: draft.title.trimmed,
            notes: draft.notes.trimmed,
            transferGroupID: groupID,
            createdAt: now
        )
        context.insert(outgoing)
        context.insert(incoming)
        try context.save()
        return (outgoing, incoming)
    }

    /// Aggiorna ENTRAMBE le operazioni di un trasferimento.
    static func updateTransfer(groupID: UUID, with draft: TransferDraft, in context: ModelContext) throws {
        try validate(draft)
        let transferLegs = try self.legs(ofTransfer: groupID, in: context)
        guard !transferLegs.isEmpty else { throw PocketError.notFound }
        let now = Date()
        for leg in transferLegs {
            leg.amountCents = draft.amountCents
            leg.date = draft.date
            leg.title = draft.title.trimmed
            leg.notes = draft.notes.trimmed
            leg.accountID = leg.kind == .transferOut ? draft.fromAccountID : draft.toAccountID
            leg.updatedAt = now
        }
        try context.save()
    }

    /// Modifica una singola operazione di trasferimento il cui conto collegato è stato eliminato.
    static func updateOrphanTransferLeg(_ leg: Movement, amountCents: Int, date: Date, title: String, notes: String, in context: ModelContext) throws {
        guard amountCents > 0, amountCents <= Money.maxCents else { throw PocketError.invalidAmount }
        leg.amountCents = amountCents
        leg.date = date
        leg.title = title.trimmed
        leg.notes = notes.trimmed
        leg.updatedAt = Date()
        try context.save()
    }

    /// Le operazioni (normalmente due) di un trasferimento.
    static func legs(ofTransfer groupID: UUID, in context: ModelContext) throws -> [Movement] {
        let target: UUID? = groupID
        let descriptor = FetchDescriptor<Movement>(predicate: #Predicate<Movement> { $0.transferGroupID == target })
        return try context.fetch(descriptor)
    }

    /// L'operazione collegata a una gamba di trasferimento (nil se il conto collegato è stato eliminato).
    static func counterpart(of movement: Movement, in context: ModelContext) -> Movement? {
        guard let groupID = movement.transferGroupID,
              let allLegs = try? self.legs(ofTransfer: groupID, in: context) else { return nil }
        return allLegs.first { $0.id != movement.id }
    }

    /// Ricostruisce i conti di origine e destinazione di un trasferimento.
    static func transferAccounts(of movement: Movement, in context: ModelContext) -> (from: UUID?, to: UUID?) {
        let other = counterpart(of: movement, in: context)
        switch movement.kind {
        case .transferOut: return (movement.accountID, other?.accountID)
        case .transferIn: return (other?.accountID, movement.accountID)
        default: return (nil, nil)
        }
    }

    // MARK: Eliminazione

    /// Elimina un movimento. Per i trasferimenti elimina entrambe le operazioni collegate.
    static func delete(_ movement: Movement, in context: ModelContext) throws {
        if let groupID = movement.transferGroupID {
            let transferLegs = try self.legs(ofTransfer: groupID, in: context)
            for leg in transferLegs { context.delete(leg) }
            if !transferLegs.contains(where: { $0.id == movement.id }) { context.delete(movement) }
        } else {
            context.delete(movement)
        }
        try context.save()
    }

    // MARK: Validazione

    static func validate(_ draft: MovementDraft) throws {
        guard draft.kind == .income || draft.kind == .expense else {
            preconditionFailure("MovementDraft accetta solo entrate e uscite")
        }
        guard draft.amountCents > 0, draft.amountCents <= Money.maxCents else { throw PocketError.invalidAmount }
        guard draft.accountID != nil else { throw PocketError.missingAccount }
        guard draft.categoryID != nil else { throw PocketError.missingCategory }
    }

    static func validate(_ draft: TransferDraft) throws {
        guard draft.amountCents > 0, draft.amountCents <= Money.maxCents else { throw PocketError.invalidAmount }
        guard let from = draft.fromAccountID, let to = draft.toAccountID else { throw PocketError.missingAccount }
        guard from != to else { throw PocketError.sameAccount }
    }
}
