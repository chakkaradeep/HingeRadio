import Foundation

/// An internet station: one the FCC does not list (a stream with no FM licence, or one outside
/// the US). It has no frequency of its own, so it takes a free spot on the dial, and no licence
/// town, so where the town would show it says "Internet radio". Its name is what the person
/// typed; in capitals, it stands in for the call sign, on its preset and beside its dot, so it
/// is printed like the call signs.
extension Station {
    /// What shows where a station's town goes: an internet station has none.
    public static let internetPlace = "Internet radio"

    /// True for a station with no licence town: an internet station.
    public var isInternet: Bool { licenceCity.isEmpty }

    /// The town for an FM station, "Internet radio" for an internet one.
    public var place: String { isInternet ? Self.internetPlace : licenceCity }

    /// An internet station called `name` (its call sign `name` in capitals), at `frequency`,
    /// playing from `stream`.
    public static func internet(named name: String, frequency: Double, stream: URL) -> Station {
        Station(callSign: name.uppercased(), name: name, licenceCity: "", frequency: frequency, streamURL: stream)
    }

    /// The same station at `frequency`.
    public func moved(to frequency: Double) -> Station {
        Station(callSign: callSign, name: name, licenceCity: licenceCity, frequency: frequency,
                streamURL: streamURL, homepage: homepage, radioBrowserID: radioBrowserID)
    }
}

/// A station name as the person typed it: trimmed, runs of spaces made one, at most
/// `maxNameLength` characters. Nil when nothing is left.
public func typedName(_ text: String) -> String? {
    let words = text.split(whereSeparator: { $0.isWhitespace })
    guard !words.isEmpty else { return nil }
    let name = String(words.joined(separator: " ").prefix(maxNameLength))
    return name.trimmingCharacters(in: .whitespaces)
}

/// The longest name an internet station keeps.
public let maxNameLength = 30
