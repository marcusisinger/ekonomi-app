#if canImport(SwiftUI)
import SwiftUI
import Combine

/// Observable wrapper around `EconomyStore` for SwiftUI views. The store itself
/// stays plain Swift (Linux-testable); this shim is the only reactive wiring.
public final class EconomyStoreModel: ObservableObject {
    @Published public private(set) var values: EconomyValues
    @Published public private(set) var tabRequest: EconomyTab?

    private let store: EconomyStore
    private var token: UUID?

    public init(store: EconomyStore = .shared) {
        self.store = store
        self.values = store.values
        self.tabRequest = store.pendingTabRequest
        self.token = store.observe { [weak self] values, tab in
            guard let self else { return }
            if Thread.isMainThread {
                self.apply(values: values, tab: tab)
            } else {
                DispatchQueue.main.async { self.apply(values: values, tab: tab) }
            }
        }
    }

    deinit {
        if let token { store.removeObserver(token) }
    }

    public func setTipsEnabled(_ enabled: Bool) {
        store.setTipsEnabled(enabled)
    }

    public func dismissAmortizationTip() {
        store.dismissAmortizationTip()
    }

    private func apply(values: EconomyValues, tab: EconomyTab?) {
        self.values = values
        self.tabRequest = tab
    }
}

/// Cross-tab suggestion banner: "surplus — consider extra amortization".
/// Shown on Budget, Loans, and Home when the surplus suggestion fires.
public struct SurplusBanner: View {
    let suggestion: SurplusSuggestion
    /// Tab the button switches to.
    let targetTab: EconomyTab
    let targetTitle: String
    public var onDismiss: (() -> Void)?

    public init(suggestion: SurplusSuggestion, targetTab: EconomyTab, targetTitle: String, onDismiss: (() -> Void)? = nil) {
        self.suggestion = suggestion
        self.targetTab = targetTab
        self.targetTitle = targetTitle
        self.onDismiss = onDismiss
    }

    private var swedish: Bool { EconomyLocale.isSwedish }

    private var impactTitle: String {
        guard let extraMonthly = suggestion.extraMonthly ?? suggestion.impact?.extraMonthly else {
            return swedish ? "Tänk på extra amortering" : "Consider extra mortgage payments"
        }
        return swedish
            ? "Extra amortering: \(EconomyLocale.kr(extraMonthly)) kr/mån"
            : "Extra mortgage payment: \(EconomyLocale.kr(extraMonthly)) kr/month"
    }

    private var impactDetail: String? {
        guard let impact = suggestion.impact else { return nil }
        var parts: [String] = []
        if impact.interestSaved > 0 {
            parts.append(swedish
                         ? "Spara \(EconomyLocale.kr(impact.interestSaved)) kr i ränta"
                         : "Save \(EconomyLocale.kr(impact.interestSaved)) kr in interest")
        }
        if impact.monthsSaved > 0 {
            parts.append(swedish
                         ? "upp till \(duration(impact.monthsSaved)) tidigare"
                         : "up to \(duration(impact.monthsSaved)) earlier")
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func duration(_ months: Int) -> String {
        let years = months / 12
        let remainingMonths = months % 12
        if years > 0 {
            let yearText: String
            if swedish {
                yearText = "\(years) år"
            } else {
                yearText = "\(years) \(years == 1 ? "year" : "years")"
            }
            if remainingMonths > 0 {
                let monthText: String
                if swedish {
                    monthText = "\(remainingMonths) mån"
                } else {
                    monthText = "\(remainingMonths) \(remainingMonths == 1 ? "month" : "months")"
                }
                return "\(yearText) \(monthText)"
            }
            return yearText
        }
        if swedish { return "\(months) mån" }
        return "\(months) \(months == 1 ? "month" : "months")"
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Image(systemName: "lightbulb.max.fill")
                    .font(.title3)
                    .foregroundStyle(Color.accentColor)
                Text(swedish
                     ? "Överskott \(EconomyLocale.kr(suggestion.amount)) kr"
                     : "Surplus \(EconomyLocale.kr(suggestion.amount)) kr")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Button {
                    EconomyStore.shared.prepareAmortizationSuggestion(suggestion)
                    EconomyStore.shared.requestTab(targetTab)
                } label: {
                    Text(targetTitle)
                        .font(.footnote.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("surplus-tip-loans")
                if let onDismiss {
                    Button(action: onDismiss) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(Color.secondary)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(EconomyLocale.isSwedish ? "Stäng tipset" : "Dismiss tip")
                    .accessibilityIdentifier("surplus-tip-dismiss")
                }
            }
            Text(impactTitle)
                .font(.footnote)
                .foregroundStyle(.secondary)
            if let impactDetail {
                Text(impactDetail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("surplus-impact-detail")
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.accentColor.opacity(0.12)))
        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
    }
}
#endif