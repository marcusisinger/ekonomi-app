#if os(iOS)
import SwiftUI
import EconomyKit

/// Lön module entry point — ported from fkassa-app's salaryApp.swift.
/// Root is NewContentView (the salary ruler). First-launch guidance is the
/// guided tour in the Hem tab (GuidedTour); this view shows no onboarding.
public struct SalaryView: View {
    @State private var settings = CalcSettings.shared
    private let onApiStatusChange: () -> Void

    public init(onApiStatusChange: @escaping () -> Void = {}) {
        self.onApiStatusChange = onApiStatusChange
    }

    public var body: some View {
        NewContentView(settings: settings, onApiStatusChange: onApiStatusChange)
    }
}
#endif