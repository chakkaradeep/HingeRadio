import Foundation

public enum AddOutcome: Equatable, Sendable {
    case added, alreadyThere, full, frequencyTaken(by: Station)
}

/// The person's stations: at most `limit`, one per call sign and one per frequency.
public struct StationList: Codable, Equatable, Sendable {
    public static let limit = 20
    /// Frequencies closer than this (MHz) count as the same frequency.
    private static let sameFrequency = 0.05

    /// In the order they were added.
    public private(set) var presets: [Station]

    /// Sorted by frequency. Ties can't happen: frequencies are unique within 0.05 MHz.
    public var dial: [Station] { presets.sorted { $0.frequency < $1.frequency } }

    public init(presets: [Station] = []) {
        self.presets = presets
    }

    private enum CodingKeys: String, CodingKey { case presets }

    @discardableResult
    public mutating func add(_ station: Station) -> AddOutcome {
        if presets.contains(where: { $0.callSign == station.callSign }) { return .alreadyThere }
        if presets.count >= Self.limit { return .full }
        if let taken = presets.first(where: { Self.sameFrequency(station.frequency, $0.frequency) }) {
            return .frequencyTaken(by: taken)
        }
        presets.append(station)
        return .added
    }

    /// `new` takes `old`'s place in the presets. Does nothing if `old` isn't in the list.
    public mutating func replace(_ old: Station, with new: Station) {
        guard let index = presets.firstIndex(where: { $0.callSign == old.callSign }) else { return }
        presets[index] = new
    }

    public mutating func remove(callSign: String) {
        presets.removeAll { $0.callSign == callSign }
    }

    /// The preset after (`forward`) or before the one with `callSign`, wrapping round the ends.
    /// With `callSign` nil or not a preset: the first preset going forward, the last going back.
    /// Nil with no presets. The lock screen's next and previous step this way.
    public func preset(after callSign: String?, forward: Bool) -> Station? {
        guard !presets.isEmpty else { return nil }
        guard let callSign, let index = presets.firstIndex(where: { $0.callSign == callSign }) else {
            return forward ? presets.first : presets.last
        }
        let count = presets.count
        return presets[(index + (forward ? 1 : count - 1)) % count]
    }

    public func encoded() throws -> Data {
        try JSONEncoder().encode(self)
    }

    /// Unreadable data gives an empty list. Presets are re-added one by one, so the same
    /// rules apply: past the limit, or a repeated call sign or frequency, is dropped.
    public static func decoded(from data: Data) -> StationList {
        guard let raw = try? JSONDecoder().decode(StationList.self, from: data) else {
            return StationList()
        }
        var list = StationList()
        for station in raw.presets { list.add(station) }
        return list
    }

    private static func sameFrequency(_ a: Double, _ b: Double) -> Bool {
        abs(a - b) < sameFrequency
    }
}
