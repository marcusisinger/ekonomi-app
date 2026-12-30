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
}
