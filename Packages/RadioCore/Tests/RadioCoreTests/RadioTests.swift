import Testing
import Foundation
@testable import RadioCore

private func station(_ call: String, _ mhz: Double) -> Station {
    Station(callSign: call, name: "\(call) Name", licenceCity: "\(call) City", frequency: mhz,
            streamURL: URL(string: "https://example.com/\(call)")!)
}

/// One station, mid-dial.
private let stations = [station("KSEA", 98.0)]

private let flex = PoseInput(screen: .inner, landscape: false, angle: 110, status: .partiallyOpen)
private let book = PoseInput(screen: .inner, landscape: true, angle: 110, status: .partiallyOpen)
private let tent = PoseInput(screen: .outer, landscape: true, angle: 60, status: .closed)
private let flat = PoseInput(screen: .inner, landscape: false, angle: 180, status: .fullyOpen)
private let shut = PoseInput(screen: .outer, landscape: false, angle: 0, status: .closed)

@Test func startsOffMidDialInFlex() {
    let radio = Radio(stations: stations)
    #expect(radio.pose == .flex)
    #expect(abs(radio.tuning.needle - 0.5) < 1e-9)
    #expect(radio.station == nil)
    #expect(radio.display(playback: .idle).title == "")
}

@Test func wheelSwitchesOnAtTheClick() {
    var radio = Radio(stations: stations)
    #expect(!radio.powerOn)
    radio.setWheel(0.14)
    #expect(!radio.powerOn)
    #expect(radio.loudness == 0)
    radio.setWheel(0.15)
    #expect(radio.powerOn)
    #expect(abs(radio.loudness - 0.2) < 1e-9)
    radio.setWheel(1)
    #expect(abs(radio.loudness - 1) < 1e-9)
}

@Test func wheelClampsAndIgnoresNaN() {
    var radio = Radio(stations: stations)
    radio.setWheel(7)
    #expect(radio.wheel == 1)
    radio.setWheel(-3)
    #expect(radio.wheel == 0)
    radio.setWheel(0.5)
    radio.setWheel(.nan)
    #expect(radio.wheel == 0.5)
}

@Test func wheelOffSilences() {
    var radio = Radio(stations: stations)
    radio.setWheel(0.8)
    #expect(radio.station?.frequency == 98.0)
    radio.setWheel(0.1)
    #expect(radio.station == nil)
    #expect(!radio.isLive)
}

@Test func toggleReturnsToTheLastLoudness() {
    var radio = Radio(stations: stations)
    radio.togglePower()
    #expect(abs(radio.wheel - 0.6) < 1e-9)
    radio.setWheel(0.9)
    radio.togglePower()
    #expect(radio.wheel == 0)
    radio.togglePower()
    #expect(abs(radio.wheel - 0.9) < 1e-9)
}

@Test func shutKeepsPlaying() {
    var radio = Radio(stations: stations)
    radio.setWheel(0.8)
    radio.setPose(shut)
    #expect(radio.isLive)
    #expect(radio.station?.frequency == 98.0)
    #expect(radio.display(playback: .playing).title == "KSEA Name")
}

@Test func everyPosePlays() {
    var radio = Radio(stations: stations)
    radio.togglePower()
    for input in [flex, book, tent, flat, shut] {
        radio.setPose(input)
        #expect(radio.isLive)
        #expect(radio.station?.frequency == 98.0)
    }
}

@Test func poseChangeKeepsNeedleAndLock() {
    var radio = Radio(stations: stations)
    radio.togglePower()
    radio.tune(toPosition: 0.5175)                      // inside the zone, off the mark
    for input in [book, tent, flat, flex] {
        radio.setPose(input)
        #expect(radio.tuning.locked?.frequency == 98.0)
        #expect(abs(radio.tuning.needle - 0.5175) < 1e-9)
    }
}

@Test func tuneMovesNeedleAndSnaps() {
    var radio = Radio(stations: stations)
    radio.tune(toPosition: 0.5175)
    #expect(radio.tuning.locked?.frequency == 98.0)
    #expect(abs(radio.tuning.needle - 0.5175) < 1e-9)
    radio.tune(toPosition: 0.625)
    #expect(radio.tuning.locked == nil)
    #expect(abs(radio.tuning.needle - 0.625) < 1e-9)
}

@Test func tuneClampsAndIgnoresNaN() {
    var radio = Radio(stations: stations)
    radio.tune(toPosition: -1)
    #expect(radio.tuning.needle == 0)
    #expect(abs(radio.tuning.frequency - 87.5) < 1e-9)
    radio.tune(toPosition: 2)
    #expect(radio.tuning.needle == 1)
    radio.tune(toPosition: .nan)
    #expect(radio.tuning.needle == 1)
    #expect(radio.position == 1)                        // the not-a-number was never stored
}

@Test func nanHingeAngleKeepsPose() {
    var radio = Radio(stations: stations)
    radio.setPose(shut)
    radio.setPose(PoseInput(screen: .inner, landscape: false, angle: .nan, status: .partiallyOpen))
    #expect(radio.pose == .shut)
}

@Test func powerOnPlaysLockedStation() {
    var radio = Radio(stations: stations)
    radio.togglePower()
    #expect(radio.station?.frequency == 98.0)
}

@Test func deadStationIsSilentButShown() {
    var radio = Radio(stations: stations)
    radio.togglePower()
    radio.markDead("KSEA")
    #expect(radio.station == nil)
    #expect(radio.tuning.locked != nil)
    #expect(radio.display(playback: .connecting).subtitle == "No signal")
}

@Test func displayCopy() {
    var radio = Radio(stations: stations)

    #expect(radio.display(playback: .idle) == Display(title: "", subtitle: "", lamp: .off, bars: 0))

    radio.togglePower()
    #expect(radio.display(playback: .connecting)
            == Display(title: "KSEA Name", subtitle: "Tuning in", lamp: .seeking, bars: 0))
    #expect(radio.display(playback: .playing)
            == Display(title: "KSEA Name", subtitle: "KSEA City", lamp: .locked, bars: 5))

    radio.tune(toPosition: (120 - 70) / 80)
    #expect(radio.display(playback: .idle) == Display(title: "· · ·", subtitle: "Static", lamp: .off, bars: 0))

    radio.tune(toPosition: (110 - 70) / 80)
    radio.markDead("KSEA")
    #expect(radio.display(playback: .idle).subtitle == "No signal")

    radio.setPose(flat)
    #expect(radio.display(playback: .playing).title == "KSEA Name")   // flat shows the station, as flex does
    radio.setPose(shut)
    #expect(radio.display(playback: .playing).title == "KSEA Name")   // shut shows the station, as tent does
    radio.setPose(book)
    #expect(radio.display(playback: .playing).subtitle == "No signal")   // book shows the station, as flex does
}

@Test func subtitleLinesAreTheTuningWordsInternetRadioAndEachTownOnce() {
    let jazz = Station.internet(named: "Jazz", frequency: 89.7, stream: URL(string: "https://example.com/jazz")!)
    let twin = Station(callSign: "KTWN", name: "Twin", licenceCity: "KSEA City", frequency: 104.1,
                       streamURL: URL(string: "https://example.com/KTWN")!)
    let lines = Radio(stations: [station("KSEA", 98.0), jazz, twin, station("KPDX", 92.1)]).subtitleLines
    #expect(Set(lines) == ["Paused", "Static", "No signal", "Tuning in", "Internet radio", "KSEA City", "KPDX City"])
    #expect(lines.count == Set(lines).count)   // a town two stations share is listed once
}

@Test func subtitleLinesHoldInternetRadioBeforeAnyStationIsAdded() {
    // So the face is laid out for an internet station before the first one is added.
    #expect(Radio(stations: []).subtitleLines == ["Paused", "Static", "No signal", "Tuning in", "Internet radio"])
}

@Test func everySubtitleTheDisplayGivesSwitchedOnIsAmongTheSubtitleLines() {
    var radio = Radio(stations: stations)
    radio.togglePower()
    var shown = [radio.display(playback: .connecting).subtitle, radio.display(playback: .playing).subtitle]
    radio.setSuspended(true)
    shown.append(radio.display(playback: .idle).subtitle)
    radio.setSuspended(false)
    radio.tune(toPosition: (120 - 70) / 80)
    shown.append(radio.display(playback: .idle).subtitle)
    radio.tune(toPosition: (110 - 70) / 80)
    radio.markDead("KSEA")
    shown.append(radio.display(playback: .idle).subtitle)
    #expect(shown == ["Tuning in", "KSEA City", "Paused", "Static", "No signal"])
    for line in shown { #expect(radio.subtitleLines.contains(line)) }
}

@Test func noStationsIsStaticOnly() {
    var radio = Radio(stations: [])
    radio.togglePower()
    #expect(radio.station == nil)
    #expect(radio.display(playback: .idle).title == "No stations yet")
    #expect(!radio.hasStations)
}

@Test func suspendingSilencesAndResumingRestores() {
    var radio = Radio(stations: stations)
    radio.togglePower()
    #expect(radio.tuning.locked != nil)
    radio.setSuspended(true)
    #expect(radio.isSuspended)
    #expect(!radio.isLive)
    #expect(radio.station == nil)
    radio.setSuspended(false)
    #expect(radio.station?.frequency == 98.0)
    #expect(radio.powerOn)
}

@Test func partialBars() {
    var radio = Radio(stations: stations)
    radio.togglePower()
    radio.tune(toPosition: (120 - 70) / 80)                 // outside the zone, so the next readings are not held
    radio.tune(toPosition: (111.875 - 70) / 80)             // 1.5 past the mark plus half the fade
    #expect(radio.tuning.locked == nil)
    #expect(abs(radio.tuning.strength - 0.5) < 1e-9)
    #expect(radio.display(playback: .playing).bars == 3)
    radio.tune(toPosition: (112.175 - 70) / 80)
    #expect(abs(radio.tuning.strength - 0.1) < 1e-9)
    #expect(radio.display(playback: .playing).bars == 1)
}

@Test func positionIsTheRawTunedValue() {
    var radio = Radio(stations: stations)
    #expect(radio.position == 0.5)
    radio.tune(toPosition: 0.5175)                 // locks, and the needle stays where it was tuned
    #expect(radio.position == 0.5175)
    #expect(abs(radio.tuning.needle - 0.5175) < 1e-9)
    radio.tune(toPosition: 2)
    #expect(radio.position == 1)
    radio.tune(toPosition: .nan)
    #expect(radio.position == 1)
}

@Test func settlingMovesPositionOntoTheLockedMark() {
    var radio = Radio(stations: stations)
    radio.tune(toPosition: (120 - 70) / 80)                 // well outside, so nothing is held
    radio.tune(toPosition: (111.4 - 70) / 80)               // the edge of KSEA's zone: locks there
    #expect(radio.tuning.locked?.callSign == "KSEA")
    let mark = radio.scale.marks[0].position
    #expect(abs(radio.tuning.needle - (111.4 - 70) / 80) < 1e-9)   // off the mark until settled
    radio.settleOnLockedStation()
    #expect(radio.position == mark)
    #expect(radio.tuning.locked?.callSign == "KSEA")
    #expect(radio.tuning.needle == mark)
}

@Test func settlingWithNothingLockedKeepsPosition() {
    var radio = Radio(stations: stations)
    radio.tune(toPosition: 0.625)
    #expect(radio.tuning.locked == nil)
    radio.settleOnLockedStation()
    #expect(radio.position == 0.625)
    #expect(radio.tuning.locked == nil)
}

@Test func liveMarksLeaveOutDeadStations() {
    var radio = Radio(stations: [station("KAAA", 90.0), station("KBBB", 100.0)])
    #expect(radio.liveMarkPositions == radio.scale.marks.map(\.position))
    radio.markDead("KAAA")
    #expect(radio.liveMarkPositions == [radio.scale.marks[1].position])
}

@Test func needleFollowsInsideTheZone() {
    var radio = Radio(stations: stations)
    radio.tune(toPosition: 0.5175)                      // inside the 98.0 zone, off the mark
    #expect(radio.tuning.locked?.callSign == "KSEA")
    #expect(abs(radio.tuning.needle - 0.5175) < 1e-9)
    #expect(abs(radio.tuning.frequency - 98.0) < 0.5)
    #expect(radio.tuning.frequency != 98.0)
    radio.togglePower()
    #expect(radio.display(playback: .playing).title == "KSEA Name")   // still shows the station
}

@Test func settleTargetIsTheLockedMark() {
    var radio = Radio(stations: stations)
    radio.tune(toPosition: 0.5175)
    #expect(radio.settleTarget == radio.scale.marks[0].position)
    radio.tune(toPosition: 0.625)
    #expect(radio.tuning.locked == nil)
    #expect(radio.settleTarget == nil)
    #expect(Radio(stations: []).settleTarget == nil)
}

@Test func offShowsNoWords() {
    var radio = Radio(stations: stations)
    radio.togglePower()
    radio.togglePower()
    for pose in [flex, book, tent, shut] {
        radio.setPose(pose)
        let display = radio.display(playback: .idle)
        #expect(display.title.isEmpty)
        #expect(display.subtitle.isEmpty)
        #expect(display.lamp == .off)
    }
}

// MARK: - Launch settle and steps

@Test func launchRestsOnTheLockedMark() {
    // 98.1 sits just above mid-dial, so position 0.5 is inside its zone but off its mark.
    let radio = Radio(stations: [station("KOFF", 98.1)])
    let mark = radio.scale.marks[0].position
    #expect(mark != 0.5)
    #expect(radio.tuning.locked?.callSign == "KOFF")
    #expect(radio.position == mark)
    #expect(radio.tuning.needle == mark)
    #expect(abs(radio.tuning.frequency - 98.1) < 1e-9)
}

private let pair = [station("KAAA", 90.0), station("KBBB", 100.0)]

@Test func stepFromAnOffMarkLockGoesToTheNextStation() {
    var radio = Radio(stations: pair)
    let marks = radio.scale.marks.map(\.position)
    radio.tune(toPosition: marks[0] - 0.01)                   // KAAA locked, needle below its mark
    #expect(radio.tuning.locked?.callSign == "KAAA")
    #expect(radio.stepTarget(up: true) == marks[1])
    radio.tune(toPosition: marks[1] + 0.01)                   // KBBB locked, needle above its mark
    #expect(radio.tuning.locked?.callSign == "KBBB")
    #expect(radio.stepTarget(up: false) == marks[0])
}

@Test func stepFromStaticGoesToTheNeighbours() {
    var radio = Radio(stations: pair)
    let marks = radio.scale.marks.map(\.position)
    radio.tune(toPosition: (marks[0] + marks[1]) / 2)
    #expect(radio.tuning.locked == nil)
    #expect(radio.stepTarget(up: true) == marks[1])
    #expect(radio.stepTarget(up: false) == marks[0])
}

@Test func stepPastEitherEndIsNil() {
    var radio = Radio(stations: pair)
    let marks = radio.scale.marks.map(\.position)
    radio.tune(toPosition: marks[1] - 0.01)                   // KBBB locked, below its mark
    #expect(radio.stepTarget(up: true) == nil)
    radio.tune(toPosition: marks[0] + 0.01)                   // KAAA locked, above its mark
    #expect(radio.stepTarget(up: false) == nil)
    #expect(Radio(stations: []).stepTarget(up: true) == nil)
    #expect(Radio(stations: []).stepTarget(up: false) == nil)
}

// MARK: - Slow release

/// The dial position `units` dial units above KSEA's mark: outside the 1.5 half zone and inside
/// the 0.75 fade means a candidate that is not locked.
private func aboveKSEA(_ radio: Radio, units: Double) -> Double {
    (radio.scale.marks[0].angle + units - 70) / 80
}

/// The lock screen names the station being played, also in its fade zone, as the face does.
@Test func nowPlayingNamesAStationPlayedInItsFadeZone() {
    var radio = Radio(stations: stations)
    radio.togglePower()
    radio.tune(toPosition: 0.625)                             // static, so nothing is held
    radio.tune(toPosition: aboveKSEA(radio, units: 1.9))      // in the fade, not locked
    #expect(radio.tuning.locked == nil)
    #expect(radio.station?.callSign == "KSEA")
    #expect(radio.nowPlaying?.title == "KSEA Name")
    #expect(radio.nowPlaying?.artist == "98.0 MHz · KSEA City")
}

/// Held by an interruption (on, suspended), the face says "Paused", unlit, under the name.
@Test func aHeldRadioSaysPaused() {
    var radio = Radio(stations: stations)
    radio.togglePower()
    #expect(radio.tuning.locked?.callSign == "KSEA")
    radio.setSuspended(true)
    for playback in [Playback.idle, .connecting, .playing] {
        #expect(radio.display(playback: playback)
            == Display(title: "KSEA Name", subtitle: "Paused", lamp: .off, bars: 0))
    }
    radio.tune(toPosition: 0.625)                             // static
    #expect(radio.display(playback: .idle) == Display(title: "· · ·", subtitle: "Paused", lamp: .off, bars: 0))
    radio.setSuspended(false)
    #expect(radio.display(playback: .idle).subtitle == "Static")
    radio.togglePower()
    radio.setSuspended(true)                                  // off in the background: off says nothing
    #expect(radio.display(playback: .idle).subtitle == "")
}

@Test func releaseTargetIsTheLockedMark() {
    var radio = Radio(stations: stations)
    radio.tune(toPosition: 0.5175)                            // inside KSEA's zone, off the mark
    #expect(radio.tuning.locked?.callSign == "KSEA")
    #expect(radio.releaseTarget == radio.scale.marks[0].position)
    radio.togglePower()
    #expect(radio.releaseTarget == radio.scale.marks[0].position)
}

@Test func releaseTargetEasesOntoAShownCandidate() {
    var radio = Radio(stations: stations)
    radio.togglePower()
    radio.tune(toPosition: 0.625)                             // static, so nothing is held
    radio.tune(toPosition: aboveKSEA(radio, units: 1.9))      // in the fade, not locked
    #expect(radio.tuning.locked == nil)
    #expect(radio.tuning.candidate?.callSign == "KSEA")
    #expect(radio.display(playback: .playing).title == "KSEA Name")
    #expect(radio.releaseTarget == radio.scale.marks[0].position)
    #expect(radio.settleTarget == nil)                        // steps and launch still need a lock
}

@Test func releaseTargetBeyondTheFadeIsNil() {
    var radio = Radio(stations: stations)
    radio.togglePower()
    radio.tune(toPosition: aboveKSEA(radio, units: 2.5))
    #expect(radio.tuning.candidate == nil)
    #expect(radio.releaseTarget == nil)
    #expect(Radio(stations: []).releaseTarget == nil)
}

@Test func releaseTargetForADeadCandidateIsNil() {
    var radio = Radio(stations: stations)
    radio.togglePower()
    radio.markDead("KSEA")
    radio.tune(toPosition: 0.625)
    radio.tune(toPosition: aboveKSEA(radio, units: 1.9))
    #expect(radio.tuning.candidate?.callSign == "KSEA")
    #expect(radio.releaseTarget == nil)
}

@Test func releaseTargetOffIgnoresTheCandidate() {
    var radio = Radio(stations: stations)                             // off: no name shows
    radio.tune(toPosition: 0.625)
    radio.tune(toPosition: aboveKSEA(radio, units: 1.9))
    #expect(radio.tuning.candidate?.callSign == "KSEA")
    #expect(radio.releaseTarget == nil)
}

// MARK: - The person's stations

private let kexp = station("KEXP", 90.3)
private let kuow = station("KUOW", 94.9)
private let king = station("KING", 98.1)
private let knkx = station("KNKX", 88.5)

private func mark(_ radio: Radio, _ call: String) -> Double? {
    radio.scale.marks.first { $0.station.callSign == call }?.position
}

@Test func stationsAreInFrequencyOrder() {
    let radio = Radio(stations: [king, kexp, kuow])
    #expect(radio.stations.map(\.callSign) == ["KEXP", "KUOW", "KING"])
    #expect(radio.scale.marks.map(\.station.callSign) == ["KEXP", "KUOW", "KING"])
    #expect(radio.hasStations)
}

@Test func setStationsKeepsTheNeedleOnItsStation() {
    var radio = Radio(stations: [kexp, kuow])
    radio.tune(toStation: "KEXP")
    #expect(radio.tuning.locked?.callSign == "KEXP")
    radio.setStations([kexp, kuow, king])
    #expect(radio.stations.map(\.callSign) == ["KEXP", "KUOW", "KING"])
    #expect(radio.tuning.locked?.callSign == "KEXP")
    #expect(radio.position == mark(radio, "KEXP"))
    #expect(radio.tuning.needle == mark(radio, "KEXP"))
}

@Test func removingThePlayingStationSettlesOnANeighbour() {
    var radio = Radio(stations: [knkx, kexp, king])
    radio.togglePower()
    radio.tune(toStation: "KEXP")
    #expect(radio.station?.callSign == "KEXP")
    radio.setStations([knkx, king])
    #expect(radio.tuning.locked?.callSign == "KNKX")          // the nearer of its two neighbours
    #expect(radio.position == mark(radio, "KNKX"))
    #expect(radio.tuning.needle == mark(radio, "KNKX"))
    #expect(radio.station?.callSign == "KNKX")
    #expect(radio.powerOn)                                   // the power is left alone
}

@Test func changingStationsFromStaticSettlesOnTheNearest() {
    var radio = Radio(stations: [kexp])
    radio.tune(toPosition: 0.9)
    #expect(radio.tuning.locked == nil)
    radio.setStations([kexp, king])
    #expect(radio.tuning.locked?.callSign == "KING")
    #expect(radio.position == mark(radio, "KING"))
}

@Test func addingTheFirstStationSettlesOnIt() {
    var radio = Radio(stations: [])
    radio.setStations([kuow])
    #expect(radio.hasStations)
    #expect(radio.tuning.locked?.callSign == "KUOW")
    #expect(radio.position == mark(radio, "KUOW"))
    #expect(radio.display(playback: .idle) == Display(title: "", subtitle: "", lamp: .off, bars: 0))
}

@Test func removingTheLastStationIsEmpty() {
    var radio = Radio(stations: [kexp])
    radio.tune(toStation: "KEXP")
    radio.setStations([])
    #expect(!radio.hasStations)
    #expect(radio.stations.isEmpty)
    #expect(radio.scale.marks.isEmpty)
    #expect(radio.position == 0.5)
    #expect(radio.tuning.locked == nil)
    let empty = Display(title: "No stations yet", subtitle: "Open the radio to add one", lamp: .off, bars: 0)
    #expect(radio.display(playback: .idle) == empty)
    radio.togglePower()
    #expect(radio.display(playback: .idle) == empty)
    #expect(radio.display(playback: .playing) == empty)
    #expect(radio.station == nil)
}

@Test func setStationsWithTheSameStationsChangesNothing() {
    var radio = Radio(stations: stations)
    radio.tune(toPosition: 0.5175)                           // inside KSEA's zone, off the mark
    let before = radio
    radio.setStations(stations)
    #expect(radio.position == before.position)
    #expect(radio.tuning == before.tuning)
}

@Test func tuneToStation() {
    var radio = Radio(stations: [kexp, kuow, king])
    radio.tune(toStation: "KING")
    #expect(radio.tuning.locked?.callSign == "KING")
    #expect(radio.position == mark(radio, "KING"))
    #expect(radio.tuning.needle == mark(radio, "KING"))
    radio.tune(toStation: "KGONE")                           // not on the dial: nothing moves
    #expect(radio.tuning.locked?.callSign == "KING")
    #expect(radio.position == mark(radio, "KING"))
}

@Test func nowPlayingAlbumIsTheTown() {
    var radio = Radio(stations: stations)
    radio.togglePower()
    #expect(radio.nowPlaying?.album == "KSEA City")
    radio.markDead("KSEA")
    #expect(radio.nowPlaying?.album == "KSEA City")          // "No signal" still names its town
}

// MARK: - Tapping the name on the folded standby face

private let trio = [station("KAAA", 90.0), station("KBBB", 95.0), station("KCCC", 100.0)]

@Test func switchGoesToTheNextStationLikeAStep() {
    var radio = Radio(stations: trio)
    let marks = radio.scale.marks.map(\.position)
    radio.tune(toPosition: marks[1])
    #expect(radio.switchTarget(up: true) == marks[2])
    #expect(radio.switchTarget(up: false) == marks[0])
}

@Test func switchGoesRoundTheEnds() {
    var radio = Radio(stations: trio)
    let marks = radio.scale.marks.map(\.position)
    radio.tune(toPosition: marks[2])
    #expect(radio.switchTarget(up: true) == marks[0])
    radio.tune(toPosition: marks[0])
    #expect(radio.switchTarget(up: false) == marks[2])
}

@Test func switchFromStaticPastTheLastStationGoesToTheFirst() {
    var radio = Radio(stations: trio)
    let marks = radio.scale.marks.map(\.position)
    radio.tune(toPosition: min(1, marks[2] + 0.2))
    #expect(radio.tuning.locked == nil)
    #expect(radio.switchTarget(up: true) == marks[0])
    #expect(radio.switchTarget(up: false) == marks[2])
}

@Test func switchWithOneStationOnItGoesNowhere() {
    var radio = Radio(stations: [station("KAAA", 90.0)])
    let mark = radio.scale.marks[0].position
    radio.tune(toPosition: mark)
    #expect(radio.switchTarget(up: true) == nil)
    #expect(radio.switchTarget(up: false) == nil)
    radio.tune(toPosition: min(1, mark + 0.3))
    #expect(radio.switchTarget(up: true) == mark)
}

@Test func switchWithNoStationsGoesNowhere() {
    let radio = Radio(stations: [])
    #expect(radio.switchTarget(up: true) == nil)
}

@Test func mutingIsTheFirstStepAboveOff() {
    var radio = Radio(stations: stations)
    radio.setWheel(0.14); #expect(!radio.muting)
    radio.setWheel(0.15); #expect(radio.muting)
    radio.setWheel(0.249); #expect(radio.muting)
    radio.setWheel(0.25); #expect(!radio.muting)
    radio.setWheel(1); #expect(!radio.muting)
}
