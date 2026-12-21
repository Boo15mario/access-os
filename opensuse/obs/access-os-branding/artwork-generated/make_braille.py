#!/usr/bin/env python3
"""Composite real Braille cells spelling 'Access OS' onto the generated
Braille-dots wallpaper. Dots are drawn programmatically so the Braille
patterns are exact (an image model cannot be trusted with dot patterns).

Braille dot numbering: left column dots 1,2,3 (top to bottom),
right column dots 4,5,6 (top to bottom).
  capital sign: {6}
  a: {1}   c: {1,4}   e: {1,5}   s: {2,3,4}   o: {1,3,5}
'Access OS' = cap a c c e s s <word gap> cap o cap s
"""
from PIL import Image, ImageDraw

SRC = "/home/hatch/workspace/access-os-tumbleweed/obs/access-os-branding/artwork-generated/media-generation-minimalist-dark-desktop-wallpa-0-a14b16f5-7c51-4571-91fc-9756d1110568.webp"
OUT = "/home/hatch/workspace/access-os-tumbleweed/obs/access-os-branding/artwork-source/wallpaper-braille-dots.png"

CAP = {6}
LETTERS = {
    "a": {1},
    "c": {1, 4},
    "e": {1, 5},
    "s": {2, 3, 4},
    "o": {1, 3, 5},
}

# Build the cell sequence for "Access OS"
cells = []
for ch in "Access":
    if ch.isupper():
        cells.append(CAP)
    cells.append(LETTERS[ch.lower()])
cells.append(None)  # word gap
for ch in "OS":
    if ch.isupper():
        cells.append(CAP)
    cells.append(LETTERS[ch.lower()])

DOT_POS = {  # dot number -> (col, row) within a cell
    1: (0, 0), 2: (0, 1), 3: (0, 2),
    4: (1, 0), 5: (1, 1), 6: (1, 2),
}

img = Image.open(SRC).convert("RGB")
W, H = img.size
draw = ImageDraw.Draw(img)

# Geometry (tuned for 1920x1080): standard Braille proportions --
# dot pitch within a cell ~2.5x dot diameter spacing ratio, cells evenly advanced.
r = 17                # dot radius
pitch = 46            # centre-to-centre distance between dot rows/cols in a cell
cell_advance = 128    # horizontal advance per cell
gap_advance = 90      # extra advance for the word gap

total_w = 0
for c in cells:
    total_w += gap_advance if c is None else cell_advance
total_w -= cell_advance  # no advance after last cell
total_w += pitch         # width of last cell's right column

x0 = (W - total_w) // 2
y_center = int(H * 0.68)          # in the dot field, below the emblem
y0 = y_center - pitch             # top row centre

DOT_FILL = (232, 232, 230)        # off-white, matches the emblem ring
SHADOW = (10, 10, 10)

x = x0
for c in cells:
    if c is None:
        x += gap_advance
        continue
    for dot, (col, row) in DOT_POS.items():
        if dot in c:
            cx = x + col * pitch
            cy = y0 + row * pitch
            # subtle offset shadow for a raised-dot feel
            draw.ellipse([cx - r, cy - r + 3, cx + r, cy + r + 3], fill=SHADOW)
            draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=DOT_FILL)
    x += cell_advance

img.save(OUT, "PNG")
print(f"wrote {OUT} size={img.size} cells={len([c for c in cells if c is not None])}")
