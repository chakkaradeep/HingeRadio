# Hinge Radio: performance and efficiency review before TestFlight

Date: 2026-12-06, on commit `0f2371f`. Status: findings only; no app code changed. File and line numbers are that commit's.

How it was done: every Swift file in `App/` and `Packages/RadioCore/Sources/` was read. The Release build was then measured with Instruments (Time Profiler and App Launch, through `xctrace`) on the "Hinge Radio Duo" simulator, launched with `-HingeRadioMuted YES`. Nothing was measured on a phone. A simulator on a Mac shows which code costs the most and how the costs compare; it does not show a phone's real milliseconds, its 120 frames a second, or its battery.

Severity: **High** costs battery all the time or blocks the upload. **Measured**, **Checked in code** or **Suspected** says how sure.

## The short answer

The code is in good shape for TestFlight. Nothing found would crash, hang or get the build rejected for performance. Rolling the wheel is cheap, the model's own work per change is close to nothing, the radio does nothing at all while switched off and untouched, and the app is 2.8 MB.

What stands between this commit and an upload is build settings, not code (finding 1). The one battery question worth deciding before testers get it is the screen staying awake (finding 2).

## What was measured

| What | Result |
|---|---|
| Release build, simulator and device | Builds with no compiler warnings. The app is 2.8 MB. A dSYM is made. |
| RadioCore tests | 237 pass. |
| Rolling the tuning wheel, half open, 2 stations, radio on (14 s of rolling) | 432 ms of main-thread CPU: about 0.5 ms a frame. No hangs. |
| Rolling the tuning wheel, open flat, 20 stations, radio on (about 10 s of rolling) | 1.62 s of main-thread CPU: about 2.8 ms a frame, five times the usual face. No hangs. |
| Radio on, a station playing, untouched (20 s) | 433 ms of CPU in all, 2.2% of a core. The app's own sound engine is 167 ms of it; the main thread is 12 ms. |
| Switching on | 291 ms and 162 ms from the tap to the click (two tries, from the app's log). 7 ms of that is CPU; the rest is waiting on the audio system. |
| The model's start-up work (`RadioModel.init`) | About 25 ms. |
| `Station.shownName` (one regular expression, or three) | 3.8 µs and 6.7 µs a call on the Mac. |

## The ranked list

| # | Finding | Kind | Severity | How sure |
|---|---|---|---|---|
| 1 | The project cannot be uploaded as it is: placeholder bundle ID, no team, fixed build number, no export-compliance key, no display name | Build | High | Checked in the build settings |
| 2 | The screen never sleeps while the radio is on | Battery | High | Checked in code |
| 3 | Switching on freezes the screen for 160 to 290 ms | Responsiveness | Medium | Measured |
| 4 | The sound engine is the app's biggest CPU user while a station plays, and most of that work makes silence | Battery | Medium | Measured |
| 5 | Open flat with many stations, each frame costs five times as much; cut-off names are measured again every frame | Smoothness | Low | Measured |
| 6 | The player is checked ten times a second for as long as the radio is on, locked or not | Battery | Low | Measured |
| 7 | The haptic engine starts at launch and is never stopped | Battery | Low | Checked in code |
| 8 | In the mute step the stream keeps downloading | Mobile data | Low | Checked in code |
| 9 | Small things | Tidiness | Low | Checked in code |

## Details

### 1. The build settings

From `xcodebuild -showBuildSettings` for Release, and the built `Info.plist`:

- `PRODUCT_BUNDLE_IDENTIFIER` is `com.example.HingeRadio` (`project.yml:3` and `:18`). It is permanent once a build is uploaded.
- There is no `DEVELOPMENT_TEAM` and no signing set-up, so the project cannot be archived for upload.
- `CFBundleShortVersionString` and `CFBundleVersion` are the fixed strings `1.0` and `1`. TestFlight needs a higher build number on every upload; take both from `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION`.
- `ITSAppUsesNonExemptEncryption` is missing. Without it every build waits at "Missing Compliance" until someone answers the question by hand. The app uses only the system's HTTPS, so the value is `false`.
- `CFBundleDisplayName` is missing, so the home screen would say "HingeRadio".
- `UILaunchScreen` is empty, so launch shows the system's plain background before the cream face. Giving it the face's colour removes the flash. Optional.

All five are a few lines in `project.yml`. The steps around them are in `docs/release-checklist.md`.

What is already right: `-O` with whole-module optimisation, testability off, dSYMs on, dead code stripped, the privacy manifest inside the bundle, an app icon with no alpha channel, no third-party code.

### 2. The screen never sleeps while the radio is on

`RootView.swift:90` sets `isIdleTimerDisabled` whenever the radio is live. A lit screen is the biggest drain a phone has, far above everything else in this list put together. The setting dates from before background audio, when the screen had to stay on for the radio to keep playing. It does not have to any more: the radio plays on locked.

This is a design decision, not a bug. The standby faces are meant to be read from across a room, and there the screen staying on is the point. In flex and flat, a person who switches on and puts the phone down gets a bright screen for hours.

Options: keep the screen awake only in the standby poses (tent, book, shut); or nowhere; or leave it and say so in the description. The README lists this as never seen on a phone.

### 3. Switching on freezes the screen

`togglePower` and `setWheel` reach `assign`, `goLive` and `startAudio` (`RadioModel.swift:262`, `:274`, `:702`) inside the gesture, on the main thread. `startAudio` sets the session's category, activates it and starts the engine, all three synchronously. The log shows 291 ms from `ENGINE WAKE` to `FEEL click on` on the first switch-on after launch, and 162 ms on the next. Only 7 ms is CPU: the main thread is waiting for the audio system to answer.

On a phone the wait depends on the audio route. With Bluetooth headphones connected, activating a session can take much longer than this. The same path runs on the first touch of the tuning wheel after the engine has rested (`wakeEngineIfResting`, `RadioModel.swift:559`). These will show as hangs in Xcode Organizer once TestFlight builds are in use.

Fix: do the session and engine start on a serial queue of their own, and let the click follow when it is up. `assign` uses the result of `goLive()` at once (a refused session holds the radio as interrupted), so that rule has to move to when the answer arrives. A cheaper first step: measure it on the phone with Bluetooth headphones, and decide from the number.

### 4. The sound engine while a station plays

With a station locked and playing, the engine's render thread used 167 ms of the app's 433 ms: more than the stream player's own threads, and fourteen times the main thread. Inside it:

- The tone source: 61 ms. It works out a sine for every sample (`NoiseEngine.swift:241`) even when the whistle's level is zero, which it is whenever a station is locked.
- The band-pass filter: 44 ms, filtering the static.
- The noise source: 33 ms. Under a locked station the static is at 0.015 (`Mix.swift:25`): a faint hiss.

On a phone the stream is decoded by the system outside the app, so the engine is likely to be an even bigger share of what the app itself uses. In absolute terms it is small (under 1% of a core here), but it runs for as long as the radio is on, for hours with the phone locked.

Fixes, smallest first:

1. In the tone block, when the level is zero and no click or tick is sounding, write zeros and set the block's `isSilence` flag instead of working out the sine. The same in the noise block when its level is zero (radio off, or the mute step). This is a few lines and changes no sound.
2. In the background nobody can touch a wheel, so the engine is there only for the hiss under the station and the static between stations. With a station locked and playing in the background, the engine could rest. The hiss would go when the phone locks: the owner's call.

### 5. Open flat with many stations

Every needle move writes `radio`, the one observed property (`RadioModel.swift:12`), so every face recomputes. On the usual face that costs about 0.5 ms a frame, and the 2026-11-25 review's worry (its finding 3) can be put down: measured, it is fine.

Open flat with 20 stations it is 2.8 ms a frame on the Mac. A phone drawing 120 frames a second has 8.3 ms for each. Of the 1.62 s on the main thread: SwiftUI's update 1.02 s, Core Animation's commit 0.36 s, the model 24 ms. Inside the update:

- `TallDial`'s body and its Canvas: 271 ms. It lays out every station's name again each frame.
- Of that, `TallDial.shortened` (`FlatView.swift:310`): 90 ms. For a name too long for its room it measures the text again and again until it fits, every frame, for the same answer. Name widths are cached (`nameWidths`); the shortened name is not.
- `PresetRow.positions`: 47 ms. It measures every preset's label each frame (`PresetRow.swift:37`, `:86`), though the labels change only when the stations do.

Fix: cache the shortened name and the preset label widths the way `nameWidths` is cached. That takes back about a tenth of the frame for a few lines. Anything deeper (splitting what moves each frame from what does not) is not needed on these numbers; check the frame rate on the phone first.

### 6. The player is checked ten times a second

`StationPlayer.checkWhileBusy` (`StationPlayer.swift:39`) wakes every 0.1 s while a station is wanted or connected (`Connection.isIdle`), which is the whole time the radio is on. The CPU is tiny: 6 ms in 20 s. The cost is the waking: ten times a second on the main thread for hours, also with the phone locked.

Fix: observe the player's `timeControlStatus` and the item's `status` (key-value observing), and set one timer for the connection's next deadline (the settle, the hold, the 12 seconds). The rules in `Connection` stay as they are. Low priority: the audio threads wake far more often than this while the radio plays.

### 7. The haptic engine

`Knock` (`Knock.swift:17`) makes a `CHHapticEngine` when the app starts, starts it, turns its automatic shutdown off (`:21`), and starts it again each time the system stops it. It is used for the two knocks of the mute step. A haptic engine that is left running uses power while idle.

Fix: set `isAutoShutdownEnabled` to true, or start the engine on the first touch of the volume wheel and stop it with the engine rest timer. Try the first knock after a rest on the phone: it may come a little late.

### 8. The mute step keeps the stream

In the mute step the station stays connected so that it is heard at once on leaving. A radio left muted downloads the stream for nothing: about 70 MB an hour at 160 kbps. This is by design. If it matters, drop the stream after some minutes in the mute step and connect again on leaving it.

### 9. Small things

- `SideWheels` makes a `Logger` as a stored property (`SideWheels.swift:28`), so one is made every time the view is. Make it `static`.
- The scale's ticks and numbers in `ScaleFace` (`ScaleFace.swift:37`) are drawn again on every needle move though only the needle moves. Measured, it does not matter.
- `LOCK`, `STATIC`, `FEEL click` and `NOW PLAYING` are logged at the notice level, which is kept on disk, a few times a second while the wheel rolls. They also put station names in the phone's log. For release, the debug level would do.
- `Station.shownName` (finding 14 of the last review) costs 4 to 7 µs a call. Leave it.

## What is already right

- Switched off and untouched, nothing runs: the engine rests after 2 seconds, no timer ticks, the screen sleeps. Off in the background, the session is let go and the app can be suspended.
- The model's work for one needle move (the feel, the sound levels, the lock screen card) is 24 ms in 24 s in the worst case.
- Lock screen writes are held to four a second while the needle moves.
- The needle's place is saved only when it comes to rest, never per frame.
- The render blocks do not allocate, lock or log.
- The link check gives up after 8 seconds, reads at most 64 KB of a playlist, keeps no cookies and no cache, and closes each stream it opens.
- No third-party code, no analytics, a privacy manifest that matches the code.

## Not covered

- Anything on a real iPhone Duo: battery, heat, 120 frames a second, haptics, the time to switch on with Bluetooth headphones.
- The standby faces (book, tent, shut) under the profiler. They draw less than the flat face.
- Memory. Nothing in the code grows without limit; it was not measured.

## Suggested order

1. **Finding 1**, so a build can be uploaded.
2. **Decide finding 2** before testers form a view of the battery.
3. **The few-line fixes**: the silence flags in 4, the two caches in 5, `isAutoShutdownEnabled` in 7, the `static` logger in 9.
4. **Measure on the phone** during TestFlight: 3 with Bluetooth headphones, the battery over an hour, the frame rate open flat.
5. **Then, if the numbers ask for it**: 3's move off the main thread, 6's observing, 4's rest in the background.
