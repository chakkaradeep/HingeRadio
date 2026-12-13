# The About card, in the AmazeDos shape, with the full dial on it — short design

Written 2026-12-12. Not built yet.

## Why

The owner tried the full dial on the phone and wants two things from the About card (a long press
on the KW-101 badge):

- It should say KW-101 is an Axaily app, the way AmazeDos's About sheet does ("we need similar
  here", from a screenshot of AmazeDos's About).
- Someone who already likes the radio should be able to get the full dial there at any time, not
  only once the radio holds 3 stations.

## Agreed with the owner

- The card follows AmazeDos's About sheet (`~/Dev/AmazeDos/AmazeDos/Views/AboutSheet.swift`): a
  masthead card with the icon, name and version; a headline and a short description; "BUILT BY
  AXAILY" with the studio's paragraphs; outward link rows.
- A buy button for the full dial on the card, whatever the number of stations.
- **The link rows (Rate, Support, Privacy Policy, Terms of Use) are hidden for now.** KW-101 has no
  pages yet and no App Store ID. Each row shows by itself once its address is filled in, as
  AmazeDos does with Rate.
- **The card opens from inside the Add sheet.** No other button anywhere: nothing new on the
  radio's faces.

Everything else below is the writer's call, marked *(call)*.

## What

### How it opens

- **From the Add sheet:** one row at the bottom, under "Need help finding a station?" and drawn
  the same way (a title over a muted line), with a chevron where that row has its arrow out: "About KW-101", and under it "The full dial, and
  who makes the radio". *(call, the words)* It is always there, whatever the number of stations,
  so the full dial can be had before the radio holds 3. A tap opens the card over the Add sheet,
  full height, as the directory opens over it; Done goes back to the Add sheet as it was (the
  link and the station found are kept). A purchase made on the card counts on the Add sheet at
  once: the offer there gives way to Add.
- **The long press on the badge stays** as it is, with its VoiceOver action, and opens the card at
  today's height (the lower half). It is a hidden gesture, not a button, and the one way in that
  does not go through Add. *(call, for the owner to overrule)*

### The card

From top to bottom, in the radio's own colours (`Face`), light only, text styles that grow with
the text-size setting:

1. **Title bar.** "About" and Done, as today's bar (the title was "About the dial"). *(call)*
2. **Masthead.** A rounded card in `Face.shade`: the app icon (a plain image-set copy, since an
   `.appiconset` cannot be shown with `Image`), "KW-101", "Version 1.0 (1)" read from the bundle.
   No illustration: KW-101 has no character art. VoiceOver: "KW-101, version 1.0, build 1". *(call)*
3. **Headline and description: one for the iPhone Duo, one for everything else** (asked by the
   owner: the app is on the iPhone and is coming to the iPad). The card tells them apart by
   `RadioModel.hasHinge`, which turns true at the first hinge reading and only the Duo sends one;
   the faces already go by it. Not the model name: that would need a list of models kept up to
   date. *(call)* Drafts, for the owner to correct: *(call)*
   - Duo: "A pocket radio for a phone that folds." / "Hold the phone half open and KW-101 is a
     pocket radio: the dial above the fold, the speaker and two thumbwheels below. You add the
     stations from their own websites, and a licensed station lands on the dial at its real
     frequency. Your stations stay on your phone."
   - Any other iPhone, and the iPad later: "A pocket radio with a real dial." / "KW-101 is drawn
     like a 1960s pocket radio: the dial on top, the speaker and two thumbwheels below. You add
     the stations from their own websites, and a licensed station lands on the dial at its real
     frequency. Your stations stay on your device."
   - Nothing else on the card differs between the two.
   - This build stays iPhone-only (`TARGETED_DEVICE_FAMILY` 1): making the app run on the iPad is
     its own piece of work, not part of this one.
4. **THE FULL DIAL.** Placed high because on the Duo the card fills only the lower half of the
   inner screen, and anything near the bottom needs a scroll. *(call)*
   - Free: "This radio holds 3 stations. The full dial holds 20, for one payment." Then "Get the
     full dial · <price>", the same ink capsule as at Add, with the same states: off with no price
     until the store answers; "The App Store did not answer." with "Try again"; "Waiting for
     approval…" (button off); "The purchase did not go through. Try again."; a spinner while
     buying; a cancel says nothing. Then " Shared with your family through Family Sharing." when
     the store says so, then "Restore a purchase" with its messages, as today.
   - Bought or restored: the entry turns into "Yours. This radio holds 20 stations." by itself, and
     VoiceOver hears "The full dial is yours. Room for 20 stations." No station is added: there is
     none in hand.
   - The card never brings anything up by itself, and has no free "Replace last station" (that is
     about a station in hand, at Add).
5. **BUILT BY AXAILY.** The heading in a darkened needle orange that reads at small sizes on the
   face colour (≥ 4.5:1). *(call)* The text, AmazeDos's first two paragraphs with the app's name
   changed, and its own last line: *(call)*
   - "KW-101 is created and maintained by Axaily, an independent software studio focused on
     building small, well-considered tools."
   - "Axaily believes good software should feel calm, predictable, and respectful of attention.
     Tools should stay out of the way, do one thing well, and earn their place in your daily
     workflow."
   - "KW-101 reflects that approach: one radio, the stations you choose, and nothing in the way."
6. **STATIONS and STREAMS.** Today's two credits, and "The station names belong to their
   broadcasters. KW-101 is not affiliated with them." Kept as they are: the review notes lean on
   them.
7. **Link rows.** Built and hidden: an `AppInfo` holds the developer name, the version line, an
   App Store ID and the support, privacy and terms addresses, all `nil` today; a row shows only
   when its address is set, and the group shows only when one row does.

Opened from the badge, the card keeps its height (the lower half of the upright fold) and
scrolls; opened from Add, it is full height, as Add is. Either way it goes away when the phone
leaves flex and flat, with the Add sheet.

## Constraints

- Buying works as it does at Add: `FullDial.buy()`, one store call at a time, a purchase goes on if
  the card is closed. `FullDial` itself does not change.
- The Add sheet's offer and its behaviour do not change.
- No new network call: hidden rows open nothing.

## Approaches

1. **Rebuild the card in place, with its own buy button in the Add sheet's look** (chosen, the
   writer's call). The words the two share (waiting, failed, Family Sharing; the terms stay with the Add sheet) move to
   `FullDial` so both read one copy; the Add sheet changes only to read them from there.
2. **One shared offer view for the Add sheet and the card.** The same look by construction, but
   the Add sheet's buy is tied to adding the station in hand (it adds after the purchase, and
   guards on the station already added), so pulling it apart reworks code that works and was
   checked on screen, for little gain.
3. **A buy link on the card that opens the Add sheet.** Does not fit: the offer there needs a
   station found first.

## Docs to bring in line

README (the About card and "Buying happens only on this sheet"), `docs/app-review-notes.md`, and
the release checklist where it names the card. `docs/check/61-about.png` and
`94-about-full-dial.png` retaken.

## Left to the builder

- File and type names; whether `AppInfo` is its own file.
- The exact darkened orange, checked for contrast.
- Tests: what can be tested outside the view (the version line, which rows show for which
  addresses).
