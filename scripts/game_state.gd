extends Node
## Autoload: level order, save data and scene fades (music lives in the Music autoload).

signal flag_changed(name: String)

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

var pending_cutscene := ""

var _fade: ColorRect
var _changing := false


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
	else:
		start_level(current_level + 1)


func go_menu() -> void:
	change_scene(MENU_SCENE)


func change_scene(path: String) -> void:
	if _changing:
		return
	_changing = true
	var t := create_tween()
	t.tween_property(_fade, "modulate:a", 1.0, 0.25)
	await t.finished
	get_tree().paused = false
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	var t2 := create_tween()
	t2.tween_property(_fade, "modulate:a", 0.0, 0.3)
	_changing = false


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


func reset_progress() -> void:
	unlocked = 1
	best_coins = {}
	has_double_jump = false
	flags = {}
	seen = {}
	_save()


func _save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"unlocked": unlocked, "best": best_coins, "flags": flags, "seen": seen}))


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
