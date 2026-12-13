# The About card, AmazeDos-shaped, opened from Add — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Rebuild the About card like AmazeDos's About sheet (masthead, a description that differs on the iPhone Duo, the full dial with a buy button, "BUILT BY AXAILY", the credits, link rows hidden for now) and open it from a row at the bottom of the Add sheet.

**Architecture:** The words the Add sheet and the card share move to `FullDial`, and the paid capsule becomes one small view both use; each screen keeps its own buy flow (the Add sheet's adds the station in hand, the card's only buys). A new `AppInfo` holds the name, developer, version and the link addresses (all `nil` today), and decides which link rows exist. The card takes `hasHinge` to pick its description.

**Tech Stack:** SwiftUI, StoreKit 2 (unchanged), Swift Testing in the hosted `KW101Tests` target, XcodeGen (`KW101.xcodeproj` is generated and git-ignored).

**Spec:** `docs/superpowers/specs/2026-12-12-about-card-design.md`

## Global Constraints

- iOS 27.1, Swift 6, `TARGETED_DEVICE_FAMILY` stays `"1"` (iPhone only).
- After adding or removing any file under `App/` or `AppTests/`, run `xcodegen generate` before building.
- `FullDial` behaviour does not change: only string constants are added to it.
- The Add sheet's offer looks and behaves exactly as today (`docs/check/91-full-dial-offer.png`).
- No new network call; hidden rows open nothing. Light colour scheme only, `Face` colours, text styles (no fixed point sizes for text).
- Nothing new on the radio's faces. The badge long press stays and opens the card at today's height.
- Every message is announced to VoiceOver as on the Add sheet, except "The App Store did not answer." as the card opens, which is shown, not spoken.
- Commits go on `main`, one per task, in the repository's style (a plain sentence saying what changed), ending with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

Test command (the "Hinge Radio Duo" simulator; any iPhone Duo simulator id works):

```bash
xcodebuild test -project KW101.xcodeproj -scheme KW101 -destination 'platform=iOS Simulator,id=D73C36C4-031D-4161-A5C0-FE09DA26ACF1' -derivedDataPath build/DerivedData
```

Add `-only-testing:KW101Tests/<Suite>` to run one suite.

## Review Focus

1. Buying on the card opened from Add while Add shows the offer: after Done, Add's offer has given way to the Add button, and the link and the station found are still there. (Task 3, simulator check.)
2. Leaving the card mid-purchase (Done, or the phone leaving flex and flat): the purchase still lands and counts, nothing is said on a card that is gone, and nothing crashes. (Task 2: the store call runs in its own task, as `restore()` does today; reviewer reads it.)
3. The store not answering when the card opens: the button off with no price, "The App Store did not answer." and "Try again" under it, not spoken on open; "Try again" with still no answer is spoken. (Task 2, simulator check.)
4. The largest text sizes: opened from the badge at the lower-half height, the card scrolls to every control, and the masthead wraps rather than clipping. (Task 2, simulator check.)
5. A radio that owns the full dial: no buy button, no "Try again", no restore; "Yours. This radio holds 20 stations." (Task 2, simulator check.)

---

### Task 1: The full dial's shared words and paid capsule

**Files:**
- Modify: `App/FullDial.swift` (the statics near `noPurchase`, lines ~19-21)
- Create: `App/Views/FullDialBuyButton.swift`
- Modify: `App/Views/AddStationSheet.swift` (statics at ~96-100, `buyButton` at ~390-409, uses in `offer(_:)` and `buy()`)
- Test: `AppTests/FullDialWordsTests.swift`

**Interfaces:**
- Produces: `FullDial.waitingForApproval`, `FullDial.notThrough`, `FullDial.terms`, `FullDial.familySharing` (all `static let … : String`); `struct FullDialBuyButton: View { let fullDial: FullDial; let waiting: Bool; let action: () -> Void }`.

- [ ] **Step 1: Write the failing test** in `AppTests/FullDialWordsTests.swift`

```swift
import Testing
@testable import KW101

/// The words the Add sheet and the About card both show about the full dial.
struct FullDialWordsTests {
    @Test func theSharedWordsAreTheAddSheets() {
        #expect(FullDial.waitingForApproval == "Waiting for approval. The dial opens up when the purchase is approved.")
        #expect(FullDial.notThrough == "The purchase did not go through. Try again.")
        #expect(FullDial.terms == "The full dial holds 20 stations. One payment, no subscription.")
        #expect(FullDial.familySharing == " Shared with your family through Family Sharing.")
    }
}
```

- [ ] **Step 2: Run it to make sure it fails**

Run: `xcodegen generate`, then the test command with `-only-testing:KW101Tests/FullDialWordsTests`.
Expected: build fails, "type 'FullDial' has no member 'waitingForApproval'".

- [ ] **Step 3: Move the four strings to `FullDial`** (`terms` is built from `StationList.limit`, as `fullDialTerms` is) and delete `waitingForApproval`, `notThrough`, `fullDialTerms` and `familySharing` from `AddStationSheet`, which now reads `FullDial.*`.

- [ ] **Step 4: Create `FullDialBuyButton`** with the body of today's `AddStationSheet.buyButton`, unchanged except that `ready` is `fullDial.shop == .ready && !waiting`. Replace `buyButton` in the Add sheet with `FullDialBuyButton(fullDial: fullDial, waiting: buyNote == .waiting, action: buy)` and delete the old property.

- [ ] **Step 5: Run the whole suite**

Run: `xcodegen generate`, then the test command.
Expected: `** TEST SUCCEEDED **`, 16 tests in `KW101Tests` (15 + 1).

- [ ] **Step 6: Check the offer is unchanged on the simulator**

Build for the Duo simulator, install, and launch muted with a price pinned:
`xcrun simctl launch <id> com.example.KW101 -KW101Muted YES -KW101FullDialPin free -KW101FullDialPrice '$2.99'`.
With 3 stations on the radio (add them as `docs/app-review-notes.md` steps 2-4 describe if the simulator has fewer), open Add in flex, paste a fourth link, wait for the offer, and capture the inner screen (`xcrun simctl io <id> screenshot --display=3 <file>`). Expected: it matches `docs/check/91-full-dial-offer.png` in words, order and colours.

- [ ] **Step 7: Commit**

```bash
git add App/FullDial.swift App/Views/FullDialBuyButton.swift App/Views/AddStationSheet.swift AppTests/FullDialWordsTests.swift
git commit -m "The full dial's shared words and paid capsule, ready for a second place to buy"
```

---

### Task 2: The About card rebuilt, with `AppInfo` and the buy flow

**Files:**
- Create: `App/AppInfo.swift`
- Create: `App/Assets.xcassets/AppIconDisplay.imageset/` (`Contents.json` and a copy of `AppIcon.appiconset/AppIcon.png`, universal, single scale)
- Modify: `App/Views/AboutCard.swift` (rewrite of its body; keep the restore flow)
- Modify: `App/Views/Face.swift` (one colour)
- Modify: `App/RootView.swift:84` (pass `hasHinge`)
- Test: `AppTests/AboutTests.swift`

**Interfaces:**
- Consumes: `FullDialBuyButton`, `FullDial.waitingForApproval`, `.notThrough`, `.familySharing`, `.storeNoAnswer`, `.noPurchase`, `.bought` (Task 1 and today's `FullDial`).
- Produces:
  - `enum AppInfo` with `static let name = "KW-101"`, `static let developer = "Axaily"`, `static let appStoreID: String? = nil`, `static let supportURL: URL? = nil`, `static let privacyURL: URL? = nil`, `static let termsURL: URL? = nil`, `static var version: String`, `static var build: String` (from `CFBundleShortVersionString` / `CFBundleVersion`, "—" when missing), `static func versionLine(version: String, build: String) -> String`, `static var versionLine: String`, `struct Link: Identifiable, Equatable { let title: String; let symbol: String; let hint: String; let url: URL; var id: String { title } }`, `static func links(appStoreID: String?, support: URL?, privacy: URL?, terms: URL?) -> [Link]`, `static var links: [Link]` (the same, from the four statics).
  - `AboutCard(fullDial: FullDial, hasHinge: Bool)`, with `static func pitch(hasHinge: Bool) -> (headline: String, body: String)` and `static let studio: [String]`.
  - `Face.needleInk = Color(hex: 0xB33A0A)` (5.3:1 against `face`).

- [ ] **Step 1: Write the failing tests** in `AppTests/AboutTests.swift`

```swift
import Foundation
import Testing
@testable import KW101

struct AboutTests {
    @Test func theVersionLineIsVersionThenBuild() {
        #expect(AppInfo.versionLine(version: "1.0", build: "1") == "1.0 (1)")
    }

    @Test func noAddressNoRows() {
        #expect(AppInfo.links(appStoreID: nil, support: nil, privacy: nil, terms: nil).isEmpty)
        #expect(AppInfo.links.isEmpty)        // today: every address is nil, so no row shows
    }

    @Test func eachAddressBringsItsRowInOrder() {
        let site = URL(string: "https://example.com/p")!
        #expect(AppInfo.links(appStoreID: nil, support: nil, privacy: site, terms: nil).map(\.title) == ["Privacy Policy"])
        let all = AppInfo.links(appStoreID: "123", support: site, privacy: site, terms: site)
        #expect(all.map(\.title) == ["Rate KW-101", "Support", "Privacy Policy", "Terms of Use"])
        #expect(all.map(\.symbol) == ["star", "questionmark.circle", "hand.raised", "doc.text"])
        #expect(all[0].url.absoluteString == "https://apps.apple.com/app/id123?action=write-review")
    }

    @Test func theDuoGetsItsOwnDescription() {
        let duo = AboutCard.pitch(hasHinge: true)
        #expect(duo.headline == "A pocket radio for a phone that folds.")
        #expect(duo.body == "Hold the phone half open and KW-101 is a pocket radio: the dial above the fold, the speaker and two thumbwheels below. You add the stations from their own websites, and a licensed station lands on the dial at its real frequency. Your stations stay on your phone.")
    }

    @Test func otherDevicesGetTheGeneralOne() {
        let other = AboutCard.pitch(hasHinge: false)
        #expect(other.headline == "A pocket radio with a real dial.")
        #expect(other.body == "KW-101 is drawn like a 1960s pocket radio: the dial on top, the speaker and two thumbwheels below. You add the stations from their own websites, and a licensed station lands on the dial at its real frequency. Your stations stay on your device.")
    }

    @Test func theStudioParagraphs() {
        #expect(AboutCard.studio == [
            "KW-101 is created and maintained by Axaily, an independent software studio focused on building small, well-considered tools.",
            "Axaily believes good software should feel calm, predictable, and respectful of attention. Tools should stay out of the way, do one thing well, and earn their place in your daily workflow.",
            "KW-101 reflects that approach: one radio, the stations you choose, and nothing in the way.",
        ])
    }
}
```

Hints for the rows: Rate "Opens the App Store"; Support "Opens the support page in your browser"; Privacy "Opens the privacy policy in your browser"; Terms "Opens the terms of use in your browser".

- [ ] **Step 2: Run them to make sure they fail**

Run: `xcodegen generate`, then the test command with `-only-testing:KW101Tests/AboutTests`.
Expected: build fails, "cannot find 'AppInfo' in scope".

- [ ] **Step 3: Create `App/AppInfo.swift`** to the interface above, the review URL as `https://apps.apple.com/app/id<ID>?action=write-review`, rows in the order Rate, Support, Privacy Policy, Terms of Use, each only when its address (or the App Store ID) is set.

- [ ] **Step 4: Add the `AppIconDisplay` image set and `Face.needleInk`.**

- [ ] **Step 5: Rewrite `AboutCard`** to take `hasHinge`, with `pitch(hasHinge:)` and `studio` holding the exact strings above, and this order inside today's `ScrollView` (keep today's padding, `presentationBackground(Face.face)`, `.preferredColorScheme(.light)`, and the Done capsule; the title becomes "About"):
  1. Masthead: in a `RoundedRectangle(cornerRadius: 20, style: .continuous)` of `Face.shade`, padding 16: `Image("AppIconDisplay")` 56×56 clipped to `RoundedRectangle(cornerRadius: 12.5, style: .continuous)`, then "KW-101" in `.title2.weight(.bold)` over "Version \(AppInfo.versionLine)" in `.subheadline` `Face.muted`. Combined for VoiceOver as "KW-101, version \(AppInfo.version), build \(AppInfo.build)".
  2. `pitch.headline` in `.headline`, `pitch.body` in `.body` `Face.muted`.
  3. "THE FULL DIAL" label. Owned: "Yours. This radio holds \(StationList.limit) stations." (as today). Free: "This radio holds \(StationList.freeLimit) stations. The full dial holds \(StationList.limit), for one payment."; `FullDialBuyButton(fullDial:, waiting: buyNote == .waiting, action: buy)`; under it one at a time, as in the Add sheet's `offer(_:)`: when `fullDial.shop == .noAnswer`, `FullDial.storeNoAnswer` in `Face.lampRed` and a "Try again" link; else the buy note (waiting in `Face.ink`, failed in `Face.lampRed`); then, when `fullDial.familyShared`, "Shared with your family through Family Sharing." as a muted note; then "Restore a purchase" and its note, as today.
  4. "BUILT BY AXAILY" in `.footnote.weight(.bold)`, tracking 1.4, `Face.needleInk`, then the three `studio` paragraphs in `Face.muted`.
  5. Today's STATIONS and STREAMS credits and the broadcasters line, unchanged.
  6. When `AppInfo.links` is not empty: one row per link, drawn as the Add sheet's "Need help finding a station?" row (title, `arrow.up.right`), with the link's `symbol` leading, opening `url` with `@Environment(\.openURL)`, `.accessibilityHint(hint)`. Nothing at all when empty.

  The card's store flow: one store call at a time (`storeBusy` replaces `restoring`). `buy()` as the Add sheet's without adding a station: bought announces `FullDial.bought`; waiting sets the note and announces `FullDial.waitingForApproval`; failed sets the note and announces `FullDial.notThrough`; cancelled says nothing. `askAgain()` as the Add sheet's (announces `storeNoAnswer` only if still no answer). Each store call runs in a task of its own, as `restore()` does today, so closing the card never cancels it; the card's task is cancelled on disappear and then says nothing.

- [ ] **Step 6: Pass `hasHinge: model.hasHinge` in `RootView`.**

- [ ] **Step 7: Run the whole suite**

Run: `xcodegen generate`, then the test command.
Expected: `** TEST SUCCEEDED **`, 22 tests in `KW101Tests` (16 + 6).

- [ ] **Step 8: Check the card on the simulators** (open it with a long press on the badge in flex; capture the inner screen with `--display=3`)
  - Duo, `-KW101FullDialPin free -KW101FullDialPrice '$2.99'`: masthead, the Duo description, the offer with "$2.99", "BUILT BY AXAILY" in orange, credits, no link rows. Tap "Get the full dial": the entry turns into "Yours. This radio holds 20 stations."
  - Duo, `-KW101FullDialPin free` (no price): the button off with no price, "The App Store did not answer." and "Try again".
  - Duo, `-KW101FullDialPin owned`: "Yours…", no button, no restore.
  - Duo at the largest text size (`xcrun simctl ui <id> content_size accessibility-extra-extra-extra-large`, back to `large` after): from the badge, the card scrolls to "Restore a purchase" and the credits; nothing clips.
  - iPhone 17 Pro simulator (`C51D280B-9941-4187-9C4D-12F2DEB75245`), upright: "A pocket radio with a real dial." and its description.

- [ ] **Step 9: Commit**

```bash
git add App/AppInfo.swift App/Assets.xcassets/AppIconDisplay.imageset App/Views/AboutCard.swift App/Views/Face.swift App/RootView.swift AppTests/AboutTests.swift
git commit -m "About card: the masthead, a description for the Duo and one for other phones, the full dial to buy, built by Axaily, link rows hidden until they have addresses"
```

---

### Task 3: The way in from the Add sheet

**Files:**
- Modify: `App/Views/AddStationSheet.swift` (a row after `directoryButton` in `body`, a `@State`, a `.sheet`, and the type's doc comment "Offered here only")

**Interfaces:**
- Consumes: `AboutCard(fullDial: FullDial, hasHinge: Bool)` (Task 2).

- [ ] **Step 1: Add the row and the sheet.** `@State private var aboutShown = false`. An `aboutButton` after `directoryButton` and before `responsibilityNote` (which stays last), drawn as `directoryButton` but with "About KW-101" over "The full dial, and who makes the radio", and `chevron.right` in place of `arrow.up.right`; `.accessibilityHint("Opens About KW-101")`. Shown in every state of the sheet. `.sheet(isPresented: $aboutShown) { AboutCard(fullDial: fullDial, hasHinge: model.hasHinge).presentationDetents([.large]) }` beside the directory's sheet. Update the doc comment on `fullDial`: offered here where Add would be, and on the About card.

- [ ] **Step 2: Run the whole suite**

Run: `xcodegen generate`, then the test command.
Expected: `** TEST SUCCEEDED **`, 22 tests.

- [ ] **Step 3: Check on the Duo simulator,** launched with `-KW101FullDialPin free -KW101FullDialPrice '$2.99'`, in flex:
  - With 1 station, open Add and scroll to the bottom: the row is there under "Need help finding a station?", above the last note. Tap it: the card opens full height over Add. Done: back on Add.
  - With 3 stations, paste a fourth link and wait for the offer. Open the row, tap "Get the full dial", Done: Add shows the Add button where the offer was, and the link and station are still filled in. Tap Add: a fourth station goes on.
  - With the card open over Add, set the posture to closed: both go away.
  - Capture the row (inner screen) for Task 4.

- [ ] **Step 4: Commit**

```bash
git add App/Views/AddStationSheet.swift
git commit -m "Add sheet: About KW-101 at the bottom, so the full dial can be had before the radio is full"
```

---

### Task 4: README, review notes, release list and captures

**Files:**
- Modify: `README.md` (line ~82-86 "Buying happens only on this sheet"; ~92 the About card; ~130 "About the dial"; ~273-283 test counts and the test list)
- Modify: `docs/app-review-notes.md` (line ~26)
- Modify: `docs/release-checklist.md` (where it names the About card or buying)
- Retake: `docs/check/61-about.png`, `docs/check/94-about-full-dial.png`; add `docs/check/95-add-about-row.png`

- [ ] **Step 1: Bring the words in line** with the card as built: buying on the Add sheet's offer and on the About card; the card opened from "About KW-101" at the bottom of Add (full height) and from the badge (lower half); its parts in order; the two descriptions and how the Duo is told apart; the link rows hidden until each has an address (`AppInfo`); `KW101Tests` now 22 tests in three suites. Plain sentences, as the README is written.

- [ ] **Step 2: Retake the captures** on the Duo simulator in flex at the same size as the old files (`sips -z H W` if the old ones are two-thirds scale): `61` free with the price pinned, `94` owned, `95` the Add sheet scrolled to the new row.

- [ ] **Step 3: Check nothing still says buying is on the Add sheet only**

Run: `grep -rn -i "only on this sheet\|no buy button\|no price and no buy\|About the dial" README.md docs/app-review-notes.md docs/release-checklist.md`
Expected: no line that contradicts the new card (dated past-check sections may keep their words, as the README says).

- [ ] **Step 4: Commit**

```bash
git add README.md docs/app-review-notes.md docs/release-checklist.md docs/check/61-about.png docs/check/94-about-full-dial.png docs/check/95-add-about-row.png
git commit -m "README, review notes and release list: the About card as it is now, opened from Add, with the full dial to buy"
```
