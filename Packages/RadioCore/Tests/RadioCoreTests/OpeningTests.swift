import Foundation
import Testing
@testable import RadioCore

private func station(_ call: String, _ mhz: Double) -> Station {
    Station(callSign: call, name: "\(call) Name", licenceCity: "\(call) City", frequency: mhz,
            streamURL: URL(string: "https://example.com/\(call)")!)
}

// Given out of order on purpose. By frequency WCHI comes first, where a first launch settles;
// KSEA sits mid-dial and WLOW at 100.1, so a position can rest beside a mark, and 0.9 is static.
private let stations = [station("KSEA", 98.0), station("WCHI", 90.1), station("WLOW", 100.1)]

/// Where `call` sits on the dial.
private func mark(_ call: String, in stations: [Station] = stations) -> Double {
    Radio(stations: stations).scale.marks.first { $0.station.callSign == call }!.position
}

/// A radio that opened as on a first launch: needle settled on the first station by frequency,
/// switched off.
private func expectFirstLaunch(_ radio: Radio) {
    #expect(radio.tuning.locked?.callSign == "WCHI")
    #expect(radio.position == mark("WCHI"))
    #expect(radio.tuning.needle == mark("WCHI"))
    #expect(!radio.powerOn)
}

// MARK: - Opening where it was left

@Test func opensOnTheRememberedStationSettledOnItOff() {
    let radio = Radio(stations: stations, station: "WLOW", position: 0.1)   // the call sign wins
    #expect(radio.tuning.locked?.callSign == "WLOW")
    #expect(radio.position == mark("WLOW"))
    #expect(radio.tuning.needle == mark("WLOW"))
    #expect(!radio.powerOn)
    #expect(radio.wheel == 0)
}

@Test func opensOnTheRememberedStationWhereverItsMarkNowIs() {
    let more = stations + [station("KMID", 99.0)]                    // crowds WLOW's mark along
    #expect(mark("WLOW", in: more) != mark("WLOW"))
    let radio = Radio(stations: more, station: "WLOW", position: mark("WLOW"))
    #expect(radio.tuning.locked?.callSign == "WLOW")
    #expect(radio.position == mark("WLOW", in: more))
}

@Test func aCallSignNoLongerInTheListOpensOnThePosition() {
    let radio = Radio(stations: stations, station: "KGONE", position: 0.9)
    #expect(radio.tuning.locked == nil)
    #expect(radio.position == 0.9)
    let beside = Radio(stations: stations, station: "KGONE", position: mark("WLOW") + 0.004)
    #expect(beside.tuning.locked?.callSign == "WLOW")                // inside the zone: settles
    #expect(beside.position == mark("WLOW"))
}

@Test func opensInStaticWhereItWasLeft() {
    let radio = Radio(stations: stations, position: 0.9)
    #expect(radio.tuning.locked == nil)
    #expect(radio.position == 0.9)
}

@Test(arguments: [0.0, 1.0])
func opensAtEitherEnd(position: Double) {
    #expect(Radio(stations: stations, position: position).position == position)
}

@Test(arguments: [Double.nan, .infinity, -.infinity, -0.1, 1.5, .greatestFiniteMagnitude])
func aPositionThatIsNotOnTheDialOpensOnTheFirstStation(position: Double) {
    expectFirstLaunch(Radio(stations: stations, position: position))
    expectFirstLaunch(Radio(stations: stations, station: "KGONE", position: position))
}

@Test func nothingRememberedOpensOnTheFirstStation() {
    expectFirstLaunch(Radio(stations: stations))
    expectFirstLaunch(Radio(stations: stations, station: nil, position: nil))
    expectFirstLaunch(Radio(stations: stations, station: "KGONE", position: nil))
}

@Test func noStationsOpensMidDial() {
    for radio in [Radio(stations: []), Radio(stations: [], station: "KSEA", position: nil)] {
        #expect(!radio.hasStations)
        #expect(radio.position == 0.5)
        #expect(radio.tuning.locked == nil)
        #expect(!radio.powerOn)
        #expect(radio.display(playback: .idle).title == "No stations yet")
    }
}

// MARK: - What to remember

@Test func theLockedStationAndNeedleAreWhatIsRemembered() {
    var radio = Radio(stations: stations)
    #expect(radio.remembered == Remembered(station: "WCHI", position: radio.position))
    radio.tune(toPosition: 0.9)
    #expect(radio.remembered == Remembered(station: nil, position: 0.9))
    radio.togglePower()                                       // power is never remembered
    #expect(radio.remembered == Remembered(station: nil, position: 0.9))
}

@Test func withNoStationsMidDialIsRemembered() {
    #expect(Radio(stations: []).remembered == Remembered(station: nil, position: 0.5))
}

@Test func whatIsRememberedOpensTheRadioThereAgain() {
    var radio = Radio(stations: stations)
    radio.tune(toStation: "WLOW")
    let left = radio.remembered
    let reopened = Radio(stations: stations, station: left.station, position: left.position)
    #expect(reopened.position == radio.position)
    #expect(reopened.tuning.locked?.callSign == "WLOW")

    radio.tune(toPosition: 0.9)
    let inStatic = radio.remembered
    #expect(Radio(stations: stations, station: inStatic.station, position: inStatic.position).position == 0.9)
}
