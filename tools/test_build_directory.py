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
