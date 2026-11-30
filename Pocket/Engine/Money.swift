import Foundation

/// Formattazione e lettura degli importi.
///
/// Gli importi sono sempre gestiti come numeri interi di centesimi: è il modo più
/// sicuro per evitare errori di arrotondamento nei calcoli finanziari.
enum Money {
    static let currencyCode = "EUR"
    /// 999.999.999,99 €
    static let maxCents = 99_999_999_999

    static func decimal(fromCents cents: Int) -> Decimal {
        Decimal(cents) / Decimal(100)
    }

    /// Valore in euro come Double: usato solo per disegnare i grafici, mai per i calcoli.
    static func euros(_ cents: Int) -> Double {
        Double(cents) / 100
    }

    /// "1.300,00 €", "−12,50 €"; con `signed` anche "+12,50 €".
    ///
    /// Il testo è costruito a mano invece che con il formattatore di sistema: dalle
    /// versioni recenti di iOS l'italiano non mette il punto nei numeri a quattro cifre
    /// ("1300,00 €" ma "13.000,00 €"), e in un'app di finanze gli importi devono avere
    /// sempre lo stesso aspetto. `fractionDigits` vale 2 (centesimi) oppure 0 (euro interi).
    static func format(_ cents: Int, signed: Bool = false, fractionDigits: Int = 2) -> String {
        let magnitude = groupedAmount(abs(cents), showCents: fractionDigits > 0) + "\u{00A0}€"
        if cents < 0 { return "−" + magnitude }
        if signed && cents > 0 { return "+" + magnitude }
        return magnitude
    }

    /// 130000 → "1.300,00"; senza centesimi arrotonda all'euro: 129950 → "1.300".
    private static func groupedAmount(_ cents: Int, showCents: Bool) -> String {
        var units = cents / 100
        let fraction = cents % 100
        if !showCents && fraction >= 50 { units += 1 }

        let digits = String(units)
        var grouped = ""
        for (index, digit) in digits.enumerated() {
            if index > 0 && (digits.count - index) % 3 == 0 { grouped.append(".") }
            grouped.append(digit)
        }
        guard showCents else { return grouped }
        return grouped + "," + (fraction < 10 ? "0" : "") + String(fraction)
    }

    /// Importo senza simbolo, adatto ai file CSV: "1234,56" / "-12,50".
    static func plainDecimalString(_ cents: Int) -> String {
        let sign = cents < 0 ? "-" : ""
        let value = abs(cents)
        let units = value / 100
        let fraction = value % 100
        return sign + String(units) + "," + (fraction < 10 ? "0" : "") + String(fraction)
    }

    /// Etichetta compatta per gli assi dei grafici: "850 €", "1,2k €", "12k €".
    static func compactLabel(euros: Double) -> String {
        let value = abs(euros)
        let sign = euros < 0 ? "−" : ""
        let number: String
        if value >= 1_000_000 {
            number = (value / 1_000_000).formatted(.number.precision(.fractionLength(0...1)).locale(.pocket)) + " Mln"
        } else if value >= 10_000 {
            number = (value / 1000).formatted(.number.precision(.fractionLength(0)).locale(.pocket)) + "k"
        } else if value >= 1000 {
            number = (value / 1000).formatted(.number.precision(.fractionLength(0...1)).locale(.pocket)) + "k"
        } else {
            number = value.formatted(.number.precision(.fractionLength(0)).locale(.pocket))
        }
        return sign + number + " €"
    }

    /// Converte un testo inserito dall'utente in centesimi.
    /// Accetta sia la virgola sia il punto come separatore decimale ("12,5" → 1250).
    /// Restituisce nil se il testo non è un importo valido.
    static func parseCents(_ input: String) -> Int? {
        var text = input.replacingOccurrences(of: "€", with: "")
        text = text.filter { !$0.isWhitespace }
        guard !text.isEmpty else { return nil }

        var negative = false
        if text.hasPrefix("-") || text.hasPrefix("−") {
            negative = true
            text.removeFirst()
        }

        let isAllowed: (Character) -> Bool = { ($0.isASCII && $0.isNumber) || $0 == "," || $0 == "." }
        guard !text.isEmpty, text.allSatisfy(isAllowed) else { return nil }

        var integerDigits = text
        var fractionDigits = ""

        if let separatorIndex = text.lastIndex(where: { $0 == "," || $0 == "." }) {
            let before = String(text[..<separatorIndex])
            let after = String(text[text.index(after: separatorIndex)...])
            let separator = text[separatorIndex]
            // "1.250" con esattamente tre cifre dopo il punto: separatore delle migliaia.
            let isThousandsSeparator = separator == "." && after.count == 3 && !before.isEmpty
            if isThousandsSeparator {
                integerDigits = (before + after).filter { $0.isNumber }
            } else {
                integerDigits = before.filter { $0.isNumber }
                fractionDigits = String(after.prefix(2))
            }
        }

        guard !(integerDigits.isEmpty && fractionDigits.isEmpty) else { return nil }
        guard integerDigits.count <= 11 else { return nil }

        let units = integerDigits.isEmpty ? 0 : (Int(integerDigits) ?? 0)
        var fraction = 0
        if fractionDigits.count == 1 {
            fraction = (Int(fractionDigits) ?? 0) * 10
        } else if fractionDigits.count == 2 {
            fraction = Int(fractionDigits) ?? 0
        }

        let total = units * 100 + fraction
        guard total <= maxCents else { return nil }
        return negative ? -total : total
    }

    /// Pulisce il testo mentre l'utente digita: solo cifre, una virgola, massimo due decimali.
    static func sanitizeInput(_ text: String, maxIntegerDigits: Int = 9) -> String {
        var result = ""
        var hasSeparator = false
        var integerCount = 0
        var fractionCount = 0

        for character in text {
            if character.isASCII && character.isNumber {
                if hasSeparator {
                    guard fractionCount < 2 else { continue }
                    fractionCount += 1
                    result.append(character)
                } else if result == "0" {
                    // Niente zeri iniziali superflui: "05" → "5".
                    result = String(character)
                } else {
                    guard integerCount < maxIntegerDigits else { continue }
                    integerCount += 1
                    result.append(character)
                }
            } else if (character == "," || character == ".") && !hasSeparator {
                hasSeparator = true
                if result.isEmpty { result = "0" }
                result.append(",")
            }
        }
        return result
    }

    /// Testo da mostrare in un campo importo durante la modifica: 1250 → "12,50", 1200 → "12".
    static func inputString(fromCents cents: Int) -> String {
        let value = abs(cents)
        let units = value / 100
        let fraction = value % 100
        if fraction == 0 { return String(units) }
        return String(units) + "," + (fraction < 10 ? "0" : "") + String(fraction)
    }
}
