import Foundation

/// Una delle tre parti della regola 50/30/20.
struct SpendingRuleBucket: Identifiable, Equatable, Sendable {
    enum Kind: String, Sendable {
        case needs
        case wants
        case savings
    }

    let kind: Kind
    let cents: Int
    /// Quota sulle entrate (può superare 1 o essere negativa per il risparmio).
    let share: Double
    /// Quota obiettivo: 0,5 / 0,3 / 0,2.
    let target: Double
    let targetCents: Int

    var id: String { kind.rawValue }

    /// Bisogni e desideri devono restare SOTTO l'obiettivo, il risparmio SOPRA.
    var isOnTrack: Bool {
        kind == .savings ? share >= target : share <= target
    }

    var title: String {
        switch kind {
        case .needs: "Bisogni"
        case .wants: "Desideri"
        case .savings: "Risparmio"
        }
    }
}

/// Regola 50/30/20 applicata a un mese.
struct SpendingRuleSummary: Equatable, Sendable {
    let incomeCents: Int
    let needs: SpendingRuleBucket
    let wants: SpendingRuleBucket
    let savings: SpendingRuleBucket

    var buckets: [SpendingRuleBucket] { [needs, wants, savings] }
    var hasIncome: Bool { incomeCents > 0 }
}

/// Regola 50/30/20: delle entrate del mese, al massimo il 50% per i bisogni,
/// al massimo il 30% per i desideri e almeno il 20% da mettere da parte.
///
/// Il risparmio è quello che resta: entrate − bisogni − desideri. I trasferimenti
/// (es. verso il conto risparmi) e la quota capitale dei prestiti non sono spese,
/// quindi rientrano nel risparmio.
enum SpendingRuleEngine {
    static let needsTarget = 0.5
    static let wantsTarget = 0.3
    static let savingsTarget = 0.2

    static func summary<S: Sequence>(
        movements: S,
        month: MonthKey,
        groupOf: (UUID?) -> SpendingGroup,
        calendar: Calendar = .pocket
    ) -> SpendingRuleSummary where S.Element: MovementRecord {
        let range = month.dateRange(calendar: calendar)
        var income = 0
        var needs = 0
        var wants = 0
        for movement in movements where range.contains(movement.date) {
            switch movement.kind {
            case .income:
                income += movement.amountCents
            case .expense:
                if groupOf(movement.categoryID) == .need {
                    needs += movement.amountCents
                } else {
                    wants += movement.amountCents
                }
            case .transferIn, .transferOut:
                break
            }
        }
        let savings = income - needs - wants

        func bucket(_ kind: SpendingRuleBucket.Kind, _ cents: Int, _ target: Double) -> SpendingRuleBucket {
            SpendingRuleBucket(
                kind: kind,
                cents: cents,
                share: income > 0 ? Double(cents) / Double(income) : 0,
                target: target,
                targetCents: Int((Double(income) * target).rounded())
            )
        }

        return SpendingRuleSummary(
            incomeCents: income,
            needs: bucket(.needs, needs, needsTarget),
            wants: bucket(.wants, wants, wantsTarget),
            savings: bucket(.savings, savings, savingsTarget)
        )
    }
}
