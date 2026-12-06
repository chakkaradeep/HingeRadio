#!/usr/bin/env python3
"""Builds site/stations.json: every licensed US FM station the FCC lists, with a website where Radio Browser knows one.

Usage:
    build_directory.py fetch     download the FCC's nationwide FM list and Radio Browser's US stations
    build_directory.py build     match the two and write the directory

Stations are FCC rows with service FM or FL, status LIC and country US, one per base call sign.
Corrections live in tools/directory-corrections.json.

Downloaded data is untrusted: it is only ever parsed, never executed.
"""
import re
from pathlib import Path
from urllib.parse import urlsplit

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
    call = re.compile(r"\b%s\b" % re.escape(station["call"]), re.IGNORECASE)
    frequency = re.compile(r"(?<![\d.])%s(?![\d])" % re.escape("%.1f" % station["frequency"]))
    state = STATE_NAMES.get(station["state"])
    candidates = [e for e in directory
                  if call.search(e.get("name", ""))
                  and ((state and e.get("state") == state) or frequency.search(e.get("name", "")))]
    candidates.sort(key=lambda e: e.get("clickcount", 0), reverse=True)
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
