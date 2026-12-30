#if canImport(SwiftUI)
import SwiftUI

/// The Pro-only icon pack shown below the free icons in Budget and Loans.
/// Free users see a lock and are taken to the paywall when they tap an icon.
public struct ProSymbolPicker: View {
    @Binding public var symbol: String
    public let tint: Color

    @ObservedObject private var store = StoreManager.shared
    @State private var showPaywall = false
    private var columns = Array(repeating: GridItem(.flexible()), count: 6)

    public init(symbol: Binding<String>, tint: Color = .primary) {
        _symbol = symbol
        self.tint = tint
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !store.isPro {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles")
                        .foregroundStyle(.tint)
                    Text(EconomyLocale.isSwedish ? "Pro-ikonpaket" : "Pro icon pack")
                        .font(.headline)
                    Spacer()
                    Text("PRO")
                        .font(.caption2.bold())
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.accentColor.opacity(0.12), in: Capsule())
                }
                Text(EconomyLocale.isSwedish
                     ? "Fler ikoner för budgetkategorier och lån. Lås upp paketet en gång och använd det överallt."
                     : "More icons for budget categories and loans. Unlock the pack once and use it everywhere.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(CategorySymbols.proSymbolNames, id: \.self) { item in
                    Button {
                        if store.isPro {
                            symbol = item
                        } else {
                            showPaywall = true
                        }
                    } label: {
                        ZStack(alignment: .bottomTrailing) {
                            Image(systemName: item)
                                .font(.title2)
                                .foregroundStyle(tint)
                                .frame(width: 44, height: 44)
                            if !store.isPro {
                                Image(systemName: "lock.fill")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .padding(3)
                                    .background(Color.secondary.opacity(0.18), in: Circle())
                            }
                        }
                        .background(symbol == item
                                    ? Color.accentColor.opacity(0.12)
                                    : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(EconomyLocale.isSwedish
                                        ? "Pro-ikon: \(item)"
                                        : "Pro icon: \(item)")
                }
            }
        }
        .accessibilityIdentifier("pro-icon-pack-picker")
        .sheet(isPresented: $showPaywall) {
            PaywallView()
        }
    }
}

/// A non-interactive preview used by the paywall's feature showcase.
struct ProSymbolPromo: View {
    private var columns = Array(repeating: GridItem(.flexible()), count: 6)
    private let previewSymbols = [
        "tray.and.arrow.down.fill",
        "fork.knife.circle.fill",
        "wallet.pass.fill",
        "tree.fill",
        "music.note",
        "crown.fill"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .foregroundStyle(.tint)
                Text(EconomyLocale.isSwedish ? "Fler ikoner i Pro" : "More icons in Pro")
                    .font(.headline)
                Spacer()
                Text(EconomyLocale.isSwedish ? "INGÅR I PRO" : "INCLUDED IN PRO")
                    .font(.caption2.bold())
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Color.accentColor.opacity(0.12), in: Capsule())
            }
            Text(EconomyLocale.isSwedish
                 ? "Ett paket med fler ikoner för budgetkategorier och lån. Lås upp det en gång och använd det överallt."
                 : "A pack of more icons for budget categories and loans. Unlock it once and use it everywhere.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(previewSymbols, id: \.self) { item in
                    Image(systemName: item)
                        .font(.title2)
                        .foregroundStyle(.tint)
                        .frame(maxWidth: .infinity, minHeight: 38)
                }
            }
        }
        .padding()
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
        .accessibilityIdentifier("pro-icon-pack-promo")
    }
}
#endif
