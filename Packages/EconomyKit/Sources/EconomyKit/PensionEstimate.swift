import Foundation

/// Pure pension-savings estimate math. No UI, no fetching — the caller
/// supplies the gross monthly salary and the current year's
/// inkomstbasbelopp (IBB), and this returns the monthly amounts that
/// would be paid in. Informational only: these amounts are not part
/// of net pay.
///
/// Rates verified 2026-12-25 (see docs/v1.1-tracker.md, item 3):
/// - Public pension: 16% inkomstpension + 2.5% premiepension of
///   pensionable income, capped at 7.5 × inkomstbasbelopp per year.
///   (Riksdagen / Pensionsmyndigheten. Note: the cap is on the
///   *inkomst*basbelopp, not the prisbasbelopp — PBB is the Fkassa
///   ceiling, a different number.)
/// - IBB 2026 = 83 400 kr (Regeringen, 2025-11-06, SFS 2025:1002).
/// - ITP 1 / Avtalspension SAF-LO: 4.5% of salary up to 7.5 × IBB,
///   30% above (avtalat.se FAQ).
/// - ITP 2: ITPK is 2% of salary. The benefit-based part (förmåns-
///   bestämd pension) is not a percentage of salary and is NOT
///   estimated here — only the ITPK part. The UI must say so.
/// - KAP-KL: 4.5% up to 30 × IBB (Vindeln kommun personnel page;
///   least-verified rate — re-check before the UI ships).
/// - Private pension (tilläggspension) is fully individual: the
///   caller passes a manual monthly amount.
///
/// Assumes pensionable income (age 18+). All amounts are kr/month,
/// unrounded Doubles; the UI formats them.

public enum CompanyPensionPreset: Equatable, Sendable {
    case none
    /// ITP 1 (private-sector white-collar) or Avtalspension SAF-LO:
    /// 4.5% up to 7.5 × IBB, 30% above.
    case itp1OrSafLo
    /// ITP 2: only the ITPK part (2% of salary) is estimated; the
    /// benefit-based part is not a % of salary and is omitted.
    case itp2
    /// KAP-KL (municipal): 4.5% up to 30 × IBB.
    case kapKL
    /// User-entered flat rate, e.g. 0.045 for 4.5%.
    case custom(rate: Double)
}

public struct PensionEstimateInput: Equatable, Sendable {
    /// Gross monthly salary in kr.
    public var grossMonthlySalary: Double
    /// Current year's inkomstbasbelopp in kr (83 400 for 2026).
    public var inkomstbasbelopp: Double
    public var companyPension: CompanyPensionPreset
    /// Manual monthly private pension saving in kr.
    public var privatePensionMonthly: Double

    public init(
        grossMonthlySalary: Double,
        inkomstbasbelopp: Double,
        companyPension: CompanyPensionPreset = .none,
        privatePensionMonthly: Double = 0
    ) {
        self.grossMonthlySalary = grossMonthlySalary
        self.inkomstbasbelopp = inkomstbasbelopp
        self.companyPension = companyPension
        self.privatePensionMonthly = privatePensionMonthly
    }

    /// IBB for 2026 (Regeringen 2025-11-06, SFS 2025:1002). Fallback
    /// for callers that don't fetch the live value.
    public static let inkomstbasbelopp2026 = 83_400.0

    /// Known inkomstbasbelopp values by year. SCB's Doris API carries
    /// no IBB table (only prisbasbelopp, PR0101E — verified
    /// 2026-12-26 by browsing PR/OE/AM/HE/AA), so these are hardcoded
    /// and must be updated each autumn when the new value is set.
    /// Unknown years fall back to the latest known value.
    public static func inkomstbasbelopp(forYear year: Int) -> Double {
        switch year {
        case 2026: return 83_400
        case 2025: return 80_600
        case 2024: return 76_200
        default: return inkomstbasbelopp2026
        }
    }
}

public struct PensionEstimate: Equatable, Sendable {
    /// Salary after the 7.5 × IBB cap — the base for public pension.
    public var pensionableMonthly: Double
    public var inkomstpensionMonthly: Double
    public var premiepensionMonthly: Double
    public var companyPensionMonthly: Double
    public var privatePensionMonthly: Double

    public var publicPensionMonthly: Double {
        inkomstpensionMonthly + premiepensionMonthly
    }

    public var totalMonthly: Double {
        publicPensionMonthly + companyPensionMonthly + privatePensionMonthly
    }
}

public func estimatePension(_ input: PensionEstimateInput) -> PensionEstimate {
    let salary = max(input.grossMonthlySalary, 0)
    let ibb = max(input.inkomstbasbelopp, 0)
    let privateAmount = max(input.privatePensionMonthly, 0)

    // Public pension: 16% + 2.5% of pensionable income, capped at
    // 7.5 × IBB per year.
    let pensionableMonthly = min(salary, 7.5 * ibb / 12)
    let inkomstpension = 0.16 * pensionableMonthly
    let premiepension = 0.025 * pensionableMonthly

    let companyPension = companyPensionMonthly(
        salary: salary, ibb: ibb, preset: input.companyPension
    )

    return PensionEstimate(
        pensionableMonthly: pensionableMonthly,
        inkomstpensionMonthly: inkomstpension,
        premiepensionMonthly: premiepension,
        companyPensionMonthly: companyPension,
        privatePensionMonthly: privateAmount
    )
}

private func companyPensionMonthly(salary: Double, ibb: Double, preset: CompanyPensionPreset) -> Double {
    switch preset {
    case .none:
        return 0
    case .itp1OrSafLo:
        // 4.5% up to 7.5 × IBB, 30% on the part above.
        let ceiling = 7.5 * ibb / 12
        return 0.045 * min(salary, ceiling) + 0.30 * max(salary - ceiling, 0)
    case .itp2:
        // ITPK only; benefit-based part is not estimated.
        return 0.02 * salary
    case .kapKL:
        return 0.045 * min(salary, 30 * ibb / 12)
    case .custom(let rate):
        return min(max(rate, 0), 1) * salary
    }
}
