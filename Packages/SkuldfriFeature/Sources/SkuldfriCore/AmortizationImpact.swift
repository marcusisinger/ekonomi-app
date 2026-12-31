import Foundation
import EconomyKit

/// Default share of the disposable budget surplus suggested as an extra
/// monthly amortization payment.
public let extraAmortizationSurplusShare = 0.25

extension Loan {
    /// Convert the current and future yearly bills into a monthly profile for
    /// the extra-amortization scenario. The profile starts at the current
    /// schedule year (or the first year of a future loan), matching
    /// `Loan.loanPayment(for:)`.
    public var amortizationProfile: LoanAmortizationProfile? {
        guard let size, size > 0, years > 0, owed > 0 else { return nil }
        let schedule = paybackSchedule
        let lastOffset = start + years - 1
        guard lastOffset >= 0, !schedule.isEmpty else { return nil }

        let firstRemainingYear = max(0, start)
        guard let firstIndex = schedule.firstIndex(where: { $0.year == firstRemainingYear }) else {
            return nil
        }
        let currentBill = schedule[firstIndex]

        // `Bill.owed` is the debt after that calendar year. The debt at the
        // beginning of the current year is therefore the previous bill's
        // ending debt, except in the loan's first year.
        let startingDebt: Double
        if currentBill.year == start {
            startingDebt = Double(owed)
        } else if let previous = schedule.first(where: { $0.year == currentBill.year - 1 }) {
            startingDebt = previous.owed
        } else {
            startingDebt = Double(owed)
        }
        guard startingDebt > Double(restOwed) else { return nil }

        let monthlyPayment = currentBill.monthlyInterest + currentBill.monthlyMortgage
        guard monthlyPayment > 0 else { return nil }

        // Keep the yearly interest convention used by `paybackSchedule`:
        // each year's interest is based on the debt at the start of that year.
        // The first bill can represent only part of a calendar year when the
        // loan started mid-year; later bills represent complete years.
        var annualRates: [Double] = []
        var monthsInYear: [Int] = []
        for (index, bill) in schedule[firstIndex...].enumerated() {
            let billMonthlyPayment = bill.monthlyInterest + bill.monthlyMortgage
            var months = 12
            if index == 0, billMonthlyPayment > 0 {
                months = Int((bill.due / billMonthlyPayment).rounded())
            }
            months = min(12, max(1, months))
            let annualRate = bill.interestRate ?? interest(forYear: loanReferenceYear + bill.year)
            annualRates.append(max(0, annualRate / 100))
            monthsInYear.append(months)
        }
        guard !annualRates.isEmpty, annualRates.count == monthsInYear.count else { return nil }

        return LoanAmortizationProfile(
            remainingDebt: startingDebt,
            monthlyPayment: monthlyPayment,
            monthlyPrincipal: currentBill.monthlyMortgage,
            annualInterestRates: annualRates,
            monthsInYear: monthsInYear,
            balloonDebt: Double(restOwed),
            annuity: annuitet
        )
    }
}

private struct AmortizationSimulation {
    let interest: Double
    let months: Int
}

/// Simulate one profile with an additional monthly principal payment. For an
/// annuity the total payment increases by `extraMonthly`; for a flat loan the
/// principal payment increases by `extraMonthly` and interest falls with debt.
private func simulateAmortization(
    _ profile: LoanAmortizationProfile,
    extraMonthly: Double
) -> AmortizationSimulation? {
    let target = max(0, profile.balloonDebt)
    guard extraMonthly >= 0,
          profile.remainingDebt > target,
          !profile.annualInterestRates.isEmpty,
          profile.annualInterestRates.count == profile.monthsInYear.count else { return nil }

    var debt = profile.remainingDebt
    var interestTotal = 0.0
    var months = 0

    for (annualRate, monthsThisYear) in zip(profile.annualInterestRates, profile.monthsInYear) {
        guard monthsThisYear > 0 else { continue }
        // Match Loan.paybackSchedule: interest for a calendar year is calculated
        // from the debt at the beginning of that year, not month by month.
        let interestThisYear = debt * max(0, annualRate) / 12.0
        for _ in 0..<monthsThisYear {
            guard debt > target + 0.0001 else {
                return AmortizationSimulation(interest: interestTotal, months: months)
            }
            let principal: Double
            if profile.annuity {
                principal = profile.monthlyPayment + extraMonthly - interestThisYear
            } else {
                principal = profile.monthlyPrincipal + extraMonthly
            }
            guard principal > 0 else { return nil }

            debt -= principal
            if debt < target { debt = target }
            interestTotal += interestThisYear
            months += 1
            if debt <= target + 0.0001 {
                return AmortizationSimulation(interest: interestTotal, months: months)
            }
        }
    }

    // A profile built from a valid schedule should finish within one krona of
    // its target. Refuse incomplete or non-amortizing profiles rather than
    // showing a misleading saving.
    guard debt <= target + 1.0 else { return nil }
    return AmortizationSimulation(interest: interestTotal, months: months)
}

/// Calculate the benefit of adding `extraMonthly` to the current loan
/// payments. The extra amount is distributed in proportion to each loan's
/// current principal payment, so the scenario never spends more than the
/// suggested amount in total. `monthsSaved` is the largest reduction among
/// the loans; the banner describes it as an "up to" saving.
public func extraAmortizationImpact(
    for profiles: [LoanAmortizationProfile],
    extraMonthly: Double
) -> AmortizationImpact? {
    guard extraMonthly >= 1 else { return nil }

    let validProfiles = profiles.compactMap { profile -> (LoanAmortizationProfile, AmortizationSimulation)? in
        guard let baseline = simulateAmortization(profile, extraMonthly: 0) else { return nil }
        return (profile, baseline)
    }
    guard !validProfiles.isEmpty else { return nil }

    let totalPrincipal = validProfiles.reduce(0.0) { result, element in
        result + max(0, element.0.monthlyPrincipal)
    }
    var baselineInterest = 0.0
    var newInterest = 0.0
    var monthsSaved = 0

    for (profile, baseline) in validProfiles {
        let allocation: Double
        if totalPrincipal > 0 {
            allocation = extraMonthly * max(0, profile.monthlyPrincipal) / totalPrincipal
        } else {
            allocation = extraMonthly / Double(validProfiles.count)
        }
        guard let improved = simulateAmortization(profile, extraMonthly: allocation) else { return nil }
        baselineInterest += baseline.interest
        newInterest += improved.interest
        monthsSaved = max(monthsSaved, baseline.months - improved.months)
    }

    let interestSaved = baselineInterest - newInterest
    guard interestSaved > 0.5 || monthsSaved > 0 else { return nil }
    return AmortizationImpact(
        extraMonthly: Int(extraMonthly.rounded()),
        interestSaved: max(0, Int(interestSaved.rounded())),
        monthsSaved: max(0, monthsSaved)
    )
}

/// Build the shared surplus suggestion and, when the loan profiles are
/// available, attach the calculated extra-amortization impact.
public func extraAmortizationSuggestion(
    balance: Int?,
    loanPaymentMonthly: Double?,
    loanProfiles: [LoanAmortizationProfile],
    extraShare: Double = extraAmortizationSurplusShare
) -> SurplusSuggestion? {
    guard let base = surplusSuggestion(
        balance: balance,
        loanPaymentMonthly: loanPaymentMonthly
    ) else { return nil }
    guard let balance, extraShare > 0 else { return base }

    let share = min(1.0, extraShare)
    let extraMonthly = max(1, Int((Double(balance) * share).rounded()))
    let impact = extraAmortizationImpact(
        for: loanProfiles,
        extraMonthly: Double(extraMonthly)
    )
    return SurplusSuggestion(
        amount: base.amount,
        loanPaymentMonthly: base.loanPaymentMonthly,
        impact: impact,
        extraMonthly: extraMonthly
    )
}
