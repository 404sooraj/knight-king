class_name Critter
extends Node2D
## Harmless ambient critters drawn in code: frog, bird, butterfly, bat, ghost, wisp.
## Level.gd scatters them along platforms via Critter.scatter(); no collisions, almost free per frame.

const KINDS_BY_ACT := [
	["butterfly", "bird", "frog"],
	["bird", "butterfly", "frog"],
	["bird", "frog", "butterfly"],
	["wisp", "ghost", "bird"],
	["bat", "ghost", "wisp"],
	["bat", "wisp", "ghost"],
]

var kind := "frog"
var home := Vector2.ZERO
var _t := randf() * 10.0
var _state := "idle"
var _vel := Vector2.ZERO
var _dir := 1
var _player: Node2D
var _hop := 0.0
var _scared := 0.0


static func scatter(level: Node, tilemap: TileMap, act: int, layer := 2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 + GameState.current_level
	var kinds: Array = KINDS_BY_ACT[clampi(act, 0, KINDS_BY_ACT.size() - 1)]
	var cells := tilemap.get_used_cells(layer)
	cells.sort_custom(func(a, b): return a.x < b.x)
	var last_x := -999
	var made := 0
	for c in cells:
		if made >= 16 or c.x < 8:
			continue
		if tilemap.get_cell_source_id(layer, c + Vector2i.UP) != -1:
			continue
		if c.x - last_x < 9 or rng.randf() > 0.12:
			continue
		last_x = c.x
		var cr := Critter.new()
		cr.kind = kinds[rng.randi() % kinds.size()]
		var top := tilemap.to_global(tilemap.map_to_local(c)) + Vector2(0, -8)
		cr.home = top
		cr.position = top
		level.add_child(cr)
		made += 1


func _ready() -> void:
	z_index = 2
	_player = get_tree().get_first_node_in_group("player")
	if kind in ["butterfly", "bat", "ghost", "wisp"]:
		position = home + Vector2(0, -22 if kind != "bat" else -30)
		home = position


func _process(delta: float) -> void:
	_t += delta
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
	var near := INF
	var pdx := 0.0
	if _player:
		near = global_position.distance_to(_player.global_position)
		pdx = global_position.x - _player.global_position.x
	match kind:
		"frog": _frog(delta, near, pdx)
		"bird": _bird(delta, near, pdx)
		"butterfly":
			position = home + Vector2(sin(_t * 1.3) * 26.0 + sin(_t * 3.1) * 6.0, sin(_t * 1.9) * 10.0 + cos(_t * 0.7) * 6.0)
			_dir = 1 if cos(_t * 1.3) >= 0.0 else -1
		"bat":
			position = home + Vector2(sin(_t * 0.9) * 40.0, sin(_t * 2.3) * 12.0 + sin(_t * 5.0) * 3.0)
			_dir = 1 if cos(_t * 0.9) >= 0.0 else -1
		"ghost", "wisp":
			position = home + Vector2(sin(_t * 0.6) * 18.0, sin(_t * 1.1) * 8.0)
			_dir = 1 if _player == null or _player.global_position.x > global_position.x else -1
	queue_redraw()


func _frog(delta: float, near: float, pdx: float) -> void:
	if _state == "idle":
		if near < 50.0:
			_state = "hop"
			_dir = 1 if pdx > 0.0 else -1
			if absf((position.x + _dir * 24.0) - home.x) > 64.0:
				_dir = -_dir
			_hop = 0.0
	else:
		_hop += delta * 3.2
		position.x += _dir * 40.0 * delta
		position.y = home.y - sin(clampf(_hop, 0.0, 1.0) * PI) * 9.0
		if _hop >= 1.0:
			position.y = home.y
			_state = "idle"
			home.x = position.x


func _bird(delta: float, near: float, pdx: float) -> void:
	if _state == "idle":
		if near < 60.0:
			_state = "fly"
			_dir = 1 if pdx > 0.0 else -1
			_vel = Vector2(_dir * 70.0, -60.0)
	else:
		_scared += delta
		_vel.y -= 25.0 * delta
		position += _vel * delta
		modulate.a = clampf(1.0 - (_scared - 2.0), 0.0, 1.0)
		if _scared > 3.0:
			queue_free()


func _px(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(x, y, w, h), c)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(_dir, 1))
	match kind:
		"frog":
			var g := Color(0.3, 0.75, 0.25)
			var up := -2.0 if _state == "hop" else 0.0
			_px(-4, -5 + up, 8, 4, g)
			_px(-5, -3 + up, 2, 3, g.darkened(0.2))
			_px(3, -7 + up, 2, 2, Color.WHITE)
			_px(4, -7 + up, 1, 1, Color.BLACK)
			_px(-3, -1, 3, 1, g.darkened(0.3))
		"bird":
			var fly := _state == "fly"
			var bl := Color(0.25, 0.5, 0.9)
			var bob := 0.0 if fly else (1.0 if int(_t * 3.0) % 3 == 0 else 0.0)
			_px(-4, -6 + bob, 7, 4, bl)
			_px(2, -8 + bob, 3, 3, bl)
			_px(5, -7 + bob, 2, 1, Color(0.95, 0.6, 0.15))
			_px(3, -7 + bob, 1, 1, Color.BLACK)
			_px(-6, -5 + bob, 2, 2, bl.darkened(0.2))
			if fly:
				var f := -5.0 if int(_t * 14.0) % 2 == 0 else 1.0
				_px(-3, -6 + f, 5, 2, bl.lightened(0.2))
		"butterfly":
			var f := 3.0 if int(_t * 12.0) % 2 == 0 else 1.0
			var cols := [Color(0.4, 0.8, 1.0), Color(1.0, 0.7, 0.3)]
			var c: Color = cols[int(home.x) % 2]
			_px(-f, -3, f, 3, c)
			_px(0, -3, f, 3, c)
			_px(0, -2, 1, 4, Color(0.2, 0.15, 0.25))
		"bat":
			var f := 3.0 if int(_t * 10.0) % 2 == 0 else -1.0
			var c := Color(0.8, 0.3, 0.5)
			_px(-1, -3, 3, 3, c)
			_px(-6, -3 - f, 5, 2, c.darkened(0.2))
			_px(2, -3 - f, 5, 2, c.darkened(0.2))
			_px(-1, -4, 1, 1, c)
			_px(1, -4, 1, 1, c)
		"ghost":
			var a := 0.55 + 0.25 * sin(_t * 2.0)
			var c := Color(0.85, 0.92, 1.0, a)
			_px(-4, -9, 8, 8, c)
			_px(-3, -10, 6, 1, c)
			for i in 3:
				_px(-4 + i * 3, -1, 2, 2 + (i + int(_t * 3.0)) % 2, c)
			_px(-2, -7, 1, 2, Color(0.1, 0.1, 0.2, a + 0.2))
			_px(1, -7, 1, 2, Color(0.1, 0.1, 0.2, a + 0.2))
		"wisp":
			var a := 0.6 + 0.4 * sin(_t * 5.0)
			draw_circle(Vector2.ZERO, 6.0, Color(0.3, 0.9, 1.0, 0.12 * a))
			draw_circle(Vector2.ZERO, 3.5, Color(0.4, 0.95, 1.0, 0.35))
			draw_rect(Rect2(-1, -1, 3, 3), Color(0.9, 1.0, 1.0, a))
