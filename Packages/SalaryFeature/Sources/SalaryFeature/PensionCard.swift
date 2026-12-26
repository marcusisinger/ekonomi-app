#if os(iOS)
import SwiftUI
import EconomyKit

/// Pension-savings estimate card for the Lön tab, shown below the
/// ruler when a salary is entered. Pure display + per-member
/// preferences (company-pension preset, private saving) persisted
/// via CalcSettings; the math lives in EconomyKit's
/// `estimatePension`. Informational only — these amounts are not
/// part of net pay.
struct PensionCard: View {
    let settings: CalcSettings
    /// Gross monthly salary (rounded, as used for tax).
    let salary: Int
    let year: Int

    @ObservedObject private var householdStore = HouseholdStore.shared

    private var memberID: UUID? { householdStore.selectedMember?.id }
    private var isSwedish: Bool { EconomyLocale.isSwedish }

    private var preset: CompanyPensionPreset {
        settings.pensionPreset(forMemberID: memberID)
    }

    private var estimate: PensionEstimate {
        // Private pension is deliberately not fed in here: it is a
        // household amount edited as a Sparande row in Budget, not a
        // per-member stepper. The estimate covers the automatic
        // pillars only.
        estimatePension(PensionEstimateInput(
            grossMonthlySalary: Double(salary),
            inkomstbasbelopp: PensionEstimateInput.inkomstbasbelopp(forYear: year),
            companyPension: preset
        ))
    }

    var body: some View {
        let est = estimate
        VStack(spacing: 10) {
            HStack {
                Text(isSwedish ? "Pension" : "Pension").bold()
                Spacer()
                Text("\(kr(Int(est.totalMonthly.rounded()))) \(isSwedish ? "kr/mån" : "kr/mo")")
                    .font(.subheadline.weight(.semibold))
            }

            row(isSwedish ? "Inkomstpension (16 %)" : "Income pension (16%)",
                kr(Int(est.inkomstpensionMonthly.rounded())))
            row(isSwedish ? "Premiepension (2,5 %)" : "Premium pension (2.5%)",
                kr(Int(est.premiepensionMonthly.rounded())))
            if preset != .none {
                row(presetName(preset), kr(Int(est.companyPensionMonthly.rounded())))
            }
            Divider()

            Picker(isSwedish ? "Arbetspension" : "Occupational pension", selection: presetKindBinding) {
                Text(isSwedish ? "Ingen" : "None").tag("none")
                Text("ITP 1 / SAF-LO").tag("itp1OrSafLo")
                Text("ITP 2").tag("itp2")
                Text("KAP-KL").tag("kapKL")
                Text(isSwedish ? "Egen procentsats" : "Custom rate").tag("custom")
            }
            .pickerStyle(.menu)

            if case .custom = preset {
                customRateField
            }

            Text(isSwedish
                 ? "Egen pension ingår inte här — lägg den under Budget → Sparande."
                 : "Private pension isn't included here — add it under Budget → Savings.")
                .font(.footnote).foregroundStyle(.secondary)

            Text(isSwedish
                 ? "Grov uppskattning vid dagens satser. ITP 2 visar bara ITPK (2 %) — den förmånsbestämda delen ingår inte. Allmän pension takas vid 7,5 × inkomstbasbeloppet."
                 : "Rough estimate at current rates. ITP 2 shows only ITPK (2%) — the benefit-based part is not included. Public pension is capped at 7.5 × the income base amount.")
                .font(.footnote).foregroundStyle(.secondary)
                .multilineTextAlignment(.leading)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16)
            .stroke(Color.secondary.opacity(0.25), lineWidth: 1))
        .padding(.horizontal)
        .padding(.bottom, 12)
        // Publish the household-wide pension accrual (all members)
        // for the Hem savings card whenever this member's estimate
        // changes. Private pension is excluded — it comes from
        // Budget → Sparande.
        .task(id: estimate) { publishPensionAccrual(settings: settings, year: year) }
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).font(.footnote).foregroundStyle(.secondary)
            Spacer()
            Text(value).font(.subheadline.weight(.semibold))
        }
    }

    private var presetKindBinding: Binding<String> {
        Binding(
            get: {
                switch preset {
                case .none: return "none"
                case .itp1OrSafLo: return "itp1OrSafLo"
                case .itp2: return "itp2"
                case .kapKL: return "kapKL"
                case .custom: return "custom"
                }
            },
            set: { kind in
                switch kind {
                case "itp1OrSafLo": settings.setPensionPreset(.itp1OrSafLo, forMemberID: memberID)
                case "itp2": settings.setPensionPreset(.itp2, forMemberID: memberID)
                case "kapKL": settings.setPensionPreset(.kapKL, forMemberID: memberID)
                case "custom":
                    // Keep a previously entered rate when switching in.
                    var rate = 0.0
                    if case .custom(let existing) = preset { rate = existing }
                    settings.setPensionPreset(.custom(rate: rate), forMemberID: memberID)
                default: settings.setPensionPreset(.none, forMemberID: memberID)
                }
            }
        )
    }

    private var customRateField: some View {
        HStack {
            Text(isSwedish ? "Procentsats" : "Rate")
                .font(.footnote).foregroundStyle(.secondary)
            Spacer()
            TextField("", text: customRateTextBinding)
                .keyboardType(.decimalPad)
                .frame(width: 70)
                .multilineTextAlignment(.trailing)
                .textFieldStyle(.roundedBorder)
            Text("%").foregroundStyle(.secondary)
        }
    }

    private var customRateTextBinding: Binding<String> {
        Binding(
            get: {
                if case .custom(let rate) = preset {
                    return rate <= 0 ? "" : String(format: "%.1f", rate * 100)
                }
                return ""
            },
            set: { text in
                let cleaned = text.replacingOccurrences(of: ",", with: ".")
                if let percent = Double(cleaned), percent >= 0 {
                    settings.setPensionPreset(.custom(rate: percent / 100), forMemberID: memberID)
                }
            }
        )
    }

    private func presetName(_ preset: CompanyPensionPreset) -> String {
        switch preset {
        case .none: return isSwedish ? "Arbetspension" : "Occupational pension"
        case .itp1OrSafLo: return "ITP 1 / SAF-LO"
        case .itp2: return "ITP 2"
        case .kapKL: return "KAP-KL"
        case .custom(let rate): return String(format: "%.1f %%", rate * 100)
        }
    }

    private static let krFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.groupingSeparator = " "
        f.maximumFractionDigits = 0
        return f
    }()

    private func kr(_ value: Int) -> String {
        Self.krFormatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }
}

/// Publishes the household-wide pension accrual (all members with a
/// salary) to the shared store for the Hem savings card. Private
/// pension is excluded — it comes from Budget → Sparande. Called by
/// PensionCard when an estimate changes and by the app at launch.
public func publishPensionAccrual(settings: CalcSettings, year: Int) {
    var total = 0.0
    for member in HouseholdStore.shared.household.members {
        let memberSalary = settings.salary(forMemberID: member.id)
        guard memberSalary > 0 else { continue }
        let est = estimatePension(PensionEstimateInput(
            grossMonthlySalary: Double(memberSalary),
            inkomstbasbelopp: PensionEstimateInput.inkomstbasbelopp(forYear: year),
            companyPension: settings.pensionPreset(forMemberID: member.id)
        ))
        total += est.publicPensionMonthly + est.companyPensionMonthly
    }
    EconomyStore.shared.update {
        $0.pensionAccrualMonthly = total > 0 ? Int(total.rounded()) : nil
    }
}
#endif
