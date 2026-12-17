#!/usr/bin/env python3
"""Generates assets/MPG_logo.png: scattered flat golf pieces + MPG wordmark.

The style matches the in-game rendering exactly: solid fills only, no
shading, no gradients, using the same palette values as lib/player_colors.dart
and the golf palette. Deterministic output (fixed seed).

Rules:
  - fields are large patches (greens and sand bunkers), spread over the
    canvas in vertical slots and never stacked on each other;
  - balls, the hole+flag and the tee ring never sit on a field;
  - the vertical middle of the image stays sparse for the menu buttons.

Usage: python3 tool/generate_app_logo.py
"""

from PIL import Image, ImageDraw, ImageFont
import math
import random

WIDTH, HEIGHT = 2048, 1536
SEED = 7

# Exact palette values from the game code (lib/player_colors.dart, palettes).
BG = (16, 24, 32)        # PoolPalette.background
RED = (217, 58, 58)      # PlayerColors.red
YELLOW = (242, 201, 76)  # PlayerColors.yellow
BLUE = (58, 111, 216)    # PlayerColors.blue
PURPLE = (155, 89, 208)  # PlayerColors.purple
CUE = (245, 245, 240)    # marker color (flag, aim lines, tee ring)
FELT = (46, 158, 91)     # PoolPalette.felt, doubles as the golf green
SAND = (217, 194, 122)   # GolfPalette.sand
HOLE = (21, 21, 26)      # GolfPalette.hole
WALL = (36, 81, 47)      # GolfPalette.wall

BALL_COLORS = [RED, YELLOW, BLUE, PURPLE]

# The menu column sits in the middle; pieces avoid this band.
BAND_LEFT, BAND_RIGHT = 820, WIDTH - 820


class Rect:
    """Minimal axis-aligned rect."""

    def __init__(self, left, top, right, bottom):
        self.left, self.top, self.right, self.bottom = left, top, right, bottom

    def inflate(self, amount):
        return Rect(self.left - amount, self.top - amount,
                    self.right + amount, self.bottom + amount)

    def contains(self, point):
        x, y = point
        return self.left <= x <= self.right and self.top <= y <= self.bottom

    def overlaps(self, other):
        return (self.left < other.right and other.left < self.right and
                self.top < other.bottom and other.top < self.bottom)


def dashed_line(draw, p1, p2, color, width, dash, gap):
    """Flat dashed line (the aiming line style from the games)."""
    dx, dy = p2[0] - p1[0], p2[1] - p1[1]
    length = max(1.0, (dx * dx + dy * dy) ** 0.5)
    ux, uy = dx / length, dy / length
    t = 0.0
    while t < length:
        t2 = min(t + dash, length)
        draw.line(
            [p1[0] + ux * t, p1[1] + uy * t, p1[0] + ux * t2, p1[1] + uy * t2],
            fill=color, width=width,
        )
        t = t2 + gap


def main():
    rng = random.Random(SEED)
    img = Image.new("RGB", (WIDTH, HEIGHT), BG)
    d = ImageDraw.Draw(img)

    fields = []    # Rects of greens/sand, so loose pieces never land on them
    keepouts = []  # hole/tee areas balls must also avoid
    discs = []     # (center, radius) of balls, to avoid full overlaps

    # Vertical slots keep pieces spread out instead of clumped.
    slots = [(i * HEIGHT // 3, (i + 1) * HEIGHT // 3) for i in range(3)]

    def place_field(w, h, side):
        """Place a w x h patch in the given side ('L'/'R'), any free slot."""
        slots_left = list(slots)
        rng.shuffle(slots_left)
        for top, bottom in slots_left:
            for _ in range(30):
                if side == 'L':
                    # at least 60% of the patch on-screen, never in the band
                    x = rng.randint(int(-0.4 * w), BAND_LEFT - w)
                else:
                    x = rng.randint(BAND_RIGHT, int(WIDTH - 0.6 * w))
                y = rng.randint(max(-80, top - 60), max(top - 60,
                                min(HEIGHT - 80, bottom) - h))
                rect = Rect(x, y, x + w, y + h)
                if any(rect.overlaps(f.inflate(70)) for f in fields):
                    continue
                fields.append(rect)
                return rect
        return None

    # Three big greens (wall border + felt) and two sand bunkers. All
    # fields are placed first, then drawn, then flagged.
    layout = [('L', 'green'), ('R', 'green'), ('L', 'green'),
              ('R', 'sand'), ('L', 'sand')]
    rng.shuffle(layout)
    placed = []
    for side, kind in layout:
        w = rng.randint(560, 820)
        h = rng.randint(360, 500)
        rect = place_field(w, h, side)
        if rect is None:
            continue
        placed.append((rect, kind))

    for rect, kind in placed:
        if kind == 'green':
            d.rounded_rectangle([rect.left, rect.top, rect.right, rect.bottom],
                                radius=36, fill=WALL)
            d.rounded_rectangle([rect.left + 30, rect.top + 30,
                                 rect.right - 30, rect.bottom - 30],
                                radius=20, fill=FELT)
        else:
            d.rounded_rectangle([rect.left, rect.top, rect.right, rect.bottom],
                                radius=28, fill=WALL)
            d.rounded_rectangle([rect.left + 22, rect.top + 22,
                                 rect.right - 22, rect.bottom - 22],
                                radius=16, fill=SAND)

    def clear_spot(margin, tries=80):
        """A spot in the clear, on-screen, outside the middle band. Also
        avoids existing keep-outs (so the tee never lands on a flag)."""
        for _ in range(tries):
            side_left = rng.random() < 0.5
            x = rng.randint(140, BAND_LEFT - 60) if side_left else \
                rng.randint(BAND_RIGHT + 60, WIDTH - 140)
            y = rng.randint(320, HEIGHT - 160)
            c = (x, y)
            if all(not f.inflate(margin).contains(c) for f in fields):
                if all(not k.inflate(margin).contains(c) for k in keepouts):
                    return c
        return None

    # One hole + flagpole planted on each field. The pole may reach above
    # the field's top edge on short fields — that reads naturally.
    flags = []  # flagpole base positions
    for rect, _kind in placed:
        fx = rng.randint(rect.left + 130, rect.right - 130)
        fy = rng.randint(rect.top + 130, rect.bottom - 130)
        d.ellipse([fx - 70, fy - 70, fx + 70, fy + 70], fill=HOLE)
        flag_top = (fx, fy - 240)
        d.line([fx, fy, flag_top[0], flag_top[1]], fill=CUE, width=10)
        d.polygon([flag_top, (flag_top[0] + 100, flag_top[1] + 32),
                   (flag_top[0], flag_top[1] + 64)], fill=CUE)
        flags.append((rect, (fx, fy)))
        keepouts.append(Rect(fx - 120, fy - 360, fx + 240, fy + 120))

    # The tee ring, in the clear.
    tx, ty = clear_spot(140)
    # d.ellipse([tx - 80, ty - 80, tx + 80, ty + 80], outline=CUE, width=8)
    keepouts.append(Rect(tx - 140, ty - 140, tx + 140, ty + 140))

    # Exactly two balls: one on the top-left field, one on the bottom-right
    # field, each with a white aim line towards its flagpole.
    def ball_on(rect, hole):
        """Spot on the field far from the hole (a far inner corner)."""
        inset = 150
        corners = [(rect.left + inset, rect.top + inset),
                   (rect.right - inset, rect.top + inset),
                   (rect.left + inset, rect.bottom - inset),
                   (rect.right - inset, rect.bottom - inset)]
        corners.sort(key=lambda c: math.dist(c, hole), reverse=True)
        for c in corners:
            if math.dist(c, hole) > 70 + 46 + 40:
                return c
        return corners[0]

    def flag_field(pred):
        """The field whose center best matches pred (e.g. top-left)."""
        return max(flags, key=lambda f: pred((f[0].left + f[0].right) / 2,
                                             (f[0].top + f[0].bottom) / 2))

    top_left = flag_field(lambda x, y: -(x + y))       # minimize x + y
    bottom_right = flag_field(lambda x, y: x + y)      # maximize x + y

    for (rect, hole), color in [(top_left, RED), (bottom_right, BLUE)]:
        bx, by = ball_on(rect, hole)
        d.ellipse([bx - 46, by - 46, bx + 46, by + 46], fill=color)
        # White aim line from the ball towards the flagpole, stopping
        # short of the hole's edge.
        dx, dy = hole[0] - bx, hole[1] - by
        dist = math.hypot(dx, dy)
        end = (bx + dx * (dist - 130) / dist, by + dy * (dist - 130) / dist)
        dashed_line(d, (bx, by), end, CUE, 6, 26, 18)

    # Flat MPG wordmark in the sparse middle band, sized to fit it.
    text = "MPG"
    max_w = (BAND_RIGHT - BAND_LEFT - 40) * 3
    size = 400
    while True:
        font = ImageFont.truetype(
            "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", size)
        bbox = d.textbbox((0, 0), text, font=font)
        if bbox[2] - bbox[0] <= max_w or size <= 20:
            break
        size -= 10
    w, h = bbox[2] - bbox[0], bbox[3] - bbox[1]
    d.text((WIDTH / 2 - w / 2 - bbox[0], HEIGHT / 2 - h / 2 - bbox[1]),
           text, font=font, fill=CUE)

    img.save("assets/MPG_logo.png")
    print(f"wrote assets/MPG_logo.png ({WIDTH}x{HEIGHT})")


if __name__ == "__main__":
    main()
