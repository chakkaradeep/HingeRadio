import Foundation

public enum Playback: Sendable, Equatable { case idle, connecting, playing }
public enum Lamp: Sendable, Equatable { case off, seeking, locked }

public struct Display: Sendable, Equatable {
    public var title: String, subtitle: String
    public var lamp: Lamp
    public var bars: Int

    public init(title: String, subtitle: String, lamp: Lamp, bars: Int) {
        self.title = title
        self.subtitle = subtitle
        self.lamp = lamp
        self.bars = bars
    }
}

/// Where the radio was left: the locked station's call sign (nil in static) and the needle
/// position (0...1). Power and volume are not kept: the radio always opens switched off.
public struct Remembered: Sendable, Equatable {
    public let station: String?
    public let position: Double

    public init(station: String?, position: Double) {
        self.station = station
        self.position = position
    }
}

/// Volume wheel, pose, the person's stations and failed stations, on top of a `Tuner`. The wheel
/// is power and loudness in one; the pose never affects sound.
public struct Radio: Sendable {
    /// The person's stations, in frequency order: the dial (`setStations`).
    public private(set) var stations: [Station]
    /// Where the wheel clicks on.
    public static let wheelOnFrom = 0.15
    /// One ridge on the tuning wheel: 1/160 of the band, about 0.13 MHz.
    public static let tuningRidge = 1.0 / 160
    /// One soft step of the volume wheel.
    public static let volumeRidge = 0.05
    /// Where the mute step ends: the first step above OFF, from `wheelOnFrom` up to here.
    public static let muteStepTop = 0.25
    /// The side volume wheel, 0...1: off below `wheelOnFrom`.
    public private(set) var wheel = 0.0
    public private(set) var pose: Pose = .flex
    /// True while the app is in the background with the power off, or while an audio interruption
    /// holds a radio switched on (`shouldSuspend`); silent, display unchanged.
    public private(set) var isSuspended = false
    public private(set) var tuning: TuningState
    /// Stations marked "No signal" (`markDead`). Each is tried again when the needle comes back
    /// onto it `deadRetryDelay` or more after it was marked (`retryDeadUnderNeedle`), and all of
    /// them when the network comes back (`reviveAllDead`).
    public private(set) var dead: Set<String> = []
    /// How long a dead station stays dead before the needle coming onto it tries it again.
    public static let deadRetryDelay: TimeInterval = 60
    /// The position (0...1) last tuned to; the needle shows it.
    public private(set) var position = 0.5

    private let config: DialConfig
    private let poseConfig: PoseConfig
    private var tuner: Tuner
    private var lastOnWheel = 0.6
    /// When each station in `dead` was marked, on the caller's clock (`markDead`).
    private var deadSince: [String: TimeInterval] = [:]

    /// Opens switched off. On the remembered `station` (a call sign) when it is in `stations`;
    /// else at `position` when that is a finite number in 0...1; else on the first station by
    /// frequency; else, with no stations, mid-dial. Whatever is locked there, the needle starts
    /// settled on its mark.
    public init(stations: [Station], config: DialConfig = DialConfig(), poseConfig: PoseConfig = PoseConfig(),
                station: String? = nil, position: Double? = nil) {
        let dial = Self.inFrequencyOrder(stations)
        self.stations = dial
        self.config = config
        self.poseConfig = poseConfig
        tuner = Tuner(stations: dial, config: config)
        tuning = tuner.state
        if let station, let mark = markPosition(of: station) {
            tune(toPosition: mark)
        } else if let position, position.isFinite, (0...1).contains(position) {
            tune(toPosition: position)
        } else {
            tune(toPosition: scale.marks.first?.position ?? 0.5)
        }
        settleOnLockedStation()                 // the needle starts on the station, not beside it
    }

    /// What to keep of where the radio is, to open there next time: the locked call sign and the
    /// needle.
    public var remembered: Remembered {
        Remembered(station: tuning.locked?.callSign, position: position)
    }

    public var hasStations: Bool { !stations.isEmpty }

    public var scale: DialScale { tuner.scale }
    public var powerOn: Bool { wheel >= Self.wheelOnFrom }
    /// True on the first step above OFF: on, but silent (no station, no static, no whistle).
    public var muting: Bool { powerOn && wheel < Self.muteStepTop }
    /// 0 when off; 0.2 at `wheelOnFrom` rising linearly to 1 at the top of the wheel.
    public var loudness: Double {
        guard powerOn else { return 0 }
        return 0.2 + 0.8 * (wheel - Self.wheelOnFrom) / (1 - Self.wheelOnFrom)
    }
    public var isLive: Bool { powerOn && !isSuspended }

    /// The locked station, for a face to show.
    public var lockToShow: Station? { tuning.locked }

    public var station: Station? {
        guard isLive, let candidate = tuning.candidate, !dead.contains(candidate.callSign) else { return nil }
        return candidate
    }

    /// Sets the wheel (clamped to 0...1). Not-a-number is ignored.
    public mutating func setWheel(_ value: Double) {
        guard !value.isNaN else { return }
        wheel = min(1, max(0, value))
        if powerOn { lastOnWheel = wheel }
    }

    /// Off goes to the last on position (0.6 if never on); on goes to 0.
    public mutating func togglePower() { setWheel(powerOn ? 0 : lastOnWheel) }

    public mutating func setSuspended(_ suspended: Bool) { isSuspended = suspended }

    /// Replaces the dial with `stations` (put in frequency order). The needle stays on the locked
    /// station when it is still there; otherwise it settles on the station nearest where it was;
    /// with no stations it goes mid-dial. Stations that left are no longer dead. The same stations
    /// change nothing. The needle jumps: easing it is the app's business.
    public mutating func setStations(_ stations: [Station]) {
        let dial = Self.inFrequencyOrder(stations)
        guard dial != self.stations else { return }
        let locked = tuning.locked?.callSign
        let from = position
        self.stations = dial
        tuner = Tuner(stations: dial, config: config)
        revive(dead.subtracting(dial.map(\.callSign)))
        if let locked, let mark = markPosition(of: locked) {
            tune(toPosition: mark)
        } else {
            let nearest = scale.marks.map(\.position).min { abs($0 - from) < abs($1 - from) }
            tune(toPosition: nearest ?? 0.5)
        }
        settleOnLockedStation()
    }

    /// Moves the needle onto the mark of the station with `callSign`. Does nothing when it is not on
    /// the dial.
    public mutating func tune(toStation callSign: String) {
        guard let mark = markPosition(of: callSign) else { return }
        tune(toPosition: mark)
    }

    /// Moves the needle to `position` (0...1, clamped). Not-a-number is ignored.
    public mutating func tune(toPosition position: Double) {
        guard !position.isNaN else { return }
        self.position = min(1, max(0, position))
        tuning = tuner.update(config.minAngle + self.position * (config.maxAngle - config.minAngle))
    }

    /// Sets the pose from the screen, way up and hinge. A not-a-number angle is ignored.
    public mutating func setPose(_ input: PoseInput) {
        guard !(input.angle?.isNaN ?? false) else { return }
        pose = RadioCore.pose(input, config: poseConfig)
    }

    /// Where a slow release should ease the needle to: the locked station's mark, or nil when
    /// nothing is locked.
    public var settleTarget: Double? {
        guard let locked = tuning.locked else { return nil }
        return scale.marks.first { $0.station.callSign == locked.callSign }?.position
    }

    /// Where a slow release on the tuning wheel eases the needle to: the locked station's mark;
    /// else, while the radio is on and a live station's name shows in its fade zone (the
    /// candidate, not yet locked), that station's mark; else nil, and the needle stays put.
    /// Taps, VoiceOver steps and launch still count from `settleTarget` (a lock only).
    public var releaseTarget: Double? {
        if let target = settleTarget { return target }
        guard powerOn, let candidate = tuning.candidate, !dead.contains(candidate.callSign) else { return nil }
        return scale.marks.first { $0.station.callSign == candidate.callSign }?.position
    }

    /// Tunes straight onto the locked station's mark, so the needle rests there and the next touch
    /// has an even hold on both sides. Does nothing when no station is locked. Used at launch; the
    /// app eases onto `settleTarget` itself after a release.
    public mutating func settleOnLockedStation() {
        guard let target = settleTarget else { return }
        tune(toPosition: target)
    }

    /// The marks of stations not marked dead, in dial order: where a flick may settle.
    public var liveMarkPositions: [Double] {
        scale.marks.filter { !dead.contains($0.station.callSign) }.map(\.position)
    }

    /// Where a tap on the tuning wheel or a VoiceOver step goes: the next station up or down the
    /// band, dead ones included so each can be reached. It counts from the locked station's mark
    /// when one is locked (so a needle resting beside it still moves on), otherwise from the
    /// needle. Nil past either end or with no stations.
    public func stepTarget(up: Bool) -> Double? {
        let from = settleTarget ?? tuning.needle
        let marks = scale.marks.map(\.position)
        return up ? nextMark(above: from, marks: marks) : nextMark(below: from, marks: marks)
    }

    /// Where a tap on the folded standby face's name goes (up): the next station up or down the band, as
    /// `stepTarget`, but going round the ends: past the highest station, the lowest, and past the
    /// lowest, the highest. Nil with no stations, or with one station that the needle is already on.
    public func switchTarget(up: Bool) -> Double? {
        if let next = stepTarget(up: up) { return next }
        let marks = scale.marks.map(\.position)
        guard let round = up ? marks.min() : marks.max() else { return nil }
        let from = settleTarget ?? tuning.needle
        return abs(round - from) < 1e-9 ? nil : round
    }

    /// Marks a station "No signal" at `now` (the caller's clock, the same one it passes to
    /// `retryDeadUnderNeedle`). Marked again, its minute starts afresh.
    public mutating func markDead(_ callSign: String, at now: TimeInterval = 0) {
        dead.insert(callSign)
        deadSince[callSign] = now
    }

    /// The station under the needle (the candidate), when it is dead and was marked
    /// `deadRetryDelay` or more before `now`, is live again: `station` gives it, so it is tried
    /// afresh. Returns its call sign, or nil when nothing changed. Cheap enough for every needle
    /// move; it changes nothing else, power and suspension included.
    @discardableResult
    public mutating func retryDeadUnderNeedle(at now: TimeInterval) -> String? {
        guard let callSign = tuning.candidate?.callSign, dead.contains(callSign),
              let since = deadSince[callSign], now - since >= Self.deadRetryDelay else { return nil }
        revive([callSign])
        return callSign
    }

    /// The network came back: no station is dead.
    public mutating func reviveAllDead() {
        dead.removeAll()
        deadSince.removeAll()
    }

    private mutating func revive(_ callSigns: some Sequence<String>) {
        for callSign in callSigns {
            dead.remove(callSign)
            deadSince[callSign] = nil
        }
    }

    /// The line under the name in each state that is not a station's own town.
    static let pausedLine = "Paused", staticLine = "Static", noSignalLine = "No signal",
               tuningInLine = "Tuning in"

    /// Every line the face can show under the name while switched on, now or once any station is
    /// added: the words for paused, static, no signal and tuning in, "Internet radio", and each
    /// station's town, each once. A face lays itself out for the widest of them, so nothing moves
    /// as the radio tunes from one to the next.
    public var subtitleLines: [String] {
        var lines = [Self.pausedLine, Self.staticLine, Self.noSignalLine, Self.tuningInLine, Station.internetPlace]
        for place in stations.map(\.place) where !lines.contains(place) { lines.append(place) }
        return lines
    }

    public func display(playback: Playback) -> Display {
        // With no stations, on or off, the face says how to get one.
        guard hasStations else {
            return Display(title: "No stations yet", subtitle: "Open the radio to add one", lamp: .off, bars: 0)
        }
        // Off says nothing: the unlit power lamp says it.
        if !powerOn { return Display(title: "", subtitle: "", lamp: .off, bars: 0) }
        // Switched on but suspended: held while an interruption has the sound. Nothing plays, so
        // the line says so rather than "Tuning in".
        if isSuspended {
            return Display(title: tuning.candidate?.shownName ?? "· · ·", subtitle: Self.pausedLine, lamp: .off, bars: 0)
        }
        guard let candidate = tuning.candidate else {
            return Display(title: "· · ·", subtitle: Self.staticLine, lamp: .off, bars: 0)
        }
        if dead.contains(candidate.callSign) {
            return Display(title: candidate.shownName, subtitle: Self.noSignalLine, lamp: .off, bars: 0)
        }
        if playback != .playing {
            return Display(title: candidate.shownName, subtitle: Self.tuningInLine, lamp: .seeking, bars: 0)
        }
        return Display(title: candidate.shownName, subtitle: candidate.place, lamp: .locked,
                       bars: max(1, Int((tuning.strength * 5).rounded())))
    }

    private func markPosition(of callSign: String) -> Double? {
        scale.marks.first { $0.station.callSign == callSign }?.position
    }

    private static func inFrequencyOrder(_ stations: [Station]) -> [Station] {
        stations.sorted { $0.frequency < $1.frequency }
    }
}
