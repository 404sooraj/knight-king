extends Node
## Autoload: level order, save data and scene fades (music lives in the Music autoload).

signal flag_changed(name: String)
signal leveled_up(level: int)
signal progress_changed

## Shop items. Each slot is a tier ladder: buy the next tier to upgrade (best owned is equipped).
const ITEMS := [
	{"id": "leather", "slot": "armor", "name": "LEATHER VEST", "cost": 15, "hp": 1, "desc": "+1 HEART"},
	{"id": "chain", "slot": "armor", "name": "CHAIN MAIL", "cost": 55, "hp": 2, "desc": "+2 HEARTS"},
	{"id": "plate", "slot": "armor", "name": "KNIGHT PLATE", "cost": 145, "hp": 3, "desc": "+3 HEARTS"},
	{"id": "swift", "slot": "boots", "name": "SWIFT BOOTS", "cost": 25, "speed": 0.08, "desc": "+8% SPEED"},
	{"id": "winged", "slot": "boots", "name": "WINGED BOOTS", "cost": 90, "speed": 0.16, "desc": "+16% SPEED"},
	{"id": "iron", "slot": "sword", "name": "IRON SWORD", "cost": 30, "dmg": 1, "desc": "+1 DAMAGE"},
	{"id": "steel", "slot": "sword", "name": "STEEL SWORD", "cost": 95, "dmg": 2, "desc": "+2 DAMAGE"},
	{"id": "royal", "slot": "sword", "name": "ROYAL BLADE", "cost": 210, "dmg": 3, "desc": "+3 DAMAGE"},
	{"id": "bow1", "slot": "bow", "name": "HUNTER BOW", "cost": 35, "dmg": 0, "desc": "UNLOCKS ARROWS"},
	{"id": "bow2", "slot": "bow", "name": "LONGBOW", "cost": 105, "dmg": 1, "desc": "+1 ARROW DAMAGE"},
	{"id": "bow3", "slot": "bow", "name": "ELVEN BOW", "cost": 215, "dmg": 2, "desc": "+2 ARROW DAMAGE"},
	{"id": "staff1", "slot": "staff", "name": "APPRENTICE STAFF", "cost": 35, "dmg": 0, "desc": "UNLOCKS MAGIC"},
	{"id": "staff2", "slot": "staff", "name": "ARCANE STAFF", "cost": 105, "dmg": 1, "desc": "+1 MAGIC DAMAGE"},
	{"id": "staff3", "slot": "staff", "name": "ARCHMAGE STAFF", "cost": 215, "dmg": 2, "desc": "+2 MAGIC DAMAGE"},
	{"id": "helm", "slot": "helm", "name": "GUARD HELM", "cost": 40, "inv": 0.4, "desc": "+0.4s BLINK SAFETY"},
	{"id": "greathelm", "slot": "helm", "name": "GREAT HELM", "cost": 120, "inv": 0.8, "desc": "+0.8s BLINK SAFETY"},
]
const STAT_NAMES := {"vit": "VITALITY", "str": "STRENGTH", "dex": "DEXTERITY", "int": "INTELLECT", "agi": "AGILITY"}
const STAT_DESC := {"vit": "+1 HEART", "str": "SWORD +1 DMG PER 2", "dex": "ARROW +1 DMG PER 2", "int": "MAGIC +1 DMG PER 2", "agi": "+3% SPEED"}
const WEAPONS := ["sword", "bow", "staff"]
const WEAPON_NAMES := {"sword": "SWORD", "bow": "BOW", "staff": "MAGE"}
const WEAPON_STAT := {"sword": "str", "bow": "dex", "staff": "int"}
const MAX_LEVEL := 30
## Time of day per level (index = level - 1). The game opens at night and dawns before the first boss.
const TIMES := ["night", "night", "night", "dawn", "dawn",
	"day", "day", "day", "dusk", "dusk",
	"day", "dusk", "dusk", "night", "night",
	"day", "day", "night", "night", "night",
	"dusk", "night", "night", "night", "night",
	"dusk", "night", "night", "night", "night"]
const TIME_TINT := {"day": Color(1, 1, 1), "dawn": Color(1.0, 0.86, 0.88), "dusk": Color(1.0, 0.74, 0.62), "night": Color(0.52, 0.6, 0.92)}
const TIME_SKY := {"dawn": Color("#f4b9a4"), "dusk": Color("#e8906a"), "night": Color("#10143a")}

const LEVEL_COUNT := 30
const CUTSCENE_SCENE := "res://assets/scenes/cutscene.tscn"
## Act table (first/last level, boss id, biome, sky colour). Read by level gen, level select, atmosphere.
const ACTS := [
	{"name": "Green Meadow", "first": 1, "last": 5, "boss": "mud_slime", "biome": "grass", "sky": Color("#b0e0f8")},
	{"name": "Sandy Shores", "first": 6, "last": 10, "boss": "sand_wurm", "biome": "sand", "sky": Color("#f6dca0")},
	{"name": "Autumn Wood", "first": 11, "last": 15, "boss": "pumpkin_brute", "biome": "autumn", "sky": Color("#f0b878")},
	{"name": "Frozen Bay", "first": 16, "last": 20, "boss": "frost_slime", "biome": "ice", "sky": Color("#c8e8ff")},
	{"name": "Dusk Fortress", "first": 21, "last": 25, "boss": "jelly_knight", "biome": "stone", "sky": Color("#5a4a7a")},
	{"name": "Slime Keep", "first": 26, "last": 30, "boss": "slime_king", "biome": "dark", "sky": Color("#241a3a")},
]
## Grief flags: dim amount and music mood (pitch) per flag.
const GRIEF := {"bram_dies": [0.15, 0.9], "pip_dies": [0.30, 0.8]}
const SAVE_PATH := "user://save.json"
const MENU_SCENE := "res://assets/scenes/menu.tscn"
const SKY_DEFAULT := Color(0.69, 0.88, 0.97)

var current_level := 1
var unlocked := 1
var best_coins := {}   # level number (as string) -> most coins collected
var has_double_jump := false
var flags := {}   # story flags (name -> true)
var seen := {}    # dialogue keys already played this run (key -> true)

## Character progression (saved)
var wallet := 0          # coins to spend in the shop
var xp := 0
var level := 1
var stat_points := 0
var stats := {"vit": 0, "str": 0, "dex": 0, "int": 0, "agi": 0}
var weapon := "sword"
var owned := {}          # item id -> true

var warp_in := false     # next level scene beams the player in
var pending_cutscene := ""

var _fade: ColorRect
var _changing := false
var _warping := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load()

	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.modulate.a = 0.0
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)


func level_path(n: int) -> String:
	return "res://levels/level_%02d.tscn" % n


func start_level(n: int) -> void:
	current_level = clampi(n, 1, LEVEL_COUNT)
	change_scene(level_path(current_level))


func restart_level() -> void:
	change_scene(level_path(current_level))


func next_level() -> void:
	if current_level >= LEVEL_COUNT:
		go_menu()
		return
	var pl := get_tree().get_first_node_in_group("player") as Node2D
	if _warping or _changing:
		return
	if pl != null:
		_warping = true
		get_tree().paused = false
		await WarpFx.play_out(pl)
		warp_in = true
		current_level = clampi(current_level + 1, 1, LEVEL_COUNT)
		change_scene(level_path(current_level), 0.12, 0.12)
		_warping = false
		return
	start_level(current_level + 1)


func go_menu() -> void:
	change_scene(MENU_SCENE)


func change_scene(path: String, fade_out := 0.25, fade_in := 0.3) -> void:
	if _changing:
		return
	_changing = true
	var t := create_tween()
	t.tween_property(_fade, "modulate:a", 1.0, fade_out)
	await t.finished
	get_tree().paused = false
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	var t2 := create_tween()
	t2.tween_property(_fade, "modulate:a", 0.0, fade_in)
	_changing = false


func time_of_day(level: int) -> String:
	return TIMES[clampi(level - 1, 0, TIMES.size() - 1)]


## Sky colour for a level: its act sky, shifted by the time of day.
func sky_for(level: int, act_sky: Color) -> Color:
	var t := time_of_day(level)
	if t == "day" or not TIME_SKY.has(t):
		return act_sky
	var mix := 1.0 if t == "night" else 0.75
	return act_sky.lerp(TIME_SKY[t], mix)


func act_of(level: int) -> int:
	for i in ACTS.size():
		if level <= int(ACTS[i]["last"]):
			return i
	return ACTS.size() - 1


func set_flag(flag: String, on := true) -> void:
	if flags.has(flag) == on:
		return
	if on:
		flags[flag] = true
	else:
		flags.erase(flag)
	_save()
	flag_changed.emit(flag)


func has_flag(flag: String) -> bool:
	return flags.has(flag)


func has_seen(key: String) -> bool:
	return seen.has(key)


func mark_seen(key: String) -> void:
	seen[key] = true
	_save()


## Largest dim amount and lowest pitch among set grief flags: Vector2(dim, pitch).
func grief() -> Vector2:
	var r := Vector2(0.0, 1.0)
	for f in GRIEF:
		if flags.has(f):
			r = Vector2(maxf(r.x, GRIEF[f][0]), minf(r.y, GRIEF[f][1]))
	return r


## Switch to the cutscene scene for story.json cutscenes[id].
func start_cutscene(id: String) -> void:
	pending_cutscene = id
	change_scene(CUTSCENE_SCENE)


## Resolve a cutscene `next` ("level:N", "menu", "cutscene:id", "credits").
func goto(next: String) -> void:
	if next.begins_with("level:"):
		start_level(int(next.substr(6)))
	elif next.begins_with("cutscene:"):
		start_cutscene(next.substr(9))
	elif next == "credits":
		start_cutscene("credits")
	else:
		go_menu()


## Returns true when the ending cutscene was started instead of the normal win flow.
func complete_level(coins: int, total: int) -> bool:
	var key := str(current_level)
	add_xp(25)
	best_coins[key] = maxi(int(best_coins.get(key, 0)), coins)
	unlocked = maxi(unlocked, mini(current_level + 1, LEVEL_COUNT))
	if current_level == LEVEL_COUNT:
		best_coins["done"] = 1
	_save()
	if current_level == LEVEL_COUNT:
		start_cutscene("ending")
		return true
	return false


func total_best_coins() -> int:
	var sum := 0
	for i in range(1, LEVEL_COUNT + 1):
		sum += int(best_coins.get(str(i), 0))
	return sum


func xp_needed() -> int:
	return 20 + level * 12


func add_xp(n: int) -> void:
	if level >= MAX_LEVEL:
		return
	xp += n
	while xp >= xp_needed() and level < MAX_LEVEL:
		xp -= xp_needed()
		level += 1
		stat_points += 2
		leveled_up.emit(level)
	_save()
	progress_changed.emit()


func add_coins(n: int) -> void:
	wallet += n
	progress_changed.emit()


## Best owned item of a slot (empty dict if none).
func equipped(slot: String) -> Dictionary:
	var best := {}
	for it in ITEMS:
		if it["slot"] == slot and owned.has(it["id"]):
			best = it
	return best


func _bonus(key: String) -> float:
	var t := 0.0
	for slot in ["armor", "boots", "helm"]:
		t += float(equipped(slot).get(key, 0))
	return t


func max_hp() -> int:
	return 3 + int(stats["vit"]) + int(_bonus("hp"))


func has_weapon(w: String) -> bool:
	return w == "sword" or not equipped(w).is_empty()


## Damage per hit for a weapon: 1 + stat/2 + that weapon's item bonus.
func damage(w := "") -> int:
	if w == "":
		w = weapon
	var slot := w if w != "sword" else "sword"
	return 1 + int(stats[WEAPON_STAT[w]]) / 2 + int(equipped(slot).get("dmg", 0))


func cycle_weapon() -> String:
	var i := WEAPONS.find(weapon)
	for k in range(1, WEAPONS.size() + 1):
		var w: String = WEAPONS[(i + k) % WEAPONS.size()]
		if has_weapon(w):
			weapon = w
			break
	return weapon


func speed_mult() -> float:
	return 1.0 + 0.03 * int(stats["agi"]) + _bonus("speed")


func extra_invuln() -> float:
	return _bonus("inv")


func spend_stat(stat: String) -> bool:
	if stat_points <= 0 or not stats.has(stat):
		return false
	stat_points -= 1
	stats[stat] += 1
	_save()
	progress_changed.emit()
	return true


## Next buyable item in a slot (the tier after what you own), or {} when maxed.
func next_item(slot: String) -> Dictionary:
	for it in ITEMS:
		if it["slot"] == slot and not owned.has(it["id"]):
			return it
	return {}


func buy(item: Dictionary) -> bool:
	if item.is_empty() or wallet < int(item["cost"]) or owned.has(item["id"]):
		return false
	wallet -= int(item["cost"])
	owned[item["id"]] = true
	_save()
	progress_changed.emit()
	return true


func reset_progress() -> void:
	wallet = 0
	xp = 0
	level = 1
	stat_points = 0
	stats = {"vit": 0, "str": 0, "dex": 0, "int": 0, "agi": 0}
	owned = {}
	weapon = "sword"
	unlocked = 1
	best_coins = {}
	has_double_jump = false
	flags = {}
	seen = {}
	_save()


func _save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"unlocked": unlocked, "best": best_coins, "flags": flags, "seen": seen, "wallet": wallet, "xp": xp, "level": level, "points": stat_points, "stats": stats, "owned": owned, "weapon": weapon}))


func _load() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) == TYPE_DICTIONARY:
		unlocked = clampi(int(data.get("unlocked", 1)), 1, LEVEL_COUNT)
		best_coins = data.get("best", {})
		flags = data.get("flags", {})
		seen = data.get("seen", {})
		wallet = int(data.get("wallet", 0))
		xp = int(data.get("xp", 0))
		level = int(data.get("level", 1))
		stat_points = int(data.get("points", 0))
		var st = data.get("stats", {})
		for k in stats:
			stats[k] = int(st.get(k, 0))
		owned = data.get("owned", {})
		weapon = str(data.get("weapon", "sword"))
