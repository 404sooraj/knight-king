"""Sand Wurm boss sheet (80x80 frames): segmented worm erupting from a sand mound, ring-of-teeth maw."""
import math
from boss_common import *

FW = FH = 80
G = FH - 2
SK, SK_D, SK_L = rgb("#d9a05b"), rgb("#a8693a"), rgb("#f0cf8a")
LINE = rgb("#6e3d22")
BELLY = rgb("#f3d99a")
SAND, SAND_D, SAND_L = rgb("#e6c67a"), rgb("#b8904f"), rgb("#f7e2a6")
THROAT, THROAT_L = rgb("#52122a"), rgb("#8a1f3a")
TOOTH = rgb("#fff4d6"); EYE = rgb("#ff4a2a"); EYE_H = rgb("#ffd0a0")
COUNTS = {"idle": 6, "move": 6, "attack": 6, "hurt": 2, "death": 8}


def spine(bx, ht, lean, sway, ph, n=8):
    pts = []
    for k in range(n):
        u = k / (n - 1)
        x = bx + lean * u ** 1.7 + sway * math.sin(ph + u * 4.0) * u
        y = G - 5 - u * ht
        pts.append((x, y, 15 - 3.5 * u))
    return pts


def mound(d, cx, w, mh=7):
    d.ellipse([cx - w, G - mh, cx + w, G + 6], fill=SAND)
    d.ellipse([cx - w * .8, G - mh - 2, cx + w * .8, G - mh + 5], fill=SAND_L)
    d.ellipse([cx - w * .55, G - mh + 1, cx + w * .55, G - 1], fill=SAND_D)  # dark crater around the worm


def segments(d, pts, scale=1.0, tint=None):
    for k, (x, y, r) in enumerate(pts):
        r *= scale
        dark = k % 2 == 0
        d.ellipse([x - r, y - r * .62, x + r, y + r * .62], fill=SK_D if dark else SK, outline=LINE)
        # glossy highlight + pale belly stripe facing front
        d.ellipse([x - r * .75, y - r * .5, x + r * .25, y - r * .1], fill=SK_L if not dark else SK)
        d.ellipse([x + r * .25, y - r * .2, x + r * .85, y + r * .4], fill=BELLY if not dark else SK_L)


def head(d, hx, hy, ha, op, mood="angry", scale=1.0, tt=0.0):
    hr = 17 * scale
    dx, dy = math.cos(ha), math.sin(ha)
    # crest of spikes at the back of the skull
    for k, off in enumerate((-.9, -.5, -.1)):
        bx_, by_ = rot(-hr * .8, off * hr, ha)
        tx, ty = rot(-hr * 1.5, off * hr * 1.6 - 3, ha)
        px, py = rot(0, 4, ha)
        d.polygon([(hx + bx_, hy + by_ - 3), (hx + bx_ + px, hy + by_ + py), (hx + tx, hy + ty)], fill=SK_D, outline=LINE)
    ellipse_rot(d, hx, hy, hr, hr * .86, ha, fill=SK, outline=LINE)
    ellipse_rot(d, hx - 3, hy - hr * .35, hr * .6, hr * .3, ha, fill=SK_L)
    # maw disc facing forward: squashed ellipse perpendicular to head dir
    mc = (hx + dx * hr * .55, hy + dy * hr * .55)
    ma, mb = hr * (.22 + .3 * op), hr * .82
    ellipse_rot(d, mc[0], mc[1], ma + 2, mb + 2, ha, fill=LINE)
    ellipse_rot(d, mc[0], mc[1], ma + .5, mb, ha, fill=THROAT)
    ellipse_rot(d, mc[0] + dx * 1.5, mc[1] + dy * 1.5, ma * .45, mb * .5, ha, fill=THROAT_L if op > .3 else THROAT)
    n = 7
    for k in range(n):  # ring of teeth pointing to the throat
        a = k / n * math.tau
        px, py = rot(math.cos(a) * (ma + .5), math.sin(a) * mb, ha)
        ix, iy = rot(math.cos(a) * (ma + .5) * .55, math.sin(a) * mb * .6, ha)
        tx, ty = -math.sin(a), math.cos(a)
        tx, ty = rot(tx * (ma + .5) * 0 + 0.0 * 1, ty, ha)  # tangent approx, only direction used below
        ox, oy = rot(-math.sin(a) * (ma + .5), math.cos(a) * mb, ha)
        l = math.hypot(ox, oy) or 1
        ox, oy = ox / l * 2.4, oy / l * 2.4
        d.polygon([(mc[0] + px - ox, mc[1] + py - oy), (mc[0] + px + ox, mc[1] + py + oy), (mc[0] + ix, mc[1] + iy)], fill=TOOTH)
    # eye on top-front with a heavy brow
    ex, ey = rot(hr * .1, -hr * .5, ha)
    ex, ey = hx + ex, hy + ey
    if mood == "closed":
        d.line([ex - 3, ey - 1, ex + 3, ey + 2], fill=LINE, width=2)
        d.line([ex - 3, ey + 2, ex + 3, ey - 1], fill=LINE, width=2)
    elif mood == "dead":
        d.line([ex - 3, ey, ex + 3, ey], fill=LINE, width=2)
    else:
        d.ellipse([ex - 3.5, ey - 3, ex + 3.5, ey + 3], fill=EYE)
        d.point((ex - 1, ey - 1), fill=EYE_H)
        d.polygon([(ex - 6, ey - 7), (ex + 5, ey - 3), (ex + 5, ey - 5)], fill=LINE)


def sand_burst(d, x, y, k, n=7, spread=14, up=12):
    for j in range(n):
        a = -math.pi * (0.1 + 0.8 * j / n)
        r = (k + 1) * spread / 3
        px, py = x + math.cos(a) * r, y + math.sin(a) * r * up / spread + k * k * .8
        d.rectangle([px, py, px + 1, py + 1], fill=SAND_L if j % 2 else SAND_D)


def frame(anim, i, n, fw, fh):
    im = new_frame(fw, fh)
    d = ImageDraw.Draw(im)
    bx, ht, lean, sway, ph, ha, op, mw, mood, hs = 32, 34, 5, 2.0, 0.0, .05, .3, 26, "angry", 1.0
    scale, burst = 1.0, None
    if anim == "idle":
        ph = i / n * math.tau
        ht = 34 + wave(i, n, 0, 2.5); lean = 5 + wave(i, n, .25, 3); ha = .05 + wave(i, n, .5, .12)
        op = .25 + .15 * (1 + wave(i, n, 0, 1)) / 2
    elif anim == "move":  # S-wave undulation + mound shifting
        ph = i / n * math.tau * 1.0
        sway = 7; ht = 31 + wave(i, n, .25, 3); lean = 9 + wave(i, n, 0, 3); ha = .15
        mw = 26 + wave(i, n, .5, 2); op = .35
    elif anim == "attack":
        seq = [(37, -1, -.35, .5), (41, -7, -.75, .9), (42, -9, -.9, 1.0),
               (24, 15, .75, 1.0), (20, 18, .95, .8), (32, 6, .2, .35)]
        ht, lean, ha, op = seq[i]
        sway = 1.5 if i < 3 else 0; mw = 24 + (6 if i >= 3 else 0)
        if i >= 3:
            burst = i - 3
    elif anim == "hurt":
        ht = (30, 33)[i]; lean = (-4, 0)[i]; ha = (-.45, -.2)[i]; op = .8; mood = "closed"; sway = 3 * (1 - i)
    elif anim == "death":
        k = i / (n - 1)
        mood = "closed" if i < 2 else "dead"
        seq_ht = [32, 28, 22, 16, 10, 6, 3, 2]; seq_ln = [-2, 4, 10, 16, 20, 23, 24, 24]; seq_ha = [-.5, -.3, .2, .6, .9, 1.1, 1.2, 1.2]
        ht, lean, ha, op = seq_ht[i], seq_ln[i], seq_ha[i], max(.2, .8 - k)
        mw = 24 + k * 8; sway = 2; scale = 1 - k * .25
    pts = spine(bx, ht, lean, sway, ph)
    pts = [(x, y, r * scale) for x, y, r in pts]
    mound(d, bx + 2, mw)
    segments(d, pts)
    hx, hy = pts[-1][0] + 3, pts[-1][1] - 5
    head(d, hx, hy, ha, op, mood, scale)
    if burst is not None:
        sand_burst(d, hx + 18, G - 4, burst)
        d.ellipse([hx + 12 - burst * 3, G - 3, hx + 24 + burst * 8, G + 3], fill=SAND_L)
    if anim == "move":  # dust kicked behind
        for k in range(4):
            px = bx - mw + 2 - k * 3 + (i % 2); py = G - 3 - ((i + k) % 3) * 3
            d.rectangle([px, py, px + 1, py + 1], fill=SAND_D)
    if anim == "death" and i >= 3:
        for j in range(5):  # goo puddle seeping out
            pw = 6 + j * 3 + i
            d.rectangle([bx - pw + j * 4, G - 1 - j % 2, bx + pw // 2 + j * 3, G], fill=SK_D)
    if anim == "hurt" and i == 0:
        pass
    if anim == "death":
        im = dissolve(im, max(0, k - .5) * 1.5, seed=9 + i)
    return im


def post(im):
    speckle(im, SAND_D, 25, 8, only_on=(SAND,))
    speckle(im, SAND_L, 12, 9, only_on=(SAND,))
    speckle(im, SK_D, 8, 2, only_on=(SK,))
    return outline(shade(im, {SK: (SK_L, SK_D), SAND: (SAND_L, SAND_D)}, band=2))


def build():
    sheet = new_sheet(FW, FH, 5, 8)
    for r, name in enumerate(ROWS):
        for i in range(COUNTS[name]):
            f = frame(name, i, COUNTS[name], FW, FH)
            f = post(f)
            if name == "hurt" and i == 0:
                f = flash(f)
            paste_frame(sheet, f, r, i, FW, FH)
    return sheet


if __name__ == "__main__":
    export("sand_wurm", build())
    write_boss_json("sand_wurm", "SAND WURM", 12, (FW, FH), COUNTS, (30, 54), 50)
