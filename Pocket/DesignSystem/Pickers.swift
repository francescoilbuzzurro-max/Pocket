import SwiftUI

/// Griglia di icone SF Symbols selezionabili.
struct SymbolPickerGrid: View {
    let symbols: [String]
    @Binding var selection: String
    var tint: Color

    private let columns = [GridItem(.adaptive(minimum: 46), spacing: 10)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(symbols, id: \.self) { symbol in
                let isSelected = selection == symbol
                Button {
                    withAnimation(.snappy) { selection = symbol }
                } label: {
                    Image(systemName: symbol)
                        .font(.system(size: 18, weight: .semibold))
                        .frame(width: 46, height: 46)
                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                        .background(isSelected ? tint : Theme.subtleFill, in: RoundedRectangle(cornerRadius: Theme.Radius.chip, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(symbol)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
    }
}

/// Selettore di colore: palette predefinita più colore personalizzato.
struct ColorSwatchPicker: View {
    @Binding var hex: String

    private let columns = [GridItem(.adaptive(minimum: 36), spacing: 12)]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(ColorPalette.hexes, id: \.self) { candidate in
                    let isSelected = candidate.uppercased() == hex.uppercased()
                    Button {
                        withAnimation(.snappy) { hex = candidate }
                    } label: {
                        Circle()
                            .fill(Color(hex: candidate))
                            .frame(width: 32, height: 32)
                            .overlay {
                                if isSelected {
                                    Image(systemName: "checkmark")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(.white)
                                }
                            }
                            .padding(3)
                            .overlay(Circle().strokeBorder(Color(hex: candidate), lineWidth: isSelected ? 2 : 0))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Colore \(candidate)")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            ColorPicker(
                "Colore personalizzato",
                selection: Binding(
                    get: { Color(hex: hex) },
                    set: { hex = $0.hexString() }
                ),
                supportsOpacity: false
            )
        }
        .padding(.vertical, 4)
    }
}

/// Griglia di categorie per la registrazione rapida dei movimenti.
struct CategoryGrid: View {
    let categories: [MovementCategory]
    @Binding var selection: UUID?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)

    var body: some View {
        LazyVGrid(columns: columns, spacing: 14) {
            ForEach(categories) { category in
                let isSelected = selection == category.id
                let color = Color(hex: category.colorHex)
                Button {
                    withAnimation(.snappy) { selection = category.id }
                } label: {
                    VStack(spacing: 6) {
                        CategoryIconView(systemName: category.iconName, color: color, size: 46)
                            .overlay {
                                RoundedRectangle(cornerRadius: 46 * 0.32, style: .continuous)
                                    .strokeBorder(color, lineWidth: isSelected ? 2.5 : 0)
                            }
                            .scaleEffect(isSelected ? 1.06 : 1)
                        Text(category.name)
                            .font(.caption2.weight(isSelected ? .semibold : .regular))
                            .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .frame(height: 28, alignment: .top)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(category.name)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(.vertical, 6)
        .sensoryFeedback(.selection, trigger: selection)
    }
}
