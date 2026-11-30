import Foundation
import SwiftData

/// Budget mensile di un conto, associato a una categoria di uscita
/// oppure (con `categoryID == nil`) a tutte le uscite del conto.
///
/// Periodo di riferimento:
/// - `startMonthRaw`: primo mese di validità (formato yyyymm, es. 202611);
/// - `repeatsMonthly`: se vero il budget si ripete automaticamente ogni mese;
/// - `endMonthRaw`: ultimo mese incluso, usato quando un budget ricorrente
///   viene modificato o interrotto senza alterare lo storico dei mesi precedenti.
@Model
final class Budget {
    var id: UUID = UUID()
    var accountID: UUID? = nil
    var categoryID: UUID? = nil
    var limitCents: Int = 0
    var startMonthRaw: Int = 0
    var endMonthRaw: Int? = nil
    var repeatsMonthly: Bool = true
    var createdAt: Date = Date()

    init(
        id: UUID = UUID(),
        accountID: UUID?,
        categoryID: UUID?,
        limitCents: Int,
        startMonth: MonthKey,
        endMonth: MonthKey? = nil,
        repeatsMonthly: Bool = true,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.accountID = accountID
        self.categoryID = categoryID
        self.limitCents = limitCents
        self.startMonthRaw = startMonth.rawValue
        self.endMonthRaw = endMonth?.rawValue
        self.repeatsMonthly = repeatsMonthly
        self.createdAt = createdAt
    }

    var startMonth: MonthKey { MonthKey(rawValue: startMonthRaw) ?? .current }
}

extension Budget: BudgetRecord {}
