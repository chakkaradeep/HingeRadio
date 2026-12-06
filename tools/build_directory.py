#!/usr/bin/env python3
"""Builds site/stations.json: every licensed US FM station the FCC lists, with a website where Radio Browser knows one.

Usage:
    build_directory.py fetch     download the FCC's nationwide FM list and Radio Browser's US stations
    build_directory.py build     match the two and write the directory

Stations are FCC rows with service FM or FL, status LIC and country US, one per base call sign.
Corrections live in tools/directory-corrections.json.

Downloaded data is untrusted: it is only ever parsed, never executed.
"""
from pathlib import Path

USER_AGENT = "HingeRadio/1.0"
ROOT = Path(__file__).resolve().parent.parent
CACHE = ROOT / "tools" / "cache"
SITE = ROOT / "site"
CORRECTIONS = ROOT / "tools" / "directory-corrections.json"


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
