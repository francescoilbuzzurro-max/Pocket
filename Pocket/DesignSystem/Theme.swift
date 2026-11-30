import SwiftUI
import UIKit

/// Palette e misure dell'interfaccia.
///
/// I colori sono usati con moderazione: verde per le entrate, rosso per le uscite,
/// grigi per gli elementi secondari. Ogni colore ha una variante per la modalità scura.
enum Theme {
    static let income = Color(light: 0x16A34A, dark: 0x34D17E)
    static let expense = Color(light: 0xE5484D, dark: 0xFF6B6F)
    static let transfer = Color(light: 0x64748B, dark: 0x9AA6B8)
    static let warning = Color(light: 0xD97706, dark: 0xFFB224)
    static let accent = Color(light: 0x4F46E5, dark: 0x8B8CFF)

    static let background = Color(uiColor: .systemGroupedBackground)
    static let card = Color(uiColor: .secondarySystemGroupedBackground)
    static let subtleFill = Color(uiColor: .tertiarySystemFill)

    enum Radius {
        static let card: CGFloat = 24
        static let inner: CGFloat = 16
        static let chip: CGFloat = 12
    }

    enum Spacing {
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 12
        static let l: CGFloat = 16
        static let xl: CGFloat = 24
    }

    static func color(for kind: MovementKind) -> Color {
        switch kind {
        case .income: income
        case .expense: expense
        case .transferIn, .transferOut: transfer
        }
    }

    static func color(for level: BudgetLevel, normal: Color) -> Color {
        switch level {
        case .normal: normal
        case .warning: warning
        case .exceeded: expense
        }
    }
}

extension Color {
    /// Colore che cambia automaticamente tra modalità chiara e scura.
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(rgb: dark) : UIColor(rgb: light)
        })
    }

    /// Colore da stringa esadecimale ("#4F46E5"). Se non valida, grigio neutro.
    init(hex: String) {
        self.init(uiColor: UIColor(rgb: Color.rgbValue(fromHex: hex) ?? 0x94A3B8))
    }

    static func rgbValue(fromHex hex: String) -> UInt32? {
        var value = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.hasPrefix("#") { value.removeFirst() }
        guard value.count == 6, let number = UInt32(value, radix: 16) else { return nil }
        return number
    }

    /// Stringa esadecimale del colore (per salvare i colori personalizzati).
    func hexString() -> String {
        let uiColor = UIColor(self)
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        uiColor.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        func component(_ value: CGFloat) -> Int { min(255, max(0, Int((value * 255).rounded()))) }
        return String(format: "#%02X%02X%02X", component(red), component(green), component(blue))
    }
}

extension UIColor {
    convenience init(rgb: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat((rgb >> 16) & 0xFF) / 255,
            green: CGFloat((rgb >> 8) & 0xFF) / 255,
            blue: CGFloat(rgb & 0xFF) / 255,
            alpha: alpha
        )
    }
}
