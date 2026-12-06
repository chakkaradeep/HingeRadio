import Testing
import Foundation
@testable import RadioCore

private let stream = URL(string: "https://example.org/stream")!

private func fm(_ call: String, _ mhz: Double) -> Station {
    Station(callSign: call, name: call, licenceCity: "Seattle", frequency: mhz, streamURL: stream)
}

private func web(_ name: String, _ mhz: Double) -> Station {
    .internet(named: name, frequency: mhz, stream: stream)
}

@Test func anInternetStationSaysInternetRadioForItsTown() {
    let station = web("Radio Paradise", 99.1)
    #expect(station.isInternet)
    #expect(station.place == "Internet radio")
    #expect(station.callSign == "RADIO PARADISE")
    #expect(station.name == "Radio Paradise")
    #expect(station.shownName == "Radio Paradise")
    #expect(!fm("KEXP", 90.3).isInternet)
    #expect(fm("KEXP", 90.3).place == "Seattle")
}

@Test func typedNamesAreTrimmedAndCapped() {
    #expect(typedName("  Radio   Paradise ") == "Radio Paradise")
    #expect(typedName("   ") == nil)
    #expect(typedName("") == nil)
    #expect(typedName(String(repeating: "a", count: 50))?.count == maxNameLength)
}

@Test func theFreeSpotOnAnEmptyDialIsMidBand() {
    #expect(StationList().freeFrequency() == 97.9)
}

@Test func theFreeSpotIsInTheWidestGapOnAnOddTenth() {
    var list = StationList()
    _ = list.add(fm("KEXP", 90.3))
    _ = list.add(fm("KUOW", 94.9))
    _ = list.add(fm("KING", 98.1))
    // The widest gap is from 98.1 to the band's top end (108.1): its middle is 103.1.
    #expect(list.freeFrequency() == 103.1)
}

@Test func theFreeSpotIsNeverTaken() {
    var list = StationList()
    var mhz = 88.1
    while list.presets.count < StationList.limit {
        _ = list.add(fm("K\(list.presets.count)", mhz))
        mhz += 0.2
    }
    let free = list.freeFrequency()
    #expect(!list.presets.contains { abs($0.frequency - free) < 0.05 })
}

@Test func anFMStationMovesAnInternetStationAside() {
    var list = StationList()
    _ = list.add(fm("KEXP", 90.3))
    _ = list.add(web("Radio Paradise", 99.1))
    #expect(list.add(fm("KISW", 99.1)) == .added)
    #expect(list.presets.map(\.callSign) == ["KEXP", "RADIO PARADISE", "KISW"])
    let moved = list.presets[1]
    #expect(moved.isInternet)
    #expect(moved.frequency != 99.1)
    #expect(!list.presets.contains { $0 != moved && abs($0.frequency - moved.frequency) < 0.05 })
}

@Test func anInternetStationNeverTakesAnFMStationsPlace() {
    var list = StationList()
    let kexp = fm("KEXP", 90.3)
    _ = list.add(kexp)
    #expect(list.add(web("Radio Paradise", 90.3)) == .added)
    #expect(list.presets[0] == kexp)
    #expect(list.presets[1].frequency != 90.3)
}

@Test func namesAreTheSameInAnyCase() {
    var list = StationList()
    _ = list.add(web("Radio Paradise", 99.1))
    #expect(list.add(web("radio paradise", 101.1)) == .alreadyThere)
}

@Test func anInternetStationSurvivesSavingAndLoading() throws {
    var list = StationList()
    _ = list.add(web("Radio Paradise", 99.1))
    let loaded = StationList.decoded(from: try list.encoded())
    #expect(loaded.presets == list.presets)
    #expect(loaded.presets[0].isInternet)
}

@Test func theFaceAndLockScreenSayInternetRadio() throws {
    let station = web("Radio Paradise", 99.1)
    var radio = Radio(stations: [station])
    radio.togglePower()
    let mark = try #require(radio.scale.marks.first { $0.station == station })
    radio.tune(toPosition: mark.position)
    #expect(radio.tuning.locked == station)
    #expect(radio.display(playback: .playing).subtitle == "Internet radio")
    #expect(radio.nowPlaying?.artist == "99.1 MHz · Internet radio")
}
