# KNIGHT KING: build plan and contracts

Godot 4.7, GDScript, 2D pixel platformer. Existing: menu, 10 generated levels, sword/pogo/double jump, HUD, checkpoints,
pickups. Goal: a complete **30-level story game (2-3 h)**, 6 acts, 6 bosses, dialogue + cutscenes, 2 deaths
(Bram L14, Pip L25), reusable components, efficient.

## Rules for every agent (read first)
- **Do not repeat yourself**: before writing code, grep `scripts/` and `assets/scenes/` for something that already does it. Reuse.
- **Composition over inheritance**: small component nodes wired with `@export`. Signals up, calls down. Tunables via `@export`.
- **Data-driven**: content lives in JSON/Resources (`data/`), not hard-coded in scripts.
- **Efficient**: pooled projectiles, no per-frame `get_nodes_in_group` in hot paths, no per-frame allocations, atlas sheets
  (one PNG per character), enemies far off-screen are disabled (`VisibleOnScreenEnabler2D`).
- **Shared-file rule**: files you do not own may only be changed with small targeted `Edit` calls. Never rewrite them wholesale.
- **Godot CLI**: ALWAYS run through a lock: `flock /tmp/claude-1000/s/182712274174/scratchpad/godot.lock godot --headless --path . ...`
  Never `pkill godot` (the user's game window is running). Never `git commit`/`git add`. Never delete files you did not create.
- Temp/test scripts go in `/tmp/claude-1000/s/182712274174/scratchpad/` (use scene files inside the project only briefly and delete them).
  Python: `python3` with PIL available. Project root: `/home/rusty/dev/projects/timepass/knight-king`.
- Pixel art is drawn **pixel by pixel with PIL** scripts in `tools/art/` (re-runnable), preview at 6-8x and iterate until it looks good.
  Style: 16-32 px chunky sprites, 1px dark outline `#1b1b2b`, limited palette, matches `assets/sprites/knight.png` + slime sheets.
- Report back in <= 12 lines: files created/changed, public API, anything left undone.

## Collision layers (values)
| layer | value | use |
|---|---|---|
| 1 | 1 | world tiles + platforms |
| 2 | 2 | player body |
| 3 | 4 | enemy HurtboxComponent (player attacks hit these) |
| 4 | 8 | enemy damage zones / projectiles (mask 2 -> hurt player) |

## Reusable components (`scripts/components/`)
- `HealthComponent` (Node): `@export max_hp`, `invuln_time`. Signals `changed(hp,max)`, `damaged(amount, from_pos)`, `died`. `take_damage(n, from_pos) -> bool`, `heal(n)`, `hp`, `dead`.
- `HurtboxComponent` (Area2D, layer 4 value): `@export health: HealthComponent`; `hit(amount, from_pos)` forwards to health. Player sword/pogo call `hit()`.
- `DamageZone` (Area2D, mask player): `@export damage:=1`, `@export instakill:=false`; calls `player.hurt(global_position)` / `player.die()`. Replaces `killzone.gd` behaviour (keep `killzone.tscn` working).
- `Projectile` (pooled, `scripts/projectile.gd` + `projectile.tscn`) + `ProjectilePool` helper: `ProjectilePool.fire(scene_key, pos, velocity, damage)`.
- `EnemyBase` (`scripts/enemy_base.gd`): composes Health + Hurtbox + DamageZone, group `enemy`, `die()` compat method, `VisibleOnScreenEnabler2D`.
- `BossBase` (`scripts/boss_base.gd`, extends CharacterBody2D): reads `data/bosses/<id>.json`, owns Health, sprite from sheet, gravity, tiny node-free state machine (`enum`/Callable table: `idle, move, telegraph, attack, recover, hurt, dead`), **phases** by hp thresholds from data, group `boss`,
  properties `hp`, `max_hp`, `dead` (HUD reads these), signals `phase_changed(n)`, `defeated`. Subclasses only override `_pick_next_action()` and attack methods.
- Existing `slime.gd` becomes an EnemyBase user (same exported tunables: `speed, max_hp, patrol_range`); keep `slime.tscn/slime_purple.tscn` paths.

## Boss data + art contract
`data/bosses/<id>.json`:
```json
{"id":"mud_slime","name":"MUD SLIME","max_hp":10,"scale":1.0,
 "sheet":"res://assets/sprites/bosses/mud_slime.png","frame":[64,64],
 "anims":{"idle":{"row":0,"frames":6,"fps":8,"loop":true},"move":{...},"attack":{...},"hurt":{...},"death":{...}},
 "body":[28,30],"feet_offset":32,"phases":[1.0,0.5],"speed":40,
 "behavior":{...free-form numbers used by the boss script...}}
```
Sheet rows: 0 idle, 1 move, 2 attack, 3 hurt, 4 death (frame count per row up to 8). Boss ids (in act order):
`mud_slime, sand_wurm, pumpkin_brute, frost_slime, jelly_knight, slime_king`. Scenes: `assets/scenes/bosses/<id>.tscn`
(root script extends `BossBase`; scene path is the public contract used by `tools/level_gen.py`).

## Story + dialogue contract
Autoload `Dialogue` (`scripts/dialogue.gd`): `say(key: String, done := Callable())`, `play(lines: Array, done := Callable())`,
`active: bool`; signals `finished(key)`, `event(name)`. A line may carry `"event":"bram_dies"` -> `GameState.set_flag("bram_dies")`.
Box: portrait, name, typewriter text, Space/X/click advance, Esc skips; pauses tree; locks player input 0.2 s after.
`data/story.json`:
```json
{"speakers":{"rowan":{"name":"ROWAN","portrait":"res://assets/sprites/portraits/rowan.png","color":"#ffd84a"}, ...},
 "dialogues":{"L1_start":[{"who":"rowan","text":"..."}], "L1_elara":[...], "boss_mud_slime_intro":[...], "boss_mud_slime_defeated":[...], "L14_end":[...]},
 "cutscenes":{"intro":{"next":"level:1","pages":[{"bg":"#10142a","text":"...","actors":[{"id":"tower","x":0.5,"y":0.55,"scale":4,"flip":false}],"music_db":-14}]},
              "ending":{"next":"menu","pages":[...]}, "credits":{...}}}
```
Key naming: `L{n}_start`, `L{n}_end`, `L{n}_{npc}` (NPC talk), `boss_{id}_intro`, `boss_{id}_defeated`. Cutscene actor ids map to
`res://assets/sprites/cutscene/<id>.png`: `rowan elara bram mirabel pip glorp slime crown lantern cap tower island flag wave`.
Speakers: `narrator rowan elara bram mirabel pip glorp` + boss ids (`mud_slime ... slime_king`, portrait optional).
`StoryTrigger` (`assets/scenes/story_trigger.tscn`, `scripts/story_trigger.gd`): `@export key`, `@export npc := ""` (npc id -> animated
sprite `res://assets/sprites/npcs/<npc>.png`, 4 frames idle 32x32, tinted? no), shows "!" bubble, plays once per run (`GameState.seen`).
`GameState`: `LEVEL_COUNT = 30`, `ACTS`, `flags` + `seen` persisted in the save, `set_flag/has_flag`, `start_cutscene(id)`, `complete_level` -> after L30 plays `ending`.
Grief atmosphere: when flag `bram_dies` set, sky/tile `CanvasModulate` dims 15% and music pitch 0.9; `pip_dies` -> dims 30%, pitch 0.8;
HUD shows lantern / cap icon.

## Music contract (original, copyright-free)
Autoload `Music` (`scripts/music.gd`, owned by the audio agent; it also takes over the music player currently in `game_state.gd`).
API: `Music.play(id: String, fade := 1.0)`, `Music.stop(fade := 1.0)`, `Music.set_mood(pitch: float, volume_db: float)`,
`Music.play_for_boss(boss_id: String)`. Track ids: `adventure` (existing `assets/music/time_for_adventure.mp3`) and **5 intense boss tracks**
`boss_1..boss_5` (`assets/music/boss_N.ogg`, seamless loops 60-90 s, minor key, 150-180 BPM, each a different feel).
`data/music.json` maps boss id -> track: `mud_slime,pumpkin_brute -> boss_1` (heavy/earthy), `sand_wurm -> boss_2` (driving/desert),
`frost_slime -> boss_3` (icy/arpeggios), `jelly_knight -> boss_4` (marching/armored), `slime_king -> boss_5` (epic, 3 intensity layers/phases).
The tracks are **synthesized by our own scripts** (`tools/audio/music_gen.py`, numpy chiptune/synth + drums) so there is no third-party copyright;
add `assets/music/README.md` stating they are original and CC0.
`BossBase` is inactive until `start_fight()` (called after the `boss_{id}_intro` dialogue finishes); `start_fight()` calls `Music.play_for_boss`;
on `defeated` the level calls `Music.play("adventure")`.

## Acts and levels (30)
| act | name | levels | biome | boss | story |
|---|---|---|---|---|---|
| 1 | Green Meadow | 1-5 | grass | mud_slime (L5) | intro takeover, Elara, tutorial |
| 2 | Sandy Shores | 6-10 | sand | sand_wurm (L10) | Mirabel + Skyfruit (double jump), slimes seem scared |
| 3 | Autumn Wood | 11-15 | autumn | pumpkin_brute (L15) | Pip joins, **Bram dies end of L14** |
| 4 | Frozen Bay | 16-20 | ice | frost_slime (L20) | bog/crown truth, Elara's crystal message |
| 5 | Dusk Fortress | 21-25 | stone | jelly_knight (L25) | **Pip dies in L25** (before the boss ends) |
| 6 | Slime Keep | 26-30 | stone/dark | slime_king (L30) | Glorp's truth, crown splits, ending |
Twist: the Dawn Crown calms the sea by draining the Slime Bog; Elara's family hid it; Glorp stole it to save the bog; the crown's light
curdles slimes into brutes (the bosses) that he cannot control. Ending: crown split in two, Rowan crowned Knight-King, memorials for Bram and Pip.
Bosses L5-L25 are mini-bosses with a locked goal; L30 = Glorp (3 phases).

## Level generation (`tools/level_gen.py`, owns `levels/`)
Single generator, plans as compact data. Existing segment helpers are reused. New: `L.arena(boss='id')` (spawns the boss scene,
locks goal), `L.talk(key, npc=None)` (StoryTrigger), act table drives biome/sky/water. Levels get longer + denser by act. Boss intro/defeat
dialogue triggered via `boss_{id}_intro` / `_defeated`. Level select UI = act tabs (5 levels per page).

## Ownership (to avoid collisions)
| agent | owns |
|---|---|
| core | `scripts/components/*`, `enemy_base.gd`, `boss_base.gd`, `projectile*`, slime refactor, `killzone.*` |
| dialogue | `dialogue.gd`, dialogue/cutscene scenes + scripts, `story_trigger.*`, GameState save/flags/acts, atmosphere, hud story hooks, menu intro hook |
| story | `data/story.json` only |
| art-npcs | `tools/art/npcs.py`, `assets/sprites/{npcs,portraits,cutscene}/` |
| art-bosses-a/b | `tools/art/boss_<id>.py`, `assets/sprites/bosses/`, `data/bosses/<id>.json` (art part) |
| audio | `scripts/music.gd`, `tools/audio/`, `assets/music/boss_*.ogg`, `data/music.json`, `assets/music/README.md` |
| level-gen | `tools/level_gen.py`, `levels/`, level-select UI in `menu.gd` |
| boss-<id> (wave 2) | `assets/scenes/bosses/<id>.tscn`, `scripts/bosses/<id>.gd`, behavior block of `data/bosses/<id>.json` |
