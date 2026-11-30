import Foundation
import Testing
@testable import Pocket

@Suite("Importi")
struct MoneyTests {
    @Test("Lettura degli importi inseriti", arguments: [
        ("12,50", 1250),
        ("12.5", 1250),
        ("0,05", 5),
        ("7", 700),
        ("1.250", 125_000),
        ("1.250,75", 125_075),
        ("12,345", 1234),
        ("-3,2", -320),
        ("€ 4,99", 499),
    ])
    func parsing(input: String, expected: Int) {
        #expect(Money.parseCents(input) == expected)
    }

    @Test("Testi non validi")
    func invalidInput() {
        #expect(Money.parseCents("") == nil)
        #expect(Money.parseCents("abc") == nil)
        #expect(Money.parseCents("12a") == nil)
        #expect(Money.parseCents("999999999999") == nil)
    }

    @Test("Pulizia durante la digitazione")
    func sanitizing() {
        #expect(Money.sanitizeInput("0012,345") == "12,34")
        #expect(Money.sanitizeInput(",5") == "0,5")
        #expect(Money.sanitizeInput("1.2.3") == "1,23")
        #expect(Money.sanitizeInput("abc") == "")
        #expect(Money.sanitizeInput("0") == "0")
    }

    @Test("Formattazione in euro")
    func formatting() {
        #expect(Money.format(1_300_00) == "1.300,00\u{00A0}€")
        #expect(Money.format(13_000_00) == "13.000,00\u{00A0}€")
        #expect(Money.format(1_234_567_89) == "1.234.567,89\u{00A0}€")
        #expect(Money.format(12_05) == "12,05\u{00A0}€")
        #expect(Money.format(0) == "0,00\u{00A0}€")
        #expect(Money.format(1_299_50, fractionDigits: 0) == "1.300\u{00A0}€")
        #expect(Money.format(-1_300_00) == "−1.300,00\u{00A0}€")
        #expect(Money.format(-12_50).hasPrefix("−"))
        #expect(Money.format(12_50, signed: true).hasPrefix("+"))
        #expect(!Money.format(0, signed: true).hasPrefix("+"))
        #expect(Money.plainDecimalString(-12_50) == "-12,50")
        #expect(Money.plainDecimalString(5) == "0,05")
        #expect(Money.inputString(fromCents: 12_50) == "12,50")
        #expect(Money.inputString(fromCents: 12_00) == "12")
        #expect(Money.inputString(fromCents: 12_05) == "12,05")
    }
}

@Suite("Mesi")
struct MonthKeyTests {
    @Test("Normalizzazione e aritmetica dei mesi")
    func arithmetic() {
        #expect(MonthKey(year: 2026, month: 13) == MonthKey(year: 2027, month: 1))
        #expect(MonthKey(year: 2026, month: 0) == MonthKey(year: 2025, month: 12))
        #expect(MonthKey(year: 2026, month: 11).adding(months: -11) == MonthKey(year: 2025, month: 12))
        #expect(MonthKey(year: 2026, month: 1).previous == MonthKey(year: 2025, month: 12))
        #expect(MonthKey(year: 2026, month: 3).distance(to: MonthKey(year: 2027, month: 2)) == 11)
        #expect(MonthKey(year: 2026, month: 11).rawValue == 202611)
        #expect(MonthKey(rawValue: 202611) == MonthKey(year: 2026, month: 11))
        #expect(MonthKey(rawValue: 202613) == nil)
    }

    @Test("Giorni e appartenenza delle date")
    func days() {
        #expect(MonthKey(year: 2028, month: 2).numberOfDays() == 29)
        #expect(MonthKey(year: 2026, month: 2).numberOfDays() == 28)
        let november = MonthKey(year: 2026, month: 11)
        #expect(november.contains(makeDate(2026, 11, 30, hour: 23)))
        #expect(!november.contains(makeDate(2026, 12, 1, hour: 0)))
        #expect(MonthKey.sequence(from: november, through: november.adding(months: 2)).count == 3)
        #expect(MonthKey.sequence(from: november, through: november.previous).isEmpty)
    }
}
