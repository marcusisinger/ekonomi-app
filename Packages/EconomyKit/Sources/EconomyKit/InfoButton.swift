#if canImport(SwiftUI)
import SwiftUI

/// Small "i" button that explains something on demand (replaces the old
/// TipKit popups that appeared at random times/places). Tapping opens a
/// popover with title + body; nothing shows until the user asks.
public struct InfoButton: View {
    public let title: String
    public let body: String
    @State private var isPresented = false

    public init(title: String, body: String) {
        self.title = title
        self.body = body
    }

    public var body: some View {
        Button {
            isPresented = true
        } label: {
            Image(systemName: "info.circle")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .popover(isPresented: $isPresented) {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.headline)
                Text(body).font(.subheadline)
            }
            .padding()
            .frame(maxWidth: 280)
            .presentationCompactAdaptation(.popover)
        }
    }
}
#endif
