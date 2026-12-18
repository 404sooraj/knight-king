class_name BossBase
extends CharacterBody2D
## Data-driven boss. Reads data/bosses/<boss_id>.json (see docs/PLAN.md). Inactive until start_fight().
## Subclasses override _pick_next_action() (returns &"move", &"idle" or an attack name) and
## _attack_<name>() -> float (duration in s; may fire projectiles, set velocity, ...).

signal phase_changed(n: int)
signal defeated

enum S { IDLE, MOVE, TELEGRAPH, ATTACK, RECOVER, HURT, DEAD }
const ANIM_NAMES := ["idle", "move", "attack", "hurt", "death"] # sheet rows 0..4

@export var boss_id := ""
@export var gravity := 900.0

var data: Dictionary = {}
var behavior: Dictionary = {}
var health: HealthComponent
var hurtbox: HurtboxComponent
var zone: DamageZone
var sprite: AnimatedSprite2D
var engaged := false
var phase := 1
var state := S.IDLE
var attack_name := &""
var player: Node2D
var facing := -1

var hp: int:
	get: return health.hp if health else 0
var max_hp: int:
	get: return health.max_hp if health else 0
var dead: bool:
	get: return health.dead if health else false

var _t := 0.0
var _enter := {}
var _tick := {}
var _phases: Array = []

static var _data_cache := {}
static var _frames_cache := {}


static func load_data(id: String) -> Dictionary:
	if not _data_cache.has(id):
		var f := FileAccess.open("res://data/bosses/%s.json" % id, FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text()) if f else null
		_data_cache[id] = d if d is Dictionary else {}
	return _data_cache[id]


static func build_frames(id: String, d: Dictionary) -> SpriteFrames:
	if _frames_cache.has(id):
		return _frames_cache[id]
	var sf := SpriteFrames.new()
	sf.remove_animation(&"default")
	var sheet := load(d.get("sheet", "")) as Texture2D if ResourceLoader.exists(d.get("sheet", "")) else null
	var fs: Array = d.get("frame", [64, 64])
	var anims: Dictionary = d.get("anims", {})
	for i in ANIM_NAMES.size():
		var an: String = ANIM_NAMES[i]
		var spec: Dictionary = anims.get(an, anims.get("death" if an == "death" else "idle", {}))
		sf.add_animation(an)
		sf.set_animation_speed(an, float(spec.get("fps", 8)))
		sf.set_animation_loop(an, bool(spec.get("loop", an == "idle" or an == "move")))
		var row: int = int(spec.get("row", i))
		for k in int(spec.get("frames", 1)):
			if sheet:
				var at := AtlasTexture.new()
				at.atlas = sheet
				at.region = Rect2(k * fs[0], row * fs[1], fs[0], fs[1])
				sf.add_frame(an, at)
			else:
				sf.add_frame(an, PlaceholderTexture2D.new())
	_frames_cache[id] = sf
	return sf


func _ready() -> void:
	add_to_group("boss")
	add_to_group("enemy")
	data = load_data(boss_id)
	behavior = data.get("behavior", {})
	_phases = data.get("phases", [1.0])
	collision_layer = 0
	collision_mask = 1
	var sc := float(data.get("scale", 1.0))
	var body: Array = data.get("body", [24, 24])
	var bsize := Vector2(body[0], body[1]) * sc

	health = HealthComponent.new()
	health.name = "Health"
	health.max_hp = int(data.get("max_hp", 10))
	health.invuln_time = float(behavior.get("invuln", 0.3))
	add_child(health)
	health.hp = health.max_hp
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)

	var col := CollisionShape2D.new()
	col.shape = RectangleShape2D.new()
	col.shape.size = bsize
	col.position = Vector2(0, -bsize.y * 0.5)
	add_child(col)

	hurtbox = HurtboxComponent.new()
	hurtbox.name = "Hurtbox"
	hurtbox.health = health
	hurtbox.monitorable = false
	hurtbox.add_child(_box_shape(bsize + Vector2(4, 4) * sc, col.position))
	add_child(hurtbox)

	zone = DamageZone.new()
	zone.name = "Killzone"
	zone.contact_repeat = true
	zone.monitoring = false
	zone.add_child(_box_shape(bsize * 0.9, col.position))
	add_child(zone)

	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = build_frames(boss_id, data)
	sprite.scale = Vector2(sc, sc)
	sprite.position = Vector2(0, -float(data.get("feet_offset", 32)) * sc)
	add_child(sprite)
	sprite.play("idle")

	_enter = {S.IDLE: _enter_idle, S.MOVE: _enter_move, S.TELEGRAPH: _enter_telegraph,
		S.ATTACK: _enter_attack, S.RECOVER: _enter_recover, S.HURT: _enter_hurt, S.DEAD: Callable()}
	_tick = {S.IDLE: _tick_idle, S.MOVE: _tick_move, S.TELEGRAPH: _tick_telegraph, S.ATTACK: _tick_timer,
		S.RECOVER: _tick_timer, S.HURT: _tick_timer, S.DEAD: Callable()}


func _box_shape(size: Vector2, pos: Vector2) -> CollisionShape2D:
	var c := CollisionShape2D.new()
	c.shape = RectangleShape2D.new()
	c.shape.size = size
	c.position = pos
	return c


func start_fight() -> void:
	if engaged or dead:
		return
	engaged = true
	hurtbox.monitorable = true
	zone.monitoring = true
	var music := get_node_or_null("/root/Music")
	if music and music.has_method("play_for_boss"):
		music.play_for_boss(boss_id)
	_zoom_camera(3.0)  # pull back so big bosses fit on screen
	_set_state(S.IDLE)


func _zoom_camera(z: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam:
		create_tween().tween_property(cam, "zoom", Vector2(z, z), 1.0)


## Compat for callers that use target.die().
func die() -> void:
	if engaged and health:
		health.take_damage(1, global_position)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y += gravity * delta
	if not engaged or state == S.DEAD:
		velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
	else:
		_t -= delta
		var tk: Callable = _tick[state]
		if tk.is_valid():
			tk.call(delta)
	move_and_slide()


func _set_state(s: int) -> void:
	state = s
	var en: Callable = _enter[s]
	if en.is_valid():
		en.call()


func _play(anim: StringName) -> void:
	if sprite.animation != anim or not sprite.is_playing():
		sprite.play(anim)


func face_player() -> void:
	if _player_ok():
		facing = 1 if player.global_position.x > global_position.x else -1
		sprite.flip_h = (facing > 0) == bool(data.get("faces_left", false))


func _player_ok() -> bool:
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node2D
	return player != null


func speed_now() -> float:
	return float(data.get("speed", 40)) * (1.0 + 0.25 * (phase - 1))


# --- states -------------------------------------------------------------------------------------

func _enter_idle() -> void:
	_t = float(behavior.get("idle_time", 0.4)) / phase
	velocity.x = 0.0
	_play(&"idle")


func _tick_idle(_d: float) -> void:
	if _t > 0.0:
		return
	face_player()
	var a := _pick_next_action()
	if a == &"move":
		_set_state(S.MOVE)
	elif a == &"idle":
		_set_state(S.IDLE)
	else:
		attack_name = a
		_set_state(S.TELEGRAPH)


func _enter_move() -> void:
	_t = float(behavior.get("move_time", 1.0))
	_play(&"move")


func _tick_move(_d: float) -> void:
	face_player()
	velocity.x = facing * speed_now()
	if _t <= 0.0:
		_set_state(S.IDLE)


func _enter_telegraph() -> void:
	_t = float(behavior.get("telegraph", 0.5)) / (1.0 + 0.2 * (phase - 1))
	velocity.x = 0.0
	face_player()
	_play(&"attack")
	sprite.pause()
	sprite.modulate = Color(1.6, 1.3, 1.3)


func _tick_telegraph(_d: float) -> void:
	if _t <= 0.0:
		sprite.modulate = Color.WHITE
		sprite.play(&"attack")
		_set_state(S.ATTACK)


func _enter_attack() -> void:
	var m := "_attack_" + String(attack_name)
	_t = float(call(m)) if has_method(m) else float(behavior.get("attack_time", 0.4))


func _enter_recover() -> void:
	_t = float(behavior.get("recover", 0.6))
	velocity.x = 0.0
	_play(&"idle")


func _enter_hurt() -> void:
	_t = float(behavior.get("hurt_time", 0.25))
	velocity.x = 0.0
	sprite.modulate = Color.WHITE
	sprite.play(&"hurt")


func _tick_timer(_d: float) -> void:
	if _t > 0.0:
		return
	if state == S.ATTACK:
		_set_state(S.RECOVER)
	else:
		_set_state(S.IDLE)


# --- hooks --------------------------------------------------------------------------------------

## Override: return &"move", &"idle" or an attack name (calls _attack_<name>() -> duration).
func _pick_next_action() -> StringName:
	if _player_ok() and absf(player.global_position.x - global_position.x) <= float(behavior.get("attack_range", 48)):
		return &"melee"
	return &"move"


## Default attack: brief lunge.
func _attack_melee() -> float:
	velocity.x = facing * speed_now() * 3.0
	return float(behavior.get("attack_time", 0.4))


func _on_damaged(_amount: int, from_pos: Vector2) -> void:
	if health.dead:
		return
	Fx.sfx("res://assets/sounds/hurt.wav", -6.0, 1.2)
	Fx.burst(global_position + Vector2(0, -float(data.get("body", [24, 24])[1]) * 0.5), Color(1, 1, 1), 10, 90.0)
	var frac := float(health.hp) / float(health.max_hp)
	var n := 0
	for t in _phases:
		if frac <= float(t) + 0.0001:
			n += 1
	n = maxi(n, 1)
	if n > phase:
		phase = n
		phase_changed.emit(phase)
	if engaged and state != S.ATTACK:
		_set_state(S.HURT)


func _on_died() -> void:
	state = S.DEAD
	engaged = false
	velocity.x = 0.0
	zone.set_active(false)
	hurtbox.set_active(false)
	sprite.modulate = Color.WHITE
	sprite.play(&"death")
	Fx.sfx("res://assets/sounds/explosion.wav", -8.0, 0.8)
	Fx.burst(global_position + Vector2(0, -16), Color(0.55, 0.8, 0.1), 60, 160.0)
	GameState.add_xp(80)
	GameState.add_coins(50)
	defeated.emit()
	var tween := create_tween()
	tween.tween_interval(1.0)
	tween.tween_property(sprite, "modulate:a", 0.0, 1.0)
	tween.tween_callback(queue_free)
