#if canImport(SwiftUI)
import SwiftUI

/// Top-of-screen context bar showing the current household. Shown on every
/// tab (Inkomst, Budget, Lån) so the household context is always visible.
/// Tapping it opens Settings, where the household and its members are edited.
public struct HouseholdBar: View {
    @ObservedObject private var householdStore = HouseholdStore.shared

    public init() {}

    public var body: some View {
        let name = householdStore.household.name.trimmingCharacters(in: .whitespaces)
        Button {
            SettingsRequester.shared.request()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "house.fill")
                    .font(.footnote)
                Text(name.isEmpty ? (EconomyLocale.isSwedish ? "Hushåll" : "Household") : name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .foregroundStyle(name.isEmpty ? .secondary : .primary)
                Image(systemName: "chevron.down")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color(.secondarySystemBackground), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(EconomyLocale.isSwedish ? "Hushåll" : "Household")
    }
}
#endif
