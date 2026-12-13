import Foundation

/// What the About card says about the app itself: its name, its maker, its version and build,
/// and the addresses behind its link rows. An address that is not set yet has no row.
enum AppInfo {
    static let name = "KW-101"
    static let developer = "Axaily"
    /// The App Store's number for the app, once it has one; the "Rate" row needs it.
    static let appStoreID: String? = nil
    static let supportURL: URL? = nil
    static let privacyURL: URL? = nil
    static let termsURL: URL? = nil

    static var version: String { bundleValue("CFBundleShortVersionString") }
    static var build: String { bundleValue("CFBundleVersion") }

    private static func bundleValue(_ key: String) -> String {
        Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "—"
    }

    static func versionLine(version: String, build: String) -> String { "\(version) (\(build))" }
    static var versionLine: String { versionLine(version: version, build: build) }

    /// One row on the card: where it goes, and how it reads.
    struct Link: Identifiable, Equatable {
        let title: String
        let symbol: String
        let hint: String
        let url: URL
        var id: String { title }
    }

    /// The rows for the addresses given, in the order Rate, Support, Privacy Policy, Terms of Use;
    /// each only when its address is set.
    static func links(appStoreID: String?, support: URL?, privacy: URL?, terms: URL?) -> [Link] {
        var rows: [Link] = []
        if let appStoreID, let url = URL(string: "https://apps.apple.com/app/id\(appStoreID)?action=write-review") {
            rows.append(Link(title: "Rate \(name)", symbol: "star", hint: "Opens the App Store", url: url))
        }
        if let support {
            rows.append(Link(title: "Support", symbol: "questionmark.circle",
                             hint: "Opens the support page in your browser", url: support))
        }
        if let privacy {
            rows.append(Link(title: "Privacy Policy", symbol: "hand.raised",
                             hint: "Opens the privacy policy in your browser", url: privacy))
        }
        if let terms {
            rows.append(Link(title: "Terms of Use", symbol: "doc.text",
                             hint: "Opens the terms of use in your browser", url: terms))
        }
        return rows
    }

    static var links: [Link] {
        links(appStoreID: appStoreID, support: supportURL, privacy: privacyURL, terms: termsURL)
    }
}
