"""Pumpkin Brute boss sheet (64x64 frames): hulking slime inside a carved pumpkin shell."""
import math
from boss_common import *

FW = FH = 64
G = FH - 2
PK, PK_D, PK_L, RIB = rgb("#e8802a"), rgb("#c25f1e"), rgb("#f6a13e"), rgb("#8a3a14")
GOO, GOO_D = rgb("#6fbf4a"), rgb("#4a9a3a")
STEM, STEM_D = rgb("#5f8a2c"), rgb("#3e5a1c")
GLOW, GLOW_H, HOLE = rgb("#ffe24a"), rgb("#fff8b8"), rgb("#2b1408")
COUNTS = {"idle": 6, "move": 6, "attack": 6, "hurt": 2, "death": 8}
REG = {PK: (PK_L, PK_D), PK_D: (PK, rgb("#8f441a")), GOO: (rgb("#a8e07a"), GOO_D), STEM: (rgb("#8fb84a"), STEM_D)}


def shell(d, cx, cy, w, h, split=0.0):
    """Ribbed pumpkin: side lobes behind, centre lobe in front, rib lines between."""
    for s in (-1, 1):
        d.ellipse([cx + s * w * .26 - w * .3, cy - h / 2 + 2, cx + s * w * .26 + w * .3, cy + h / 2 - 1], fill=PK_D)
    d.ellipse([cx - w * .3, cy - h / 2, cx + w * .3, cy + h / 2], fill=PK)
    for s in (-1, 1):
        d.arc([cx + s * w * .3 - 5, cy - h / 2 + 1, cx + s * w * .3 + 5, cy + h / 2 - 1], 90 if s < 0 else 270, 270 if s < 0 else 90, fill=RIB)
    d.arc([cx - w * .5 + 2, cy - h / 2 + 2, cx + w * .5 - 2, cy + h / 2 - 2], 20, 160, fill=RIB)


def stem(d, cx, top, lean=0):
    d.polygon([(cx - 4 + lean, top), (cx + 3 + lean, top), (cx + 5 + lean, top - 8), (cx - 1 + lean, top - 11), (cx - 5 + lean, top - 6)], fill=STEM)
    d.line([cx + 3 + lean, top - 9, cx + 9 + lean, top - 8, cx + 10 + lean, top - 4], fill=STEM_D, width=1)  # curl
    # vines hanging around the shell
    d.line([cx - 4 + lean, top - 1, cx - 14, top + 6, cx - 20, top + 6, cx - 22, top + 12], fill=STEM_D, width=2)
    d.polygon([(cx - 22, top + 12), (cx - 26, top + 10), (cx - 22, top + 16)], fill=STEM)  # leaf


def face(d, cx, cy, glow, mood="angry", jaw=0.0):
    g = GLOW if glow > .35 else rgb("#e0a82a")
    gh = GLOW_H if glow > .7 else GLOW
    if mood in ("closed", "dead"):
        for s in (-1, 1):
            d.line([cx + s * 9 - 4, cy - 3, cx + s * 9 + 4, cy + 1 if mood == "closed" else cy - 3], fill=HOLE, width=2)
        d.line([cx - 8, cy + 8, cx + 8, cy + 8], fill=HOLE, width=2)
        return
    for s in (-1, 1):  # slanted triangular eye holes, outer edge higher
        x = cx + s * 9
        d.polygon([(x - 5 * s * -1 * 0 - 6 * s + 0, cy - 7), (x + 6 * s, cy - 1), (x - 6 * s, cy + 1)] if False else
                  [(x + 6 * s, cy - 8), (x - 6 * s, cy - 1), (x + 6 * s, cy + 2)], fill=HOLE)
        d.polygon([(x + 4 * s, cy - 5), (x - 3 * s, cy - 1), (x + 4 * s, cy)], fill=g)
        d.point((x, cy - 2), fill=gh)
    # nose notch
    d.polygon([(cx, cy + 1), (cx - 2, cy + 5), (cx + 2, cy + 5)], fill=HOLE)
    # wide jagged mouth, glowing from inside
    my, mh = cy + 9, 7 + int(jaw * 5)
    d.polygon([(cx - 15, my - 2), (cx - 9, my + mh - 2), (cx - 5, my + mh - 5), (cx, my + mh), (cx + 5, my + mh - 5), (cx + 9, my + mh - 2), (cx + 15, my - 2),
               (cx + 8, my + 1), (cx, my - 1), (cx - 8, my + 1)], fill=HOLE)
    d.polygon([(cx - 9, my + 1), (cx - 7, my + mh - 4), (cx - 4, my + 1)], fill=g)
    d.polygon([(cx + 9, my + 1), (cx + 7, my + mh - 4), (cx + 4, my + 1)], fill=g)
    d.polygon([(cx - 2, my + 1), (cx, my + mh - 2), (cx + 2, my + 1)], fill=gh if glow > .6 else g)


def arm(d, sx, sy, hx, hy, held=False):
    d.line([sx, sy, (sx + hx) / 2 + (0 if hx > sx else 0), (sy + hy) / 2 + 3, hx, hy], fill=GOO, width=8)
    d.ellipse([hx - 6, hy - 6, hx + 6, hy + 6], fill=GOO)
    d.ellipse([hx - 4, hy - 5, hx + 1, hy - 1], fill=GOO_D)
    if held:  # little pumpkin ready to be hurled
        d.ellipse([hx - 7, hy - 15, hx + 7, hy - 3], fill=PK)
        d.line([hx, hy - 15, hx, hy - 12], fill=STEM, width=2)
        d.line([hx - 2, hy - 14, hx - 2, hy - 4], fill=RIB)
        d.line([hx + 3, hy - 14, hx + 3, hy - 4], fill=RIB)
        d.point((hx - 4, hy - 11), fill=GLOW)


def frame(anim, i, n, fw, fh):
    im = new_frame(fw, fh)
    d = ImageDraw.Draw(im)
    cx, bob, lean, sq, glow, mood, jaw = 32, 0, 0, 0.0, .6, "angry", 0.0
    armL, armR, held, split = (-26, -11), (26, -11), False, 0.0  # hand targets relative to (cx, G)
    if anim == "idle":
        bob = round(wave(i, n, 0, 1.4)); glow = .55 + .3 * wave(i, n, .25, 1); jaw = (1 + wave(i, n, 0, 1)) / 2 * .4
        armL = (-26, -11 + round(wave(i, n, .5, 1.5))); armR = (26, -11 + round(wave(i, n, 0, 1.5)))
    elif anim == "move":  # stomping waddle
        ph = i / n
        bob = -abs(round(wave(i, n, 0, 2.5))); lean = round(wave(i, n, 0, 2.5)); glow = .7
        armL = (-25 - round(wave(i, n, 0, 2)), -11 - round(abs(wave(i, n, 0, 4)))); armR = (25 + round(wave(i, n, .5, 2)), -11 - round(abs(wave(i, n, .5, 4))))
        sq = -abs(wave(i, n, 0, .5))
    elif anim == "attack":
        seq = [  # (lean, bob, right hand (x,y), held, glow, jaw)
            (-2, 2, (24, -22), True, .8, .3), (-4, 3, (16, -36), True, 1.0, .6), (-5, 0, (12, -42), True, 1.0, 1.0),
            (5, 2, (29, -32), True, 1.0, 1.0), (6, 3, (29, -20), False, .8, .7), (2, 0, (26, -13), False, .6, .2)]
        lean, bob, armR, held, glow, jaw = seq[i]
        armL = (-26 - (lean < 0) * 2, -11 + (lean > 3) * 3)
    elif anim == "hurt":
        lean = (-5, -2)[i]; bob = (3, 1)[i]; glow = .2; mood = "closed"; armL = (-27, -22); armR = (26, -22)
    elif anim == "death":
        k = i / (n - 1)
        mood = "closed" if i < 2 else "dead"; glow = max(0, .5 - k); split = max(0, (i - 2) / 5)
        lean = [-3, 3, -2, 0, 0, 0, 0, 0][i]; bob = [0, 2, 4, 8, 12, 14, 15, 16][i]
        armL = (-26, -10 + i); armR = (26, -10 + i)
    # layers: slime skirt, arm behind (left), shell, face, right arm, vines/stem
    sk_w = 44 + (split * 20)
    sk_h = 17 - split * 9
    d.ellipse([cx - sk_w / 2, G - sk_h - bob * 0, cx + sk_w / 2, G], fill=GOO)
    d.rectangle([cx - sk_w / 2 + 4, G - 5, cx + sk_w / 2 - 4, G], fill=GOO)
    ccx, ccy = cx + lean, G - 27 + bob
    if anim == "death" and i >= 3:
        # shell splits into two halves sliding apart and sinking
        hh = max(6, 36 - i * 4)
        for s in (-1, 1):
            hx = ccx + s * (8 + split * 18)
            d.ellipse([hx - 13, G - hh - 2 + i, hx + 13, G + 2], fill=PK_D if s < 0 else PK)
            d.arc([hx - 8, G - hh - 1 + i, hx + 8, G + 1], 60, 120, fill=RIB)
        d.ellipse([ccx - 14, G - 12, ccx + 14, G], fill=GOO_D)
        if i < 6:
            face(d, ccx, G - 22 + i * 3, glow, mood)
    else:
        sx_l, sx_r = ccx - 19, ccx + 19
        shell(d, ccx, ccy, 42 + (1 if sq else 0) * 2, 34 - sq * 3)
        face(d, ccx, ccy - 2, glow, mood, jaw)
        arm(d, sx_l, ccy + 6, cx + armL[0], G + armL[1] + (bob if anim != "death" else 0))
        arm(d, sx_r, ccy + 6, cx + armR[0], G + armR[1] + (0 if anim == "attack" else bob), held)
        stem(d, ccx, ccy - 20, lean)
    if anim == "attack" and i >= 3:  # throw motion trail
        for j in range(3):
            d.line([cx + 30 - j * 6, G - 40 + j * 8 + i * 2, cx + 38 - j * 6, G - 38 + j * 8 + i * 2], fill=PK_L)
    if anim == "death":  # goo splatter bits
        for j, (bx_, by_) in enumerate(((-18, 3), (16, 4), (-6, 6), (24, 2))):
            if i >= 3 + j % 3:
                d.ellipse([cx + bx_ - 2, G - by_ - 1, cx + bx_ + 2, G], fill=GOO)
        im = dissolve(im, max(0, k - .55) * 1.6, seed=3 + i)
    return im


def post(im):
    speckle(im, PK_D, 10, 4, only_on=(PK,))
    speckle(im, rgb("#a8e07a"), 8, 5, only_on=(GOO,))
    return outline(shade(im, REG, band=2))


def build():
    sheet = new_sheet(FW, FH, 5, 8)
    for r, name in enumerate(ROWS):
        for i in range(COUNTS[name]):
            f = post(frame(name, i, COUNTS[name], FW, FH))
            if name == "hurt" and i == 0:
                f = flash(f)
            paste_frame(sheet, f, r, i, FW, FH)
    return sheet


if __name__ == "__main__":
    export("pumpkin_brute", build())
    write_boss_json("pumpkin_brute", "PUMPKIN BRUTE", 14, (FW, FH), COUNTS, (34, 40), 35)
