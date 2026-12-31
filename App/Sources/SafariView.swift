#if os(iOS)
import SwiftUI
import SafariServices

/// Visibly presents the app's privacy policy and support page with
/// SafariServices, as required by App Review Guideline 5.1.1(vii).
struct SafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }

    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}
#endif
