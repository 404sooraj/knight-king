"""Mud Slime boss sheet (64x64 frames)."""
import math
from boss_common import *

FW = FH = 64
G = FH - 2  # ground line
MUD = rgb("#7a4e2e"); MUD2 = rgb("#5e3a22")   # body, dark lumps
GOO = rgb("#9a6a3c")                            # wet goo highlights blobs
EYE = rgb("#ffd23a"); EYE_H = rgb("#fff6b0"); DARK = rgb("#2a1810"); TOOTH = rgb("#e8d9b0")
RIM = {MUD: (rgb("#a8744a"), rgb("#4a2c1a")), MUD2: (rgb("#7a4e2e"), rgb("#33200f")),
       GOO: (rgb("#c99a62"), rgb("#6f4526"))}
COUNTS = {"idle": 6, "move": 6, "attack": 6, "hurt": 2, "death": 8}


def body(d, cx, w, h, lean=0.0, sq=0.0):
    sw, sh = squash_stretch(sq)
    w, h = w * sw, h * sh
    # fat low base + leaning top = lumpy mound
    d.ellipse([cx - w / 2, G - h * .62, cx + w / 2, G], fill=MUD)
    d.ellipse([cx - w * .40 + lean, G - h, cx + w * .40 + lean, G - h * .30], fill=MUD)
    d.rectangle([cx - w / 2 + 3, G - 4, cx + w / 2 - 3, G], fill=MUD)
    # dark mud patches and wet lumps
    d.ellipse([cx - w * .46, G - h * .38, cx - w * .2, G - h * .12], fill=MUD2)
    d.ellipse([cx + w * .22, G - h * .45, cx + w * .44, G - h * .2], fill=MUD2)
    d.ellipse([cx + lean - w * .28, G - h * .98, cx + lean - w * .06, G - h * .8], fill=GOO)
    return w, h


def tendrils(d, cx, w, h, t, droop=1.0):
    """Dripping tendrils hanging off the flanks, swaying with t."""
    for k, (fx, ln) in enumerate(((-.5, 14), (-.33, 9), (.34, 10), (.5, 15))):
        x = cx + fx * w + math.sin(t * math.tau + k) * 1.2
        top = G - h * .42
        L = ln * droop
        d.line([x, top, x + math.sin(t * math.tau + k) * 1.5, min(G, top + L)], fill=MUD, width=3)
        d.ellipse([x - 2, min(G, top + L) - 2, x + 2, min(G, top + L) + 2], fill=MUD)


def face(d, cx, h, lean, w, mood="angry", open_=0.0, flash=0.0):
    ey = G - h * .62
    ex = cx + lean * .8
    if mood == "closed":  # hurt squint
        for s in (-1, 1):
            x = ex + s * 10
            d.line([x - 3, ey - 2, x + 3, ey + 2], fill=DARK, width=2)
            d.line([x - 3, ey + 2, x + 3, ey - 2], fill=DARK, width=2)
    elif mood == "dead":
        for s in (-1, 1):
            d.line([ex + s * 8 - 3, ey, ex + s * 8 + 3, ey], fill=DARK, width=2)
    else:
        for s in (-1, 1):
            x = ex + s * 10
            d.ellipse([x - 5.5, ey - 5, x + 5.5, ey + 5], fill=EYE)
            d.ellipse([x - 1, ey - 1, x + 1.5, ey + 2], fill=DARK)  # slit pupil
            d.point((x - 3 * s * 0, ey - 3), fill=EYE_H)
            # angry brow slanting down to the middle
            d.polygon([(x - 6 * s * -1 * -1, ey - 7 + (0 if s < 0 else 0)), (x + 6 * s, ey - 7), (x - 6 * s, ey - 2 + 0), (x - 6 * s, ey - 4)], fill=DARK) if False else None
            d.polygon([(x + 8 * s, ey - 10), (x + 8 * s, ey - 6), (x - 7 * s, ey - 1), (x - 7 * s, ey - 4)], fill=DARK)
    # mouth: jagged
    my = ey + 11
    mh = 2 + int(open_ * 8)
    d.rectangle([ex - 10, my, ex + 10, my + mh], fill=DARK)
    for k in range(-3, 4):
        d.point((ex + k * 3, my), fill=TOOTH); d.point((ex + k * 3, my + 1), fill=TOOTH)
    if open_ > .3:
        for k in range(-2, 3):
            d.point((ex + k * 3, my + mh), fill=TOOTH)
    return ex, ey


def arms(d, cx, h, w, up):
    """Two thick mud fists; `up` 0..1 raises them overhead for the windup."""
    for s in (-1, 1):
        sx = cx + s * w * .46
        sy = G - h * .45
        ex = sx + s * (7 - up * 3)
        ey = sy + 8 - up * 26
        d.line([sx, sy, ex, ey], fill=MUD, width=6)
        d.ellipse([ex - 5, ey - 5, ex + 5, ey + 5], fill=MUD2)


def frame(anim, i, n, fw, fh):
    im = new_frame(fw, fh)
    d = ImageDraw.Draw(im)
    t = i / n
    cx, W, H = 32, 42, 46
    lean, sq, mood, op, up, dr, tdroop, drip = 0, 0, "angry", 0.0, None, 1.0, 1.0, True
    if anim == "idle":  # heavy breathing + swaying
        sq = wave(i, n, 0, .55); lean = wave(i, n, .25, 1.5)
    elif anim == "move":  # lurching roll: stretch forward, then bunch up
        ph = wave(i, n, 0, 1)
        sq = ph * .9; lean = 4 + ph * 3; cx = 31 + i * 0.6; op = .25
    elif anim == "attack":
        seq = [(-.9, -6, .5, 0.1), (-1.0, -8, 1.0, 0.0), (-.7, -7, 1.0, .1), (.9, 8, 0, 0.9), (1.0, 12, 0, 1.0), (-.5, 4, 0, .4)]
        sq, lean, upv, op = seq[i]
        up = upv
        cx = 31 + (4 if i >= 3 else 0) + (0 if i < 3 else 0)
        if i >= 3:
            lean *= .9
    elif anim == "hurt":
        sq = (-1.0, -.5)[i]; lean = (-5, -2)[i]; mood = "closed"; op = .4
    elif anim == "death":
        k = i / (n - 1)
        mood = "dead" if i >= 2 else "closed"
        sq = -1.0; H = 46 * (1 - ease(k) * .8); W = 42 + ease(k) * 8
        lean = -3 * (1 - k); tdroop = 1 - k; op = 0
    h = H
    if anim == "death":
        w2, h2 = W, H
        body(d, cx, W, H * (1 if i < 2 else 1), lean * (1), sq if i < 2 else 0)
        h = H * squash_stretch(sq if i < 2 else 0)[1]
        # puddle that spreads
        pw = 20 + 11 * ease(i / (n - 1))
        d.ellipse([cx - pw, G - 3, cx + pw, G], fill=MUD)
        d.ellipse([cx - pw * .6, G - 6 + 3, cx + pw * .5, G], fill=MUD2)
    else:
        w2, h2 = body(d, cx, W, H, lean, sq)
        h = h2
    if anim == "attack" and up is not None and up > 0 and i < 3:
        arms(d, cx, h, W, up)
    if anim == "attack" and i >= 3:  # strike: fists slammed forward/down
        for s in (1,):
            ex = cx + W * .5 + 8 * (i - 2)
            d.ellipse([ex - 6, G - 10, ex + 6, G - 1], fill=MUD2)
            d.line([cx + W * .3, G - h * .4, ex, G - 6], fill=MUD, width=6)
    if anim == "death" and i >= 5:
        pass
    elif anim != "death" or i < 5:
        face_h = h
        face(d, cx, face_h, lean, W, mood, op if anim != "attack" else (0.5 if i < 3 else 1.0))
    if anim != "death" or i < 3:
        tendrils(d, cx, w2, h2, t, tdroop)
    if drip and anim in ("idle", "move") :
        yy = G - 12 + (i * 4) % 14
        d.ellipse([cx - w2 * .5 + 2, yy, cx - w2 * .5 + 4, yy + 3], fill=GOO)
    if anim == "move":  # flung mud chunks behind
        for k in range(3):
            d.ellipse([cx - w2 / 2 - 4 - k * 3, G - 4 - ((i + k * 2) % 4) * 3, cx - w2 / 2 - 1 - k * 3, G - 1 - ((i + k * 2) % 4) * 3], fill=MUD2)
    if anim == "death":  # bubbles popping in the goo
        for k, (bx, by) in enumerate(((-9, 5), (6, 8), (14, 4), (-17, 3))):
            if i >= 3 + (k % 3):
                r = 1 + (i + k) % 3
                d.ellipse([cx + bx - r, G - by - r, cx + bx + r, G - by + r], fill=GOO)
    if anim == "hurt" and i == 0:  # white flash
        a = im.load()
        for y in range(fh):
            for x in range(fw):
                if a[x, y][3]:
                    a[x, y] = mix(a[x, y], (255, 255, 255, 255), .55)
    if anim == "death":
        k = i / (n - 1)
        im = dissolve(im, max(0, k - .45) * 1.4, seed=5 + i)
    return im


def post(im):
    flashed = im
    base = shade(speckle_wrap(im), RIM)
    out = outline(base)
    return out


def speckle_wrap(im):
    speckle(im, MUD2, 14, 3, only_on=(MUD,))
    speckle(im, GOO, 6, 4, only_on=(MUD,))
    return im


if __name__ == "__main__":
    sheet = build_sheet(FW, FH, COUNTS, frame, post)
    export("mud_slime", sheet)
    write_boss_json("mud_slime", "MUD SLIME", 10, (FW, FH), COUNTS, (30, 30), 40)
