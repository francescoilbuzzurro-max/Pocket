import Foundation
import Observation
import os

/// Indice dei prezzi italiano (HICP) per calcolare il valore reale del denaro.
///
/// - All'avvio usa i dati salvati sul dispositivo (o quelli inclusi nell'app).
/// - Al massimo due volte al giorno scarica i valori aggiornati dalla
///   Banca Centrale Europea (serie HICP Italia, indice generale, 2025 = 100).
/// - Senza connessione continua a funzionare con l'ultimo dato disponibile.
@MainActor
@Observable
final class InflationStore {
    /// Fonte ufficiale: BCE, Data Portal, dataset HICP (dati Eurostat).
    nonisolated static let sourceURL = URL(string: "https://data-api.ecb.europa.eu/service/data/HICP/M.IT.N.000000.4D0.INX?format=csvdata&startPeriod=2015-01")!
    nonisolated static let sourceName = "BCE · HICP Italia (dati Eurostat)"
    nonisolated static let sourceWebsite = URL(string: "https://data.ecb.europa.eu")!

    private(set) var index: PriceIndex
    private(set) var lastUpdated: Date?
    private(set) var isLoading = false
    private(set) var lastError: String?

    private let defaults: UserDefaults?
    private let session: URLSession
    private let allowsNetwork: Bool
    private static let cacheKey = "pocket.inflation.hicp.v1"
    private static let dateKey = "pocket.inflation.updated.v1"
    private static let refreshInterval: TimeInterval = 12 * 3600
    private let logger = Logger(subsystem: "Pocket", category: "Inflation")

    init(defaults: UserDefaults? = .standard, session: URLSession = .shared, allowsNetwork: Bool = true) {
        self.defaults = defaults
        self.session = session
        self.allowsNetwork = allowsNetwork
        var values = Self.bundledValues
        if let data = defaults?.data(forKey: Self.cacheKey),
           let cached = try? JSONDecoder().decode([Int: Double].self, from: data),
           cached.count >= 12 {
            values = cached
        }
        index = PriceIndex(values: values)
        lastUpdated = defaults?.object(forKey: Self.dateKey) as? Date
    }

    /// Scarica i dati se sono più vecchi di 12 ore.
    func refreshIfNeeded(now: Date = Date()) async {
        if let lastUpdated, now.timeIntervalSince(lastUpdated) < Self.refreshInterval { return }
        await refresh()
    }

    func refresh() async {
        guard allowsNetwork, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let request = URLRequest(url: Self.sourceURL, timeoutInterval: 20)
            let (data, response) = try await session.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200,
                  let text = String(data: data, encoding: .utf8) else {
                throw URLError(.badServerResponse)
            }
            let values = PriceIndex.parseECBCSV(text)
            // La serie scaricata sostituisce tutta quella precedente: se la BCE cambia
            // l'anno base, tutti i valori restano coerenti tra loro.
            guard values.count >= 12 else { throw URLError(.cannotParseResponse) }
            index = PriceIndex(values: values)
            let now = Date()
            lastUpdated = now
            lastError = nil
            if let encoded = try? JSONEncoder().encode(values) {
                defaults?.set(encoded, forKey: Self.cacheKey)
            }
            defaults?.set(now, forKey: Self.dateKey)
        } catch {
            lastError = "Dati sull'inflazione non aggiornati: verranno usati gli ultimi disponibili."
            logger.info("Aggiornamento inflazione non riuscito: \(error.localizedDescription)")
        }
    }

    /// Valori inclusi nell'app (HICP Italia, 2025 = 100), da gennaio 2015 a novembre 2026
    /// (novembre 2026 è la stima rapida). Vengono sostituiti dai dati scaricati.
    nonisolated static let bundledValues: [Int: Double] = {
        var result: [Int: Double] = [:]
        var month = MonthKey(year: 2015, month: 1)
        for value in bundledSeries {
            result[month.rawValue] = value
            month = month.next
        }
        return result
    }()

    nonisolated private static let bundledSeries: [Double] = [
        // 2015
        78.9, 79, 80.7, 81.1, 81.2, 81.3, 79.7, 79.6, 80.9, 81.3, 81, 80.9,
        // 2016
        79.2, 78.8, 80.5, 80.7, 80.9, 81.1, 79.6, 79.5, 81, 81.2, 81.1, 81.4,
        // 2017
        80, 80.1, 81.7, 82.3, 82.2, 82.1, 80.5, 80.6, 82.1, 82.1, 81.9, 82.2,
        // 2018
        80.9, 80.6, 82.4, 82.8, 83, 83.2, 82.1, 81.9, 83.3, 83.4, 83.2, 83.1,
        // 2019
        81.7, 81.5, 83.3, 83.7, 83.8, 83.8, 82.3, 82.3, 83.5, 83.6, 83.4, 83.5,
        // 2020
        82, 81.6, 83.4, 83.8, 83.5, 83.5, 82.9, 81.9, 82.6, 83.1, 83.1, 83.3,
        // 2021
        82.6, 82.4, 83.8, 84.5, 84.5, 84.6, 83.8, 83.9, 85, 85.8, 86.4, 86.8,
        // 2022
        86.7, 87.5, 89.6, 89.9, 90.7, 91.8, 90.8, 91.5, 93.1, 96.6, 97.2, 97.4,
        // 2023
        96, 96.1, 96.8, 97.6, 98, 98, 96.5, 96.6, 98.3, 98.3, 97.8, 98,
        // 2024
        96.9, 96.9, 98, 98.5, 98.7, 98.9, 98, 97.9, 99, 99.3, 99.2, 99.3,
        // 2025
        98.5, 98.5, 100.1, 100.5, 100.4, 100.6, 99.7, 99.5, 100.7, 100.6, 100.3, 100.5,
        // 2026
        99.5, 100, 101.7, 103.3, 103.6, 103.6, 102.6, 102.7, 104.9, 106.2, 105.9
    ]
}
