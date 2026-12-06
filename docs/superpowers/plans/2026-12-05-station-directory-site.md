# Station Directory Site Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A static website, published with GitHub Pages, that lists US FM stations with their frequency, town and **official website only**, searchable by town or call sign, so the app's "Need help finding a station?" has somewhere to send people.

**Architecture:** A standard-library Python script, `tools/build_directory.py`, downloads the FCC's nationwide FM list and Radio Browser's US stations, keeps licensed main stations, finds each one's website, drops websites that belong to streaming companies, applies hand corrections, and writes `site/stations.json`. Hand-written `site/index.html`, `site/style.css` and `site/app.js` load that JSON and search it in the browser. A GitHub Actions workflow publishes `site/`.

**Tech Stack:** Python 3 standard library (`unittest`), plain HTML/CSS/JavaScript, GitHub Actions (`actions/configure-pages`, `actions/upload-pages-artifact`, `actions/deploy-pages`).

**Spec:** `docs/2026-12-05-add-a-station-design.md` (section "The directory site").

## Global Constraints

- Python standard library only, as `tools/build_stations.py` is. Downloaded data is untrusted: parsed, never executed.
- **The site never shows or ships a stream link,** a player, a play button, or a station logo. `site/stations.json` holds exactly the keys `call`, `frequency`, `town`, `state`, `website`, and optionally `listsLinks`.
- A website is used only if it is `http` or `https` and its host is not a streaming company, a directory, social media, or the same host as one of that station's streams.
- Stations: FCC rows with service `FM` (full-power) or `FL` (low-power), status `LIC`, country `US`. Not `FS`, `FX`, `FA`, `FB`, `FR`. One entry per base call sign (`KEXP-FM` → `KEXP`).
- No third-party scripts, fonts, cookies, analytics or trackers on the site. Every asset path is relative.
- The site never asks for location. Search is by call sign, town or state, typed by the person.
- Page credits: the FCC's public FM list, Radio Browser (for websites), and "Station names belong to their broadcasters. Hinge Radio is not affiliated with them."
- `docs/` is never published. Only `site/` is.
- HTTP User-Agent for downloads: `HingeRadio/1.0`.
- Never write the owner's device UDID, Team ID or location into any committed file.

## Review Focus

1. **A call sign that is also a word** (KING, KISS, WILD, KOOL): a Radio Browser entry named "Kings Radio" must not give KING its website. Expected: a match needs the call sign as a whole word **and** either the same state or the station's frequency in the name. Test in Task 2.
2. **A "homepage" that is really the stream** (same host as the entry's `url`/`url_resolved`, or a path ending `.mp3`, `.aac`, `.m3u`, `.pls`, or a `:port`): expected dropped. Test in Task 2.
3. **A homepage written without a scheme** (`www.kexp.org`): expected `https://www.kexp.org/`… only if it parses to a host; anything else dropped. Test in Task 2.
4. **The FCC's several rows for one station** (main plus boosters, or two FM rows): expected one entry, from the first `FM`/`FL` `LIC` row. Test in Task 1.
5. **Search that finds nothing, or a query with odd case and spaces** (" seattle ", "kexp"): expected case- and space-insensitive results, and a plain "No stations match" line. Checked in Task 3's browser step.

---

### Task 1: Read the FCC list

**Files:**
- Create: `tools/build_directory.py`
- Create: `tools/test_build_directory.py`

**Interfaces:**
- Produces: `parse_fcc_stations(text: str) -> list[dict]`, each `{"call": str, "frequency": float, "town": str, "state": str}`; `base_call(call: str) -> str`; `title_town(name: str) -> str`.

- [ ] **Step 1: Write the failing tests**

```python
# tools/test_build_directory.py
import os, sys, unittest
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_directory as bd

def fcc_row(call, freq, service, status="LIC", city="SEATTLE", state="WA", country="US"):
    f = [""] * 38
    f[1] = "%-12s" % call; f[2] = "%s  MHz " % freq; f[3] = "%-3s" % service
    f[9] = "%-7s" % status; f[10] = "%-25s" % city; f[11] = state; f[12] = country
    return "|".join(f)

class ParseFCCTests(unittest.TestCase):
    def test_keeps_full_and_low_power_licences_once_each(self):
        text = "\n".join([
            fcc_row("KEXP-FM", "90.3", "FM"), fcc_row("KEXP-FM", "90.3", "FS"),
            fcc_row("KMGP-LP", "101.1", "FL", city="SEATTLE"),
            fcc_row("K261AB", "100.1", "FX"), fcc_row("KNEW", "99.9", "FM", status="CP"),
            fcc_row("CBUF", "97.7", "FM", country="CA"), fcc_row("KEXP-FM", "90.3", "FM"),
        ])
        rows = bd.parse_fcc_stations(text)
        self.assertEqual([(r["call"], r["frequency"]) for r in rows], [("KEXP", 90.3), ("KMGP", 101.1)])
        self.assertEqual(rows[0]["town"], "Seattle")
        self.assertEqual(rows[0]["state"], "WA")

    def test_skips_lines_that_are_not_rows(self):
        self.assertEqual(bd.parse_fcc_stations("<html>maintenance</html>\n\n|short|row|"), [])

    def test_base_call(self):
        self.assertEqual(bd.base_call("KEXP-FM"), "KEXP")
        self.assertEqual(bd.base_call("kmgp-lp"), "KMGP")

    def test_title_town(self):
        self.assertEqual(bd.title_town("SEATTLE"), "Seattle")
        self.assertEqual(bd.title_town("WINSTON-SALEM"), "Winston-Salem")
        self.assertEqual(bd.title_town("ST. PAUL"), "St. Paul")
```

- [ ] **Step 2: Run the tests to see them fail**

Run: `python3 -m unittest tools/test_build_directory.py -v`
Expected: FAIL, `ModuleNotFoundError: No module named 'build_directory'`.

- [ ] **Step 3: Implement in `tools/build_directory.py`**

A module docstring in the style of `tools/build_stations.py` (usage: `fetch`, `build`). Constants: `ROOT`, `CACHE = ROOT/"tools"/"cache"`, `SITE = ROOT/"site"`, `CORRECTIONS = ROOT/"tools"/"directory-corrections.json"`, `USER_AGENT = "HingeRadio/1.0"`.
`parse_fcc_stations`: split each line on `|`; skip lines with fewer than 13 fields; keep `f[3].strip() in ("FM", "FL")`, `f[9].strip() == "LIC"`, `f[12].strip() == "US"`; frequency is the first number of `f[2]` (skip the row on `ValueError`); one row per `base_call`, first seen wins; town is `title_town(f[10].strip())`. `title_town` capitalises each word and each hyphenated part. The order returned is the order seen.

- [ ] **Step 4: Run the tests to see them pass**

Run: `python3 -m unittest tools/test_build_directory.py -v`
Expected: 4 tests, OK.

- [ ] **Step 5: Commit**

```bash
git add tools/build_directory.py tools/test_build_directory.py
git commit -m "Directory: read the FCC's licensed FM and low-power FM stations"
```

### Task 2: Find each station's official website

**Files:**
- Modify: `tools/build_directory.py`
- Modify: `tools/test_build_directory.py`
- Create: `tools/directory-corrections.json`

**Interfaces:**
- Consumes: `parse_fcc_stations`, `base_call` (Task 1).
- Produces: `clean_website(homepage: str, stream_urls: list[str]) -> str | None`; `website_for(station: dict, directory: list[dict]) -> str | None` (directory entries are Radio Browser objects with `name`, `homepage`, `url`, `url_resolved`, `state`, `clickcount`); `directory_entries(fcc: list[dict], directory: list[dict], corrections: dict) -> list[dict]` returning entries shaped exactly `{"call", "frequency", "town", "state", "website"}` plus `"listsLinks": True` only when a correction says so; sorted by state, then town, then frequency.

- [ ] **Step 1: Write the failing tests**

```python
def rb(name, homepage, url="https://ice.example-stream.net/live.mp3", state="Washington", clicks=0):
    return {"name": name, "homepage": homepage, "url": url, "url_resolved": url,
            "state": state, "clickcount": clicks}

KEXP = {"call": "KEXP", "frequency": 90.3, "town": "Seattle", "state": "WA"}
KING = {"call": "KING", "frequency": 98.1, "town": "Seattle", "state": "WA"}

class WebsiteTests(unittest.TestCase):
    def test_clean_website_rules(self):
        s = ["https://kexp.streamguys1.com/kexp160.aac"]
        self.assertEqual(bd.clean_website("https://www.kexp.org/", s), "https://www.kexp.org/")
        self.assertEqual(bd.clean_website("www.kexp.org", s), "https://www.kexp.org/")
        self.assertIsNone(bd.clean_website("https://kexp.streamguys1.com/", s))        # same host as a stream
        self.assertIsNone(bd.clean_website("https://player.amperwave.net/123", s))      # streaming company
        self.assertIsNone(bd.clean_website("https://www.facebook.com/kexp", s))         # social media
        self.assertIsNone(bd.clean_website("http://example.org:8000/", s))              # a port: a stream server
        self.assertIsNone(bd.clean_website("https://example.org/live.m3u", s))
        self.assertIsNone(bd.clean_website("ftp://example.org/", s))
        self.assertIsNone(bd.clean_website("", s))

    def test_call_sign_must_be_a_whole_word_with_state_or_frequency(self):
        directory = [rb("Kings Radio", "https://kings.example.org/"),
                     rb("KING 98.1 Classical", "https://www.king.org/", state="")]
        self.assertEqual(bd.website_for(KING, directory), "https://www.king.org/")
        self.assertIsNone(bd.website_for(KING, [rb("KING FM", "https://other.example.org/", state="Texas")]))

    def test_most_listened_entry_wins(self):
        directory = [rb("KEXP 90.3", "https://a.example.org/", clicks=3),
                     rb("KEXP Seattle", "https://www.kexp.org/", clicks=900)]
        self.assertEqual(bd.website_for(KEXP, directory), "https://www.kexp.org/")

    def test_entries_apply_corrections_and_drop_stations_without_a_website(self):
        corrections = {"KING": {"website": "https://www.king.org/"},
                       "KEXP": {"listsLinks": True},
                       "KUOW": {"exclude": True}}
        fcc = [KING, KEXP, {"call": "KUOW", "frequency": 94.9, "town": "Seattle", "state": "WA"},
               {"call": "KNON", "frequency": 89.3, "town": "Dallas", "state": "TX"}]
        directory = [rb("KEXP 90.3", "https://www.kexp.org/"), rb("KUOW 94.9", "https://www.kuow.org/")]
        out = bd.directory_entries(fcc, directory, corrections)
        self.assertEqual([e["call"] for e in out], ["KEXP", "KING"])
        self.assertEqual(out[0], {"call": "KEXP", "frequency": 90.3, "town": "Seattle", "state": "WA",
                                  "website": "https://www.kexp.org/", "listsLinks": True})
        self.assertNotIn("listsLinks", out[1])
        for e in out:
            self.assertLessEqual(set(e), {"call", "frequency", "town", "state", "website", "listsLinks"})
```

- [ ] **Step 2: Run the tests to see them fail**

Run: `python3 -m unittest tools/test_build_directory.py -v`
Expected: FAIL with `AttributeError: module 'build_directory' has no attribute 'clean_website'`.

- [ ] **Step 3: Implement**

`clean_website`: strip; add `https://` when there is no scheme; parse with `urllib.parse.urlsplit`; reject non-http(s), no host, any explicit port, a path ending in `.mp3 .aac .aacp .m3u .m3u8 .pls .ogg`, a host equal to (or a subdomain of the registrable part of) any stream URL's host, and any host ending in an entry of `BLOCKED_HOSTS`. Return the URL with a path of at least `/`.
`BLOCKED_HOSTS` (a tuple constant, extend as the data shows): `amperwave.net, live365.com, streamon.fm, radioking.com, zeno.fm, tunein.com, streamtheworld.com, streamguys1.com, streamguys.com, streamguys.org, audiocdn.com, securenetsystems.net, maindigitalstream.com, shoutcast.com, radio.co, listen2myradio.com, radionomy.com, streema.com, mytuner-radio.com, onlineradiobox.com, radio-browser.info, radio.net, radio.garden, facebook.com, instagram.com, twitter.com, x.com, youtube.com`. Do **not** block `iheart.com` or `audacy.com`: their station subdomains are the stations' official sites.
`website_for`: candidates are entries whose name holds the call sign as a whole word (case-insensitive, `\b`), and whose `state` equals the station's state name, or whose name holds the station's frequency (`90.3`). A `STATE_NAMES` dict maps the two-letter codes (50 states, DC, PR, VI, GU, AS, MP) to Radio Browser's full names. Highest `clickcount` first; the first that `clean_website` accepts wins.
`directory_entries`: per station, a correction's `exclude` drops it; a correction's `website` (passed through `clean_website` with no streams) replaces the search; `listsLinks: true` is added only from corrections. Stations with no website are left out.

- [ ] **Step 4: Seed `tools/directory-corrections.json`**

From `App/Resources/Stations.json`, one entry per station: key `base_call(callSign)`, value `{"website": homepage}`. Add `"listsLinks": true` for KEXP and KNKX only (both stations' own pages list links for other players: kexp.org/streaming-urls, knkx.org/streaming-links). Keys sorted, 2-space indent, trailing newline. A one-off script is fine; don't commit it.

- [ ] **Step 5: Run the tests to see them pass**

Run: `python3 -m unittest tools/test_build_directory.py -v`
Expected: 8 tests, OK.

- [ ] **Step 6: Commit**

```bash
git add tools/build_directory.py tools/test_build_directory.py tools/directory-corrections.json
git commit -m "Directory: each station's official website, never a streaming company's"
```

### Task 3: Download, build, and the site itself

**Files:**
- Modify: `tools/build_directory.py`
- Create: `site/index.html`, `site/style.css`, `site/app.js`, `site/stations.json` (generated)

**Interfaces:**
- Consumes: `parse_fcc_stations`, `directory_entries` (Tasks 1-2).
- Produces: commands `python3 tools/build_directory.py fetch` (writes `tools/cache/fcc-all.txt` and `tools/cache/radiobrowser-us.json`) and `python3 tools/build_directory.py build` (writes `site/stations.json`).

- [ ] **Step 1: Implement `fetch` and `build`**

`fetch`: FCC nationwide list `https://transition.fcc.gov/fcc-bin/fmq?list=4&size=9` (about 38,000 lines, a minute or two; timeout 300 s). Radio Browser: discover servers from `https://all.api.radio-browser.info/json/servers`, shuffle, try up to three, then `de1.api.radio-browser.info`; path `/json/stations/bycountrycodeexact/US?limit=100000`; check it parses as JSON before saving. Exit non-zero with a clear message when either fails.
`build`: read both caches (clear message if missing: "run `fetch` first"), load corrections, `directory_entries`, write `site/stations.json` as `{"generated": "<YYYY-MM-DD>", "stations": [...]}`, compact (`separators=(",", ":")`), trailing newline. Print the count kept and the count dropped for want of a website.

- [ ] **Step 2: Run it**

Run: `python3 tools/build_directory.py fetch && python3 tools/build_directory.py build`
Expected: both caches written; build prints several thousand stations kept. Check: `python3 -c "import json;d=json.load(open('site/stations.json'));print(len(d['stations']));print([s for s in d['stations'] if s['call'] in ('KEXP','KING','KNKX')])"` shows KEXP with `https://www.kexp.org/` and `listsLinks: true`, KING with `https://www.king.org/`.

- [ ] **Step 3: Write the page**

`site/index.html`: `<title>Find a station · Hinge Radio</title>`, a viewport meta tag, `style.css` and `app.js` (deferred), no other assets. Copy, exactly:
- Heading: "Find your station"
- Under it: "Search by call sign, town or state. Each result links to the station's own website, where most stations list a link for other players, often on a Listen or Streaming page."
- Search field placeholder: "Call sign, town or state"
- Result row: call sign (bold), frequency + " MHz", "Town, ST", and a link "Official site ↗" (`rel="noopener"`, opens in the same tab so the in-app browser's Back works); plus "· lists links for other players" when `listsLinks`.
- Empty search: "Type a call sign, town or state."
- No match: "No stations match."
- Footer: "Stations and frequencies: the FCC's public FM list. Websites: Radio Browser and our own checks. Station names belong to their broadcasters. Hinge Radio is not affiliated with them."

`site/app.js`: fetch `stations.json` (relative path) once; on input, normalise the query (trim, lower case, collapse spaces) and show up to 50 matches: call sign starting with the query first, then town or state matches; nothing until at least 2 characters. No other network calls, no storage.
`site/style.css`: the radio's colours (`#F3F1EA` background, `#161616` ink, `#6A675F` muted, `#FF5B1F` accent for links on hover), system font stack, readable at 320 pt wide, text sizes in `rem` so the browser's text size applies.

- [ ] **Step 4: Check it in a browser**

Run: `python3 -m http.server 8765 --directory site` (in the background), open `http://localhost:8765/` in the built-in browser. Check "kexp" (one row, KEXP 90.3, Seattle, WA, official site link, the note), " seattle " (several rows), "zz" ("No stations match."), and an empty field. Check `view-source` and the network list: no request but `index.html`, `style.css`, `app.js`, `stations.json`. Stop the server by its pid.

- [ ] **Step 5: Commit**

```bash
git add tools/build_directory.py site/
git commit -m "Directory: the find-your-station page, built from the FCC and Radio Browser"
```

### Task 4: Publish with GitHub Pages, and document it

**Files:**
- Create: `.github/workflows/pages.yml`
- Modify: `README.md` (new section "The station directory", after "The stations"; the test count line under "## Tests")

**Interfaces:**
- Produces: the published address, `https://<owner>.github.io/HingeRadio/`, which the app plan's `DirectoryLink.url` uses.

- [ ] **Step 1: Write the workflow**

Triggers: `push` to `main` with `paths: ["site/**", ".github/workflows/pages.yml"]`, and `workflow_dispatch`. Permissions: `contents: read`, `pages: write`, `id-token: write`. Concurrency group `pages`, `cancel-in-progress: false`. One job on `ubuntu-latest` with environment `github-pages`: `actions/checkout@v4`, `actions/configure-pages@v5`, `actions/upload-pages-artifact@v3` with `path: site`, `actions/deploy-pages@v4`. Nothing builds in CI: the committed `site/` is published as it is.

- [ ] **Step 2: Check the workflow parses**

Run: `python3 -c "import sys;print(open('.github/workflows/pages.yml').read())" | head -40` and read it against Step 1; if `actionlint` is installed, run `actionlint .github/workflows/pages.yml` (expected: no output).

- [ ] **Step 3: README**

Add "The station directory": what it is for (the app's "Need help finding a station?"), what it lists and never lists, where the data comes from, how to rebuild (`fetch`, `build`), the corrections file's keys (`website`, `listsLinks`, `exclude`, `note`; `note` ignored by the build), and how it is published (the workflow; the owner sets Settings → Pages → Source to "GitHub Actions" once). Update the tools test count to include the new tests.

- [ ] **Step 4: Run every tools test**

Run: `python3 -m unittest discover -s tools`
Expected: all pass (19 existing + 8 new).

- [ ] **Step 5: Commit**

```bash
git add .github/workflows/pages.yml README.md
git commit -m "Directory: publish site/ with GitHub Pages"
```

- [ ] **Step 6: Hand-off note for the owner**

Pushing is the owner's call. After they push and switch Pages to "GitHub Actions", the workflow publishes; confirm the address loads and that searching "kexp" works there before the app plan's link is made final.
