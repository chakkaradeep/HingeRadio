# KW-101: release checklist

A living list. Tick a line when it is done; add the date or a link where it helps. TestFlight comes first; the App Store release list after it is the one to keep adding to.

Started 2026-12-06, from the review in `docs/2026-12-06-testflight-performance-review.md`.

## 1. Before the first TestFlight upload

These block the upload itself.

- [ ] Apple Developer Program membership is active, and the team ID is known.
- [x] A real bundle ID replaces `com.example.KW101`: `com.axaily.kw101` (tests `com.axaily.kw101.tests`), in `project.yml` and the README's `simctl launch` lines (2026-12-12). It cannot be changed after the first upload.
- [x] Signing: automatic, from `Config/Signing.xcconfig`, which reads the team from the git-ignored `Config/Signing.local.xcconfig`, so the public repository carries no team (2026-12-12).
- [x] The app record exists in App Store Connect: "KW-101 Radio", English (U.S.), `com.axaily.kw101`, SKU `kw101`, Apple ID 6846634714 (2026-12-12).
- [ ] The Paid Apps agreement is accepted, and the tax and bank details are filled in. Without them the full dial cannot be sold, or tried in TestFlight.
- [ ] The product exists in App Store Connect: ID `kw101.fulldial`, non-consumable, $2.99, display name "The Full Dial", description "Room for 20 stations on your radio." It needs the real bundle ID.
- [ ] Family Sharing is switched on for that product. It cannot be switched off again once it is on.
- [x] Version and build numbers come from `MARKETING_VERSION` (1.0) and `CURRENT_PROJECT_VERSION` (1) in `project.yml` (2026-12-12). The build number goes up on every upload.
- [x] `ITSAppUsesNonExemptEncryption` is `false` in `Info.plist` (the app uses only the system's HTTPS), so builds do not wait on "Missing Compliance" (2026-12-12).
- [x] `CFBundleDisplayName` is "KW-101" (2026-12-06).
- [x] The launch screen has the face's colour (`UILaunchScreen` with `UIColorName` `LaunchBackground`, #F3F1EA), so launch does not flash white before the cream face (2026-12-12).
- [ ] The full dial, run once from Xcode (its scheme carries the store file) and seen on screen: buy (the payment sheet comes up and goes down, the Add sheet is still there, and the station is added); Ask to Buy, approved and declined; a refund from Xcode's transaction manager; and restore. None of this has been seen on screen yet.
- [x] Archive the Release build for a device, export it for App Store Connect and upload it: 1.0 (1), uploaded 2026-12-12 to the app record "KW-101 Radio" (Apple ID 6846634714), signed with Apple Distribution and the profile "iOS Team Store Provisioning Profile: com.axaily.kw101". The next upload needs `CURRENT_PROJECT_VERSION` raised to 2.
- [x] TestFlight test information is filled in from `docs/testflight-test-info.md`: the beta app description, feedback email support@axaily.com, the review contact, short review notes (the full `docs/app-review-notes.md` is over the 4000-byte limit), no sign-in, and What to Test for 1.0 (1) with the KEXP link (2026-12-12). No privacy policy URL was needed to submit.
- [ ] Internal testers first (no review): the group "Internal" has the account holder as its tester and 1.0 (1) Ready to Test; it takes builds uploaded from Xcode automatically (2026-12-12).
- [ ] External testers: the group "Public", open to anyone with no tester limit, public link https://testflight.apple.com/join/UbhbDBAZ. 1.0 (1) was submitted for Beta App Review on 2026-12-12; the link lets nobody join until it is approved. Later builds of the same version usually skip the review.

## 2. To check on a real phone during TestFlight

None of these can be seen on the simulator. The README's "not yet seen on a phone" list has more detail.

- [ ] Background audio: the radio plays on with the phone locked and with another app in front.
- [ ] The lock screen card, its artwork, and play, pause, next and previous.
- [ ] Interruptions: a call, an alarm and Siri pause the radio and give it back.
- [ ] Headphones unplugged, and Bluetooth headphones switched off, switch the radio off.
- [ ] Switching on with Bluetooth headphones connected: how long the screen freezes (review finding 3).
- [ ] Battery over an hour of listening, locked and unlocked (Settings, Battery; Xcode Organizer's Energy pane once builds have run a few days).
- [ ] The screen staying awake while the radio is on: decide whether that is wanted (review finding 2).
- [ ] 120 frames a second on the wheels and the glides; haptics and the tick and click sounds.
- [ ] The full dial, in TestFlight, with a sandbox or test account: buy, restore and Ask to Buy, each tried once. This needs the real bundle ID and the product in App Store Connect. Until then, none of them has run against the real store (the tests use a local store file). A refund is tried from Xcode (section 1): a sandbox refund needs an in-app refund request sheet, which the app does not have.
- [ ] Pay for the full dial with the phone half open, and check the Add sheet does not close under the payment sheet. Leaving flex or flat closes it, and the purchase would then complete with no station added and nothing said.
- [ ] With VoiceOver on, buy the full dial and hear "The full dial is yours".
- [ ] Wi-Fi to mobile data and back, Low Data Mode, and no network at all.
- [ ] An iPhone with no hinge, and an iPad running the iPhone app: App Review may use either.
- [ ] VoiceOver, Reduce Motion, Switch Control, and the largest text sizes on the two sheets.
- [ ] After a week of TestFlight use: launch time, hang rate, energy and crashes in Xcode Organizer.

## 3. For the App Store release

### Pages on the web

- [ ] Register the web address `kw101.app` (it was unregistered on 2026-12-06).
- [ ] A website with a support page. The Support URL is required; a Marketing URL is optional.
- [ ] Decide whether to rename the repository and its remote, which still carry the app's first name, before the store listing goes public.
- [ ] A privacy policy page, at a public URL (required for every app). What it has to say: no account, no analytics, no tracking, no data collected by us. The app's only network calls are to the stream link the person pasted (that station's server sees their IP address, as any player's would), to the FCC's public list with one call sign, to the App Store, at every launch to ask whether the full dial is owned and for its price, and when the person buys or restores it (Apple handles the payment; the app has no account or sign-in of its own), and to Radio Browser's "Stations near me" page if they open it. That page is Radio Browser's, shown in Safari inside the app: if the person taps its "Use my location" button and allows it, Safari gives the page their location and the page sends Radio Browser a position rounded to about 1 km. The app never sees it. The station list, the dial position and one yes or no (whether the full dial is owned) stay on the phone, and go into the phone's own backup.
- [ ] Terms of use. Apple's standard licence applies unless a custom one is given. Decide whether to write a short one: the person is responsible for the streams they add; station names belong to their broadcasters; KW-101 is not affiliated with them. The Add sheet already carries a short notice of the first point; it is not a substitute for terms.
- [ ] The station directory site, if it ships with the release (`docs/superpowers/plans/2026-12-05-station-directory-site.md`).
- [ ] The privacy policy and the terms can be reached from inside the app (the About card). Its link rows are hidden until their addresses are set in `App/AppInfo.swift` (`supportURL`, `privacyURL`, `termsURL`, and `appStoreID` for Rate): set them, update `AboutTests.noAddressNoRows` (its `#expect(AppInfo.links.isEmpty)` fails on purpose once one is set), and check each row shows and opens its page.

### App Store Connect: privacy and legal

- [ ] App Privacy answers: "Data Not Collected", matching `App/PrivacyInfo.xcprivacy` (no tracking, no collected data types). It stays so with the full dial: Apple handles the payment, and the app keeps only a yes or no on the phone.
- [ ] The privacy manifest still lists every required-reason API the code uses (today: user defaults, system uptime). Check again before each release.
- [ ] Content rights: the app plays third-party streams the person adds. Answer the content-rights question truthfully, and keep the reasoning in the review notes (the app ships with no stations and no stream links; guideline 5.2).
- [ ] Export compliance: exempt (HTTPS only).
- [ ] Age rating questionnaire. The app plays whatever stream the person adds and opens a web directory in an in-app browser, so expect a rating above the lowest.
- [ ] The name. Run the trademark search for "KW-101 Radio" and reserve it in App Store Connect.
- [ ] Apple's trademark rules for saying "iPhone Duo" in the name, subtitle and screenshots.
- [ ] Credits and licences: the FCC's public list, Radio Browser.
- [ ] EU distribution: trader status declared, if the app is offered there.

### App Store Connect: the listing

- [ ] Name, subtitle, description, keywords, promotional text, copyright line.
- [ ] The description says plainly that this is internet radio with an FM-style dial, not an FM tuner, and that the person adds their own stations.
- [ ] Category (Music, probably) and a second one if wanted.
- [ ] Screenshots in every size App Store Connect asks for, the iPhone Duo's included; `docs/check/` has raw captures to start from. An app preview video is optional, and a good way to show the poses.
- [ ] Price and the countries it is offered in. The app is free; the full dial is $2.99. The FCC lookup covers US stations only; internet stations work anywhere.
- [ ] Apple-silicon Macs and Apple Vision Pro: decide whether the app is offered there. The build allows both (`SUPPORTS_MAC_DESIGNED_FOR_IPHONE_IPAD` and `SUPPORTS_XR_DESIGNED_FOR_IPHONE_IPAD` are `YES`), and App Store Connect offers an iPhone app on both unless that is turned off under Pricing and Availability. Neither has a hinge, and the app was never run on either.
- [ ] A screenshot of the full dial's offer (the Add sheet at 3 stations; `docs/check/91-full-dial-offer.png` is a start) is added to the product in App Store Connect, for its review.
- [ ] The product is sent for review with the app's first version.
- [ ] If the app is offered on Mac or Vision Pro, one purchase is tried there. On Vision Pro, `Product.purchase()` is marked unavailable in the SDK, so a failure there is to be expected: it would need SwiftUI's `PurchaseAction`, or the app is not offered on Vision Pro.
- [ ] Accessibility labels on the product page: claim only what was checked on a phone.
- [ ] App Review information: contact details, and `docs/app-review-notes.md` brought up to date (it carries the sample KEXP link, and the line for three more links that must be filled in, since the reviewer needs four stations to reach the offer). No sign-in is needed.

### The build

- [ ] Every open finding in the TestFlight review is fixed or decided against.
- [ ] Section 2 is ticked off on a real iPhone Duo.
- [ ] The 258 RadioCore tests and the 22 `KW101Tests` pass, and the Release build has no warnings.
- [ ] The README's screenshots and the About card match what ships.
- [ ] The About card, from "About KW-101" at the bottom of the Add sheet and from a long press on the badge: buy the full dial on it (the payment sheet comes up and goes down, the card is still there, and the entry turns to "Yours. This radio holds 20 stations.").

### After release

- [ ] A phased release, or all at once: decide.
- [ ] Someone reads the support email.
- [ ] Crashes, hangs, energy and launch time watched in Xcode Organizer for the first weeks.
