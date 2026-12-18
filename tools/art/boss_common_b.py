"""Extra helpers for frost_slime / jelly_knight / slime_king (builds on boss_common)."""
import math
import random
from boss_common import *


def dome(d, cx, bot, w, h, col, p=2.4, lean=0):
    pts = []
    for k in range(0, 73):
        a = math.pi * k / 72
        c, s = math.cos(a), math.sin(a)
        x = math.copysign(abs(c) ** (2 / p), c)
        y = s ** (2 / p)
        pts.append((cx + x * w / 2 + lean * y, bot - y * h))
    d.polygon(pts, fill=col)


def dome_y(cx, bot, w, h, x, p=2.4):
    f = max(-0.999, min(0.999, (x - cx) / (w / 2)))
    return bot - h * (1 - abs(f) ** p) ** (1 / p)


def flash(img, amt, col=(255, 255, 255, 255)):
    out = img.copy()
    for y in range(img.height):
        for x in range(img.width):
            p = img.getpixel((x, y))
            if p[3]:
                out.putpixel((x, y), mix(p, col, amt))
    return out


def crumble(img, t, seed=3, cell=4, spread=1.0, fade=0.0, floor=None, up=3.0):
    """Break finished image into cell-blocks that scatter, fall and rest on the floor line."""
    r = random.Random(seed)
    fw, fh = img.size
    floor = fh - 2 if floor is None else floor
    out = new_frame(fw, fh)
    cx = fw / 2
    for by in range(0, fh, cell):
        for bx in range(0, fw, cell):
            blk = img.crop((bx, by, bx + cell, by + cell))
            if not blk.getbbox():
                continue
            vx = (bx + cell / 2 - cx) * 0.18 * spread + (r.random() - .5) * 2
            vy = -r.random() * up
            nx = bx + vx * t
            ny = by + vy * t + 0.5 * 0.9 * t * t
            ny = min(ny, floor - cell + 1 - r.randrange(0, 2) * 0)
            if r.random() < fade:
                continue
            out.alpha_composite(blk, (int(round(nx)), int(round(ny))))
    return out


def melt(img, k, fw=None):
    """Squash image about ground centre: k 0..1 (1 = flat puddle)."""
    fw, fh = img.size
    sy = max(0.12, 1 - k * 0.88)
    sx = 1 + k * 0.5
    nw, nh = max(1, int(fw * sx)), max(1, int(fh * sy))
    im = img.resize((nw, nh), Image.NEAREST)
    out = new_frame(fw, fh)
    out.alpha_composite(im, ((fw - nw) // 2, fh - 2 - nh + 1))
    return out


def poly(d, pts, col):
    d.polygon([(round(x), round(y)) for x, y in pts], fill=col)


def line(d, pts, col, w=1):
    d.line([(round(x), round(y)) for x, y in pts], fill=col, width=w)
