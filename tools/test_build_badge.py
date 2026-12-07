"""Tests for tools/build_badge.py: the Morse timing and the shape of the two SVGs it writes."""
import re
import unittest

import build_badge


class BuildBadgeTests(unittest.TestCase):
    def test_radio_is_45_units(self):
        marks, total = build_badge.morse_units("RADIO")
        self.assertEqual(total, 45)
        self.assertEqual(marks, [(0, 1), (2, 3), (6, 1), (10, 1), (12, 3), (18, 3), (22, 1),
                                 (24, 1), (28, 1), (30, 1), (34, 3), (38, 3), (42, 3)])

    def test_badge(self):
        svg = build_badge.badge_svg()
        head = svg.split(">", 1)[0]                       # the opening <svg ...> tag
        self.assertIn('height="64"', head)
        self.assertRegex(head, r'viewBox="0 0 [\d.]+ 64"')
        self.assertEqual(svg.count("<rect"), 13)          # the Morse marks, nothing else
        self.assertEqual(svg.count("#FF5B1F"), 1)         # one needle
        self.assertNotIn("<text", svg)                    # strokes, no font
        self.assertNotIn("Yellowtail", svg)
        self.assertIn('data-baseline="44"', svg)          # the letters stand on 44

    def test_letters_stand_on_the_baseline(self):
        svg = build_badge.badge_svg()
        path = re.search(r'<path d="([^"]+)"[^>]*stroke-width="([\d.]+)"', svg)
        d, stroke = path.group(1), float(path.group(2))
        ys = []
        for seg in re.findall(r"[ML][^MLAVZ]*", d):       # the M and L points are x y pairs
            ys.append(float(seg[1:].split()[1]))
        for seg in re.findall(r"V\s*([\d.]+)", d):       # the 0's straight sides
            ys.append(float(seg))
        # the 0's lower arc ends on its V line's y plus its radius
        radii = [float(r) for r in re.findall(r"A([\d.]+) ", d)]
        ink_bottom = max(ys + [v + radii[0] for v in ys[-1:]]) + stroke / 2
        self.assertAlmostEqual(ink_bottom, 44, delta=0.01)

    def test_icon(self):
        svg = build_badge.icon_svg()
        head, body = svg.split(">", 1)
        self.assertIn('width="1024"', head)
        self.assertIn('height="1024"', head)
        ground = body.lstrip().split(">", 1)[0]           # the first element: the ink ground
        self.assertTrue(ground.startswith("<rect"))
        self.assertIn('width="1024"', ground)
        self.assertIn('fill="#161616"', ground)
        self.assertNotIn("rx=", ground)                   # square corners; the system rounds them


if __name__ == "__main__":
    unittest.main()
