#!/usr/bin/env python3
"""Generates the synthetic sample comic pages in samples/ and their expected panels.

The pages are simple drawings (no copyrighted art): black-bordered panels on a white page,
with some doodles inside, white speech bubbles, and a page number in the margin.
samples/manifest.json lists every page's expected panel rects in left-to-right and
right-to-left reading order (plus any known failures); Tests/PanelDetectionTests/SamplePageTests.swift checks them.

Usage: python3 scripts/make-samples.py      (needs Pillow: pip install pillow)
"""
import json
import os
import random

from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "samples")
SIZE = 1200
BORDER = 6


def panel(draw, rng, x, y, w, h):
    """Draws one bordered panel with simple contents. Returns its outer rect."""
    draw.rectangle([x, y, x + w - 1, y + h - 1], fill="white", outline="black", width=BORDER)
    inner = (x + BORDER + 10, y + BORDER + 10, x + w - BORDER - 11, y + h - BORDER - 11)
    # Ground line, a few shapes, and a white speech bubble with a black outline.
    gy = inner[3] - (inner[3] - inner[1]) // 4
    draw.line([inner[0], gy, inner[2], gy], fill=(60, 60, 60), width=3)
    for _ in range(3):
        r = rng.randint(15, max(16, min(w, h) // 8))
        cx = rng.randint(inner[0] + r, max(inner[0] + r, inner[2] - r))
        cy = rng.randint(inner[1] + r, max(inner[1] + r, gy - r))
        shade = rng.choice([(90, 90, 90), (150, 150, 150), (40, 40, 40)])
        draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=shade)
    bw, bh = (inner[2] - inner[0]) // 3, (inner[3] - inner[1]) // 6
    bx, by = inner[0] + 4, inner[1] + 4
    draw.ellipse([bx, by, bx + bw, by + bh], fill="white", outline="black", width=3)
    return {"x": x, "y": y, "width": w, "height": h}


def page_number(draw, n):
    # Small mark in the bottom margin; must not be detected as a panel.
    draw.rectangle([SIZE // 2 - 12, SIZE - 30, SIZE // 2 + 12, SIZE - 14], fill="black")
    draw.text((SIZE // 2 - 3, SIZE - 28), str(n), fill="white")


def make(name, number, layout):
    rng = random.Random(name)
    img = Image.new("RGB", (SIZE, SIZE), "white")
    draw = ImageDraw.Draw(img)
    rects = [panel(draw, rng, *r) for r in layout["panels"]]
    page_number(draw, number)
    img.save(os.path.join(OUT, name + ".png"), optimize=True)
    return {
        "file": name + ".png",
        "description": layout["description"],
        "leftToRight": [rects[i] for i in layout["ltr"]],
        "rightToLeft": [rects[i] for i in layout["rtl"]],
        # Directions the detector currently gets wrong, with the tracking issue. Tests expect them to fail.
        "knownIssues": layout.get("known_issues", {}),
    }


M, G = 40, 30  # page margin and gutter
H = (SIZE - 2 * M - G) // 2          # half height / width
T = (SIZE - 2 * M - 2 * G) // 3      # third

PAGES = [
    ("page_01_grid_2x2", {
        "description": "Four equal panels in a 2x2 grid.",
        "panels": [(M, M, H, H), (M + H + G, M, H, H), (M, M + H + G, H, H), (M + H + G, M + H + G, H, H)],
        "ltr": [0, 1, 2, 3], "rtl": [1, 0, 3, 2],
    }),
    ("page_02_tall_left", {
        "description": "A tall panel on the left spanning two stacked panels on the right.",
        "panels": [(M, M, H, 2 * H + G), (M + H + G, M, H, H), (M + H + G, M + H + G, H, H)],
        "ltr": [0, 1, 2], "rtl": [1, 2, 0],
        "known_issues": {"rightToLeft": "https://github.com/Autoshi-k/comics-reshape/issues/6"},
    }),
    ("page_03_three_tiers", {
        "description": "Three tiers: one wide panel, then two panels, then three panels.",
        "panels": [
            (M, M, SIZE - 2 * M, T),
            (M, M + T + G, H, T), (M + H + G, M + T + G, H, T),
            (M, M + 2 * (T + G), T, T), (M + T + G, M + 2 * (T + G), T, T), (M + 2 * (T + G), M + 2 * (T + G), T, T),
        ],
        "ltr": [0, 1, 2, 3, 4, 5], "rtl": [0, 2, 1, 5, 4, 3],
    }),
    ("page_04_splash", {
        "description": "A single full-page splash panel.",
        "panels": [(M, M, SIZE - 2 * M, SIZE - 2 * M - 40)],
        "ltr": [0], "rtl": [0],
    }),
]

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    manifest = [make(name, i + 1, layout) for i, (name, layout) in enumerate(PAGES)]
    with open(os.path.join(OUT, "manifest.json"), "w") as f:
        json.dump({"pages": manifest}, f, indent=2)
        f.write("\n")
    print("Wrote", len(manifest), "pages to", os.path.relpath(OUT))
