#!/usr/bin/env python3
"""Draws NPC idle strips, dialogue portraits and cutscene art. Re-runnable: python3 tools/art/npcs.py
Everything is composed from the helpers + palettes below (no per-character copy-paste)."""
import math, os, sys
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "sprites")
OL = (0x1b, 0x1b, 0x2b, 255)


def hx(s, a=255):
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3)) + (255,)


def ramp(base):  # (dark, base, light) from one colour
    return mix(base, (20, 14, 40, 255), 0.38), base, mix(base, (255, 255, 255, 255), 0.35)


class Canvas:
    def __init__(self, w, h, bg=None):
        self.w, self.h = w, h
        self.im = Image.new("RGBA", (w, h), bg or (0, 0, 0, 0))
        self.px = self.im.load()

    def p(self, x, y, c):
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h and c:
            self.px[x, y] = c

    def get(self, x, y):
        return self.px[x, y] if 0 <= x < self.w and 0 <= y < self.h else (0, 0, 0, 0)

    def r(self, x0, y0, x1, y1, c):  # inclusive
        for y in range(int(y0), int(y1) + 1):
            for x in range(int(x0), int(x1) + 1):
                self.p(x, y, c)

    def e(self, cx, cy, rx, ry, c, only_over=None):
        for y in range(int(cy - ry - 1), int(cy + ry + 2)):
            for x in range(int(cx - rx - 1), int(cx + rx + 2)):
                if ((x + .5 - cx) / rx) ** 2 + ((y + .5 - cy) / ry) ** 2 <= 1:
                    if only_over is None or self.get(x, y)[3]:
                        self.p(x, y, c)

    def line(self, x0, y0, x1, y1, c):
        n = max(abs(x1 - x0), abs(y1 - y0), 1)
        for i in range(n + 1):
            self.p(round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n), c)

    def poly(self, pts, c):
        ys = [p[1] for p in pts]
        for y in range(int(min(ys)), int(max(ys)) + 1):
            xs = []
            for i in range(len(pts)):
                (xa, ya), (xb, yb) = pts[i], pts[(i + 1) % len(pts)]
                if ya == yb:
                    continue
                if min(ya, yb) <= y + .5 < max(ya, yb):
                    xs.append(xa + (xb - xa) * (y + .5 - ya) / (yb - ya))
            xs.sort()
            for i in range(0, len(xs) - 1, 2):
                for x in range(round(xs[i]), round(xs[i + 1])):
                    self.p(x, y, c)

    def blob(self, cx, cy, rx, ry, col):
        """lit ellipse: dark rim, base, light top-left, tiny specular"""
        d, b, l = ramp(col)
        self.e(cx, cy, rx, ry, d)
        self.e(cx - .6, cy - .6, rx - 1, ry - 1, b)
        self.e(cx - rx * .35, cy - ry * .4, max(rx * .35, 1), max(ry * .28, 1), l)

    def outline(self, col=OL):
        src = self.im.copy()
        sp = src.load()
        for y in range(self.h):
            for x in range(self.w):
                if sp[x, y][3] == 0:
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        nx, ny = x + dx, y + dy
                        if 0 <= nx < self.w and 0 <= ny < self.h and sp[nx, ny][3] > 0 and sp[nx, ny] != col:
                            self.px[x, y] = col
                            break
        return self

    def mirror_x(self):
        self.im = self.im.transpose(Image.FLIP_LEFT_RIGHT)
        self.px = self.im.load()

    def crop(self):
        bb = self.im.getbbox()
        c = Canvas(bb[2] - bb[0], bb[3] - bb[1])
        c.im.paste(self.im.crop(bb))
        return c

    def scaled(self, k):
        c = Canvas(self.w * k, self.h * k)
        c.im = self.im.resize((self.w * k, self.h * k), Image.NEAREST)
        c.px = c.im.load()
        return c

    def padded(self, w, h, anchor="bottom"):
        c = Canvas(w, h)
        ox = (w - self.w) // 2
        oy = h - self.h if anchor == "bottom" else (h - self.h) // 2
        c.im.paste(self.im, (ox, oy))
        return c

    def save(self, path):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        self.im.save(path)


# ---------------------------------------------------------------- palettes
W = hx("#f4efe2"); K = OL; GOLD = hx("#f2c230"); GOLD_D = hx("#b9811c"); GOLD_L = hx("#fff0a0")
SKIN = hx("#f0b890"); SKIN_D = hx("#c98462"); RED = hx("#d2202c")
SPEC = {
    "elara":   dict(skin=SKIN, hair=hx("#4b2a6b"), robe=hx("#7a3fc4"), trim=GOLD, boot=hx("#3a2058")),
    "bram":    dict(skin=hx("#d9a37c"), hair=hx("#b9bcc4"), robe=hx("#2f5f8f"), trim=hx("#6b4a2a"), boot=hx("#3b2b20")),
    "mirabel": dict(skin=hx("#f0c8a8"), hair=hx("#e4e0f4"), robe=hx("#1f9a96"), trim=hx("#8be0d8"), boot=hx("#1c5456")),
    "pip":     dict(skin=hx("#f0b890"), hair=hx("#7a3a1a"), robe=hx("#f08a1e"), trim=hx("#fff0a0"), boot=hx("#5a3418")),
}


# ---------------------------------------------------------------- NPC parts
def legs(c, s, top, bot):
    for x0 in (12, 16):
        c.r(x0, top, x0 + 3, bot, s["boot"])
    c.r(15, top, 16, bot, K)


def torso(c, s, top, bot, flare=0, w=8):
    x0, x1 = 16 - w // 2, 15 + w // 2
    for y in range(top, bot + 1):
        f = flare * (y - top) // max(bot - top, 1)
        c.r(x0 - f, y, x1 + f, y, s["robe"])
    d = ramp(s["robe"])[0]
    c.r(x1 - 1 + flare, top + 1, x1 + flare, bot, d)  # right side shade
    c.r(x0, top, x1, top, ramp(s["robe"])[2])


def head(c, s, cx, cy, rx=4.4, ry=4.6):
    c.e(cx, cy, rx, ry, SKIN_D if False else mix(s["skin"], (90, 40, 40, 255), .25))
    c.e(cx - .4, cy - .3, rx - .8, ry - .6, s["skin"])


def eyes(c, y, big=False, dx=2):
    for x in (16 - dx - 1, 16 + dx - 1) if not big else (13, 17):
        if big:
            c.r(x, y, x + 1, y + 2, W); c.r(x + 1, y + 1, x + 1, y + 2, K); c.p(x, y, K) if False else None
        else:
            c.p(x, y, K)


def crown(c, y):
    c.r(12, y + 1, 19, y + 2, GOLD)
    for x in (12, 15, 18):
        c.r(x, y - 1, x + 1, y, GOLD)
    c.p(13, y - 1 + 0, GOLD_L); c.p(16, y - 1, GOLD_L)
    c.p(15, y + 1, RED); c.p(16, y + 1, RED) if False else None
    c.r(12, y + 2, 19, y + 2, GOLD_D)


def hair_long(c, s, y):
    c.e(15.5, y + 3, 5.4, 4.8, s["hair"])
    c.r(10, y + 4, 21, y + 11, s["hair"])  # falls behind shoulders


def beard(c, y):
    c.poly([(11, y), (21, y), (20, y + 6), (16, y + 9), (12, y + 6)], hx("#c9ccd4"))
    c.line(13, y + 4, 13, y + 7, hx("#9ea3b0")); c.line(18, y + 4, 18, y + 7, hx("#9ea3b0"))
    c.r(14, y + 1, 17, y + 1, SKIN_D)  # mouth gap hint


def hat_pointy(c, s, y):
    top = ramp(s["robe"])
    c.poly([(16, y - 11), (21, y + 1), (11, y + 1)], top[1])
    c.poly([(16, y - 11), (17, y - 11), (20, y + 1), (18, y + 1)], top[0])
    c.r(8, y + 1, 23, y + 2, top[0]); c.r(9, y + 1, 22, y + 1, top[1])
    c.r(12, y - 1, 19, y, s["trim"])
    c.p(15, y - 1, GOLD); c.p(16, y - 1, GOLD)


def cap(c, s, y, wide=True):
    o = ramp(s["robe"])
    c.e(15.5, y + 2, 5.6, 3.8, o[1])
    c.r(10, y + 2, 21, y + 3, o[0])
    c.r(10, y + 3, 24 if wide else 21, y + 3, o[0])  # brim forward
    c.p(12, y, o[2]); c.p(13, y - 1, o[2])
    c.r(15, y - 2, 16, y - 2, GOLD)  # button


def star(c, x, y, col=GOLD, lit=True):
    c.p(x, y, GOLD_L if lit else col)
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        c.p(x + dx, y + dy, col)
    if lit:
        for dx, dy in ((2, 0), (-2, 0), (0, 2), (0, -2)):
            c.p(x + dx, y + dy, mix(col, W, .5))


def staff(c, f):
    c.r(5, 8, 6, 29, hx("#7a4a24"))
    c.p(6, 10, hx("#4a2a10")); c.r(6, 8, 6, 29, hx("#5a3418"))
    c.poly([(5, 7), (3, 5), (5, 4), (8, 5), (7, 7)], hx("#fff0a0")) if False else None
    star(c, 5, 5, GOLD, lit=(f % 2 == 0))


def lantern(c, f):
    sw = (0, 1, 1, 0)[f]
    c.line(23, 19, 24 + sw, 20, K)
    c.r(22 + sw, 21, 26 + sw, 21, hx("#4a4a58"))
    c.r(22 + sw, 22, 26 + sw, 25, hx("#ffd84a") if f % 2 == 0 else hx("#ffb83a"))
    c.r(23 + sw, 23, 25 + sw, 24, hx("#fff4b0"))
    c.r(22 + sw, 26, 26 + sw, 26, hx("#4a4a58"))
    c.p(22 + sw, 22, hx("#4a4a58")); c.p(26 + sw, 22, hx("#4a4a58")) if False else None
    c.p(21 + sw, 23, mix(hx("#ffd84a"), (0, 0, 0, 0), 0) if False else None) if False else None


def arms(c, s, y, sleeve=None):
    col = sleeve or s["robe"]
    c.r(10, y, 11, y + 5, col); c.r(20, y, 21, y + 5, col)
    c.r(10, y + 5, 11, y + 6, s["skin"]); c.r(20, y + 5, 21, y + 6, s["skin"])


def npc_frame(nid, f):
    s = SPEC[nid]
    c = Canvas(32, 32)
    b = (0, 0, 1, 1)[f]
    small = nid == "pip"
    if nid == "elara":
        legs(c, s, 27, 29)
        hair_long(c, s, 8 + b)
        torso(c, s, 17, 28, flare=3)
        c.r(12, 21, 19, 21, GOLD); c.p(15, 21, GOLD_L); c.p(16, 21, GOLD_L)
        c.r(10, 28, 21, 28, GOLD)  # gold hem
        arms(c, s, 18, s["robe"]); c.r(10, 23, 11, 24, s["skin"])
        head(c, s, 15.5, 12.5 + b)
        c.r(12, 9 + b, 19, 9 + b, s["hair"]); c.r(12, 10 + b, 13, 12 + b, s["hair"]); c.r(18, 10 + b, 19, 12 + b, s["hair"])
        eyes(c, 13 + b); c.p(14, 15 + b, SKIN_D); c.p(15, 15 + b, SKIN_D)
        crown(c, 6 + b)
    elif nid == "bram":
        legs(c, s, 27, 29)
        torso(c, s, 17, 27, flare=1, w=10)
        arms(c, s, 18, hx("#244a70"))
        c.r(11, 24, 20, 24, s["trim"]); c.p(15, 24, GOLD)
        head(c, s, 15.5, 12.5 + b, 4.4, 4.4)
        beard(c, 14 + b)
        cap_s = dict(s, robe=hx("#3d4a66"))
        cap(c, cap_s, 6 + b)
        eyes(c, 12 + b); c.r(13, 11 + b, 14, 11 + b, hx("#8d909c")); c.r(17, 11 + b, 18, 11 + b, hx("#8d909c"))
        c.p(15, 13 + b, SKIN_D); c.p(16, 13 + b, SKIN_D)
        lantern(c, f)
    elif nid == "mirabel":
        legs(c, s, 27, 29)
        torso(c, s, 16, 28, flare=3)
        arms(c, s, 17); c.r(10, 17, 11, 18, hx("#1c6a6c"))
        c.r(12, 20, 19, 20, s["trim"]); c.p(15, 20, GOLD); c.p(16, 20, GOLD)
        c.r(10, 28, 21, 28, ramp(s["robe"])[0])
        c.r(11, 14 + b, 20, 20, s["hair"]) if False else c.r(11, 13 + b, 20, 19 + b, s["hair"])
        head(c, s, 15.5, 12.5 + b, 4.0, 4.3)
        c.r(12, 9 + b, 19, 10 + b, s["hair"]); c.p(12, 11 + b, s["hair"]); c.p(19, 11 + b, s["hair"])
        eyes(c, 12 + b); c.p(15, 14 + b, SKIN_D)
        c.r(14, 15 + b, 17, 15 + b, s["hair"]) if False else None
        hat_pointy(c, s, 8 + b)
        staff(c, f)
        c.r(7, 17, 8, 18, s["skin"]); c.r(8, 17, 10, 18, s["robe"])
    elif nid == "pip":
        legs(c, s, 27, 29)
        torso(c, s, 21, 27, w=8)
        arms(c, s, 21); c.r(10, 24, 11, 25, s["skin"]) if False else None
        c.r(12, 24, 19, 24, hx("#5a3418")); c.p(15, 24, GOLD); c.p(16, 24, GOLD)
        c.e(15.5, 15.5 + b, 5.6, 5.0, mix(s["skin"], (90, 40, 40, 255), .25))
        c.e(15.2, 15.2 + b, 4.9, 4.4, s["skin"])
        c.r(13, 14 + b, 14, 16 + b, W); c.r(17, 14 + b, 18, 16 + b, W)  # big eyes
        c.r(14, 15 + b, 14, 16 + b, K); c.r(18, 15 + b, 18, 16 + b, K)
        c.p(15, 18 + b, SKIN_D); c.p(16, 18 + b, SKIN_D)
        c.p(12, 18 + b, hx("#f08a7a")); c.p(19, 18 + b, hx("#f08a7a"))
        cap(c, s, 8 + b + 1)
        c.line(19, 9 + b, 23, 7 + b, hx("#d2202c")) if (f % 2) else c.line(19, 9 + b, 23, 8 + b, hx("#d2202c"))  # feather
    return c.outline()


# ---------------------------------------------------------------- portraits (48x48)
BG = {"rowan": "#2b3a67", "elara": "#3a2058", "bram": "#1d3a52", "mirabel": "#0f4a4c", "pip": "#5a3418", "glorp": "#16401f",
      "mud_slime": "#3a2a18", "sand_wurm": "#5a4520", "pumpkin_brute": "#2a1e12", "frost_slime": "#16304f",
      "jelly_knight": "#3a1a3a", "slime_king": "#1a0f26"}


def pframe(nid):
    c = Canvas(48, 48, hx(BG[nid]))
    # soft vignette
    for y in range(48):
        for x in range(48):
            if min(x, y, 47 - x, 47 - y) < 2:
                c.px[x, y] = mix(c.px[x, y], (0, 0, 0, 255), .35)
    return c


def face_human(c, s, cx=24, cy=24, rx=13, ry=14):
    c.blob(cx, cy, rx, ry, s["skin"])


def eye_pair(c, y, dx=6, cx=24, col=K, w=3, h=3, white=True):
    for sx in (-1, 1):
        x = cx + sx * dx
        if white:
            c.r(x - 1, y, x + w - 2, y + h - 1, W)
            c.r(x - (1 if sx > 0 else 0) + (1 if sx > 0 else 1) - 1, y + 1, x + 0, y + h - 1, col) if False else None
        c.r(x, y + 1 if white else y, x + 1, y + h - 1, col)


def shoulders(c, col, trim=None, y=40):
    c.e(24, y + 12, 20, 11, ramp(col)[0]); c.e(23.5, y + 12, 19, 10, col)
    c.r(21, y, 26, y + 2, trim or ramp(col)[0])


def portrait(nid):
    c = pframe(nid)
    if nid == "rowan":
        sk = ramp(hx("#b3aaa1"))
        shoulders(c, hx("#7c776f"), hx("#d2202c"))
        c.blob(24, 24, 13, 14, hx("#b3aaa1"))
        c.r(14, 22, 33, 28, hx("#1b1b2b"))  # visor
        c.r(14, 21, 33, 21, sk[2]); c.r(23, 15, 24, 33, sk[0])
        c.r(16, 24, 21, 26, W); c.r(26, 24, 31, 26, W)  # eyes in the slit
        c.r(19, 24, 20, 26, hx("#3a7fd0")); c.r(29, 24, 30, 26, hx("#3a7fd0"))
        c.r(15, 32, 32, 33, hx("#1b1b2b")) if False else None
        c.poly([(22, 11), (27, 5), (34, 4), (33, 10), (26, 14)], hx("#d2202c"))  # plume
        c.poly([(27, 6), (34, 4), (33, 7)], hx("#ff6a6a"))
        c.r(18, 31, 30, 31, sk[0]); c.r(20, 32, 28, 32, sk[0])
    elif nid == "elara":
        s = SPEC["elara"]
        shoulders(c, s["robe"], GOLD)
        c.e(24, 26, 17, 18, s["hair"]); c.r(7, 26, 40, 42, s["hair"])
        shoulders(c, s["robe"], GOLD)
        c.r(15, 40, 33, 41, GOLD)
        face_human(c, s, 24, 25, 11, 12)
        c.poly([(13, 14), (35, 14), (35, 20), (30, 17), (24, 15), (18, 17), (13, 20)], s["hair"])
        eye_pair(c, 24, 5, h=4); c.r(18, 25, 19, 27, hx("#7a3fc4")); c.r(28, 25, 29, 27, hx("#7a3fc4"))
        c.r(17, 23, 20, 23, s["hair"]); c.r(28, 23, 31, 23, s["hair"])
        c.r(22, 31, 26, 31, hx("#c4505a")); c.p(21, 30, SKIN_D); c.p(27, 30, SKIN_D)
        c.r(16, 9, 32, 12, GOLD); c.r(16, 12, 32, 12, GOLD_D)
        for x in (16, 22, 28):
            c.poly([(x, 9), (x + 2, 4), (x + 4, 9)], GOLD)
        c.p(24, 10, RED); c.p(23, 10, RED); c.p(20, 5, GOLD_L); c.p(26, 5, GOLD_L)
    elif nid == "bram":
        s = SPEC["bram"]
        shoulders(c, s["robe"], s["trim"])
        face_human(c, s, 24, 22, 12, 12)
        # beard
        c.poly([(11, 26), (37, 26), (35, 38), (24, 46), (13, 38)], hx("#c9ccd4"))
        c.poly([(24, 28), (35, 27), (34, 38), (24, 46)], hx("#a2a7b4"))
        c.r(20, 29, 28, 30, hx("#6b4a40"))  # mouth
        c.e(24, 25, 5, 2, hx("#d9dce4"))  # moustache
        c.e(24, 21, 3, 3, mix(s["skin"], (160, 80, 60, 255), .3))  # red nose
        eye_pair(c, 17, 6, h=3)
        c.r(15, 15, 20, 16, hx("#8d909c")); c.r(28, 15, 33, 16, hx("#8d909c"))
        c.r(14, 11, 34, 13, ramp(hx("#3d4a66"))[0]); c.e(24, 11, 12, 6, hx("#3d4a66")); c.r(10, 12, 38, 14, ramp(hx("#3d4a66"))[0])
        c.r(12, 20, 13, 21, SKIN_D); c.r(34, 20, 35, 21, SKIN_D)
        c.r(22, 8, 26, 8, GOLD)
    elif nid == "mirabel":
        s = SPEC["mirabel"]
        shoulders(c, s["robe"], s["trim"])
        c.e(24, 28, 16, 17, s["hair"])
        c.r(8, 28, 39, 42, s["hair"]); shoulders(c, s["robe"], s["trim"])
        face_human(c, s, 24, 26, 11, 11)
        eye_pair(c, 24, 5, h=3); c.r(18, 25, 19, 26, hx("#1f9a96")); c.r(28, 25, 29, 26, hx("#1f9a96"))
        c.r(15, 22, 20, 22, s["hair"]); c.r(28, 22, 33, 22, s["hair"])
        c.r(22, 31, 26, 31, hx("#c4505a"))
        # pointy hat
        c.poly([(26, 0), (36, 18), (12, 18)], s["robe"]); c.poly([(26, 0), (28, 2), (36, 18), (30, 18)], ramp(s["robe"])[0])
        c.r(5, 17, 42, 20, ramp(s["robe"])[0]); c.r(6, 17, 41, 18, s["robe"])
        c.r(14, 14, 33, 16, s["trim"]); star(c, 24, 11, GOLD)
        c.p(30, 6, GOLD_L); c.p(20, 8, GOLD_L)
    elif nid == "pip":
        s = SPEC["pip"]
        shoulders(c, s["robe"], s["trim"])
        face_human(c, s, 24, 27, 13, 13)
        c.r(14, 31, 15, 32, hx("#f08a7a")); c.r(33, 31, 34, 32, hx("#f08a7a"))
        for x, y in ((18, 31), (21, 32), (28, 32), (31, 31)):
            c.p(x, y, SKIN_D)
        for sx in (-1, 1):  # big eyes
            x = 24 + sx * 6
            c.e(x, 26, 5, 6, W); c.e(x + 0.5 * sx * -1, 27, 3, 3.5, hx("#5a3a1a")); c.r(x - 1, 26, x, 27, K); c.p(x - 1, 24, W)
        c.r(22, 33, 26, 34, K); c.r(23, 34, 25, 34, hx("#c4505a"))
        # cap
        o = ramp(s["robe"])
        c.e(24, 14, 14, 9, o[1]); c.r(8, 14, 40, 17, o[0]); c.r(9, 14, 39, 15, o[1])
        c.r(30, 16, 42, 18, o[0]); c.r(30, 16, 41, 17, o[1])  # brim
        c.r(22, 4, 26, 5, GOLD)
        c.line(34, 9, 42, 3, hx("#d2202c")); c.line(34, 10, 43, 4, hx("#ff6a6a"))
    elif nid == "glorp":
        slime_king_face(c, hx("#58c84a"), tired=True)
    elif nid == "slime_king":
        slime_king_face(c, hx("#5a2f8a"), tired=False, corrupt=True)
    else:
        boss_face(c, nid)
    return c


def drip(c, x, y0, y1, col):
    c.r(x, y0, x + 1, y1, col); c.p(x, y1 + 1, col)


def slime_king_face(c, col, tired, corrupt=False):
    d, b, l = ramp(col)
    c.blob(24, 29, 20, 16, col)
    c.r(8, 38, 40, 41, b)
    for x in (10, 20, 34):
        drip(c, x, 40, 44, b)
    # eyes
    for sx in (-1, 1):
        x = 24 + sx * 8
        if tired:
            c.e(x, 29, 5, 5, W)
            c.r(x - 1, 29, x + 1, 31, K)
            c.r(x - 6, 22, x + 5, 27, b)  # heavy lid
            c.r(x - 6, 27, x + 5, 27, d)
            c.r(x - 4, 34, x + 3, 34, mix(col, (60, 0, 80, 255), .6))  # bags
        else:
            c.e(x, 29, 5, 5, hx("#ffe14a")); c.r(x - 1, 27, x + 1, 31, hx("#d2202c")); c.p(x, 29, K)
            c.line(x - sx * 5, 21, x + sx * 5, 25, K); c.line(x - sx * 5, 22, x + sx * 5, 26, K)
    if tired:
        c.r(20, 37, 28, 37, d); c.p(19, 38, d); c.p(29, 38, d)  # sad mouth
    else:
        c.r(17, 36, 31, 38, K)
        for x in range(18, 31, 3):
            c.r(x, 36, x + 1, 37, W)
    # crown (tilted)
    cr = GOLD if tired else hx("#b9811c")
    c.r(14, 12, 33, 15, cr); c.r(14, 15, 33, 15, GOLD_D)
    for x in (14, 20, 26, 32):
        c.poly([(x, 12), (x + 1, 6), (x + 3, 12)], cr)
    c.p(24, 13, RED); c.p(23, 13, RED); c.p(18, 13, hx("#3a7fd0"))
    if corrupt:
        for x, y in ((12, 22), (36, 20), (14, 33), (34, 33)):
            c.p(x, y, hx("#ff3a6a")); c.p(x + 1, y, hx("#ff3a6a"))


def brows(c, cx, y, dx, col=K, w=6, thick=2):
    for sx in (-1, 1):
        x = cx + sx * dx
        for t in range(thick):
            c.line(x - sx * (w // 2) * -1 * -1 if False else x + sx * (-w // 2) * -1, y - 3 + t, x - sx * w // 2 * -1 * -1 if False else x - sx * w // 2, y + t, col) if False else None
        c.line(x + sx * w // 2 * -1 * -1 * 0 + (-sx * w // 2) * -1 if False else x + sx * w // 2, y - 3, x - sx * w // 2, y, col)
        c.line(x + sx * w // 2, y - 2, x - sx * w // 2, y + 1, col)


def angry_eyes(c, y, dx=7, cx=24, col=hx("#ffe14a"), pupil=K, r=4):
    for sx in (-1, 1):
        x = cx + sx * dx
        c.e(x, y, r, r - 1, col)
        c.r(x - 1, y - 1, x, y + 1, pupil)
        c.line(x + sx * (r + 1), y - r - 2, x - sx * (r + 1), y - 1, K)
        c.line(x + sx * (r + 1), y - r - 1, x - sx * (r + 1), y, K)


def fangs(c, x0, x1, y, col=W, n=4):
    c.r(x0, y, x1, y + 4, K)
    step = (x1 - x0) / n
    for i in range(n):
        xx = int(x0 + step * i + step / 4)
        c.r(xx, y, xx + 1, y + 2, col)
    c.r(x0 + 2, y + 4, x1 - 2, y + 4, hx("#6a1a2a"))


def boss_face(c, nid):
    if nid == "mud_slime":
        col = hx("#8a5a32")
        c.blob(24, 28, 19, 16, col)
        for x, y in ((14, 36), (30, 38), (36, 30), (12, 24)):
            c.r(x, y, x + 2, y + 1, ramp(col)[0])
        for x in (11, 22, 35):
            drip(c, x, 40, 43, col)
        angry_eyes(c, 26, 7, col=hx("#f4efe2")); fangs(c, 16, 32, 34, n=5)
        c.r(20, 8, 22, 13, hx("#4a8a2a")); c.r(23, 6, 25, 12, hx("#5ab03a"))  # weeds on head
        c.r(27, 9, 29, 13, hx("#4a8a2a"))
    elif nid == "sand_wurm":
        col = hx("#d8b062")
        c.blob(24, 26, 20, 19, col)
        for y in (12, 20, 28):  # body rings
            c.r(10, y, 14, y, ramp(col)[0]); c.r(34, y, 38, y, ramp(col)[0])
        c.e(24, 31, 11, 9, K)  # ring mouth
        c.e(24, 31, 9, 7, hx("#7a2a3a"))
        for i in range(9):  # teeth ring
            a = i / 9 * 2 * math.pi
            tx, ty = 24 + math.cos(a) * 8, 31 + math.sin(a) * 6
            c.r(round(tx) - 1, round(ty) - 1, round(tx), round(ty), W)
        c.e(24, 31, 3, 2, K)
        angry_eyes(c, 14, 10, col=hx("#fff0a0"), r=3)
    elif nid == "pumpkin_brute":
        col = hx("#f07a1a")
        c.blob(24, 27, 20, 17, col)
        for x in (12, 24, 36):
            c.r(x - 1, 12, x, 41, ramp(col)[0])
        c.r(22, 6, 26, 11, hx("#4a7a2a")); c.r(26, 4, 29, 8, hx("#4a7a2a"))
        c.poly([(8, 22), (20, 28), (20, 21), (13, 17)][:3] + [(8, 22)], K) if False else None
        for sx in (-1, 1):  # carved triangle eyes with angry slant
            x = 24 + sx * 8
            c.poly([(x - 4, 24 if sx < 0 else 20), (x + 4, 20 if sx < 0 else 24), (x + 4, 28), (x - 4, 28)], K)
            c.r(x - 1, 25, x + 1, 27, hx("#ffe14a"))
        c.r(13, 34, 35, 38, K)
        for i, x in enumerate(range(14, 34, 4)):
            c.r(x, 34, x + 1, 35, hx("#ffe14a")) if i % 2 == 0 else c.r(x, 37, x + 1, 38, hx("#ffe14a"))
        c.r(14, 34, 34, 34, hx("#ffd04a"))
    elif nid == "frost_slime":
        col = hx("#7ac8f0")
        c.blob(24, 30, 19, 15, col)
        for x, h in ((11, 9), (17, 14), (24, 17), (31, 13), (37, 8)):  # ice spikes
            c.poly([(x - 3, 20), (x, 20 - h + 6), (x + 3, 20)], hx("#d8f4ff"))
            c.line(x, 20 - h + 7, x, 19, hx("#9adcf8"))
        c.r(8, 20, 40, 21, hx("#b8e8ff"))
        angry_eyes(c, 28, 7, col=hx("#1a4a8a"), pupil=hx("#d8f4ff"))
        c.r(15, 36, 33, 39, K); c.r(15, 36, 33, 36, hx("#d8f4ff"))
        for x in range(16, 33, 4):
            c.poly([(x, 36), (x + 2, 36), (x + 1, 39)], hx("#d8f4ff"))
    elif nid == "jelly_knight":
        col = hx("#e060b0")
        c.blob(24, 30, 18, 15, col)
        hel = ramp(hx("#8a8fa0"))
        c.e(24, 20, 15, 12, hel[0]); c.e(23.5, 19.5, 14, 11, hel[1]); c.r(8, 20, 40, 21, hel[0])
        c.r(9, 12, 20, 14, hel[2])
        c.r(22, 6, 26, 28, hel[0]); c.r(23, 6, 24, 28, hel[2])  # nasal bar
        c.r(10, 22, 38, 27, K)  # visor slit
        for sx in (-1, 1):
            x = 24 + sx * 8
            c.r(x - 3, 23, x + 3, 26, hx("#ffe14a")); c.r(x - 1, 23, x + 1, 26, hx("#d2202c"))
            c.line(x + sx * 4, 21, x - sx * 4, 24, hel[0])
        c.poly([(24, 0), (28, 6), (20, 6)], hx("#d2202c"))
        c.r(14, 36, 34, 39, K); c.r(16, 36, 32, 37, W)
        c.r(16, 40, 18, 43, col); c.r(30, 40, 32, 44, col)


# ---------------------------------------------------------------- cutscene art
def upscale_npc(nid, k=3):
    return npc_frame(nid, 0).crop().scaled(k)


def cs_glorp():
    c = Canvas(128, 112)
    col = hx("#58c84a"); d, b, l = ramp(col)
    c.blob(64, 66, 58, 40, col)
    c.r(8, 84, 120, 100, b)
    c.e(64, 100, 56, 8, b)
    for x in (16, 44, 84, 108):
        c.r(x, 98, x + 5, 108, b); c.r(x, 108, x + 5, 108, d)
    for sx in (-1, 1):
        x = 64 + sx * 23
        c.e(x, 68, 12, 12, W); c.e(x, 71, 5, 6, K); c.p(x - 2, 68, W)
        c.r(x - 13, 52, x + 12, 66, b); c.r(x - 13, 66, x + 12, 67, d)  # droopy lids
        c.r(x - 9, 80, x + 9, 81, mix(col, (60, 0, 80, 255), .5))
    c.r(48, 90, 80, 91, d); c.r(44, 88, 47, 89, d); c.r(81, 88, 84, 89, d)
    for x in (28, 68, 84):
        c.p(x, 96, l)
    crown_on(c, 64, 30, 1.0)
    c.p(14, 70, l); c.p(15, 60, l)
    return c.outline()


def crown_on(c, cx, y, k):
    c.r(cx - 22, y, cx + 21, y + 9, GOLD); c.r(cx - 22, y + 8, cx + 21, y + 9, GOLD_D); c.r(cx - 22, y, cx + 21, y + 1, GOLD_L)
    for x in (-22, -11, 0, 11, 19):
        c.poly([(cx + x, y), (cx + x + 3, y - 12), (cx + x + 6, y)], GOLD)
        c.r(cx + x + 2, y - 8, cx + x + 3, y - 2, GOLD_L)
    for x, col in ((-14, RED), (-2, hx("#3a7fd0")), (10, RED)):
        c.r(cx + x, y + 3, cx + x + 3, y + 6, col); c.p(cx + x, y + 3, W)


def cs_slime():
    c = Canvas(56, 44)
    col = hx("#58c84a"); d, b, l = ramp(col)
    c.blob(28, 28, 24, 14, col); c.r(4, 34, 52, 40, b)
    c.e(28, 40, 24, 3, b)
    for sx in (-1, 1):
        c.r(28 + sx * 8 - 2, 22, 28 + sx * 8 + 2, 29, W); c.r(28 + sx * 8 - (1 if sx < 0 else 0), 25, 28 + sx * 8 + (1 if sx > 0 else 0), 29, K)
    c.r(24, 33, 32, 33, d)
    return c.outline()


def cs_crown():
    c = Canvas(80, 80)
    glow = hx("#ffe88a")
    for y in range(80):  # radial glow
        for x in range(80):
            dd = math.hypot(x - 40, y - 42)
            if dd < 38:
                a = int(max(0, 1 - dd / 38) ** 1.2 * 200)
                if (x + y) % 2 == 0 or a > 60:
                    c.px[x, y] = (255, 232, 138, a)
    # body
    c.r(14, 44, 65, 58, GOLD); c.r(14, 56, 65, 58, GOLD_D); c.r(14, 44, 65, 46, GOLD_L)
    for x in (14, 28, 40, 52):
        c.poly([(x, 44), (x + 2, 22), (x + 6, 40), (x + 9, 44)][:4], GOLD)
        c.r(x + 1, 24, x + 2, 28, GOLD_L)
    c.poly([(36, 44), (40, 18), (44, 44)], GOLD); c.r(39, 20, 40, 30, GOLD_L)
    for x, col in ((20, RED), (37, hx("#3a7fd0")), (54, RED)):
        c.r(x, 49, x + 5, 54, col); c.r(x + 1, 50, x + 2, 51, W)
    for x, y in ((12, 20), (66, 24), (20, 66), (60, 68), (40, 8)):
        star(c, x, y, GOLD, True)
    # outline only on crown body (not glow): do outline then it will hug glow too; keep soft
    return c


def cs_lantern():
    c = Canvas(48, 72)
    gl = hx("#ffd84a")
    for y in range(72):
        for x in range(48):
            dd = math.hypot(x - 24, y - 42)
            if dd < 24 and (x + y) % 2 == 0:
                c.px[x, y] = (255, 216, 74, int(max(0, 1 - dd / 24) * 110))
    iron = hx("#4a4a58"); il = hx("#7a7a8c")
    c.e(24, 8, 8, 6, None) if False else None
    c.line(14, 12, 24, 3, iron); c.line(34, 12, 24, 3, iron); c.r(23, 0, 24, 4, iron)
    c.r(12, 12, 35, 15, iron); c.r(12, 12, 35, 12, il)
    c.r(14, 16, 33, 58, gl); c.r(18, 24, 29, 52, hx("#fff4b0")); c.r(21, 30, 26, 46, W)
    c.r(14, 16, 15, 58, hx("#ffb83a")); c.r(32, 16, 33, 58, hx("#ffb83a"))
    for x in (14, 23, 32):
        c.r(x, 16, x + 1, 58, iron)
    c.r(12, 58, 35, 63, iron); c.r(12, 58, 35, 59, il)
    return c.outline()


def cs_cap():
    c = Canvas(64, 48)
    o = ramp(SPEC["pip"]["robe"])
    c.e(26, 30, 22, 17, o[0]); c.e(25.5, 29.5, 21, 16, o[1]); c.e(18, 22, 8, 6, o[2])
    c.r(4, 38, 40, 41, o[0]); c.r(4, 38, 38, 39, o[1])
    c.poly([(30, 36), (60, 40), (56, 44), (30, 44)], o[0]); c.poly([(30, 36), (58, 40), (30, 41)], o[1])
    c.r(24, 6, 29, 11, GOLD); c.r(25, 7, 26, 8, GOLD_L)
    c.poly([(36, 20), (62, 6), (58, 14), (40, 28)], RED); c.line(40, 20, 60, 8, hx("#ff6a6a"))
    return c.outline()


def cs_tower():
    c = Canvas(72, 152)
    st = hx("#8a8794"); d, b, l = ramp(st)
    c.r(16, 40, 55, 147, b); c.r(46, 40, 55, 147, d); c.r(16, 40, 19, 147, l)
    for y in range(44, 148, 8):  # brick rows
        c.r(16, y, 55, y, d)
        for x in range(20 + (y // 8 % 2) * 6, 55, 12):
            c.r(x, y, x, y + 7, d)
    c.r(10, 28, 61, 38, b); c.r(10, 36, 61, 38, d); c.r(10, 28, 61, 29, l)
    for x in range(10, 62, 10):
        c.r(x, 20, x + 5, 28, b); c.r(x + 4, 20, x + 5, 28, d)
    c.poly([(36, 0), (62, 20), (10, 20)], hx("#7a3fc4")) if False else None
    c.r(28, 12, 43, 28, b)
    c.poly([(26, 14), (36, -8 + 8), (46, 14)], hx("#7a3fc4")); c.r(28, 12, 43, 16, hx("#7a3fc4"))
    c.r(35, 0, 36, 10, K); c.poly([(37, 1), (46, 3), (37, 6)], GOLD)
    for y in (56, 80, 102):  # windows w/ light
        c.r(31, y, 40, y + 12, K); c.r(32, y + 2, 39, y + 11, hx("#ffd84a")); c.r(35, y + 2, 36, y + 11, hx("#c98a1a"))
        c.e(35.5, y + 2, 4, 2, hx("#ffd84a"))
    c.r(26, 122, 45, 147, hx("#5a3418")); c.e(35.5, 124, 10, 4, hx("#5a3418")); c.r(35, 124, 36, 147, hx("#3a2410"))
    c.r(10, 144, 61, 151, d)
    return c.outline()


def cs_island():
    c = Canvas(136, 88)
    g = ramp(hx("#5ab03a")); e = ramp(hx("#8a5a32"))
    # rock underside, inverted
    c.poly([(6, 34), (130, 34), (116, 50), (100, 64), (84, 72), (68, 86), (52, 70), (34, 60), (18, 48)], e[1])
    c.poly([(70, 34), (130, 34), (116, 50), (100, 64), (84, 72), (68, 86), (68, 60)], e[0])
    c.poly([(6, 34), (30, 34), (22, 50), (34, 60)], e[2])
    for x, y in ((30, 44), (54, 50), (88, 46), (76, 62), (46, 38)):
        c.r(x, y, x + 3, y + 1, e[0])
    # grass cap
    c.e(68, 32, 64, 12, g[0]); c.e(67, 31, 63, 10, g[1]); c.e(50, 27, 30, 4, g[2])
    # roots dangling
    for x in (24, 40, 96, 110):
        c.r(x, 40, x, 52, hx("#3a7a1a"))
    # small tree + flowers
    c.r(88, 14, 90, 26, hx("#6a4220")); c.e(89, 11, 10, 9, g[0]); c.e(88, 10, 9, 8, g[1]); c.e(85, 7, 4, 3, g[2])
    for x, col in ((30, RED), (44, GOLD), (60, hx("#ff8aa8")), (72, W)):
        c.r(x, 26, x, 28, hx("#3a7a1a")); c.p(x, 25, col)
    return c.outline()


def cs_flag():
    c = Canvas(56, 80)
    c.r(10, 6, 12, 77, hx("#d9d3c0")); c.r(12, 6, 12, 77, hx("#8d8a7a")); c.e(11, 5, 3, 3, GOLD)
    c.r(4, 74, 20, 77, hx("#7c776f"))
    fl = hx("#d2202c"); d, b, l = ramp(fl)
    for y in range(10, 38):
        wv = int(math.sin(y / 3.5) * 2)
        c.r(13, y, 48 + wv - (y - 10) // 4 * (0 if y < 24 else 1), y, b)
    for y in range(10, 38):
        wv = int(math.sin(y / 3.5) * 2)
        c.p(48 + wv - (y - 10) // 4 * (0 if y < 24 else 1), y, d); c.p(14, y, l)
    c.r(24, 20, 36, 24, GOLD); c.r(29, 16, 31, 30, GOLD)  # emblem cross
    return c.outline()


def cs_wave():
    c = Canvas(144, 80)
    nv = ramp(hx("#1d4a8a")); fm = hx("#d8f0ff")
    pts = [(0, 80), (0, 56), (14, 50), (30, 36), (46, 18), (64, 6), (82, 4), (98, 12), (104, 24), (98, 30), (90, 24),
           (84, 22), (88, 32), (104, 42), (124, 48), (144, 54), (144, 80)]
    c.poly(pts, nv[1])
    c.poly([(60, 40), (90, 36), (120, 52), (144, 56), (144, 80), (40, 80)], nv[0])
    c.poly([(14, 50), (30, 38), (46, 20), (64, 8), (80, 8), (50, 24), (30, 44)], hx("#2f6ab4"))
    for i in range(0, 144, 12):  # ripple lines
        c.r(i, 66 + (i // 12 % 2) * 5, i + 6, 66 + (i // 12 % 2) * 5, nv[2])
    for x, y in ((98, 12), (104, 24), (90, 24), (84, 22), (76, 6), (68, 6), (88, 8), (106, 20), (110, 26)):
        c.e(x, y, 3, 2.4, fm)
    for x in range(8, 140, 9):
        c.p(x, 54 + (x // 9 % 3) * 2, fm)
    c.r(0, 56, 144, 57, fm) if False else None
    return c.outline()


def cs_rowan():
    im = Image.open(os.path.join(OUT, "knight.png")).convert("RGBA").crop((0, 0, 32, 32))
    c = Canvas(32, 32); c.im = im; c.px = im.load()
    return c.crop().scaled(5)


def main():
    ids = ["elara", "bram", "mirabel", "pip"]
    for nid in ids:
        strip = Canvas(128, 32)
        for f in range(4):
            strip.im.paste(npc_frame(nid, f).im, (f * 32, 0))
        strip.save(f"{OUT}/npcs/{nid}.png")
    for nid in ["rowan", "elara", "bram", "mirabel", "pip", "glorp", "mud_slime", "sand_wurm", "pumpkin_brute",
                "frost_slime", "jelly_knight", "slime_king"]:
        portrait(nid).save(f"{OUT}/portraits/{nid}.png")
    cs = {"rowan": cs_rowan(), "glorp": cs_glorp(), "slime": cs_slime(), "crown": cs_crown(), "lantern": cs_lantern(),
          "cap": cs_cap(), "tower": cs_tower(), "island": cs_island(), "flag": cs_flag(), "wave": cs_wave()}
    for nid in ids:
        cs[nid] = upscale_npc(nid, 4 if nid != "pip" else 5)
    for k, v in cs.items():
        v.save(f"{OUT}/cutscene/{k}.png")


if __name__ == "__main__":
    main()
