extends BossBase
## Jelly Knight (L25 mini-boss). Frontal SHIELD (HurtboxComponent shield): sword hits from the front clang off;
## pogo from above or hits from behind hurt; shield drops during recover/hurt/slash.
## Phase 2: cracked armor, faster march, double bash, double sword wave.

@export var arena_half_width := 220.0

var _origin_x := 0.0
var _bashes := 0


func _ready() -> void:
	super._ready()
	arena_half_width = float(behavior.get("arena_half_width", arena_half_width))
	_origin_x = global_position.x
	hurtbox.blocked.connect(_on_blocked)
	phase_changed.connect(_on_phase)
	_set_shield(true)


func _set_shield(on: bool) -> void:
	hurtbox.shield_active = on
	hurtbox.shield_dir = facing
	sprite.self_modulate = Color.WHITE if on else Color(1.0, 0.85, 0.85)


func _set_state(s: int) -> void:
	super._set_state(s)
	_set_shield(not (s == S.RECOVER or s == S.HURT or s == S.DEAD
			or (s == S.ATTACK and attack_name == &"slash")))


func _physics_process(delta: float) -> void:
	hurtbox.shield_dir = facing
	super._physics_process(delta)
	var lo := _origin_x - arena_half_width
	var hi := _origin_x + arena_half_width
	if global_position.x < lo or global_position.x > hi:
		global_position.x = clampf(global_position.x, lo, hi)
		velocity.x = 0.0


func _pick_next_action() -> StringName:
	if not _player_ok():
		return &"idle"
	var d := absf(player.global_position.x - global_position.x)
	if d <= float(behavior.get("slash_range", 80)) and randf() < 0.6:
		return &"slash"
	if d <= float(behavior.get("bash_range", 150)):
		return &"bash" if randf() < 0.65 else &"slash"
	return &"move"


func speed_now() -> float:
	return super.speed_now() * (1.35 if phase > 1 else 1.0)


func _attack_bash() -> float:
	_bashes = 2 if phase > 1 else 1
	_lunge()
	var one := float(behavior.get("bash_time", 0.4))
	return one * _bashes + float(behavior.get("bash_gap", 0.35)) * (_bashes - 1)


func _lunge() -> void:
	face_player()
	velocity.x = facing * float(behavior.get("bash_speed", 240)) * (1.2 if phase > 1 else 1.0)
	_bashes -= 1
	if _bashes > 0:
		var t := create_tween()
		t.tween_interval(float(behavior.get("bash_time", 0.4)))
		t.tween_callback(func():
			velocity.x = 0.0)
		t.tween_interval(float(behavior.get("bash_gap", 0.35)))
		t.tween_callback(func():
			if state == S.ATTACK and attack_name == &"bash":
				_set_telegraph_flash()
				_lunge())
	else:
		var t2 := create_tween()
		t2.tween_interval(float(behavior.get("bash_time", 0.4)) * 0.8)
		t2.tween_callback(func():
			if state == S.ATTACK:
				velocity.x = 0.0)


func _set_telegraph_flash() -> void:
	sprite.modulate = Color(1.6, 1.3, 1.3)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.2)


func _attack_slash() -> float:
	velocity.x = 0.0
	var waves := 2 if phase > 1 else 1
	var delay := float(behavior.get("wave_delay", 0.2))
	var gap := float(behavior.get("wave_gap", 0.45))
	var t := create_tween()
	for i in waves:
		t.tween_interval(delay if i == 0 else gap)
		t.tween_callback(_fire_wave)
	return float(behavior.get("slash_time", 0.6)) + (waves - 1) * gap


func _fire_wave() -> void:
	if state != S.ATTACK:
		return
	var sp := float(behavior.get("wave_speed", 150)) * (1.25 if phase > 1 else 1.0)
	var pos := global_position + Vector2(facing * 26.0, -10.0)
	Fx.burst(pos, Color(0.8, 0.9, 1.0), 6, 60.0)
	ProjectilePool.fire("", pos, Vector2(facing * sp, 0.0), 1)


func _on_blocked(from_pos: Vector2) -> void:
	Fx.sfx("res://assets/sounds/tap.wav", -2.0, 2.2)
	var p := global_position + Vector2(facing * 18.0, -28.0)
	Fx.burst(p, Color(1.0, 0.95, 0.6), 8, 90.0)
	Fx.burst(p, Color(0.8, 0.9, 1.0), 4, 60.0)


func _on_phase(_n: int) -> void:
	Fx.sfx("res://assets/sounds/explosion.wav", -10.0, 1.4)
	for i in 3:
		Fx.burst(global_position + Vector2(randf_range(-12, 12), randf_range(-50, -10)), Color(0.9, 0.5, 0.7), 12, 110.0)
	sprite.self_modulate = Color(1.0, 0.8, 0.8)
