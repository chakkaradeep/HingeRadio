import Foundation

public enum AddOutcome: Equatable, Sendable {
    case added, alreadyThere, full, frequencyTaken(by: Station)
}

/// The person's stations: at most `limit`, one per call sign (or internet station's name, in any
/// case) and one per frequency. `add` takes the limit that applies, `freeLimit` or `limit`; a list
/// already past it keeps every station and only refuses more.
public struct StationList: Codable, Equatable, Sendable {
    public static let limit = 20
    /// What a radio without the full dial holds.
    public static let freeLimit = 3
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

    /// How many stations a radio holds: `limit` with the full dial, `freeLimit` without.
    public static func room(fullDial: Bool) -> Int {
        fullDial ? limit : freeLimit
    }

    /// Adds `station` at the end, unless the list already holds `limit`. A frequency held by an
    /// internet station is not taken: the internet station has no frequency of its own, so it moves
    /// to a free spot. An internet station that comes to a taken frequency goes to a free spot itself.
    @discardableResult
    public mutating func add(_ station: Station, limit: Int = StationList.limit) -> AddOutcome {
        if presets.contains(where: { $0.callSign.caseInsensitiveCompare(station.callSign) == .orderedSame }) {
            return .alreadyThere
        }
        let taken = presets.first(where: { Self.sameFrequency(station.frequency, $0.frequency) })
        if let taken, !station.isInternet, !taken.isInternet { return .frequencyTaken(by: taken) }
        if presets.count >= limit { return .full }
        if let taken {
            if station.isInternet {
                presets.append(station.moved(to: freeFrequency()))
                return .added
            }
            guard let index = presets.firstIndex(of: taken) else { return .frequencyTaken(by: taken) }
            presets.append(station)
            presets[index] = taken.moved(to: freeFrequency(ignoring: taken.callSign))
            return .added
        }
        presets.append(station)
        return .added
    }

    /// What `add` would return for `station` at `limit`, changing nothing.
    public func outcome(ofAdding station: Station, limit: Int) -> AddOutcome {
        var copy = self
        return copy.add(station, limit: limit)
    }

    /// True when a radio without the full dial turns `station` away for room alone.
    public func needsFullDial(toAdd station: Station, fullDial: Bool) -> Bool {
        !fullDial
            && outcome(ofAdding: station, limit: Self.freeLimit) == .full
            && outcome(ofAdding: station, limit: Self.limit) == .added
    }

    /// True when the note about the full dial is due: no full dial, the free limit reached, and
    /// room left under `limit` (a free radio that already holds 20, after a refund, would gain nothing).
    public func saysFullDial(fullDial: Bool) -> Bool {
        !fullDial && presets.count >= Self.freeLimit && presets.count < Self.limit
    }

    /// The preset added most recently.
    public var last: Station? { presets.last }

    /// Drops the last preset and adds `station` in its place, so `station` is then the last. The
    /// same rules as `add`: if `station` is refused, the list is left as it was.
    @discardableResult
    public mutating func replaceLast(with station: Station) -> AddOutcome {
        var copy = self
        if !copy.presets.isEmpty { copy.presets.removeLast() }
        let outcome = copy.add(station, limit: Self.limit)
        if outcome == .added { self = copy }
        return outcome
    }

    /// A free spot on the dial for an internet station: the FM channel (an odd tenth from 88.1 to
    /// 107.9, as US channels are) farthest from every station and from the ends of the band, so it
    /// lands in the middle of the widest gap. The lower of two equally good. `ignoring` leaves one
    /// station out, as if it were not on the dial.
    public func freeFrequency(ignoring callSign: String? = nil) -> Double {
        // In tenths of a MHz, so channels compare exactly.
        let taken = presets.filter { $0.callSign != callSign }.map { Int(($0.frequency * 10).rounded()) }
        let ends = [879, 1081]
        var best = (tenths: 981, gap: -1)
        for tenths in stride(from: 881, through: 1079, by: 2) where !taken.contains(tenths) {
            let gap = (taken + ends).map { abs($0 - tenths) }.min() ?? 0
            if gap > best.gap { best = (tenths, gap) }
        }
        return Double(best.tenths) / 10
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
        for station in raw.presets { list.add(station, limit: Self.limit) }
        return list
    }

    private static func sameFrequency(_ a: Double, _ b: Double) -> Bool {
        abs(a - b) < sameFrequency
    }
}
