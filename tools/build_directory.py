#!/usr/bin/env python3
"""Builds site/stations.json: every licensed US FM station the FCC lists, with a website where Radio Browser knows one.

Usage:
    build_directory.py fetch     download the FCC's nationwide FM list and Radio Browser's US stations
    build_directory.py build     match the two and write the directory

Stations are FCC rows with service FM or FL, status LIC and country US, one per base call sign.
Corrections live in tools/directory-corrections.json.

Downloaded data is untrusted: it is only ever parsed, never executed.
"""
import datetime
import json
import random
import re
import sys
import urllib.request
from pathlib import Path
from urllib.parse import parse_qs, urlsplit

USER_AGENT = "HingeRadio/1.0"
ROOT = Path(__file__).resolve().parent.parent
CACHE = ROOT / "tools" / "cache"
SITE = ROOT / "site"
CORRECTIONS = ROOT / "tools" / "directory-corrections.json"

STREAM_EXTENSIONS = (".mp3", ".aac", ".aacp", ".m3u", ".m3u8", ".pls", ".ogg")
# Streaming companies, aggregators and social media: never a station's own site.
BLOCKED_HOSTS = (
    "amperwave.net", "live365.com", "streamon.fm", "radioking.com", "zeno.fm", "tunein.com",
    "streamtheworld.com", "streamguys1.com", "streamguys.com", "streamguys.org", "audiocdn.com",
    "securenetsystems.net", "maindigitalstream.com", "shoutcast.com", "radio.co",
    "listen2myradio.com", "radionomy.com", "streema.com", "mytuner-radio.com",
    "onlineradiobox.com", "radio-browser.info", "radio.net", "radio.garden",
    "facebook.com", "instagram.com", "twitter.com", "x.com", "youtube.com",
    "radiomast.io", "revma.com", "ihrhls.com", "aiir.com", "radiorethink.com",
    "streamcontrol.net", "radiostationusa.fm",
)
STATE_NAMES = {
    "AL": "Alabama", "AK": "Alaska", "AZ": "Arizona", "AR": "Arkansas", "CA": "California",
    "CO": "Colorado", "CT": "Connecticut", "DE": "Delaware", "FL": "Florida", "GA": "Georgia",
    "HI": "Hawaii", "ID": "Idaho", "IL": "Illinois", "IN": "Indiana", "IA": "Iowa",
    "KS": "Kansas", "KY": "Kentucky", "LA": "Louisiana", "ME": "Maine", "MD": "Maryland",
    "MA": "Massachusetts", "MI": "Michigan", "MN": "Minnesota", "MS": "Mississippi",
    "MO": "Missouri", "MT": "Montana", "NE": "Nebraska", "NV": "Nevada", "NH": "New Hampshire",
    "NJ": "New Jersey", "NM": "New Mexico", "NY": "New York", "NC": "North Carolina",
    "ND": "North Dakota", "OH": "Ohio", "OK": "Oklahoma", "OR": "Oregon", "PA": "Pennsylvania",
    "RI": "Rhode Island", "SC": "South Carolina", "SD": "South Dakota", "TN": "Tennessee",
    "TX": "Texas", "UT": "Utah", "VT": "Vermont", "VA": "Virginia", "WA": "Washington",
    "WV": "West Virginia", "WI": "Wisconsin", "WY": "Wyoming", "DC": "District of Columbia",
    "PR": "Puerto Rico", "VI": "U.S. Virgin Islands", "GU": "Guam", "AS": "American Samoa",
    "MP": "Northern Mariana Islands",
}


def base_call(call):
    """KEXP-FM -> KEXP."""
    return call.strip().upper().split("-")[0]


def title_town(name):
    """SEATTLE -> Seattle, WINSTON-SALEM -> Winston-Salem."""
    return " ".join("-".join(p.capitalize() for p in w.split("-")) for w in name.split())


def parse_fcc_stations(text):
    """Licensed FM and low-power FM rows from the FCC's pipe-separated list, one per base call sign."""
    rows, seen = [], set()
    for line in text.splitlines():
        f = line.split("|")
        if len(f) < 13:
            continue
        if f[3].strip() not in ("FM", "FL") or f[9].strip() != "LIC" or f[12].strip() != "US":
            continue
        try:
            frequency = float(f[2].split()[0])
        except (ValueError, IndexError):
            continue
        call = base_call(f[1])
        if not call or call in seen:
            continue
        seen.add(call)
        rows.append({"call": call, "frequency": frequency,
                     "town": title_town(f[10].strip()), "state": f[11].strip()})
    return rows


def _host(url):
    try:
        return (urlsplit(url).hostname or "").lower()
    except ValueError:
        return ""


def clean_website(homepage, stream_urls):
    """The homepage as an https/http URL, or None when it is a stream, a streaming company or social media."""
    homepage = (homepage or "").strip()
    if not homepage:
        return None
    if "://" not in homepage:
        homepage = "https://" + homepage
    try:
        parts = urlsplit(homepage)
        port = parts.port
    except ValueError:
        return None
    host = (parts.hostname or "").lower()
    if host in ("google.com", "www.google.com"):
        # A Google redirect wraps the real address in ?url=; any other Google page is not a station's site.
        target = parse_qs(parts.query).get("url", [""])[0] if parts.path == "/url" else ""
        return clean_website(target, stream_urls) if target else None
    if host == "www.iheart.com" and parts.path.lower().startswith("/live/"):
        return None
    if parts.scheme not in ("http", "https") or not host or port is not None:
        return None
    if parts.path.lower().endswith(STREAM_EXTENSIONS):
        return None
    if host in {_host(u) for u in stream_urls}:
        return None
    if any(host == b or host.endswith("." + b) for b in BLOCKED_HOSTS):
        return None
    return parts._replace(path=parts.path or "/").geturl()


def website_for(station, directory):
    """The official website of the most-listened Radio Browser entry that is this station, or None."""
    call = re.compile(r"\b%s\b" % re.escape(station["call"]))
    frequency = re.compile(r"(?<![\d.])%s(?![\d])" % re.escape("%.1f" % station["frequency"]))
    state = STATE_NAMES.get(station["state"])
    candidates = [e for e in directory
                  if call.search(e.get("name", ""))
                  and ((state and e.get("state") == state) or frequency.search(e.get("name", "")))]
    candidates.sort(key=lambda e: e.get("clickcount") or 0, reverse=True)
    for e in candidates:
        streams = [u for u in (e.get("url"), e.get("url_resolved")) if u]
        site = clean_website(e.get("homepage", ""), streams)
        if site:
            return site
    return None


def directory_entries(fcc, directory, corrections):
    """FCC stations that have a website, with corrections applied, sorted by state, town, frequency."""
    out = []
    for station in fcc:
        fix = corrections.get(station["call"], {})
        if fix.get("exclude"):
            continue
        if fix.get("website"):
            site = clean_website(fix["website"], [])
        else:
            site = website_for(station, directory)
        if not site:
            continue
        entry = {"call": station["call"], "frequency": station["frequency"],
                 "town": station["town"], "state": station["state"], "website": site}
        if fix.get("listsLinks"):
            entry["listsLinks"] = True
        out.append(entry)
    out.sort(key=lambda e: (e["state"], e["town"], e["frequency"]))
    return out


FCC_URL = "https://transition.fcc.gov/fcc-bin/fmq?list=4&size=9"
RB_SERVERS_URL = "https://all.api.radio-browser.info/json/servers"
RB_PATH = "/json/stations/bycountrycodeexact/US?limit=100000"


def _get(url, timeout):
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(request, timeout=timeout) as response:
        return response.read()


def fetch():
    """Download the FCC list and Radio Browser's US stations into tools/cache/."""
    CACHE.mkdir(parents=True, exist_ok=True)
    try:
        fcc = _get(FCC_URL, 300)
    except Exception as error:
        cached = CACHE / "fcc-all.txt"
        if not cached.exists():
            sys.exit("FCC download failed: %s" % error)
        when = datetime.date.fromtimestamp(cached.stat().st_mtime).isoformat()
        print("FCC download failed (%s); keeping the cached copy from %s" % (error, when), file=sys.stderr)
    else:
        (CACHE / "fcc-all.txt").write_bytes(fcc)
        print("FCC: %d lines" % len(fcc.splitlines()))

    try:
        servers = [s["name"] for s in json.loads(_get(RB_SERVERS_URL, 60)) if s.get("name")]
    except Exception:
        servers = []
    random.shuffle(servers)
    for host in servers[:3] + ["de1.api.radio-browser.info"]:
        try:
            data = _get("https://%s%s" % (host, RB_PATH), 300)
            json.loads(data)
        except Exception as error:
            print("Radio Browser %s failed: %s" % (host, error), file=sys.stderr)
            continue
        (CACHE / "radiobrowser-us.json").write_bytes(data)
        print("Radio Browser: %s, %d bytes" % (host, len(data)))
        return
    sys.exit("Radio Browser download failed on every server")


def build():
    """Match the cached lists and write site/stations.json."""
    fcc_path, rb_path = CACHE / "fcc-all.txt", CACHE / "radiobrowser-us.json"
    if not fcc_path.exists() or not rb_path.exists():
        sys.exit("Caches missing: run `fetch` first")
    fcc = parse_fcc_stations(fcc_path.read_text(encoding="utf-8", errors="replace"))
    directory = json.loads(rb_path.read_text(encoding="utf-8"))
    corrections = json.loads(CORRECTIONS.read_text(encoding="utf-8")) if CORRECTIONS.exists() else {}
    entries = directory_entries(fcc, directory, corrections)
    SITE.mkdir(exist_ok=True)
    out = {"generated": datetime.date.today().isoformat(), "stations": entries}
    (SITE / "stations.json").write_text(json.dumps(out, separators=(",", ":"), ensure_ascii=False) + "\n", encoding="utf-8")
    print("Kept %d stations; dropped %d with no website" % (len(entries), len(fcc) - len(entries)))


if __name__ == "__main__":
    commands = {"fetch": fetch, "build": build}
    if len(sys.argv) != 2 or sys.argv[1] not in commands:
        sys.exit("usage: build_directory.py fetch|build")
    commands[sys.argv[1]]()
