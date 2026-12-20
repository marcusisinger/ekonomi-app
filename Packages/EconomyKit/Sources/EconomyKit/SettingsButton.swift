#if canImport(SwiftUI)
import SwiftUI

/// Gear button that opens the global Settings screen via `SettingsRequester`.
/// Lives in each tab's top header (a `safeAreaInset`), because a child
/// NavigationStack's toolbar is covered by the inset's background.
public struct SettingsButton: View {
    public init() {}

    public var body: some View {
        Button {
            SettingsRequester.shared.request()
        } label: {
            Image(systemName: "gearshape")
                .font(.title3)
                .padding(6)
                .background(Color(.secondarySystemBackground), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(EconomyLocale.isSwedish ? "Inställningar" : "Settings")
        .accessibilityIdentifier("settings-gear")
    }
}
#endif
