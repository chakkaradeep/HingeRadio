import Foundation

/// Where "Need help finding a station?" goes: Radio Browser's "Stations near me" page, where each
/// station shows its website and its stream links. A fixed address with no query: the app sends
/// nothing about the person with it. The page has a "Use my location" button. If the person taps
/// it, the in-app browser (Safari, not this app) asks them, and the page sends Radio Browser a
/// position rounded to about 1 km.
enum DirectoryLink {
    static let url = URL(string: "https://www.radio-browser.info/near")!
}
