import Foundation

/// Indice dei prezzi al consumo mese per mese (HICP Italia, fonte BCE/Eurostat).
///
/// Serve a calcolare il valore reale del denaro: con un indice I,
/// valore reale nel mese m (in euro del mese base b) = valore nominale × I(b) ÷ I(m).
struct PriceIndex: Equatable, Sendable {
    /// yyyymm → valore dell'indice.
    let values: [Int: Double]

    init(values: [Int: Double]) {
        self.values = values.filter { $0.value > 0 && MonthKey(rawValue: $0.key) != nil }
    }

    var isEmpty: Bool { values.isEmpty }
    var firstMonth: MonthKey? { values.keys.min().flatMap { MonthKey(rawValue: $0) } }
    var latestMonth: MonthKey? { values.keys.max().flatMap { MonthKey(rawValue: $0) } }

    /// Valore dell'indice. Per i mesi non ancora pubblicati si usa l'ultimo disponibile,
    /// per quelli precedenti alla serie il primo.
    func value(for month: MonthKey) -> Double? {
        if let exact = values[month.rawValue] { return exact }
        guard let first = firstMonth, let latest = latestMonth else { return nil }
        if month > latest { return values[latest.rawValue] }
        if month < first { return values[first.rawValue] }
        // Mese mancante all'interno della serie: il più vicino precedente.
        var probe = month
        while probe > first {
            probe = probe.previous
            if let found = values[probe.rawValue] { return found }
        }
        return values[first.rawValue]
    }

    /// Fattore di crescita dei prezzi da `start` a `end` (es. 1,059 = +5,9%).
    func factor(from start: MonthKey, to end: MonthKey) -> Double? {
        guard let a = value(for: start), let b = value(for: end), a > 0 else { return nil }
        return b / a
    }

    /// Inflazione su 12 mesi dell'ultimo mese disponibile (es. 1,018).
    var latestYearFactor: Double? {
        guard let latest = latestMonth, values[latest.adding(months: -12).rawValue] != nil else { return nil }
        return factor(from: latest.adding(months: -12), to: latest)
    }

    /// Valore di `cents` del mese `month` espresso in euro del mese `base`.
    func realValue(_ cents: Int, at month: MonthKey, base: MonthKey) -> Int? {
        guard let factor = factor(from: base, to: month), factor > 0 else { return nil }
        return Int((Double(cents) / factor).rounded())
    }

    /// Serie del saldo reale corrispondente a una serie nominale (base: primo mese della serie).
    func realBalances(_ points: [BalancePoint], base: MonthKey? = nil) -> [BalancePoint] {
        guard let base = base ?? points.first?.month else { return [] }
        return points.compactMap { point in
            realValue(point.balanceCents, at: point.month, base: base).map {
                BalancePoint(month: point.month, balanceCents: $0, date: point.date)
            }
        }
    }

    /// Legge il CSV della BCE (colonne TIME_PERIOD e OBS_VALUE, mesi "2026-11").
    static func parseECBCSV(_ text: String) -> [Int: Double] {
        var lines = text.split(whereSeparator: \.isNewline).map(String.init)
        guard !lines.isEmpty else { return [:] }
        let header = splitCSVLine(lines.removeFirst())
        guard let periodIndex = header.firstIndex(of: "TIME_PERIOD"),
              let valueIndex = header.firstIndex(of: "OBS_VALUE") else { return [:] }
        var result: [Int: Double] = [:]
        for line in lines {
            let fields = splitCSVLine(line)
            guard fields.count > max(periodIndex, valueIndex) else { continue }
            let period = fields[periodIndex].split(separator: "-")
            guard period.count == 2,
                  let year = Int(period[0]), let month = Int(period[1]), (1...12).contains(month),
                  let value = Double(fields[valueIndex]), value > 0 else { continue }
            result[year * 100 + month] = value
        }
        return result
    }

    /// Divide una riga CSV rispettando le virgolette.
    static func splitCSVLine(_ line: String) -> [String] {
        var fields: [String] = []
        var current = ""
        var inQuotes = false
        var iterator = line.makeIterator()
        while let character = iterator.next() {
            if character == "\"" {
                inQuotes.toggle()
            } else if character == "," && !inQuotes {
                fields.append(current)
                current = ""
            } else {
                current.append(character)
            }
        }
        fields.append(current)
        return fields
    }
}
