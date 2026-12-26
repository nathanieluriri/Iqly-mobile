"""Draws the notification posters for pushes that carry no cover image.

Each is an official illustration from assets/illustrations on a brand ground,
centred so both the 2:1 poster and a centre square crop hold the figure.
Colours are the generated design tokens.

Run from the repo root:  python3 tool/gen_notification_art.py
(needs cairosvg and pillow)
"""

import io
import math
import random
import re
from pathlib import Path

import cairosvg
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
ART = ROOT / "assets/illustrations"
OUT = ROOT / "assets/notifications"
WIDTH, HEIGHT = 1200, 600

# name: (illustration, its height, ground, halo, confetti, stands on the edge)
POSTERS = {
    "poll": ("figure-point", 540, "purple300", "purple100", ("orange500", "purple900", "neutral0"), True),
    "brief": ("figure-thinker", 540, "orange100", "neutral0", ("orange500", "purple700", "purple300"), True),
    "activation": ("figure-reach", 540, "emerald100", "neutral0", ("orange500", "emerald500", "purple700"), True),
    "won": ("figure-cheer", 560, "orange500", "orange100", ("purple900", "neutral0", "purple300"), True),
    "results": ("trophy", 400, "amber100", "neutral0", ("orange500", "purple700", "amber500"), False),
    "deadline": ("bell", 380, "orange100", "neutral0", ("orange500", "purple900", "purple300"), False),
    "referral": ("figure-gift", 430, "purple100", "neutral0", ("orange500", "purple700", "purple300"), False),
    "support": ("figure-caller", 420, "blue100", "neutral0", ("orange500", "purple700", "purple300"), False),
    "security": ("card", 260, "purple100", "neutral0", ("purple700", "orange500", "purple300"), False),
    "payout": ("figure-sender", 420, "purple100", "neutral0", ("orange500", "purple700", "purple300"), False),
    "paid": ("wallet", 380, "emerald100", "neutral0", ("emerald500", "orange500", "purple700"), False),
    "returned": ("figure-shrug", 520, "amber100", "neutral0", ("orange500", "purple700", "amber500"), True),
}


def primitives() -> dict[str, str]:
    source = (ROOT / "lib/theme/tokens.g.dart").read_text()
    block = source.split("class IqPrimitives", 1)[1].split("\n}", 1)[0]
    return {
        name: f"#{value}"
        for name, value in re.findall(r"const (\w+) = Color\(0xFF(\w{6})\)", block)
    }


def confetti(name: str, colours: tuple[str, ...], tokens: dict[str, str]) -> str:
    pick = random.Random(name)
    marks = []
    for side in (-1, 1):
        for row in range(5):
            x = 600 + side * pick.uniform(345, 560)
            y = 70 + row * 115 + pick.uniform(-28, 28)
            colour = tokens[colours[len(marks) % len(colours)]]
            turn = pick.uniform(0, 180)
            size = pick.uniform(17, 27)
            shape = (
                f'<circle r="{size / 1.6:.1f}" fill="{colour}"/>',
                f'<rect x="{-size:.1f}" y="-6" width="{size * 2:.1f}" height="12" rx="6" fill="{colour}"/>',
                f'<path d="M{-size:.1f} 0q{size / 2:.1f} {-size:.1f} {size:.1f} 0t{size:.1f} 0" fill="none" '
                f'stroke="{colour}" stroke-width="9" stroke-linecap="round"/>',
            )[len(marks) % 3]
            marks.append(f'<g transform="translate({x:.1f} {y:.1f}) rotate({turn:.1f})">{shape}</g>')
    return "".join(marks)


def halo(name: str, colour: str) -> str:
    pick = random.Random(f"{name} halo")
    phase = pick.uniform(0, math.tau)
    points = []
    for i in range(72):
        angle = i * math.tau / 72
        radius = 272 + 12 * math.sin(3 * angle + phase) + 7 * math.sin(5 * angle)
        points.append(f"{600 + radius * math.cos(angle):.1f},{310 + radius * math.sin(angle):.1f}")
    return f'<polygon points="{" ".join(points)}" fill="{colour}"/>'


def illustration(name: str, height: int, stands: bool) -> str:
    source = (ART / f"{name}.svg").read_text()
    left, top, box_width, box_height = map(
        float, re.search(r'viewBox="([^"]+)"', source).group(1).split()
    )
    inner = source.split(">", 1)[1].rsplit("</svg>", 1)[0]
    raster = Image.open(io.BytesIO(cairosvg.svg2png(source.encode(), scale=2)))
    x0, y0, x1, y1 = (v / 2 for v in raster.getbbox())
    scale = min(height / (y1 - y0), 520 / (x1 - x0))
    x = 600 - scale * (x0 + x1) / 2
    y = HEIGHT - scale * y1 + 2 if stands else 305 - scale * (y0 + y1) / 2
    return (
        f'<g transform="translate({x:.2f} {y:.2f}) scale({scale:.4f}) '
        f'translate({-left} {-top})">{inner}</g>'
    )


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    tokens = primitives()
    for name, (art, height, ground, light, colours, stands) in POSTERS.items():
        svg = (
            f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" '
            f'width="{WIDTH}" height="{HEIGHT}" viewBox="0 0 {WIDTH} {HEIGHT}" fill="none">'
            f'<rect width="{WIDTH}" height="{HEIGHT}" fill="{tokens[ground]}"/>'
            f"{halo(name, tokens[light])}{confetti(name, colours, tokens)}"
            f"{illustration(art, height, stands)}</svg>"
        )
        image = Image.open(io.BytesIO(cairosvg.svg2png(svg.encode()))).convert("RGB")
        image.quantize(64, dither=Image.Dither.NONE).save(OUT / f"{name}.png", optimize=True)


if __name__ == "__main__":
    main()
