class_name SandWurm
extends BossBase
## Act 2 mini-boss. Moves: burrow (ambush), spit (3-way fan). Phase 2: double ambush, faster.
## Tunables in data/bosses/sand_wurm.json "behavior". Only hittable while surfaced.

@export var arena_half_width := 220.0

## Ground marker: kind 0 = moving sand ripple, 1 = dust column telegraph.
class Marker extends Node2D:
	var kind := 0
	var age := 0.0
	var life := 1.0

	func _process(d: float) -> void:
		age += d
		queue_redraw()

	func _draw() -> void:
		var k := clampf(age / maxf(life, 0.01), 0.0, 1.0)
		var sand := Color(0.85, 0.7, 0.4, 0.9)
		if kind == 0:
			for i in 3:
				var r := 6.0 + i * 5.0 + sin(age * 14.0 + i) * 2.0
				draw_arc(Vector2.ZERO, r, PI, TAU, 10, sand, 1.5)
		else:
			var h := 10.0 + 40.0 * k
			var w := 14.0 - 6.0 * k + sin(age * 40.0) * 1.5
			draw_rect(Rect2(-w * 0.5, -h, w, h), Color(0.9, 0.75, 0.45, 0.35 + 0.4 * k))
			draw_line(Vector2(-12, 0), Vector2(12, 0), sand, 2.0)

var center_x := 0.0
var surfaced := true
var _base_y := 0.0
var _seq: Array = []   # [time, Callable]
var _seq_t := 0.0
var _cycle := 0
var _target_x := 0.0
var _ripple: Marker
var _dust: Marker
var _tw: Tween
var _from_x := 0.0
var _travel := Vector2.ZERO # x from, duration; updated by steps


func _ready() -> void:
	super()
	center_x = global_position.x
	_base_y = sprite.position.y
	zone.set_deferred("monitoring", false)


func start_fight() -> void:
	super()
	zone.set_deferred("monitoring", false)


func _physics_process(delta: float) -> void:
	super(delta)
	if _seq.is_empty():
		return
	_seq_t += delta
	while not _seq.is_empty() and _seq[0][0] <= _seq_t and not dead:
		var step: Array = _seq.pop_front()
		(step[1] as Callable).call()
	if dead:
		_seq.clear()
	if _ripple and is_instance_valid(_ripple) and _travel.y > 0.0:
		var k := clampf((_seq_t - _travel.x) / _travel.y, 0.0, 1.0)
		_ripple.global_position.x = lerpf(_from_x, _target_x, k)
		if randf() < 0.3:
			Fx.burst(_ripple.global_position, Color(0.85, 0.7, 0.4), 2, 30.0)


func _f() -> float:
	return 1.0 if phase < 2 else 1.0 / float(behavior.get("p2_speed", 1.4))


func _clamp_x(x: float) -> float:
	return clampf(x, center_x - arena_half_width, center_x + arena_half_width)


func _pick_next_action() -> StringName:
	_cycle += 1
	if _cycle % 2 == 1:
		return &"burrow"
	return &"spit"


# --- spit ---------------------------------------------------------------------------------------

func _attack_spit() -> float:
	velocity.x = 0.0
	var origin := global_position + Vector2(facing * 18, -34)
	var spd := float(behavior.get("spit_speed", 130))
	var base := Vector2(facing, -0.15)
	if _player_ok():
		base = (player.global_position + Vector2(0, -12) - origin).normalized()
	var spread := deg_to_rad(float(behavior.get("spit_spread", 18)))
	for i in range(-1, 2):
		ProjectilePool.fire("", origin, base.rotated(i * spread) * spd, 1)
	Fx.sfx("res://assets/sounds/hurt.wav", -10.0, 0.7)
	return float(behavior.get("spit_time", 0.6)) * _f()


# --- burrow / ambush ----------------------------------------------------------------------------

func _attack_burrow() -> float:
	var n := 1 if phase < 2 else int(behavior.get("p2_eruptions", 2))
	var f := _f()
	var sink := float(behavior.get("sink_time", 0.5)) * f
	var travel := float(behavior.get("travel_time", 0.6)) * f
	var dust := float(behavior.get("dust_time", 0.8)) * f
	var rise := float(behavior.get("rise_time", 0.4)) * f
	var up := float(behavior.get("vulnerable_time", 2.0))
	var short_up := float(behavior.get("p2_short_up", 0.5)) * f
	_seq.clear()
	_seq_t = 0.0
	var t := 0.0
	_seq.append([t, _do_sink.bind(sink)])
	t += sink
	for i in n:
		_seq.append([t, _do_travel.bind(travel, dust)])
		t += travel + dust
		_seq.append([t, _do_erupt.bind(rise)])
		t += rise
		var last := i == n - 1
		var stay := up if last else short_up
		_seq.append([t, _do_surfaced.bind(true)])
		t += stay
		if not last:
			_seq.append([t, _do_sink.bind(sink * 0.6)])
			t += sink * 0.6
	_seq.append([t, _do_finish])
	return t + 0.05


func _do_sink(dur: float) -> void:
	surfaced = false
	hurtbox.set_active(false)
	zone.set_active(false)
	velocity.x = 0.0
	sprite.play(&"idle")
	_kill_tween()
	_tw = create_tween()
	_tw.tween_property(sprite, "position:y", _base_y + 46.0, dur)
	_tw.parallel().tween_property(sprite, "modulate:a", 0.0, dur)
	_tw.tween_callback(func(): sprite.visible = false)
	Fx.burst(global_position, Color(0.85, 0.7, 0.4), 12, 60.0)


func _do_travel(travel: float, dust: float) -> void:
	# Ripple runs from current x to the player's x, then a dust column telegraphs the eruption.
	_from_x = global_position.x
	_target_x = _clamp_x(player.global_position.x if _player_ok() else global_position.x)
	_travel = Vector2(_seq_t, travel)
	_free_marker(_ripple)
	_ripple = _make_marker(0, _from_x, travel + dust)
	var d := _target_x
	get_tree().create_timer(travel).timeout.connect(func():
		if dead or not is_instance_valid(self):
			return
		_free_marker(_ripple)
		_ripple = null
		_travel = Vector2.ZERO
		_free_marker(_dust)
		_dust = _make_marker(1, d, dust))


func _do_erupt(rise: float) -> void:
	_travel = Vector2.ZERO
	_free_marker(_ripple)
	_free_marker(_dust)
	_ripple = null
	_dust = null
	global_position.x = _target_x
	sprite.visible = true
	sprite.modulate.a = 1.0
	sprite.position.y = _base_y + 46.0
	sprite.play(&"attack")
	zone.set_active(true) # damage while rising
	Fx.sfx("res://assets/sounds/explosion.wav", -10.0, 1.3)
	Fx.burst(global_position, Color(0.85, 0.7, 0.4), 24, 110.0)
	_kill_tween()
	_tw = create_tween()
	_tw.tween_property(sprite, "position:y", _base_y, rise)


func _do_surfaced(_on: bool) -> void:
	surfaced = true
	zone.set_active(false)
	hurtbox.set_active(true)
	face_player()


func _do_finish() -> void:
	surfaced = true
	sprite.visible = true
	sprite.modulate.a = 1.0
	sprite.position.y = _base_y
	hurtbox.set_active(true)


func _make_marker(kind: int, x: float, life: float) -> Marker:
	var m := Marker.new()
	m.kind = kind
	m.life = life
	m.top_level = true
	add_child(m)
	m.global_position = Vector2(x, global_position.y)
	return m


func _free_marker(m: Marker) -> void:
	if m and is_instance_valid(m):
		m.queue_free()


func _kill_tween() -> void:
	if _tw and _tw.is_valid():
		_tw.kill()


func _on_died() -> void:
	_seq.clear()
	_kill_tween()
	_free_marker(_ripple)
	_free_marker(_dust)
	sprite.visible = true
	sprite.position.y = _base_y
	super()
