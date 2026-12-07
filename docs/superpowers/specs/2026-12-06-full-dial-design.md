# The full dial: 3 stations free, 20 for one payment — short design

Written 2026-12-06. Not built yet.

## Why

The owner wants KW-101 to earn money on the App Store. There is no cost to cover and no target:
the aim is plain earnings without spoiling the radio.

## Agreed with the owner

- A free radio holds **3 stations**.
- More than 3 is paid: **$2.99**.
- **Family Sharing** is on for the purchase.
- From the option the owner chose: the app stays a free download, and the payment is made
  **once** (not a subscription).
- From the mockups of 2026-12-06 (`.superpowers/full-dial-offer-mock.png`, `-v2`, `-v3`):
  - The offer shows **at Add**, after the link is checked and the station found, not when the
    sheet opens. And it must **not push too hard**.
  - Beside the paid button there is a free one, and it reads **"Replace last station"**. (The
    writer's first draft, "Put it in place of a station" with a list to choose from, was turned
    down.)
  - When the sheet opens there is no separate notice. The note under the link field simply goes
    on, and says the 3 stations there: **"Your radio holds 3 stations. Get the full dial and add
    more."** (The first draft, a second note with the price in it, "doesn't make sense".)

Everything else below is the writer's call, marked *(call)*, for the owner to correct.

## What

### What is sold

- One product, bought once and kept: **the full dial**, room for 20 stations instead of 3. 20 is
  the limit the radio has today (`StationList.limit`), and it does not change.
- It is the radio's room that is sold, never stations or streams. The app "does not own, host or
  license any stream" (`docs/app-review-notes.md`), so no text in the app or on the store says
  "unlock stations", "more stations to listen to" or "premium stations". The words are "the full
  dial", "room for 20 stations" and, as the owner put it, "add more stations": the person adds
  them. *(call)*
- Product ID `kw101.fulldial`, a non-consumable. It does not follow the bundle ID, which is still
  the placeholder `com.example.KW101` and will change. *(call)*
- The price is set in App Store Connect and read from the store. The app shows the store's own
  price text, so "$2.99" is written nowhere in the code and shows in each country's money.

### The rule

- A radio without the full dial may add a station only while it has **fewer than 3**. With the
  full dial the limit is 20, as now.
- **The limit stops adding. It never removes, hides or silences a station.** A radio that has more
  than 3 stations and no full dial (a refund, Family Sharing ended, a TestFlight radio filled
  before this build) keeps every station, and all of them play. It cannot add until it is under 3
  or gets the full dial. *(call)*
- Reading the saved file keeps up to 20 stations whatever the purchase says. Today
  `StationList.decoded(from:)` adds the saved stations back one by one and drops any past the
  limit; if the limit there became 3, a paid radio whose purchase could not be read at launch
  would lose stations 4 to 20 at its next save. So the limit is a value given to `add`, and
  decoding always uses 20.
- Removing a station is free. So is replacing one, which adds none: a free radio can always swap
  a station out.
- **The last station** is the last one in the preset row, which is the one added most recently.
  A station that replaces it takes its place, so it is then the last itself.
- For a radio at its limit (3, or 20), Add decides in this order: a station already on the dial
  says so, as now; a station whose frequency is taken asks "<call sign> is at <frequency>. Replace
  it?", as now, and Replace is free; any other station gets the offer (at 3) or "Your radio is
  full" (at 20). Today the full radio is told so before the frequency is looked at. *(call)*
- Replacing the last station follows the frequency rules of adding: an internet station in the
  new station's way moves to a free spot.
- The rule lives in RadioCore with tests, as the other station rules do: the free limit (3), the
  room for a radio with and without the full dial, `add` refusing at the limit it is given, which
  station is the last, and replacing it.

### The offer

Nothing on the radio's faces changes: no lock, no badge, no banner, and the "＋" key looks and
works as now. The offer is in one place, the Add sheet, for a radio without the full dial that has
3 or more stations. *(call)*

**When the sheet opens** it is the usual sheet. The note under the link field goes on with two
short sentences, in the same ink:

> Most stations list a link for other players on their website, often on a Listen or Streaming
> page. Your radio holds 3 stations. Get the full dial and add more.

- The words are plain text, not a button, and they carry no price. *(call)*
- They show only for a radio at its limit without the full dial; a radio with room does not see
  them. *(call)*

**When the station is found**, where the Add button would be:

```
ON THE DIAL
KEXP · 90.3 MHz · Seattle
Change station

Your radio holds 3 stations. To add KEXP:

(        Get the full dial · $2.99        )
(          Replace last station           )

The full dial holds 20 stations. One payment, no
subscription. Shared with your family through
Family Sharing.

Restore a purchase
```

- The two buttons are the same size. The first is in the sheet's ink, as Add is; the second in
  the shade, as Cancel is.
- **Replace last station** asks first, naming it, as today's Replace does: "Replace RADIOMAST TEST
  with KEXP?" with Replace and Cancel. *(call)* Replace gives KEXP that station's place in the
  preset row, tunes to it and closes the sheet. It costs nothing. To VoiceOver the button names
  the station: "Replace RADIOMAST TEST, the last station".
- The paid button carries the store's price. The Family Sharing sentence shows only when the
  store says the product is shared.
- **While buying:** the button spins and takes no second tap.
- **Bought:** the station found goes on the dial and the sheet closes, as Add does. VoiceOver
  says "The full dial is yours. Room for 20 stations."
- **Cancelled by the person:** nothing changes and nothing is said.
- **Waiting for approval** (Ask to Buy): "Waiting for approval. The dial opens up when the
  purchase is approved." The station is not added and is not kept for later; Replace last station
  is still there. The purchase arrives later, with the sheet open or shut, and the radio takes it
  then.
- **Failed:** "The purchase did not go through. Try again."
- **The store does not answer** (no network, or no product): the paid button is off and shows no
  price, with "The App Store did not answer." and a "Try again" link. Replace last station still
  works, and so does the radio.
- **Restore a purchase** asks the App Store again (it may ask the person to sign in, so only on a
  tap). Found: the offer gives way to the usual Add button. Not found: "No purchase found for
  this Apple Account."
- The messages are announced to VoiceOver as the sheet's other messages are. The rest of the
  sheet (the directory, and the last note on whose the streams are) is as today.
- The message at 20 stations stays: "Your radio is full. Remove a station first."

### The About card

One more entry, after Streams, so the purchase can be seen and restored at any time, not only at
the limit: *(call)*

- Without the full dial: "THE FULL DIAL. This radio holds 3 stations. The full dial holds 20, for
  one payment." with "Restore a purchase".
- With it: "THE FULL DIAL. Yours. This radio holds 20 stations."

Buying happens on the Add sheet only.

### Knowing whether the full dial is owned

- StoreKit 2, on the phone, with no server of ours and no account of ours. The app asks the store
  for the person's current entitlements at launch and listens for changes for as long as it runs
  (a purchase approved later, a refund, Family Sharing starting or ending).
- Only a transaction the system has verified counts, and one that was revoked does not.
- A family member's shared purchase counts the same as the buyer's own.
- The last answer is kept on the phone, so an owner opening the Add sheet a moment after launch,
  or offline, is not shown the offer. The store's answer corrects it. *(call)*
- No analytics, no receipt sent anywhere, nothing about the person leaves the phone because of
  this. Apple handles the payment.

### Testing without the store

- A StoreKit configuration file in the repository holds the one product (non-consumable, $2.99,
  Family Sharing on), for runs from Xcode and for tests.
- Debug builds only: a launch argument pins the answer to "owned" or "free" without asking the
  store, for the simulator captures and for the owner's phone. The phone is signed with the
  wildcard profile, and the store has no product for that bundle ID, so there the offer would
  otherwise only ever say the store did not answer. A Release build does not contain the
  argument. *(call)*
- The purchase path (buy, already owned at launch, refund, Ask to Buy approved later) is run by
  tests with StoreKit's test session, not only by hand. This needs a test target for the app,
  which the project does not have yet.

### Words to bring up to date

- `docs/app-review-notes.md`: what the full dial is; where the offer shows; **four** stream links
  for the reviewer, three to fill the radio and a fourth to reach the offer (KEXP's is there;
  three more are needed, each one a link its station publishes for other players, checked in the
  Add sheet); and the network paragraph, which says the app's only calls are to the stream, the
  FCC and Radio Browser, gains the App Store.
- `README.md`: the limit of 3, the full dial and Replace last station under "Adding a station",
  the same network sentence under "The streams", and the tests.
- `docs/release-checklist.md`, new lines: the Paid Apps agreement, tax and bank details in App
  Store Connect (nothing can be sold without them); the product `kw101.fulldial` made there as a
  non-consumable at $2.99, with its name and description in the agreed words; Family Sharing
  switched on for it (Apple does not let it be switched off again); a screenshot of the offer for
  the product's review; the product sent for review together with the app's first version; the
  privacy policy's network sentence; buying, restoring and Ask to Buy tried in TestFlight, which
  needs the real bundle ID (a wildcard ID cannot sell); and "Price" becomes "the app is free; the
  full dial is $2.99".
- App Privacy stays "Data Not Collected": the app keeps only a yes or no on the phone.

## Not in this

- A subscription, ads, a tip jar, a paid download.
- A second product, or a price in between (5 or 10 stations).
- A trial of the full dial.
- Choosing which station to replace from the offer. It is the last one; any other is removed
  with a long press on its key, as today.
- Any change to what a free radio can do apart from the number of stations: every pose, both
  dials, the lock screen and internet stations are free.

## Must not happen

- A station lost, hidden or silenced because of the purchase.
- Pressure. The app never brings the offer up by itself and never asks again once the sheet is
  closed. No exclamation marks, no countdown, no "limited" or "only" wording, no asking twice in
  one visit to the sheet.
- The paid way shown without the free way beside it.
- Words that sell stations or streams.

## Approaches considered

1. **3 free, one payment for the full dial** (chosen by the owner). People pay after the radio
   has proved itself, and only those who want a fourth station.
2. **A paid download.** No purchase code at all, but people would pay first and then meet an
   empty radio and a link to hunt for.
3. **Free with a tip jar.** Earns the least by far.

Ads and a subscription were dropped before these: the app promises no tracking, and there is no
service that goes on costing.

Where the offer shows, within 1: when the Add sheet opens at the limit (the writer's first
draft), or at Add, after the station is found (chosen by the owner from the mockup, with "don't
push too hard"). At Add sells better, since the person has a station in hand. Its fault, a price
met after the work, is eased by the words under the link field, which say the radio holds 3 and
that there is a full dial to get, and by the free button beside the paid one.

## Left to the builder

- The names of the new types and files, and who owns the purchase object (the app, or the radio
  model).
- The name of the debug launch argument and of the key that keeps the last answer.
- The three extra stream links for the review notes: found, checked in the Add sheet, and shown
  to the owner before they go in the notes.
- Whether XcodeGen's scheme can carry the StoreKit configuration for runs from Xcode, and how the
  app's test target is added to `project.yml`.
