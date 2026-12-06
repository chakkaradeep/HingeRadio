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

    def test_only_an_identical_stream_host_is_rejected(self):
        self.assertEqual(bd.clean_website("https://www.kexp.org/", ["https://stream.kexp.org/x"]),
                         "https://www.kexp.org/")
        self.assertIsNone(bd.clean_website("https://radio.example.org/", ["https://radio.example.org/live"]))

    def test_call_sign_must_be_upper_case_in_the_name(self):
        kiss = {"call": "KISS", "frequency": 99.5, "town": "Seattle", "state": "WA"}
        self.assertIsNone(bd.website_for(KING, [rb("King County Transit Radio", "https://transit.example.org/")]))
        self.assertIsNone(bd.website_for(kiss, [rb("Kiss the Sky", "https://sky.example.org/")]))
        self.assertEqual(bd.website_for(KING, [rb("KING 98.1 Classical", "https://www.king.org/")]),
                         "https://www.king.org/")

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


class NullClickcountTests(unittest.TestCase):
    def test_null_clickcount_does_not_crash(self):
        entries = [rb("KEXP 90.3", "https://www.kexp.org/", clicks=None),
                   rb("KEXP Seattle", "https://kexp.example.com/", clicks=5)]
        kexp = {"call": "KEXP", "frequency": 90.3, "town": "Seattle", "state": "WA"}
        self.assertEqual(bd.website_for(kexp, entries), "https://kexp.example.com/")
        self.assertEqual(len(bd.directory_entries([kexp], entries, {})), 1)


class FetchTests(unittest.TestCase):
    def setUp(self):
        import tempfile, pathlib, unittest.mock as mock
        self.mock = mock
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.cache = pathlib.Path(self.tmp.name) / "cache"
        patcher = mock.patch.object(bd, "CACHE", self.cache)
        patcher.start()
        self.addCleanup(patcher.stop)

    def fake_get(self, url, timeout):
        if url == bd.FCC_URL:
            raise OSError("HTTP Error 403: Forbidden")
        if url == bd.RB_SERVERS_URL:
            return b'[{"name": "rb1.example"}]'
        return b'[{"name": "KEXP 90.3"}]'

    def test_failed_fcc_download_keeps_cached_copy_and_continues(self):
        import io, contextlib
        self.cache.mkdir()
        (self.cache / "fcc-all.txt").write_text("cached list")
        err = io.StringIO()
        with self.mock.patch.object(bd, "_get", self.fake_get), contextlib.redirect_stderr(err), \
                contextlib.redirect_stdout(io.StringIO()):
            bd.fetch()
        self.assertEqual((self.cache / "fcc-all.txt").read_text(), "cached list")
        self.assertIn("FCC download failed", err.getvalue())
        self.assertIn("keeping the cached copy", err.getvalue())
        self.assertTrue((self.cache / "radiobrowser-us.json").exists())

    def test_failed_fcc_download_without_cache_exits(self):
        import io, contextlib
        with self.mock.patch.object(bd, "_get", self.fake_get), contextlib.redirect_stdout(io.StringIO()):
            with self.assertRaises(SystemExit) as caught:
                bd.fetch()
        self.assertIn("FCC download failed", str(caught.exception))
        self.assertFalse((self.cache / "radiobrowser-us.json").exists())

class PlatformWebsiteTests(unittest.TestCase):
    S = ["https://ice.example-stream.net/live.mp3"]

    def test_streaming_platform_hosts_are_blocked(self):
        self.assertIsNone(bd.clean_website("https://radiomast.io/", self.S))
        self.assertIsNone(bd.clean_website("https://rcs.revma.com/abc", self.S))
        self.assertIsNone(bd.clean_website("https://revma.ihrhls.com/zc123", self.S))
        for host in ("aiir.com", "radiorethink.com", "streamcontrol.net", "radiostationusa.fm"):
            self.assertIsNone(bd.clean_website("https://%s/x" % host, self.S))

    def test_google_redirect_is_unwrapped_and_cleaned(self):
        wrapped = "https://www.google.com/url?sa=t&url=https://www.bentonvilleradio.com/"
        self.assertEqual(bd.clean_website(wrapped, self.S), "https://www.bentonvilleradio.com/")
        self.assertIsNone(bd.clean_website("https://www.google.com/url?url=https://radiomast.io/", self.S))
        self.assertIsNone(bd.clean_website("https://www.google.com/url?sa=t", self.S))

    def test_other_google_pages_dropped_but_sites_google_kept(self):
        self.assertIsNone(bd.clean_website("https://www.google.com/search?q=wnlb", self.S))
        self.assertIsNone(bd.clean_website("https://google.com/", self.S))
        self.assertEqual(bd.clean_website("https://sites.google.com/view/wnlb", self.S),
                         "https://sites.google.com/view/wnlb")

    def test_iheart_player_pages_dropped_station_subdomains_kept(self):
        self.assertIsNone(bd.clean_website("https://www.iheart.com/live/kiis-1234/", self.S))
        self.assertEqual(bd.clean_website("https://kiisfm.iheart.com/", self.S), "https://kiisfm.iheart.com/")

