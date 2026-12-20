#!/usr/bin/env python3
"""
Deterministic pixel-art spritesheet generator for Codex Habitat's 4 bundled companions.
Produces 544x648 PNG atlases (8 columns x 9 rows, 68x72 per cell -> exact 2x integer fit in 136x144).

Rows (PetAnimation v1):
  0: idle          (6 frames) - gentle breathing bob, ear/tail sway, natural blink
  1: running-right (8 frames) - lively trot right with leaned posture & dust puffs
  2: running-left  (8 frames) - lively trot left
  3: waving        (4 frames) - joyful wave with ^ ^ happy eyes & floating heart
  4: jumping       (5 frames) - squash-and-stretch jump arc with scaling shadow
  5: failed        (8 frames) - flustered/dizzy alert with warning badge
  6: waiting       (6 frames) - curious head tilt & question/attention pulse
  7: running       (6 frames) - signature active coding on glowing holographic deck
  8: review        (6 frames) - celebratory victory bounce with pixel crown & sparkles
"""

import math
import os
import struct
import sys
import zlib

CELL_W = 68
CELL_H = 72
COLS = 8
ROWS = 9
ATLAS_W = CELL_W * COLS
ATLAS_H = CELL_H * ROWS


def rgba(hex_rgb: int, a: int = 255):
    return ((hex_rgb >> 16) & 0xFF, (hex_rgb >> 8) & 0xFF, hex_rgb & 0xFF, a)


def blend(dst, src):
    sr, sg, sb, sa = src
    if sa >= 255 or dst[3] == 0:
        return (sr, sg, sb, sa)
    if sa <= 0:
        return dst
    dr, dg, db, da = dst
    a_s = sa / 255.0
    a_d = da / 255.0
    out_a = a_s + a_d * (1.0 - a_s)
    if out_a <= 1e-6:
        return (0, 0, 0, 0)
    r = int((sr * a_s + dr * a_d * (1.0 - a_s)) / out_a + 0.5)
    g = int((sg * a_s + dg * a_d * (1.0 - a_s)) / out_a + 0.5)
    b = int((sb * a_s + db * a_d * (1.0 - a_s)) / out_a + 0.5)
    return (min(255, r), min(255, g), min(255, b), min(255, int(out_a * 255 + 0.5)))


class CellCanvas:
    def __init__(self, w=CELL_W, h=CELL_H):
        self.w = w
        self.h = h
        self.px = [(0, 0, 0, 0)] * (w * h)

    def put(self, x: int, y: int, color):
        if 0 <= x < self.w and 0 <= y < self.h:
            idx = y * self.w + x
            self.px[idx] = blend(self.px[idx], color)

    def rect(self, x: int, y: int, w: int, h: int, color):
        for yy in range(y, y + h):
            if 0 <= yy < self.h:
                for xx in range(x, x + w):
                    if 0 <= xx < self.w:
                        idx = yy * self.w + xx
                        self.px[idx] = blend(self.px[idx], color)

    def rrect(self, x: int, y: int, w: int, h: int, r: int, fill, outline=None):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                dx = 0
                if xx < x + r:
                    dx = (x + r) - xx
                elif xx >= x + w - r:
                    dx = xx - (x + w - r - 1)
                dy = 0
                if yy < y + r:
                    dy = (y + r) - yy
                elif yy >= y + h - r:
                    dy = yy - (y + h - r - 1)
                dist2 = dx * dx + dy * dy
                if dist2 <= r * r:
                    if outline and (
                        xx == x or xx == x + w - 1 or yy == y or yy == y + h - 1
                        or dist2 >= (r - 1) * (r - 1) + 1 and dx > 0 and dy > 0
                    ):
                        self.put(xx, yy, outline)
                    else:
                        self.put(xx, yy, fill)

    def ellipse(self, cx: float, cy: float, rx: float, ry: float, fill, outline=None):
        x0 = max(0, int(math.floor(cx - rx - 1)))
        x1 = min(self.w - 1, int(math.ceil(cx + rx + 1)))
        y0 = max(0, int(math.floor(cy - ry - 1)))
        y1 = min(self.h - 1, int(math.ceil(cy + ry + 1)))
        for yy in range(y0, y1 + 1):
            for xx in range(x0, x1 + 1):
                nx = (xx - cx) / max(0.5, rx)
                ny = (yy - cy) / max(0.5, ry)
                d = nx * nx + ny * ny
                if d <= 1.0:
                    if outline:
                        nx_in = (xx - cx) / max(0.5, rx - 1.15)
                        ny_in = (yy - cy) / max(0.5, ry - 1.15)
                        if nx_in * nx_in + ny_in * ny_in > 1.0:
                            self.put(xx, yy, outline)
                            continue
                    self.put(xx, yy, fill)

    def tri(self, p1, p2, p3, fill, outline=None):
        xs = [p1[0], p2[0], p3[0]]
        ys = [p1[1], p2[1], p3[1]]
        x0, x1 = max(0, int(min(xs))), min(self.w - 1, int(max(xs)))
        y0, y1 = max(0, int(min(ys))), min(self.h - 1, int(max(ys)))

        def edge(a, b, c):
            return (c[0] - a[0]) * (b[1] - a[1]) - (c[1] - a[1]) * (b[0] - a[0])

        area = edge(p1, p2, p3)
        if abs(area) < 1e-5:
            return
        for yy in range(y0, y1 + 1):
            for xx in range(x0, x1 + 1):
                pt = (xx + 0.5, yy + 0.5)
                w0 = edge(p2, p3, pt) / area
                w1 = edge(p3, p1, pt) / area
                w2 = edge(p1, p2, pt) / area
                if w0 >= -0.02 and w1 >= -0.02 and w2 >= -0.02:
                    if outline and (w0 < 0.11 or w1 < 0.11 or w2 < 0.11):
                        self.put(xx, yy, outline)
                    else:
                        self.put(xx, yy, fill)


def draw_heart(c: CellCanvas, cx: int, cy: int):
    pink = rgba(0xFF5D8F)
    hi = rgba(0xFFC2D4)
    out = rgba(0x80183A)
    pattern = [
        " .oo.oo. ",
        ".oHHoPPo.",
        "oHHPPPPPo",
        "oPPPPPPPo",
        ".oPPPPPo.",
        " .oPPPo. ",
        "  .oPo.  ",
        "   .o.   ",
    ]
    for dy, row in enumerate(pattern):
        for dx, ch in enumerate(row):
            px, py = cx - 4 + dx, cy - 4 + dy
            if ch == "o":
                c.put(px, py, out)
            elif ch == "P":
                c.put(px, py, pink)
            elif ch == "H":
                c.put(px, py, hi)


def draw_sparkle(c: CellCanvas, cx: int, cy: int, color, core=rgba(0xFFFFFF)):
    c.put(cx, cy, core)
    for d in (-1, 1):
        c.put(cx + d, cy, color)
        c.put(cx, cy + d, color)
    for d in (-2, 2):
        c.put(cx + d, cy, (color[0], color[1], color[2], 150))
        c.put(cx, cy + d, (color[0], color[1], color[2], 150))


def draw_crown(c: CellCanvas, cx: int, top_y: int):
    gold = rgba(0xFFD147)
    deep = rgba(0xE09119)
    out = rgba(0x6E3D07)
    gem = rgba(0x2EE5D0)
    pattern = [
        "o...o...o",
        "oG..oG..o",
        "oGo.oGo.o",
        "oGGGGGGGo",
        "oGGDCDGGo",
        "ooooooooo",
    ]
    for dy, row in enumerate(pattern):
        for dx, ch in enumerate(row):
            px, py = cx - 4 + dx, top_y + dy
            if ch == "o":
                c.put(px, py, out)
            elif ch == "G":
                c.put(px, py, gold)
            elif ch == "D":
                c.put(px, py, deep)
            elif ch == "C":
                c.put(px, py, gem)


def draw_badge(c: CellCanvas, cx: int, cy: int, kind: str):
    if kind == "alert":
        bg = rgba(0xFF4757)
        out = rgba(0x6B0F1A)
    else:
        bg = rgba(0xFFB020)
        out = rgba(0x613B00)
    c.ellipse(cx, cy, 4.8, 4.8, bg, out)
    if kind == "alert":
        c.rect(cx, cy - 3, 1, 4, rgba(0xFFFFFF))
        c.put(cx, cy + 2, rgba(0xFFFFFF))
    else:
        c.rect(cx - 1, cy - 3, 3, 1, rgba(0xFFFFFF))
        c.put(cx + 1, cy - 2, rgba(0xFFFFFF))
        c.put(cx, cy - 1, rgba(0xFFFFFF))
        c.put(cx, cy + 2, rgba(0xFFFFFF))


def draw_holo_deck(c: CellCanvas, cx: int, y: int, frame: int, tint_hex: int):
    tint = rgba(tint_hex, 215)
    glow = rgba(tint_hex, 90)
    dark = rgba(0x0B1524, 225)
    hi = rgba(0xFFFFFF, 220)
    # Floating holographic keyboard & screen strip in front of paws
    c.rrect(cx - 17, y, 34, 8, 3, dark, tint)
    c.rect(cx - 15, y - 1, 30, 1, glow)
    # Scrolling syntax pixels
    offsets = [(frame * 3) % 18, (frame * 5 + 7) % 18, (frame * 2 + 11) % 18]
    c.rect(cx - 13 + offsets[0] // 2, y + 2, 7, 1, tint)
    c.rect(cx - 4, y + 4, 9 + (frame % 3) * 2, 1, hi)
    c.rect(cx - 13, y + 4, 5, 1, rgba(0xFBBF24, 220))
    # Floating data motes rising from keyboard
    mote_y = y - 3 - (frame % 3) * 2
    c.put(cx - 10 + (frame % 4) * 6, mote_y, tint)
    c.put(cx + 8 - (frame % 3) * 5, mote_y - 2, hi)


def draw_eyes(c: CellCanvas, cx: int, cy: int, mood: str, eye_color, frame: int, look_dx: int = 0):
    lx = cx - 7 + look_dx
    rx = cx + 4 + look_dx
    white = rgba(0xFFFFFF)
    cheek = rgba(0xFF6B8B, 175)

    if mood == "blink":
        c.rect(lx - 1, cy + 2, 4, 1, eye_color)
        c.rect(rx - 1, cy + 2, 4, 1, eye_color)
    elif mood == "happy":
        for ex in (lx, rx):
            c.put(ex - 1, cy + 2, eye_color)
            c.put(ex, cy + 1, eye_color)
            c.put(ex + 1, cy + 1, eye_color)
            c.put(ex + 2, cy + 2, eye_color)
        c.rect(cx - 11 + look_dx, cy + 4, 3, 1, cheek)
        c.rect(cx + 8 + look_dx, cy + 4, 3, 1, cheek)
    elif mood == "dizzy":
        err = rgba(0xFF5C77)
        for ex in (lx, rx):
            c.put(ex - 1, cy, err)
            c.put(ex + 2, cy, err)
            c.put(ex, cy + 1, err)
            c.put(ex + 1, cy + 1, err)
            c.put(ex - 1, cy + 2, err)
            c.put(ex + 2, cy + 2, err)
    elif mood == "coding":
        shift = -1 if (frame % 4) < 2 else 1
        for ex in (lx + shift, rx + shift):
            c.rect(ex - 1, cy, 4, 4, eye_color)
            c.put(ex, cy, white)
    else:
        for ex in (lx, rx):
            c.rect(ex - 1, cy, 4, 5, eye_color)
            c.put(ex - 1, cy, white)
            c.put(ex, cy, white)
        c.rect(cx - 11 + look_dx, cy + 5, 2, 1, cheek)
        c.rect(cx + 9 + look_dx, cy + 5, 2, 1, cheek)


def motion_params(row: int, col: int):
    """Returns (dx, dy, mood, shadow_scale, look_dx, wave_arm, extra)."""
    if row == 0:  # idle (6)
        f = col % 6
        bob = [0, 0, -1, -1, 0, 1][f]
        mood = "blink" if f == 4 else "normal"
        return (0, bob, mood, 1.0, 0, False, "idle")
    if row == 1:  # run right (8)
        f = col % 8
        bob = [-1, -2, 0, 1, -1, -2, 0, 1][f]
        return (2, bob, "normal", 0.92, 2, False, "run_r")
    if row == 2:  # run left (8)
        f = col % 8
        bob = [-1, -2, 0, 1, -1, -2, 0, 1][f]
        return (-2, bob, "normal", 0.92, -2, False, "run_l")
    if row == 3:  # waving (4)
        f = col % 4
        bob = [0, -1, -2, -1][f]
        return (0, bob, "happy", 0.96, 0, True, "wave")
    if row == 4:  # jumping (5)
        f = col % 5
        bob = [2, -5, -9, -4, 1][f]
        sh = [1.10, 0.78, 0.64, 0.82, 1.06][f]
        return (0, bob, "happy", sh, 0, True, "jump")
    if row == 5:  # failed (8)
        f = col % 8
        jit = [-2, 2, -2, 1, -1, 1, 0, 0][f]
        return (jit, 0, "dizzy", 1.0, 0, False, "failed")
    if row == 6:  # waiting (6)
        f = col % 6
        bob = [0, -1, -1, 0, 0, 0][f]
        look = [0, 1, 1, 0, -1, 0][f]
        return (0, bob, "normal", 1.0, look, False, "waiting")
    if row == 7:  # running / active coding (6)
        f = col % 6
        bob = [0, -1, 0, -1, 0, 0][f]
        return (0, bob, "coding", 1.0, 0, False, "coding")
    # row 8: review / complete (6)
    f = col % 6
    bob = [0, -3, -5, -2, 0, -1][f]
    sh = [1.0, 0.86, 0.76, 0.90, 1.0, 0.96][f]
    return (0, bob, "happy", sh, 0, True, "victory")


def render_cyber_neko(row: int, col: int) -> CellCanvas:
    c = CellCanvas()
    dx, dy, mood, sh, look_dx, wave, extra = motion_params(row, col)
    cx = 34 + dx
    by = 47 + dy

    out = rgba(0x0B1020)
    body = rgba(0x1D283E)
    body_hi = rgba(0x314363)
    visor = rgba(0x080D17)
    cyan = rgba(0x22E6FF)
    teal = rgba(0x14B8A6)

    # Ground shadow
    c.ellipse(34 + dx * 0.5, 62, 14 * sh, 3.2 * sh, rgba(0x050914, 105))

    # Animated cyber tail with glowing cyan tip
    tail_sway = int(math.sin((col / 8.0) * math.tau) * 3)
    tx_dir = -1 if extra == "run_r" else 1
    for step in range(9):
        tx = cx + tx_dir * (11 + step)
        ty = by + 5 - step // 2 + (tail_sway * step) // 10
        col_t = cyan if step >= 7 else (body_hi if step >= 4 else body)
        c.ellipse(tx, ty, 2.2, 2.2, col_t, out)

    # Lower torso & paws
    c.rrect(cx - 11, by - 2, 22, 15, 6, body, out)
    c.rrect(cx - 7, by + 1, 14, 8, 3, body_hi)
    # Core status chest LED
    led = rgba(0xFF4757) if extra == "failed" else cyan
    c.rect(cx - 2, by + 3, 4, 2, led)

    leg_shift = (col % 2) * 2 - 1 if extra in ("run_r", "run_l") else 0
    c.rrect(cx - 10 + leg_shift, by + 10, 7, 5, 2, body_hi, out)
    c.rrect(cx + 3 - leg_shift, by + 10, 7, 5, 2, body_hi, out)

    # Arms (waving or typing)
    if wave:
        wy = by - 5 - (col % 2) * 2
        c.rrect(cx - 16, wy, 6, 8, 3, body_hi, out)
        c.ellipse(cx - 13, wy + 1, 2.0, 2.0, cyan)
        c.rrect(cx + 10, by + 1, 5, 7, 2, body, out)
    elif extra == "coding":
        l_tap = (col % 2) * 2
        r_tap = ((col + 1) % 2) * 2
        c.rrect(cx - 14, by + 2 + l_tap, 6, 6, 2, body_hi, out)
        c.rrect(cx + 8, by + 2 + r_tap, 6, 6, 2, body_hi, out)
    else:
        c.rrect(cx - 14, by + 1, 5, 7, 2, body, out)
        c.rrect(cx + 9, by + 1, 5, 7, 2, body, out)

    # Sculpted Cat Ears
    ear_twitch = -1 if (row == 0 and col == 2) else 0
    c.tri((cx - 14, by - 14), (cx - 11, by - 28 + ear_twitch), (cx - 3, by - 17), body_hi, out)
    c.tri((cx - 12, by - 16), (cx - 10, by - 24 + ear_twitch), (cx - 5, by - 17), teal)
    c.tri((cx + 14, by - 14), (cx + 11, by - 28), (cx + 3, by - 17), body_hi, out)
    c.tri((cx + 12, by - 16), (cx + 10, by - 24), (cx + 5, by - 17), teal)

    # Helmet Head + OLED Visor
    c.rrect(cx - 15, by - 19, 30, 22, 8, body, out)
    c.rect(cx - 10, by - 17, 20, 2, body_hi)
    c.rrect(cx - 12, by - 14, 24, 14, 5, visor, rgba(0x164E63))
    draw_eyes(c, cx, by - 10, mood, cyan, col, look_dx)
    # Cute cyan `:3` mouth
    if mood != "dizzy":
        c.put(cx - 2 + look_dx, by - 3, teal)
        c.put(cx - 1 + look_dx, by - 2, teal)
        c.put(cx + look_dx, by - 3, teal)
        c.put(cx + 1 + look_dx, by - 2, teal)
        c.put(cx + 2 + look_dx, by - 3, teal)

    _apply_overlays(c, cx, by, col, extra, 0x22E6FF)
    return c


def render_pixel_kitsune(row: int, col: int) -> CellCanvas:
    c = CellCanvas()
    dx, dy, mood, sh, look_dx, wave, extra = motion_params(row, col)
    cx = 34 + dx
    by = 47 + dy

    out = rgba(0x4A1C0D)
    fur = rgba(0xF97316)
    fur_hi = rgba(0xFDBA74)
    cream = rgba(0xFFF7ED)
    ear_tip = rgba(0xBE123C)
    foxfire = rgba(0x2DD4BF)

    c.ellipse(34 + dx * 0.5, 62, 14 * sh, 3.2 * sh, rgba(0x291108, 100))

    # Plush twin fox tails behind body
    sway = int(math.sin((col / 8.0) * math.tau) * 2.5)
    t_side = -1 if extra == "run_r" else 1
    c.ellipse(cx + t_side * 14, by + 4 + sway, 7.5, 5.2, fur, out)
    c.ellipse(cx + t_side * 18, by + 3 + sway, 4.0, 3.4, cream)

    # Orbiting turquoise foxfire wisp
    wisp_y = by - 14 + int(math.cos((col / 6.0) * math.tau) * 3)
    wisp_x = cx - t_side * 19
    c.ellipse(wisp_x, wisp_y, 2.8, 2.8, rgba(0x2DD4BF, 120))
    c.ellipse(wisp_x, wisp_y - 1, 1.6, 2.2, rgba(0x99F6E4))

    # Body + fluffy cream chest ruff
    c.rrect(cx - 10, by - 1, 20, 14, 6, fur, out)
    c.ellipse(cx, by + 4, 6.2, 5.0, cream)
    leg_shift = (col % 2) * 2 - 1 if extra in ("run_r", "run_l") else 0
    c.rrect(cx - 9 + leg_shift, by + 10, 6, 5, 2, out, out)
    c.rrect(cx + 3 - leg_shift, by + 10, 6, 5, 2, out, out)

    if wave:
        wy = by - 5 - (col % 2) * 2
        c.rrect(cx - 15, wy, 5, 8, 2, fur, out)
        c.rrect(cx + 10, by + 1, 5, 7, 2, fur, out)
    elif extra == "coding":
        c.rrect(cx - 13, by + 2 + (col % 2) * 2, 5, 6, 2, fur, out)
        c.rrect(cx + 8, by + 2 + ((col + 1) % 2) * 2, 5, 6, 2, fur, out)
    else:
        c.rrect(cx - 13, by + 1, 5, 7, 2, fur, out)
        c.rrect(cx + 8, by + 1, 5, 7, 2, fur, out)

    # Tall Shrine Fox Ears with crimson tips
    c.tri((cx - 15, by - 14), (cx - 12, by - 30), (cx - 3, by - 18), fur, out)
    c.tri((cx - 13, by - 23), (cx - 12, by - 29), (cx - 9, by - 23), ear_tip)
    c.tri((cx - 12, by - 16), (cx - 10, by - 23), (cx - 5, by - 18), cream)

    c.tri((cx + 15, by - 14), (cx + 12, by - 30), (cx + 3, by - 18), fur, out)
    c.tri((cx + 13, by - 23), (cx + 12, by - 29), (cx + 9, by - 23), ear_tip)
    c.tri((cx + 12, by - 16), (cx + 10, by - 23), (cx + 5, by - 18), cream)

    # Fox Head with cream cheeks & forehead jewel
    c.rrect(cx - 15, by - 19, 30, 21, 8, fur, out)
    c.rect(cx - 9, by - 17, 18, 2, fur_hi)
    c.ellipse(cx - 8, by - 4, 6.8, 5.2, cream)
    c.ellipse(cx + 8, by - 4, 6.8, 5.2, cream)
    c.ellipse(cx, by - 4, 5.5, 4.5, cream)
    # Shrine forehead vermilion mark
    c.rect(cx, by - 15, 1, 3, ear_tip)
    draw_eyes(c, cx, by - 10, mood, rgba(0x0F766E), col, look_dx)
    c.rect(cx - 1 + look_dx, by - 4, 2, 2, out)

    _apply_overlays(c, cx, by, col, extra, 0x2DD4BF)
    return c


def render_nebula_mochi(row: int, col: int) -> CellCanvas:
    c = CellCanvas()
    dx, dy, mood, sh, look_dx, wave, extra = motion_params(row, col)
    cx = 34 + dx
    by = 45 + dy

    out = rgba(0x2A1454)
    jelly = rgba(0x8B5CF6)
    jelly_hi = rgba(0xC4B5FD)
    jelly_deep = rgba(0x6D28D9)
    star = rgba(0xFDE047)

    # Floating cosmic shadow
    c.ellipse(34 + dx * 0.5, 62, 13 * sh, 3.0 * sh, rgba(0x1E103C, 95))

    # Squishy cosmic mochi spirit body (gentle hover)
    hover = int(math.sin((col / 6.0) * math.tau) * 1.5)
    cy_m = by - 2 + hover
    rx = 16.5 + (1.2 if (row == 4 and col in (0, 4)) else 0)
    ry = 14.5 - (1.2 if (row == 4 and col in (0, 4)) else 0)

    # Ear-like mochi puffs on top
    c.ellipse(cx - 9, cy_m - 11, 5.2, 5.0, jelly, out)
    c.ellipse(cx + 9, cy_m - 11, 5.2, 5.0, jelly, out)

    c.ellipse(cx, cy_m, rx, ry, jelly, out)
    c.ellipse(cx, cy_m + 4, rx - 3, ry - 6, jelly_deep)
    # Glossy jelly highlight crescent
    c.ellipse(cx - 6, cy_m - 7, 5.0, 2.5, jelly_hi)
    c.ellipse(cx - 8, cy_m - 8, 2.2, 1.2, rgba(0xFFFFFF, 220))

    # Little stubby cosmic nubbins
    if wave:
        c.ellipse(cx - 16, cy_m - 4 - (col % 2) * 2, 3.8, 3.2, jelly_hi, out)
    else:
        c.ellipse(cx - 15, cy_m + 2, 3.5, 3.0, jelly, out)
    c.ellipse(cx + 15, cy_m + 2, 3.5, 3.0, jelly, out)

    # Starlight halo above head
    halo_y = cy_m - 19 - (col % 2)
    draw_sparkle(c, cx, halo_y, star)
    draw_sparkle(c, cx - 18, cy_m - 8 + (col % 3), rgba(0x67E8F9))
    draw_sparkle(c, cx + 18, cy_m - 4 - (col % 2), rgba(0xF472B6))

    draw_eyes(c, cx, cy_m - 3, mood, rgba(0x1E1B4B), col, look_dx)
    if mood != "dizzy":
        c.rect(cx - 1 + look_dx, cy_m + 2, 3, 1, out)

    _apply_overlays(c, cx, by + 1, col, extra, 0xC084FC)
    return c


def render_mecha_owl(row: int, col: int) -> CellCanvas:
    c = CellCanvas()
    dx, dy, mood, sh, look_dx, wave, extra = motion_params(row, col)
    cx = 34 + dx
    by = 44 + dy

    out = rgba(0x0F172A)
    shell = rgba(0xE2E8F0)
    shell_sh = rgba(0x94A3B8)
    visor = rgba(0x091526)
    emerald = rgba(0x34D399)
    amber = rgba(0xF59E0B)

    # Hover thruster plume + ground shadow
    c.ellipse(34 + dx * 0.5, 62, 12 * sh, 2.8 * sh, rgba(0x06101E, 95))
    flame_h = 3 + (col % 2) * 2
    c.ellipse(cx, by + 13, 3.5, flame_h, rgba(0x34D399, 145))
    c.ellipse(cx, by + 12, 1.8, max(1.5, flame_h - 1.2), rgba(0xA7F3D0))

    # Articulated Wing Thrusters
    wing_flap = -2 if wave or (col % 2 == 1) else 0
    c.rrect(cx - 19, by - 5 + wing_flap, 6, 13, 3, shell_sh, out)
    c.rrect(cx + 13, by - 5 - (wing_flap if not wave else 0), 6, 13, 3, shell_sh, out)

    # Spherical Tactical Owl Chassis
    c.rrect(cx - 14, by - 16, 28, 28, 10, shell, out)
    c.rrect(cx - 10, by + 2, 20, 8, 4, shell_sh)
    # Amber tactical crest feathers / antennae
    c.tri((cx - 12, by - 14), (cx - 15, by - 23), (cx - 5, by - 16), amber, out)
    c.tri((cx + 12, by - 14), (cx + 15, by - 23), (cx + 5, by - 16), amber, out)

    # Dual Goggle Optics Visor
    c.rrect(cx - 11, by - 11, 22, 12, 5, visor, rgba(0x1E293B))
    draw_eyes(c, cx, by - 8, mood, emerald, col, look_dx)
    # Golden owl beak diamond
    c.tri((cx - 2 + look_dx, by - 1), (cx + 2 + look_dx, by - 1), (cx + look_dx, by + 3), amber, out)

    _apply_overlays(c, cx, by + 2, col, extra, 0x34D399)
    return c


def _apply_overlays(c: CellCanvas, cx: int, by: int, col: int, extra: str, tint_hex: int):
    if extra == "wave":
        draw_heart(c, cx + 16, by - 20 - (col % 2) * 2)
    elif extra == "failed":
        draw_badge(c, cx + 16, by - 21 + (col % 2), "alert")
    elif extra == "waiting":
        draw_badge(c, cx + 16, by - 21 - (col % 2), "wait")
    elif extra == "coding":
        draw_holo_deck(c, cx, by + 9, col, tint_hex)
    elif extra == "victory":
        draw_crown(c, cx, max(2, by - 31))
        if col % 2 == 0:
            draw_sparkle(c, cx - 19, by - 16, rgba(0xFDE047))
            draw_sparkle(c, cx + 19, by - 12, rgba(tint_hex))
        else:
            draw_sparkle(c, cx - 17, by - 9, rgba(tint_hex))
            draw_sparkle(c, cx + 18, by - 19, rgba(0xFDE047))
    elif extra in ("run_r", "run_l"):
        dust_x = cx - 15 if extra == "run_r" else cx + 15
        if col % 2 == 0:
            c.ellipse(dust_x, by + 12, 2.6, 1.8, rgba(0xCBD5E1, 150))
            c.ellipse(dust_x - (3 if extra == "run_r" else -3), by + 10, 1.6, 1.4, rgba(0xCBD5E1, 100))


def encode_png(width: int, height: int, rgba_pixels) -> bytes:
    raw = bytearray()
    for y in range(height):
        raw.append(0)  # Filter type 0 (None)
        row_slice = rgba_pixels[y * width : (y + 1) * width]
        for r, g, b, a in row_slice:
            raw.extend((r, g, b, a))

    def chunk(tag: bytes, payload: bytes) -> bytes:
        crc = zlib.crc32(tag + payload) & 0xFFFFFFFF
        return struct.pack(">I", len(payload)) + tag + payload + struct.pack(">I", crc)

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(raw), level=9)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")


def build_atlas(renderer) -> bytes:
    atlas = [(0, 0, 0, 0)] * (ATLAS_W * ATLAS_H)
    for row in range(ROWS):
        for col in range(COLS):
            cell = renderer(row, col)
            ox = col * CELL_W
            oy = row * CELL_H
            for yy in range(CELL_H):
                dst_start = (oy + yy) * ATLAS_W + ox
                src_start = yy * CELL_W
                atlas[dst_start : dst_start + CELL_W] = cell.px[src_start : src_start + CELL_W]
    return encode_png(ATLAS_W, ATLAS_H, atlas)


def main():
    repo_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    pets_root = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
        repo_root, "Sources", "CodexHabitatApp", "Resources", "Pets"
    )
    targets = {
        "cyber-neko": render_cyber_neko,
        "pixel-kitsune": render_pixel_kitsune,
        "nebula-mochi": render_nebula_mochi,
        "mecha-owl": render_mecha_owl,
    }
    for pet_id, fn in targets.items():
        out_path = os.path.join(pets_root, pet_id, "spritesheet.png")
        os.makedirs(os.path.dirname(out_path), exist_ok=True)
        png_bytes = build_atlas(fn)
        with open(out_path, "wb") as f:
            f.write(png_bytes)
        print(f"Generated {pet_id}: {len(png_bytes)} bytes -> {out_path}")


if __name__ == "__main__":
    main()
