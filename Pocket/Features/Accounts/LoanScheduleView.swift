import SwiftUI

/// Piano di ammortamento di un prestito: rata per rata, quota capitale, interessi e residuo.
struct LoanScheduleView: View {
    let account: Account

    var body: some View {
        let terms = account.loanTerms
        let plan = LoanEngine.schedule(terms)
        let done = account.loanInstallmentsDone
        let payment = LoanEngine.monthlyPayment(terms)
        let totalInterest = plan.reduce(0) { $0 + $1.interestCents }
        let rate = terms.monthlyRate

        List {
            Section {
                LabeledContent("Importo", value: Money.format(terms.principalCents))
                LabeledContent("TAN", value: Percent.format(basisPoints: terms.rateBasisPoints))
                LabeledContent("Durata", value: "\(terms.months) mesi")
                LabeledContent("Rata mensile", value: Money.format(payment))
                LabeledContent("Interessi totali", value: Money.format(totalInterest))
                LabeledContent("Totale da restituire", value: Money.format(terms.principalCents + totalInterest))
            } header: {
                Text("Riepilogo")
            } footer: {
                Text("Rata costante (ammortamento alla francese): con q = 1 + TAN/12 = \(Percent.factor(1 + rate, digits: 5)), rata = C · (q − 1) / (1 − q⁻ⁿ). Ogni mese gli interessi sono il debito residuo × \(Percent.factor(rate, digits: 5)); il resto della rata riduce il debito.")
            }

            Section("Rate") {
                ForEach(plan) { installment in
                    let due = LoanEngine.dueDate(of: installment.number, startDate: account.loanStartDate, paymentDay: account.loanPaymentDay)
                    HStack(spacing: Theme.Spacing.m) {
                        Image(systemName: installment.number <= done ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(installment.number <= done ? Theme.income : Color.secondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Rata \(installment.number) · \(due.pocketShortDay) \(Calendar.pocket.component(.year, from: due))")
                                .font(.subheadline.weight(.semibold))
                            Text("Capitale \(Money.format(installment.principalCents)) · interessi \(Money.format(installment.interestCents))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(Money.format(installment.paymentCents))
                                .font(.subheadline.weight(.semibold))
                                .monospacedDigit()
                            Text("Residuo \(Money.format(installment.residualCents, fractionDigits: 0))")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .navigationTitle(account.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
