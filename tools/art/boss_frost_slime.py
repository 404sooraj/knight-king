import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from boss_common_b import *

BID = "frost_slime"
FW = FH = 64
COUNTS = {"idle": 6, "move": 6, "attack": 6, "hurt": 2, "death": 8}
B = rgb("#6fb2ea"); FL = rgb("#a6dcf7"); FD = rgb("#4a86d0"); CORE = rgb("#3a62b8")
IC = rgb("#cdf0ff"); ICD = rgb("#8cc8ee"); WH = rgb("#f4fdff"); CR = rgb("#243a80")
EYE = rgb("#e8ffff"); PUP = rgb("#12306a"); TOOTH = rgb("#f4fdff"); MOUTH = rgb("#16285e")
REG = {B: (rgb("#8fcdf2"), rgb("#4f90d8")), FL: (rgb("#cdf0ff"), rgb("#7fc0ec")),
       FD: (rgb("#5f9ae0"), rgb("#3a66b8")), IC: (WH, rgb("#9ed4f2")), ICD: (IC, rgb("#6aa8de"))}
CROWN = [(-.78, 5, 4), (-.58, 9, 5), (-.34, 14, 6), (-.1, 10, 5), (.12, 16, 6), (.36, 11, 5), (.6, 8, 5), (.8, 5, 4)]


def draw(anim, i, n, fw, fh):
    s, lift, dx, grow, glow, mouth, squint, cracks, fall = 0, 0, 0, 1.0, 0, 0, 0, 0, 0
    if anim == "idle":
        s = wave(i, n, 0, .6); grow = 1 + .08 * wave(i, n, .25)
    elif anim == "move":
        s = [-.8, .5, 1.0, .5, -.3, -.9][i]; lift = [0, 4, 10, 8, 2, 0][i]; dx = [-1, 0, 1, 1, 0, -1][i]
        mouth = 1 if i in (2, 3) else 0
    elif anim == "attack":
        s = [-.5, -.9, -1.1, 1.2, -1.1, -.3][i]; lift = [0, 0, 0, 10, 0, 0][i]
        grow = [1.1, 1.4, 1.7, 1.9, 1.5, 1.1][i]; glow = [0, .4, 1, 1, .6, 0][i]
        mouth = 1 if i >= 3 else 0; squint = 1 if i < 3 else 0; fall = i - 2 if i >= 3 else 0
    elif anim == "hurt":
        s = [-.7, -.3][i]; dx = [-2, 1][i]; mouth = 1; squint = 2; cracks = 1
    elif anim == "death":
        s = [-.3, -.5, -.6][min(i, 2)]; dx = [-1, 1, -1][min(i, 2)]; cracks = min(3, i + 1); mouth = 1; squint = 2
    ws, hs = squash_stretch(s)
    W, H = 50 * ws, 32 * hs
    cx, bot = fw / 2 + dx, fh - 2 - lift
    im = new_frame(fw, fh); d = ImageDraw.Draw(im)
    # crown icicles behind body top
    for fx, h, bw in CROWN:
        x = cx + fx * W / 2; y = dome_y(cx, bot, W, H, x) + 3
        hh = h * .85 * grow * (1.0 if abs(fx) > .5 else 1.05)
        tilt = fx * 5 * (1 + (grow - 1) * .5)
        poly(d, [(x - bw / 2, y), (x + bw / 2, y), (x + tilt, y - hh)], IC)
        poly(d, [(x - bw / 2, y), (x, y), (x + tilt, y - hh)], ICD)
    dome(d, cx, bot, W, H, B)
    # translucent core + facets
    dome(d, cx, bot, W * .7, H * .55, CORE)
    d.rectangle([cx - W / 2, bot - 2, cx + W / 2, bot + 1], fill=B)
    P = lambda fx, fy: (cx + fx * W / 2, bot - fy * H)
    poly(d, [P(-.75, .1), P(-.5, .85), P(-.2, .15)], FL)
    poly(d, [P(.1, .98), P(.45, .2), P(.8, .75)], FL)
    poly(d, [P(.15, .15), P(.5, .5), P(.3, .05)], FD)
    poly(d, [P(-.9, .4), P(-.65, .75), P(-.7, .2)], FD)
    poly(d, [P(-.3, .95), P(-.1, .5), P(.05, .96)], WH)
    # side shards sprouting from shoulders
    for sgn in (-1, 1):
        x, y = P(sgn * .98, .5)
        poly(d, [(x, y - 5), (x, y + 3), (x + sgn * 6, y - 7 - 2 * (grow - 1))], IC)
    # face
    ey = bot - H * .56
    for sgn in (-1, 1):
        ex = cx + sgn * W * .21
        hgt = [5, 4, 2][squint]
        d.rectangle([ex - 4, ey, ex + 4, ey + hgt], fill=EYE)
        d.rectangle([ex - 2 + (1 if sgn > 0 else 0), ey + (1 if squint < 2 else 0), ex + 1 + (1 if sgn > 0 else 0), ey + hgt], fill=PUP)
        line(d, [(ex - 5, ey - 2 + (1 if sgn < 0 else 0)),
                 (ex + 5, ey - 1 - (1 if sgn < 0 else 0))], CR, 1)
    my = ey + 7
    mh = 5 if mouth else 3
    d.rectangle([cx - 9, my, cx + 9, my + mh], fill=MOUTH)
    for k in range(-8, 9, 3):
        poly(d, [(cx + k, my), (cx + k + 2, my), (cx + k + 1, my + 2)], TOOTH)
    if mouth:
        for k in range(-7, 8, 4):
            poly(d, [(cx + k, my + mh + 1), (cx + k + 2, my + mh + 1), (cx + k + 1, my + mh - 1)], TOOTH)
    # cracks
    if cracks:
        for pts in ([P(-.2, .95), P(-.1, .7), P(-.3, .5), P(-.25, .2)], [P(.4, .8), P(.3, .55), P(.55, .35)],
                    [P(.0, .1), P(.1, .3), P(-.05, .45)]):
            line(d, pts[:1 + cracks * 1 + 1], WH if cracks == 1 else CR, 1)
    if glow:
        for fx, h, bw in CROWN:
            x = cx + fx * W / 2; y = dome_y(cx, bot, W, H, x) - h * grow
            if glow > .3 and fx in (-.34, .12, .6):
                d.point((x + fx * 5, y), fill=WH)
    # falling icicles
    if fall:
        for k, fx in enumerate((-.9, -.55, -.2, .3, .65, .95)):
            y = 3 + fall * 11 + (k % 3) * 5 - 3
            x = cx + fx * 30
            if 0 < y < fh - 10 and (abs(fx) > .5 or lift):
                poly(d, [(x - 2, y - 4), (x + 2, y - 4), (x, y + 5)], IC)
    return im


def post(im):
    return outline(shade(im, REG))


def build():
    sheet = new_sheet(FW, FH)
    for r, name in enumerate(ROWS):
        n = COUNTS[name]
        for i in range(n):
            if name == "death" and i >= 3:
                base = post(draw("death", 2, 8, FW, FH))
                if i == 3: base = flash(base, .6)
                f = crumble(base, (i - 2) * 1.4, seed=7, spread=1.0, fade=[0, .0, .1, .3, .5][i - 3] if i < 7 else .7, up=2.5)
                if i == 7: f = crumble(base, 8, seed=7, spread=1.0, fade=.8, up=2.5)
            else:
                f = post(draw(name, i, n, FW, FH))
                if name == "hurt" and i == 0: f = flash(f, .55)
                if name == "death" and i < 3 and i % 2 == 0: f = flash(f, .35)
            paste_frame(sheet, f, r, i, FW, FH)
    return sheet


if __name__ == "__main__":
    export(BID, build())
    write_boss_json(BID, "FROST SLIME", 16, (FW, FH), COUNTS, (36, 30), 55)
