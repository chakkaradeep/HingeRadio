"""Builds the badge and icon artwork (Badge.svg, AppIcon.svg): usage build_badge.py OUT_DIR.

Everything is drawn here in plain strokes, with no font. The badge prints KW-101 like a model
plate (capitals 27 tall between stroke centrelines, stroke 4.4, round ends and joins). The ink of
the letters stands on the baseline y 44, so their centrelines stand half a stroke higher. Under
it runs a row of Morse code spelling RADIO, one rounded mark per dot or dash, and an orange
needle stands at the end of the row. The icon is KW in cream on a square ink ground, the same
Morse row under it and a taller needle to the right.

Badge.svg goes to App/Assets.xcassets/Badge.imageset. AppIcon.svg is rendered to the 1024 by 1024
opaque AppIcon.png in App/Assets.xcassets/AppIcon.appiconset (headless Chrome's --screenshot did
it, then the alpha channel was dropped).
"""
import sys

INK, CREAM, NEEDLE = "#161616", "#F3F1EA", "#FF5B1F"
MORSE = {"R": ".-.", "A": ".-", "D": "-..", "I": "..", "O": "---"}

# Printed capitals and figures in a box one unit tall: (width, strokes as (x, y) polylines).
# The 0 is a stadium, drawn apart.
PRINTED = {
    "K": (0.64, [[(0, 0), (0, 1)], [(0.62, 0), (0, 0.6)], [(0.22, 0.4), (0.64, 1)]]),
    "W": (1.16, [[(0, 0), (0.29, 1), (0.58, 0.22), (0.87, 1), (1.16, 0)]]),
    "-": (0.34, [[(0, 0.56), (0.34, 0.56)]]),
    "1": (0.3, [[(0, 0.24), (0.3, 0), (0.3, 1)]]),
    "0": (0.62, None),
}

BASELINE, CAP, STROKE, GAP = 44, 27, 4.4, 0.3


def printed(text, x, color, base=BASELINE, h=CAP, width=STROKE):
    """The lettering as one stroked path from x; returns it and the right edge of the ink."""
    top, d = base - h, ""
    for c in text:
        w, lines = PRINTED[c]
        if lines is None:
            r = w * h / 2
            d += (f"M{x:.2f} {top + r:.2f}A{r:.2f} {r:.2f} 0 0 1 {x + 2 * r:.2f} {top + r:.2f}"
                  f"V{base - r:.2f}A{r:.2f} {r:.2f} 0 0 1 {x:.2f} {base - r:.2f}Z")
        else:
            for line in lines:
                d += "M" + "L".join(f"{x + px * h:.2f} {top + py * h:.2f}" for px, py in line)
        x += (w + GAP) * h
    x -= GAP * h
    path = (f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{width}" '
            f'stroke-linejoin="round" stroke-linecap="round"/>')
    return path, x + width / 2


def morse_units(text):
    """Each mark's start and width in units, and the total: dot 1, dash 3, 1 between marks, 3
    between letters."""
    marks, x = [], 0
    for i, ch in enumerate(text):
        if i:
            x += 3
        for j, m in enumerate(MORSE[ch]):
            if j:
                x += 1
            w = 1 if m == "." else 3
            marks.append((x, w))
            x += w
    return marks, x


def morse_row(x0, x1, y, text, color):
    """The marks of text spread from x0 to x1, centred on y, one unit high and fully rounded."""
    marks, total = morse_units(text)
    u = (x1 - x0) / total
    return "".join(
        f'<rect x="{x0 + a * u:.2f}" y="{y - u / 2:.2f}" width="{w * u:.2f}" height="{u:.2f}" '
        f'rx="{u / 2:.2f}" fill="{color}"/>'
        for a, w in marks
    )


def badge_svg():
    left = 6
    lift = STROKE / 2                           # the centrelines stand this far above the baseline
    letters, right = printed("KW-101", left, INK, base=BASELINE - lift)
    needle_x = right + 8
    row = morse_row(left - STROKE / 2, needle_x - 5, 55 - lift, "RADIO", INK)
    needle = (f'<path d="M{needle_x:.2f} {40 - lift:.2f}V{62 - lift:.2f}" stroke="{NEEDLE}" stroke-width="3.6" '
              f'stroke-linecap="round"/>')
    width = needle_x + 4
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{width:.2f}" height="64" '
            f'viewBox="0 0 {width:.2f} 64">\n'
            f'<g data-baseline="{BASELINE}">{letters}</g>\n{row}\n{needle}\n</svg>\n')


def icon_svg():
    k = 11.5                                    # the badge's units to icon pixels
    letters, right = printed("KW", 0, CREAM)
    row = morse_row(-STROKE / 2, right, 56, "RADIO", CREAM)
    needle = (f'<path d="M{right + 7:.2f} 14V62" stroke="{NEEDLE}" stroke-width="2.4" '
              f'stroke-linecap="round"/>')
    w = (right + 8.2 + STROKE / 2) * k          # the artwork's width, needle included
    x0, y0 = (1024 - w) / 2 + STROKE / 2 * k, 512 - 38 * k
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" '
            f'viewBox="0 0 1024 1024">\n'
            f'<rect width="1024" height="1024" fill="{INK}"/>\n'
            f'<g transform="translate({x0:.1f} {y0:.1f}) scale({k})">{letters}{row}{needle}</g>\n'
            f'</svg>\n')


if __name__ == "__main__":
    out = sys.argv[1]
    with open(out + "/Badge.svg", "w") as f:
        f.write(badge_svg())
    with open(out + "/AppIcon.svg", "w") as f:
        f.write(icon_svg())
