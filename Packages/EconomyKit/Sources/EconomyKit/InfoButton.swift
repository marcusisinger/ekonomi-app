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
                .padding(8)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .popover(isPresented: $isPresented) {
            // On phones a popover anchored near the top of a sheet gets
            // placed above the anchor and clipped off the screen edge,
            // so present as a bottom sheet there; iPad keeps the popover.
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(title)
                        .font(.title3.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                    Divider()
                    Text(text)
                        .font(.body)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(20)
                // Fixed width + generous padding: a maxWidth-only frame let the
                // popover shrink to the narrowest line on small phones.
                .frame(width: 320, alignment: .leading)
            }
            .presentationCompactAdaptation(.sheet)
            .presentationDetents([.fraction(0.4)])
        }
    }
}
#endif
