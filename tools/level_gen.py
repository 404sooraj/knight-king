#!/usr/bin/env python3
"""Generates levels/level_01.tscn .. level_30.tscn (6 acts x 5 levels, boss on every 5th).

Run from anywhere:  python3 tools/level_gen.py
Levels are described by short plans at the bottom of this file. Jump rules used
to keep every level beatable (jump ~2.4 tiles high, ~3 tiles far, 4+ with double jump):
  * gaps between static ground are <= 3 tiles (<= 2 when the far side is 1 tile higher)
  * steps up between neighbouring blocks are <= 1 tile
  * wider gaps get a moving platform, or a chain of one-way platforms
"""
import math, os, random

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
T = 16
BOTTOM = 7

BOSS_DIR = 'res://assets/scenes/bosses/'
def HAVE_BOSS(i): return os.path.exists(os.path.join(ROOT, 'assets/scenes/bosses', f'{i}.tscn'))
HAVE_ST = os.path.exists(os.path.join(ROOT, 'assets/scenes/story_trigger.tscn'))

BIO = {  # top tile, fill tiles
    'grass': ((0, 0), [(0, 1), (1, 1), (0, 1)]),
    'sand': ((2, 0), [(2, 1), (3, 1), (2, 1)]),
    'autumn': ((4, 0), [(4, 1), (5, 1), (4, 1)]),
    'ice': ((7, 0), [(6, 1), (8, 1), (6, 1)]),
    'stone': ((6, 0), [(8, 1), (6, 1), (8, 1)]),
}
TREE = [(0, 3), (0, 4), (0, 5)]; BUSH = [(1, 3)]; SBUSH = [(1, 4)]; TBUSH = [(1, 5)]; FLOW = [(1, 6)]
OTREE = [(5, 3), (5, 4), (5, 5)]; OB = [(5, 6)]; OB2 = [(5, 7)]; OB3 = [(5, 8)]
TTREE = [(6, 3), (6, 4), (6, 5)]; TB = [(6, 6)]; TB2 = [(6, 7)]
MUSH_R = [(7, 5)]; MUSH_O = [(7, 6)]; MUSH_P = [(7, 7)]; MUSH_T = [(7, 8)]
SM_R = [(8, 5)]; SM_P = [(8, 7)]; SM_T = [(8, 8)]
CRATE = [(7, 3), (7, 4)]; SIGN = [(8, 3), (8, 4)]; FENCE = [(9, 3)]; PUMP = [(4, 8)]
POT = [(0, 8)]; POT2 = [(1, 7)]
DECOR = {
    'grass': [TREE, TREE, BUSH, SBUSH, TBUSH, FLOW, FENCE, CRATE, SIGN, POT2, 'flower'],
    'sand': ['palm', 'palm', CRATE, PUMP, POT, POT2, FENCE, SBUSH],
    'autumn': [OTREE, OTREE, OB, OB2, OB3, PUMP, PUMP, MUSH_O, SM_R, FENCE, CRATE],
    'ice': [TTREE, TTREE, TB, TB2, MUSH_P, MUSH_T, SM_P, SM_T, CRATE, SIGN],
    'stone': [TTREE, TB, MUSH_P, MUSH_T, SM_P, SM_T, CRATE, FENCE, POT],
}


def s32(v):
    v &= 0xffffffff
    return v - (1 << 32) if v >= 1 << 31 else v


def enc(d):
    out = []
    for (x, y), (ax, ay) in d.items():
        out += [s32(((y & 0xffff) << 16) | (x & 0xffff)), ax << 16, ay]
    return 'PackedInt32Array(' + ', '.join(map(str, out)) + ')'


class Level:
    def __init__(self, n, title, sky, water=0, biome='grass', seed=None):
        self.n, self.title, self.sky, self.water, self.biome = n, title, sky, water, biome
        self.rng = random.Random(seed if seed is not None else n * 1013 + 5)
        self.mid, self.decor, self.bg = {}, {}, {}
        self.coins, self.slimes, self.plats, self.cps, self.picks = [], [], [], [], []
        self.boss = None
        self.boss_id = None
        self.act = 1
        self.nsec = 0
        self.pending_talk, self.talks, self.stories = [], [], []
        self.goal = None
        self.has_boss = False
        self.x, self.surf = 0, 4
        self.reserved = set()
        self.player_pos = (56, 62)
        self.end_x = 0

    # ---- helpers
    def tc(self, x): return x * T + 8
    def coin(self, x, y): self.coins.append((round(x), round(y)))

    def crow(self, x0, x1, y, step=32):
        x = x0
        while x <= x1:
            self.coin(x, y); x += step

    def carc(self, cx, yb, hw, h, n):
        for i in range(n):
            t = -1 + 2 * i / (n - 1)
            self.coin(cx + t * hw, yb - h * (1 - t * t))

    def bio(self, name):
        self.biome = name

    def island(self, x0, n, surf, bottom=BOTTOM):
        top, fills = BIO[self.biome]
        for x in range(x0, x0 + n):
            self.mid[(x, surf)] = top
            for y in range(surf + 1, bottom + 1):
                self.mid[(x, y)] = fills[(x * 7 + y * 3) % len(fills)]

    def put(self, x, surf, tiles):
        for i, t in enumerate(tiles):
            self.decor[(x, surf - len(tiles) + i)] = t

    def palm(self, x, surf):
        self.decor[(x - 1, surf - 4)] = (2, 5); self.decor[(x, surf - 4)] = (3, 5); self.decor[(x + 1, surf - 4)] = (4, 5)
        for i, ay in enumerate((6, 7, 8)):
            self.decor[(x, surf - 3 + i)] = (3, ay)

    def decorate(self, x0, n, surf):
        x = x0 + 1
        while x < x0 + n - 1:
            if x not in self.reserved and self.rng.random() < 0.32:
                k = self.rng.choice(DECOR[self.biome])
                if k == 'palm':
                    if x - 1 > x0 and x + 1 < x0 + n - 1:
                        self.palm(x, surf)
                        x += 2
                elif k == 'flower':
                    self.put(x, surf, FLOW)
                else:
                    self.put(x, surf, k)
            x += 1

    # ---- segments
    def flat(self, n, s=0, p=0, cp=False, pk=None, surf=None, coins=True):
        surf = surf if surf is not None else self.surf
        x0 = self.x
        self.island(x0, n, surf)
        if self.pending_talk and n >= 6:
            key, npc = self.pending_talk.pop(0)
            tx = x0 + n // 2
            self.reserved.update((tx - 1, tx, tx + 1))
            self.talks.append((key, npc, self.tc(tx), surf * T))
            s = p = 0
        if cp:
            cx = x0 + min(2, n // 2)
            self.cps.append((cx, surf)); self.reserved.add(cx)
        if pk:
            px = x0 + n - 3 if n >= 6 else x0 + n // 2
            self.picks.append((pk, self.tc(px), surf * T - 12)); self.reserved.add(px)
        self.decorate(x0, n, surf)
        kinds = ['g'] * s + ['p'] * p
        self.rng.shuffle(kinds)
        for k, kind in enumerate(kinds):
            share = n / (len(kinds) + 1)
            cx = x0 + share * (k + 1)
            lo, hi = x0 * T + 12, (x0 + n) * T - 12
            rng_px = max(16.0, min(share * 8 - 4, 52.0))
            rng_px = min(rng_px, cx * T - lo, hi - cx * T)
            self.slimes.append((kind, round(cx * T), surf * T, round(max(rng_px, 8.0))))
        if coins:
            self.crow(self.tc(x0 + 1), self.tc(x0 + n - 2), surf * T - 14, 32)
        self.x += n
        self.surf = surf
        self.last = (x0, n, surf)

    def gap(self, w):
        yb = self.surf * T - 14
        self.carc(self.x * T + w * 8, yb, w * 8, 14 + 4 * w, 5)
        self.x += w

    def bridge(self, n):
        for i in range(n):
            self.mid[(self.x + i, self.surf)] = (9 + i % 3, 1)
        self.carc(self.x * T + n * 8, self.surf * T - 14, n * 8 - 8, 10, max(5, n // 2))
        self.x += n

    def rise(self, k):
        for _ in range(k):
            if self.surf <= 1:
                break
            self.island(self.x, 2, self.surf - 1)
            self.coin(self.tc(self.x) + 8, (self.surf - 1) * T - 14)
            self.x += 2
            self.surf -= 1

    def fall(self, k):
        for _ in range(k):
            if self.surf >= 4:
                break
            self.island(self.x, 2, self.surf + 1)
            self.coin(self.tc(self.x) + 8, (self.surf + 1) * T - 14)
            self.x += 2
            self.surf += 1

    def pillars(self, k, gapw=2, width=2, spread=1):
        """k stepping-stone pillars; starts with a gap, ends on the last pillar."""
        for i in range(k):
            self.gap(gapw)
            nxt = self.surf + self.rng.choice([-1, 0, 0, 1] if spread else [0])
            nxt = max(1, min(4, nxt))
            nxt = max(nxt, self.surf - 1)
            self.island(self.x, width, nxt)
            if self.rng.random() < 0.5:
                self.put(self.x, nxt, self.rng.choice([PUMP, OB, SBUSH, POT])) if self.biome != 'ice' else None
            self.coin(self.x * T + width * 8, nxt * T - 16)
            self.x += width
            self.surf = nxt

    def chain(self, k):
        """k one-way platforms across water. Starts with a gap, ends with a gap (caller adds ground)."""
        row = self.surf
        for i in range(k):
            self.gap(2) if i == 0 else None
            nrow = max(1, min(4, row + self.rng.choice([-1, 0, 0, 1])))
            nrow = max(nrow, row - 1)
            cx = (self.x + 1) * T
            self.plats.append((cx, nrow * T + 4, None, 0))
            self.crow(cx - 8, cx + 8, nrow * T - 16, 16)
            self.x += 2
            row = nrow
            if i < k - 1:
                self.x += 2  # 2-tile hop to the next platform
        self.x += 2
        self.surf = row
        self.carc(self.x * T - 16, row * T - 14, 16, 14, 3)

    def movegap(self, w=6, vertical=False, dur=2.4):
        top = self.surf * T
        xr = self.x * T
        if vertical:
            w = 5
            self.plats.append((xr + w * 8, top + 4, (0, -24), 1.6))
            self.coin(xr + w * 8, top - 36)
        else:
            self.plats.append((xr + 24, top + 4, (w * T - 48, 0), dur))
            self.crow(xr + 24, xr + w * T - 24, top - 24, 24)
        self.x += w

    def perches(self, n, s=0, p=0, cp=False):
        x0 = self.x
        surf = self.surf
        self.flat(n, s, p, cp)
        a = (x0 + n * 0.35) * T
        b = (x0 + n * 0.65) * T
        self.plats.append((a, surf * T - 32 + 4, None, 0))
        self.plats.append((b, surf * T - 64 + 4, None, 0))
        self.crow(a - 8, a + 8, surf * T - 32 - 16, 16)
        self.crow(b - 8, b + 8, surf * T - 64 - 16, 16)

    def talk(self, key, npc=None):
        """Queue a StoryTrigger NPC; placed on the next flat island (>= 6 tiles), enemy-free."""
        self.pending_talk.append((key, npc or key.split('_', 1)[1]))

    def secret(self, n=10, h=56):
        """Ground with a high platform (h=56 needs the double jump, h=32 does not)."""
        x0 = self.x
        surf = self.surf
        self.nsec += 1
        self.flat(n, 1)
        cx = (x0 + n // 2) * T
        self.plats.append((cx, surf * T - h + 4, None, 0))
        self.crow(cx - 16, cx + 16, surf * T - h - 16, 16)
        self.picks.append(('heart', cx, surf * T - h - 16))

    def start(self, n=10):
        self.flat(n, coins=True)
        self.player_pos = (self.tc(2), self.surf * T - 2)
        self.reserved.update(range(0, 5))

    def goal_tower(self):
        while self.surf > 1:
            self.rise(1)
        x0 = self.x
        self.flat(6, coins=True)
        gx = x0 + 3
        self.goal = (gx, self.surf)
        self.island(x0 + 6, 1, self.surf - 6)
        self.end_x = x0 + 7

    def arena(self, n=28, boss=None):
        """Boss arena. Right-hand wall; goal is locked until the boss dies."""
        x0 = self.x
        surf = self.surf
        self.flat(n, coins=False)
        self.island(x0 + n - 1, 1, surf - 5)
        self.crow(self.tc(x0 + 2), self.tc(x0 + n - 4), surf * T - 14, 48)
        self.picks.append(('heart', self.tc(x0 + 4), surf * T - 12))
        self.picks.append(('heart', self.tc(x0 + n - 6), surf * T - 12))
        self.cps.append((x0 + 1, surf))
        self.boss_id = boss
        self.boss = (round((x0 + n * 0.62) * T), surf * T, 150)
        self.stories.append((f'boss_{boss}_intro', '', self.tc(x0 + 3), surf * T))
        if self.act > 1:
            for k in (0.3, 0.85):
                self.slimes.append(('p', round((x0 + n * k) * T), surf * T, 40))
        self.goal = (x0 + n - 3, surf)
        self.has_boss = True
        self.end_x = x0 + n

    def finish(self):
        # water backdrop + left wall
        self.island(-1, 1, -7)
        w = self.water
        for x in range(-14, self.end_x + 16):
            self.bg[(x, 5)] = (w, 10); self.bg[(x, 6)] = (w, 11); self.bg[(x, 7)] = (w, 11)
            self.bg[(x, 8)] = (w, 12); self.bg[(x, 9)] = (w, 13)

    # ---- output
    def tscn(self):
        o = []
        o.append('[gd_scene format=3]\n')
        o.append('''[ext_resource type="Script" path="res://scripts/level.gd" id="1_lv"]
[ext_resource type="TileSet" path="res://assets/tilesets/world.tres" id="2_ts"]
[ext_resource type="PackedScene" uid="uid://8p1yvuc4go0h" path="res://assets/scenes/player.tscn" id="3_pl"]
[ext_resource type="PackedScene" uid="uid://q7syequ4wwtp" path="res://assets/scenes/platform.tscn" id="4_pf"]
[ext_resource type="PackedScene" uid="uid://4tck1wsxknq0" path="res://assets/scenes/coin.tscn" id="5_co"]
[ext_resource type="PackedScene" uid="uid://cm0m7ipkjsvfx" path="res://assets/scenes/killzone.tscn" id="6_kz"]
[ext_resource type="PackedScene" uid="uid://clhp28spw32b3" path="res://assets/scenes/slime.tscn" id="7_sg"]
[ext_resource type="PackedScene" path="res://assets/scenes/slime_purple.tscn" id="8_sp"]
[ext_resource type="Script" path="res://scripts/moving_platform.gd" id="10_mp"]
[ext_resource type="PackedScene" path="res://assets/scenes/checkpoint.tscn" id="11_cp"]
[ext_resource type="PackedScene" path="res://assets/scenes/hud.tscn" id="12_hud"]
[ext_resource type="PackedScene" path="res://assets/scenes/pickup.tscn" id="13_pk"]
''' + (f'[ext_resource type="PackedScene" path="{BOSS_DIR}{self.boss_id}.tscn" id="9_sb"]\n' if self.boss and HAVE_BOSS(self.boss_id) else '')
          + ('[ext_resource type="PackedScene" path="res://assets/scenes/story_trigger.tscn" id="14_st"]\n' if HAVE_ST else '') + '''

[sub_resource type="WorldBoundaryShape2D" id="WorldBoundaryShape2D_kz"]
''')
        sky = self.sky
        o.append(f'''[node name="Level" type="Node2D"]
script = ExtResource("1_lv")
level_number = {self.n}
act = {self.act}
level_title = "{self.title}"
sky_color = Color({sky[0]}, {sky[1]}, {sky[2]}, 1)
has_boss = {'true' if self.has_boss else 'false'}
''')
        o.append(f'''[node name="TileMap" type="TileMap" parent="."]
tile_set = ExtResource("2_ts")
format = 2
layer_0/name = "Background"
layer_0/tile_data = {enc(self.bg)}
layer_1/name = "Decor"
layer_1/tile_data = {enc(self.decor)}
layer_2/name = "Mid"
layer_2/tile_data = {enc(self.mid)}
''')
        px, py = self.player_pos
        o.append(f'''[node name="Player" parent="." instance=ExtResource("3_pl")]
position = Vector2({round(px)}, {round(py)})

[node name="Camera2D" type="Camera2D" parent="Player"]
position = Vector2(0, -7)
zoom = Vector2(4, 4)
limit_left = -16
limit_right = {(self.end_x + 1) * T}
limit_bottom = 160
limit_smoothed = true
position_smoothing_enabled = true
''')
        o.append('[node name="Coins" type="Node" parent="."]\n')
        # coins are rare: keep roughly 1 in 7 of the placed ones
        for i, (x, y) in enumerate(self.coins[3::7]):
            o.append(f'[node name="Coin{i+1}" parent="Coins" instance=ExtResource("5_co")]\nposition = Vector2({x}, {y})\n')
        o.append('[node name="Pickups" type="Node" parent="."]\n')
        for i, (k, x, y) in enumerate(self.picks):
            o.append(f'[node name="Pickup{i+1}" parent="Pickups" instance=ExtResource("13_pk")]\nposition = Vector2({round(x)}, {round(y)})\nkind = "{k}"\n')
        o.append('[node name="Platforms" type="Node" parent="."]\n')
        for i, (x, y, tr, d) in enumerate(self.plats):
            s = f'[node name="Platform{i+1}" parent="Platforms" instance=ExtResource("4_pf")]\nposition = Vector2({round(x)}, {round(y)})\n'
            if tr:
                s += f'script = ExtResource("10_mp")\ntravel = Vector2({tr[0]}, {tr[1]})\nduration = {d}\n'
            o.append(s)
        o.append('[node name="Checkpoints" type="Node" parent="."]\n')
        for i, (x, surf) in enumerate(self.cps):
            o.append(f'[node name="Checkpoint{i+1}" parent="Checkpoints" instance=ExtResource("11_cp")]\nposition = Vector2({round(self.tc(x))}, {surf*T})\n')
        if self.goal:
            gx, gs = self.goal
            o.append(f'[node name="Goal" parent="Checkpoints" instance=ExtResource("11_cp")]\nposition = Vector2({round(self.tc(gx))}, {gs*T})\nis_goal = true\n')
        o.append('[node name="Enemies" type="Node" parent="."]\n')
        res = {'g': '7_sg', 'p': '8_sp'}
        for i, (k, x, y, r) in enumerate(self.slimes):
            o.append(f'[node name="Slime{i+1}" parent="Enemies" instance=ExtResource("{res[k]}")]\nposition = Vector2({x}, {y})\npatrol_range = {r}.0\n')
        if self.boss:
            x, y, r = self.boss
            if HAVE_BOSS(self.boss_id):
                o.append(f'[node name="Boss" parent="Enemies" instance=ExtResource("9_sb")]\nposition = Vector2({x}, {y})\n')
            else:
                o.append(f'[node name="Boss" type="Marker2D" parent="Enemies"]\nposition = Vector2({x}, {y})\n')
        o.append('[node name="Story" type="Node" parent="."]\n')
        for i, (key, npc, x, y) in enumerate(self.stories + self.talks):
            if HAVE_ST:
                extra = f'\nnpc = "{npc}"' if npc else ''
                o.append(f'[node name="Story{i+1}" parent="Story" instance=ExtResource("14_st")]\nposition = Vector2({round(x)}, {round(y)})\nkey = "{key}"{extra}\n')
            else:
                o.append(f'[node name="Story{i+1}" type="Marker2D" parent="Story"]\nposition = Vector2({round(x)}, {round(y)})\n')
        o.append('[node name="Hud" parent="." instance=ExtResource("12_hud")]\n')
        o.append('''[node name="Killzone" parent="." instance=ExtResource("6_kz")]
position = Vector2(0, 176)

[node name="CollisionShape2D" type="CollisionShape2D" parent="Killzone"]
shape = SubResource("WorldBoundaryShape2D_kz")
''')
        return '\n'.join(o)


def sky(h):
    h = h.lstrip('#')
    return tuple(round(int(h[i:i + 2], 16) / 255, 3) for i in (0, 2, 4))


# ------------------------------------------------------------------ acts + recipes
# name, biome, sky(start->end over the act), water col, boss id, boss arena sky, slime purple fraction,
# enemies per tile at the start of the act (grows within the act)
ACTS = [
    dict(name='GREEN MEADOW', biome='grass', sky=('#b0e0f8', '#bfe9ff'), water=0, boss='mud_slime', purple=0.0, dens=0.10),
    dict(name='SANDY SHORES', biome='sand', sky=('#ffe9c2', '#ffd9a0'), water=1, boss='sand_wurm', purple=0.2, dens=0.14),
    dict(name='AUTUMN WOOD', biome='autumn', sky=('#ffc08a', '#f4a572'), water=1, boss='pumpkin_brute', purple=0.35, dens=0.17),
    dict(name='FROZEN BAY', biome='ice', sky=('#bcd6f2', '#9fc0e8'), water=0, boss='frost_slime', purple=0.45, dens=0.20),
    dict(name='DUSK FORTRESS', biome='stone', sky=('#8a7aaa', '#6a6a9a'), water=3, boss='jelly_knight', purple=0.55, dens=0.23),
    dict(name='SLIME KEEP', biome='stone', sky=('#4b3c68', '#2a1f40'), water=2, boss='slime_king', purple=0.6, dens=0.26),
]
TITLES = [
    'FIRST STEPS', 'ROPE BRIDGES', 'FLOWER FIELDS', 'HILLTOP HOP', 'MUD POND',
    'SANDY SHORES', 'DRIFT DUNES', 'DESERT HEIGHTS', 'SKYFRUIT TRAIL', 'WURM DEN',
    'HARVEST RUN', 'FALLEN LEAVES', 'PUMPKIN PATCH', 'THE LONG ROAD', 'BRUTE HOLLOW',
    'FROZEN BAY', 'GLACIER CLIMB', 'CRYSTAL CAVES', 'WHITE OUT', 'FROST HEART',
    'DUSK GATE', 'RAMPARTS', 'DEAD LANTERNS', 'LAST LIGHT', 'JELLY HALL',
    'SLIME KEEP', 'BOG CELLARS', 'CROWN STAIRS', 'THE CURDLED WING', 'THRONE OF GLORP',
]
# keys read from data/story.json "npc_placement"; defaults if missing
DEFAULT_TALKS = ['L1_elara', 'L3_elara', 'L6_mirabel', 'L8_mirabel', 'L11_pip', 'L12_bram', 'L14_bram',
                 'L17_elara', 'L19_pip', 'L22_pip', 'L26_glorp', 'L28_glorp']
# hand-tuned openers per level: list of (method, args, kwargs), run before the random fill
HAND = {
    1: [('gap', (2,), {}), ('flat', (9,), dict(s=1)), ('bridge', (8,), {}), ('flat', (10,), dict(cp=True))],
    2: [('bridge', (10,), {}), ('flat', (7,), dict(cp=True))],
    8: [('flat', (8,), dict(pk='double_jump'))],
}


def sky(h):
    h = h.lstrip('#')
    return tuple(round(int(h[i:i + 2], 16) / 255, 3) for i in (0, 2, 4))


def lerp_sky(a, b, t):
    ca, cb = sky(a), sky(b)
    return tuple(round(x + (y - x) * t, 3) for x, y in zip(ca, cb))


def story_talks():
    keys = []
    try:
        import json
        with open(os.path.join(ROOT, 'data/story.json')) as f:
            raw = json.load(f).get('npc_placement')
    except Exception:
        raw = None
    import re

    def walk(v):
        if isinstance(v, str) and re.match(r'^L\d+_\w+$', v):
            keys.append(v)
        elif isinstance(v, list):
            for e in v: walk(e)
        elif isinstance(v, dict):
            for k, e in v.items():
                if re.match(r'^L\d+_\w+$', k): keys.append(k)
                else: walk(e)
    if raw is None:
        return list(DEFAULT_TALKS)
    walk(raw)
    return keys or list(DEFAULT_TALKS)


def talks_for(n, talks):
    return [k for k in talks if int(k[1:].split('_')[0]) == n and not k.endswith(('_start', '_end'))]


def build(n, talks):
    ai, idx = (n - 1) // 5, (n - 1) % 5
    A = ACTS[ai]
    d = (n - 1) / 29.0
    rng = random.Random(n * 7919 + 13)
    total = round(110 + d * 110)
    L = Level(n, TITLES[n - 1], lerp_sky(A['sky'][0], A['sky'][1], idx / 4), A['water'], A['biome'])
    L.act = ai + 1
    boss = n % 5 == 0
    pk_dj = n == 8
    L.start(10 if n < 9 else 8)
    state = dict(last_heart=0, last_cp=0, secrets=0)
    dens = A['dens'] + 0.012 * idx
    pf = A['purple'] + 0.03 * idx
    sec_target = 0 if n < 6 else 1 + (n >= 16) + (n >= 24)
    secret_at = [0.35, 0.6, 0.8][:sec_target]
    for k in talks_for(n, talks):
        L.talk(k)

    def flat(nn=None, plain=False):
        nn = nn or rng.randint(7, 10)
        x = L.x
        kw = {}
        if not plain and x > 20:
            e = min(3, nn // 4, int(nn * dens + rng.random()))
            p = sum(rng.random() < pf for _ in range(e))
            kw.update(s=e - p, p=p)
        if nn >= 6 and x - state['last_cp'] >= 40:
            kw['cp'] = True; state['last_cp'] = x
        if nn >= 6 and x - state['last_heart'] >= 50:
            kw['pk'] = 'heart'; state['last_heart'] = x
        L.flat(nn, **kw)

    for m, a, kw in HAND.get(n, []):
        if m == 'flat':
            kw = dict(kw)
            if kw.get('cp'): state['last_cp'] = L.x
            if kw.get('pk') == 'heart': state['last_heart'] = L.x
        getattr(L, m)(*a, **kw)

    limit = total - (33 if boss else 14)
    last = None
    while L.x < limit:
        if secret_at and (L.x - 10) / max(1, limit - 10) >= secret_at[0]:
            secret_at.pop(0)
            L.gap(2 if n >= 8 else 2)
            L.secret(10, h=56 if n >= 8 else 32)
            flat(plain=True)
            state['last_heart'] = L.x - 10
            last = 'secret'
            continue
        opts = [('gap', 3), ('bridge', 2), ('perches', 2), ('rise', 2), ('fall', 2)]
        if n >= 2: opts += [('movegap', 2), ('pillars', 3)]
        if n >= 3: opts += [('chain', 2)]
        if n >= 4: opts += [('vert', 1)]
        if n >= 15: opts += [('movegap', 1), ('chain', 1), ('pillars', 1)]
        opts = [o for o in opts if o[0] != last or o[0] in ('gap', 'pillars')]
        if L.surf <= 2: opts = [o for o in opts if o[0] != 'rise']
        if L.surf >= 4: opts = [o for o in opts if o[0] != 'fall']
        kind = rng.choices([o[0] for o in opts], [o[1] for o in opts])[0]
        last = kind
        gmax = 2 if n < 4 else 3
        if kind == 'gap':
            L.gap(rng.randint(2, gmax)); flat()
        elif kind == 'bridge':
            L.bridge(rng.randint(7, 8 + int(d * 8))); flat()
        elif kind == 'perches':
            nn = rng.randint(9, 11); x = L.x
            kw = {}
            if x > 20:
                e = min(2, int(nn * dens))
                p = sum(rng.random() < pf for _ in range(e)); kw = dict(s=e - p, p=p)
            if x - state['last_cp'] >= 40: kw['cp'] = True; state['last_cp'] = x
            L.perches(nn, **kw)
        elif kind == 'rise':
            L.rise(rng.randint(1, min(3, L.surf - 1))); flat()
        elif kind == 'fall':
            L.fall(rng.randint(1, min(3, 4 - L.surf))); flat()
        elif kind == 'movegap':
            L.movegap(rng.randint(6, 8)); flat()
        elif kind == 'vert':
            L.movegap(vertical=True); flat()
        elif kind == 'pillars':
            L.pillars(rng.randint(3, 3 + min(3, int(d * 4)))); L.gap(2); flat()
        elif kind == 'chain':
            L.chain(rng.randint(3, 3 + min(2, int(d * 3)))); flat()
    while secret_at:  # make sure every scheduled secret exists
        secret_at.pop(0)
        L.gap(2); L.secret(10, h=56 if n >= 8 else 32); flat(plain=True)
    if boss:
        L.gap(3)
        L.arena(30, boss=A['boss'])
    else:
        L.gap(2); L.flat(6)
        L.goal_tower()
    L.finish()
    return L


def check(L):
    """Assert the jump rules on the generated ground. Returns list of violations."""
    bad = []
    surf = {}
    for (x, y) in L.mid:
        if 0 <= x < L.end_x - 1:
            surf[x] = min(surf.get(x, 99), y)
    platx = [p[0] / T for p in L.plats]
    x = 0
    while x < L.end_x - 1:
        if x not in surf:
            a = x
            while x not in surf and x < L.end_x - 1: x += 1
            w = x - a
            if a - 1 not in surf or x not in surf:
                bad.append(f'L{L.n} x{a}: gap touches bounds'); continue
            sl, sr = surf[a - 1], surf[x]
            if any(a - 1.5 <= px <= x + 1.5 for px in platx):
                if w > 24: bad.append(f'L{L.n} x{a}: assisted gap {w} too wide')
                continue
            if w > 3: bad.append(f'L{L.n} x{a}: gap {w} > 3')
            if sr < sl and (w > 2 or sl - sr > 1): bad.append(f'L{L.n} x{a}: gap {w} up {sl - sr}')
            continue
        if x + 1 in surf and surf[x] - surf[x + 1] > 1:
            bad.append(f'L{L.n} x{x}: step up {surf[x] - surf[x + 1]}')
        x += 1
    return bad


if __name__ == '__main__':
    out = os.path.join(ROOT, 'levels')
    os.makedirs(out, exist_ok=True)
    talks = story_talks()
    viol = []
    print(' n act title              biome   w  coins slimes plats cps hearts secrets talks boss')
    for n in range(1, 31):
        L = build(n, talks)
        viol += check(L)
        with open(os.path.join(out, f'level_{n:02d}.tscn'), 'w') as f:
            f.write(L.tscn())
        hearts = sum(1 for p in L.picks if p[0] == 'heart')
        print(f'{n:2d}  {L.act}  {L.title:17s} {L.biome:7s}{L.end_x:4d} {len(L.coins):5d} {len(L.slimes):6d} {len(L.plats):5d} {len(L.cps):3d} {hearts:6d} '
              f'{L.nsec:7d} {len(L.talks):5d} {L.boss_id or ""}')
    print('geometry violations:', len(viol))
    for v in viol: print('  ', v)
