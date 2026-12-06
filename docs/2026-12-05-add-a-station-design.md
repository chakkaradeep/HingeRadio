# Add a station: a radio that ships empty

Hinge Radio today ships 55 stations with their stream links in four city bands, and HERE finds more stations around the phone and their streams from NPR and Radio Browser. None of those streams is licensed to the app, so it cannot go on the App Store (guideline 5.2.3 asks for each broadcaster's written permission). The owner wants it on the App Store for anyone.

This makes Hinge Radio a radio that ships with no stations and no stream links. People add the stations they want, from the link each station publishes on its own website. A small website of ours helps them find those websites. The app never supplies a stream.

Agreed with the owner on 2026-12-05, from the mockups "empty-radio-mock" and "add-station-flow-mock" (in the git-ignored `.superpowers/` folder).

## Why

- **Ship on the App Store.** The app plays only links the person added, taken from the station's own website. The app's role is the same as a browser's or VLC's, with no catalogue of its own for App Review to ask permission for.
- **Keep the radio.** Adding stations should feel like setting favourites on a car radio: a dial with a needle and a row of preset buttons, not a list of links.

## Goals

- A first launch shows a blank radio with one thing to do: add a station.
- Adding a station takes a pasted link. The app checks that it plays, works out which FM station it is, and puts it on the dial at its frequency.
- "Need help finding a station?" opens our directory website, which lists stations and links to their **official websites only**.
- The stations a person adds appear in two ways at once: on the dial at their real frequency (A), and in a preset row in the order added (B).

## Non-goals

- **Shipping any station or stream.** Not even a starter. One comes back only if a station gives written permission for its stream to be included, kept on file for App Review.
- **Finding stations automatically.** HERE goes, along with location and the NPR and Radio Browser lookups in the app.
- **AM and internet-only stations** in this version. The dial is FM, 88 to 108, and a station's place on it comes from its FCC licence. A stream with no FM licence behind it gets a clear message. (This narrows a call made in conversation, where internet-only stations were to sit past 108 marked WEB. That needs a second kind of dial position for one case; it waits for a later version.)
- **Plain `http://` streams.** iOS blocks them unless each host is allowed by name, and hosts can no longer be known in advance. Allowing all media over http (`NSAllowsArbitraryLoadsForMedia`) is a later decision, because App Review asks why.
- **Renaming and reordering presets.** Later.
- **Stream links on the directory site**, or play buttons, or station logos.

## Anti-goals

- The app or the site offering, suggesting or pre-filling a stream link. That makes the app a stream catalogue again.
- The site linking to a streaming company's page instead of the station's own website.
- Sending anything about the person to the directory site: no location, no list of their stations.

## Approaches considered

**How the stations a person adds sit on the radio:**

1. **Bands by town:** each station on its town's band, internet-only stations on a WEB band. Keeps the band switch, avoids clashes on one frequency. The owner preferred one growing list.
2. **One band, growing like favourites (chosen),** shown two ways: A, on the dial at the real frequency; B, a preset row in the order added. The owner placed B where the band switch is today.

**The empty state:**

1. **A blank dial of your own (chosen):** no stations at all until the person adds one.
2. **The dial stays, silent:** nearby stations shown as hollow dots, each waiting for a stream. Dropped: it needs location and a station list, and the owner wants nothing shipped.

**The directory:**

1. **Our own static site (chosen):** stations and their official websites, built from the FCC list and the websites Radio Browser lists, cleaned and hand-corrected. We control the "official websites only" rule.
2. **Radio Browser's own site:** well kept, but it lists stream links and plays them, which the owner ruled out.

## Design

### What goes

- `App/Resources/Stations.json`, the four city bands, and the station builder's output step (the FCC and Radio Browser downloads in `tools/build_stations.py` are reused by the directory builder).
- HERE: `App/Here/` (Locator, HereSearch, HereCache, StationFinder), the location usage strings and `NSLocationDefaultAccuracyReduced`, the `HERE_CONDITION` build setting, and the RadioCore parts that only HERE uses (Here, HerePlan, Hunt, Sweep, the radius FCC search, the NPR and Radio Browser lookups in StreamSources). Their tests go with them.
- The plain-http host exceptions in `project.yml` and the test that keeps them in step with the station file.
- `BandSwitch`, replaced by the preset row.

What stays: the poses and faces, the dial, `DialTape`, the tuning and volume wheels, locking, the "dead station" handling, the noise between stations, the lock screen and Control Center, and the About card.

### The stations a person adds

- One ordered list, at most **20** stations, in the order added. Saved to the app's Application Support folder, not Caches: iOS empties Caches when space runs low, and this list is the person's own.
- Each station keeps its call sign (without "-FM"), the name shown (the call sign), its licence town, its frequency, and its stream link.
- **One station per frequency and per call sign.** Adding KEXP twice says it's already on the dial. Adding a second station at 90.3 says which station is there and offers to replace it.
- At 20 stations, the Add sheet says the radio is full and to remove one first.
- The rules (adding, refusing, replacing, removing, the cap, reading and writing the file) live in RadioCore with tests, as the station file does today.

### The radio, empty

- **Half-open (flex):** the dial shows its scale with no dots and "No stations yet". The name and its line are empty, the frequency is dimmed, the power lamp works as now, and tuned stays dark. The preset row holds a single wide "＋ Add a station".
- **Fully open (flat):** the tall dial the same way, with the same preset row.
- **Book and the outer screen:** "No stations yet" where the name goes, and "Open the radio to add one" on the line under it. Adding happens only where the preset row is; the outer screen is too small for the sheet.
- Wheels: volume works; tuning moves the needle over an empty dial, with noise, as between stations today.

### The dial (A)

- Stations sit at their real frequency, as now.
- **Half-open:** dots only, no names on the glass, as today and as in the mockups. The preset row right below names every station, and `DialScale` already spreads crowded dots, so 20 fit. *(Builder's-check call: the first draft said this dial would use `DialTape`, which only matters once names are on the glass.)*
- **Fully open:** the tall dial and its tape, unchanged, with up to 20 names.

### The preset row (B)

- In the place of the band switch on the half-open plate and on both fully open layouts.
- One position per station, in the order added, each labelled with its call sign. The knob sits on the station playing and slides when another is tapped, as the band knob does now; tapping a preset tunes the dial to it.
- When the needle is between stations, the knob rests on none (it is hidden or empty; the builder picks, keeping the row's look).
- "＋" ends the row and opens the Add sheet.
- When the row is wider than its space, it scrolls sideways and keeps the playing station in view.
- **Removing:** a long press on a preset offers "Remove KEXP", confirmed. A VoiceOver action does the same.
- VoiceOver reads the row as a picker of stations, as it reads the bands today, and "Add a station" as a button.

### Book and the outer screen

- Unchanged in layout. The tuning wheel steps through the person's stations by frequency, as it steps through a band now.

### Lock screen and Control Center

- Next and previous step through the stations in preset order, like skipping between favourites. The wheels stay by frequency, since they tune. *(Builder's-check call.)*

### Adding a station

The Add sheet opens from "＋". It holds a stream link field with a Paste button, a short note, and "Need help finding a station?" at the foot.

1. **Paste.** Use the system paste button, so iOS does not ask permission to read the clipboard. Typing or editing the link also works. Leading and trailing spaces and line breaks are trimmed.
2. **Check the link.** The app requests it, follows redirects, and decides:
   - **A stream** (`audio/mpeg`, `audio/aac`, `audio/aacp`, or HLS `application/vnd.apple.mpegurl` / `application/x-mpegurl`), over https after any redirects: it plays. Shown as "Plays · AAC, 160 kbps" where the stream says its bitrate.
   - **A playlist file** (`.pls`, `.m3u`, or a `audio/x-scpls` / `audio/x-mpegurl` answer): read it and try its entries in order; the first https entry that plays is the stream kept.
   - **A web page** (`text/html`): "That's a web page, not a stream. Look for a Listen or Streaming page on the station's website."
   - **Plain http**, after redirects: "This stream isn't secure (http), and iOS won't play it."
   - **No answer within 8 seconds, or an error:** "That link didn't answer. Check it and try again." The Add button stays off.
3. **Find the station.** Read the stream's `icy-name` header, if it sends one ("KEXP 90.3 FM" gives KEXP and 90.3). Ask the FCC about that call sign (`fmq?call=KEXP`, the same pipe-separated answer HERE reads today) and take its licensed main station, full-power (`FM`) or low-power (`FL`), with status `LIC`; not a booster (`FS`) or translator (`FX`). *(Builder's-check call: low-power FM stations are FM stations and many stream from their own sites; today's parser keeps `FM` only.)* If the frequency in the name and the FCC's disagree, the FCC's wins.
4. **If no call sign is found**, or the FCC doesn't know it, the sheet asks "Which station is this?" with a call sign field, and looks that up. A call sign the FCC has no FM licence for gets: "Hinge Radio can only add FM stations for now."
5. **Confirm.** An "On the dial" card shows the station, its frequency and town, e.g. "KEXP · 90.3 MHz · Seattle". "Change station" goes back to the call sign field. **Add** puts it on the dial and at the end of the preset row, and tunes to it.
6. **Several at once** ("Paste several…" in the mockup) is not in this version.

The FCC call goes to the FCC only, carries only the call sign, and is never logged with anything about the person.

### "Need help finding a station?"

- Opens the directory site in a Safari view inside the app (`SFSafariViewController`), so the person can follow a station's website, copy its link and come back.
- The address is a constant in the app. It carries no query: no location, no stations.

### The directory site

- **What it shows:** US FM stations with a known official website: call sign, frequency, town and state, and a link to the station's own website. Search by town or call sign. Nothing else: no stream links, no players, no logos.
- **Where the data comes from:** the FCC's public FM list (licensed main stations, full-power and low-power, as the Add flow counts them) for call signs, frequencies and towns; Radio Browser's `homepage` field for websites, matched by call sign; and a corrections file for websites checked by hand. The 55 websites in today's station file are the first corrections.
- **Cleaning:** drop a website whose host is a streaming company or directory (for example amperwave.net, live365, streamon, radioking, zeno, tunein) or the same host as a stream. A station with no website left is not listed.
- **Optional note per station,** from the corrections file only: "Lists links for other players", when someone has checked the station's site.
- **Built by** a Python script in `tools/` using only the standard library, as the station builder is, reusing its FCC and Radio Browser downloads. It writes static files: HTML, CSS, a JSON of stations, and a small script for search. No framework, no third-party scripts, no cookies, no analytics.
- **Hosted on** GitHub Pages, deployed by a GitHub Actions workflow from a `site/` folder at the repository's root. The generated files are committed there, so each refresh is a reviewable diff, and `docs/` is never published. The owner sets Settings → Pages → Source to "GitHub Actions". Until there's a custom domain (the owner's call, any time), the address is the repository's default Pages address. *(Builder's-check call.)*
- **Credits** on the page: the FCC list, Radio Browser (for websites), and the line that station names belong to their broadcasters.
- **Kept fresh** by re-running the script; when and how often is the owner's call.

### The About card

- **Stations:** "Stations you add are looked up in the FCC's public list of licensed stations, which gives their frequency and town."
- **Streams:** "You add the streams, from each station's own website. Hinge Radio plays them from the station and keeps no copy."
- The Radio Browser and town credits go (the app no longer uses them). The lettering credit and the affiliation line stay.

### Where the radio opens

- With stations: on the station it was left on, as `BandMemory` does now for the band and needle.
- A station that was removed, or a remembered position from the old bands: opens on the first station.
- Upgrading from today's build: the old bands and HERE's saved dials are ignored; the radio opens empty.

### App Review

- The review notes say the app ships with no stations, explain the Add flow, and give one link the reviewer can paste to try it: a station's own published link (KEXP publishes its links "for third party platforms such as VLC, Apple Music, Spotify, Sonos"). The link goes in the notes, never in the app.

### README and docs

- Rewrite "The streams", "The stations", the HERE sections, "Stations on plain http" and the poses descriptions where they mention bands, to describe the radio that ships empty, the Add flow and the directory site.
- The line "It is not on the App Store, and it is not meant to be" changes, since the owner now means to ship it.
- New screenshots in `docs/check/`: empty half-open and flat faces, the Add sheet in each state, the preset row with a few stations, the directory site.

## The mockups

The mockups show the look and feel. Where they differ from this document, this document wins: the preset row ending in "＋" replaces the standalone "Add a station" button and the BAND switch reading MINE, and the directory is searched by town or call sign, never by location ("Seattle area" in the mockup is a search result, not a guess at where the person is).

## Left to the builder

- Sizes, spacing and animation, kept to the mockups and the radio's existing look.
- How the knob shows "between stations".
- The directory page's exact layout and search behaviour, within "static, no stream links, no tracking".
- Which streaming-company hosts are dropped, beyond the examples, as the data shows them.
- The order of the work, except that the directory site's address must exist before the app's link to it is final.
