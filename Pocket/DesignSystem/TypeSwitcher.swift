import SwiftUI

/// Tipo scelto nella schermata di registrazione.
enum EditorType: String, CaseIterable, Identifiable {
    case expense
    case income
    case transfer

    var id: String { rawValue }

    init(_ preset: ComposerRequest.Preset) {
        switch preset {
        case .expense: self = .expense
        case .income: self = .income
        case .transfer: self = .transfer
        }
    }

    var title: String {
        switch self {
        case .expense: "Uscita"
        case .income: "Entrata"
        case .transfer: "Trasferimento"
        }
    }

    var systemImage: String {
        switch self {
        case .expense: "arrow.up.right"
        case .income: "arrow.down.left"
        case .transfer: "arrow.left.arrow.right"
        }
    }

    var color: Color {
        switch self {
        case .expense: Theme.expense
        case .income: Theme.income
        case .transfer: Theme.transfer
        }
    }

    var categoryKind: CategoryKind? {
        switch self {
        case .expense: .expense
        case .income: .income
        case .transfer: nil
        }
    }
}

/// Selettore a capsula: rosso per le uscite, verde per le entrate, grigio per i trasferimenti.
struct TypeSwitcher: View {
    @Binding var selection: EditorType
    var available: [EditorType] = EditorType.allCases
    @Namespace private var namespace

    var body: some View {
        HStack(spacing: 4) {
            ForEach(available) { type in
                let isSelected = selection == type
                Button {
                    withAnimation(.snappy) { selection = type }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: type.systemImage)
                            .font(.caption.weight(.bold))
                        Text(type.title)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .foregroundStyle(isSelected ? Color.white : Color.secondary)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(type.color)
                                .matchedGeometryEffect(id: "selection", in: namespace)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Theme.subtleFill, in: Capsule())
        .sensoryFeedback(.selection, trigger: selection)
    }
}
