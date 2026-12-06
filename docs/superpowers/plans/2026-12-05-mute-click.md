# Mute Click Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** MUTING moves from a tappable lamp to the first step of the VOLUME wheel above OFF, with a double-knock haptic going in, and every lamp becomes display-only.

**Architecture:** RadioCore's `Radio` gains `muting` (computed from the wheel) and `feel` gains `.muteIn`/`.muteOut`. The app passes `radio.muting` to `mix`, plays the new feels with Core Haptics and the noise engine, and drops the tap, the stored setting and its key.

**Tech Stack:** Swift 6, SwiftUI, Core Haptics, Swift Testing (RadioCore), XcodeGen.

**Spec:** `docs/superpowers/specs/2026-12-05-mute-click-design.md` (with `2026-12-05-muting-design.md` for the `mix` rule).

## Global Constraints

- The mute step: `Radio.muteStepTop = 0.25`; `Radio.muting == powerOn && wheel < muteStepTop` (so 0.15 ≤ wheel < 0.25). `loudness` is unchanged.
- Feel precedence: `.powerClick`, then `.lockClick`, then `.muteIn` / `.muteOut`, then stops, then ticks. No `.volumeTick` when the old or new wheel is in the mute step.
- `.muteIn`: from wheel ≥ 0.25 to inside the step. `.muteOut`: from inside the step to ≥ 0.25.
- `.muteIn` haptic: two transient taps, intensity 1.0, about 70 ms apart (Core Haptics); fallback two `.heavy` impacts. Sound: two `click()`s about 70 ms apart. `.muteOut`: one `.heavy` impact at intensity 1.0, sound `tick(level: 1.8)`.
- MUTING lamp: amber lit only while `radio.muting`; label ink when lit, `Face.muted` otherwise; not a button; no lamp is tappable.
- The `HingeRadioMuting` default is removed at launch (as `forgetOldBand` does).
- `-HingeRadioMuted YES` stays as it is.
- Simulator: only "Hinge Radio Duo" D73C36C4-031D-4161-A5C0-FE09DA26ACF1. Never commit the device UDID or Team ID.

## Review Focus

1. Switching on by rolling up from OFF lands in the step: one power click, no double knock, lamp lit — pinned by `switchingOnIntoTheMuteStepIsAPowerClick`.
2. A fast roll down from 0.6 to 0.2 in one change must give `.muteIn`, not a tick — pinned by `muteInOnTheWayDown`.
3. The volume wheel's tap (`togglePower`) can restore a wheel inside the step: comes back muted with the power click — covered by the `muting` rule; checked on the simulator in Task 3.
4. A double knock within `tickInterval` of a tick must not be dropped: the knock is not a tick.
5. VoiceOver adjust steps (0.1) from 0.3 go 0.2 (muting) then 0.1 → off — checked by reading the action in Task 3.

---

### Task 1: The mute step in RadioCore

**Files:**
- Modify: `Packages/RadioCore/Sources/RadioCore/Radio.swift`, `Packages/RadioCore/Sources/RadioCore/Feel.swift`
- Test: `Packages/RadioCore/Tests/RadioCoreTests/RadioTests.swift`, `Packages/RadioCore/Tests/RadioCoreTests/FeelTests.swift`

**Interfaces:**
- Produces: `public static let muteStepTop = 0.25`, `public var muting: Bool` on `Radio`; `Feel.muteIn`, `Feel.muteOut` (not ticks).

- [ ] **Step 1: Write the failing tests** (use the files' existing helpers: `stations`, `changed(_:_:)`)

```swift
// RadioTests.swift
@Test func mutingIsTheFirstStepAboveOff() {
    var radio = Radio(stations: stations)
    radio.setWheel(0.14); #expect(!radio.muting)
    radio.setWheel(0.15); #expect(radio.muting)
    radio.setWheel(0.249); #expect(radio.muting)
    radio.setWheel(0.25); #expect(!radio.muting)
    radio.setWheel(1); #expect(!radio.muting)
}

// FeelTests.swift
@Test func muteInOnTheWayDown() {
    var radio = Radio(stations: stations)
    radio.setWheel(0.6)
    #expect(changed(radio) { $0.setWheel(0.2) } == .muteIn)
}

@Test func muteOutOnTheWayUp() {
    var radio = Radio(stations: stations)
    radio.setWheel(0.2)
    #expect(changed(radio) { $0.setWheel(0.3) } == .muteOut)
}

@Test func switchingOnIntoTheMuteStepIsAPowerClick() {
    let radio = Radio(stations: stations)
    #expect(changed(radio) { $0.setWheel(0.2) } == .powerClick)
}

@Test func switchingOffFromTheMuteStepIsAPowerClick() {
    var radio = Radio(stations: stations)
    radio.setWheel(0.2)
    #expect(changed(radio) { $0.setWheel(0.1) } == .powerClick)
}

@Test func noTickInsideTheMuteStep() {
    var radio = Radio(stations: stations)
    radio.setWheel(0.16)
    #expect(changed(radio) { $0.setWheel(0.21) } == nil)
}
```

- [ ] **Step 2:** Run `swift test --package-path Packages/RadioCore --filter "uteStep|muteIn|muteOut|mutingIsThe"` — expect compile failures (`muting`, `.muteIn` unknown).
- [ ] **Step 3:** Add `muteStepTop` and `muting` to `Radio` (doc comments in the file's voice). In `Feel.swift` add the two cases (keep `isTick` false for them) and the rules per the Global Constraints' precedence; update the `feel` doc comment.
- [ ] **Step 4:** Run `swift test --package-path Packages/RadioCore` — expect 237 passing (231 + 6).
- [ ] **Step 5:** Commit: "Mute click: the first volume step above OFF mutes, with its own feel".

### Task 2: The app plays it, and the lamp is a light

**Files:**
- Create: `App/Audio/Knock.swift`
- Modify: `App/RadioModel.swift`, `App/StationMemory.swift`, `App/Views/LampLight.swift`, `App/Views/DialView.swift`, `App/Views/FlatView.swift`, `App/Views/StandbyView.swift`

**Interfaces:**
- Consumes: `Radio.muting`, `Feel.muteIn`, `Feel.muteOut` from Task 1.
- Produces: `RadioModel.muting: Bool { radio.muting }` (computed); `StationMemory.forgetOldMuting()`; `Lamps(powerOn:display:muting:lampSize:glow:labelSize:spacing:)` without `toggleMuting`; `@MainActor final class Knock` with `prepare()`, `double()` and `single()`.

- [ ] **Step 1:** `Knock.swift`: a `CHHapticEngine` built once if `CHHapticEngine.capabilitiesForHardware().supportsHaptics`, restarted on its reset/stopped handlers. `double()` plays two `.hapticTransient` events (intensity 1.0, sharpness about 0.9) at 0 and 0.07 s; without Core Haptics, two `UIImpactFeedbackGenerator(style: .heavy)` impacts 70 ms apart. `single()` is one `.heavy` impact at intensity 1.0.
- [ ] **Step 2:** `RadioModel`: remove the stored `muting`, `toggleMuting()` and the memory read; add the computed `muting`; keep passing `muting: muting` to `mix`. Call `memory.forgetOldMuting()` beside `forgetOldBand()`. In `play(_:)` add `.muteIn` (sound: `click()` now and again about 70 ms later; haptic `knock.double()`; log `FEEL knock mute in`) and `.muteOut` (sound `tick(level: 1.8)`; haptic `knock.single()`; log `FEEL knock mute out`), both setting `lastTick = now` and never dropped by `tickInterval`. Log `MUTING on`/`MUTING off` when `radio.muting` changes (in `radioChanged`).
- [ ] **Step 3:** `StationMemory`: replace `muting`/`keepMuting` with `forgetOldMuting()` that removes `mutingKey`; keep the key's name as a constant documented as the old tappable lamp's setting.
- [ ] **Step 4:** `Lamps`: the MUTING lamp is a plain lamp built like POWER and TUNED (same `lamp(name:lit:)` helper and accessibility treatment as theirs), lit when `muting`; remove the `Button`, `toggleMuting` and the tap-area padding. Update the three call sites to `muting: model.muting`. Keep the `ViewThatFits` variants, sort priorities and `layoutPriority` as they are.
- [ ] **Step 5:** Build for the simulator (`xcodebuild -project HingeRadio.xcodeproj -scheme HingeRadio -destination 'platform=iOS Simulator,id=D73C36C4-031D-4161-A5C0-FE09DA26ACF1' -derivedDataPath build/DerivedData build -quiet`) — expect no `error:` lines; run `swift test --package-path Packages/RadioCore` — 237 passing.
- [ ] **Step 6:** Commit: "Mute click: the knock and the double click; MUTING is a light".

### Task 3: The scale, VoiceOver and the README

**Files:**
- Modify: `App/Views/SideWheels.swift`, `README.md`

**Interfaces:**
- Consumes: `Radio.muteStepTop`, `Radio.muting`, `Face.lampAmber`.

- [ ] **Step 1:** In `SideWheels.scale(...)` add an optional amber band (`Face.lampAmber`, about 3 pt wide, centred on the track) from `click` up to a new `band` top; pass `band: Radio.muteStepTop` for the volume scale only (tuning passes nil).
- [ ] **Step 2:** Volume accessibility value: `"Off"`, `"Muting, N percent"` in the step, `"N percent"` above it.
- [ ] **Step 3:** README: rewrite the MUTING paragraphs (flex, standby, flat, the flex VoiceOver and touch sentences) for the mute click: where it is on the wheel, the double knock going in and the single knock coming out, the amber band, the lamp now a light only, not remembered on its own. Add a dated line under the 2026-12-05 owner's changes: the tappable lamp was replaced by the mute click because one tappable lamp among three was confusing. Test count 237.
- [ ] **Step 4:** Build (same command), `swift test --package-path Packages/RadioCore` — 237 passing.
- [ ] **Step 5:** Commit: "Mute click: the amber band on the volume scale, VoiceOver and the README".
