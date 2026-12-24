import Core
import Foundation
import ManagedSettings
import ManagedSettingsUI
import UIKit

/// The blocked screen. Apple allows only an icon, colors, short text and two buttons here;
/// the full illustration belongs inside the app.
final class ShieldConfigurationExtension: ShieldConfigurationDataSource {
    override func configuration(shielding application: Application) -> ShieldConfiguration {
        shield(name: application.localizedDisplayName, until: blockedUntil(application: application.token))
    }

    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration {
        shield(name: application.localizedDisplayName, until: blockedUntil(application: application.token, category: category.token))
    }

    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        shield(name: webDomain.domain, until: blockedUntil(webDomain: webDomain.token))
    }

    override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration {
        shield(name: webDomain.domain, until: blockedUntil(webDomain: webDomain.token, category: category.token))
    }

    /// The latest planned end among running trips that block this item.
    private func blockedUntil(
        application: ApplicationToken? = nil,
        webDomain: WebDomainToken? = nil,
        category: ActivityCategoryToken? = nil
    ) -> Date? {
        guard let files = SharedFiles.current() else { return nil }
        let runs = RunStateStore(files: files).all()
        return TripConfigStore(files: files).load()
            .filter { $0.blocks(application: application, webDomain: webDomain, category: category) }
            .compactMap { trip in runs[trip.id].flatMap { $0.phase == .open ? $0.plannedEnd : nil } }
            .max()
    }

    private func shield(name: String?, until end: Date?) -> ShieldConfiguration {
        let subtitle: String
        switch (name, end) {
        case let (name?, end?):
            subtitle = String(localized: "\(name) is closed until \(end.formatted(date: .omitted, time: .shortened)).")
        case let (nil, end?):
            subtitle = String(localized: "Closed until \(end.formatted(date: .omitted, time: .shortened)).")
        case let (name?, nil):
            subtitle = String(localized: "\(name) is closed for now.")
        case (nil, nil):
            subtitle = String(localized: "Closed for now.")
        }
        // Apple gives a system default to anything left nil, which can be a dark blur and a gray icon.
        // An extra-light blur over opaque paper, and an ink envelope drawn in its own color, keep the
        // screen looking like the app's, in light and dark mode.
        // Since iOS 26 both buttons are capsules only as wide as "Stay out", about 75 points of
        // text, and a longer label wraps onto two left-aligned lines. Keep both labels that short.
        return ShieldConfiguration(
            backgroundBlurStyle: .extraLight,
            backgroundColor: Palette.paper,
            icon: Palette.envelope,
            title: .init(text: String(localized: "You're out."), color: Palette.ink),
            subtitle: .init(text: subtitle, color: Palette.ink),
            primaryButtonLabel: .init(text: String(localized: "Stay out"), color: .white),
            primaryButtonBackgroundColor: Palette.ink,
            secondaryButtonLabel: .init(text: String(localized: "Back in"), color: Palette.ink)
        )
    }
}

private enum Palette {
    static let ink = UIColor(red: 0x1B / 255, green: 0x2C / 255, blue: 0x8F / 255, alpha: 1)
    static let paper = UIColor(red: 0xED / 255, green: 0xF0 / 255, blue: 0xF4 / 255, alpha: 1)
    static let envelope = UIImage(systemName: "envelope", withConfiguration: UIImage.SymbolConfiguration(pointSize: 56, weight: .medium))?
        .withTintColor(ink, renderingMode: .alwaysOriginal)
}
