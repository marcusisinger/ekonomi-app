public struct CategorySymbols {
public static func randomName() -> String {
        if let random = symbolNames.randomElement() {
            return random
        } else {
            return ""
        }
    }
    
public static func randomNames(_ number: Int) -> [String] {
        var names: [String] = []
        for _ in 0..<number {
            names.append(randomName())
        }
        return names
    }
    
public static var symbolNames: [String] = [
        "house.fill",
        "ticket.fill",
        "gamecontroller.fill",
        "theatermasks.fill",
        "banknote.fill",
        "books.vertical.fill",
        "paintbrush.pointed.fill",
        "globe.americas.fill",
        "building.2.fill",
        "gift.fill",
        "graduationcap.fill",
        "building.columns.fill",
        "comb.fill",
        "person.3.fill",
        "hammer.fill",
        "star.fill",
        "briefcase.fill",
        "tshirt.fill",
        "tag.fill",
        "airplane",
        "pawprint.fill",
        "cross.case.fill",
        "creditcard.fill",
        "dice.fill",
        "heart.fill",
        "camera.fill",
        "bicycle",
        "radio.fill",
        "car.fill",
        "map.fill",
        "heart.text.square.fill",
        "eyeglasses",
        "tram.fill",
        "basket.fill",
        "powerplug.fill",
        "lamp.desk.fill",
        "umbrella.fill",
        "tennisball.fill",
        "handbag.fill",
        "spigot.fill",
        "refrigerator.fill",
        "dollarsign",
        "cart.fill",
        "carrot.fill",
        "display",
        "network",
        "stroller.fill",
        "teddybear.fill"
    ]

    /// Additional SF Symbols included with Riksdaler Pro. Keep this separate
    /// from the free list so existing defaults and free pickers do not change.
    public static let proSymbolNames: [String] = [
        "fork.knife.circle.fill",
        "cup.and.saucer.fill",
        "wineglass.fill",
        "takeoutbag.and.cup.and.straw.fill",
        "arrow.up.right.square.fill",
        "arrow.down.left.square.fill",
        "wallet.pass.fill",
        "tray.and.arrow.down.fill",
        "chart.line.uptrend.xyaxis.circle.fill",
        "chart.bar.horizontal.page.fill",
        "lightbulb.fill",
        "bolt.fill",
        "flame.fill",
        "drop.fill",
        "wrench.and.screwdriver.fill",
        "tree.fill",
        "leaf.fill",
        "snowflake",
        "sun.max.fill",
        "moon.fill",
        "music.note",
        "film.fill",
        "tv.fill",
        "paintpalette.fill",
        "person.2.fill",
        "figure.walk",
        "figure.run",
        "dog",
        "cat",
        "crown.fill",
        "sparkles",
        "square.and.arrow.down.fill"
    ]

    /// The complete picker catalog for the current entitlement.
    public static func availableSymbolNames(isPro: Bool) -> [String] {
        isPro ? symbolNames + proSymbolNames : symbolNames
    }

    public static func isProSymbol(_ name: String) -> Bool {
        proSymbolNames.contains(name)
    }

    /// Symbols grouped for the shared icon picker. The original free and
    /// Pro arrays remain unchanged for defaults and entitlement checks.
    public static func symbols(for category: SymbolCategory) -> [String] {
        switch category {
        case .home:
            return [
                "house.fill", "building.2.fill", "building.columns.fill",
                "tag.fill", "refrigerator.fill"
            ]
        case .food:
            return [
                "basket.fill", "cart.fill", "carrot.fill",
                "fork.knife.circle.fill", "cup.and.saucer.fill", "wineglass.fill",
                "takeoutbag.and.cup.and.straw.fill"
            ]
        case .travel:
            return [
                "globe.americas.fill", "airplane", "bicycle", "car.fill",
                "map.fill", "tram.fill"
            ]
        case .work:
            return [
                "banknote.fill", "books.vertical.fill", "graduationcap.fill",
                "briefcase.fill", "cross.case.fill", "creditcard.fill", "dollarsign",
                "heart.text.square.fill", "arrow.up.right.square.fill",
                "arrow.down.left.square.fill", "wallet.pass.fill",
                "tray.and.arrow.down.fill", "chart.line.uptrend.xyaxis.circle.fill",
                "chart.bar.horizontal.page.fill", "square.and.arrow.down.fill"
            ]
        case .family:
            return [
                "ticket.fill", "gamecontroller.fill", "theatermasks.fill", "gift.fill",
                "comb.fill", "person.3.fill", "star.fill", "tshirt.fill",
                "pawprint.fill", "heart.fill", "camera.fill", "radio.fill",
                "eyeglasses", "tennisball.fill", "handbag.fill", "stroller.fill",
                "teddybear.fill", "paintbrush.pointed.fill", "dice.fill",
                "music.note", "film.fill", "tv.fill", "paintpalette.fill",
                "person.2.fill", "figure.walk", "figure.run", "dog", "cat",
                "crown.fill", "sparkles"
            ]
        case .nature:
            return [
                "hammer.fill", "umbrella.fill", "powerplug.fill", "lamp.desk.fill",
                "spigot.fill", "display", "network", "lightbulb.fill", "bolt.fill",
                "flame.fill", "drop.fill", "wrench.and.screwdriver.fill", "tree.fill",
                "leaf.fill", "snowflake", "sun.max.fill", "moon.fill"
            ]
        }
    }
}

/// Localized groups used by the single, continuously scrolling icon list.
public enum SymbolCategory: String, CaseIterable, Identifiable {
    case home, food, travel, work, family, nature

    public var id: String { rawValue }

    public var symbolNames: [String] {
        CategorySymbols.symbols(for: self)
    }

    public func title(isSwedish: Bool) -> String {
        switch (self, isSwedish) {
        case (.home, true): return "Hem & vardag"
        case (.home, false): return "Home & daily"
        case (.food, true): return "Mat & dryck"
        case (.food, false): return "Food & drink"
        case (.travel, true): return "Resor & transport"
        case (.travel, false): return "Travel & transport"
        case (.work, true): return "Arbete & ekonomi"
        case (.work, false): return "Work & money"
        case (.family, true): return "Familj & fritid"
        case (.family, false): return "Family & hobbies"
        case (.nature, true): return "Natur & teknik"
        case (.nature, false): return "Nature & tech"
        }
    }
}
