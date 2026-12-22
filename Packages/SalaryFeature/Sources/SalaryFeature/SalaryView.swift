#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

/// Lön module entry point — ported from fkassa-app's salaryApp.swift.
/// Root is NewContentView (the salary ruler). First-launch guidance is the
/// guided tour in the Hem tab (GuidedTour); this view shows no onboarding.
public struct SalaryView: View {
    @State private var settings = CalcSettings.shared

    public init() {}

    public var body: some View {
        NewContentView(settings: settings)
    }
}
#endif