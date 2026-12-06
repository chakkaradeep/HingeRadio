import CoreHaptics
import UIKit

/// The knocks of the mute step: a double knock going in, one heavy knock coming out. Core Haptics
/// plays them where the phone has it; elsewhere (the simulator) heavy impacts stand in.
@MainActor final class Knock {
    /// The gap between the two knocks of a double, in seconds.
    static let gap = 0.07

    private var engine: CHHapticEngine?
    private let heavy = UIImpactFeedbackGenerator(style: .heavy)

    init() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        do {
            let engine = try CHHapticEngine()
            engine.isAutoShutdownEnabled = false
            // The system stops or resets the engine now and then (an interruption, the app going away).
            engine.stoppedHandler = { [weak self] _ in Task { @MainActor in self?.restart() } }
            engine.resetHandler = { [weak self] in Task { @MainActor in self?.restart() } }
            try engine.start()
            self.engine = engine
        } catch {
            self.engine = nil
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
        Task { [heavy] in
            try? await Task.sleep(for: .seconds(Self.gap))
            heavy.impactOccurred(intensity: 1)
        }
    }

    /// One heavy knock.
    func single() {
        if play([0]) { return }
        heavy.impactOccurred(intensity: 1)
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
            try engine.makePlayer(with: pattern).start(atTime: CHHapticTimeImmediate)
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
