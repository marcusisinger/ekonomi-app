#if canImport(SwiftUI)
import SwiftUI

/// Small "i" button that explains something on demand (replaces the old
/// TipKit popups that appeared at random times/places). Tapping opens a
/// popover with title + body; nothing shows until the user asks.
public struct InfoButton: View {
    public let title: String
    // Named `text`, not `body`: a stored property called `body` collides
    // with View.body.
    public let text: String
    @State private var isPresented = false

    public init(title: String, text: String) {
        self.title = title
        self.text = text
    }

    public var body: some View {
        Button {
            isPresented = true
        } label: {
            // Tint + a touch larger than body text would be too loud:
            // subheadline in the accent color reads as "tap me" without
            // competing with the label it explains.
            Image(systemName: "info.circle")
                .font(.subheadline)
                .foregroundStyle(.tint)
                .padding(4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .popover(isPresented: $isPresented) {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.headline)
                Text(text).font(.body)
            }
            .padding(14)
            .frame(maxWidth: 340)
            .fixedSize(horizontal: false, vertical: true)
            .presentationCompactAdaptation(.popover)
        }
    }
}
#endif
