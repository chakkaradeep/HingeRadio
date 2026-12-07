# KW-101: the new name and badge — short design

Replaces the name "Hinge Radio" everywhere, and the script badge of `docs/2026-11-25-script-badge-design.md`.

## Why

"Hinge" is the name of a well-known dating app with strong trademarks, and `docs/release-checklist.md`
had the conflict as an open item. The owner wants a name that does not clash and does not claim
anything the app does not do. Now is the cheap moment: the bundle id cannot change after the first
TestFlight upload, and no one outside has the app yet.

## What

- **The name.** KW-101. K and W are the letters US call signs start with, which the app looks
  stations up by; 101 is a spot on the FM dial. It is written "KW-101" wherever a person reads it,
  and `KW101` where a hyphen cannot go (project, target, type names, bundle id, keys). The App
  Store name is "KW-101 Radio".
- **The badge.** Printed like a model plate (version A in `2026-12-06-kw-101-badge-mock.png`):
  KW-101 in plain round-ended strokes, as RADIO is drawn today; under it a row of Morse that spells
  RADIO, in place of the underline; the orange needle at the end of the row. The Morse keeps
  standard timing (dot 1, dash 3, 1 between marks, 3 between letters: 45 units in all). The
  artwork stays 64 high with the letters' baseline at 44, so `BadgeView.baseline` does not change.
  There are no script letters and no font.
- **The icon.** Ink ground, KW in cream, the same Morse row under it, the orange needle to the
  right. 1024 square, opaque, square corners.
- **The printed name on the face.** Where the flex header and the flat face print HINGE RADIO
  beside the badge, they print RADIO: the badge says the name, and this is the one place the face
  says "radio" in plain letters. (Claude's call.)
- **VoiceOver.** The badge's label is "KW-101 radio".
- **Words in the app.** "KW-101" replaces "Hinge Radio" on the About card and in the Add sheet's
  "can't play that link" line. The About card's "Lettering" credit goes.
- **Yellowtail goes.** With no script letters left: `App/Resources/Yellowtail-LICENSE.txt`, the
  About card's credit, the paragraph in `NOTICE`, the README's licence sentence, and the release
  checklist's credit line.
- **Inside.** The project, target and scheme are `KW101`; the app type is `KW101App` in
  `App/KW101App.swift`; the bundle id is `com.example.KW101` (the real prefix is still the release
  checklist's item); `CFBundleDisplayName` is "KW-101". The log subsystem, the network queue's
  label, the storage folder and the `.gitignore` line say `KW101`; the User-Agent is `KW101/1.0`;
  the saved-settings keys are `KW101Station` and `KW101Position`; the silent-launch argument is
  `-KW101Muted`.
- **No migration.** A new bundle id starts with an empty container, so nothing is carried over.
  `forgetOldMuting`, `forgetOldBand`, their two keys and their two calls at launch are removed:
  the settings they clear cannot exist under the new id. (Claude's call.)
- **Living documents.** The README (title, text, the `simctl` lines, the licence section),
  `docs/app-review-notes.md`, `docs/release-checklist.md` and `NOTICE` take the new name.
- **Screenshots.** The captures in `docs/check/` that the README links to and that show the badge
  or the name are retaken on the simulator. The others stay as dated captures. (Claude's call.)
- **Kept as it is.** "Hinge" as the word for the hardware (`HingeSource.swift`, the pose notes);
  the dated design notes and plans under `docs/`, which are history; the repository's folder name
  and remote; the owner's simulator device named "Hinge Radio Duo" (the README's one mention of it
  becomes "the iPhone Duo simulator").

## Approaches considered

1. **Rename everything, internals included** (chosen by the owner): nothing is left to explain
   later, and it costs nothing extra before the first upload.
2. Rename only what the public sees: smaller, but the old name stays in the code and the bundle id
   for good.

For the badge, version B (KW in script, the number printed) was drawn too; the owner chose A.
Script capitals with no lowercase are hard to read at the badge's size.

Names looked at and dropped: Rad/io (a radio app called Rad.io exists, and it cannot be said
aloud apart from "radio"); RadioDX (DX means over-the-air distance reception, which the app does
not do); RadioWave and Shortwave (same-name apps and marks; shortwave is also the wrong band);
MyRadio (crowded and generic).

## Before it starts

The working tree has uncommitted work from the TestFlight review (five app files, two documents).
The rename edits the same files, so that work is committed first.

## Left to the builder

- The exact stroke geometry of the letters and figures; the mockup is the guide, not a template.
- How `AppIcon.png` is rendered from the new artwork.
- Which captures need retaking, and how to reach each state on the simulator.
- How VoiceOver reads "KW-101 radio" has to be heard on a phone; if it reads badly, spell the
  label out.

Done means: the project generates and builds with no warnings, the 237 RadioCore tests pass, a
search for "Hinge Radio" and "HingeRadio" finds nothing outside the dated notes and plans, and
fresh captures show the new badge on the flex, flat and standby faces and the About card.

The owner's own steps, outside the code: the trademark search, reserving "KW-101 Radio" in App
Store Connect, registering a web address (`kw101.app` was free on 2026-12-06), and the real
bundle id prefix.
