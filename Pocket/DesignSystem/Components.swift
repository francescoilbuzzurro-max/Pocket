import SwiftUI

/// Contenitore a scheda usato da tutti i widget e i riquadri.
struct PocketCard<Content: View>: View {
    var padding: CGFloat = Theme.Spacing.l
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(padding)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
    }
}

/// Intestazione di una scheda: icona, titolo ed elemento facoltativo a destra.
struct CardHeader<Trailing: View>: View {
    let title: String
    var systemImage: String?
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: Theme.Spacing.s) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            Text(title)
                .font(.headline)
            Spacer(minLength: Theme.Spacing.s)
            trailing
        }
    }
}

extension CardHeader where Trailing == EmptyView {
    init(title: String, systemImage: String? = nil) {
        self.init(title: title, systemImage: systemImage, trailing: { EmptyView() })
    }
}

/// Importo formattato, con colore e segno coerenti in tutta l'app.
struct AmountText: View {
    enum Style {
        /// Senza segno né colore.
        case plain
        /// Saldo: neutro se positivo, rosso se negativo.
        case balance
        /// "+" verde se positivo, "−" rosso se negativo.
        case signed
        /// Colore e segno del tipo di movimento.
        case kind(MovementKind)
    }

    let cents: Int
    var style: Style = .plain
    var font: Font = .body

    var body: some View {
        Text(text)
            .font(font)
            .monospacedDigit()
            .fontDesign(.rounded)
            .foregroundStyle(color)
            .contentTransition(.numericText(value: Double(cents)))
            .animation(.snappy, value: cents)
    }

    private var text: String {
        switch style {
        case .plain, .balance:
            Money.format(cents)
        case .signed:
            Money.format(cents, signed: true)
        case .kind(let kind):
            Money.format(cents * kind.sign, signed: true)
        }
    }

    private var color: Color {
        switch style {
        case .plain: .primary
        case .balance: cents < 0 ? Theme.expense : .primary
        case .signed: cents > 0 ? Theme.income : (cents < 0 ? Theme.expense : .secondary)
        case .kind(let kind): Theme.color(for: kind)
        }
    }
}

/// Icona di categoria o di conto su sfondo colorato tenue.
struct CategoryIconView: View {
    let systemName: String
    let color: Color
    var size: CGFloat = 36

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.44, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(color.opacity(0.16), in: RoundedRectangle(cornerRadius: size * 0.32, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// Barra di avanzamento arrotondata (budget, rapporto entrate/uscite).
struct ProgressBar: View {
    let progress: Double
    let tint: Color
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { geometry in
            let clamped = min(max(progress, 0), 1)
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.subtleFill)
                Capsule()
                    .fill(tint.gradient)
                    .frame(width: max(height, geometry.size.width * clamped))
                    .opacity(clamped > 0 ? 1 : 0)
            }
        }
        .frame(height: height)
        .animation(.snappy, value: progress)
        .accessibilityElement()
        .accessibilityValue(Text("\(Int((progress * 100).rounded())) per cento"))
    }
}

/// Riduce leggermente il pulsante quando viene premuto (feedback visivo).
struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PressableButtonStyle {
    static var pressable: PressableButtonStyle { PressableButtonStyle() }
}

/// Messaggio discreto per schede senza dati.
struct EmptyCardMessage: View {
    let text: String
    var systemImage: String = "tray"

    var body: some View {
        HStack(spacing: Theme.Spacing.s) {
            Image(systemName: systemImage)
                .foregroundStyle(.tertiary)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, Theme.Spacing.s)
    }
}

/// Piccolo riquadro con etichetta e valore (statistiche).
struct StatTile: View {
    let title: String
    let value: String
    var tint: Color = .primary
    var systemImage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.caption2.weight(.bold))
                }
                Text(title)
                    .font(.caption)
            }
            .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .fontDesign(.rounded)
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Spacing.m)
        .background(Theme.subtleFill.opacity(0.6), in: RoundedRectangle(cornerRadius: Theme.Radius.chip, style: .continuous))
    }
}

/// Etichetta "DEMO" mostrata quando è attiva la modalità dimostrativa.
struct DemoBadge: View {
    var body: some View {
        Label("Modalità demo", systemImage: "theatermasks.fill")
            .font(.caption2.weight(.bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Theme.warning, in: Capsule())
            .accessibilityLabel("Modalità dimostrativa attiva")
    }
}
