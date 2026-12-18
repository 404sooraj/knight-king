import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from boss_common_b import *

BID = "slime_king"
FW = FH = 96
COUNTS = {"idle": 6, "move": 6, "attack": 6, "hurt": 2, "death": 8}

THEMES = {
    "normal": dict(B="#2fb89a", L="#7ae8c4", D="#1f8f86", CORE="#17707c", BUB="#a8f5de", GLOW="#d46bff", GLOWD="#8a30c8",
                   EYE="#f4f0a0", PUP="#2a1038", RING="#ffb83a", CRACK="#14566a", CR="#2a2040", CRL="#4a3a6c", SP="#58d8b0", LID="#1f8f86"),
    "rage": dict(B="#b83a6e", L="#f07a9a", D="#7a2468", CORE="#4a1450", BUB="#ff9ab8", GLOW="#ff5030", GLOWD="#c01c30",
                 EYE="#ffd060", PUP="#400010", RING="#ff2020", CRACK="#ffb040", CR="#1c1428", CRL="#5a2a58", SP="#e0508a", LID="#7a2468"),
}


def draw_king(theme, anim, i, n, crown_only=False):
    T = {k: rgb(v) for k, v in THEMES[theme].items()}
    rage = theme == "rage"
    s, lift, dx, lean, glow, mouth, lid, crack, spikes, eyeshut, tilt = 0, 0, 0, 0, .5, 0, 1, 1 if rage else 0, 0, 0, 0
    if anim == "idle":
        s = wave(i, n, 0, .5); glow = .5 + .4 * wave(i, n, .25); lean = round(wave(i, n, .1, 1.2)); eyeshut = 1 if i == 4 and not rage else 0
    elif anim == "move":
        s = [-.6, 0, .7, .4, -.4, -.8][i]; lean = [-2, 1, 4, 5, 2, -2][i]; dx = [-2, 0, 2, 4, 3, 1][i]
        lift = [0, 2, 3, 2, 0, 0][i]; mouth = 1 if i in (2, 3) else 0; glow = .6
    elif anim == "attack":
        s = [.3, .8, 1.2, -1.3, -.9, -.3][i]; lean = [-3, -5, -7, 9, 7, 2][i]; dx = [-2, -3, -4, 5, 4, 0][i]
        glow = [.8, 1, 1, 1, .8, .5][i]; mouth = [0, 1, 1, 2, 2, 1][i]; lid = 0; spikes = [0, 0, 0, 1, 2, 1][i]
        lift = [0, 2, 4, 0, 0, 0][i]; crack = 1 if rage else (1 if i in (2, 3) else 0)
    elif anim == "hurt":
        s = [-.8, -.3][i]; lean = [-5, -2][i]; dx = [-3, -1][i]; eyeshut = 1; mouth = 2; crack = 1; glow = .2
    elif anim == "death":
        s = [-.4, -.5, -.7, -.9, -1.0, -1.0, -1.0, -1.0][i]; lean = [-3, 3, -2, 0, 0, 0, 0, 0][i]; crack = 2; mouth = 2; eyeshut = 1
        glow = [.3, 1, .2, .1, 0, 0, 0, 0][i]; tilt = i
    ws, hs = squash_stretch(s)
    W, H = 76 * ws, 56 * hs
    cx, bot = FW / 2 + dx, FH - 2 - lift
    im = new_frame(FW, FH); d = ImageDraw.Draw(im)
    P = lambda fx, fy: (cx + fx * W / 2 + lean * fy, bot - fy * H)
    ytop = bot - H
    # corrupted glow aura (dither) behind crown
    if glow > .15 and anim != "death" or (anim == "death" and glow > .15):
        gx, gy = cx + lean, ytop - 6
        for yy in range(-14, 8):
            for xx in range(-22, 23):
                r = (xx / 22) ** 2 + (yy / 14) ** 2
                if r < 1 and ((xx + yy) & 1) == 0 and r > 1 - glow * .6 and gy + yy < ytop + 6:
                    d.point((gx + xx, gy + yy), fill=T["GLOWD"])
    # goo spikes fragments (crown of goo)
    for fx, h, bw in ((-.62, 9, 6), (-.42, 14, 7), (.42, 13, 7), (.62, 8, 6), (-.8, 6, 5), (.8, 6, 5)):
        x, y = P(fx, 1 - abs(fx) ** 2.4)[0], dome_y(cx, bot, W, H, cx + fx * W / 2) + 3
        x += lean * (1 - abs(fx) ** 2.4)
        sgn = 1 if fx > 0 else -1
        poly(d, [(x - bw / 2, y), (x + bw / 2, y), (x + sgn * 4, y - h)], T["SP"])
    dome(d, cx, bot, W, H, T["B"], 2.3, lean)
    dome(d, cx, bot, W * .72, H * .5, T["D"], 2.3, lean * .5)
    d.rectangle([cx - W / 2 + 2, bot - 2, cx + W / 2 - 2, bot], fill=T["B"])
    # highlight blobs + bubbles
    poly(d, [P(-.7, .3), P(-.55, .75), P(-.35, .45)], T["L"])
    for fx, fy, r in ((-.6, .2, 2), (.55, .25, 3), (.7, .45, 2), (.2, .12, 2), (-.2, .3, 1)):
        x, y = P(fx, fy)
        d.ellipse([x - r, y - r, x + r, y + r], outline=T["BUB"])
    # arm-like goo bulges on sides
    # face
    ey = bot - H * .56
    for sgn in (-1, 1):
        ex = cx + lean * .55 + sgn * W * .22
        if eyeshut:
            line(d, [(ex - 6, ey + 3), (ex, ey + 5), (ex + 6, ey + 3)], T["PUP"], 2)
            continue
        d.ellipse([ex - 7, ey - 5, ex + 7, ey + 7], fill=T["EYE"])
        px = ex + (2 if sgn > 0 else -2) * 0 + 1
        d.rectangle([px - 2, ey - 1, px + 1, ey + 6], fill=T["RING"] if rage else T["PUP"])
        d.rectangle([px - 1, ey, px, ey + 5], fill=T["PUP"])
        d.point((px - 2, ey), fill=T["EYE"])
        # heavy tired lid + fierce brow slanting down to the centre
        lh = 5 if lid and not rage else 3
        poly(d, [(ex - 7, ey - 5), (ex + 7, ey - 5), (ex + 7, ey - 5 + lh + (3 if sgn < 0 else 0)),
                 (ex - 7, ey - 5 + lh + (3 if sgn > 0 else 0))], T["LID"])
        line(d, [(ex - 7 if sgn > 0 else ex + 7, ey - 7 - 2 * (1 if rage else 0)), (ex + 7 if sgn > 0 else ex - 7, ey - 2 + lh - 1 + 1)], T["PUP"], 2)
        # eye bag
        line(d, [(ex - 5, ey + 8), (ex, ey + 9), (ex + 5, ey + 8)], T["CRACK"] if not rage else T["D"], 1)
    # mouth
    my = ey + 14
    mw = 12 + mouth * 3
    if mouth:
        d.ellipse([cx + lean * .4 - mw, my - 3, cx + lean * .4 + mw, my + 5 + mouth * 3], fill=T["PUP"])
        for k in range(-mw + 3, mw - 2, 5):
            poly(d, [(cx + lean * .4 + k, my - 2), (cx + lean * .4 + k + 3, my - 2), (cx + lean * .4 + k + 1, my + 2)], rgb("#f4f0d8"))
    else:
        line(d, [(cx + lean * .4 - 12, my + 1), (cx + lean * .4 - 6, my + 3), (cx + lean * .4 + 6, my + 3), (cx + lean * .4 + 12, my + 1)], T["PUP"], 2)
        for k in (-6, 0, 6):
            d.point((cx + lean * .4 + k, my + 4), fill=rgb("#f4f0d8"))
    # cracks
    if crack:
        c = T["CRACK"]
        for pts in ([P(-.1, .98), P(-.05, .8), P(-.3, .72), P(-.35, .5)], [P(.5, .85), P(.4, .6), P(.62, .4), P(.55, .2)],
                    [P(.1, .08), P(.18, .28), P(.02, .4)], [P(-.8, .5), P(-.6, .4), P(-.65, .2)]):
            line(d, pts, c, 1)
        if crack > 1:
            for pts in ([P(.2, .7), P(.35, .5)], [P(-.5, .9), P(-.45, .65)]):
                line(d, pts, c, 2)
    # crown: dark ring with spikes + glowing gems
    ct = dome_y(cx, bot, W, H, cx + lean) + 2
    ccx = cx + lean * 1.0
    if anim == "death" and i >= 3:
        return d, im, T, W, H, cx, bot, ytop
    draw_crown(d, ccx, ct, T, glow, tilt=0)
    return d, im, T, W, H, cx, bot, ytop


def draw_crown(d, ccx, ct, T, glow, tilt=0, scale=1.25, broken=False):
    cw = 40 * scale
    d.rectangle([ccx - cw / 2, ct - 5, ccx + cw / 2, ct], fill=T["CR"])
    for k, (fx, h) in enumerate(((-.9, 12), (-.45, 19), (0, 14), (.45, 19), (.9, 12))):
        x = ccx + fx * cw / 2
        poly(d, [(x - 4, ct - 4), (x + 4, ct - 4), (x + fx * 2, ct - 4 - h * scale)], T["CR"])
        poly(d, [(x - 4, ct - 4), (x, ct - 4), (x + fx * 2, ct - 4 - h * scale)], T["CRL"])
        if k in (1, 3):
            d.point((round(x + fx * 2), round(ct - 4 - h * scale)), fill=T["GLOW"])
    gem = T["GLOW"] if glow > .3 else T["GLOWD"]
    for gx in (-10, 0, 10):
        d.rectangle([ccx + gx - 1, ct - 4, ccx + gx + 1, ct - 2], fill=gem)
    d.rectangle([ccx - cw / 2, ct - 1, ccx + cw / 2, ct], fill=T["CRL"])
    if glow > .6:   # corrupted light leaking up from the gems
        for gx, hh in ((-6, 6), (3, 8), (11, 5)):
            d.line([(ccx + gx, ct - 22 - hh), (ccx + gx, ct - 24 - hh)], fill=T["GLOW"])


def post_for(theme):
    T = {k: rgb(v) for k, v in THEMES[theme].items()}
    reg = {T["B"]: (T["L"], T["D"]), T["D"]: (T["B"], T["CORE"]), T["SP"]: (T["L"], T["B"]), T["CR"]: (T["CRL"], rgb("#14101e")),
           T["L"]: (rgb("#c0fff0") if theme == "normal" else rgb("#ffc0d0"), T["B"])}
    return lambda im: outline(shade(im, reg))


def goo_spikes(im, T, n, rage):
    d = ImageDraw.Draw(im)
    base = FH - 2
    for k, (x, h) in enumerate(((60, 8), (68, 14), (76, 20), (84, 13), (91, 8))):
        h = h * (n / 2)
        if h >= 2:
            poly(d, [(x - 3, base), (x + 3, base), (x + 1, base - h)], T["SP"])
    return im


def frame(theme, name, i, n):
    T = {k: rgb(v) for k, v in THEMES[theme].items()}
    post = post_for(theme)
    if name == "death" and i >= 3:
        return death_late(theme, i, T, post)
    d, im, *_ = draw_king(theme, name, i, n)
    if name == "attack":
        spk = [0, 0, 0, 1, 2, 1][i]
        if spk:
            goo_spikes(im, T, spk, theme == "rage")
    f = post(im)
    if (name == "hurt" and i == 0) or (name == "death" and i in (0, 2)):
        f = flash(f, .5)
    return f


def death_late(theme, i, T, post):
    d, im, T, W, H, cx, bot, ytop = draw_king(theme, "death", 3, 8)
    k = [0, 0, 0, .2, .4, .6, .75, .85][i]
    im = melt(im, k)
    d = ImageDraw.Draw(im)
    ground = FH - 2
    # puddle
    pw = 70 + (i - 3) * 4
    d.ellipse([FW / 2 - pw / 2, ground - 6, FW / 2 + pw / 2, ground + 1], fill=T["B"])
    d.ellipse([FW / 2 - pw / 3, ground - 8, FW / 2 + pw / 3, ground - 2], fill=T["B"])
    # sunken face remains: eyes closed lines
    # crown falls from head height onto the puddle, spikes break away
    fall = [0, 0, 0, 30, 36, 40, 42, 43][i] if False else None
    cy = [0, 0, 0, 40, 56, 64, 68, 70][i]
    ccx = FW / 2 + [0, 0, 0, 2, 3, 4, 4, 4][i]
    if i < 6:
        draw_crown(d, ccx, cy + 8, T, [0, 0, 0, .8, .6, .3, .1, 0][i])
    else:
        # crown lying on its side in the goo
        d.rectangle([ccx - 15, ground - 10, ccx + 15, ground - 5], fill=T["CR"])
        for x in (-12, -4, 4, 12):
            poly(d, [(ccx + x - 3, ground - 9), (ccx + x + 3, ground - 9), (ccx + x, ground - 15)], T["CR"])
        d.rectangle([ccx - 1, ground - 9, ccx + 1, ground - 7], fill=T["GLOW"] if i == 6 else T["GLOWD"])
        if i == 7:
            d.point((ccx, ground - 20), fill=T["GLOW"]); d.point((ccx + 3, ground - 24), fill=T["GLOWD"])
    # flung goo droplets
    r = random.Random(i)
    for _ in range(max(0, 9 - i)):
        x = FW / 2 + r.randint(-36, 36); y = ground - 8 - r.randint(0, 40 - i * 4)
        d.rectangle([x, y, x + 1, y + 1], fill=T["B"])
    return post(im)


def build(theme):
    sheet = new_sheet(FW, FH)
    for r, name in enumerate(ROWS):
        n = COUNTS[name]
        for i in range(n):
            paste_frame(sheet, frame(theme, name, i, n), r, i, FW, FH)
    return sheet


if __name__ == "__main__":
    export(BID, build("normal"))
    rage = build("rage")
    export("slime_king_rage", rage)
    write_boss_json(BID, "SLIME KING GLORP", 30, (FW, FH), COUNTS, (56, 50), 30)
    import json
    p = os.path.join(ROOT, "data", "bosses", BID + ".json")
    dd = json.load(open(p)); dd["phases"] = [1.0, 0.66, 0.33]
    dd["rage_sheet"] = "res://assets/sprites/bosses/slime_king_rage.png"
    json.dump(dd, open(p, "w"), indent=1); open(p, "a").write("\n")
