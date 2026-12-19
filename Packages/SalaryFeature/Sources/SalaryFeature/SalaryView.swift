#if canImport(SwiftUI)
import SwiftUI
import TipKit
import EconomyKit

/// Lön module entry point — ported from fkassa-app's salaryApp.swift.
/// Root is NewContentView (Skatt / Lön / Föräldrapenning tabs) with the
/// two-step onboarding sheets and immediate-frequency tips.
public struct SalaryView: View {
    @AppStorage("hasShownOnboarding") var hasShownOnboarding = false
    @State private var showSecondOnboarding = false
    @State private var settings = CalcSettings.shared

    public init() {}

    public var body: some View {
        let displayFirstSheetBinding = Binding<Bool>(
            get: {
                if hasShownOnboarding {
                    return false
                } else {
                    return true
                }
            },
            set: { newValue in
                if newValue {
                    hasShownOnboarding = false
                } else {
                    hasShownOnboarding = true
                }
            }
        )

        NewContentView(settings: settings)
            .task {
                try? Tips.configure([
                    .displayFrequency(.immediate),
                    .datastoreLocation(.applicationDefault)
                ])
            }
            .sheet(isPresented: displayFirstSheetBinding) {
                OnboardingView(model: OnboardingViewModel(type: .start), dismissal: displayFirstSheetBinding)
                    .onDisappear {
                        showSecondOnboarding = true
                        hasShownOnboarding = true
                    }
            }
            .sheet(isPresented: $showSecondOnboarding) {
                OnboardingView(model: OnboardingViewModel(type: .features), dismissal: $showSecondOnboarding)
                    .onDisappear {
                        hasShownOnboarding = true
                        showSecondOnboarding = false
                    }
            }
    }
}
#endif