"""Derives the native splash PNGs from the official iQLY logo.

Geometry is never redrawn: the lockup is copied out of
assets/brand/iqly-logo-cream.svg onto a square canvas, so the platform
centering stays what it was for the mark, and rasterised at 4x, which is the
xxxhdpi bucket flutter_native_splash divides down into the others.

The Android 12 canvas is the system's own icon container, 288 dp masked into a
circle, so its lockup is inset to 66% and stays well inside the mask.

Run from the repo root:  python3 tool/gen_splash_assets.py   (needs cairosvg)
"""

from pathlib import Path

import cairosvg

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "assets/brand/iqly-logo-cream.svg"
OUT = ROOT / "assets/splash"

# The logo's own box, in its user units.
NATURAL = (1990, 492)

# (canvas, lockup width, rise), all at 4x: 210 x 52 logical on the classic
# window background and the iOS launch screen, 190 x 47 inside the Android 12
# mask. Each rises 22 dp above the canvas centre, which is where the Dart
# splash draws it (400 of 844), so Flutter's first frame does not move it.
CANVASES = {
    "native-splash.png": (960, 840, 88),
    "native-splash-android12.png": (1152, 760, 88),
}


def canvas(size: int, width: int, rise: int) -> bytes:
    inner = SOURCE.read_text().split(">", 1)[1].rsplit("</svg>", 1)[0]
    height = round(width * NATURAL[1] / NATURAL[0])
    placed = (
        f"translate({(size - width) // 2},{(size - height) // 2 - rise}) "
        f"scale({width / NATURAL[0]})"
    )
    svg = (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}"'
        f' viewBox="0 0 {size} {size}">'
        f'<g transform="{placed}">{inner}</g></svg>'
    ).encode()
    return cairosvg.svg2png(bytestring=svg, output_width=size, output_height=size)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for name, (size, width, rise) in CANVASES.items():
        (OUT / name).write_bytes(canvas(size, width, rise))
        print(f"wrote assets/splash/{name} at {size} x {size}")


if __name__ == "__main__":
    main()
