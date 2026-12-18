import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from boss_common_b import *

BID = "jelly_knight"
FW = FH = 80
COUNTS = {"idle": 6, "move": 6, "attack": 6, "hurt": 2, "death": 8}
S = rgb("#8d97b4"); SD = rgb("#5b6382"); SL = rgb("#c4cce4"); G = rgb("#d9a93e"); GD = rgb("#9a6c20")
J = rgb("#a560dc"); JL = rgb("#cf93f4"); JD = rgb("#6c33a8")
VD = rgb("#1a1230"); GE = rgb("#ffe45a"); GO = rgb("#ff8a3a"); BL = rgb("#e6b8ff")
REG = {S: (SL, SD), J: (JL, JD), G: (rgb("#f3d36e"), GD), SD: (S, rgb("#3e4562")), BL: (rgb("#f5dcff"), JL)}
GROUND = 78


def helmet(d, x, y, eye=0, tilt=0):
    dome(d, x, y, 26, 26, S, 3)
    d.rectangle([x - 13, y - 5, x + 13, y], fill=SD)             # neck rim
    d.rectangle([x - 12, y - 17, x + 13, y - 9], fill=VD)        # visor slit
    d.rectangle([x - 1, y - 24, x + 1, y - 18], fill=SL)         # ridge
    d.rectangle([x - 12, y - 18, x + 13, y - 17], fill=SD)
    ec = [GE, GO, rgb("#ffffff")][eye]
    for ex in (x + 1, x + 8):
        d.rectangle([ex, y - 15, ex + 3, y - 11], fill=ec)
        if eye == 0:
            d.point((ex - 1, y - 13), fill=GO); d.point((ex + 4, y - 13), fill=GO)
    d.rectangle([x + 4, y - 8, x + 7, y - 6], fill=VD)           # breathing holes
    d.rectangle([x + 9, y - 8, x + 12, y - 6], fill=VD)
    d.ellipse([x - 9, y - 22, x - 5, y - 18], fill=SD)           # dent
    d.ellipse([x + 8, y - 4, x + 10, y - 2], fill=SL)
    # jelly plume leaking from the top
    d.ellipse([x - 5, y - 32, x + 5, y - 23], fill=J)
    d.ellipse([x - 3, y - 36, x + 3, y - 29], fill=J)
    d.point((x - 1, y - 34), fill=BL); d.point((x - 2, y - 31), fill=BL)


def shield(d, x, y, w=25, h=44, flat=0):
    if flat:
        poly(d, [(x - 16, y - 2), (x + 16, y - 2), (x + 18, y + 3), (x - 18, y + 3)], G)
        poly(d, [(x - 14, y - 1), (x + 14, y - 1), (x + 15, y + 2), (x - 15, y + 2)], S)
        d.rectangle([x - 3, y - 4, x + 3, y], fill=G)
        return
    hw, t, b = w / 2, y - h / 2, y + h / 2
    out = [(x - hw, t), (x + hw, t), (x + hw, y + 2), (x + hw * .55, b - 8), (x, b), (x - hw * .55, b - 8), (x - hw, y + 2)]
    poly(d, out, G)
    k = 3
    inn = [(x - hw + k, t + k), (x + hw - k, t + k), (x + hw - k, y + 2), (x + hw * .5, b - 10), (x, b - 4), (x - hw * .5, b - 10), (x - hw + k, y + 2)]
    poly(d, inn, S)
    d.rectangle([x - 2, t + k, x + 2, b - 6], fill=SD)                # vertical plate
    d.rectangle([x - hw + k, y - h * .18 - 2, x + hw - k, y - h * .18 + 2], fill=SD)
    d.ellipse([x - 5, y - h * .18 - 5, x + 5, y - h * .18 + 5], fill=G)   # boss
    d.ellipse([x - 3, y - h * .18 - 3, x + 3, y - h * .18 + 3], fill=GD)
    d.ellipse([x - 1, y - h * .18 - 1, x + 1, y - h * .18 + 1], fill=SL)
    # dents + scratches (stolen!)
    d.ellipse([x + 3, y + 5, x + 8, y + 10], fill=SD)
    d.ellipse([x - 9, y - 9, x - 6, y - 6], fill=SD)
    line(d, [(x - 8, y + 6), (x - 3, y + 12)], VD); line(d, [(x - 7, y + 8), (x - 4, y + 13)], VD)
    d.ellipse([x - 7, t + 5, x - 5, t + 7], fill=J)                    # jelly splat
    d.rectangle([x - 6, t + 7, x - 6, t + 10], fill=J)


def sword(d, hx, hy, ang, ln=31):
    """Jelly sword: hilt at (hx,hy), blade pointing along angle (deg from up, + = leaning right)."""
    a = math.radians(ang)
    ux, uy = math.sin(a), -math.cos(a)
    px, py = -uy, ux
    tip = (hx + ux * ln, hy + uy * ln)
    base = (hx + ux * 5, hy + uy * 5)
    poly(d, [(base[0] + px * 4, base[1] + py * 4), (base[0] - px * 4, base[1] - py * 4), tip], J)
    poly(d, [(base[0], base[1]), (base[0] - px * 4, base[1] - py * 4), tip], JL)
    mid = (hx + ux * ln * .55, hy + uy * ln * .55)
    d.point((round(mid[0] + px), round(mid[1] + py)), fill=BL)
    gx, gy = hx + ux * 4, hy + uy * 4
    line(d, [(gx + px * 6, gy + py * 6), (gx - px * 6, gy - py * 6)], G, 2)   # crossguard
    line(d, [(hx, hy), (hx - ux * 5, hy - uy * 5)], SD, 2)


def body(d, cx, g, bob, step=(0, 0), lean=0, melt_goo=0):
    """Legs, skirt jelly, torso. g=ground, bob lifts everything above the legs."""
    for sgn, st in ((-1, step[0]), (1, step[1])):
        lx = cx + sgn * 8
        top = g - 15 - st
        d.rectangle([lx - 5, top, lx + 5, g - 1 - st], fill=S)
        d.rectangle([lx - 6, g - 4 - st, lx + 8, g - st], fill=SD)       # boot
        d.rectangle([lx - 5, top + 5, lx + 5, top + 6], fill=G)          # knee band
        d.point((lx + 2, top + 9), fill=SL)
    y0 = g - 16 - bob
    # jelly skirt / belly
    dome(d, cx + lean, y0 + 1, 34, 14, J, 2.6)
    d.rectangle([cx + lean - 17, y0 - 1, cx + lean + 17, y0 + 1], fill=J)
    for dxk, hh in ((-12, 6), (-3, 9), (7, 5), (13, 7)):                 # drips over greaves
        d.rectangle([cx + dxk, y0, cx + dxk + 2, y0 + hh], fill=J)
        d.point((cx + dxk + 1, y0 + hh + 1), fill=J)
    # breastplate
    t = y0 - 28
    poly(d, [(cx + lean - 15, t), (cx + lean + 15, t), (cx + lean + 12, y0 - 6), (cx + lean - 12, y0 - 6)], S)
    d.rectangle([cx + lean - 1, t + 1, cx + lean + 1, y0 - 8], fill=SL)
    d.rectangle([cx + lean - 12, y0 - 9, cx + lean + 12, y0 - 6], fill=G)        # hem trim
    d.ellipse([cx + lean - 10, t + 7, cx + lean - 5, t + 12], fill=SD)            # dent
    d.ellipse([cx + lean + 5, t + 14, cx + lean + 8, t + 17], fill=SD)
    line(d, [(cx + lean + 4, t + 3), (cx + lean + 9, t + 9)], VD)
    d.rectangle([cx + lean - 12, y0 - 5, cx + lean + 12, y0 - 3], fill=J)         # goo oozing at waist
    # pauldrons
    for sgn in (-1, 1):
        d.ellipse([cx + lean + sgn * 17 - 7, t - 4, cx + lean + sgn * 17 + 7, t + 8], fill=S)
        d.arc([cx + lean + sgn * 17 - 7, t - 4, cx + lean + sgn * 17 + 7, t + 8], 200, 340, fill=SL)
    return t


def pose(anim, i, n):
    p = dict(dx=0, bob=0, step=(0, 0), lean=0, sx=0, sy=0, ang=-22, eye=0, sw=(0, 0), impact=0, flash=0, hx=0, hy=0)
    if anim == "idle":
        p["bob"] = [0, 1, 2, 2, 1, 0][i]; p["sy"] = [0, 0, 1, 1, 0, 0][i]; p["ang"] = -22 + [0, 1, 2, 2, 1, 0][i]
    elif anim == "move":
        ph = i / n * math.tau
        p["step"] = (max(0, round(5 * math.sin(ph))), max(0, round(-5 * math.sin(ph))))
        p["bob"] = abs(round(2 * math.sin(ph))); p["sx"] = round(2 * math.cos(ph)); p["dx"] = round(math.sin(ph))
        p["ang"] = -22 + round(5 * math.sin(ph + 1))
    elif anim == "attack":
        p["sx"], p["sy"] = [(-4, -6), (-7, -10), (-9, -12), (10, 2), (9, 2), (3, 0)][i]
        p["dx"] = [-2, -4, -5, 5, 4, 0][i]; p["lean"] = [-1, -2, -3, 3, 2, 0][i]
        p["bob"] = [0, -1, -2, 1, 1, 0][i]; p["ang"] = [-24, -28, -32, -12, -14, -22][i]
        p["eye"] = 1 if i in (1, 2, 3) else 0; p["impact"] = {3: 1, 4: 2}.get(i, 0)
        p["step"] = [(0, 0), (0, 0), (0, 0), (0, 3), (0, 0), (0, 0)][i]
    elif anim == "hurt":
        p.update(dx=[-4, -2][i], lean=[-3, -1][i], sx=[-4, -2][i], eye=[2, 1][i], flash=[.6, 0][i], bob=[-1, 0][i], ang=[-12, -18][i])
    return p


def draw(anim, i, n, fw, fh):
    p = pose(anim, i, n)
    cx = 36 + p["dx"]; g = GROUND
    im = new_frame(fw, fh); d = ImageDraw.Draw(im)
    if anim == "death":
        return draw_death(i)
    # sword arm behind the body (left)
    t = body(d, cx, g, p["bob"], p["step"], p["lean"])
    hx, hy = cx - 22, t + 22 + p["bob"] * 0
    sword(d, hx, hy + 1, p["ang"])
    # left arm
    d.rectangle([cx - 20, t + 4, cx - 15, t + 20], fill=S)
    d.ellipse([hx - 4, hy - 3, hx + 3, hy + 4], fill=SD)
    helmet(d, cx + 3 + p["lean"], t + 6, p["eye"])
    shield(d, cx + 20 + p["sx"], 47 + p["sy"] - (p["bob"] if p["sx"] < 8 else 0))
    if p["impact"]:
        ix, iy = cx + 36 + p["sx"], 40
        if p["impact"] == 1:
            for k in range(4):
                line(d, [(ix - 14 - k * 3, iy - 8 + k * 6), (ix - 6, iy - 8 + k * 6)], SL)
        else:
            c = rgb("#fff4c8")
            for ax, ay in ((6, 0), (0, 6), (-2, 0), (0, -6), (5, 5), (5, -5), (-4, 4), (-4, -4)):
                line(d, [(ix + ax * .6, iy + ay * .6), (ix + ax * 1.5 + 2, iy + ay * 1.5)], c)
            d.ellipse([ix - 2, iy - 2, ix + 2, iy + 2], fill=c)
    return im


def draw_death(i):
    cx = 36; g = GROUND
    lay = new_frame(FW, FH); d = ImageDraw.Draw(lay)
    k = [0, 0, .12, .3, .5, .68, .82, .9][i]
    if i <= 1:
        body(d, cx + [-3, -5][i], g, 0, (0, 0), -2)
    else:
        body(d, cx, g, 0, (0, 0), 0)
        lay = melt(lay, k)
        d = ImageDraw.Draw(lay)
    # puddle
    if i >= 3:
        w = 30 + i * 3
        d.ellipse([cx - w / 2 + 4, g - 5, cx + w / 2 + 4, g + 1], fill=J)
        d.ellipse([cx - w / 4, g - 8, cx + w / 4, g - 2], fill=JL if False else J)
    # sword drops
    if i <= 2:
        sword(d, cx - 22 - i * 2, 60 + i * 6, -30 - i * 25)
    elif i < 5:
        sword(d, cx - 28, 70, -80, 32)
    else:
        poly(d, [(cx - 36, g - 3), (cx - 6, g - 5), (cx - 6, g - 2), (cx - 36, g)], J)
        d.rectangle([cx - 38, g - 5, cx - 36, g], fill=G)
    # shield falls forward
    if i <= 1:
        shield(d, cx + 22 + [-3, -1][i], 47)
    elif i == 2:
        shield(d, cx + 26, 50, 22, 42)
    elif i == 3:
        shield(d, cx + 32, 58, 12, 30)
    else:
        shield(d, cx + 28, g - 6, flat=1)
    # helmet flies off
    hy = [t for t in (None,)][0]
    hxs = [cx + 3, cx + 2, cx + 1, cx - 8, cx - 14, cx - 16, cx - 16, cx - 16][i]
    hys = [38, 38, 40, 48, 62, 66, 56, 66][i]
    if i >= 5:
        helmet_rest(d, hxs, g)
    else:
        helmet(d, hxs, hys, eye=2 if i < 3 else 1)
    im = lay
    return flash(post(im), .5) if i in (0, 1) and i % 2 == 0 else post(im)


def helmet_rest(d, x, g):
    # helmet lying on its side on the ground, visor glowing faintly
    d.ellipse([x - 12, g - 14, x + 8, g + 1], fill=S)
    d.rectangle([x - 12, g - 6, x + 8, g], fill=S)
    d.rectangle([x - 12, g - 9, x - 4, g - 5], fill=VD)
    d.rectangle([x - 10, g - 8, x - 8, g - 6], fill=rgb("#b8902a"))
    d.ellipse([x - 4, g - 13, x + 2, g - 9], fill=SD)
    d.ellipse([x + 4, g - 18, x + 10, g - 11], fill=J)


def post(im):
    return outline(shade(im, REG))


def build():
    sheet = new_sheet(FW, FH)
    for r, name in enumerate(ROWS):
        n = COUNTS[name]
        for i in range(n):
            if name == "death":
                f = draw_death(i)
            else:
                f = post(draw(name, i, n, FW, FH))
                p = pose(name, i, n)
                if p["flash"]: f = flash(f, p["flash"])
            paste_frame(sheet, f, r, i, FW, FH)
    return sheet


if __name__ == "__main__":
    export(BID, build())
    write_boss_json(BID, "JELLY KNIGHT", 18, (FW, FH), COUNTS, (36, 60), 40)
