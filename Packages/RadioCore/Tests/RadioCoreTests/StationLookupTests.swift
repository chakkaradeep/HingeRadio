import Foundation
import Testing
@testable import RadioCore

private func kexpText() throws -> String {
    let url = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .appendingPathComponent("Fixtures/fcc-kexp.txt")
    return try String(contentsOf: url, encoding: .utf8)
}

private func kexpRows() throws -> [String] {
    try kexpText().split(whereSeparator: \.isNewline).map(String.init)
}

@Test func icyNames() {
    #expect(icyStation("KEXP 90.3 FM") == NamedStation(callSign: "KEXP", frequency: 90.3))
    #expect(icyStation("KING-FM 98.1 Classical") == NamedStation(callSign: "KING", frequency: 98.1))
    #expect(icyStation("Jazz24") == nil)
    #expect(icyStation("WFMU 91.1 Jersey City") == NamedStation(callSign: "WFMU", frequency: 91.1))
    #expect(icyStation("KEXP") == NamedStation(callSign: "KEXP", frequency: nil))
    #expect(icyStation(nil) == nil)
    #expect(icyStation("") == nil)
    #expect(icyStation("1090 KJR") == NamedStation(callSign: "KJR", frequency: nil))
}

@Test func icyNameNeedsAnUpperCaseWord() {
    #expect(icyStation("Kiss 108") == nil)
    #expect(icyStation("KISS 108") == NamedStation(callSign: "KISS", frequency: nil))
    #expect(icyStation("Kiss 108.0") == nil)
}

@Test func fccURL() {
    #expect(fccCallURL("kexp").absoluteString
            == "https://transition.fcc.gov/fcc-bin/fmq?call=KEXP&list=4&size=9")
}

@Test func findsTheMainFMLicence() throws {
    #expect(fccLookup(try kexpText(), callSign: "KEXP")
            == .found(callSign: "KEXP", frequency: 90.3, town: "Seattle"))
}

@Test func lowPowerCounts() throws {
    let row = try kexpRows()[1].replacingOccurrences(of: "|FS |", with: "|FL |")
    #expect(fccLookup(row, callSign: "KEXP")
            == .found(callSign: "KEXP", frequency: 90.3, town: "Seattle"))
}

@Test func boosterOnlyIsNotFM() throws {
    #expect(fccLookup(try kexpRows()[1], callSign: "KEXP") == .notFM)
}

@Test func otherCallSignIsNotFM() throws {
    #expect(fccLookup(try kexpText(), callSign: "KING") == .notFM)
}

@Test func emptyIsNotFM() {
    #expect(fccLookup("", callSign: "KEXP") == .notFM)
    #expect(fccLookup(" \n\t\n", callSign: "KEXP") == .notFM)
}

@Test func htmlIsUnreadable() {
    #expect(fccLookup("<html><body>Maintenance</body></html>", callSign: "KEXP") == .unreadable)
}

@Test func makesAStation() throws {
    let stream = URL(string: "https://live.kexp.org/kexp128.mp3")!
    let lookup = FCCLookup.found(callSign: "KEXP", frequency: 90.3, town: "Seattle")
    #expect(station(lookup, stream: stream)
            == Station(callSign: "KEXP", name: "KEXP", licenceCity: "Seattle",
                       frequency: 90.3, streamURL: stream))
    #expect(station(.notFM, stream: stream) == nil)
}

@Test func typedCallSigns() {
    #expect(typedCallSign("KEXP") == "KEXP")
    #expect(typedCallSign(" kexp ") == "KEXP")
    #expect(typedCallSign("knkx\n") == "KNKX")
    #expect(typedCallSign("KEXP-FM") == "KEXP")
    #expect(typedCallSign("kexp-fm") == "KEXP")
    #expect(typedCallSign("WFMU-LP") == "WFMU")
    #expect(typedCallSign("KJR") == "KJR")
}

@Test func typedCallSignsRefused() {
    #expect(typedCallSign("") == nil)
    #expect(typedCallSign("   ") == nil)
    #expect(typedCallSign("KEXP 90.3") == nil)
    #expect(typedCallSign("CBC") == nil)
    #expect(typedCallSign("KEXPX") == nil)
    #expect(typedCallSign("K1XP") == nil)
    #expect(typedCallSign("KE") == nil)
    #expect(typedCallSign("KEXP&list=1") == nil)
    #expect(typedCallSign("KEXP-AM") == nil)
}
