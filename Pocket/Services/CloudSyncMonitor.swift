import Foundation
import CoreData
import CloudKit
import Observation

/// Osserva lo stato della sincronizzazione iCloud.
///
/// SwiftData sincronizza tramite `NSPersistentCloudKitContainer`, che pubblica una
/// notifica a ogni importazione/esportazione: da qui ricaviamo l'ultima sincronizzazione
/// riuscita e gli eventuali errori, mostrati nelle Impostazioni.
///
/// Lo stato dell'account iCloud viene letto solo se nell'Info.plist è indicato
/// l'identificatore del contenitore (`PocketCloudKitContainer`): interrogare CloudKit
/// senza la capacità iCloud farebbe chiudere l'app.
@MainActor
@Observable
final class CloudSyncMonitor {
    enum AccountState: Equatable {
        case unknown
        case available
        case noAccount
        case restricted
        case temporarilyUnavailable
        case notConfigured
        case error(String)
    }

    private(set) var accountState: AccountState = .unknown
    private(set) var lastSyncDate: Date?
    private(set) var lastErrorMessage: String?
    private(set) var isSyncing = false
    let containerIdentifier: String?

    /// Chiamato al termine di ogni importazione da iCloud (per unire eventuali duplicati).
    @ObservationIgnored var onImportFinished: (() -> Void)?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    init(bundle: Bundle = .main) {
        let raw = (bundle.object(forInfoDictionaryKey: "PocketCloudKitContainer") as? String)?.trimmed ?? ""
        containerIdentifier = (raw.isEmpty || raw.contains("$(")) ? nil : raw
        startObserving()
    }

    func refreshAccountStatus() async {
        guard let containerIdentifier else {
            accountState = .notConfigured
            return
        }
        do {
            let status = try await CKContainer(identifier: containerIdentifier).accountStatus()
            switch status {
            case .available: accountState = .available
            case .noAccount: accountState = .noAccount
            case .restricted: accountState = .restricted
            case .temporarilyUnavailable: accountState = .temporarilyUnavailable
            case .couldNotDetermine: accountState = .unknown
            @unknown default: accountState = .unknown
            }
        } catch {
            accountState = .error(error.localizedDescription)
        }
    }

    private func startObserving() {
        let center = NotificationCenter.default
        let eventObserver = center.addObserver(
            forName: NSPersistentCloudKitContainer.eventChangedNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let event = notification.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey] as? NSPersistentCloudKitContainer.Event else { return }
            let finished = event.endDate != nil
            let succeeded = event.succeeded
            let endDate = event.endDate
            let isImport = event.type == .import
            let message = event.error.map(Self.describe)
            MainActor.assumeIsolated {
                self?.handleEvent(finished: finished, succeeded: succeeded, endDate: endDate, isImport: isImport, errorMessage: message)
            }
        }
        let accountObserver = center.addObserver(forName: .CKAccountChanged, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in await self?.refreshAccountStatus() }
        }
        observers = [eventObserver, accountObserver]
    }

    private func handleEvent(finished: Bool, succeeded: Bool, endDate: Date?, isImport: Bool, errorMessage: String?) {
        guard finished else {
            isSyncing = true
            return
        }
        isSyncing = false
        if succeeded {
            lastSyncDate = endDate
            lastErrorMessage = nil
            if isImport { onImportFinished?() }
        } else if let errorMessage {
            lastErrorMessage = errorMessage
        }
    }

    /// Messaggi comprensibili per gli errori CloudKit più comuni.
    nonisolated static func describe(_ error: Error) -> String {
        guard let ckError = error as? CKError else { return error.localizedDescription }
        switch ckError.code {
        case .networkUnavailable, .networkFailure:
            return "Nessuna connessione: i dati sono salvati sull'iPhone e verranno sincronizzati appena possibile."
        case .notAuthenticated:
            return "Accedi a iCloud nelle Impostazioni di iOS per sincronizzare i dati."
        case .quotaExceeded:
            return "Spazio iCloud esaurito: libera spazio per riprendere la sincronizzazione."
        case .serviceUnavailable, .requestRateLimited, .zoneBusy:
            return "iCloud è momentaneamente occupato: la sincronizzazione riprenderà automaticamente."
        default:
            return ckError.localizedDescription
        }
    }
}
