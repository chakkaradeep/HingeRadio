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

private func internet(_ name: String, _ mhz: Double) -> Station {
    .internet(named: name, frequency: mhz, stream: URL(string: "https://example.org/\(name)")!)
}

private func three() -> StationList {
    var list = StationList()
    _ = list.add(station("KING", 98.1)); _ = list.add(station("KUOW", 94.9)); _ = list.add(station("KNKX", 88.5))
    return list
}

@Test func roomIsThreeOrTwenty() {
    #expect(StationList.freeLimit == 3)
    #expect(StationList.room(fullDial: false) == 3)
    #expect(StationList.room(fullDial: true) == 20)
}

@Test func addRefusesAtTheLimitItIsGiven() {
    var list = three()
    #expect(list.add(station("KEXP", 90.3), limit: 3) == .full)
    #expect(list.presets.count == 3)
    #expect(list.add(station("KEXP", 90.3), limit: 20) == .added)
}

@Test func overTheFreeLimitKeepsEveryStationAndRefusesMore() {
    var list = three()
    _ = list.add(station("KEXP", 90.3)); _ = list.add(station("KBCS", 91.3))      // bought, then refunded
    #expect(list.add(station("KSER", 90.7), limit: 3) == .full)
    #expect(list.presets.count == 5)
    list.remove(callSign: "KING"); list.remove(callSign: "KUOW")
    #expect(list.add(station("KSER", 90.7), limit: 3) == .full)                   // 3 left: still at the limit
    list.remove(callSign: "KNKX")
    #expect(list.add(station("KSER", 90.7), limit: 3) == .added)                  // under 3 again
}

@Test func decodingKeepsTwentyWhateverThePurchase() throws {
    var list = StationList()
    for i in 0..<20 { _ = list.add(station("K\(i)", 88.1 + Double(i) * 0.2)) }
    #expect(StationList.decoded(from: try list.encoded()).presets.count == 20)
}

@Test func aTakenFrequencyIsAskedAboutBeforeTheLimit() {
    let list = three()
    let king = list.presets[0]
    #expect(list.outcome(ofAdding: station("KXYZ", 98.1), limit: 3) == .frequencyTaken(by: king))
    #expect(list.outcome(ofAdding: station("KING", 99.9), limit: 3) == .alreadyThere)
    #expect(list.outcome(ofAdding: station("KEXP", 90.3), limit: 3) == .full)
    #expect(list.presets.count == 3)                                              // nothing changed
}

@Test func needsFullDialOnlyForRoom() {
    let list = three()
    #expect(list.needsFullDial(toAdd: station("KEXP", 90.3), fullDial: false))
    #expect(!list.needsFullDial(toAdd: station("KEXP", 90.3), fullDial: true))
    #expect(!list.needsFullDial(toAdd: station("KXYZ", 98.1), fullDial: false))   // a Replace question, free
    #expect(!list.needsFullDial(toAdd: station("KING", 99.9), fullDial: false))   // already there
    var two = three(); two.remove(callSign: "KNKX")
    #expect(!two.needsFullDial(toAdd: station("KEXP", 90.3), fullDial: false))
}

@Test func saysFullDialAtTheFreeLimitOnly() {
    var list = three()
    #expect(list.saysFullDial(fullDial: false))
    #expect(!list.saysFullDial(fullDial: true))
    list.remove(callSign: "KNKX")
    #expect(!list.saysFullDial(fullDial: false))
}

/// A free radio holding 20 (bought, then refunded): the full dial holds no more, so the note is not due.
@Test func saysFullDialNotAtTwenty() {
    var list = StationList()
    for i in 0..<20 { _ = list.add(station("K\(i)", 88.1 + Double(i) * 0.2)) }
    #expect(!list.saysFullDial(fullDial: false))
    #expect(!list.saysFullDial(fullDial: true))
}

/// At the free limit, an internet station coming to a licensed station's frequency is turned away
/// for room alone: at 20 it would go to a free spot.
@Test func anInternetStationOnATakenFrequencyAtTheFreeLimitNeedsTheFullDial() {
    var list = three()
    let arriving = internet("Radiomast", 98.1)                                    // KING's frequency
    #expect(list.outcome(ofAdding: arriving, limit: 3) == .full)
    #expect(list.outcome(ofAdding: arriving, limit: 20) == .added)
    #expect(list.needsFullDial(toAdd: arriving, fullDial: false))
    #expect(list.add(arriving, limit: 3) == .full)
    #expect(list.presets.map(\.callSign) == ["KING", "KUOW", "KNKX"])
}

/// At the free limit, a licensed station coming to a licensed station's frequency is a Replace
/// question at either limit, never the full dial's.
@Test func aLicensedStationOnATakenFrequencyAtTheFreeLimitIsAskedAbout() {
    var list = three()
    let king = list.presets[0]
    let arriving = station("KXYZ", 98.1)
    #expect(list.outcome(ofAdding: arriving, limit: 3) == .frequencyTaken(by: king))
    #expect(list.outcome(ofAdding: arriving, limit: 20) == .frequencyTaken(by: king))
    #expect(!list.needsFullDial(toAdd: arriving, fullDial: false))
    #expect(list.add(arriving, limit: 3) == .frequencyTaken(by: king))
    #expect(list.presets.map(\.callSign) == ["KING", "KUOW", "KNKX"])
}

@Test func replaceLastTakesTheLastPlace() {
    var list = three()
    #expect(list.last?.callSign == "KNKX")
    #expect(list.replaceLast(with: station("KEXP", 90.3)) == .added)
    #expect(list.presets.map(\.callSign) == ["KING", "KUOW", "KEXP"])
    #expect(list.last?.callSign == "KEXP")                                        // the new one is the last
}

@Test func replaceLastRefusesWhatAddRefuses() {
    var list = three()
    #expect(list.replaceLast(with: station("KING", 99.9)) == .alreadyThere)
    #expect(list.replaceLast(with: station("KXYZ", 98.1)) == .frequencyTaken(by: list.presets[0]))
    #expect(list.presets.map(\.callSign) == ["KING", "KUOW", "KNKX"])
}

@Test func replaceLastMovesAnInternetStationOutOfTheWay() {
    var list = StationList()
    _ = list.add(internet("Radiomast", 90.3)); _ = list.add(station("KUOW", 94.9)); _ = list.add(station("KNKX", 88.5))
    #expect(list.replaceLast(with: station("KEXP", 90.3)) == .added)
    #expect(list.presets.map(\.callSign) == ["RADIOMAST", "KUOW", "KEXP"])
    #expect(list.presets[0].frequency != 90.3)                                    // moved to a free spot
    #expect(Set(list.presets.map(\.frequency)).count == 3)
}

@Test func replaceLastWithAnInternetStationTakesAFreeSpot() {
    var list = three()
    let spot = list.freeFrequency()                                               // found with KNKX still there
    #expect(list.replaceLast(with: internet("Radiomast", spot)) == .added)
    #expect(list.presets.map(\.callSign) == ["KING", "KUOW", "RADIOMAST"])
    #expect(Set(list.presets.map(\.frequency)).count == 3)
}

@Test func replaceLastOnAnEmptyListAdds() {
    var list = StationList()
    #expect(list.replaceLast(with: station("KEXP", 90.3)) == .added)
    #expect(list.presets.count == 1)
}
