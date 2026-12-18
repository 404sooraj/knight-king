extends BossBase
## Frost Slime (Act 4 mini-boss). Moves: leap (landing shockwave), icicle rain (ground markers), frost breath.
## Phase 2: faster leaps, icicle rain after every other attack, 8 icicles.

@export var arena_half_width := 220.0

const ICE := Color(0.55, 0.85, 1.0)
const ICICLE := Color(0.8, 0.95, 1.0)

var _center_x := 0.0
var _leaping := false
var _airborne := false
var _last := &""
var _n := 0
var _rain_t := -1.0
var _marks: PackedVector2Array = PackedVector2Array()
var _marker_node: Node2D


func _ready() -> void:
	super()
	_center_x = global_position.x
	_marker_node = Node2D.new()
	_marker_node.top_level = true
	_marker_node.z_index = 5
	_marker_node.draw.connect(_draw_markers)
	add_child(_marker_node)
	ProjectilePool.warm("default", 12)


func _draw_markers() -> void:
	var f := 1.0 - clampf(_rain_t / float(behavior.get("rain_warn", 0.7)), 0.0, 1.0)
	for m in _marks:
		_marker_node.draw_rect(Rect2(m.x - 5, m.y - 2, 10, 2), Color(1, 0.3, 0.3, 0.4 + 0.6 * f))
		_marker_node.draw_rect(Rect2(m.x - 1, m.y - 8 * f - 2, 2, 8 * f), Color(1, 0.3, 0.3, 0.8))


func _physics_process(delta: float) -> void:
	super(delta)
	global_position.x = clampf(global_position.x, _center_x - arena_half_width, _center_x + arena_half_width)
	if _leaping:
		if not is_on_floor():
			_airborne = true
		elif _airborne and velocity.y >= 0.0:
			_land()
	if _rain_t >= 0.0:
		_rain_t -= delta
		_marker_node.queue_redraw()
		if _rain_t < 0.0:
			_drop_icicles()


func _pick_next_action() -> StringName:
	_n += 1
	var pick: StringName
	var dist := absf(player.global_position.x - global_position.x) if _player_ok() else 0.0
	if phase >= 2 and _last != &"icicle_rain":
		pick = &"icicle_rain"
	else:
		var opts: Array[StringName] = [&"leap", &"icicle_rain", &"frost_breath"]
		opts.erase(_last)
		if dist > float(behavior.get("breath_range", 260)):
			opts.erase(&"frost_breath")
		if phase >= 2:
			opts.erase(&"icicle_rain")
		pick = opts[_n % opts.size()]
	_last = pick
	return pick


func _attack_leap() -> float:
	var t := float(behavior.get("leap_time", 0.85)) / (1.0 + 0.3 * (phase - 1))
	var tx := player.global_position.x if _player_ok() else global_position.x
	var maxdx := float(behavior.get("leap_max_dx", 200))
	tx = clampf(tx, _center_x - arena_half_width, _center_x + arena_half_width)
	var dx := clampf(tx - global_position.x, -maxdx, maxdx)
	velocity.x = dx / t
	velocity.y = -gravity * t * 0.5
	_leaping = true
	_airborne = false
	return t + 0.6 # safety cap; landing ends it early


func _land() -> void:
	_leaping = false
	_airborne = false
	velocity.x = 0.0
	_t = 0.15
	Fx.burst(global_position, ICE, 16, 120.0)
	Fx.sfx("res://assets/sounds/explosion.wav", -10.0, 1.6)
	var sp := float(behavior.get("shock_speed", 140))
	for dir in [-1, 1]:
		_shot(global_position + Vector2(dir * 14, -5), Vector2(dir * sp, 0), 0.0, 3.5, 3.0)


func _attack_icicle_rain() -> float:
	var n := int((behavior.get("rain_count", [5, 8]) as Array)[mini(phase, 2) - 1])
	var spread := float(behavior.get("rain_spread", 150))
	var lo := _center_x - arena_half_width
	var hi := _center_x + arena_half_width
	var px := player.global_position.x if _player_ok() else _center_x
	_marks.clear()
	for i in n:
		var x := px if i == 0 else px + randf_range(-spread, spread)
		_marks.append(Vector2(clampf(x, lo, hi), global_position.y))
	_rain_t = float(behavior.get("rain_warn", 0.7))
	_play(&"idle")
	return _rain_t + 0.9


func _drop_icicles() -> void:
	var h := float(behavior.get("rain_height", 200))
	var g := float(behavior.get("rain_fall_gravity", 500))
	for m in _marks:
		_shot(Vector2(m.x, m.y - h), Vector2(0, 30), g, 3.0, 2.5)
	_marks.clear()
	_marker_node.queue_redraw()
	Fx.sfx("res://assets/sounds/hurt.wav", -12.0, 1.8)


func _attack_frost_breath() -> float:
	var n := int(behavior.get("breath_shards", 5))
	var sp := float(behavior.get("breath_speed", 95))
	var cone := float(behavior.get("breath_cone", 0.5))
	var origin := global_position + Vector2(facing * 18, -16)
	for i in n:
		var a := lerpf(-cone, cone, float(i) / maxf(n - 1, 1))
		_shot(origin, Vector2(facing, 0).rotated(a * facing) * sp, 0.0, 3.0, 3.0)
	Fx.sfx("res://assets/sounds/hurt.wav", -10.0, 0.7)
	return 0.5


func _shot(pos: Vector2, vel: Vector2, grav: float, radius: float, life: float) -> void:
	var p := ProjectilePool.fire("default", pos, vel, 1)
	p.arc_gravity = grav
	p.radius = radius
	p.color = ICICLE if grav > 0.0 else ICE
	p.lifetime = life
	p._life = life
	p.queue_redraw()


func _on_died() -> void:
	_leaping = false
	_rain_t = -1.0
	_marks.clear()
	_marker_node.queue_redraw()
	super()
