import Foundation
import Testing
@testable import RadioCore

private let kexp = Station(callSign: "KEXP-FM", name: "KEXP", licenceCity: "Seattle", frequency: 90.3,
                           streamURL: URL(string: "https://example.com/kexp")!)

private let stations = [kexp]

/// Switched on, the needle on `station`'s mark.
private func radioOn(_ station: Station = kexp) -> Radio {
    var radio = Radio(stations: stations)
    radio.togglePower()
    if let mark = radio.scale.marks.first(where: { $0.station == station }) {
        radio.tune(toPosition: mark.position)
    }
    return radio
}

@Test func nowPlayingIsNilWhileOff() {
    let radio = Radio(stations: stations)
    #expect(!radio.powerOn)
    #expect(radio.nowPlaying == nil)
}

@Test func nowPlayingClearsWhenSwitchedOff() {
    var radio = radioOn()
    #expect(radio.nowPlaying != nil)
    radio.togglePower()
    #expect(radio.nowPlaying == nil)
}

@Test func nowPlayingShowsTheLockedStation() {
    let radio = radioOn()
    #expect(radio.tuning.locked == kexp)
    #expect(radio.nowPlaying
        == NowPlaying(title: "KEXP", artist: "90.3 MHz · Seattle", album: "Seattle", isPlaying: true))
}

/// Live is playing, whatever the stream does: static and a station tuning in sound, as on a
/// radio, so the lock screen offers pause, which switches off.
@Test func nowPlayingIsPlayingWhileLive() {
    let radio = radioOn()
    #expect(radio.isLive)
    #expect(radio.nowPlaying?.title == "KEXP")
    #expect(radio.nowPlaying?.isPlaying == true)
}

/// Held by an interruption (on, suspended): paused, so the lock screen offers play, which resumes.
@Test func nowPlayingIsPausedWhileHeld() {
    var radio = radioOn()
    radio.setSuspended(true)
    #expect(radio.powerOn && !radio.isLive)
    #expect(radio.nowPlaying
        == NowPlaying(title: "KEXP", artist: "90.3 MHz · Seattle", album: "Seattle", isPlaying: false))
}

@Test func nowPlayingBetweenStationsShowsTheNeedle() {
    var radio = radioOn()
    radio.tune(toPosition: 1)
    #expect(radio.tuning.locked == nil)
    #expect(radio.nowPlaying
        == NowPlaying(title: "Between stations", artist: "108.5 MHz", album: "", isPlaying: true))
    radio.tune(toPosition: 0.8)
    let expected = String(format: "%.1f MHz", radio.tuning.frequency)
    #expect(radio.nowPlaying?.artist == expected)
}

/// With no stations the lock screen says what the face says, not "Between stations".
@Test func nowPlayingWithNoStationsSaysHowToAddOne() {
    var radio = Radio(stations: [])
    #expect(radio.nowPlaying == nil)
    radio.togglePower()
    #expect(radio.nowPlaying
        == NowPlaying(title: "No stations yet", artist: "Open the radio to add one", album: "", isPlaying: true))
    radio.setSuspended(true)
    #expect(radio.nowPlaying?.title == "No stations yet")
    #expect(radio.nowPlaying?.isPlaying == false)
}

@Test func nowPlayingSaysNoSignalForADeadStation() {
    var radio = radioOn()
    radio.markDead(kexp.callSign)
    #expect(radio.nowPlaying
        == NowPlaying(title: "No signal", artist: "90.3 MHz · Seattle", album: "Seattle", isPlaying: true))
}

// MARK: - The lock screen

@Test func lockScreenIsNowPlayingWhileOn() {
    var radio = radioOn()
    let stale = NowPlaying(title: "Old", artist: "", album: "", isPlaying: true)
    #expect(radio.lockScreen(kept: nil) == radio.nowPlaying)
    #expect(radio.lockScreen(kept: stale) == radio.nowPlaying)
    radio.setSuspended(true)
    #expect(radio.lockScreen(kept: stale) == radio.nowPlaying)
}

/// Switched off from afar the card stays, paused, so play can switch the radio back on; switched
/// off on the radio itself nothing is kept, and nothing shows.
@Test func lockScreenKeepsAPausedCardWhenOff() throws {
    var radio = radioOn()
    let last = try #require(radio.nowPlaying)
    radio.togglePower()
    #expect(radio.lockScreen(kept: last)
        == NowPlaying(title: "KEXP", artist: "90.3 MHz · Seattle", album: "Seattle", isPlaying: false))
    #expect(radio.lockScreen(kept: last.paused) == last.paused)
    #expect(radio.lockScreen(kept: nil) == nil)
}

private let shown = NowPlaying(title: "Between stations", artist: "95.1 MHz", album: "Seattle", isPlaying: false)

@Test func nowPlayingWriteIsNeverDueForNoChange() {
    #expect(!nowPlayingWriteIsDue(last: nil, next: nil, lastWrite: nil, now: 0))
    #expect(!nowPlayingWriteIsDue(last: shown, next: shown, lastWrite: 0, now: 10))
}

@Test func nowPlayingWriteIsDueAtOnceForPowerAndTitleAlbumPlaying() {
    #expect(nowPlayingWriteIsDue(last: nil, next: shown, lastWrite: 5, now: 5))
    #expect(nowPlayingWriteIsDue(last: shown, next: nil, lastWrite: 5, now: 5))
    let station = NowPlaying(title: "KEXP", artist: "90.3 MHz · Seattle", album: "Seattle", isPlaying: false)
    #expect(nowPlayingWriteIsDue(last: shown, next: station, lastWrite: 5, now: 5))
    let otherBand = NowPlaying(title: shown.title, artist: shown.artist, album: "Fargo", isPlaying: false)
    #expect(nowPlayingWriteIsDue(last: shown, next: otherBand, lastWrite: 5, now: 5))
    let playing = NowPlaying(title: shown.title, artist: shown.artist, album: shown.album, isPlaying: true)
    #expect(nowPlayingWriteIsDue(last: shown, next: playing, lastWrite: 5, now: 5))
}

@Test func nowPlayingArtistAloneWaitsAQuarterSecond() {
    let moved = NowPlaying(title: shown.title, artist: "95.2 MHz", album: shown.album, isPlaying: false)
    #expect(nowPlayingWriteIsDue(last: shown, next: moved, lastWrite: nil, now: 5))
    #expect(!nowPlayingWriteIsDue(last: shown, next: moved, lastWrite: 5, now: 5.24))
    #expect(nowPlayingWriteIsDue(last: shown, next: moved, lastWrite: 5, now: 5.25))
}
