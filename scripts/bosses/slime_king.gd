extends BossBase
## Glorp the Slime King (L30). Phase 1: ground slam + goo spit. Phase 2: summons + goo spread.
## Phase 3 (rage sheet): crown beam sweep, double slam, crumbling arena (debris rain).
## Tunables live in data/bosses/slime_king.json "behavior". The level unlocks the goal (level.gd).

@export var arena_half_width := 220.0
## Set false (tests) to skip the phase dialogue boxes.
@export var use_dialogue := true

const GOO := Color(0.5, 0.9, 0.2)
const ROCK := Color(0.55, 0.5, 0.45)
const GOLD := Color(1.0, 0.85, 0.25)
const SHOCK := Color(0.85, 1.0, 0.4)

var minions: Array = []
var center_x := 0.0
var _events: Array = [] # [time_left, Callable]
var _bag: Array = []
var _scene_busy := false
var _airborne := false
var _slam_active := false
var _slam_left := 0
var _slam_target := 0.0
var _beam_t := -1.0
var _beam_gap_t := 0.0
var _beam_dir := 1
var _debris_t := 0.0
var _markers: Array = []
var _slowmo := false
var _minion_scene: PackedScene


func _ready() -> void:
	super._ready()
	center_x = global_position.x
	_minion_scene = load("res://assets/scenes/slime_purple.tscn")
	phase_changed.connect(_on_phase_changed)


func start_fight() -> void:
	center_x = global_position.x
	super.start_fight()


func _exit_tree() -> void:
	if _slowmo:
		Engine.time_scale = 1.0


# --- tick extras ---------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if engaged and state != S.DEAD and not _scene_busy:
		_run_events(delta)
		_tick_beam(delta)
		_tick_debris(delta)
		_tick_slam_landing()
		global_position.x = clampf(global_position.x, center_x - arena_half_width, center_x + arena_half_width)
	super._physics_process(delta)


func _run_events(delta: float) -> void:
	var i := 0
	while i < _events.size():
		_events[i][0] -= delta
		if _events[i][0] <= 0.0:
			var c: Callable = _events[i][1]
			_events.remove_at(i)
			c.call()
		else:
			i += 1


func _after(t: float, c: Callable) -> void:
	_events.append([t, c])


func _b(key: String, fallback: float) -> float:
	return float(behavior.get(key, fallback))


func _tele_time(n: StringName) -> float:
	var t: Dictionary = behavior.get("tele", {})
	return float(t.get(String(n), 0.5)) / (1.0 + 0.2 * (phase - 1))


# --- decision ------------------------------------------------------------------------------------

func _pick_next_action() -> StringName:
	if _scene_busy:
		return &"idle"
	if _bag.is_empty():
		match phase:
			1: _bag = [&"slam", &"spit", &"move", &"slam", &"spit", &"spit"]
			2: _bag = [&"spread", &"slam", &"summon", &"spit", &"spread", &"slam", &"move"]
			_: _bag = [&"beam", &"doubleslam", &"spread", &"slam", &"beam", &"spread", &"doubleslam"]
		_bag.shuffle()
	var a: StringName = _bag.pop_back()
	if a == &"summon":
		_prune_minions()
		if minions.size() >= int(_b("minion_cap", 3)):
			a = &"spread"
	return a


func _enter_telegraph() -> void:
	super._enter_telegraph()
	_t = _tele_time(attack_name)
	var tw := create_tween() # crouch squash so the wind-up reads
	tw.tween_property(sprite, "scale:y", 0.88, _t * 0.8)
	match attack_name:
		&"slam", &"doubleslam":
			_slam_target = _clamp_x(player.global_position.x if _player_ok() else global_position.x)
			_marker(Vector2(_slam_target - 32.0, global_position.y - 2), Vector2(_slam_target + 32.0, global_position.y - 2), 4.0)
		&"beam":
			_beam_dir = facing
			var a0 := deg_to_rad(_b("beam_from", 68.0))
			var a1 := deg_to_rad(_b("beam_to", 4.0))
			var o := _crown()
			_marker(o, o + _ray(a0) * 300.0, 3.0)
			_marker(o, o + _ray(a1) * 300.0, 2.0)
		&"summon":
			for sx in [-1.0, 1.0]:
				var x: float = center_x + sx * (arena_half_width - 30.0)
				_marker(Vector2(x - 18.0, global_position.y - 2), Vector2(x + 18.0, global_position.y - 2), 4.0)


## Super armor: a wind-up is never interrupted by hurt (no stun-lock).
func _set_state(s: int) -> void:
	if s == S.HURT and state == S.TELEGRAPH:
		return
	super._set_state(s)


func _enter_hurt() -> void:
	_clear_markers()
	super._enter_hurt()


func _enter_idle() -> void:
	_clear_markers()
	super._enter_idle()
	sprite.scale = Vector2.ONE * float(data.get("scale", 1.0))


func _enter_attack() -> void:
	_clear_markers()
	sprite.scale = Vector2.ONE * float(data.get("scale", 1.0))
	super._enter_attack()


# --- attacks -------------------------------------------------------------------------------------

func _attack_spit() -> float:
	var gap := _b("spit_gap", 0.35) / (1.0 + 0.2 * (phase - 1))
	var shots := 2 + phase - 1
	for i in shots:
		_after(i * gap, _spit_one)
	return shots * gap + 0.1


func _spit_one() -> void:
	face_player()
	var o := _mouth()
	var d := _aim_dir(o)
	_shoot(o, d * _b("spit_speed", 170.0), GOO)


func _attack_spread() -> float:
	var volleys := 1 if phase < 3 else 2
	for v in volleys:
		_after(v * 0.7, _spread_one)
	return volleys * 0.7 + 0.2


func _spread_one() -> void:
	face_player()
	var counts: Array = behavior.get("spread_count", [0, 0, 5, 7])
	var n := int(counts[mini(phase, counts.size() - 1)])
	var o := _mouth()
	var base := _aim_dir(o).angle()
	var arc := deg_to_rad(70.0)
	for i in n:
		var a := base + (float(i) / float(n - 1) - 0.5) * arc
		_shoot(o, Vector2.from_angle(a) * _b("spread_speed", 140.0), GOO)
	Fx.burst(o, GOO, 8, 60.0)


func _attack_summon() -> float:
	_prune_minions()
	var want := mini(int(_b("minions_per_summon", 2)), int(_b("minion_cap", 3)) - minions.size())
	for i in want:
		var side := -1.0 if i % 2 == 0 else 1.0
		var x := center_x + side * (arena_half_width - 30.0)
		_after(0.15 + i * 0.25, _spawn_minion.bind(x))
	return 0.5 + want * 0.25


func _spawn_minion(x: float) -> void:
	_prune_minions()
	if minions.size() >= int(_b("minion_cap", 3)) or _minion_scene == null:
		return
	var m: Node2D = _minion_scene.instantiate()
	m.position = Vector2(x, global_position.y - 4.0)
	get_parent().add_child(m)
	minions.append(m)
	Fx.burst(m.global_position + Vector2(0, -10), Color(0.7, 0.3, 0.9), 14, 90.0)


func _attack_slam() -> float:
	return _start_slam(1)


func _attack_doubleslam() -> float:
	return _start_slam(2)


func _start_slam(count: int) -> float:
	_slam_left = count
	_jump()
	var air := 2.0 * _b("jump_speed", 400.0) / gravity
	return count * (air + _b("slam_pause", 0.35)) + 0.2


func _jump() -> void:
	if _player_ok():
		_slam_target = _clamp_x(player.global_position.x)
	var vy := _b("jump_speed", 400.0)
	var air := 2.0 * vy / gravity
	velocity.y = -vy
	velocity.x = (_slam_target - global_position.x) / air
	_slam_active = true
	_airborne = false
	sprite.play(&"attack")


func _tick_slam_landing() -> void:
	if not _slam_active:
		return
	if not is_on_floor():
		_airborne = true
		return
	if not _airborne:
		return
	_slam_active = false
	_airborne = false
	velocity.x = 0.0
	_land()


func _land() -> void:
	var sp := _b("slam_wave_speed_p3", 190.0) if phase >= 3 else _b("slam_wave_speed", 150.0)
	var o := global_position + Vector2(0, -6)
	for dir in [-1.0, 1.0]:
		_shoot(o + Vector2(dir * 26.0, 0), Vector2(dir * sp, 0), SHOCK, 2.5)
	Fx.burst(global_position + Vector2(0, -4), SHOCK, 24, 140.0)
	Fx.sfx("res://assets/sounds/explosion.wav", -10.0, 1.3)
	_shake(5.0, 0.3)
	if phase >= 3 and _slam_left <= 1:
		_rain_now(2)
	_slam_left -= 1
	if _slam_left > 0:
		_after(_b("slam_pause", 0.35) * 0.6, _jump)


func _attack_beam() -> float:
	_beam_dir = facing
	_beam_t = 0.0
	_beam_gap_t = 0.0
	return _b("beam_time", 1.4) + 0.2


func _tick_beam(delta: float) -> void:
	if _beam_t < 0.0:
		return
	var total := _b("beam_time", 1.4)
	_beam_t += delta
	if _beam_t >= total:
		_beam_t = -1.0
		return
	_beam_gap_t -= delta
	if _beam_gap_t > 0.0:
		return
	_beam_gap_t = _b("beam_gap", 0.07)
	var k := _beam_t / total
	var a := lerpf(deg_to_rad(_b("beam_from", 68.0)), deg_to_rad(_b("beam_to", 4.0)), k)
	var o := _crown()
	var n := int(_b("beam_pellets", 5))
	for i in n:
		_shoot(o, _ray(a) * (110.0 + 55.0 * i), GOLD, 2.2)


# --- phases / death ------------------------------------------------------------------------------

func _on_phase_changed(n: int) -> void:
	_scene_busy = true
	_events.clear()
	_bag.clear()
	_beam_t = -1.0
	_slam_active = false
	_slam_left = 0
	_clear_markers()
	sprite.scale = Vector2.ONE * float(data.get("scale", 1.0))
	_set_state(S.IDLE)
	_t = 99.0 # hold still until the scene is done
	_phase_scene.call_deferred(n)


func _phase_scene(n: int) -> void:
	if dead:
		return
	Fx.burst(global_position + Vector2(0, -40), GOO if n == 2 else GOLD, 40, 180.0)
	_shake(_b("phase_shake", 6.0), 0.6)
	var key := "boss_slime_king_phase%d" % n
	if use_dialogue and Dialogue and Dialogue.has(key):
		Dialogue.say(key, _end_phase_scene.bind(n))
	else:
		_end_phase_scene(n)


func _end_phase_scene(n: int) -> void:
	if dead:
		return
	if n >= 3:
		_enter_rage()
	_scene_busy = false
	_debris_t = 1.0
	if n == 2:
		_bag = [&"summon"]
	elif n >= 3:
		_bag = [&"beam"]
	_set_state(S.IDLE)


func _enter_rage() -> void:
	var rd: Dictionary = data.duplicate()
	var rs: String = str(data.get("rage_sheet", ""))
	if rs != "" and ResourceLoader.exists(rs):
		rd["sheet"] = rs
		sprite.sprite_frames = build_frames("slime_king_rage", rd)
		sprite.play(&"idle")
	var music := get_node_or_null("/root/Music")
	if music and music.has_method("play"):
		music.play("boss_5_rage")


func _on_died() -> void:
	_events.clear()
	_beam_t = -1.0
	_slam_active = false
	_scene_busy = false
	_clear_markers()
	super._on_died()
	for m in minions:
		if is_instance_valid(m) and m.has_method("die"):
			m.die()
	minions.clear()
	var c := global_position + Vector2(0, -40)
	for i in 5:
		var col: Color = [GOO, GOLD, SHOCK, Color.WHITE, Color(0.7, 0.3, 0.9)][i]
		Fx.burst(c + Vector2(randf_range(-30, 30), randf_range(-30, 20)), col, 50, 200.0 + 40.0 * i)
	_shake(10.0, 0.8)
	_slowmo = true
	Engine.time_scale = 0.4
	get_tree().create_timer(0.5, true, false, true).timeout.connect(_end_slowmo)


func _end_slowmo() -> void:
	_slowmo = false
	Engine.time_scale = 1.0


# --- crumbling arena ----------------------------------------------------------------------------

func _tick_debris(delta: float) -> void:
	if phase < 3:
		return
	_debris_t -= delta
	if _debris_t <= 0.0:
		_debris_t = _b("debris_every", 1.7)
		_rain_now(1)


func _rain_now(n: int) -> void:
	for i in n:
		var x := center_x + randf_range(-arena_half_width, arena_half_width)
		if _player_ok() and i == 0:
			x = _clamp_x(player.global_position.x + randf_range(-40.0, 40.0))
		var gy := global_position.y
		_marker(Vector2(x - 11.0, gy - 2), Vector2(x + 11.0, gy - 2), 4.0, _b("debris_warn", 0.7))
		_after(_b("debris_warn", 0.7), _drop_debris.bind(x))
	_shake(2.5, 0.25)


func _drop_debris(x: float) -> void:
	_shoot(Vector2(x, global_position.y - 230.0), Vector2(0, _b("debris_speed", 240.0)), ROCK, 2.0)
	Fx.burst(Vector2(x, global_position.y - 220.0), ROCK, 6, 40.0)


# --- helpers -------------------------------------------------------------------------------------

func _shoot(pos: Vector2, vel: Vector2, col: Color, life := 4.0) -> Projectile:
	var p := ProjectilePool.fire("default", pos, vel, 1)
	p.color = col
	p.arc_gravity = 0.0
	p.lifetime = life
	p._life = life
	p.hits_world = true
	p.queue_redraw()
	return p


func _mouth() -> Vector2:
	return global_position + Vector2(facing * 26.0, -34.0)


func _crown() -> Vector2:
	return global_position + Vector2(0, -74.0)


func _ray(a: float) -> Vector2:
	return Vector2(_beam_dir * cos(a), -sin(a))


func _aim_dir(from: Vector2) -> Vector2:
	if _player_ok():
		return (player.global_position + Vector2(0, -12) - from).normalized()
	return Vector2(facing, 0)


func _clamp_x(x: float) -> float:
	return clampf(x, center_x - arena_half_width + 20.0, center_x + arena_half_width - 20.0)


func _prune_minions() -> void:
	var i := minions.size() - 1
	while i >= 0:
		var m = minions[i]
		if not is_instance_valid(m) or (m.get("health") != null and m.health.dead):
			minions.remove_at(i)
		i -= 1


func _marker(a: Vector2, b: Vector2, width: float, life := 0.0) -> void:
	var l := Line2D.new()
	l.top_level = true
	l.width = width
	l.default_color = Color(1.0, 0.25, 0.2, 0.55)
	l.z_index = 5
	l.points = PackedVector2Array([a, b])
	add_child(l)
	var tw := l.create_tween().set_loops()
	tw.tween_property(l, "modulate:a", 0.3, 0.1)
	tw.tween_property(l, "modulate:a", 1.0, 0.1)
	if life > 0.0:
		get_tree().create_timer(life).timeout.connect(l.queue_free)
	else:
		_markers.append(l)


func _clear_markers() -> void:
	for m in _markers:
		if is_instance_valid(m):
			m.queue_free()
	_markers.clear()


func _shake(amount: float, time: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var tw := create_tween()
	var steps := int(time / 0.04)
	for i in steps:
		var k := 1.0 - float(i) / steps
		tw.tween_property(cam, "offset", Vector2(randf_range(-1, 1), randf_range(-1, 1)) * amount * k, 0.04)
	tw.tween_property(cam, "offset", Vector2.ZERO, 0.04)
