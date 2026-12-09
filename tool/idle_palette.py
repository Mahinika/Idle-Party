"""Idle Party shared palette: one list of colours for tiles, chrome and icons.

The Dart side is lib/ui/idle_palette.dart. test/idle_palette_test.dart checks
that both files list the same colours in the same order, so change them
together.

Built around the LPC heroes: the warm ink, skin, leather and gold come from
the colours that cover most of the shipped LPC frames
(assets/custom/char/*/lpc/). Every hue has a short dark-to-light ramp so a
16 px tile keeps its shading after it is snapped. Zones get their own tone by
leaning on one ramp (cave blue, lava red, crypt green), not by new colours.
"""
from __future__ import annotations

# (name, hex). Order is dark to light inside each ramp.
PALETTE: list[tuple[str, str]] = [
    # Warm greys: ink, stone, ash, parchment (UI surfaces and rock).
    ("ink", "#141012"),
    ("night", "#26201f"),
    ("stone", "#3c3533"),
    ("slate", "#5e5652"),
    ("ash", "#8f8478"),
    ("parchment", "#ece6d6"),
    # Leather, wood and skin (LPC body, belts, sand).
    ("bark", "#3f200e"),
    ("wood", "#74472a"),
    ("leather", "#a36e46"),
    ("skin", "#d2a670"),
    # Gold and torch light.
    ("brass", "#c89632"),
    ("gold", "#eac054"),
    ("glow", "#fce28c"),
    # Lava red.
    ("wine", "#22090a"),
    ("rust", "#44120e"),
    ("blood", "#7a1e14"),
    ("ember", "#c03a22"),
    ("flame", "#f46a30"),
    # Crypt green.
    ("deepmoss", "#0e1a14"),
    ("moss", "#1e3228"),
    ("fern", "#355a44"),
    ("leaf", "#5e8a6a"),
    ("sage", "#9cc0a0"),
    # Cave blue.
    ("abyss", "#0e1424"),
    ("navy", "#1a2a48"),
    ("deep", "#2c4f80"),
    ("sky", "#3f8ac8"),
    ("ice", "#8cd0f4"),
    # Dusk violet (levels, essence).
    ("plum", "#3c2d57"),
    ("lilac", "#9c88cc"),
]


def rgb(hex_: str) -> tuple[int, int, int]:
    h = hex_.lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


COLORS: list[tuple[int, int, int]] = [rgb(h) for _, h in PALETTE]
BY_NAME: dict[str, tuple[int, int, int]] = {n: rgb(h) for n, h in PALETTE}
