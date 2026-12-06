import Foundation

/// Where "Need help finding a station?" goes: Radio Browser's stations listed by US state, where
/// each station shows its website and its stream links. A fixed address with no query: nothing
/// about the person goes with it.
enum DirectoryLink {
    static let url = URL(string: "https://www.radio-browser.info/states")!
}
