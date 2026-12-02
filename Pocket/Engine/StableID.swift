import Foundation
import CryptoKit

/// Identificatori deterministici per i movimenti generati automaticamente.
///
/// Lo stesso movimento (es. "affitto di gennaio 2027") ha sempre lo stesso
/// identificatore: se due iPhone lo generano prima di sincronizzarsi con iCloud,
/// il doppione viene riconosciuto ed eliminato (vedi `DataMaintenance`).
enum StableID {
    static func make(_ base: UUID, _ parts: String...) -> UUID {
        let text = ([base.uuidString] + parts).joined(separator: "|")
        let digest = SHA256.hash(data: Data(text.utf8))
        var bytes = Array(digest.prefix(16))
        bytes[6] = (bytes[6] & 0x0F) | 0x50 // versione 5 (basata su nome)
        bytes[8] = (bytes[8] & 0x3F) | 0x80 // variante RFC 4122
        return UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
                           bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]))
    }
}
