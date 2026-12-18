"""Shared pixel-art helpers for boss sprite sheets (PIL). Import: `from boss_common import *`.

Sheet layout (contract): rows 0 idle, 1 move, 2 attack, 3 hurt, 4 death; frames left to right.
Ground line of every frame is y = fh - 2 (outline sits on y = fh - 1), so feet_offset = fh / 2.
"""
import json
import math
import os
import random
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUTLINE = (27, 27, 43, 255)  # #1b1b2b
ROWS = ("idle", "move", "attack", "hurt", "death")
SCRATCH = "/tmp/claude-1000/s/182712274174/scratchpad"


def rgb(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def mix(c1, c2, t):
    return tuple(int(round(c1[i] + (c2[i] - c1[i]) * t)) for i in range(3)) + (255,)


def ramp(base, n_dark=2, n_light=2):
    """Return (dark2, dark1, base, light1, light2) shades of a colour."""
    dk, lt = (20, 16, 40, 255), (255, 244, 214, 255)
    return (mix(base, dk, .55), mix(base, dk, .3), base, mix(base, lt, .22), mix(base, lt, .45))


def new_frame(fw, fh):
    return Image.new("RGBA", (fw, fh), (0, 0, 0, 0))


def new_sheet(frame_w, frame_h, rows=5, cols=8):
    return Image.new("RGBA", (frame_w * cols, frame_h * rows), (0, 0, 0, 0))


def paste_frame(sheet, frame, row, col, frame_w=None, frame_h=None):
    fw = frame_w or frame.width
    fh = frame_h or frame.height
    sheet.paste(frame, (col * fw, row * fh))


def save_sheet(path, img):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)


def _op(img, x, y):
    return 0 <= x < img.width and 0 <= y < img.height and img.getpixel((x, y))[3] > 0


def outline(img, color=OUTLINE):
    """1px 4-neighbour outline around all opaque pixels (grows the image content by 1px)."""
    out = img.copy()
    px, w, h = img.load(), img.width, img.height
    for y in range(h):
        for x in range(w):
            if px[x, y][3] == 0:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    if _op(img, x + dx, y + dy):
                        out.putpixel((x, y), color)
                        break
    return out


def shade(img, regions, band=2):
    """Edge lighting. regions: {base_rgb: (light_rgb, dark_rgb)}. A pixel of a base colour gets the
    light shade when its top/left neighbour is transparent, the dark shade when its bottom/right
    neighbour (or `band` px below) is transparent. Gives a top-left light source volume."""
    out = img.copy()
    src = img.load()
    for y in range(img.height):
        for x in range(img.width):
            p = src[x, y]
            if p[3] == 0 or p not in regions:
                continue
            lt, dk = regions[p]
            if not _op(img, x, y - 1) or not _op(img, x - 1, y):
                out.putpixel((x, y), lt)
            elif not _op(img, x, y + 1) or not _op(img, x + 1, y) or not _op(img, x, y + band):
                out.putpixel((x, y), dk)
    return out


def blob(d, cx, bottom, w, h, color):
    """Ellipse anchored at its bottom centre (squash/stretch friendly)."""
    d.ellipse([cx - w / 2, bottom - h, cx + w / 2, bottom], fill=color)


def speckle(img, color, n, seed, only_on=None):
    """Sprinkle n single pixels of `color` on opaque pixels (optionally only those == only_on)."""
    r = random.Random(seed)
    for _ in range(n * 6):
        if n <= 0:
            break
        x, y = r.randrange(img.width), r.randrange(img.height)
        p = img.getpixel((x, y))
        if p[3] and (only_on is None or p in only_on):
            img.putpixel((x, y), color)
            n -= 1


def dissolve(img, amount, seed=1, color=None):
    """Erase a fraction `amount` (0..1) of opaque pixels, biased to the top; optional recolour of remnants."""
    r = random.Random(seed)
    out = img.copy()
    for y in range(img.height):
        for x in range(img.width):
            if img.getpixel((x, y))[3] and r.random() < amount * (1.1 - y / img.height * .5):
                out.putpixel((x, y), (0, 0, 0, 0))
    return out


def shift(img, dx, dy):
    out = new_frame(img.width, img.height)
    out.paste(img, (int(dx), int(dy)))
    return out


def ease(t):
    return t * t * (3 - 2 * t)


def wave(i, n, phase=0.0, amp=1.0):
    return math.sin((i / n + phase) * math.tau) * amp


def squash_stretch(s):
    """s in -1..1 (negative = squash). Returns (w_scale, h_scale) preserving volume."""
    h = 1 + s * 0.18
    return 1 / h ** 0.7, h


def build_sheet(fw, fh, counts, draw_fn, post):
    """counts: {'idle':6,...}. draw_fn(anim, i, n, fw, fh) -> RGBA frame (flat colours);
    post(frame) -> finished frame (shade + outline). Returns the sheet."""
    sheet = new_sheet(fw, fh, len(ROWS), 8)
    for r, name in enumerate(ROWS):
        n = counts[name]
        for i in range(n):
            paste_frame(sheet, post(draw_fn(name, i, n, fw, fh)), r, i, fw, fh)
    return sheet


def write_boss_json(bid, name, max_hp, frame, counts, body, speed, fps=None, scale=1.0, extra_loop=None):
    fps = fps or {"idle": 8, "move": 10, "attack": 10, "hurt": 12, "death": 10}
    anims = {}
    for r, a in enumerate(ROWS):
        anims[a] = {"row": r, "frames": counts[a], "fps": fps[a], "loop": a in ("idle", "move")}
    path = os.path.join(ROOT, "data", "bosses", bid + ".json")
    old = {}
    if os.path.exists(path):
        old = json.load(open(path))
    data = {"id": bid, "name": name, "max_hp": max_hp, "scale": scale,
            "sheet": f"res://assets/sprites/bosses/{bid}.png", "frame": list(frame), "anims": anims,
            "body": list(body), "feet_offset": frame[1] // 2, "phases": [1.0, 0.5], "speed": speed,
            "behavior": old.get("behavior", {})}
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        json.dump(data, f, indent=1)
        f.write("\n")


def export(bid, sheet, preview=True):
    save_sheet(os.path.join(ROOT, "assets", "sprites", "bosses", bid + ".png"), sheet)
    if preview:
        os.makedirs(SCRATCH, exist_ok=True)
        sheet.resize((sheet.width * 3, sheet.height * 3), Image.NEAREST).save(f"{SCRATCH}/{bid}_prev.png")
        # opaque dark bg preview
        bg = Image.new("RGBA", sheet.size, (58, 66, 96, 255))
        bg.alpha_composite(sheet)
        bg.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save(f"{SCRATCH}/{bid}_prev_bg.png")


def ellipse_rot(d, cx, cy, rx, ry, ang=0.0, fill=None, outline=None, steps=28):
    """Rotated ellipse as a polygon (ang radians, +ve = clockwise on screen)."""
    ca, sa = math.cos(ang), math.sin(ang)
    pts = []
    for k in range(steps):
        a = k / steps * math.tau
        x, y = math.cos(a) * rx, math.sin(a) * ry
        pts.append((cx + x * ca - y * sa, cy + x * sa + y * ca))
    d.polygon(pts, fill=fill, outline=outline)


def rot(x, y, ang):
    ca, sa = math.cos(ang), math.sin(ang)
    return x * ca - y * sa, x * sa + y * ca


def flash(img, t=.55, color=(255, 255, 255, 255)):
    """Hit flash: blend all opaque pixels toward `color`."""
    out = img.copy()
    for y in range(img.height):
        for x in range(img.width):
            p = img.getpixel((x, y))
            if p[3]:
                out.putpixel((x, y), mix(p, color, t))
    return out
