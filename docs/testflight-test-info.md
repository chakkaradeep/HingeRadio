# TestFlight test information

What goes into App Store Connect, TestFlight, Test Information, and into each build's "What to Test". External testers see the beta app description and What to Test; the review notes are for TestFlight App Review only. Each field holds up to 4000 bytes.

## Beta App Description

KW-101 is a pocket radio with a real dial, drawn like a 1960s transistor set. You add the stations yourself, by pasting a stream link from the station's own website, and a licensed FM station lands on the dial at its real frequency. On an iPhone Duo, hold the phone half open: the dial sits above the fold, the speaker and two thumbwheels below. The radio is free and holds 3 stations; the full dial holds 20. No account and no tracking: your stations stay on your phone.

## What to Test, 1.0 (1)

The first build. Please try:

1. Add a station: tap "＋ Add a station" and paste a stream link from a station's website. To start, KEXP in Seattle: https://kexp.streamguys1.com/kexp160.aac
2. Turn the radio on with the volume wheel, and tune between your stations.
3. Lock the phone, or switch to another app: the radio should play on.
4. On an iPhone Duo: half open, open flat, folded shut, and stood as a tent.

Buying the full dial does not work in this build yet. Tell us what breaks or feels wrong with Send Beta Feedback in TestFlight, or take a screenshot in the app.

## Review Notes

KW-101 is an FM-style radio for iPhone, drawn for the iPhone Duo. It ships with no stations and no stream links: the person adds each station by pasting a stream link from the station's own website. The app plays the stream straight from the station and keeps no copy. It has no account, no sign-in, no server of its own and no analytics, and it asks for no permission.

To try it (about a minute):

1. Hold the phone upright. With no stations, the dial says "NO STATIONS YET" and a wide key under the speaker reads "＋ Add a station". Tap it. (On an iPhone Duo, use the half-open pose or lay it open flat. Turned on its side, any iPhone shows a standby face where stations can't be added.)
2. Paste this link in the Stream link field: https://kexp.streamguys1.com/kexp160.aac (KEXP, Seattle, which publishes it for third-party players at kexp.org/streaming-urls).
3. A green lamp says "Plays · AAC, 162 kbps", and the station shows as "KEXP · 90.3 MHz · Seattle". The call sign and town come from the FCC's public list of licensed stations: one call sign is sent to the FCC, nothing about the person.
4. Tap Add. KEXP lands on the dial at 90.3. Roll the volume wheel up, or tap it, to turn the radio on.

"Need help finding a station?" on the Add sheet opens Radio Browser's "Stations near me" page (https://www.radio-browser.info/near), a community-run directory, in an in-app Safari view. The app sends it nothing. If the person taps the page's "Use my location" button, Safari asks first, and the page receives a rounded position; the app never sees it.

The app's only network calls: the link the person pasted, the FCC's public list with one call sign, the App Store (for the in-app purchase), and Radio Browser's page if the person opens it.

In-app purchase: the full dial, product kw101.fulldial, non-consumable. The radio is free and holds 3 stations; the full dial makes room for 20, for one payment, with no subscription. It is room on the radio, not stations or streams. The offer shows in the Add sheet once the radio holds 3 stations, and in About KW-101 (the row at the bottom of the Add sheet). The app never brings it up by itself. The product is not yet set up in App Store Connect for this build, so buying it says "The App Store did not answer."
