import CoreHaptics
import UIKit

/// The knocks of the mute step: a double knock going in, one heavy knock coming out. Core Haptics
/// plays them where the phone has it; elsewhere (the simulator) heavy impacts stand in.
@MainActor final class Knock {
    /// The gap between the two knocks of a double, in seconds.
    static let gap = 0.07

    private var engine: CHHapticEngine?
    private let heavy = UIImpactFeedbackGenerator(style: .heavy)
    /// The player of the double in flight, and the fallback's pending second impact, so `cancel()`
    /// can stop what has not yet sounded.
    private var player: CHHapticPatternPlayer?
    private var pending: Task<Void, Never>?

    init() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        do {
            let engine = try CHHapticEngine()
            engine.isAutoShutdownEnabled = false
            engine.playsHapticsOnly = true
            // The system stops or resets the engine now and then (an interruption, the app going away).
            engine.stoppedHandler = { [weak self] _ in Task { @MainActor in self?.restart() } }
            engine.resetHandler = { [weak self] in Task { @MainActor in self?.restart() } }
            self.engine = engine
            try engine.start()
        } catch {
            // Keep the engine if it was made: `prepare()` and `restart()` try to start it again.
        }
    }

    /// Gets the haptics ready for the next knock.
    func prepare() {
        heavy.prepare()
        restart()
    }

    /// Two sharp taps at full strength, `gap` apart.
    func double() {
        if play([0, Self.gap]) { return }
        heavy.impactOccurred(intensity: 1)
        pending = Task { [heavy] in
            try? await Task.sleep(for: .seconds(Self.gap))
            guard !Task.isCancelled else { return }
            heavy.impactOccurred(intensity: 1)
            heavy.prepare()
        }
    }

    /// Drops whatever of the last double has not sounded yet.
    func cancel() {
        pending?.cancel()
        pending = nil
        try? player?.stop(atTime: CHHapticTimeImmediate)
        player = nil
    }

    /// One heavy knock.
    func single() {
        if play([0]) { return }
        heavy.impactOccurred(intensity: 1)
        heavy.prepare()
    }

    /// Plays a sharp tap at each time; false when there is no Core Haptics or it failed.
    private func play(_ times: [Double]) -> Bool {
        guard let engine else { return false }
        let events = times.map {
            CHHapticEvent(eventType: .hapticTransient,
                          parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: 1),
                                       CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.9)],
                          relativeTime: $0)
        }
        do {
            let pattern = try CHHapticPattern(events: events, parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: CHHapticTimeImmediate)
            self.player = player
            return true
        } catch {
            restart()
            return false
        }
    }

    private func restart() {
        try? engine?.start()
    }
}
