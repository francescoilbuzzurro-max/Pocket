import SwiftUI
import Charts

/// Grafico a ciambella della distribuzione delle spese. Toccando uno spicchio
/// ne vengono mostrati nome e percentuale al centro.
struct CategoryDonutChart: View {
    let slices: [DonutSlice]
    let totalCents: Int
    @Binding var selectedID: String?

    @State private var selectedAngle: Double?

    var body: some View {
        let selected = slices.first { $0.id == selectedID }

        Chart(slices) { slice in
            SectorMark(
                angle: .value("Importo", Money.euros(slice.cents)),
                innerRadius: .ratio(0.64),
                angularInset: 1.5
            )
            .cornerRadius(4)
            .foregroundStyle(slice.color)
            .opacity(selectedID == nil || selectedID == slice.id ? 1 : 0.3)
        }
        .chartLegend(.hidden)
        .chartAngleSelection(value: $selectedAngle)
        .chartBackground { proxy in
            GeometryReader { geometry in
                if let plotFrame = proxy.plotFrame {
                    let frame = geometry[plotFrame]
                    VStack(spacing: 1) {
                        Text(selected?.name ?? "Totale")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Text(Money.format(selected?.cents ?? totalCents, fractionDigits: 0))
                            .font(.subheadline.weight(.bold))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        if let selected {
                            Text(selected.share.formatted(.percent.precision(.fractionLength(0)).locale(.pocket)))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(selected.color)
                        }
                    }
                    .frame(width: frame.width * 0.58)
                    .position(x: frame.midX, y: frame.midY)
                }
            }
        }
        .onChange(of: selectedAngle) {
            guard let selectedAngle else { return }
            var cumulative = 0.0
            for slice in slices {
                cumulative += Money.euros(slice.cents)
                if selectedAngle <= cumulative {
                    withAnimation(.snappy) {
                        selectedID = selectedID == slice.id ? nil : slice.id
                    }
                    break
                }
            }
        }
        .sensoryFeedback(.selection, trigger: selectedID)
        .accessibilityLabel("Grafico delle spese per categoria")
        .accessibilityValue(slices.map { "\($0.name) \($0.share.formatted(.percent.precision(.fractionLength(0))))" }.joined(separator: ", "))
    }
}
