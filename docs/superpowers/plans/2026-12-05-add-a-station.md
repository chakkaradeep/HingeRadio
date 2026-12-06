# Add a Station Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Hinge Radio ships with no stations and no stream links. People add stations by pasting the link a station publishes; the stations appear on the dial at their frequency and in a preset row in the order added.

**Architecture:** RadioCore loses HERE, the bundled station file and its bands, and gains three tested pieces: `StationList` (the person's stations and their rules), `LinkCheck` (what a pasted link is, and reading playlists), and `StationLookup` (the call sign from a stream's name, and the FCC's answer for one call sign). `Radio` holds one list of stations instead of cities. The app adds a `StationStore` (saves the list), a `LinkChecker` actor (the network side of adding), the `AddStationSheet`, and a `PresetRow` in place of `BandSwitch`.

**Tech Stack:** Swift 6, SwiftUI, Swift Testing (RadioCore), AVFoundation, SafariServices, XcodeGen.

**Spec:** `docs/2026-12-05-add-a-station-design.md`. Depends on `docs/superpowers/plans/2026-12-05-station-directory-site.md` for the directory's address (Task 7 uses a placeholder until it is published).

## Global Constraints

- The app ships **no station and no stream link**: no bundled station file, no starter list, no lookups that supply streams (NPR, Radio Browser). The only network calls are to a link the person pasted (and the entries of a playlist it returns) and to the FCC with one call sign.
- At most **20** stations. **One per call sign and one per frequency.** Saved in Application Support, never Caches.
- Stations are FM only: FCC service `FM` or `FL`, status `LIC`. Not `FS`, `FX` or others. AM and internet-only stations are refused with "Hinge Radio can only add FM stations for now."
- Streams must be **https after redirects**. Playable types: `audio/mpeg`, `audio/aac`, `audio/aacp`, `application/vnd.apple.mpegurl`, `application/x-mpegurl`. Playlists: `.pls`, `.m3u`, or types `audio/x-scpls`, `audio/x-mpegurl`, `audio/mpegurl`.
- A link that doesn't answer gives up after **8 seconds**.
- Exact copy (from the spec): "No stations yet"; "Open the radio to add one"; "＋ Add a station"; "Need help finding a station?"; "That's a web page, not a stream. Look for a Listen or Streaming page on the station's website."; "This stream isn't secure (http), and iOS won't play it."; "That link didn't answer. Check it and try again."; "Which station is this?"; "Hinge Radio can only add FM stations for now."; "Remove KEXP" (the call sign varies).
- About card: Stations: "Stations you add are looked up in the FCC's public list of licensed stations, which gives their frequency and town." Streams: "You add the streams, from each station's own website. Hinge Radio plays them from the station and keeps no copy." Keep the lettering credit and "The station names belong to their broadcasters. Hinge Radio is not affiliated with them."
- The directory opens in `SFSafariViewController` with a fixed address and no query.
- Lock screen next/previous: preset order. Tuning wheels: frequency order.
- The half-open dial shows dots only; the fully open tall dial keeps its names and tape.
- Nothing about the person (location, their stations) is sent anywhere. Never log a pasted link's query string.
- Never write the owner's device UDID, Team ID or location into a committed file; use `<sim-id>`, `<device-udid>`, `<TEAM_ID>`.
- Simulator: use the Hinge Radio Duo simulator, never the one DuoPrompter uses. Stop processes only by pid.
- After adding or removing files, run `xcodegen generate`.

## Review Focus

1. **A stream that sends no `icy-name`** (KNKX's doesn't): expected the sheet asks "Which station is this?" and the call sign typed decides. Test in Task 3 (`icyStation` returns nil) and checked in Task 7.
2. **A pasted station website instead of a stream** (`https://www.kexp.org/`): expected the web-page message, not a spinner or a crash. Test in Task 2.
3. **A playlist whose entries are all http, or that holds only other playlists**: expected the insecure message, and no recursion past one level. Test in Task 2.
4. **The 21st station, a second station at a taken frequency, or the same call sign twice**: expected the full, replace, and already-there outcomes, with the list unchanged until the person confirms. Test in Task 1.
5. **Removing the station that is playing, or the last station**: expected playback stops, the needle settles on a neighbour or the radio shows its empty state, and the next launch opens there. Test in Task 4; checked in Task 6.

---

### Task 1: The person's stations (`StationList`)

**Files:**
- Create: `Packages/RadioCore/Sources/RadioCore/StationList.swift`
- Test: `Packages/RadioCore/Tests/RadioCoreTests/StationListTests.swift`

**Interfaces:**
- Consumes: `Station` (`StationFile.swift`; Task 4 leaves only `Station` in that file).
- Produces:
  - `public struct StationList: Codable, Equatable, Sendable`, with `public static let limit = 20`, `public private(set) var presets: [Station]` (order added), `public var dial: [Station]` (sorted by frequency), `public init(presets: [Station] = [])`.
  - `public enum AddOutcome: Equatable, Sendable { case added, alreadyThere, full, frequencyTaken(by: Station) }`
  - `public mutating func add(_ station: Station) -> AddOutcome` (changes the list only on `.added`)
  - `public mutating func replace(_ old: Station, with new: Station)` (new takes old's preset place)
  - `public mutating func remove(callSign: String)`
  - `public func encoded() throws -> Data`, `public static func decoded(from data: Data) -> StationList` (unreadable data gives an empty list; a list over the limit keeps the first 20; duplicates by call sign or frequency keep the first).

- [ ] **Step 1: Write the failing tests**

Tests (Swift Testing, `@Test`), using a helper `func station(_ call: String, _ mhz: Double) -> Station` with stream `https://example.org/\(call)`:
- `addsInOrderAndSortsTheDial`: add KING 98.1, KEXP 90.3 → `presets.map(\.callSign) == ["KING", "KEXP"]`, `dial.map(\.callSign) == ["KEXP", "KING"]`.
- `refusesTheSameCallSign`: second KEXP → `.alreadyThere`, count 1.
- `refusesATakenFrequencyAndNamesIt`: KEXP 90.3 then KXYZ 90.3 → `.frequencyTaken(by: KEXP)`, count 1.
- `replaceKeepsThePresetPlace`: KING, KEXP, KNKX; replace KEXP with KXYZ 90.3 → presets `["KING", "KXYZ", "KNKX"]`.
- `fullAtTwenty`: 20 stations at 88.1, 88.3, …; the 21st → `.full`, count 20.
- `removes`: remove "KEXP" → gone from presets and dial; removing an unknown call sign changes nothing.
- `roundTrips`: `decoded(from: encoded())` equals the list.
- `badDataIsEmpty`: `decoded(from: Data("nope".utf8)).presets.isEmpty`.
- `decodingDropsDuplicatesAndOverflow`: JSON with 22 stations including a repeated call sign and a repeated frequency → 20 kept, first of each duplicate kept.

- [ ] **Step 2: Run them to see them fail**

Run: `swift test --package-path Packages/RadioCore --filter StationListTests`
Expected: FAIL, "cannot find 'StationList' in scope".

- [ ] **Step 3: Implement `StationList`**

Frequencies compare equal within 0.05 MHz. `decoded` decodes `presets`, then re-adds them one by one through `add`, so the same rules apply.

- [ ] **Step 4: Run them to see them pass**

Run: `swift test --package-path Packages/RadioCore --filter StationListTests`
Expected: 9 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Packages/RadioCore/Sources/RadioCore/StationList.swift Packages/RadioCore/Tests/RadioCoreTests/StationListTests.swift
git commit -m "StationList: the person's stations, at most 20, one per call sign and frequency"
```

### Task 2: What a pasted link is (`LinkCheck`)

**Files:**
- Create: `Packages/RadioCore/Sources/RadioCore/LinkCheck.swift`
- Test: `Packages/RadioCore/Tests/RadioCoreTests/LinkCheckTests.swift`

**Interfaces:**
- Produces:
  - `public func pastedLink(_ text: String) -> URL?`: trims spaces and line breaks; takes the first line; adds `https://` when there is no scheme and the text looks like a host; nil for anything without an http(s) host.
  - `public enum LinkKind: Equatable, Sendable { case stream(format: String), playlist, webPage, insecure, unplayable }` where `format` is "MP3", "AAC" or "HLS".
  - `public func linkKind(status: Int, contentType: String?, finalURL: URL) -> LinkKind`: http after redirects → `.insecure` (checked first); status not 200 → `.unplayable`; `.pls`/`.m3u` extension or a playlist type → `.playlist`; a playable type → `.stream`; `text/html` → `.webPage`; else `.unplayable`.
  - `public func playlistEntries(_ text: String) -> [URL]`: reads `.pls` (`FileN=` lines, by N) and `.m3u` (non-comment lines) alike; http and https only; order kept; at most 10.
  - `public func bitrate(icyBR: String?) -> Int?`.

- [ ] **Step 1: Write the failing tests**

- `pastedLinkTrimsAndAddsScheme`: `"  https://kexp.streamguys1.com/kexp160.aac\n"` → that URL; `"kexp.streamguys1.com/kexp160.aac"` → `https://kexp.streamguys1.com/kexp160.aac`; `"not a link"`, `""`, `"ftp://x.org/a"` → nil; two lines → the first.
- `kinds`: `(200, "audio/aac", https…)` → `.stream(format: "AAC")`; `(200, "audio/mpeg; charset=x", https…)` → `.stream(format: "MP3")`; `(200, "application/vnd.apple.mpegurl", https…)` → `.stream(format: "HLS")`; `(200, "text/html; charset=utf-8", https://www.kexp.org/)` → `.webPage`; `(200, "audio/x-scpls", https…/live.pls)` → `.playlist`; `(200, "text/plain", https…/live.m3u)` → `.playlist`; `(200, "audio/mpeg", http://…)` → `.insecure`; `(404, "audio/mpeg", https…)` → `.unplayable`.
- `readsPLS`: `"[playlist]\nFile2=https://b.org/2\nFile1=https://a.org/1\nTitle1=x\nNumberOfEntries=2\n"` → `[a, b]`.
- `readsM3U`: `"#EXTM3U\n#EXTINF:-1,KEXP\nhttps://a.org/1\n\nhttp://b.org/2\nfile:///etc/passwd\n"` → `[https://a.org/1, http://b.org/2]`.
- `playlistCapsAtTen`: 15 entries → 10.
- `bitrate`: `"160"` → 160, `"160,128"` → 160, nil/`"x"` → nil.

- [ ] **Step 2: Run them to see them fail**

Run: `swift test --package-path Packages/RadioCore --filter LinkCheckTests`
Expected: FAIL, "cannot find 'linkKind' in scope".

- [ ] **Step 3: Implement.** `isPlayable` in `StreamSources.swift` stays until Task 5 deletes that file; `LinkCheck` keeps its own type list (the constraint's five types).

- [ ] **Step 4: Run them to see them pass**

Expected: 6 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Packages/RadioCore/Sources/RadioCore/LinkCheck.swift Packages/RadioCore/Tests/RadioCoreTests/LinkCheckTests.swift
git commit -m "LinkCheck: tell a stream from a playlist, a web page or an insecure link"
```

### Task 3: Which station a stream is (`StationLookup`)

**Files:**
- Create: `Packages/RadioCore/Sources/RadioCore/StationLookup.swift`
- Create: `Packages/RadioCore/Tests/RadioCoreTests/Fixtures/fcc-kexp.txt` (the FCC's answer for `call=KEXP`: two rows, `FM` and `FS`, copied from `https://transition.fcc.gov/fcc-bin/fmq?call=KEXP&list=4&size=9`)
- Test: `Packages/RadioCore/Tests/RadioCoreTests/StationLookupTests.swift`

**Interfaces:**
- Produces:
  - `public struct NamedStation: Equatable, Sendable { public let callSign: String; public let frequency: Double? }`
  - `public func icyStation(_ icyName: String?) -> NamedStation?`: the first whole word of 3-4 letters starting with K or W (after dropping a `-FM`/`-LP` suffix), and an FM frequency 87.5-108.0 if one appears; nil when there is no call sign.
  - `public func fccCallURL(_ callSign: String) -> URL`: `https://transition.fcc.gov/fcc-bin/fmq?call=<CALL>&list=4&size=9`, call sign upper-cased and percent-encoded.
  - `public enum FCCLookup: Equatable, Sendable { case found(callSign: String, frequency: Double, town: String), notFM, unreadable }`
  - `public func fccLookup(_ text: String, callSign: String) -> FCCLookup`: the first row whose base call sign equals `callSign`, service `FM` or `FL`, status `LIC`. Town is title-cased. Rows of the right call sign but another service → `.notFM`. An empty body → `.notFM`. Anything that is not row-shaped (HTML) → `.unreadable`.
  - `public func station(_ lookup: FCCLookup, stream: URL) -> Station?` for `.found`.

- [ ] **Step 1: Write the failing tests**

- `icyNames`: `"KEXP 90.3 FM"` → KEXP, 90.3; `"KING-FM 98.1 Classical"` → KING, 98.1; `"Jazz24"` → nil; `"WFMU 91.1 Jersey City"` → WFMU, 91.1; `"KEXP"` → KEXP, nil; `nil`/`""` → nil; `"1090 KJR"` → KJR, nil (1090 isn't FM).
- `fccURL`: `fccCallURL("kexp").absoluteString == "https://transition.fcc.gov/fcc-bin/fmq?call=KEXP&list=4&size=9"`.
- `findsTheMainFMLicence`: the fixture → `.found(callSign: "KEXP", frequency: 90.3, town: "Seattle")`.
- `lowPowerCounts`: one `FL` `LIC` row → `.found`.
- `boosterOnlyIsNotFM`: only the `FS` row → `.notFM`.
- `emptyIsNotFM` and `htmlIsUnreadable`.
- `makesAStation`: `.found` + stream → `Station(callSign: "KEXP", name: "KEXP", licenceCity: "Seattle", frequency: 90.3, streamURL: stream)`.

- [ ] **Step 2: Run them to see them fail**

Run: `swift test --package-path Packages/RadioCore --filter StationLookupTests`
Expected: FAIL, "cannot find 'icyStation' in scope".

- [ ] **Step 3: Implement.** The row reading may reuse the field positions of `licences(fromFCC:)` in `FCCSearch.swift` (copy what's needed: Task 5 deletes that file).

- [ ] **Step 4: Run them to see them pass.** Expected: 8 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Packages/RadioCore/Sources/RadioCore/StationLookup.swift Packages/RadioCore/Tests/RadioCoreTests/StationLookupTests.swift Packages/RadioCore/Tests/RadioCoreTests/Fixtures/fcc-kexp.txt
git commit -m "StationLookup: the call sign from a stream's name, and the FCC's licence for it"
```

### Task 4: `Radio` holds one list of stations

**Files:**
- Modify: `Packages/RadioCore/Sources/RadioCore/Radio.swift`, `NowPlaying.swift`, `Feel.swift`, `StationFile.swift` (keep `Station` only; delete `City`, `StationFile`, `StationFileError`)
- Delete: `Here.swift`, `HerePlan.swift`, `Hunt.swift`, `Sweep.swift`, `FCCSearch.swift`, `StreamSources.swift`, `PlayCount.swift`
- Delete tests: `HereTests`, `HerePlanTests`, `HuntTests`, `SweepTests`, `FCCSearchTests`, `StreamSourcesTests`, `PlayCountTests`, `BundledStationsTests`, `StationFileTests`, `Fixtures/fcc-seattle.txt` and any Fixtures file only those used
- Modify tests: `RadioTests`, `FeelTests`, `DeadTests`, `OpeningTests`, `NowPlayingTests`, `ShownNameTests` (drop `noBundledStationRepeatsItsFrequency`)

**Interfaces:**
- Consumes: `Station`.
- Produces (replacing `cities`, `cityID`, `selectCity`, `setHere*`, `setScanning`, `isScanning`, `isScanningHere`, `hereStatus`, `arrivalTarget`):
  - `public init(stations: [Station], config: DialConfig = DialConfig(), poseConfig: PoseConfig = PoseConfig(), station: String? = nil, position: Double? = nil)`: opens switched off; on the remembered `station` (call sign) when it is in the list, else at `position` if valid, else on the first station by frequency, else mid-dial.
  - `public private(set) var stations: [Station]` (by frequency), `public var hasStations: Bool`.
  - `public mutating func setStations(_ stations: [Station])`: rebuilds the tuner, keeps the needle on the same call sign when it is still there, else settles on the nearest station, else mid-dial; drops dead marks for stations that left.
  - `public mutating func tune(toStation callSign: String)`: moves the needle onto that station's mark.
  - `public struct Remembered: Equatable, Sendable { public let station: String?; public let position: Double }` (station = the locked call sign).
  - `display(playback:)` with no stations: `Display(title: "No stations yet", subtitle: "Open the radio to add one", lamp: .off, bars: 0)`; switched off with no stations: same words; between stations: title `"· · ·"`, subtitle `"Static"` (as now without HERE).
  - `nowPlaying` album: the station's `licenceCity`.
  - `Feel`: drop the band click (no bands); everything else unchanged.

- [ ] **Step 1: Rewrite the tests first**

Mechanical: `Radio(file: StationFile(generated: …, cities: [City(… stations: X)]))` → `Radio(stations: X)`. Delete assertions about bands, HERE, scanning and arrival. In `OpeningTests`, replace band/position cases with: opens on the remembered call sign; a call sign no longer in the list opens on `position`; nothing remembered opens on the first station; no stations opens mid-dial with `display.title == "No stations yet"`. Add to `RadioTests`:
- `setStationsKeepsTheNeedleOnItsStation`: tuned to KEXP; add KING; still locked on KEXP.
- `removingThePlayingStationSettlesOnANeighbour`: tuned to KEXP among three; `setStations` without KEXP → locked on a neighbour.
- `removingTheLastStationIsEmpty`: `setStations([])` → `hasStations == false`, display "No stations yet" / "Open the radio to add one".
- `tuneToStation`: `tune(toStation: "KING")` → locked on KING.
- `nowPlayingAlbumIsTheTown`.

- [ ] **Step 2: Run to see them fail to compile**

Run: `swift test --package-path Packages/RadioCore`
Expected: build errors naming `Radio(stations:)`, `setStations`, `tune(toStation:)`.

- [ ] **Step 3: Implement, and delete the HERE sources and their tests**

Remove `hereWords`, `emptySubtitle`'s HERE branch, and every `isScanningHere` guard (they become their non-HERE branch). `stepTarget(up:)` stays for the wheels.

- [ ] **Step 4: Run all RadioCore tests**

Run: `swift test --package-path Packages/RadioCore`
Expected: all pass. Note the count for the README.

- [ ] **Step 5: Commit**

```bash
git add -A Packages/RadioCore
git commit -m "Radio: one list of the person's stations; HERE and the bundled bands go"
```

### Task 5: The app keeps the list, and HERE leaves the app

**Files:**
- Create: `App/StationStore.swift`
- Delete: `App/Here/` (all four files), `App/Resources/Stations.json`, `App/BandMemory.swift`, `tools/build_stations.py`, `tools/test_build_stations.py`, `tools/corrections/`
- Modify: `App/RadioModel.swift`, `App/HingeRadioApp.swift`, `App/Audio/NowPlayingCenter.swift` (if its wiring names change), `App/Views/AboutCard.swift`, `App/Views/SideWheels.swift` (drop "Finding stations"), `App/Views/ScaleFace.swift` (`.id` on the stations, not `cityID`), `App/Views/DialView.swift` and `App/Views/FlatView.swift` (the city line: HINGE RADIO only, no town or arrow), `project.yml`

**Interfaces:**
- Consumes: `StationList` (Task 1), `Radio(stations:…)`, `setStations`, `tune(toStation:)`, `Remembered` (Task 4).
- Produces:
  - `struct StationStore { init(folder: URL = <Application Support>/HingeRadio); func load() -> StationList; func save(_ list: StationList) }`: file `stations.json`; folder created on first save; `isExcludedFromBackup` left false (the list is the person's).
  - `struct StationMemory` (replaces `BandMemory`): `UserDefaults` keys `HingeRadioStation`, `HingeRadioPosition`; `var station: String?`, `var position: Double?`, `func keep(_ remembered: Remembered)`. Old `HingeRadioBand` is removed on first launch.
  - On `RadioModel`: `init(store: StationStore = StationStore())`; `private(set) var stations: StationList`; `func add(_ station: Station) -> AddOutcome`; `func replace(_ old: Station, with new: Station)`; `func remove(callSign: String)`; `func play(callSign: String, animated: Bool)` (tunes to a preset); `func stepPreset(forward: Bool) -> Bool` (lock-screen next/previous, preset order, wraps); every change saves through the store and calls `radio.setStations(stations.dial)`. Removing the playing station stops the player.

- [ ] **Step 1: Implement**

Remove every `#if HERE` block and what it guards (RadioModel lines listed in the interface map: `hereSearch`, `playCount`, `searchOnceActive`, `hereSearchBegan`, `beginScan`, `setHere`, `setHereStations`, `arriveOnStation`, `countPlay`'s HERE part; `endScan` and `needleIsTaken` stay only if `stepStation` still needs them). `selectCity` goes. `NowPlayingCenter`'s next/previous call `stepPreset(forward:)`. `project.yml`: remove `HERE_CONDITION` and its use in `SWIFT_ACTIVE_COMPILATION_CONDITIONS`, `NSLocationWhenInUseUsageDescription`, `NSLocationDefaultAccuracyReduced`, and the whole `NSAppTransportSecurity` block. `AboutCard`: the credits in Global Constraints, no `#if`.

- [ ] **Step 2: Build**

Run: `xcodegen generate && xcodebuild -project HingeRadio.xcodeproj -scheme HingeRadio -destination 'platform=iOS Simulator,id=<sim-id>' -derivedDataPath build/DerivedData build 2>&1 | tail -5`
Expected: `** BUILD SUCCEEDED **`. Then `grep -rn "HERE\|Stations.json\|radioBrowser\|NSLocation" App project.yml` shows nothing but unrelated words (for example "here" in comments rewritten where they describe HERE).

- [ ] **Step 3: Run the app empty**

Install and launch on `<sim-id>` with `-HingeRadioMuted YES`. Expected: no location prompt; the half-open face shows the empty dial. (The preset row and the dial message come in Task 6; the band switch may show nothing yet.)

- [ ] **Step 4: Run all tests**

Run: `swift test --package-path Packages/RadioCore && python3 -m unittest discover -s tools`
Expected: all pass (the Python suite now holds only the directory's tests).

- [ ] **Step 5: Commit**

```bash
git add -A App tools project.yml
git commit -m "App: keep the person's stations; no bundled stations, no HERE, no location"
```

### Task 6: The preset row and the empty radio

**Files:**
- Create: `App/Views/PresetRow.swift`
- Delete: `App/Views/BandSwitch.swift`
- Modify: `App/Views/PlateView.swift` (the BAND row becomes the preset row, no "BAND" label), `App/Views/FlatView.swift` (both layouts), `App/Views/DialView.swift` and `App/Views/ScaleFace.swift` (empty message), `App/Views/StandbyView.swift` (nothing to change if `display` carries the words; check), `App/Views/Face.swift` (drop `BandKey`)

**Interfaces:**
- Consumes: `RadioModel.stations.presets`, `play(callSign:animated:)`, `remove(callSign:)`, `radio.lockToShow`, `radio.hasStations`.
- Produces: `struct PresetRow: View { let model: RadioModel; let em: CGFloat; let onAdd: () -> Void }`; `static func track(em:)` as `BandSwitch.track` was, so the plates keep their heights.

- [ ] **Step 1: Build `PresetRow`**

The band switch's look: a capsule slot, a notch per preset, a knob on the preset whose call sign is `lockToShow` (no knob between stations), call sign labels under each position (`Face.printed`), then a "＋" key; with no presets, one wide key reading "＋ Add a station". Positions are at least 44 pt wide; wider than the space, the row scrolls sideways (`ScrollView(.horizontal)` with `scrollPosition` keeping the knob's preset visible). Tap → `model.play(callSign:animated: !reduceMotion)` and `model.wake()` as the band switch did. Long press → a confirmation dialog "Remove KEXP" (destructive) → `model.remove(callSign:)`. Knob animation as `BandSwitch`'s. VoiceOver: a picker "Station" over the presets (selection = locked call sign), a custom action "Remove" per preset, and "Add a station" as a separate button.

- [ ] **Step 2: Put it in the plates**

PlateView and both FlatView layouts call `PresetRow(model:em:onAdd:)` where `BandSwitch` was; `onAdd` sets a `@State` that presents the Add sheet (a placeholder `Text` until Task 7).

- [ ] **Step 3: The empty dial**

When `!model.radio.hasStations`: `ScaleFace` (half-open) and the tall dial draw the scale with no dots and "No stations yet" centred on the glass; the half-open window's name and line show nothing (keep their height), the frequency is dimmed. Standby (book, outer screen) shows `display`'s "No stations yet" / "Open the radio to add one" as it already renders `display`.

- [ ] **Step 4: Check on the simulator**

Build, install, launch muted. Check and screenshot to the scratchpad: half-open empty; flat upright and on its side empty; book and shut showing the two lines. Then add three stations with a temporary DEBUG launch argument or the Task 7 sheet if it's there (do not commit a debug path that ships stations), and check: knob on the playing preset; tapping a preset tunes; long-press removes; 20 presets scroll; VoiceOver reads "Station, picker".

- [ ] **Step 5: Commit**

```bash
git add -A App
git commit -m "Preset row in place of the band switch; the empty radio"
```

### Task 7: Adding a station

**Files:**
- Create: `App/LinkChecker.swift`, `App/Views/AddStationSheet.swift`, `App/DirectoryLink.swift`
- Modify: `App/Views/PlateView.swift`, `App/Views/FlatView.swift` (present the sheet)

**Interfaces:**
- Consumes: `pastedLink`, `linkKind`, `playlistEntries`, `bitrate` (Task 2); `icyStation`, `fccCallURL`, `fccLookup`, `station(_:stream:)` (Task 3); `RadioModel.add`, `replace` (Task 5).
- Produces:
  - `actor LinkChecker { func check(_ url: URL) async -> LinkResult; func lookUp(callSign: String, stream: URL) async -> LookupResult }`
  - `enum LinkResult { case plays(stream: URL, format: String, kbps: Int?, named: NamedStation?), webPage, insecure, noAnswer, unplayable }`
  - `enum LookupResult { case found(Station), notFM, noAnswer }`
  - `enum DirectoryLink { static let url: URL }`, placeholder `https://<owner>.github.io/HingeRadio/` until the directory plan's Task 4 confirms the address.

- [ ] **Step 1: `LinkChecker`**

`URLSession` with an ephemeral configuration, User-Agent `HingeRadio/1.0`, request header `Icy-MetaData: 1`, 8 s timeout, redirects followed only to https. For a stream, read the headers and cancel the body after the first bytes. For a playlist, fetch it (at most 64 KB), take `playlistEntries`, check each in order (one level only: an entry that is itself a playlist counts as unplayable); all-http entries → `.insecure`. `named` comes from `icyStation(response "icy-name")`. `lookUp` fetches `fccCallURL` and maps `fccLookup`; `.unreadable` and network errors → `.noAnswer`.

- [ ] **Step 2: `AddStationSheet`**

States, in the radio's colours as `AboutCard` is: empty (link field, `PasteButton` for URLs and text, the note "Most stations list a link for other players on their website, often on a Listen or Streaming page."); checking (a spinner on the field); each failure message from Global Constraints under the field; plays ("● Plays · AAC, 160 kbps"); "Which station is this?" (a call sign field, upper-cased, Find button) when `named` is nil or the FCC lookup of it is `.notFM`/`.noAnswer`; the "On the dial" card ("KEXP · 90.3 MHz · Seattle", "Change station"); then Add. `Add` calls `model.add`: `.added` dismisses and tunes; `.alreadyThere` → "KEXP is already on your dial."; `.full` → "Your radio is full. Remove a station first."; `.frequencyTaken(by:)` → "KING is at 98.1. Replace it?" with Replace / Cancel → `model.replace`. At the foot: "Need help finding a station?" with the subline "A list of stations and their websites", opening `SFSafariViewController(url: DirectoryLink.url)` in a sheet.

- [ ] **Step 3: Present it**

`PresetRow`'s `onAdd` presents the sheet from PlateView and FlatView with a large detent. The sheet closes when the pose leaves flex or flat, as the About card does.

- [ ] **Step 4: Check on the simulator, every state**

Muted launch. Paste in turn and screenshot each state:
- `https://kexp.streamguys1.com/kexp160.aac` → plays, KEXP 90.3 Seattle found from its name → Add → on the dial and first preset, tuned.
- `https://knkx-live-a.edge.audiocdn.com/6284_128k` → plays, "Which station is this?" → "knkx" → KNKX 88.5 Tacoma → Add.
- `https://www.kexp.org/` → the web-page message.
- `http://stream0.wfmu.org/freeform-128k.mp3` → the insecure message.
- `https://example.invalid/stream` → "That link didn't answer…" within about 8 s.
- KEXP again → already on your dial.
- "Need help finding a station?" opens the directory address.
Unmuted once to hear one station play, then muted again.

- [ ] **Step 5: Commit**

```bash
git add -A App
git commit -m "Add a station: paste a station's own link; the FCC places it on the dial"
```

### Task 8: README, screenshots, and a check on the phone

**Files:**
- Modify: `README.md`
- Create: `docs/app-review-notes.md`
- Create: `docs/check/80-empty-flex.png`, `81-empty-flat.png`, `82-add-plays.png`, `83-add-which-station.png`, `84-add-web-page.png`, `85-presets.png`, `86-standby-empty.png`

- [ ] **Step 1: README**

Rewrite per the spec's "README and docs": the opening (the app ships empty; App Store intent replaces "not meant to be"), "The streams", "The stations" (now: the person adds them; the FCC places them), remove the HERE sections, "Building without HERE", "Stations on plain http"; describe the Add flow, the preset row, the directory (link to its section), the empty radio; update the poses descriptions that mention bands; test counts from Task 4 and Task 5's runs. Screenshots use Seattle stations only, never the owner's own town.

- [ ] **Step 2: App Review notes**

`docs/app-review-notes.md`, the text to paste into App Store Connect's review notes: the app ships with no stations or streams; how to add one (＋, paste, Add); one link to try, `https://kexp.streamguys1.com/kexp160.aac`, published by KEXP for third-party players at kexp.org/streaming-urls; what "Need help finding a station?" opens and that it lists official websites only. The link lives only in this file, never in the app.

- [ ] **Step 3: Screenshots**

From the simulator, the seven files above; check each by eye.

- [ ] **Step 4: On the phone (owner's go-ahead needed for the device)**

Build for `<device-udid>` with `DEVELOPMENT_TEAM=<TEAM_ID>`, install, launch muted. Check the empty radio, adding KEXP, the preset row in flex and flat, standby in book and shut. The phone must be unlocked.

- [ ] **Step 5: All tests**

Run: `swift test --package-path Packages/RadioCore && python3 -m unittest discover -s tools`
Expected: all pass; the counts match the README.

- [ ] **Step 6: Commit**

```bash
git add README.md docs/check/ docs/app-review-notes.md
git commit -m "docs: the radio that ships empty, and adding a station"
```
