import Testing
import Foundation
@testable import RadioCore

private func station(_ call: String, _ mhz: Double) -> Station {
    Station(callSign: call, name: call, licenceCity: "Seattle", frequency: mhz,
            streamURL: URL(string: "https://example.org/\(call)")!)
}

@Test func addsInOrderAndSortsTheDial() {
    var list = StationList()
    #expect(list.add(station("KING", 98.1)) == .added)
    #expect(list.add(station("KEXP", 90.3)) == .added)
    #expect(list.presets.map(\.callSign) == ["KING", "KEXP"])
    #expect(list.dial.map(\.callSign) == ["KEXP", "KING"])
}

@Test func refusesTheSameCallSign() {
    var list = StationList()
    _ = list.add(station("KEXP", 90.3))
    #expect(list.add(station("KEXP", 95.5)) == .alreadyThere)
    #expect(list.presets.count == 1)
}

@Test func refusesATakenFrequencyAndNamesIt() {
    var list = StationList()
    let kexp = station("KEXP", 90.3)
    _ = list.add(kexp)
    #expect(list.add(station("KXYZ", 90.3)) == .frequencyTaken(by: kexp))
    #expect(list.presets.count == 1)
}

@Test func replaceKeepsThePresetPlace() {
    var list = StationList()
    let kexp = station("KEXP", 90.3)
    _ = list.add(station("KING", 98.1))
    _ = list.add(kexp)
    _ = list.add(station("KNKX", 88.5))
    list.replace(kexp, with: station("KXYZ", 90.3))
    #expect(list.presets.map(\.callSign) == ["KING", "KXYZ", "KNKX"])
}

@Test func fullAtTwenty() {
    var list = StationList()
    for i in 0..<20 {
        #expect(list.add(station("K\(i)", 88.1 + Double(i) * 0.2)) == .added)
    }
    #expect(list.add(station("KLAST", 107.1)) == .full)
    #expect(list.presets.count == 20)
}

@Test func removes() {
    var list = StationList()
    _ = list.add(station("KING", 98.1))
    _ = list.add(station("KEXP", 90.3))
    list.remove(callSign: "KEXP")
    #expect(list.presets.map(\.callSign) == ["KING"])
    #expect(list.dial.map(\.callSign) == ["KING"])
    list.remove(callSign: "NOPE")
    #expect(list.presets.map(\.callSign) == ["KING"])
}

@Test func roundTrips() throws {
    var list = StationList()
    _ = list.add(station("KING", 98.1))
    _ = list.add(station("KEXP", 90.3))
    #expect(StationList.decoded(from: try list.encoded()) == list)
}

@Test func badDataIsEmpty() {
    #expect(StationList.decoded(from: Data("nope".utf8)).presets.isEmpty)
}

@Test func decodingDropsDuplicatesAndOverflow() throws {
    var raw = (0..<20).map { station("K\($0)", 88.1 + Double($0) * 0.2) }
    raw.insert(station("K3", 100.1), at: 5)    // repeated call sign
    raw.insert(station("KDUP", 88.1), at: 7)   // repeated frequency
    #expect(raw.count == 22)
    let data = try JSONEncoder().encode(StationList(presets: raw))
    let list = StationList.decoded(from: data)
    #expect(list.presets.count == 20)
    #expect(list.presets.map(\.callSign) == (0..<20).map { "K\($0)" })
    #expect(list.presets[3].frequency == 88.1 + 3 * 0.2)
}

/// The lock screen's next and previous: preset order, wrapping round the ends.
@Test func presetAfterStepsInTheOrderAddedAndWraps() {
    var list = StationList()
    _ = list.add(station("KING", 98.1))
    _ = list.add(station("KEXP", 90.3))
    _ = list.add(station("KNKX", 88.5))
    #expect(list.preset(after: "KING", forward: true)?.callSign == "KEXP")
    #expect(list.preset(after: "KEXP", forward: true)?.callSign == "KNKX")
    #expect(list.preset(after: "KNKX", forward: true)?.callSign == "KING")
    #expect(list.preset(after: "KING", forward: false)?.callSign == "KNKX")
    #expect(list.preset(after: "KNKX", forward: false)?.callSign == "KEXP")
}

@Test func presetAfterNothingLockedTakesAnEnd() {
    var list = StationList()
    _ = list.add(station("KING", 98.1))
    _ = list.add(station("KEXP", 90.3))
    #expect(list.preset(after: nil, forward: true)?.callSign == "KING")
    #expect(list.preset(after: nil, forward: false)?.callSign == "KEXP")
    #expect(list.preset(after: "KGONE", forward: true)?.callSign == "KING")
    #expect(list.preset(after: "KGONE", forward: false)?.callSign == "KEXP")
}

@Test func presetAfterWithOnePresetOrNone() {
    #expect(StationList().preset(after: nil, forward: true) == nil)
    #expect(StationList().preset(after: "KEXP", forward: false) == nil)
    var list = StationList()
    _ = list.add(station("KEXP", 90.3))
    #expect(list.preset(after: "KEXP", forward: true)?.callSign == "KEXP")
    #expect(list.preset(after: "KEXP", forward: false)?.callSign == "KEXP")
}
