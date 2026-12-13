# KW-101

KW-101 is a small SwiftUI app for the iPhone Duo, a folding iPhone. It is an FM radio with a dial. It ships with no stations: you paste a stream link from a station's own website, the app checks that it plays and looks the station up in the FCC's list of licensed stations, and the station lands on the dial at its real frequency and in a row of presets. A station the FCC does not list (an internet station) goes on the dial too, under the name you give it, at a free spot. The lower half of the inner screen is drawn like a 1960s pocket radio: a speaker grille, the preset row, and two thumbwheels on the right edge, one for volume and power and one for tuning. The hinge does not tune. It only tells the app how the phone is folded, and the app shows a different face for each way of folding. It is a prototype, and the owner means to ship it on the App Store. It is not on the App Store yet.

## Screenshots

<table>
  <tr>
    <td width="33%"><img src="docs/screenshots/duo-half-open.png" alt="KW-101 on an iPhone Duo held half open, playing a station named Classical at 95.5: the dial on the upper half, the speaker grille, preset row and two thumbwheels on the lower half"></td>
    <td width="33%"><img src="docs/screenshots/duo-flat.png" alt="KW-101 on an iPhone Duo laid open flat: a tall dial down the left side with Jazz, Classical and Talk marked, the station name, frequency and wheels on the right"></td>
    <td width="33%"><img src="docs/screenshots/iphone.png" alt="KW-101 on an iPhone without a hinge, showing the whole radio at once, playing a station named Jazz at 89.7"></td>
  </tr>
  <tr>
    <td>Half open on the iPhone Duo: the dial above the fold, the speaker and thumbwheels below.</td>
    <td>Laid open flat: the tall dial, with each station's name beside its dot.</td>
    <td>On an iPhone with no hinge, the whole radio at once.</td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/duo-add-station.png" alt="The Add a station sheet with a stream link checked: Plays, MP3 128 kbps, and On the dial, Classical 95.5 MHz Internet radio, above an Add button"></td>
    <td><img src="docs/screenshots/duo-about.png" alt="The About card: the KW-101 icon and version, a short description, the full dial offer at 2.99 dollars, and Built by Axaily"></td>
    <td><img src="docs/screenshots/duo-shut.png" alt="The iPhone Duo folded shut: the outer screen shows Classical, Internet radio, 95.5 MHz and the two wheels"></td>
  </tr>
  <tr>
    <td>Adding a station: paste a stream link and the sheet checks that it plays. One the FCC does not list goes on at a free spot, under the name you give it.</td>
    <td>About KW-101, opened from the Add sheet, with the full dial to buy.</td>
    <td>Folded shut, the outer screen keeps playing, with the wheels to tune and switch off.</td>
  </tr>
</table>

Taken on the simulator on 2026-12-12 from 1.0 (1), with three made-up internet stations (Jazz, Talk and Classical, all on the same public test stream), so that no broadcaster's name or call sign shows. The About card's price is pinned with the debug launch argument, since the product is not live in App Store Connect yet. The `docs/check/` captures named through this README are the working record of each change.

## A reference app

KW-101 is published as a reference for building on the iPhone Duo's hinge with SwiftUI. Places worth reading:

- **The pose from the hinge.** `App/HingeSource.swift` feeds each hinge change in; `Packages/RadioCore/Sources/RadioCore/Pose.swift` turns the angle, the lit screen and the way up into one of five poses, with the measurements behind it in `docs/pose-measurements.md`.
- **A face for each pose.** `App/RootView.swift` picks the face; `App/Views/` holds the flex radio, the standby face used in book, tent and shut, and the flat face with the tall dial. Each keeps clear of the fold and of the outer screen's camera.
- **Rules apart from views.** Everything that decides something (tuning, locking, the feel of each tick, the station list, what a pasted link is) lives in the `RadioCore` package and is tested without a simulator: `swift test --package-path Packages/RadioCore`.
- **Adding a station.** `App/Views/AddStationSheet.swift` is the sheet; `App/LinkChecker.swift` checks a link; `Packages/RadioCore/Sources/RadioCore/LinkCheck.swift` and `StationLookup.swift` hold the rules for what plays and what the FCC's answer means.
- **The design notes** in `docs/` record each decision, including what changed while it was built.

### The streams

The app ships with no station and no stream link. Every stream is one the person pastes, from the station's own website, and the app plays it straight from the station; none of them is licensed to this app, and the app keeps no copy. The station names belong to their broadcasters, and KW-101 is not affiliated with any of them. The only network calls are to the link the person pasted (and the entries of a playlist it returns), to the FCC's public list with one call sign, to Radio Browser's "Stations near me" page if the person opens it (see "Finding a station" below), and to the App Store: at every launch, to ask whether the full dial is owned and for its price, and when the person buys or restores it (see "The full dial" below). There is no server of ours, no account of our own, no sign-in of the app's own (a restore can ask for the person's Apple Account), no key, and the app sends nothing about the person anywhere. Apple handles the payment. That page can ask for a location, at the person's tap; the section below says what happens then. The text for App Review's notes, with one link to try, is in `docs/app-review-notes.md`.

### Licence

The code is under the Apache License 2.0 (`LICENSE`).


## How to run it

You need Xcode 27.2 and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`). The Xcode project file is generated, not stored.

A Mac can have more than one simulator named "iPhone Duo" (the one this was built on has three), so use the device id rather than the name. List them and pick one:

```
xcrun simctl list devices | grep Duo
```

Then, with `<id>` standing for the chosen device id:

```
xcodegen generate
xcodebuild -project KW101.xcodeproj -scheme KW101 \
  -destination 'platform=iOS Simulator,id=<id>' \
  -derivedDataPath build/DerivedData build
```

To launch it, either open `KW101.xcodeproj` in Xcode, choose that simulator and press Run, or from the command line:

```
xcrun simctl boot <id>          # skip if it is already running
xcrun simctl install <id> build/DerivedData/Build/Products/Debug-iphonesimulator/KW101.app
xcrun simctl launch <id> com.axaily.kw101
```

To build for a phone, or to archive for TestFlight, the project needs your team. It is not kept in this repository: put it in `Config/Signing.local.xcconfig`, which git ignores, as `DEVELOPMENT_TEAM = <your team ID>`. `Config/Signing.xcconfig` reads it when it is there; without it the project still builds for the simulator and runs the tests. The bundle id is `com.axaily.kw101`, the version and build number are `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in `project.yml` (the build number goes up on every upload), and `Config/ExportOptions.plist` exports an archive for App Store Connect:

```
xcodebuild archive -project KW101.xcodeproj -scheme KW101 -configuration Release \
  -destination 'generic/platform=iOS' -derivedDataPath build/DerivedData \
  -archivePath build/KW101.xcarchive
xcodebuild -exportArchive -archivePath build/KW101.xcarchive -exportPath build/export \
  -exportOptionsPlist Config/ExportOptions.plist -allowProvisioningUpdates
```

The export needs Xcode signed in to the team's Apple account (Xcode, Settings, Accounts).


## How to use it

The phone has five poses. The app works out which one from the hinge angle, which screen is lit and which way up the screen is. Each pose is written to the log as `POSE <name>` when it changes.

| Pose | How the phone is | What the app shows | Sound |
|---|---|---|---|
| Flex | Partly folded, inner screen, upright | The full radio, with the preset row and the badge's About card | Plays |
| Book | Partly folded, inner screen, on its side | Standby face: station name, the line under it, power, tuned and muting lamps, frequency, speaker grille, the KW-101 badge, and the volume and tuning wheels at the right edge | Plays |
| Tent | Partly folded, outer screen | The same standby face | Plays |
| Flat | Fully open | The tall dial, with the preset row | Plays |
| Shut | Closed | The same standby face | Plays |

"Plays" means the radio is switched on. Sound follows the power alone: no pose cuts it, and neither does leaving the app.

With the radio on, it keeps playing in the background and with the phone locked (`UIBackgroundModes` is `audio`). Control Center and alerts do not stop it. Switched off in the background, the app is suspended: the sound engine stops and the audio session is let go at once.

A phone call, Siri or an alarm pauses the radio: the power stays on, the line under the name says "Paused" with the TUNED lamp off, and the lock screen shows it paused. It comes back when the system says to resume, when the app is opened again, or with Play on the lock screen. Unplugging headphones switches the radio off, so it does not come back out loud when they are gone; as with Pause on the lock screen, the lock screen keeps its card, paused, so Play there switches the radio back on.

### The empty radio

With no stations the radio still turns on and its wheels are still there, but the dial has nothing on it. In flex the dial says "NO STATIONS YET" across its middle, in the small printed lettering of the plate's labels, on a strip of the face colour (the ticks and the needle pass behind it), the frequency is dimmed at 98.0, and under the speaker one wide key reads "＋ Add a station" (`docs/check/80-empty-flex.png`). Flat is the same with the tall dial (`81-empty-flat.png`). Book, tent and shut show the standby face with a small printed "NO STATIONS YET" where the name goes, not the big name lettering, and "Open the radio to add one" under it (`86-standby-empty.png`): standby has no way to add one, so the line sends you to the radio. With the radio on and no stations the lock screen shows the same two lines.

### Adding a station

The "＋" key (the wide "＋ Add a station" key when the row is empty, the "＋" at the start of the row after that) opens the Add sheet. It is only in flex and flat; it goes away by itself when the phone leaves the pose it was opened in. The sheet:

1. **Stream link.** Paste (or type) the link to a station's stream, which is on the station's own website, often on a Listen or Streaming page. There is no Paste button: the keyboard's and the field's own Paste do it, so the app never reads the clipboard itself. A whole link pasted into the empty field is checked at once; a typed one is checked when you leave the field or press Go. The check follows redirects and reads the type of what answers; it gives up after 8 seconds. A link must be `https` after its redirects. It plays if it is `audio/mpeg`, `audio/aac`, `audio/aacp` or an HLS stream (`application/vnd.apple.mpegurl`, `application/x-mpegurl`). A `.pls` or `.m3u` playlist (or a playlist type) is opened and its first links are tried; one that turns out to be HLS (some servers send HLS as `audio/mpegurl` or `audio/x-mpegurl`) plays as it is. The station keeps the link as pasted (for a playlist, its entry as listed), not the address its redirects end at, which can be an edge server or carry a session token; the player follows the redirects itself. When it plays, a green lamp says "Plays · AAC, 162 kbps" (the format, and the bit rate when the stream says it).
2. **The station.** Most streams name their call sign, and then the FCC's list is asked for that one call sign: the answer shows as "On the dial", for example "KEXP · 90.3 MHz · Seattle", with a "Change station" link (`docs/check/82-add-plays.png`). When the link does not say, the sheet asks "Which station is this?" and takes a call sign or a name (`83-add-which-station.png`, which shows the field before it took names); "Find" (or Return) looks it up. A call sign (K or W and two or three letters) is asked of the FCC, and a licensed FM or low-power FM station is placed at its frequency and town. Anything else, or a call sign the FCC does not list as FM, is an internet station: "Radiomast · 97.9 MHz · Internet radio", with the line "Not in the FCC's list, so it goes on the dial as an internet station, at a free spot." (A mistyped call sign shows the same way, so the line says why.)
3. **Add.** One "Add" button puts the station on the dial at its frequency and in the preset row, tunes to it, and closes the sheet.

A radio holds 3 stations free. With 3 or more and no full dial, the note under the link field ends: "Your radio holds 3 stations. Get the full dial and add more." (`docs/check/90-full-dial-note.png`). Once the link is checked and the station found, the sheet shows, where Add would be, the offer (`91-full-dial-offer.png`): "Your radio holds 3 stations. To add <station>:", then "Get the full dial · <price from the App Store>", then "Replace last station", then "The full dial holds 20 stations. One payment, no subscription." (with " Shared with your family through Family Sharing." when the store says so), then a "Restore a purchase" link. The app never brings the offer up by itself, and nothing on the radio's faces or the "＋" key changed.

"Replace last station" is free. The last station is the one at the end of the preset row, the one added most recently. It asks first, naming the station ("Replace RADIOMAST TEST with KEXP?", Replace or Cancel; `92-replace-last.png`). On Replace the new station takes that place, the sheet closes and the radio tunes to it.

The full dial can be bought here and on the About card (see "The full dial" below). Bought on this sheet: the station goes on the dial and the sheet closes, as Add does. Cancelled: nothing is said. Ask to Buy: "Waiting for approval. The dial opens up when the purchase is approved." under the paid button, which is off while it shows; the station is not added, and the purchase is taken when it arrives, with the sheet open or shut. Failed: "The purchase did not go through. Try again." The store not answering (`93-store-no-answer.png`): the paid button is off with no price, the sheet says "The App Store did not answer." with a "Try again" link, and "Replace last station" and the radio still work. A restore that finds nothing says "No purchase found for this Apple Account." under the link; one the App Store does not answer says "The App Store did not answer." in the same place, unless the phone already holds the purchase; a cancelled Apple Account prompt says nothing. Each message sits by the control it is about. VoiceOver hears "Waiting for approval…", "The purchase did not go through…", "No purchase found…", "The App Store did not answer." after Try again or a restore, and "The full dial is yours. Room for 20 stations." after a purchase or a restore that finds it. "The App Store did not answer." as the sheet opens is shown, not spoken. Once the sheet has closed it does nothing more: a purchase that lands afterwards is still the radio's, but the station is not added.

### The full dial

The one purchase in the app. It is room on the radio, not stations: a radio holds 3 stations free, and 20 with the full dial ($2.99, one payment, no subscription, shared through Family Sharing). The app does not own, host or license any stream, so nothing about a station is sold. The limit stops adding only. It never removes, hides or silences a station: a radio holding more than 3 without the full dial (after a refund, or when Family Sharing ends) keeps and plays every one, can remove, and cannot add until it is under 3. Loading the saved stations always allows 20. When Add is answered at the limit, the order is: already on the radio; a licensed station on another licensed station's frequency (the usual "Replace it?" question); then the limit. The rules are `StationList.freeLimit` (3) and `StationList.limit` (20) in `Packages/RadioCore`.

The About card has the full dial on it too, under the heading "THE FULL DIAL" (`docs/check/61-about.png` shows it on a free radio, with the price pinned, and `94-about-full-dial.png` when owned, both opened from the badge on the lower half, where the card scrolls), so it can be bought at any time, with any number of stations. Free: "This radio holds 3 stations. The full dial holds 20, for one payment." Then "Get the full dial · <price from the App Store>", the same ink button as on the Add sheet, with the same states: off with no price until the App Store answers; "The App Store did not answer." with "Try again"; "Waiting for approval…" with the button off; "The purchase did not go through. Try again."; a spinner while it buys; a cancel says nothing. " Shared with your family through Family Sharing." follows when the store says so. Then "Restore a purchase" (and, under it, "No purchase found for this Apple Account." if nothing is found, or "The App Store did not answer." if the store does not answer; a cancel says nothing). The words they share are kept in one place, `FullDial`: waiting, failed and Family Sharing are read by both; the terms ("One payment, no subscription.") only by the Add sheet. The same words are spoken to VoiceOver as on the Add sheet. Bought or restored, the entry turns into "Yours. This radio holds 20 stations." by itself. No station is added from the card, because there is none in hand, and the card has no "Replace last station". A purchase made on the card counts on the Add sheet at once: the offer there gives way to Add. The card never brings anything up by itself.

The purchase is in `App/FullDial.swift`, StoreKit 2: product `kw101.fulldial`, non-consumable, Family Sharing on. Only a verified, unrevoked transaction counts, and a family member's shared purchase counts the same. The app keeps one yes or no on the phone, the last answer, so an owner is not shown the offer before the store answers; it corrects it whenever the store answers. There is no account or sign-in of the app's own, no server and no analytics. The log says only `STORE owned`, `STORE free` or `STORE no answer` (subsystem `KW101`, category `store`). The product does not exist in App Store Connect yet (see "What has not been verified").

The sheet says plainly what went wrong, in these words:

| Words | When |
|---|---|
| That's a web page, not a stream. Look for a Listen or Streaming page on the station's website. | The link is a web page (`docs/check/84-add-web-page.png` is `https://www.kexp.org/`) |
| This stream isn't secure (http), and iOS won't play it. | The link is http after redirects |
| That link didn't answer. Check it and try again. | No answer in 8 seconds, or the server is down |
| KW-101 can't play that link. Check it and try again. | It answered, with something that is not audio the app plays |
| Type a call sign such as KEXP, or the station's name. | Find with the field empty |
| The FCC's list didn't answer. Try again. | The look-up failed |
| Your radio is full. Remove a station first. | There are 20 stations already |

At the foot of the sheet, in every state, are two notes in the muted ink, at the size of every other note on the sheet, one each side of "Need help finding a station?". The first, above the question so that it is read before the tap, is about the directory the question opens: "You can always paste a link yourself. If you would rather browse, Radio Browser is a community-run directory of stations. It is separate from KW-101, which does not run it or choose what it lists. If you let it use your location, that goes to Radio Browser, not to KW-101." The second, below the question and last on the sheet, says whose the streams are: "KW-101 does not own, host or license any stream. You are solely responsible for the links you add and for your right to play them." They are notices, not terms of use; those are still to be decided (`docs/release-checklist.md`).

There is at most one station per call sign (or name, in any case) and one per frequency. Adding a station whose frequency is already taken asks "<call sign> is at <frequency>. Replace it?"; Replace swaps it in. An internet station never asks: it has no frequency of its own, so when an FCC station comes to its spot it moves to another free one.

### Internet stations

A station the FCC does not list goes on the dial under the name typed for it (at most 30 characters). Its call sign is that name in capitals, which is what its preset and its dot on the tall dial show; the face shows the name as typed, with "Internet radio" where an FM station's town goes, and so does the lock screen ("97.9 MHz · Internet radio"). Its spot is the FM channel (an odd tenth, 88.1 to 107.9) farthest from every other station and from the ends of the band, so it lands in the middle of the widest gap: 97.9 on an empty dial. The rules are in `Packages/RadioCore/Sources/RadioCore/InternetStation.swift` and `StationList.freeFrequency`. The spot cannot be chosen by hand yet.

Under the form, "Need help finding a station?" ("Stations near you, at radio-browser.info") opens Radio Browser's "Stations near me" page (see "Finding a station" below) in an in-app browser. The address is fixed, in `App/DirectoryLink.swift`, and the app sends nothing about the person with it.

### The preset row

Under the speaker, in flex and flat, is the "＋" key, then a slot with a notch for each station, in the order they were added, each call sign printed under its notch. Each position is as wide as its label needs (an internet station's longer name gets a wider one, up to nine letters' room, and shrinks past that), so the slot is as long as its stations, so one station makes a short slot beside the "＋", not one stretched across the plate, and it grows to the right as stations are added (`docs/check/85-presets.png`: Radiomast Test and KEXP in the row, the knob on KEXP at 90.3). The knob sits on the station the needle is locked on, and on none between stations. A tap on a position tunes there: the needle glides over and lands with one lock click (or jumps, with Reduce Motion on). A long press on a position offers "Remove KEXP" (the call sign varies). Past the room there is, the positions scroll sideways and the "＋" key stays put. The stations are saved in `stations.json` in the app's Application Support folder, never the caches. Adding stops at 3 of them, or 20 with the full dial; the limit is on adding only, so a saved list of up to 20 is loaded whole whatever the purchase (after a refund, no station is taken away).

The dial shows the stations in frequency order: the tuning wheel and a tap on its halves step through them that way. The lock screen's next and previous, and the order of the row, are the order they were added.

### Flex: the radio

A name that contains the station's own frequency shows without it, because the frequency is already on the face ("94.7 WLS" shows as WLS). Other numbers stay (Hot 97, Z100).

The badge and the app icon are drawn by `tools/build_badge.py`, with no font. The badge is KW-101 printed in plain round-ended strokes, with a row of Morse under it that spells RADIO and an orange needle at the end. The icon is the same Morse row and needle on an ink ground, with a cream KW.

The About card is a sheet with a Done button. It opens two ways. A long press on the badge opens it on the lower half, clear of the fold, and VoiceOver has an "About the dial" action on the badge for the same. At the bottom of the Add sheet, under "Need help finding a station?", the row "About KW-101" ("The full dial, and who makes the radio") opens it over the Add sheet, full height (`docs/check/95-add-about-row.png`). The row is there in every state of the sheet and with any number of stations, so the full dial can be had before the radio is full. Done goes back to the Add sheet as it was: the link and the station found are kept. It is the only button for the card; nothing was added to the radio's faces.

The card has these parts, top to bottom, in the face's colours and in text styles that follow the text-size setting:

1. The title bar: "About" and Done.
2. The masthead: the app icon, "KW-101" and "Version 1.0 (1)", read from the app's bundle (the version and the build). VoiceOver reads it as "KW-101, version 1.0, build 1".
3. A headline and a description. The iPhone Duo is told apart from other phones by `RadioModel.hasHinge`, which turns true at the first hinge reading, and only the Duo sends one; the faces go by it too. On the Duo: "A pocket radio for a phone that folds." and a description of the dial above the fold and the speaker and wheels below, ending "Your stations stay on your phone." On any other phone: "A pocket radio with a real dial." and a description of the radio drawn like a 1960s pocket radio, ending "Your stations stay on your device." Both say that you add the stations from their own websites and that a licensed station lands on the dial at its real frequency. The app is still iPhone-only.
4. THE FULL DIAL, as above. It is placed high because on the Duo the card fills only the lower half of the inner screen.
5. BUILT BY AXAILY: three short paragraphs saying that KW-101 is created and maintained by Axaily, an independent software studio, and how the studio sees its software.
6. STATIONS and STREAMS: where the stations and frequencies come from (the FCC's public list of licensed stations, which gives their frequency and town) and where the streams come from (the person adds them, from each station's own website, and KW-101 plays them from the station and keeps no copy). Then "The station names belong to their broadcasters. KW-101 is not affiliated with them."
7. Link rows: Rate, Support, Privacy Policy and Terms of Use, in that order. They are built but hidden: `App/AppInfo.swift` holds the App Store ID and the three addresses, and each is empty (`nil`) for now. A row shows only when its address is set, and the group shows only when one row does. Nothing on the card opens a page yet.

The text follows the text-size setting. Opened from the badge it sits on the lower half, clear of the fold, and scrolls. Opened from Add it is full height. Either way it goes away by itself when the phone leaves flex and flat, with the Add sheet. To VoiceOver the badge reads "KW-101 radio", with an "About the dial" action.

The top half is the dial: the badge, the word RADIO printed beside it, the needle, a row of dots for the stations (dots only on the half-open dial; the fully open tall dial keeps its names and tape), then the station window, in two rows: the station name with its frequency beside it, then the line under the name with three small lamps beside it, each with its name printed beside it. Where the widest line the dial can show would not fit beside the lamps, as on an iPhone, the lamps go on a line of their own under the frequency, so the line is never cut short (see "The line under the name on an iPhone"):

- POWER is red while the radio is on and unlit when it is off.
- TUNED is green while a station plays, glows dimly green while one tunes in, and is unlit off a station.
- MUTING is amber while the volume wheel is in its mute step (the radio on, the wheel just above the on click). Its name is in dark ink while it is lit and grey otherwise. It is a light only: no lamp can be tapped.

Switched off, the space for the station name is empty: the unlit POWER lamp says it is off. The dial and the frequency dim; the grille stays as it is. Switched on, the line under the name says the same thing as the lamps in words ("Static", "Tuning in", "No signal" or the station's city, and "Paused" while a call or an alarm holds the radio). VoiceOver reads the name, the line under it, the frequency, then the lamps: "Power, on" or "Power, off", "Tuned, <station>", "Tuning in, <station>" or "Not tuned", and "Muting, on" or "Muting, off". The top half does not respond to touch, except for the long press on the badge.

The needle follows the tuning wheel on every move, near a station too, and the frequency under it changes with it. Inside a station's zone the station is locked and its name shows while the needle sits a little either side of the mark. When you let go slowly the needle eases onto the mark in about a fifth of a second, quietly (no ticks). A finger resting on the wheel stops a glide under it.

The radio opens where it was left: with the needle where it came to rest, and on the station's mark when a station is locked there. It always opens switched off; the volume is not kept. The locked station's call sign and the needle position are saved (`KW101Station` and `KW101Position` in the app's defaults) when the needle comes to rest after a release, a glide or a step and when the app goes to the background, never while it moves. A saved position that is not a number from 0 to 1 opens the dial mid-dial.

The lower half is the front of a pocket radio: a speaker grille, the preset row under it, and two ridged wheels at the right edge. Each wheel has its name printed over it and a short printed scale beside it with a dot that shows where it is turned. A wheel turns only once the finger has moved 6 pt; a touch that lifts before that is a tap.

1. Volume (the small wheel, top). Roll it up past the click and the radio comes on; keep rolling for louder; roll it down past the click and it goes off. Below 0.15 of its travel it is off. A tap on it switches the radio on (at the last volume used) or off. One wheel height of rolling covers the whole range.
2. Tuning (the tall wheel, bottom). Roll it up to go up the band, down to go down. Every 100 pt of rolling moves about a tenth of the band (the whole band is 932 pt of rolling), on every face; here that is a quarter of the band per wheel height. Near a station it settles on it, the name and its city of licence appear, and the station plays. Between stations the screen says "Static". A slow release on a station eases the needle onto its mark, and so does a slow release just short of a station where its name already shows (with the radio on, and not a station marked "No signal"); anywhere else it stays where you let go. A quick flick carries on and settles on the nearest station. A tap on the upper half of the wheel goes to the next station up, on the lower half to the next one down, counting from the locked station when there is one. On this wheel a tap must lift within 4 pt of where it began; a small nudge between that and 6 pt does nothing.
3. Presets, as above.

Each control ticks or clicks like a mechanical one, with a small sound and a matching tap you can feel, whether the radio is on or off:

- The ridges drawn on each wheel are spaced one tick apart, so each tick is a ridge going past.
- The tuning wheel gives a soft tick for each ridge it passes (every 1/160 of the band, about 0.13 MHz) and a firmer click when it settles on a station. A fast roll gives at most about 30 ticks a second, so it sounds like a ratchet.
- The volume wheel clicks where it switches on and off, and gives a very soft tick every 0.05 of its travel while on. There is no tick inside the mute step (the first step above off), which has its own knocks.
- A preset tap gives one lock click when the needle lands.
- Each wheel gives one firmer stop when it reaches the end of its travel.

Running silently (below) silences these sounds too; the taps you feel still happen.

MUTING is the mute click: the first step of the VOLUME wheel above OFF, from the on click up to a quarter of the wheel. It is twice as wide as an ordinary volume step, and on the VOLUME scale the track across it is drawn as an amber band. In the step the radio is silent: no station, no static between stations, no tuning whistle. It is a true mute, one click before off. You can still tune: the needle moves, the wheels tick, a station locks with its click, and the TUNED lamp and the station's name show where you are. The station keeps connecting, so it is heard at once when you turn up out of the step.

- Turning down into the step gives a double knock: two sharp taps at full strength about 70 ms apart (Core Haptics; two heavy impacts where Core Haptics is not available), with a double click sound. Nothing else on the radio feels like it.
- Turning up out of the step gives one heavy knock and the firm stop sound.
- There is no soft tick inside the step. Switching on or off at the step is the power click, which wins over the knock.
- The MUTING lamp is a light, like POWER and TUNED: amber while the wheel is in the step, so only with the radio on. It cannot be tapped.
- It is not remembered on its own: the radio opens switched off, and muting is wherever the wheel is.
- VoiceOver reads the volume wheel as "Off", "Muting, 20 percent" in the step, or "60 percent" above it. Its adjust steps of 10 percent reach the step on the way down.

With the radio off, the tick and static engine and the audio session rest 2 seconds after the last tick, click or touch. They wake on the next touch of a wheel or the preset row, or on power-on. The first tick after a wake can come a few milliseconds late or be lost. The player is checked every 0.1 second only while a station is wanted or playing.

### Lock screen and Control Center

While the radio is on, the lock screen and Control Center show what is playing (Now Playing):

- Title: the name of the station playing, also when it plays just short of its mark, where its name shows; "Between stations" off a station; "No signal" for a station marked so. With no stations: "No stations yet".
- Artist: the frequency and the licence city ("90.3 MHz · Seattle"), or the frequency alone between stations; with no stations, "Open the radio to add one".
- Album: the station's licence city, and empty between stations. It is marked live, and shows the app's icon as artwork.
- Playing or paused: playing whenever the radio is on and sounding, static, "Tuning in" and "No signal" included, as a radio plays static, so the button offers Pause. Paused while a call or an alarm holds the radio, so the button offers Play.
- Buttons: play, pause, next and previous. Play switches the radio on, or, if a call or alarm paused it, connects it afresh. Pause switches it off. Next and previous step to the next preset or the one before it, in the order the stations were added. There is no seek or skip.
- While the needle moves between stations, the frequency is written at most every 0.25 second.
- Switched off on the radio itself (the volume wheel, a tap on it, or VoiceOver), it is cleared. Switched off by Pause on the lock screen or in Control Center, or by headphones going, the card stays, paused, so Play on it switches the radio back on, in the background too.

With VoiceOver: "Volume" is adjustable in steps of a tenth (from off, one step up switches on at the click and lands in the mute step, "Muting, 15 percent"; a step down past the click switches off) and a double-tap switches the radio on or off; "Tuning" is adjustable to the next or previous station and reads the station name and its frequency; the preset positions read as a "Station" picker with a "Remove" action for each station, and the "＋" key as an "Add a station" button; the badge has an "About the dial" action. With Reduce Motion on, a flick or a step jumps to the station instead of gliding.

### Book, tent and shut: standby

The same face on all three. It is made to be read from across a room, with the station name and the frequency as the two biggest things on it. Under the name are the same POWER, TUNED and MUTING lamps as in flex (lights only); switched off, the name is empty, and so is the line under it. With no stations the name's place holds a small printed "NO STATIONS YET", in the lettering of the plate's labels, and the line under it reads "Open the radio to add one". The frequency is the locked station's own; between stations it is the one under the needle. It keeps one size while you tune (it is sized for five figures, so it does not jump at 100 MHz). MHz sits beside the figures on their baseline, as in flex; where the frequency's column is narrow, as in book, the figures are a little smaller to leave it room. On the outer screen the speaker grille is a band above the frequency, either way up.

At the right edge are the same two wheels as in flex, with the same names, printed scales, ticks, clicks and VoiceOver actions: volume above, tuning below. Volume is also power: roll it up past the click or tap it to switch on, roll it down past the click or tap it again to switch off. Tuning works as in flex, including a tap on its upper or lower half to step a station, and a thumb movement tunes the same amount as in flex; on a taller wheel one wheel height just covers more of the band. In book the wheels sit at the right edge of the right panel, with the frequency to their left; the station name, the frequency and the word VOLUME start on one line across the fold, and the tuning wheel is 300 pt tall. The outer screen's camera sits in one corner, and which corner depends on the way up, so there the wheels keep a thumb's width clear of it: they stay about 104 pt in from each end of the long side, where the text keeps 80 pt. You cannot add or remove a station here, or tap a preset. Put the phone in flex to do that.

Folded shut, on the outer screen, a tap on the station name goes to the next station up the dial, and past the last station round to the first. Nothing on the face shows this; it is a shortcut for whoever knows it. The needle glides there and locks with one click, as a step on the tuning wheel does (with Reduce Motion it jumps). Switched off, the name is blank and a tap there does nothing. Beside the lamps a row of small dots shows your stations in dial order, with the one playing in orange and a little larger; with one station or none there are no dots, and if the lamps and the dots do not fit on one line, the dots go under the lamps. In book and tent the name does nothing and there are no dots. The dots are not read by VoiceOver, and the tap is not offered to it; there the tuning wheel's actions step from station to station.

Closing the phone keeps the radio playing and shows the standby face on the outer screen, whichever way up it is. If the hinge is nearly shut but the inner screen is still lit, the standby face shows on the half of the inner screen above the fold (or the panel left of it on its side).

### Flat

Flat shows the tall dial: a dial that runs across the fold, with each station's call sign beside its dot (a name too long for the glass is printed smaller, and past that cut short with "…"). Upright, the dial is on the left with 88 at the bottom (`docs/check/81-empty-flat.png` is the empty one). On its side, the dial runs along the top with 88 on the left. The same side wheels sit at the edge, so you tune with the wheel, and the station's name, frequency and lamps are beside the dial, with the preset row and the Add key under them. The lamps are the same three as in flex, MUTING included; all three are lights only.

When the names need more room than the glass has, the dial is a tape. It slides under a needle held on the fold, stops at either end so the needle can reach 88 and 108, and fades at the edges where it goes on. If the names fit, the tape stands still and the needle moves. A station that is off the air is faded and struck through, as on the half-open dial. A long press on the badge opens the About card. (`docs/check/70-flat-up.png`, `71-flat-side.png` and `72-flat-side-off.png` show the tall dial, and the flat face on its side, with two sample stations.)


### Reaching each pose on the simulator

Use the Simulator's hinge controls, or the iOS Simulator tool's `set_posture` and `rotate`.

- Flex: set the hinge to open (flat), then bend it to about 110 degrees. The inner screen stays lit and upright.
- Book: from flex, turn the simulator a quarter turn. The inner screen goes wider than tall.
- Flat: set the hinge to open. The tall dial shows; turn the simulator a quarter turn to see it on its side.
- Shut: set the hinge to closed. The outer screen lights.
- Tent: set the hinge to closed first, then bend it to about 60 degrees. The outer screen stays lit.

The outer screen is only reached through closed. Closing does not silence the radio, so flex to closed to tent plays throughout (see the pocket radio pass below).

Leaving the app (for example with the Home button) does not pause the radio while it is on. Coming back does not reconnect it. With the radio off, leaving the app suspends it.

The measurements behind these rules (the shut line at 20 degrees, the flat line at 175, which screen is lit) are in `docs/pose-measurements.md`. The older measurements are in `docs/hinge-measurements.md`.

On the simulator, for about 1.3 seconds after a jump from closed, the app briefly sees the inner screen's size (that figure is from `docs/pose-measurements.md`; in the poses pass below, on the jump to 60 degrees the log had `POSE tent` at 18:32:40.418, `POSE flex` at 18:32:40.485 and `POSE tent` again at 18:32:41.807). A passing `POSE flex` and `POSE tent` can show in the log then. They cause no stop and no reconnect.

### Running silently

Launch with the argument `-KW101Muted YES` and the app plays nothing, ticks and clicks included: stations still connect, and the lamps, text, log lines and the taps you feel behave the same. In Xcode, add it under the scheme's Run, Arguments. From the command line:

```
xcrun simctl launch <id> com.axaily.kw101 -KW101Muted YES
```


### The log

Lines are in the `KW101` subsystem. Read them with:

```
xcrun simctl spawn <id> log show --last 3m --style compact --predicate 'subsystem == "KW101"'
```

- `POSE shut|tent|flex|book|flat` when the pose changes.
- `LOCK <call> <position>` or `STATIC <position>` only when the locked station changes.
- `CHECK` lines from the Add sheet's link check (what the link gave, never its query string), and the station added or removed.
- `CONNECT`, `PLAYING`, `RETRY`, `FAILED` and `STOP` from the player.
- `FEEL click on|off|lock <call>` and `FEEL stop tuning|volume` for each click and stop; `FEEL tick tuning|volume` for each tick, at the info level (add `--info` to see them).
- `ENGINE REST` and `ENGINE WAKE` when the sound engine rests with the radio off and wakes again.
- `INTERRUPTED` (or `INTERRUPTED session refused`), `RESUME recommended|not recommended` and `INTERRUPTION END` for a call, Siri or an alarm.
- `ROUTE gone` when the headphones are unplugged while the radio is on.
- `NOW PLAYING <title>` (or `cleared`) when the lock screen's title changes, and `REMOTE <command>` for a lock screen or Control Center button.
- `NETWORK back` when the network returns, and `RETRY DEAD <call>` when a station marked "No signal" is tried again.
- `WHEELS tuning <height> pt, <fraction> of the band` when the tuning wheel's height changes, at the debug level (add `--debug` to see it).


## The stations

There are none in the app. The person adds them (see "Adding a station" above), and the FCC places them. The app asks the FCC's public list of licensed stations for one call sign and takes the frequency and the licence town from the answer: only licensed FM and low-power FM stations count. Any other station goes on as an internet station, at a free spot (see "Internet stations" above). It knows no station and no stream address of its own, and it ships no station file. The earlier builds bundled 55 stations in four cities, with a way to find the stations around the phone ("HERE"); both are gone, and so are the tools that built the list and the allowance for plain `http` streams (a stream must be `https`).

Where to look for a stream, for people who cannot find one, is next.


## Finding a station

"Need help finding a station?" on the Add sheet opens `https://www.radio-browser.info/near` in an in-app browser: Radio Browser's "Stations near me" page. The page has a "Use my location" button and a radius (25, 50, 100 or 250 km), and lists the stations within it. A tap on a station's name opens its page, which has its homepage, its stream link and a "Copy stream url" button, so a person can copy a link and paste it into the Add sheet. Radio Browser is a community-run directory, not ours, and the note above the question says so, and that pasting a link yourself is always the other way. The app only opens the page, and sends nothing about the person with it (the address is fixed, with no query, in `App/DirectoryLink.swift`).

The location is between the person, Safari and Radio Browser. Nothing is asked until the person taps "Use my location". Then the in-app browser, which is Safari and not this app, asks whether the website may use the location (its prompt names "radio-browser.info" and says "precise location"). If they allow it, the page sends Radio Browser a position that it says is rounded to about 1 km and not saved. The app never sees the position, has no location permission of its own, and does not ask for one. A person who refuses is offered Radio Browser's map instead.

The page lists stations that Radio Browser's users have entered with a known location, not every licensed station, and a link copied from it still goes through the same check as any other.

## Tests

```
swift test --package-path Packages/RadioCore          # 258 tests
```

On 2026-12-05, on the add-a-station branch, the Swift suite passed 227 of 227. With the four muting tests in `MixTests` the suite was 231; the mute step's tests (where the step is, the radio muting only in it, the feel going in and coming out) bring it to 237. There is no Python suite any more: its tests were all for the directory site's builder, which is gone (see the note of that date below), and `build_stations.py` went before it. `tools/build_badge.py`, which draws the badge, has no tests. The Swift tests cover the rules apart from the views: what a pasted link is (stream, playlist, HLS sent as a playlist, web page, insecure, unplayable), what the FCC's answer means, the station list (the limit, one per call sign and frequency, the order), internet stations (the free spot, moving aside for an FCC station, "Internet radio" on the face and lock screen), the tap on the folded face's name (the next station, round the ends, nowhere with one station or none), muting (the station, the static and the whistle all silent, the mute step on the volume wheel and its feel), and the tuning, locking, feel and now-playing rules, which now run on stations the test supplies. The views, the link check's network calls and the Add sheet's flow are not unit tested; they were checked on the simulator (see below). Earlier counts, for the earlier builds, are in the dated sections below.

The suite is 258 tests; it was 243 before the full dial. The 15 new ones cover: the room for a radio with and without the full dial, Add refusing at the limit it is given, a radio over the free limit keeping every station and refusing more, loading always keeping 20, a taken frequency asked about before the limit, when the offer is due and when the note is due (not on a free radio that already holds 20), an internet station and a licensed one arriving on a licensed station's frequency at the free limit (the first needs the full dial, the second is asked about, and neither makes a fourth station), and Replace last station (taking the last place, refusing what Add refuses, and the cases with an internet station).

The app has a test target of its own, `KW101Tests` (`AppTests/`, 22 tests in three suites, Swift Testing with StoreKitTest, hosted in the app): `FullDialTests` (15), `FullDialWordsTests` (1) and `AboutTests` (6):

```
xcodegen generate
xcodebuild test -project KW101.xcodeproj -scheme KW101 \
  -destination 'platform=iOS Simulator,id=<id>' -derivedDataPath build/DerivedData
```

`AboutTests` check the card's words apart from its view: the version line, that no address means no link rows, that each address brings its row in order, the Duo's description, the other phones' description, and the studio's paragraphs. `FullDialWordsTests` checks the shared words of the full dial. `FullDialTests` buy, fail, refund, restore and approve Ask to Buy, and check that an unverified purchase does not count, that a failed ask keeps the product already held, and that a restore says found, not found, no answer or cancelled (found when the phone already holds the purchase, even with no answer), against a local store file, `StoreKit/KW101.storekit`, with no App Store account and no network. The file is in the test bundle only and never ships. The scheme carries it too, so a run from Xcode can buy against it. The app does not start its own purchase object while it is only hosting the tests. Each test clears its transactions when it ends, pass or fail. A plain `simctl launch` is not set up with the store file: it sees whatever the simulator's StoreKit holds, which after the tests is no purchase (seen on 2026-12-07: an unpinned launch logged `STORE free`). The launch arguments below fix the answer instead.

Debug builds only (not in a Release build): `-KW101FullDialPin owned` or `-KW101FullDialPin free` fixes the answer, and the store is never asked. With `free`, `-KW101FullDialPrice '$2.99'` makes the offer ready with that price and a buy that succeeds for that run only; `free` with no price is the store not answering.

```
xcrun simctl launch <id> com.axaily.kw101 -KW101Muted YES -KW101FullDialPin free -KW101FullDialPrice '$2.99'
```


The dated sections that follow, up to "What was checked in the earlier acceptance passes", are a record of past checks. They describe earlier builds that had bundled city bands (and, later, HERE). The band switch, the cities, HERE and the plain-http allowance they mention are gone. Their text is left as it was.


## Side wheels on the standby faces (2026-11-22)

The owner asked for the same side wheels in standby and the other poses. The volume and tuning wheels, their names, their printed scales and all their touch, feel and VoiceOver wiring now live in one view (`App/Views/SideWheels.swift`), used by the flex plate and by the standby face in book, tent and shut. The standby face's OFF/ON switch is gone: the volume wheel is power there too. Flat has the same wheels too, beside the tall dial.

The tuning wheel is now geared by the point rather than by its height: 1/932 of the band per point, everywhere. That number came from the flex wheel, measured at 233 pt on the inner screen (from a `WHEELS tuning` log line the app now writes when the wheel's height changes), so a quarter of the band per flex wheel height is kept exactly. The volume wheel still covers its whole travel in one wheel height (93 pt on the inner screen, 92 pt on the outer one). Measured tuning wheel heights: flex 233 pt, book 415 pt, outer screen 249 pt (678x466) and 357 pt (466x678).

Checked on the iPhone Duo simulator (iOS 27.1), muted. Every touch was scripted. What was seen:

- **Flex** (`docs/check/40-pocket-flex.png`, retaken on WCPY in Chicago as before): compared pixel by pixel with the old one, the only differences were inside the tuning wheel's rim (the ridges sit at a slightly different phase). Everything else was the same.
- **Book** (`45-book-wheels.png`): a slow roll up the tuning wheel logged `LOCK WFMT 0.624` then `LOCK WPNA-FM 0.710`, in that order. Rolling the volume wheel down past the click logged `FEEL click off` and `STOP`; rolling it up logged `FEEL click on`, `CONNECT WKSC-FM` and `PLAYING WKSC-FM`. The screenshot shows the name ("103.5 / KISS FM", on two lines) and lamps on the left panel and the frequency and wheels on the right, nothing near the fold, the name and frequency at about the same size. It read 103.3 while the name said "103.5 KISS FM": the roll ended inside that station's tuning-in zone but not on its mark, so nothing was locked and the needle did not ease onto the mark (that is how flex behaves too).
- **Shut** (`47-closed-wheels.png`, 678x466): closing from flex while playing logged `POSE flex`, `POSE tent`, `POSE shut` and no `STOP`. A roll down the tuning wheel logged `LOCK WPNA-FM 0.742`, `CONNECT WPNA-FM` and `PLAYING WPNA-FM`. A tap on the volume wheel logged `FEEL click off` and `STOP`. The camera dot was top left, about 14 pt clear of the station name; the wheels ran from the top margin to the bottom margin, their right edge 81 pt in from the screen edge.
- **Tent** (`46-tent-wheels.png`, 678x466): after switching on in shut and bending to 60 degrees, the log had `POSE tent`, `POSE flex` and `POSE tent` within 1.4 s (the known flash) and no `STOP`. This time the camera dot was bottom right, about 15 pt clear of the tuning wheel. The first roll down ended between stations (`STATIC 0.692`), and 6 s later the player logged `STOP`, which is what it does after a few seconds on static, not the pose. A longer roll logged `LOCK WFMT 0.649`, `CONNECT WFMT` and `PLAYING WFMT`. Three taps on the lower half stepped down through WCHI-FM, WLS-FM and WCPY. A tap on the volume wheel logged `FEEL click off` and `STOP`.
- **The other outer size** (`48-tent-wheels-upright.png`, 466x678): it came up on the third turn on the outer screen. The camera dot was top right; the VOLUME name starts 82 pt from the top, below it. A tap on the tuning wheel's upper half logged `LOCK WFMT 0.621` and a tap on the volume wheel `STOP`.
- **Same gearing**: from WCPY (92.7, needle on the mark), the same scripted 100 pt roll up, held, read 95.3 during the hold in flex and in tent, and logged the same lines in both (`STATIC 0.501`, `LOCK WLS-FM 0.517`, `LOCK WCHI-FM 0.565`). The dial is not even in MHz, so the same roll elsewhere on the band moves the readout by a different number of MHz, the same on every face.

### Review fixes to that pass (2026-11-22)

A review found that the standby readout had been changed to follow the needle, that the book face's two panels no longer lined up, that on the 678x466 outer screen the camera sat about 15 pt beside a wheel end where a rolling thumb would cover it, and that a slow release just short of a station left the needle beside it. Fixed and checked on the iPhone Duo simulator (iOS 27.1), muted:

- **Readout**: the standby face again shows the locked station's own frequency (the flex dial still follows the needle). In book, at rest on WLS-FM, it read 94.7 (`45-book-wheels.png`).
- **Book**: the name's, the frequency's and VOLUME's cap tops now share one line, measured at 100.0, 100.3 and 101.0 pt in `45-book-wheels.png`; the wheels are centred top to bottom (tuning wheel 300 pt, foot at about 568 pt) and the lamps follow the name.
- **Outer screen**: in shut (678x466, camera bottom right) the tuning wheel's rim ended at 573.7 pt and the dot began at 612 pt, 38 pt apart (`47-closed-wheels.png`). In tent the camera came up top left, beside the name, 14 pt clear as before (`46-tent-wheels.png`); a roll there logged `LOCK WCHI-FM 0.567`, `CONNECT WCHI-FM`, `PLAYING WCHI-FM` and no `STOP`. Upright (466x678, `48-tent-wheels-upright.png`) the dot ended at 66 pt and the volume wheel began at 125 pt, 59 pt below it; the tuning wheel ended 104 pt from the bottom. A tap on the volume wheel there logged `FEEL click off`, `STOP`.
- **Slow release short of a station**: in flex, from WCPY's mark a scripted 37 pt roll up, held 4 s, then lifted. During the hold the log had `STATIC 0.495` and `CONNECT WLS-FM` and no `LOCK`; a capture then showed "94.7 WLS", "Chicago", 93.9 and the needle left of the mark. After the lift: `FEEL click lock WLS-FM` and `LOCK WLS-FM 0.511`, and the needle rested on the mark at 94.7.
- **Flex**: a new capture of the same WCPY face was pixel for pixel the same as `40-pocket-flex.png` from the first pass, so that file was kept.

## Wheel touch fix (2026-11-22)

A review found that one touch on a wheel could both turn it and count as a tap: near the click, a tap with a few points of jitter switched the radio on and straight back off. Now a wheel turns only after the touch passes 6 pt, measured from that point, and a touch that never got that far is the only kind that can be a tap. Checked on the iPhone Duo simulator (iOS 27.1), muted, in flex:

- With the volume wheel rolled to just under the click (still "Off", no log line), a touch that moved 3.5 pt up and lifted logged `CONNECT KING-FM` (19:37:10.314) and `PLAYING KING-FM` (19:37:11.580), and no `STOP` after it.
- A plain tap then logged `STOP` (19:37:26.282).
- A roll up logged `CONNECT KING-FM` (19:37:26.768) and `PLAYING` (19:37:28.021); a roll down past the click logged `STOP` (19:37:38.026). The roll up did not switch the radio off again on release.
- On the tuning wheel a 4 pt nudge logged nothing (no `LOCK`, no `STATIC`); a tap on its upper half logged `STATIC 0.558` and `LOCK KZOK-FM 0.699` (19:37:55), one station up.
- The wheel names now sit over their wheels, the black edge stripe is gone, and the space across the fold is smaller (about 66 pt from the TUNED row to the grille, none of it within 14 pt of the fold). `docs/check/40-pocket-flex.png` and `21-flex.png` were retaken.

## Smooth needle, ticks and lamps (2026-11-22)

After trying the face on a real phone the owner asked for smooth tuning on every move, ticks and clicks with haptics, and red and green lamps in place of the off words. Checked on the iPhone Duo simulator (iOS 27.1), muted, in flex unless a step says otherwise. Every touch was scripted. What was seen:

- **Off at launch** (`docs/check/43-lamps-off.png`): no words where the station name goes, both lamps pale and unlit with a thin ring, the dial and frequency dimmed. No `FEEL` line at launch.
- **Volume wheel tapped**: `FEEL click on` (19:50:07.866), `CONNECT KING-FM`, `PLAYING KING-FM` (19:50:09.291). The screenshot (`44-lamps-playing.png`) shows POWER red and TUNED green, each a small lit dome with a pinpoint highlight and a faint glow, labels level with the lamps.
- **Slow roll through a station**: up out of KING-FM's zone and back into it, then held. Log: `STATIC 0.540`, `FEEL click lock KING-FM` and `LOCK KING-FM 0.532` (19:51:28.597), ticks between. A capture taken during the hold showed the needle to the right of the KING-FM mark, the readout at 98.5 and "Classical KING FM" showing. After the lift (19:51:34.99) two ticks were logged as the needle eased back, and a screenshot showed the needle on the mark and 98.1.
- **Slow roll down through three stations** (about 220 pt over 4.4 s): `LOCK KIRO-FM 0.475`, `LOCK KUOW-FM 0.375`, `LOCK KJR-FM 0.319`, in that order, each with one `FEEL click lock`, then `PLAYING KJR-FM`. Two captures taken during the drag 1 s apart showed the needle at 96.0 ("Static") and then at 94.9 on KUOW ("Tuning in", TUNED dimly green). No crash.
- **Volume wheel rolled up and down**: soft `FEEL tick volume` lines on the way up and down, `FEEL click off` and `STOP` (19:52:55.774), then `FEEL stop volume` at the bottom. Rolled up again: `FEEL click on`, `CONNECT KJR-FM`, `PLAYING KJR-FM` (19:52:58.227).
- **Band switch to CHI**: `STOP`, `FEEL click band`, `LOCK WMBI-FM`, `CONNECT`, `PLAYING`. One click only, no lock click on top of it. `40-pocket-flex.png` and `21-flex.png` were retaken here.
- **Closed while playing** (`41-pocket-closed.png`): `POSE tent`, `POSE shut`, no `STOP`. The standby face showed "WMBI", "Chicago", both lamps lit, "90.1", the switch at ON. A tap on the switch: `FEEL click off`, `STOP`; the face then showed no name and no line, both lamps unlit.
- **Book** (`42-pocket-book.png`, `22-book.png`): both lamps lit under "Chicago" on the left panel, clear of the fold.
- **Flick** with the radio off, after a fresh launch: ticks about 33 to 58 ms apart, `STATIC 0.554`, `FEEL click lock KZOK-FM`, `LOCK KZOK-FM 0.700`, then one more tick 100 ms later; no `CONNECT` (sound follows power alone). A flick in an earlier build of this pass passed five Chicago stations with one lock click each.

### Review fixes to that pass (2026-11-22)

A review found the needle could rest beside a locked station (at launch and after a band change), that a tap or VoiceOver step from there landed on the same station, that the audio session stayed in playback after switching off, and that the click and tick rules had no tests. The rules (which feel a change gives, where a step goes) now live in RadioCore with tests. Checked again on the iPhone Duo simulator (iOS 27.1), muted, in flex:

- **Launch**: `SESSION ambient` and no feel line. Switched on: `SESSION playback` (20:06:15.290), `FEEL click on` 8 ms later, `CONNECT KING-FM`, `PLAYING KING-FM`. The needle sat on KING-FM's mark and the readout said 98.1 (`44-lamps-playing.png` retaken).
- **Off and on again**: `FEEL click off`, `STOP` (20:06:32.680), `SESSION ambient` 167 ms later; on: `SESSION playback`, `FEEL click on`, `CONNECT`, `PLAYING`. No error line from the app. The system logged a notice that a synchronous session call on the main thread can risk a hang.
- **One tap on the tuning wheel's upper half** from there: `STATIC 0.564`, `FEEL click lock KZOK-FM`, `LOCK KZOK-FM 0.698`: the next station, not KING-FM again.
- **Band change with a station under the needle**: on Seattle's KIRO-FM, a tap on CHI logged `FEEL click band` and `LOCK WCPY 0.458`, and no tick; the screenshot then showed the needle on WCPY's mark and 92.7 (`40-pocket-flex.png`, `21-flex.png` retaken). To NYC from KZOK-FM nothing locked (WHTZ is just outside its zone), and the needle stayed put.
- **Slow roll into WLS-FM and lift**: `FEEL click lock WLS-FM`, `LOCK WLS-FM 0.507`; ticks only while the finger moved, none after the lift; the needle then rested on the mark at 94.7. Ticks came about one per drawn ridge.
- **Volume**: up to the top: soft ticks then `FEEL stop volume` (20:09:09.529); down past the click: `FEEL click off`, `STOP`, `FEEL stop volume`, `SESSION ambient`.
- **Closed while playing** (`41-pocket-closed.png`): `POSE tent`, `POSE shut`, no `STOP`; both lamps lit, "94.7 WLS", and the readout 94.7.

## Pocket radio pass (2026-11-22)

This pass ran on the build committed with this section, on the iPhone Duo simulator (iOS 27.1), muted, in flex (open, then 110 degrees, upright) unless a step says otherwise. Every touch was a scripted tap or drag. What was seen in the log and on screen:

- **Volume wheel rolled up** from off: `CONNECT KING-FM` (19:23:28.240), then `ITEM FAILED`, `RETRY`, `CONNECT KING-FM` and `PLAYING KING-FM` (19:23:34.214). The volume dot turned orange above the click. **Rolled down past the click**: `STOP` (19:23:41.021).
- **Volume wheel tapped**: on (`CONNECT KING-FM` 19:23:41.741, `PLAYING` 19:23:45.907), tapped again: `STOP` (19:23:52.265). A third tap switched it on again for the next steps.
- **Tuning wheel, Seattle**: a slow roll up logged `STATIC 0.541` then `LOCK KZOK-FM 0.696`; a slow roll down `STATIC 0.683` then `LOCK KING-FM 0.529`; a fast upward roll released mid-flick logged `STATIC 0.545`, `LOCK KZOK-FM 0.696` and `PLAYING KZOK-FM`, so it settled on a station.
- **Tuning wheel, Chicago** (the most crowded dial): slow roll down `LOCK WFMT 0.652`, `LOCK WCHI-FM 0.590`, `LOCK WLS-FM 0.529` (falling); slow roll up `LOCK WLS-FM 0.513`, `LOCK WCHI-FM 0.575`, `LOCK WFMT 0.621` (rising), released on `STATIC 0.668`. A tap on the lower half of the wheel then logged `LOCK WFMT 0.656` and `PLAYING WFMT`.
- **Band switch**: a tap on NYC logged `STOP`, `STATIC 0.714`, `CONNECT WHTZ` and `PLAYING WHTZ`, and the header read NEW YORK with the knob under NYC. Taps on LA, SEA and CHI in quick turn logged `STOP`, then `LOCK KIIS-FM`, `LOCK KZOK-FM` and `LOCK WPNA-FM` within 0.4 s, then `PLAYING WPNA-FM`; the header read CHICAGO with CHI in ink. The LA and SEA faces were not screenshotted.
- **Closed while playing** (WFMT): the log showed `POSE shut` (19:25:31.780) and no `STOP` or `CONNECT`. The outer screen (678x466) showed the standby face: "WFMT", "Chicago", "98.7", "MHz", the lit lamp and the switch at ON. Bent to 60 degrees: `POSE flex` then `POSE tent` 1.3 s later (the known flicker), still no `STOP` or `CONNECT`. Back to closed and a tap on the switch: `STOP` (19:26:17.571), and the face read "Off", "Switch on to listen". Turned a quarter turn the outer screen went 466x678 and showed the same face upright, clear of the camera.
- **Book**: on its side the standby face sat either side of the fold; a tap on its switch logged `CONNECT WFMT` and `PLAYING WFMT`. From there through flex, tent, shut, tent, flex and flat (19:27:09 to 19:27:21) there was no `STOP` and no `CONNECT`.
- **Nearly shut on the inner screen**: a jump to 15 degrees lit the outer screen, so the inner-screen standby layout was not seen.
- Screenshots: `docs/check/40-pocket-flex.png` (Chicago, WFMT playing), `41-pocket-closed.png`, `42-pocket-book.png`; `21-flex.png`, `22-book.png`, `24-shut.png` and `25-tent.png` were replaced with this build's faces. In each, nothing sat within 14 pt of the fold and no label was clipped.

## Poses pass (2026-11-22, commit 8987edd)

This pass ran on the final build (commit `8987edd`) on the iPhone Duo simulator (iOS 27.1), muted, reading the log after each step. What was seen:

- **Flex, one station in each city.** The drag was scripted, with about 150 ms between touch samples and a pause before lifting. Each city locked and played:
  - Seattle: `LOCK KZOK-FM`, `CONNECT KZOK-FM`, `PLAYING KZOK-FM` (1.1 s after connect).
  - New York: `LOCK WQXR-FM`, `CONNECT`, `PLAYING` (2.3 s).
  - Chicago: `LOCK WFMT` (after `LOCK WKSC-FM` and `LOCK WPNA-FM` on the way past), `CONNECT`, `PLAYING` (2.8 s).
  - Los Angeles: `LOCK KROQ-FM` (after `LOCK KIIS-FM`, `LOCK KOST` and `LOCK KPWR` on the way), `CONNECT`, `PLAYING` (5.8 s).
  - Passing stations logged a `LOCK` each and no `CONNECT` for them. Pressing the city key also gave a `STOP`, then a new `LOCK`, `CONNECT` and `PLAYING` for the station under the needle (WHTZ in New York, WSRB in Chicago).
- **Flex to book and back.** Turning the simulator logged `POSE book`, then turning back `POSE flex`. No `STOP` and no `CONNECT` between them. In a screenshot the book screen showed "KROQ", "Pasadena", "106.7", "MHz", the green lamp and the power button.
- **Flat and back.** Hinge to open logged `POSE flat`, then 110 degrees logged `POSE flex`. No `STOP` and no `CONNECT` between. In a screenshot the flat screen showed the app's name, "Fold me" and "Sit the phone half open to use the radio."
- **Shut and reopen.** Hinge to closed logged `STOP` and `POSE shut` (with a passing `POSE tent` just before, as the hinge swept down). A screenshot of the outer screen showed the app's name, "Closed" and "Open the phone to listen again." From closed, the hinge at 60 degrees logged `CONNECT KROQ-FM` and, 2.7 s later, `PLAYING KROQ-FM`. Passing `POSE flex` and `POSE tent` lines showed in between and caused no extra `STOP` or `CONNECT`.
- **Tent.** After that 60 degree jump the log settled on `POSE tent` and a screenshot showed the standby face on the outer screen ("KROQ", "Pasadena", "106.7 MHz", green lamp, power button). Moving from flex to tent without a break could not be checked: the outer screen is only reached through closed, which stops the radio.
- **Leaving the app.** Pressing HOME logged `STOP` at 18:33:09.9, about a second or less after the press (the press itself is not in the log). Launching the app again logged `CONNECT KROQ-FM`, then `PLAYING KROQ-FM` 1.9 s later. A passing `POSE tent`, `POSE flex` also appeared after HOME, with no extra `STOP` or `CONNECT`.
- **No hinge.** Run on the iPhone 17 simulator on iOS 27.2, muted. (A first try on an iPhone 17 on iOS 26.2 could not install the app, which needs iOS 27.1.) Upright, the app showed the full radio: dial on top, then the city keys, readout and power button, then the tape. The log showed no `POSE` line at launch. After switching on and a slow drag on the tape, it logged `STATIC`, `LOCK KZOK-FM`, `CONNECT KZOK-FM` and, 2.1 s later, `PLAYING KZOK-FM`. Turned on its side it logged `POSE book` and showed the standby face ("102.5 KZOK", "Seattle", "102.5 MHz", green lamp, power button). Turned back it logged `POSE flex`. No `STOP` and no `CONNECT` in between. On the sideways face the Dynamic Island covered the left edge of the station name (the "1" of "102.5" and the start of "Seattle"). In the upright screenshot it covered the middle of the title row (part of the printed name and "TTLE" showed). Neither was fixed.

Two things seen that were not expected, and not fixed here:

- When the radio was first switched on, it played the station already under the needle (`CONNECT KING-FM`) without a `LOCK` line for it. `LOCK` is logged only when the locked station changes.
- At launch the log had `POSE flat` at 18:29:54.143, then `POSE flex` at 18:30:04.120, when the hinge was set to 110.

Screenshots of the earlier poses are in `docs/check/` (`21` to `30`). No screenshots were retaken in this pass.

## Final acceptance pass (2026-11-22, commit 646a949)

This section describes the earlier build, where the hinge tuned the dial. That build is gone.

This pass played every station on the final build (commit `646a949`), on the iPhone Duo simulator (iOS 27.1), muted. For each station the hinge was moved onto its mark until the log said `LOCK`, then the log was read for up to 16 seconds for `PLAYING` or `FAILED`.

| City | Stations on the dial | Played | Failed |
|---|---|---|---|
| Seattle | 10 | 10 | 0 |
| New York | 15 | 15 | 0 |
| Chicago | 16 | 16 | 0 |
| Los Angeles | 14 | 14 | 0 |
| Total | 55 | 55 | 0 |

No station logged `FAILED`, and none gave no result, so no station needed a second try after a relaunch. Stations reached `PLAYING` between 0.8 and 8.1 seconds after `CONNECT` (the slowest was WHPK in Chicago, 8.1 seconds; the next slowest were WONC at 6.9 and WRSU-FM at 5.0).

One station needed a `RETRY`: KING-FM (Seattle). On the first connect of the pass, the log showed `ITEM FAILED KING-FM: unknown error`, then `RETRY KING-FM`, a second `CONNECT`, and `PLAYING` 5.4 seconds after the first `CONNECT`. When KING-FM was tuned again later in the pass it reached `PLAYING` 1.2 seconds after `CONNECT` with no `RETRY`. No other station logged `RETRY`.

## What was checked in the earlier acceptance passes (earlier builds, 2026-11-22)

This section describes the earlier build, where the hinge tuned the dial. Its hinge-tuning, debug slider and "closed below 45 degrees" behaviour are gone.

This section describes the two earlier runs, on builds before the final one. Run on the iPhone Duo simulator (iOS 27.1), muted. For every station the hinge was moved onto its mark until the log said `LOCK`, then the log was read for up to 14 seconds for `PLAYING` or `FAILED`. A station that failed was tried a second time after relaunching the app (the app does not retry a station it has marked "No signal" in the same session).

| City | Stations on the dial now | Played in the first pass (original build) | Played in the re-run (after the https and by-name fix) | Total played |
|---|---|---|---|---|
| Seattle | 10 | 8 | 2 (KUPS, KBCS) | 10 |
| New York | 15 | 11 | 4 (WNYC-FM, WBAI, WHTZ, WQXR-FM) | 15 |
| Chicago | 16 | 12 | 4 (WCRX, WMXM, WONC, WDCB) | 16 |
| Los Angeles | 14 | 10 | 4 (KXLU, KPFK, KYSR, KROQ-FM) | 14 |
| Total | 55 | 41 | 14 | 55 |

The first pass found 15 stations blocked because their stream addresses were plain `http://`. They were fixed the same day: eight were moved to the `https://` form of the same address (through the corrections files) and seven are allowed by host name (see "Stations on plain http"). All 15 were then run again from a fresh launch: 14 reached `PLAYING`. The fifteenth, WHCR-FM (New York 90.3), failed on both tries over https with "The operation could not be completed", and was left out of the station list on 2026-11-22; plain http is blocked by the app. The other 41 stations played in the first pass and their addresses did not change. KING-FM failed its first connect in the first pass (`unknown error`) and played on its next two tries.

Played stations reached `PLAYING` between 0.6 and 8.1 seconds after `CONNECT`.

Also seen, in every city: moving the hinge into a gap between stations logs `STATIC` and no `CONNECT`; tapping a city key changes the city name and redraws the needle and marks; closing the phone logs `STOP`; switching the radio off logs `STOP`.

One short unmuted run was also done: it logged `CONNECT`, `PLAYING` and `STOP`, and nobody listened to it.

Two paths that had never been seen working were checked:

- A station that does not answer: with one Seattle station's address pointed at nothing (a temporary change, undone), the log showed `CONNECT` then `FAILED` within about a tenth of a second, the screen said "No signal", the station's mark was struck through, and the next station tuned still reached `PLAYING`.
- A phone with no hinge: on the standard iPhone 17 simulator (iOS 27.2) the app launches, and dragging a finger along the dial moves the needle and logs `LOCK` and `STATIC` lines with changing angles.

Screenshots are in `docs/check/`: `10` to `13` were retaken on the final build (commit `646a949`) and each shows one station playing in a city, with the green lamp and the city of licence under the station name, and no mark struck through: `10-sea-playing.png` shows "102.5 KZOK" with "Seattle" under it, `11-nyc-playing.png` "Lite FM" with "New York" (106.7 MHz), `12-chi-playing.png` "WGCI" with "Chicago" (107.5 MHz), and `13-la-playing.png` "KROQ" with "Pasadena" (106.7 MHz); `14-closed.png` the closed screen, `15-flat.png` the phone flat, `16-no-signal.png` the no-answer case and `17-no-hinge-drag.png` the iPhone 17 drag.


## Add a station pass (2026-12-05)

Checked on the iPhone Duo simulator (iOS 27.1), muted, on commit `cc29409` with Seattle stations only (KEXP and KNKX). Screenshots are in `docs/check/`:

- `80-empty-flex.png`: the empty radio in flex: "No stations yet" on the dial, 98.0 dimmed, one wide "＋ Add a station" key under the speaker.
- `81-empty-flat.png`: the same in flat, upright, with the tall dial.
- `82-add-plays.png`: the Add sheet with KEXP's own link pasted: "Plays · AAC, 162 kbps", and "On the dial: KEXP · 90.3 MHz · Seattle" with "Change station" and the Add button.
- `83-add-which-station.png`: a KNKX link ("Plays · MP3, 128 kbps") that does not name its station, so the sheet asks "Which station is this?" with a call sign field and Find.
- `84-add-web-page.png`: `https://www.kexp.org/` pasted: the web-page message, in red.
- `85-presets.png`: flex with KEXP and KNKX in the preset row, the knob on KNKX, the needle at 88.5.
- `86-standby-empty.png`: book, the standby face with "No stations yet" and "Open the radio to add one". (These four show the first empty design, with the big "No stations yet"; the later pass below made it small.)

What was seen working, in flex unless noted:

- The empty face. Pasting KEXP's link gave "Plays · AAC, 162 kbps" and the FCC's "KEXP · 90.3 MHz · Seattle"; Add put 90.3 on the dial and KEXP in the row.
- KNKX's link answered "Plays · MP3, 128 kbps"; "Which station is this?", then typing KNKX and Find gave "KNKX · 88.5 MHz · Tacoma"; Add put 88.5 on the dial and KNKX in the row after KEXP (the order added), with the knob on KNKX and one lock click. The first try of KNKX's link said "can't play"; the same link answered fine on the second, and a check from the Mac gave an audio answer, so it looks like a one-off answer from the server (see "Known rough edges").
- A tap on a preset (KEXP) glided the needle and gave one lock click. A long press on KNKX offered "Remove KNKX", and Remove took it off the row and out of the saved file.
- Flat, upright: the tall dial, the row and the "＋" key; flat on its side: the wide dial, the call sign, the row. With the keyboard up in flex, the Add sheet stayed open (the phone no longer reads the keyboard as a fold).
- "Need help finding a station?" opened an in-app browser. The directory's address did not answer yet (404), because the site was not yet published.
- Book standby and shut standby on the outer screen.
- With the volume on, KEXP connected and played from the pasted link (`CONNECT KEXP`, `PLAYING KEXP`), and switching off logged `STOP`.
- After removing every station the radio was empty again, and the standby face said "No stations yet".

A bug found in this pass and fixed: with the keyboard up in flex, the sheet closed itself, because the keyboard shrank the window and the app read that as a change of pose. The root view now ignores the keyboard.


## Owner's changes after the first phone install (2026-12-05)

After trying the build on the phone, the owner asked for three changes. All three were seen on the simulator (the iPhone Duo simulator), not yet on the phone.

- "Need help finding a station?" now opens Radio Browser's stations by state (`https://www.radio-browser.info/states`) instead of our directory site. The in-app browser showed its "Radio stations by state" page.
- The preset row starts with the "＋" key, and the slot is only as long as its stations. With one station the row is "＋" and a short slot with that station; with two, a slot twice as long. Remove and add still work.
- "No stations yet" is small now: on the empty dial (flex and flat) it is a small label in the plate's printed lettering on a strip of the face colour, and on the standby faces it is a small printed label where the name goes, with "Open the radio to add one" under it.

Screenshots 80, 81, 85 and 86 in `docs/check/` were retaken on 2026-12-06 with the new badge.

Then two more, also seen on the simulator only:

- The Paste button is gone; the link field runs the full width. A link pasted into the empty field is checked at once.
- Internet stations. `https://www.radiomast.io/reference-streams.m3u` (a test stream, "Plays · MP3, 128 kbps") with the name "Radiomast" went on the dial at 97.9 as "Radiomast · Internet radio", and played with TUNED lit. "Radiomast Test" then KEXP gave a row of RADIOMAST TEST and KEXP, each its own width; in flat the tall dial printed "RADIOMAST…" beside its dot. Screenshot 83 still shows the field as "Call sign".

The earlier directory site is gone: `site/`, its builder `tools/build_directory.py` with its tests and corrections file, and the GitHub Pages workflow that published it. The app had stopped linking to it when "Need help finding a station?" moved to Radio Browser. It was never published: GitHub Pages was not turned on for the repository, and the one run of the workflow, on the push of this branch to `main`, failed at its first Pages step.

Then a quick way to change station with the phone shut:

- First built as a sideways swipe on the standby face, with dots beside the lamps. The owner asked instead for a tap on the station name, folded shut only: a simple hidden gesture. The swipe is gone; the dots stay, on the folded face only. Seen on the simulator with KEXP 90.3 and Radiomast Test 97.9. On the outer screen (678x466), switched off, a tap on the blank name did nothing. Switched on, a tap on "Radiomast Test" went round to KEXP (the first dot orange) and a tap on "KEXP" went to Radiomast Test (the second dot orange); a sideways swipe did nothing. In book a tap on the name did nothing, and there were no dots. Not yet tried by hand on the phone.

Then a way to quiet the static while searching:

- The owner asked for it, and a MUTING lamp was added after POWER and TUNED on every face. Seen on the simulator with KEXP 90.3 and Radiomast Test 97.9. The three lamps fit on one line in flex, flat, book and on the outer screen (678x466). There the row is drawn a little smaller, and the station name stays clear of the camera. In flex the readout became two rows: the name beside the frequency, then the line under the name beside the lamps. This keeps a long name such as "Radiomast Test" from being cut short. With the radio off, a tap on MUTING turned its name to dark ink and left the lamp dark. Switched on, the lamp was amber, also while a station was "Tuning in". After a relaunch it was still on. In book a tap switched it off and on. The tap on the folded name still changes station. The silence itself cannot be heard through the simulator tool, and VoiceOver's reading order (name, line under it, frequency, lamps) was read from the code, not heard. Neither has been tried on the phone yet.

- 2026-12-05, later: the owner found one tappable lamp among three confusing, so the tappable MUTING lamp was replaced by the mute click, the first step of the volume wheel above OFF. The lamp is now a light only, with an amber band on the VOLUME scale and a double knock going in and one heavy knock coming out. The lamp's setting is no longer remembered. The note above is kept as it was seen then.
- 2026-12-05, on the phone: in the mute step a station still played, quietly, and the owner found that did not feel like muting. They asked for it to mute all the time, for consistency, so the step now silences the station as well as the static and the whistle. The station keeps connecting, so it is heard at once on the way out of the step. The knocks have not been felt on the phone yet.

## Phones with no hinge: clear of the Dynamic Island (2026-12-06)

The owner put the app on an iPhone 17 Pro and asked for the Dynamic Island overlap to be fixed. The faces sit in a view that ignores the safe area, and inside such a view a `GeometryReader` reads the safe area as zero, so no face knew where the Island or the home indicator was. `RootView` now reads the safe area from an outer reader that keeps to it, and hands it to the faces (`faceInsets` in `App/Views/Face.swift`). Only a phone with no hinge gets it. A phone with no hinge never sends a hinge reading, so the faces keep to the safe area until a hinge reading arrives; on the iPhone Duo one does, and the faces keep zero insets, as they were laid out and checked on the phone. On the Duo's inner screen the window reports 82 pt at the top and 34 at the bottom; the faces did not use them before and do not now.

Checked on an iPhone 17 Pro simulator (iOS 27.2), muted, with no stations. Upright, the badge and the printed name sit below the Island, and the "＋ Add a station" key and the tuning wheel end above the home indicator. On its side, with the Island on the left, the station line and the lamps start clear of it; turned the other way, the wheels stay clear of it. On the iPhone Duo simulator the flex face is where it was, and a recording of the launch shows the badge at the same height from the first frame drawn, with no jump. Not yet seen on a real iPhone.


## A new name: KW-101 (2026-12-06)

The app's first name clashed with the trademark of a well-known app, so it has a new one. The owner chose KW-101. What changed:

- The name, in the app and in these documents: the home screen shows "KW-101", and the Add sheet's message says "KW-101 can't play that link."
- The badge and the app icon. The badge prints KW-101 in plain strokes, with a Morse row under it that spells RADIO and an orange needle; the icon is a cream KW on ink with the same row and needle. Both are drawn by `tools/build_badge.py`, with no font, so the font and its licence file are gone.
- The word RADIO is printed on the face beside the badge, where the old name used to be.
- The project and the bundle id: `KW101.xcodeproj`, the scheme `KW101`, `com.example.KW101`. The saved keys, the log subsystem and the launch argument carry the new name too.

A new bundle id starts with an empty app, so the old build stays beside the new one on a simulator or a phone that has it, and its stations and dial position are not carried over. Add them again. The old saved keys are not read or removed.

The reasons and the exact names are in `docs/superpowers/specs/2026-12-06-kw-101-rename-design.md`.

Checked: on the iPhone Duo simulator (iOS 27.1), launched muted, the new badge shows in flex, flat and standby, with the radio empty and with two stations on it; the word RADIO shows beside it in flex and flat, and the standby face shows the badge alone. The About card opens on a long press of the badge and shows two credits, Stations and Streams, with the new name. On an iPhone simulator with no hinge (iOS 27.2) the smallest badge was zoomed in on: the Morse marks stay separate marks, and RADIO sits on the same baseline as KW-101. Retaken in `docs/check/`: 40, 43, 70, 71, 72, 80, 81, 85 and 86. 82, 83 and 84 show neither the badge nor the name, so they were left. The retaken captures show the faces as they are now, so they differ from the old ones in details (for example the MUTING lamp and the preset row), and 40, 43, 70, 71, 72 and 85 use the two sample stations, not the old ones. Earlier dated notes that name these files describe the captures as they were when those notes were written. Not seen on a real phone: how VoiceOver reads "KW-101 radio", the name under the icon on a real home screen, and the icon on a real device.


## Phones with no hinge: the dial on its side (2026-12-06)

On the iPhone 17 Pro, the owner found the radio held on its side "just not good": it showed the standby face, which has no dial and no way to add a station, with a wide empty band down the middle where the Duo's fold would be, and the words "Open the radio to add one". A phone with no hinge on its side now gets the flat face (`pose` in `Packages/RadioCore/Sources/RadioCore/Pose.swift`; the test is `noHingeIsFlexOrFlat`). Upright it keeps the flex face.

The flat face on its side was laid out for the Duo's inner screen, 669 pt tall; an iPhone on its side is 402 pt tall, and the dial over the two halves did not fit (the badge row went off the top and the tuning wheel off the bottom). Under 560 pt tall the flat face now has its own layout (`onItsSideShort` in `App/Views/FlatView.swift`): the wheels run the full height at the edge, and left of them the badge row, the dial, and under it the name, the speaker and the preset row beside the frequency over the lamps. There is no fold, so nothing keeps clear of one. The Duo's inner screen is never that short, so its faces are as they were.

Checked on an iPhone 17 Pro simulator (iOS 27.2), muted: on its side, with no stations, the dial reads "No stations yet" and the "＋ Add a station" key shows under the speaker; with two stations the call signs sit over their dots and the preset row shows the "＋" and both stations; switched on, the needle, the name, the lamps and the frequency light up. With the Island on either side nothing sits under it, and the radio played on through the turns. Upright is as it was. On the iPhone Duo simulator the flat face on its side keeps its own layout. Not yet seen on a real iPhone.


## The preset row with long names (2026-12-06)

On the iPhone 17 Pro, the owner found the preset row under the speaker "bad with larger text". The faces draw at fixed sizes, so the system's text size does not change them (checked: the largest accessibility size looks the same); what went wrong was long names. Internet stations and some call signs ("RADIOMAST TEST", "BBC RADIO 6 MUSIC") are much wider than "KEXP", and the row is narrow on an iPhone. Two stations already scrolled, and a scrolled row was cut square at its edges: the slot's rounded ends cut off, and the names at the ends cut mid-letter ("ST TEST", "KUOW").

Now:
- A row a little too wide fits without scrolling. Each position gives up its room above a floor, in proportion to how much it has, and its name shrinks a little (`presetSlots` in `Packages/RadioCore/Sources/RadioCore/PresetSlots.swift`, with tests). The floor is the room the name needs at 65% of the printed size, so a name is never cut short to make the row fit; a name already shrinks to 60% where its slot is capped at nine letters' room.
- A row that cannot fit that way keeps every name at its own width, and scrolls. The slot stays whole under it, rounded at both ends, and the names and notches fade out at an end where there are more, so it reads as more that way, not as broken.

Checked on an iPhone 17 Pro simulator (iOS 27.2), muted: with "RADIOMAST TEST" and "KEXP" the row fits, both names whole; with five stations (three of them long, added for the check) it scrolls with KEXP under the knob in the middle and the neighbours fading at both ends, upright and on its side; scrolled to the end, the fade moves to the start and "BBC RADIO 6 MUSIC" shows whole. On the iPhone Duo simulator, half open, the same five scroll with every name whole (an earlier try that squeezed them in cut three names short, so the floor was raised). Not yet seen on a real phone.


## Finding a station: near me (2026-12-06)

The owner asked for "Need help finding a station?" to open Radio Browser's "Stations near me" page (`https://www.radio-browser.info/near`) instead of its stations by state: it is simpler, and it works the way the old HERE feature did. The line under the question now reads "Stations near you, at radio-browser.info". What that page does with a location is in "Finding a station" above; `docs/app-review-notes.md` and the privacy policy line in `docs/release-checklist.md` say the same.

Seen on the iPhone Duo simulator (iOS 27.1), with the simulator's location set to a point in Seattle. The Add sheet showed the new line. The in-app browser opened "Stations near me" with its "Use my location" button, a radius of 100 km, and the page's own note that the location is asked for only at the button, rounded to about 1 km and not saved. A tap on the button brought Safari's prompt, "radio-browser.info" Would Like to Use Your Location, with Don't Allow and Allow; no prompt named KW-101. After Allow the page listed "28 stations within 100 km", and a tap on KUOW opened its page with Homepage, "Copy stream url" and the stream link. The Swift suite passed 243 of 243.

Not tried: Don't Allow, copying a link from there and adding it, and any of it on the phone. Screenshots 82 to 84 in `docs/check/` show an older Add sheet and were not retaken.


## Whose streams, and whose directory: two notes on the Add sheet (2026-12-06)

The owner asked, to be cautious, for the Add sheet to say that the person is solely responsible for what they add, so that it is clear the streams are not ours. Then, because the sheet sends people to Radio Browser, for it to say what Radio Browser is, and that browsing it is a choice: a person can always paste a link themselves. The foot of the sheet now has two notes. The first is above "Need help finding a station?" and the second below it; the first was under the question to begin with, and the owner asked for it to come before, so that a person reads what Radio Browser is before they tap.

- "You can always paste a link yourself. If you would rather browse, Radio Browser is a community-run directory of stations. It is separate from KW-101, which does not run it or choose what it lists. If you let it use your location, that goes to Radio Browser, not to KW-101."
- "KW-101 does not own, host or license any stream. You are solely responsible for the links you add and for your right to play them."

They are plain text, there in every state of the sheet, in the muted ink (5.0:1 against the face). "Community-run" is how Radio Browser describes itself ("a community driven effort (like wikipedia)"). `docs/app-review-notes.md` quotes both.

They were smaller to begin with (the footnote style, 13 points at the default text size), and the owner found the sizes on the sheet odd, before and after a station is found. They were the only running text at that size: the note under the field, the note about an internet station, the status line and the line under the question were all at 15. Every note on the sheet now goes through one helper, `aside(_:)` in `App/Views/AddStationSheet.swift`, in the subheadline style. The sheet's type, at the default text size, runs: the title at 22, the station line in "On the dial" at 20, the field and the buttons at 17, every note and status line at 15, and the capital labels at 13. The station line was left at 20 on purpose: it is the answer the sheet exists to give. All of these are text styles, so they follow the person's text size.

Seen on the simulator at the new size, in that order: the note about Radio Browser, the question, the note about the streams. On the iPhone Duo (iOS 27.1) they take four lines and two; on an iPhone 17 Pro (iOS 27.2), upright, six and three. With KEXP's link checked ("Plays · AAC, 162 kbps", "KEXP · 90.3 MHz · Seattle") the card, the Add button, both notes and the question all fit without scrolling, on both. On the Duo, with the keyboard up and nothing typed, the last note is out of sight until the sheet is scrolled. Add was not pressed. The Swift suite passed 243 of 243.

They are notices, not terms of use: nobody has to agree to them, and no lawyer has read the wording. The terms are still an open item in `docs/release-checklist.md`. Not seen: the largest text sizes, VoiceOver, and the phone.


## The full dial (2026-12-06)

The radio held up to 20 stations free. It now holds 3 free, and 20 with one purchase, the full dial, at $2.99 (see "The full dial" under "Adding a station"). It is room, not stations: the app still ships with none and owns no stream. Rules in `RadioCore`: `StationList.freeLimit` is 3 and `limit` is 20, and the limit stops adding only. Words and the offer are in `App/Views/AddStationSheet.swift` and `App/Views/AboutCard.swift`; the purchase is `App/FullDial.swift`. Tests: RadioCore 258 (243 before); the app's first test target, `KW101Tests`, 15 tests against a local store file. Captures in `docs/check/`: `90-full-dial-note.png`, `91-full-dial-offer.png`, `92-replace-last.png`, `93-store-no-answer.png`, `94-about-full-dial.png`, and `61-about.png` retaken. The About card now shows a third entry.

Seen on the "Hinge Radio Duo" simulator (iOS 27.1) with the debug launch arguments, which stand in for the store: the note at 3 stations, the offer, the question before Replace last station, the store not answering, and the About card owned and free. "Waiting for approval" and "The purchase did not go through" were seen through a temporary edit that was removed.

Also fixed in this pass: the About card could open as a thin sliver on a fresh launch with the radio off, because its height was read only inside the sheet's closure. `main` had the same fault (commit 6303631).

Not verified: see the full dial's lines under "What has not been verified".

## The line under the name on an iPhone (2026-12-12)

On an iPhone the line under the name was cut short beside the lamps: an internet station showed "Internet…". The cause was the 13-point floor on the lamps' printed names (`Face.printed`). `em` is 5.8% of the width, so on a 402-point iPhone the names sit on the floor while the rest of the face shrinks, and the lamps, which were offered their full width first, left the line about 20 points too few. On the Duo's inner screen nothing is floored and the line fits.

Now the lamps stay beside the line only when the widest line the dial can show fits beside them at full size; otherwise they go on a line of their own under the frequency. The widest line is taken from `Radio.subtitleLines` (the words "Paused", "Static", "No signal" and "Tuning in", "Internet radio", and each station's town, each once), not from the line on show, so the window keeps its height while the radio tunes in and between stations. It changes only when a station with a longer town is added or removed. `display` reads the same words, and a test checks that every line it gives switched on is in the list. The layout is in `DialView.lineAndLamps`.

Seen on the simulators with three made-up internet stations: on the iPhone the lamps sit under the frequency and "Internet radio" shows in full, off, tuning in and playing, with the lamps in the same place each time (`docs/check/96-iphone-line.png`). The Duo held half open came out pixel for pixel the same as before the change. RadioCore: 261 tests pass (3 new). App: 22 pass; one run right after installing the new build failed with no test named, and the three runs after it passed.

## What has not been verified

- The full dial, on a real purchase. The product does not exist in App Store Connect yet, and the bundle ID is a placeholder. Buying, restoring, a refund and Ask to Buy ran only in the tests, against the local store file. On screen, the states were seen through the debug launch arguments; "waiting" and "failed" on the Add sheet through a temporary edit that was removed. On the About card, "Waiting for approval…" and "The purchase did not go through. Try again." were never seen on screen.
- Family Sharing. It needs real accounts and was not tried.
- Two quick taps on the paid button, on the Add sheet and on the About card. They were tried on the simulator, whose taps are slow; the guard against a second purchase is in the code and was not seen to hold under a real double tap.
- A system "Sign in to Apple Account" alert appeared once on the simulator during the very first test run and did not come back. What caused it is not known.
- VoiceOver on the About card, and on the full dial's messages. The card's largest text sizes were checked on the simulator; VoiceOver was not. The labels and announcements were read in the code, not heard.

- The on-phone check of this build. Nothing here was run on a real iPhone Duo; the Add flow, the empty radio, the preset row and the standby faces were seen on the simulator only.
- VoiceOver. The simulator tool cannot drive it, so what it reads on the Add sheet, the preset row, the empty faces and the new messages has not been checked, by ear or with the Accessibility Inspector. The labels are in the code and were not heard.
- Links other than KEXP's and KNKX's: playlists (`.pls`, `.m3u`), HLS streams, redirects, slow servers and streams that drop. They are covered by unit tests of the rules and not by a run against a live station.
- Radio Browser's pages as a way to find a link: copying a stream link from a station there and adding it has not been tried end to end. What was seen of the "Stations near me" page is in its dated section above.
- App Review. The text in `docs/app-review-notes.md` has not been submitted.
- How the wheels feel under a thumb. Every roll in the pocket radio pass was scripted on the simulator. Nobody has rolled them by hand.
- The wheels on the standby face by hand. On the outer screen they end about 104 pt in from the right edge in 678x466 and 29 pt in 466x678 (where they stay 104 pt from the top and bottom); in book about 43 pt. Whether a thumb finds them easily in a tent, and whether a hand holding the phone in book rolls them by mistake, is not known.
- Whether the right edge fights the system's edge gestures on a real phone. The wheels end about 43 pt in from the glass edge; on the simulator no roll was taken by the system, but the simulator's touches are synthetic.
- How it sounds. Every run was muted except short unmuted runs; nobody listened.
- Anything on a real iPhone Duo, including how it chooses its lit screen, and the keyboard's effect on the pose there.
- The About card with VoiceOver, and with the largest text sizes.
- The standby face on the inner screen when nearly shut. On the simulator a jump to 15 degrees lit the outer screen, so that layout was never seen.
- Where the fold line is. It is inferred from screen sizes (the inner screen is two outer-size panels), and the simulator draws no fold line.
- The screen staying awake while the radio is on. The code asks for it; nobody watched the screen stay on.
- The iOS 27.2 Duo simulator. The app was built and checked on 27.1.
- Haptics and the tick and click sounds. The simulator has no haptics, so nobody has felt the taps. Their strength and timing are a first guess.
- The 120 frames a second drawing on a ProMotion screen. The app asks for it; the simulator does not show it.
- The audio session while off, with another app playing. With the radio off the app takes an ambient session only while the wheels or the preset row are in use, and lets it go 2 seconds after the last tick, click or touch.
- Background audio, the lock screen and interruptions on a real phone. The radio playing with the phone locked, the Now Playing card and its buttons, and a call, an alarm or Siri pausing it and giving it back have been built and tested as rules, but not tried. A media services reset has not been triggered either.
- The engine rest's saving on a phone. The CPU use was measured only before the change, on the simulator: about 10% of a core while switched off.
- Artwork on the lock screen. Three sources are tried in turn (the app icon, its icon files, the badge); which one works has not been seen.
- Switch Control, and Reduce Motion (the jump instead of the glide was built but not tried).
- Shutting the phone while the app is in the background, beyond one simulator run on an earlier build. Whether a real phone delivers the hinge change to a background app the same way is not known.

## Known rough edges

- A link that answers once with a server error or a busy answer can read "KW-101 can't play that link", where "That link didn't answer" would be truer. It happened once with KNKX's link and the second try played. The check's log line does not record the HTTP status. A red message stays visible, dimmed, while a re-check runs.
- When the player reports an error for a station, the app loads it once more; a second error before any sound, or 12 seconds without sound, marks it "No signal". It is tried again when the needle comes back onto it 60 seconds or more later, and all of them are tried again when the network comes back.
- A station whose stream moves stops working until the person pastes the new link; the app has no way to know.
- The preset order is the order added, and there is no way to reorder it.
- Starting Music from Control Center over the radio, then closing Control Center, makes the radio take the sound back.
- On a phone with no hinge (not the intended device) the upright layout still leaves the clear band where the Duo's fold would be, across the middle of the screen.
