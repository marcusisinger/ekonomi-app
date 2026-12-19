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
}
