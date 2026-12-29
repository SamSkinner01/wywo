import Foundation

/// The app's website, which Settings links to. Its pages are in `docs/site/user/`, published by GitHub Pages.
enum Website {
    /// The support page: the guide's sections, and the support email address.
    static let support = URL(string: "https://whileyouwereout.app/support.html")!
    /// The privacy policy. App Review asks for a link to it inside the app as well as on the App Store.
    static let privacy = URL(string: "https://whileyouwereout.app/privacy.html")!
}
