import SwiftUI

/// Scheda aggiuntiva per conti deposito e prestiti, mostrata sotto il saldo nella Home.
struct AccountExtrasCard: View {
    let account: Account
    let movements: [Movement]
    let accounts: [Account]
    let balanceCents: Int

    var body: some View {
        switch account.kind {
        case .deposit:
            DepositSummaryCard(account: account, movements: movements, balanceCents: balanceCents)
        case .loan:
            LoanSummaryCard(account: account, accounts: accounts, balanceCents: balanceCents)
        case .standard:
            EmptyView()
        }
    }
}

struct DepositSummaryCard: View {
    let account: Account
    let movements: [Movement]
    let balanceCents: Int
    var now = Date()

    var body: some View {
        let terms = account.depositTerms
        let period = DepositEngine.nextPeriod(creditedThroughRaw: account.depositCreditedThroughRaw, startDate: account.depositStartDate, terms: terms)
        let estimate = DepositEngine.interest(
            terms: terms,
            initialCents: account.initialBalanceCents,
            movements: movements,
            period: period,
            accrualStart: account.depositStartDate,
            estimateAfter: now
        )
        let credited = movements.filter(\.isDepositInterest).reduce(0) { $0 + $1.amountCents }

        PocketCard {
            CardHeader(title: "Conto deposito", systemImage: "chart.line.uptrend.xyaxis") {
                Text(Percent.format(basisPoints: terms.rateBasisPoints) + (terms.appliesTax ? " lordo" : ""))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.income)
            }

            Text("Interesse \(terms.isCompound ? "composto" : "semplice") · accredito \(DepositEngine.frequencyTitle(terms.safeFrequency).lowercased())\(terms.appliesTax ? " · netto ritenuta 26%" : "")")
                .font(.caption)
                .foregroundStyle(.secondary)

            if terms.rateBasisPoints == 0 {
                EmptyCardMessage(text: "Imposta il tasso dal menu del conto per far maturare gli interessi.", systemImage: "percent")
            } else {
                HStack(spacing: Theme.Spacing.s) {
                    StatTile(title: "Prossimo accredito · \(period.creditDate().pocketShortDay)", value: "+" + Money.format(estimate.netCents) + " (stima)", tint: Theme.income, systemImage: "calendar")
                    StatTile(title: "Interessi ricevuti", value: Money.format(credited), tint: Theme.income, systemImage: "sum")
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Se il saldo resta così (fattore annuo ×\(Percent.factor(terms.annualGrowthFactor)), \(Percent.change(fromFactor: terms.annualGrowthFactor, digits: 2)) netto):")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack(spacing: Theme.Spacing.s) {
                        ForEach([1, 5, 10], id: \.self) { years in
                            StatTile(
                                title: years == 1 ? "Tra 1 anno" : "Tra \(years) anni",
                                value: Money.format(DepositEngine.projectedBalance(balanceCents, terms: terms, years: years), fractionDigits: 0)
                            )
                        }
                    }
                }
            }
        }
    }
}

struct LoanSummaryCard: View {
    let account: Account
    let accounts: [Account]
    let balanceCents: Int

    var body: some View {
        let terms = account.loanTerms
        let plan = LoanEngine.schedule(terms)
        let done = min(account.loanInstallmentsDone, terms.months)
        let next = done < plan.count ? plan[done] : nil
        let payer = accounts.first { $0.id == account.loanPaymentAccountID }

        PocketCard {
            CardHeader(title: "Prestito", systemImage: "building.columns.fill") {
                Text("TAN \(Percent.format(basisPoints: terms.rateBasisPoints))")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: Theme.Spacing.s) {
                StatTile(title: "Debito residuo", value: Money.format(max(0, -balanceCents)), tint: Theme.expense, systemImage: "minus.circle")
                StatTile(title: "Rata mensile", value: Money.format(LoanEngine.monthlyPayment(terms)), systemImage: "calendar")
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Rate pagate \(done) di \(terms.months)")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    if terms.months > 0 {
                        Text((Double(done) / Double(terms.months)).formatted(.percent.precision(.fractionLength(0)).locale(.pocket)))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                ProgressBar(progress: terms.months > 0 ? Double(done) / Double(terms.months) : 0, tint: Theme.income)
            }

            if let next {
                let due = LoanEngine.dueDate(of: next.number, startDate: account.loanStartDate, paymentDay: account.loanPaymentDay)
                Label {
                    Text("Prossima rata il \(due.pocketShortDay): \(Money.format(next.paymentCents)) (capitale \(Money.format(next.principalCents)), interessi \(Money.format(next.interestCents)))")
                } icon: {
                    Image(systemName: "clock.fill").foregroundStyle(Theme.accent)
                }
                .font(.footnote)
            } else {
                Label("Prestito estinto: tutte le rate sono state pagate.", systemImage: "checkmark.seal.fill")
                    .font(.footnote)
                    .foregroundStyle(Theme.income)
            }

            if payer == nil {
                Label("Scegli il conto da cui pagare le rate (Modifica conto): senza, le rate non vengono registrate.", systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote)
                    .foregroundStyle(Theme.warning)
            } else if let payer {
                Text("Le rate vengono registrate da sole sul conto «\(payer.name)».")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            NavigationLink {
                LoanScheduleView(account: account)
            } label: {
                Label("Piano di ammortamento", systemImage: "list.number")
                    .font(.footnote.weight(.medium))
            }
        }
    }
}
