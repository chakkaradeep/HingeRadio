import Foundation

/// A station as a stream names itself: a call sign, and the frequency if the name gives one.
public struct NamedStation: Equatable, Sendable {
    public let callSign: String
    public let frequency: Double?

    public init(callSign: String, frequency: Double?) {
        self.callSign = callSign
        self.frequency = frequency
    }
}

/// A call sign without its `-FM` or `-LP` suffix: "KEXP-FM" is "KEXP".
private func baseCall(_ word: String) -> String {
    for suffix in ["-FM", "-LP"] where word.hasSuffix(suffix) {
        return String(word.dropLast(suffix.count))
    }
    return word
}

/// The call sign and frequency in a stream's `icy-name`. The call sign is the first whole word,
/// in upper case, of three or four letters starting with K or W (after a `-FM` or `-LP` suffix):
/// "Kiss 108" names no station. The frequency is the first number from 87.5 to 108.0 with one
/// decimal place, anywhere in the name ("1090" is not one). Nil when there is no call sign.
public func icyStation(_ icyName: String?) -> NamedStation? {
    guard let name = icyName else { return nil }
    let words = name.split(whereSeparator: { $0.isWhitespace })
        .map { $0.trimmingCharacters(in: .punctuationCharacters) }
    guard let call = words.map(baseCall).first(where: {
        $0.range(of: "^[KW][A-Z]{2,3}$", options: .regularExpression) != nil
    }) else { return nil }
    return NamedStation(callSign: call, frequency: icyFrequency(name))
}

private func icyFrequency(_ name: String) -> Double? {
    var found: Double?
    let pattern = #"(?<![0-9.])[0-9]{2,3}\.[0-9](?![0-9])"#
    var rest = name[...]
    while found == nil, let range = rest.range(of: pattern, options: .regularExpression) {
        if let value = Double(rest[range]), (87.5...108.0).contains(value) { found = value }
        rest = rest[range.upperBound...]
    }
    return found
}

/// The FCC's licence list for one call sign.
public func fccCallURL(_ callSign: String) -> URL {
    let call = callSign.uppercased()
        .addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
    return URL(string: "https://transition.fcc.gov/fcc-bin/fmq?call=\(call)&list=4&size=9")!
}

/// What the FCC says about a call sign.
public enum FCCLookup: Equatable, Sendable {
    case found(callSign: String, frequency: Double, town: String)
    /// The FCC answered, with no licensed FM or low-power FM station for the call sign.
    case notFM
    /// The text is not an answer from the FCC at all (a web page, or a cut-off body).
    case unreadable
}

/// Reads the FCC's pipe-separated answer for `callSign`: the first row of that call sign (with
/// or without `-FM` or `-LP`) with service `FM` or `FL` and status `LIC`. A body that is empty
/// or blank is the FCC's answer for a call sign it does not list: `.notFM`. A body with no
/// row-shaped line, such as an HTML page, is `.unreadable`.
public func fccLookup(_ text: String, callSign: String) -> FCCLookup {
    if text.allSatisfy(\.isWhitespace) { return .notFM }
    let wanted = callSign.uppercased()
    var sawRow = false
    for line in text.split(whereSeparator: \.isNewline) {
        let fields = line.split(separator: "|", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
        guard fields.count >= 15, fields[2].hasSuffix("MHz") else { continue }
        sawRow = true
        guard baseCall(fields[1]) == wanted, fields[3] == "FM" || fields[3] == "FL",
              fields[9] == "LIC", let frequency = leadingNumber(fields[2]) else { continue }
        return .found(callSign: wanted, frequency: frequency, town: fields[10].capitalized)
    }
    return sawRow ? .notFM : .unreadable
}

/// The leading number of a field such as "90.3  MHz".
private func leadingNumber(_ field: String) -> Double? {
    field.split(separator: " ").first.flatMap { Double($0) }
}

/// The station a `.found` lookup describes, playing from `stream`.
public func station(_ lookup: FCCLookup, stream: URL) -> Station? {
    guard case let .found(callSign, frequency, town) = lookup else { return nil }
    return Station(callSign: callSign, name: callSign, licenceCity: town,
                   frequency: frequency, streamURL: stream)
}

/// A call sign as the person typed it, ready for the FCC: trimmed, upper-cased, without a `-FM`
/// or `-LP` suffix (" kexp " and "KEXP-FM" are both KEXP). Nil unless it is then a K or W and two
/// or three more letters.
public func typedCallSign(_ text: String) -> String? {
    let call = baseCall(text.trimmingCharacters(in: .whitespacesAndNewlines).uppercased())
    guard call.range(of: "^[KW][A-Z]{2,3}$", options: .regularExpression) != nil else { return nil }
    return call
}
