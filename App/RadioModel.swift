import AVFoundation
import Foundation
import Network
import Observation
import os
import RadioCore
import UIKit

/// Owns the `Radio` and the person's stations, and feeds the radio the dial position and the pose
/// inputs. Holds no radio rules of its own.
@MainActor @Observable final class RadioModel {
    private(set) var radio: Radio {
        didSet { radioChanged(from: oldValue) }
    }
    /// The person's stations: the presets in the order added, the dial by frequency. Every change
    /// is saved (`store`) and given to the radio (`Radio.setStations`).
    private(set) var stations: StationList
    /// The preset a glide is taking the needle to (`play(callSign:animated:)`), nil otherwise. While
    /// it is set, the stations passed on the way neither lock-click nor reach the lock screen, and
    /// the preset row's knob already sits on it.
    private(set) var landingCallSign: String?
    /// What the station player last reported. Views never read it: they get `display`, which
    /// goes through `audiblePlayback` like the sound mix does.
    private var reportedPlayback: Playback = .idle {
        didSet { if reportedPlayback != oldValue { updateSound() } }
    }

    /// Which screen the window is on; the inner one until the first window size arrives.
    private(set) var screen: Screen = .inner
    /// Whether the window is wider than tall; false until the first window size arrives.
    private(set) var landscape = false

    /// Whether a hinge reading has ever arrived. A phone with no hinge never sends one (the system
    /// gives hinge readings only where there is a hinge), so this stays false there.
    private(set) var hasHinge = false

    @ObservationIgnored private var hingeAngle: Double?
    @ObservationIgnored private var hingeStatus: HingeStatus?
    @ObservationIgnored private let frames = FrameClock()
    @ObservationIgnored private let log = Logger(subsystem: "KW101", category: "dial")
    @ObservationIgnored private let soundLog = Logger(subsystem: "KW101", category: "sound")
    @ObservationIgnored private let player = StationPlayer()
    @ObservationIgnored private let noise = NoiseEngine()
    @ObservationIgnored private let nowPlaying = NowPlayingCenter()
    @ObservationIgnored private let feelLog = Logger(subsystem: "KW101", category: "feel")
    @ObservationIgnored private let tickHaptic = UIImpactFeedbackGenerator(style: .light)
    @ObservationIgnored private let clickHaptic = UIImpactFeedbackGenerator(style: .rigid)
    /// The knocks of the mute step.
    @ObservationIgnored private let knock = Knock()
    @ObservationIgnored private let stopHaptic = UIImpactFeedbackGenerator(style: .medium)
    @ObservationIgnored private var lastTick = ContinuousClock.now - .seconds(1)
    /// True while a settle moves the needle: the detent pulls in without ticking.
    @ObservationIgnored private var quietTicks = false
    /// The session's move to `.ambient` after switching off, waiting for the off click to ring out.
    @ObservationIgnored private var offSession: Task<Void, Never>?
    /// When the last tick, click or stop sounded, or a finger last came down on a control
    /// (`ProcessInfo.systemUptime`); nil until the first.
    @ObservationIgnored private var lastSound: TimeInterval?
    /// With the radio off: waits until `engineRestDelay` after `lastSound`, then rests the session
    /// and the engine. One at a time; a new sound only moves `lastSound`, which it reads on waking.
    @ObservationIgnored private var restTimer: Task<Void, Never>?
    /// True from the app going to the background until it is next active.
    @ObservationIgnored private var wasInBackground = false
    /// The app's phase, last told by `phaseChanged`; with the power, it decides suspension.
    @ObservationIgnored private var phase = AppPhase.inactive
    /// True from an audio interruption beginning with the radio on until the system recommends
    /// resuming, the app is active again, or the radio is switched off. It suspends the radio, so
    /// the station stops cleanly and connects afresh when the interruption is over.
    @ObservationIgnored private var interrupted = false
    /// The lock screen's card as it was when the radio was last switched off from afar (the lock
    /// screen's pause, or the headphones going), kept paused so its play can switch the radio back
    /// on (`Radio.lockScreen`). Nil once the radio is switched on again, or a change to the
    /// stations moves the needle off its station.
    @ObservationIgnored private var keptCard: NowPlaying?
    /// Where the radio was left, kept for next time, and what was last written there.
    @ObservationIgnored private let memory: StationMemory
    @ObservationIgnored private var lastRemembered: Remembered?
    /// Where the stations are kept.
    @ObservationIgnored private let store: StationStore
    @ObservationIgnored private var sessionObservers: [any NSObjectProtocol] = []
    /// Watches the network for the app's life, on its own queue (`observeNetwork`).
    @ObservationIgnored private let pathMonitor = NWPathMonitor()
    /// Whether the network was last seen satisfied; nil until the monitor's first update.
    @ObservationIgnored private var networkSatisfied: Bool?
    /// Launch with `-KW101Muted YES` to run silently (for testing). Read once.
    @ObservationIgnored private let muted = UserDefaults.standard.bool(forKey: "KW101Muted")

    /// Whether the radio is silenced (MUTING): it is on and the volume wheel is in the mute step,
    /// the first above OFF. The station keeps connecting; nothing is heard until the wheel leaves.
    var muting: Bool { radio.muting }

    /// Opens on the saved stations (none at first) where the radio was left.
    init(store: StationStore = StationStore()) {
        let stations = store.load()
        let memory = StationMemory()
        radio = Radio(stations: stations.dial, station: memory.station, position: memory.position)
        self.stations = stations
        self.store = store
        self.memory = memory
        lastRemembered = radio.remembered
        log.notice("OPEN \(stations.presets.count) stations \(self.radio.position, format: .fixed(precision: 3))")
        player.onPlayback = { [weak self] in self?.reportedPlayback = $0 }
        player.onFailed = { [weak self] in self?.markDead($0.callSign) }
        logMarks()
        observeSession()
        observeRemote()
        observeNetwork()
    }

    var display: Display { radio.display(playback: audible) }
    /// The dial position (0...1) last tuned to; the needle shows it.
    var position: Double { radio.position }

    /// The fastest the wheels tick: a quick roll sounds like a ratchet, not a buzz.
    static let tickInterval = Duration.milliseconds(33)

    /// Tunes at once, stopping any glide: a new touch takes over from it.
    func tune(toPosition position: Double) {
        stopGlide()
        step(toPosition: position)
    }

    /// Steps the tuning to `target` along an ease-out over `duration` seconds, one step per screen
    /// frame, locking and clicking on each station it passes. A new touch or a change to the
    /// stations stops it where it is. A `quiet` glide (a settle) passes ridges without ticking.
    /// A glide `landing` on a preset clicks only on that preset's lock (`landingCallSign`).
    func glide(toPosition target: Double, duration: Double = 0.35, quiet: Bool = false, landing: String? = nil) {
        guard !target.isNaN else { return }
        stopGlide()
        landingCallSign = landing
        let from = radio.position
        let to = min(1, max(0, target))
        let start = CACurrentMediaTime()
        frames.run { [weak self] now in
            let t = min(1, max(0, (now - start) / duration))
            let eased = 1 - pow(1 - t, 3)
            self?.step(toPosition: from + (to - from) * eased, quiet: quiet)
            if t >= 1 {                                         // the needle has come to rest
                self?.landed()
                self?.rememberDial()
            }
            return t < 1
        }
    }

    /// A finger came down on a wheel or a preset, or VoiceOver is turning a wheel: with the
    /// radio off, the session and the engine start if they rest, before the first tick is due,
    /// and stay up until `engineRestDelay` after the last sound.
    func wake() {
        heard()
        wakeEngineIfResting()
    }

    /// A finger came down on a wheel: whatever glide is running stops under it.
    func holdStill() {
        stopGlide()
    }

    /// The finger left the tuning wheel, or the system took the touch away. The needle rests
    /// where it is, unless the release set it gliding.
    func letGo() {
        if !frames.isRunning { rememberDial() }
    }

    /// To the next station up or down the band, in frequency order (see `Radio.stepTarget`): a
    /// glide, or a jump when `animated` is false. Nothing past either end; false then.
    @discardableResult
    func stepStation(up: Bool, animated: Bool) -> Bool {
        guard let target = radio.stepTarget(up: up) else { return false }
        if animated {
            glide(toPosition: target)
        } else {
            tune(toPosition: target)
            rememberDial()
        }
        return true
    }

    /// A tap on the folded standby face's name (up): to the next station up or down the band, round the
    /// ends (see `Radio.switchTarget`), as a glide that lands with one lock click, or a jump when
    /// `animated` is false. False when there is nowhere to go.
    @discardableResult
    func switchStation(up: Bool, animated: Bool) -> Bool {
        guard let target = radio.switchTarget(up: up) else { return false }
        wake()
        if animated {
            glide(toPosition: target)
        } else {
            tune(toPosition: target)
            rememberDial()
        }
        return true
    }

    /// `nil, nil` when the phone has no hinge.
    func hinge(angle: Double?, status: HingeStatus?) {
        guard !(angle?.isNaN ?? false) else { return }     // never store a not-a-number angle
        hingeAngle = angle
        hingeStatus = status
        if angle != nil, !hasHinge { hasHinge = true }
        updatePose()
    }

    func window(width: Double, height: Double) {
        guard let reading = windowReading(width: width, height: height) else { return }
        screen = reading.screen
        landscape = reading.landscape
        updatePose()
    }

    /// After a slow release on the tuning wheel: eases the needle over 0.2 s (at once when
    /// `animated` is false), without ticking, onto the locked station's mark or onto the station
    /// whose name shows in its fade zone (`Radio.releaseTarget`). Otherwise it stays where it is.
    func settleAfterRelease(animated: Bool) { ease(to: radio.releaseTarget, animated: animated) }

    private func ease(to target: Double?, animated: Bool) {
        guard let target, target != radio.position else { return }
        if animated {
            glide(toPosition: target, duration: 0.2, quiet: true)
        } else {
            stopGlide()
            step(toPosition: target, quiet: true)
            rememberDial()
        }
    }

    func togglePower() { changePower { $0.togglePower() } }

    var wheel: Double { radio.wheel }
    func setWheel(_ value: Double) { changePower { $0.setWheel(value) } }

    /// Changes the wheel and, in the same assignment, the suspension that follows from the power
    /// (`shouldSuspend`): switched off in the background the radio is suspended, as an off
    /// background is; switched on there, it plays. Switching off ends an interruption's hold.
    private func changePower(_ change: (inout Radio) -> Void) {
        var next = radio
        change(&next)
        if next.powerOn { keptCard = nil }
        if !next.powerOn, interrupted {
            interrupted = false
            soundLog.notice("INTERRUPTION END")
        }
        next.setSuspended(shouldSuspend(phase: phase, powerOn: next.powerOn, interrupted: interrupted))
        assign(next)
    }

    /// Sets the suspension `shouldSuspend` gives for the phase, the power and an interruption,
    /// assigning `radio` only when it changes. Going suspended stops the station and rests the
    /// engine; coming back live starts the session and the engine and connects afresh
    /// (`assign`, `radioChanged`).
    private func applySuspension() {
        let suspend = shouldSuspend(phase: phase, powerOn: radio.powerOn, interrupted: interrupted)
        guard suspend != radio.isSuspended else { return }
        var next = radio
        next.setSuspended(suspend)
        assign(next)
    }

    /// Assigns a power or suspension change. Going live, the `.playback` session and the engine
    /// start first (`goLive`), before the on click and before the station is asked for. If the
    /// session cannot be activated (a call still holds the sound, say, with the app opened in
    /// it), the radio is held as interrupted instead: no player against the call, no station
    /// timed out as "No signal". The next resumption recommendation or return to active tries
    /// again.
    private func assign(_ next: Radio) {
        var next = next
        if next.isLive, !radio.isLive, !goLive() {
            interrupted = true
            soundLog.notice("INTERRUPTED session refused")
            next.setSuspended(true)
        }
        radio = next
    }

    /// The live edge's sound: no rest pending, the `.playback` session and the engine. False when
    /// the session could not be activated; the engine is then not started.
    private func goLive() -> Bool {
        offSession?.cancel()
        restTimer?.cancel()
        restTimer = nil
        if !noise.isStarted { soundLog.notice("ENGINE WAKE") }
        return startAudio(live: true)
    }

    // MARK: - Stations

    /// Adds `station` at the end of the presets, unless `StationList.add` refuses it (`limit` is
    /// the room the radio has); saved and on the dial when added.
    func add(_ station: Station, limit: Int = StationList.limit) -> AddOutcome {
        var next = stations
        let outcome = next.add(station, limit: limit)
        if outcome == .added { change(to: next) }
        return outcome
    }

    /// `station` takes the last preset's place, unless `StationList.replaceLast` refuses it; saved
    /// and on the dial when added. A refusal leaves every station as it was.
    func replaceLast(with station: Station) -> AddOutcome {
        var next = stations
        let outcome = next.replaceLast(with: station)
        if outcome == .added { change(to: next) }
        return outcome
    }

    /// `new` takes `old`'s place in the presets.
    func replace(_ old: Station, with new: Station) {
        var next = stations
        next.replace(old, with: new)
        change(to: next)
    }

    func remove(callSign: String) {
        var next = stations
        next.remove(callSign: callSign)
        change(to: next)
    }

    /// Tunes to the preset with `callSign`: a quiet glide (no ticks on the way, and one lock click,
    /// on landing), or a jump when `animated` is false. Nothing when it is not on the dial. The
    /// power is left as it is.
    func play(callSign: String, animated: Bool) {
        guard let target = radio.scale.marks.first(where: { $0.station.callSign == callSign })?.position
        else { return }
        if animated {
            glide(toPosition: target, quiet: true, landing: callSign)
        } else {
            tune(toPosition: target)
            rememberDial()
        }
    }

    /// The lock screen's next and previous: to the next or previous preset in the order added,
    /// wrapping round (`StationList.preset(after:forward:)`), without the glide. With nothing
    /// locked, forward takes the first preset and back the last. False with no presets.
    @discardableResult
    func stepPreset(forward: Bool) -> Bool {
        guard let preset = stations.preset(after: radio.lockToShow?.callSign, forward: forward) else { return false }
        play(callSign: preset.callSign, animated: false)
        return true
    }

    /// Saves `next` and gives its dial to the radio, which keeps the needle on its station if it is
    /// still there, else settles on the nearest (`Radio.setStations`). A station that is playing
    /// and leaves, or changes, stops at once; the needle's new station then connects afresh.
    private func change(to next: StationList) {
        guard next != stations else { return }
        let before = radio.tuning.locked?.callSign
        stopGlide()
        if let connected = player.connected, !next.presets.contains(connected) {
            player.stop()
        }
        stations = next
        store.save(next)
        radio.setStations(next.dial)
        retryDeadUnderNeedle()
        logMarks()
        logLockChange(from: before)
        if radio.tuning.locked?.callSign != before { keptCard = nil }   // a paused card of another station
        rememberDial()
    }

    func markDead(_ callSign: String) { radio.markDead(callSign, at: Self.uptime) }

    /// Called with the app's scene phase. Of the phases only the background with the radio off
    /// suspends it (`shouldSuspend`): switched on, it plays on under Control Center or an alert,
    /// with the phone locked and behind another app, and nothing reconnects
    /// on return. Coming back active ends an interruption the system never said was over, so a
    /// radio left silent by one connects afresh.
    func phaseChanged(_ phase: AppPhase) {
        self.phase = phase
        if phase == .background { wasInBackground = true }      // first: no wake from here on
        if phase == .active, interrupted, radio.powerOn {
            interrupted = false
            soundLog.notice("INTERRUPTION END")
        }
        applySuspension()
        switch phase {
        case .background: rememberDial()
        case .active: becameActive()
        case .inactive: break
        }
    }

    /// The app is active again. A radio that played on is left alone: the same station, the same
    /// session. With the radio off the noise engine is not started here: it rests until `wake()`
    /// or a feel, unless something sounded within `engineRestDelay`.
    private func becameActive() {
        for haptic in [tickHaptic, clickHaptic, stopHaptic] { haptic.prepare() }
        knock.prepare()
        wasInBackground = false
        if !radio.isLive {                              // going live already started the engine
            if engineMayRest(isLive: false, lastSound: lastSound, now: Self.uptime) {
                restEngine()
            } else {
                wakeEngineIfResting()
                scheduleRest()
            }
        }
    }

    // MARK: - Private

    /// Keeps the locked station and the needle for next time, when they have changed
    /// (`Radio.remembered`). Called only where the needle comes to rest.
    private func rememberDial() {
        let remembered = radio.remembered
        guard remembered != lastRemembered else { return }
        memory.keep(remembered)
        lastRemembered = remembered
        log.notice("REMEMBER \(remembered.station ?? "static", privacy: .public) \(remembered.position, format: .fixed(precision: 3))")
    }

    private func step(toPosition position: Double, quiet: Bool = false) {
        let before = radio.tuning.locked?.callSign
        quietTicks = quiet
        radio.tune(toPosition: position)
        quietTicks = false
        retryDeadUnderNeedle()
        logLockChange(from: before)
    }

    /// A dead station under the needle, marked `Radio.deadRetryDelay` or more ago, is tried again
    /// (`Radio.retryDeadUnderNeedle`). Runs on every needle move, so the usual case, nothing dead
    /// under the needle, costs a set lookup and assigns nothing.
    private func retryDeadUnderNeedle() {
        guard let candidate = radio.tuning.candidate, radio.dead.contains(candidate.callSign) else { return }
        var next = radio
        guard let callSign = next.retryDeadUnderNeedle(at: Self.uptime) else { return }
        radio = next
        soundLog.notice("RETRY DEAD \(callSign, privacy: .public)")
    }

    /// Follows the network on its own queue, for the app's life. When it comes back after being
    /// lost, every dead station is tried again (`Radio.reviveAllDead`); the first update, at
    /// launch, only says where it starts. Updates reach the main actor in order.
    private func observeNetwork() {
        // Sendable, not main-actor: the monitor calls it on its own queue.
        pathMonitor.pathUpdateHandler = { @Sendable [weak self] path in
            let satisfied = path.status == .satisfied
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated { self?.networkChanged(satisfied: satisfied) }
            }
        }
        pathMonitor.start(queue: DispatchQueue(label: "KW101.network"))
    }

    private func networkChanged(satisfied: Bool) {
        defer { networkSatisfied = satisfied }
        guard satisfied, networkSatisfied == false else { return }
        soundLog.notice("NETWORK back")
        guard !radio.dead.isEmpty else { return }
        radio.reviveAllDead()
    }

    private func stopGlide() {
        frames.stop()
        landed()
    }

    /// A preset glide is over, landed or cut short: locks click again, and the lock screen shows
    /// where the needle is.
    private func landed() {
        guard landingCallSign != nil else { return }
        landingCallSign = nil
        updateNowPlaying()
    }

    /// Going live, the session and the engine have already started (`assign`), so the on click
    /// is not cut.
    private func radioChanged(from old: Radio) {
        if let feel = RadioCore.feel(from: old, to: radio), !(quietTicks && feel.isTick), !passing(feel) {
            play(feel)
        }
        if old.muting != radio.muting { log.notice("MUTING \(self.radio.muting ? "on" : "off", privacy: .public)") }
        updateSound()
        if landingCallSign == nil { updateNowPlaying() }        // else when the glide lands
        if old.isLive, !radio.isLive, !radio.isSuspended { returnToAmbient() }
        if radio.isSuspended, !old.isSuspended { restNow() }
    }

    // MARK: - Feel

    /// A lock on a station a preset glide only passes on its way.
    private func passing(_ feel: Feel) -> Bool {
        guard let landingCallSign, case .lockClick(let callSign) = feel else { return false }
        return callSign != landingCallSign
    }

    /// Plays one feel (decided by `RadioCore.feel`) and its haptic. A tick within `tickInterval`
    /// of the last tick, click or stop is dropped, so a fast roll is a ratchet and a click is never
    /// blurred by a tick on its heels.
    private func play(_ feel: Feel) {
        let now = ContinuousClock.now
        let name = switch feel {
        case .powerClick: radio.powerOn ? "click on" : "click off"
        case .lockClick(let callSign): "click lock \(callSign)"
        case .tuningStop: "stop tuning"
        case .volumeStop: "stop volume"
        case .tuningTick: "tick tuning"
        case .volumeTick: "tick volume"
        case .muteIn: "knock mute in"
        case .muteOut: "knock mute out"
        }
        switch feel {
        case .tuningTick, .volumeTick:
            guard now - lastTick >= Self.tickInterval else { return }
            lastTick = now
            let soft = feel == .volumeTick
            sound { $0.tick(level: soft ? 0.5 : 1) }
            tickHaptic.impactOccurred(intensity: soft ? 0.4 : 0.7)
            tickHaptic.prepare()
            feelLog.info("FEEL \(name, privacy: .public)")
        case .tuningStop, .volumeStop:
            lastTick = now
            sound { $0.tick(level: 1.8) }
            stopHaptic.impactOccurred(intensity: 0.9)
            stopHaptic.prepare()
            feelLog.notice("FEEL \(name, privacy: .public)")
        case .muteIn:
            lastTick = now
            sound { $0.click() }
            Task { [weak self] in                       // the second click of the double
                try? await Task.sleep(for: .seconds(Knock.gap))
                guard let self, radio.muting else { return }   // the power click wins
                sound { $0.click() }
            }
            knock.double()
            feelLog.notice("FEEL \(name, privacy: .public)")
        case .muteOut:
            lastTick = now
            knock.cancel()
            sound { $0.tick(level: 1.8) }
            knock.single()
            feelLog.notice("FEEL \(name, privacy: .public)")
        case .powerClick, .lockClick:
            lastTick = now
            knock.cancel()
            sound { $0.click() }
            clickHaptic.impactOccurred()
            clickHaptic.prepare()
            feelLog.notice("FEEL \(name, privacy: .public)")
        }
    }

    /// Sounds one feel on the noise engine (unless muted), first waking the engine if it rests:
    /// that first sound may come late or be lost, never more. Keeps the engine up for
    /// `engineRestDelay` after it.
    private func sound(_ make: (NoiseEngine) -> Void) {
        heard()
        guard !muted else { return }
        wakeEngineIfResting()
        make(noise)
    }

    // MARK: - Engine rest

    private static var uptime: TimeInterval { ProcessInfo.processInfo.systemUptime }

    /// Something sounded, or a finger came down on a control: with the radio off, the engine rests
    /// `engineRestDelay` after the last such moment.
    private func heard() {
        lastSound = Self.uptime
        if !radio.isLive { scheduleRest() }
    }

    /// With the radio off and the app not in the background: starts the `.ambient` session and the
    /// engine if they were rested (`!noise.isStarted`). A wake that fails leaves `isStarted` set, so
    /// it is not tried again on every tick; the rest timer rests it and the next touch tries again.
    /// Going live has its own path (`assign`, `goLive`), and a radio switched on but held
    /// by an interruption does not wake into `.ambient`: it waits for that path.
    private func wakeEngineIfResting() {
        guard !radio.powerOn, !wasInBackground, !noise.isStarted else { return }
        soundLog.notice("ENGINE WAKE")
        startAudio(live: false)
    }

    /// Starts the rest timer unless it is already waiting; it reads `lastSound` each time it wakes.
    private func scheduleRest() {
        guard restTimer == nil else { return }
        restTimer = Task { [weak self] in
            while !Task.isCancelled, let wait = self?.restOrWait() {
                try? await Task.sleep(for: .seconds(wait))
            }
        }
    }

    /// Rests the engine if `engineMayRest` says so and ends the timer; otherwise the seconds left
    /// to wait. Nil, ending the timer, once the radio is live.
    private func restOrWait() -> TimeInterval? {
        let now = Self.uptime
        guard !radio.isLive else {
            restTimer = nil
            return nil
        }
        guard engineMayRest(isLive: false, lastSound: lastSound, now: now) else {
            return (lastSound ?? now) + engineRestDelay - now
        }
        restTimer = nil
        restEngine()
        return nil
    }

    /// Suspended (off in the background, gone there or switched off there, or held by an
    /// interruption): the engine and the session rest at once, without waiting `engineRestDelay`,
    /// and with no move to `.ambient` first: nothing can be heard, and only the app coming back
    /// active, the interruption ending or the power wakes them.
    private func restNow() {
        offSession?.cancel()
        restTimer?.cancel()
        restTimer = nil
        restEngine()
    }

    /// With the radio off: stops the engine and lets the session go with notify-others, so other
    /// apps' audio may resume. Does nothing if the engine is already at rest. While interrupted
    /// only the engine stops: the system already made the session inactive, and the app leaves
    /// it alone so the resumption recommendation still comes.
    private func restEngine() {
        guard !radio.isLive, noise.isStarted || noise.isRunning else { return }
        noise.stop()
        if !interrupted {
            do {
                try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            } catch {
                soundLog.error("AUDIO SESSION release \(error.localizedDescription, privacy: .public)")
            }
        }
        soundLog.notice("ENGINE REST")
    }

    /// Follows `radio` and the reported playback: the station to connect, and the levels from `mix`.
    private func updateSound() {
        guard radio.isLive else {
            player.stop()
            player.volume = 0
            noise.set(staticLevel: 0, whistle: 0, whistleHz: 0)
            return
        }
        let station = radio.station
        player.want(station)
        let loudness = radio.loudness
        let levels = mix(isLive: true,
                         playing: audible == .playing,
                         strength: radio.tuning.strength,
                         edgeDistance: radio.tuning.edgeDistance,
                         muting: muting)
        if muted {
            player.volume = 0
            noise.set(staticLevel: 0, whistle: 0, whistleHz: 0)
            return
        }
        player.volume = Float(levels.station * loudness)
        noise.set(staticLevel: Float(levels.staticLevel * loudness), whistle: Float(levels.whistle * loudness),
                  whistleHz: Float(levels.whistleHz))
    }

    /// The lock screen and Control Center follow `Radio.lockScreen`: the radio's card while it is
    /// on, playing while live; off, the card kept by a switch-off from afar, paused, else nothing.
    /// The center publishes only a change.
    private func updateNowPlaying() {
        nowPlaying.update(radio.lockScreen(kept: keptCard))
    }

    /// Switches off from afar (the lock screen's pause or play/pause, or the headphones going),
    /// keeping the lock screen's card, paused, so its play can switch the radio back on. A switch-off
    /// on the radio itself keeps nothing.
    private func switchOffFromAfar() {
        guard radio.powerOn else { return }
        keptCard = radio.nowPlaying
        togglePower()
    }

    /// The lock screen's and Control Center's buttons: play switches on (at the last volume), or
    /// ends an interruption's hold on a radio switched on, so it resumes after a call; pause
    /// switches off, held or not, keeping the card paused (`switchOffFromAfar`), so play from it
    /// switches back on, in the background too; play/pause pauses a live radio and otherwise
    /// plays. Next and previous step through the presets in the order added (`stepPreset`).
    private func observeRemote() {
        nowPlaying.handlers(
            play: { [weak self] in self?.remotePlay() },
            pause: { [weak self] in self?.switchOffFromAfar() },
            toggle: { [weak self] in
                guard let self else { return }
                if self.radio.powerOn, !self.interrupted { self.switchOffFromAfar() } else { self.remotePlay() }
            },
            next: { [weak self] in self?.stepPreset(forward: true) ?? false },
            previous: { [weak self] in self?.stepPreset(forward: false) ?? false })
    }

    /// Off: switches on. Held by an interruption: ends the hold through the usual path
    /// (`interruptionEnded`), going live afresh; a session still refused holds it again (`assign`).
    private func remotePlay() {
        if !radio.powerOn {
            togglePower()
        } else if interrupted {
            interruptionEnded()
        }
    }

    /// What can be heard: the shared rule from RadioCore, for the screen and the mix alike.
    private var audible: Playback {
        audiblePlayback(reported: reportedPlayback, connected: player.connected, wanted: radio.station)
    }

    /// Each time the radio goes live, and with it off each time the engine wakes from rest or the
    /// off click has rung out: the session and the noise engine. Live, the
    /// session is `.playback`; off, it is `.ambient`, so the wheels' ticks mix with other apps'
    /// sound rather than stopping it. When the category changes the engine is stopped around the
    /// change and started again, so no output runs across it. Going off, the session is first let
    /// go with notify-others, so audio the radio interrupted may resume. Failures are logged and
    /// leave station playback working. Returns whether the session was activated; live, a session
    /// that was not leaves the engine stopped (`assign` then holds the radio as interrupted).
    @discardableResult
    private func startAudio(live: Bool, force: Bool = false) -> Bool {
        let session = AVAudioSession.sharedInstance()
        let category: AVAudioSession.Category = live ? .playback : .ambient
        if force || session.category != category {
            noise.stop()
            if !live {
                do {
                    try session.setActive(false, options: .notifyOthersOnDeactivation)
                } catch {
                    soundLog.error("AUDIO SESSION release \(error.localizedDescription, privacy: .public)")
                }
            }
            do {
                try session.setCategory(category)
                soundLog.notice("SESSION \(live ? "playback" : "ambient", privacy: .public)")
            } catch {
                soundLog.error("AUDIO SESSION category \(error.localizedDescription, privacy: .public)")
            }
        }
        var activated = true
        do {
            try session.setActive(true)
        } catch {
            activated = false
            soundLog.error("AUDIO SESSION \(error.localizedDescription, privacy: .public)")
        }
        guard activated || !live else { return false }
        do {
            try noise.start()
        } catch {
            soundLog.error("NOISE ENGINE \(error.localizedDescription, privacy: .public)")
        }
        return activated
    }

    /// After switching off: once the off click has rung out, back to the `.ambient` session; the
    /// engine then rests `engineRestDelay` after the last sound.
    private func returnToAmbient() {
        offSession?.cancel()
        offSession = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(150))
            guard let self, !Task.isCancelled, !self.radio.isLive, !self.radio.isSuspended else { return }
            self.startAudio(live: false)
            self.scheduleRest()
        }
    }

    /// An interruption (a call, an alarm, Siri) makes the session inactive, by the system's hand,
    /// and stops the engine. With the radio on it suspends the radio (`interrupted`) until the
    /// system recommends resuming or the app is active again; with it off, an awake engine comes
    /// back on the recommendation. (iOS 27 tells an interruption by these two notifications; the
    /// older interruption notification is deprecated.) A media services reset loses both, so the
    /// noise graph is built anew and the session set up again. The old route going away
    /// (headphones unplugged) switches the radio off.
    private func observeSession() {
        let center = NotificationCenter.default
        let session = AVAudioSession.sharedInstance()
        sessionObservers.append(center.addObserver(
            forName: AVAudioSession.didBecomeInactiveNotification, object: session, queue: .main
        ) { [weak self] note in
            let context = note.userInfo?[AVAudioSession.deactivationContextKey] as? AVAudioSession.DeactivationContext
            let bySystem = context?.source == .system
            MainActor.assumeIsolated { self?.sessionBecameInactive(bySystem: bySystem) }
        })
        sessionObservers.append(center.addObserver(
            forName: AVAudioSession.resumptionRecommendationNotification, object: session, queue: .main
        ) { [weak self] note in
            let context = note.userInfo?[AVAudioSession.resumptionContextKey] as? AVAudioSession.ResumptionContext
            let shouldResume = context.map { $0.recommendation == .shouldResume } ?? true
            MainActor.assumeIsolated { self?.resumptionRecommended(shouldResume) }
        })
        sessionObservers.append(center.addObserver(
            forName: AVAudioSession.mediaServicesWereResetNotification, object: session, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.mediaServicesReset() }
        })
        sessionObservers.append(center.addObserver(
            forName: AVAudioSession.routeChangeNotification, object: session, queue: .main
        ) { [weak self] note in
            let reason = (note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt)
                .flatMap(AVAudioSession.RouteChangeReason.init(rawValue:))
            MainActor.assumeIsolated { self?.routeChanged(reason) }
        })
    }

    /// The headphones the radio played through went away: it switches off rather than carry on out
    /// loud, as music apps pause, and like them keeps the lock screen's card, paused. The volume is
    /// kept for next time; in the background, switching off suspends it (`changePower`). Unplugged during an interruption, it is off when that ends,
    /// rather than come back out loud.
    private func routeChanged(_ reason: AVAudioSession.RouteChangeReason?) {
        guard reason == .oldDeviceUnavailable, radio.powerOn else { return }
        soundLog.notice("ROUTE gone")
        switchOffFromAfar()
    }

    /// The session became inactive. The system doing it with the radio on is an interruption
    /// beginning: it suspends the radio, so the station stops cleanly rather than stall and be
    /// marked "No signal". The app's own release (the radio off, `restEngine`, `startAudio`) is not.
    private func sessionBecameInactive(bySystem: Bool) {
        soundLog.notice("SESSION inactive")
        guard bySystem, radio.powerOn, !interrupted else { return }
        interrupted = true
        soundLog.notice("INTERRUPTED")
        applySuspension()
    }

    /// The system's word at the end of an interruption: resuming ends it (`interruptionEnded`);
    /// otherwise a radio held by it waits for the app to be active again, or the power.
    private func resumptionRecommended(_ shouldResume: Bool) {
        soundLog.notice("RESUME \(shouldResume ? "recommended" : "not recommended", privacy: .public)")
        if shouldResume { interruptionEnded() }
    }

    /// The interruption is over and the system recommends resuming. A radio held by it comes back
    /// live through the usual path: the session, the engine and a fresh connection to the
    /// station, in the background too. Off, an engine that was awake comes back so the wheels tick
    /// again; a resting one stays at rest until the next touch.
    private func interruptionEnded() {
        if interrupted {
            interrupted = false
            soundLog.notice("INTERRUPTION END")
            applySuspension()
            return
        }
        guard !radio.powerOn, !radio.isSuspended, noise.isStarted, !noise.isRunning else { return }
        soundLog.notice("AUDIO RESUME")
        do {
            try AVAudioSession.sharedInstance().setActive(true)
            try noise.restartIfStopped()
        } catch {
            soundLog.error("AUDIO RESUME \(error.localizedDescription, privacy: .public)")
        }
    }

    private func mediaServicesReset() {
        soundLog.notice("AUDIO RESET")
        let wasAwake = noise.isStarted
        noise.rebuild()
        guard !radio.isSuspended, radio.isLive || wasAwake else { return }   // a resting engine stays at rest
        startAudio(live: radio.isLive, force: true)
        if !radio.isLive { scheduleRest() }
        updateSound()
    }

    /// Assigns `radio` only when the pose changes, so the many hinge callbacks of a fold do not
    /// invalidate every view.
    private func updatePose() {
        var next = radio
        next.setPose(PoseInput(screen: screen, landscape: landscape, angle: hingeAngle, status: hingeStatus))
        guard next.pose != radio.pose else { return }
        radio = next
        log.notice("POSE \(self.radio.pose.rawValue, privacy: .public)")
    }

    private func logMarks() {
        for mark in radio.scale.marks {
            let line = String(format: "MARK %@ %.1f %.2f", mark.station.callSign, mark.station.frequency, mark.angle)
            log.notice("\(line, privacy: .public)")
        }
    }

    private func logLockChange(from before: String?) {
        let after = radio.tuning.locked?.callSign
        guard after != before else { return }
        let line = after.map { String(format: "LOCK %@ %.3f", $0, radio.position) }
            ?? String(format: "STATIC %.3f", radio.position)
        log.notice("\(line, privacy: .public)")
    }
}

/// Calls a closure once per screen frame, up to 120 a second, until it returns false or `stop()`.
@MainActor private final class FrameClock: NSObject {
    private var link: CADisplayLink?
    private var body: ((CFTimeInterval) -> Bool)?

    /// `body` gets the time the coming frame will show, in `CACurrentMediaTime()` seconds.
    func run(_ body: @escaping (CFTimeInterval) -> Bool) {
        stop()
        self.body = body
        let link = CADisplayLink(target: self, selector: #selector(frame(_:)))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    /// Whether a body is running.
    var isRunning: Bool { link != nil }

    func stop() {
        link?.invalidate()
        link = nil
        body = nil
    }

    @objc private func frame(_ link: CADisplayLink) {
        if body?(link.targetTimestamp) != true { stop() }
    }
}
