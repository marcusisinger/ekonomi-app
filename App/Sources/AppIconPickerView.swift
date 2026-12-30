#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

extension AppIconStyle {
    var displayName: String {
        switch self {
        case .bookman: return "Bookman"
        case .lato: return "Lato"
        case .flat: return EconomyLocale.isSwedish ? "Platt" : "Flat"
        case .ocean: return "Ocean"
        case .bill: return EconomyLocale.isSwedish ? "Sed el" : "Bill"
        case .card: return EconomyLocale.isSwedish ? "Kort" : "Card"
        }
    }
}

/// Full-screen icon-pack list pushed from Settings. The primary style is
/// always available; alternate styles open the Pro paywall when locked.
struct AppIconPickerView: View {
    @ObservedObject private var store = StoreManager.shared
    @ObservedObject private var iconSwitcher = AppIconSwitcher.shared
    @State private var showPaywall = false

    private var currentStyle: AppIconStyle {
        store.isPro ? iconSwitcher.selectedStyle : .bookman
    }

    var body: some View {
        List {
            if let errorMessage = iconSwitcher.errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            ForEach(AppIconStyle.allCases) { style in
                Button {
                    if style.isProOnly && !store.isPro {
                        showPaywall = true
                    } else {
                        iconSwitcher.errorMessage = nil
                        iconSwitcher.select(style)
                    }
                } label: {
                    appIconRow(style)
                }
                .buttonStyle(.plain)
                .disabled(iconSwitcher.isUpdating)
                .accessibilityIdentifier("app-icon-\(style.rawValue)")
                .accessibilityLabel(style.displayName)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(EconomyLocale.isSwedish ? "App-ikon" : "App icon")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showPaywall) { PaywallView() }
    }

    private func appIconRow(_ style: AppIconStyle) -> some View {
        let locked = style.isProOnly && !store.isPro
        let selected = !locked && currentStyle == style
        return HStack(spacing: 14) {
            ZStack(alignment: .bottomTrailing) {
                Image(style.previewName)
                    .resizable()
                    .frame(width: 58, height: 58)
                    .clipShape(RoundedRectangle(cornerRadius: 13))
                    .opacity(locked ? 0.45 : 1)
                if locked {
                    Image(systemName: "lock.fill")
                        .font(.caption2)
                        .foregroundStyle(.white)
                        .padding(4)
                        .background(Color.black.opacity(0.45), in: Circle())
                }
            }
            Text(style.displayName)
                .foregroundStyle(locked ? .secondary : .primary)
            Spacer()
            if selected {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.tint)
            }
        }
        .padding(.vertical, 8)
    }
}
#endif
