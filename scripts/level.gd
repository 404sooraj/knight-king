extends Node2D
## Root script for every level scene.

@export var level_number := 1
@export var level_title := ""
@export var sky_color := Color(0.69, 0.88, 0.97)
@export var has_boss := false
@export var act := 1
## Player distance (px) to the boss that wakes it up (plays its intro, then start_fight()).
@export var boss_wake_range := 300.0

var _boss: Node
var _boss_id := ""
var _dim: CanvasModulate


func _ready() -> void:
	GameState.current_level = level_number
	RenderingServer.set_default_clear_color(GameState.sky_for(level_number, sky_color))
	var tint := CanvasModulate.new()
	tint.name = "TimeTint"
	tint.color = GameState.TIME_TINT[GameState.time_of_day(level_number)]
	add_child(tint)
	var hud := get_tree().get_first_node_in_group("hud")
	if hud:
		hud.call_deferred("toast", "LEVEL %d  %s" % [level_number, level_title])
	_setup_grief()
	Weather.attach(self, level_number)
	var tm := get_node_or_null("TileMap") as TileMap
	if tm:
		Critter.scatter(self, tm, GameState.act_of(level_number))
		call_deferred("_add_fires", tm)
	set_physics_process(false)
	if has_boss:
		for goal in get_tree().get_nodes_in_group("goal"):
			goal.lock()
		_boss = get_tree().get_first_node_in_group("boss")
		if _boss:
			_boss_id = _boss_key(_boss)
			_boss.defeated.connect(_on_boss_defeated)
			set_physics_process(true)
	_play_start.call_deferred()


func _play_start() -> void:
	await get_tree().create_timer(0.6).timeout
	# the menu backdrop instantiates level 1 without a player: no story there
	if get_tree().get_first_node_in_group("player") == null:
		return
	Dialogue.say_once("L%d_start" % level_number)


func _boss_key(boss: Node) -> String:
	var id = boss.get("boss_id")
	if id == null or str(id) == "":
		id = boss.get("id")
	if id == null or str(id) == "":
		id = boss.scene_file_path.get_file().get_basename()
	return str(id)


func _physics_process(_delta: float) -> void:
	if _boss == null or not is_instance_valid(_boss):
		set_physics_process(false)
		return
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p and not Dialogue.active and p.global_position.distance_squared_to(_boss.global_position) < boss_wake_range * boss_wake_range:
		set_physics_process(false)
		Dialogue.say_once("boss_%s_intro" % _boss_id, _start_boss_fight)


func _start_boss_fight() -> void:
	if _boss and is_instance_valid(_boss) and _boss.has_method("start_fight"):
		_boss.start_fight()


func _on_boss_defeated() -> void:
	var music := get_node_or_null("/root/Music")
	if music and music.has_method("play"):
		music.play("adventure")
	var hud := get_tree().get_first_node_in_group("hud")
	if hud:
		hud.toast("BOSS DEFEATED!")
	Dialogue.say_once("boss_%s_defeated" % _boss_id, _unlock_goals)


func _unlock_goals() -> void:
	for goal in get_tree().get_nodes_in_group("goal"):
		goal.unlock()


## Grief atmosphere: dim the world and slow the music once Bram / Pip have died.
func _add_fires(tm: TileMap) -> void:
	Torch.scatter(self, tm, level_number)


func _setup_grief() -> void:
	_dim = CanvasModulate.new()
	add_child(_dim)
	GameState.flag_changed.connect(_on_flag_changed)
	_apply_grief(false)


func _on_flag_changed(_f: String) -> void:
	_apply_grief(true)


func _apply_grief(animate: bool) -> void:
	var g := GameState.grief()
	var c := Color(1.0 - g.x, 1.0 - g.x, 1.0 - g.x * 0.8)
	if animate:
		create_tween().tween_property(_dim, "color", c, 2.0)
	else:
		_dim.color = c
	var music := get_node_or_null("/root/Music")
	if music and music.has_method("set_mood") and g.x > 0.0:
		music.set_mood(g.y, 0.0)
