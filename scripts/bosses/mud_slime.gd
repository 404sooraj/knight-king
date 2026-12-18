extends BossBase
## Mud Slime (Act 1 mini-boss). Moves: walk, CHARGE (telegraph -> roll + bounce -> dizzy window),
## SPLAT (leap, land, mud blobs). Phase 2: faster telegraphs, double charge, one purple slime minion.
## Numbers live in data/bosses/mud_slime.json "behavior".

const MUD := Color(0.45, 0.3, 0.15)
const STARS := Color(1.0, 0.9, 0.3)
const MINION := "res://assets/scenes/slime_purple.tscn"

@export var arena_half_width := 220.0

var _spawn_x := 0.0
var _cycle := 0
var _chain := 0
var _dir := 1
var _dizzy := false
var _fx_t := 0.0
var _leaping := false
var _leap_t := 0.0
var _minion_done := false


func _ready() -> void:
	super()
	_spawn_x = global_position.x
	phase_changed.connect(_on_phase)


func _pick_next_action() -> StringName:
	if _chain > 0:
		_chain -= 1
		return &"charge"
	var seq: Array = ["move", "charge", "move", "splat"]
	var a: String = seq[_cycle % seq.size()]
	_cycle += 1
	if a == "charge" and phase >= 2:
		_chain = int(behavior.get("chain_extra", 1))
	return StringName(a)


func _enter_idle() -> void:
	super()
	_set_dizzy(false)


func _tick_move(d: float) -> void:
	super(d)
	var lo := _spawn_x - arena_half_width
	var hi := _spawn_x + arena_half_width
	if (global_position.x <= lo and velocity.x < 0.0) or (global_position.x >= hi and velocity.x > 0.0):
		velocity.x = 0.0


func _enter_telegraph() -> void:
	super()
	Fx.sfx("res://assets/sounds/tap.wav", -4.0, 0.6)


func _attack_charge() -> float:
	_dir = facing
	_fx_t = 0.0
	return float(behavior.get("charge_time", 1.6))


func _attack_splat() -> float:
	var target := global_position.x
	if _player_ok():
		target = clampf(player.global_position.x, _spawn_x - arena_half_width, _spawn_x + arena_half_width)
	var air := 2.0 * float(behavior.get("leap_speed", 330.0)) / gravity
	velocity = Vector2((target - global_position.x) / air, -float(behavior.get("leap_speed", 330.0)))
	_leaping = true
	_leap_t = 0.0
	return 2.0


func _enter_recover() -> void:
	super()
	if attack_name == &"charge" and _chain == 0:
		_set_dizzy(true)
		_t = float(behavior.get("dizzy", 2.0))
		_fx_t = 0.0
	elif attack_name == &"charge":
		_t = 0.2
	elif attack_name == &"splat":
		_t = float(behavior.get("splat_recover", 0.5))


func _set_dizzy(on: bool) -> void:
	if _dizzy == on:
		return
	_dizzy = on
	if zone and not dead:
		zone.set_deferred("monitoring", not on and engaged)
	if not on:
		sprite.modulate = Color.WHITE


func _physics_process(delta: float) -> void:
	if engaged and state == S.ATTACK:
		if attack_name == &"charge":
			_roll(delta)
		elif attack_name == &"splat" and _leaping:
			_leap_t += delta
			if _leap_t > 0.1 and is_on_floor():
				_land()
	elif engaged and _dizzy and state == S.RECOVER:
		_fx_t -= delta
		if _fx_t <= 0.0:
			_fx_t = 0.35
			Fx.burst(global_position + Vector2(0, -38), STARS, 4, 40.0)
	super(delta)
	var lo := _spawn_x - arena_half_width
	var hi := _spawn_x + arena_half_width
	if engaged and (global_position.x < lo - 1.0 or global_position.x > hi + 1.0):
		global_position.x = clampf(global_position.x, lo, hi)


func _roll(delta: float) -> void:
	var lo := _spawn_x - arena_half_width
	var hi := _spawn_x + arena_half_width
	if is_on_wall():
		_dir = -_dir
	if global_position.x <= lo:
		_dir = 1
	elif global_position.x >= hi:
		_dir = -1
	velocity.x = _dir * float(behavior.get("charge_speed", 190.0))
	sprite.flip_h = (_dir > 0) == bool(data.get("faces_left", true))
	_fx_t -= delta
	if _fx_t <= 0.0:
		_fx_t = 0.12
		Fx.burst(global_position + Vector2(-_dir * 12, -2), MUD, 3, 50.0)


func _land() -> void:
	_leaping = false
	_t = 0.3
	velocity.x = 0.0
	Fx.sfx("res://assets/sounds/explosion.wav", -10.0, 1.6)
	Fx.burst(global_position + Vector2(0, -2), MUD, 16, 90.0)
	var n := randi_range(2, 3)
	var spd := float(behavior.get("blob_speed", 55.0))
	for i in n:
		var dir := -1 if i % 2 == 0 else 1
		var p := ProjectilePool.fire("", global_position + Vector2(dir * 14, -5), Vector2(dir * spd * (1.0 + 0.4 * (i / 2)), 0), 1)
		p.color = MUD
		p.radius = 5.0
		p.lifetime = 3.5
		p.queue_redraw()


func _on_damaged(amount: int, from_pos: Vector2) -> void:
	var was_dizzy := _dizzy and state == S.RECOVER
	var left := _t
	super(amount, from_pos)
	if was_dizzy and not health.dead:
		state = S.RECOVER # stay dizzy for the rest of the window
		_t = left
		sprite.play(&"hurt")


func _on_phase(n: int) -> void:
	if n >= 2 and not _minion_done:
		_minion_done = true
		_spawn_minion.call_deferred()


func _spawn_minion() -> void:
	var m := (load(MINION) as PackedScene).instantiate() as Node2D
	var side := 1 if (player and player.global_position.x < _spawn_x) else -1
	m.global_position = Vector2(_spawn_x + side * arena_half_width * 0.7, global_position.y)
	get_parent().add_child(m)
	Fx.burst(m.global_position + Vector2(0, -8), Color(0.6, 0.3, 0.8), 14, 70.0)


func _on_died() -> void:
	_leaping = false
	_dizzy = false
	super()
