extends BossBase
## Pumpkin Brute (L15 mini-boss). Moves: lob (arcing pumpkin + ground fire), stomp (jump + floor shockwaves), whip (short sweep).
## Phase 2: lob fires 3 in a spread, stomp repeats twice. Tunables live in data/bosses/pumpkin_brute.json "behavior".

@export var arena_half_width := 220.0

var _origin_x := 0.0
var _events: Array = [] # [time_left, Callable] one-shots (no per-frame allocation besides scheduling)
var _fires: Array = []  # preallocated ground-fire zones
var _fire_t: Array = []
var _whip: DamageZone
var _last := &""


func _ready() -> void:
	super()
	_origin_x = global_position.x
	var b := behavior
	var fire_r := float(b.get("fire_radius", 22.0))
	for i in 3:
		var z := DamageZone.new()
		z.contact_repeat = true
		z.monitoring = false
		z.visible = false
		z.top_level = true
		var cs := CollisionShape2D.new()
		cs.shape = RectangleShape2D.new()
		cs.shape.size = Vector2(fire_r * 2.0, 14.0)
		cs.position = Vector2(0, -7)
		z.add_child(cs)
		var poly := Polygon2D.new()
		poly.color = Color(1.0, 0.5, 0.1, 0.8)
		poly.polygon = PackedVector2Array([Vector2(-fire_r, 0), Vector2(-fire_r * 0.5, -14), Vector2(0, -6),
			Vector2(fire_r * 0.4, -16), Vector2(fire_r, 0)])
		z.add_child(poly)
		add_child(z)
		_fires.append(z)
		_fire_t.append(0.0)
	_whip = DamageZone.new()
	_whip.monitoring = false
	var wl := float(b.get("whip_reach", 60.0))
	var ws := CollisionShape2D.new()
	ws.shape = RectangleShape2D.new()
	ws.shape.size = Vector2(wl, 22.0)
	ws.position = Vector2(wl * 0.5 + 8.0, -20.0)
	_whip.add_child(ws)
	add_child(_whip)


func _physics_process(delta: float) -> void:
	for i in range(_events.size() - 1, -1, -1):
		_events[i][0] -= delta
		if _events[i][0] <= 0.0:
			var c: Callable = _events[i][1]
			_events.remove_at(i)
			c.call()
	for i in _fires.size():
		if _fire_t[i] > 0.0:
			_fire_t[i] -= delta
			if _fire_t[i] <= 0.0:
				_fires[i].visible = false
				_fires[i].set_active(false)
	super(delta)
	global_position.x = clampf(global_position.x, _origin_x - arena_half_width, _origin_x + arena_half_width)


func _after(t: float, c: Callable) -> void:
	_events.append([t, c])


func _on_died() -> void:
	_events.clear()
	_whip.set_active(false)
	for z in _fires:
		z.visible = false
		z.set_active(false)
	super()


func _enter_hurt() -> void:
	_events.clear()
	_whip.set_active(false)
	super()


func _pick_next_action() -> StringName:
	if not _player_ok():
		return &"move"
	var dx := absf(player.global_position.x - global_position.x)
	var a: StringName
	if dx <= float(behavior.get("whip_range", 50.0)):
		a = &"whip" if _last != &"whip" else &"stomp"
	else:
		var r := randf()
		if r < 0.4: a = &"lob"
		elif r < 0.75: a = &"stomp"
		else: a = &"move"
		if a == _last and a != &"move":
			a = &"move" if a == &"lob" else &"lob"
	_last = a
	return a


# --- PUMPKIN LOB ---------------------------------------------------------------------------------

func _attack_lob() -> float:
	var n := 3 if phase >= 2 else 1
	var spread := float(behavior.get("lob_spread", 60.0))
	var base_x := player.global_position.x if _player_ok() else global_position.x + facing * 120.0
	_after(0.12, func() -> void:
		for i in n:
			_lob_at(base_x + (i - (n - 1) * 0.5) * spread if n > 1 else base_x))
	return float(behavior.get("lob_time", 0.6))


func _lob_at(tx: float) -> void:
	var g := float(behavior.get("lob_gravity", 500.0))
	var start := global_position + Vector2(facing * 6.0, -float(data.get("body", [34, 40])[1]) - 8.0)
	tx = clampf(tx, _origin_x - arena_half_width, _origin_x + arena_half_width)
	var dx := tx - start.x
	var t := clampf(absf(dx) / float(behavior.get("lob_speed", 170.0)), 0.5, 1.4)
	var vy := (global_position.y - start.y) / t - 0.5 * g * t
	var p := ProjectilePool.fire("", start, Vector2(dx / t, vy), 1)
	p.arc_gravity = g
	p.radius = 6.0
	p.color = Color(1.0, 0.55, 0.1)
	p.hits_world = false
	p.queue_redraw()
	var gy := global_position.y
	_after(t, func() -> void:
		if p.active:
			p.release()
		_spawn_fire(Vector2(tx, gy)))


func _spawn_fire(pos: Vector2) -> void:
	for i in _fires.size():
		if _fire_t[i] <= 0.0:
			_fires[i].global_position = pos
			_fires[i].visible = true
			_fires[i].set_active(true)
			_fire_t[i] = float(behavior.get("fire_time", 2.5))
			Fx.burst(pos + Vector2(0, -6), Color(1.0, 0.5, 0.1), 12, 70.0)
			return


# --- STOMP ---------------------------------------------------------------------------------------

func _attack_stomp() -> float:
	var jump := float(behavior.get("stomp_jump", 300.0))
	var air := 2.0 * jump / gravity
	var n := 2 if phase >= 2 else 1
	var gap := float(behavior.get("stomp_gap", 0.35))
	for i in n:
		var t0 := i * (air + gap)
		_after(maxf(t0, 0.001), _stomp_jump.bind(jump))
		_after(t0 + air + 0.04, _stomp_land)
	return n * (air + gap) + 0.1


func _stomp_jump(jump: float) -> void:
	face_player()
	velocity.y = -jump
	var dx := (player.global_position.x - global_position.x) if _player_ok() else 0.0
	var air := 2.0 * jump / gravity
	velocity.x = clampf(dx / air, -90.0, 90.0)


func _stomp_land() -> void:
	velocity.x = 0.0
	var sp := float(behavior.get("wave_speed", 130.0))
	var y := global_position.y - 6.0
	for d in [-1.0, 1.0]:
		var p := ProjectilePool.fire("", Vector2(global_position.x + d * 20.0, y), Vector2(d * sp, 0.0), 1)
		p.arc_gravity = 0.0
		p.radius = 4.0
		p.color = Color(0.9, 0.6, 0.2)
		p.hits_world = false
		p.queue_redraw()
	Fx.burst(global_position, Color(0.7, 0.5, 0.3), 14, 80.0)


# --- VINE WHIP -----------------------------------------------------------------------------------

func _attack_whip() -> float:
	_whip.scale.x = facing
	_after(0.1, func() -> void: _whip.set_active(true))
	_after(0.1 + float(behavior.get("whip_active", 0.25)), func() -> void: _whip.set_active(false))
	return 0.5
