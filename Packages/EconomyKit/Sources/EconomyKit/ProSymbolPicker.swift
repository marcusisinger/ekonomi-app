#if canImport(SwiftUI)
import SwiftUI

/// One continuously scrolling, categorized icon catalog for Budget and Loans.
/// Pro symbols stay in the list when locked; tapping one opens the paywall.
public struct SymbolCatalogView: View {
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
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                if !store.isPro {
                    proUnlockRow
                }
                ForEach(SymbolCategory.allCases) { category in
                    symbolSection(category)
                }
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("pro-icon-pack-picker")
        .sheet(isPresented: $showPaywall) {
            PaywallView()
        }
    }

    private var proUnlockRow: some View {
        Button {
            showPaywall = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "lock.fill")
                    .foregroundStyle(.secondary)
                Text(EconomyLocale.isSwedish ? "Pro-ikonpaket" : "Pro icon pack")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(EconomyLocale.isSwedish ? "Lås upp" : "Unlock")
                    .font(.subheadline.bold())
                    .foregroundStyle(tint)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("pro-icon-pack-unlock")
    }

    private func symbolSection(_ category: SymbolCategory) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(category.title(isSwedish: EconomyLocale.isSwedish))
                .font(.headline)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(category.symbolNames, id: \.self) { item in
                    symbolButton(item)
                }
            }
        }
    }

    private func symbolButton(_ item: String) -> some View {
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
                    .opacity(store.isPro || !CategorySymbols.isProSymbol(item) ? 1 : 0.5)
                    .frame(width: 44, height: 44)
                if !store.isPro && CategorySymbols.isProSymbol(item) {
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
        .accessibilityLabel(accessibilityLabel(for: item))
    }

    private func accessibilityLabel(for item: String) -> String {
        if CategorySymbols.isProSymbol(item) {
            return EconomyLocale.isSwedish ? "Pro-ikon: \(item)" : "Pro icon: \(item)"
        }
        return EconomyLocale.isSwedish ? "Ikon: \(item)" : "Icon: \(item)"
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
