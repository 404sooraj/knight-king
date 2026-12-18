class_name Torch
extends Node2D
## Flickering fire (wall torch or campfire) with a real PointLight2D glow and rising embers.
## Torch.scatter() places them at checkpoints/doors and along platforms (more at night).

static var _tex: GradientTexture2D

var kind := "torch"   # torch | camp | lamp
var camp := false
var _t := randf() * 10.0
var _light: PointLight2D
var _embers: Array = []   # [x, y, vx, vy, life]
var _smoke: Array = []    # [x, y, life]
var _halo: Node2D
var _flick := 1.0


static func light_texture() -> GradientTexture2D:
	if _tex == null:
		_tex = GradientTexture2D.new()
		_tex.width = 128
		_tex.height = 128
		_tex.fill = GradientTexture2D.FILL_RADIAL
		_tex.fill_from = Vector2(0.5, 0.5)
		_tex.fill_to = Vector2(1.0, 0.5)
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		_tex.gradient = g
	return _tex


static func make_light(color: Color, energy: float, scale_px: float) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = light_texture()
	l.color = color
	l.energy = energy
	l.texture_scale = scale_px / 128.0
	l.blend_mode = Light2D.BLEND_MODE_ADD
	return l


static func scatter(level: Node, tilemap: TileMap, level_number: int, layer := 2) -> void:
	var t := GameState.time_of_day(level_number)
	var dark := t == "night" or t == "dusk"
	# fires beside every checkpoint and door
	for n in level.get_tree().get_nodes_in_group("checkpoint") + level.get_tree().get_nodes_in_group("goal"):
		var side := 22.0
		_spawn(level, n.global_position + Vector2(-side, 0), "camp")
		_spawn(level, n.global_position + Vector2(side, 0), "lamp")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7000 + level_number
	var cells := tilemap.get_used_cells(layer)
	cells.sort_custom(func(a, b): return a.x < b.x)
	var last_x := -999
	var gap := 14 if dark else 30
	var made := 0
	for c in cells:
		if made >= 14 or c.x < 6:
			continue
		if tilemap.get_cell_source_id(layer, c + Vector2i.UP) != -1:
			continue
		if c.x - last_x < gap or rng.randf() > 0.2:
			continue
		last_x = c.x
		_spawn(level, tilemap.to_global(tilemap.map_to_local(c)) + Vector2(0, -8), ["camp", "lamp", "torch", "lamp"][rng.randi() % 4])
		made += 1


static func _spawn(level: Node, pos: Vector2, k: String) -> void:
	var tch := Torch.new()
	tch.kind = k
	tch.camp = k == "camp"
	tch.position = pos
	level.add_child(tch)


func _ready() -> void:
	z_index = 1
	_light = make_light(Color(1.0, 0.6, 0.22), 0.9, 190.0 if camp else 150.0)
	_light.position = Vector2(4, -18) if kind == "lamp" else Vector2(0, -12)
	add_child(_light)
	# additive halo so the air itself glows (PointLight2D only lights sprites, not the bare sky)
	_halo = Node2D.new()
	_halo.z_index = 2
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_halo.material = mat
	_halo.position = _light.position
	_halo.draw.connect(_draw_halo)
	add_child(_halo)


func _process(delta: float) -> void:
	_t += delta
	var f := 0.85 + 0.15 * sin(_t * 17.0) + 0.08 * sin(_t * 41.0) + randf() * 0.05
	_light.energy = f * 0.9
	_flick = f
	_halo.queue_redraw()
	_light.texture_scale = (190.0 if camp else 150.0) / 128.0 * (0.92 + 0.08 * f)
	if randf() < delta * 6.0:
		_embers.append([randf_range(-3.0, 3.0) + (4.0 if kind == "lamp" else 0.0), -14.0 if kind != "lamp" else -22.0, randf_range(-6.0, 6.0), randf_range(-26.0, -14.0), 1.0])
	for e in _embers:
		e[0] += e[2] * delta
		e[1] += e[3] * delta
		e[4] -= delta * 0.9
	if randf() < delta * 3.0:
		_smoke.append([randf_range(-1.5, 1.5) + (4.0 if kind == "lamp" else 0.0), -22.0 if kind == "lamp" else (-20.0 if kind == "torch" else -18.0), 1.0])
	for s in _smoke:
		s[0] += sin(_t * 2.0 + s[1] * 0.1) * 6.0 * delta
		s[1] -= 12.0 * delta
		s[2] -= delta * 0.55
	_smoke = _smoke.filter(func(s): return s[2] > 0.0)
	_embers = _embers.filter(func(e): return e[4] > 0.0)
	queue_redraw()


func _draw_halo() -> void:
	var tex := light_texture()
	var big := (150.0 if camp else 120.0) * (0.9 + 0.1 * _flick)
	var tint := Color(1.0, 0.5, 0.18, 0.11 * _flick)
	_halo.draw_texture_rect(tex, Rect2(-big, -big, big * 2.0, big * 2.0), false, tint)
	var core := big * 0.38
	_halo.draw_texture_rect(tex, Rect2(-core, -core - 2.0, core * 2.0, core * 2.0), false, Color(1.0, 0.75, 0.35, 0.14 * _flick))


func _draw() -> void:
	if camp:
		# logs
		draw_rect(Rect2(-7, -3, 14, 3), Color(0.35, 0.2, 0.1))
		draw_rect(Rect2(-5, -5, 10, 2), Color(0.45, 0.27, 0.13))
		draw_rect(Rect2(-8, -1, 3, 1), Color(0.2, 0.2, 0.25))
		draw_rect(Rect2(5, -1, 3, 1), Color(0.2, 0.2, 0.25))
		_flame(-5.0, 11.0)
	elif kind == "lamp":
		# lamp post with a hanging fire lantern
		draw_rect(Rect2(-1, -26, 2, 26), Color(0.22, 0.22, 0.28))
		draw_rect(Rect2(-1, -27, 8, 2), Color(0.22, 0.22, 0.28))
		draw_rect(Rect2(3, -25, 1, 3), Color(0.3, 0.3, 0.36))
		draw_rect(Rect2(1, -22, 5, 7), Color(0.3, 0.3, 0.36))
		draw_rect(Rect2(2, -21, 3, 5), Color(1.0, 0.6, 0.15, 0.55 + 0.25 * sin(_t * 13.0)))
		draw_rect(Rect2(3, -20, 1, 3), Color(1.0, 0.95, 0.6))
		draw_rect(Rect2(0, -15, 7, 1), Color(0.3, 0.3, 0.36))
	else:
		# wall torch on a pole
		draw_rect(Rect2(-1, -14, 2, 14), Color(0.4, 0.26, 0.14))
		draw_rect(Rect2(-3, -16, 6, 3), Color(0.3, 0.3, 0.36))
		_flame(-16.0, 8.0)
	for s in _smoke:
		var sz: float = 2.0 + (1.0 - s[2]) * 4.0
		draw_rect(Rect2(s[0] - sz / 2.0, s[1], sz, sz), Color(0.55, 0.55, 0.62, 0.35 * s[2]))
	for e in _embers:
		var hot := Color(1.0, 0.75, 0.25, e[4]) if e[4] > 0.4 else Color(1.0, 0.3, 0.1, e[4])
		draw_rect(Rect2(e[0], e[1], 1, 1), hot)


func _flame(base_y: float, h: float) -> void:
	var w := 5.0 if not camp else 8.0
	var a := h * (0.8 + 0.2 * sin(_t * 12.0))
	draw_rect(Rect2(-w / 2.0, base_y - a * 0.55, w, a * 0.55), Color(0.9, 0.25, 0.1, 0.95))
	draw_rect(Rect2(-w / 2.0 + 1.0, base_y - a * 0.8, w - 2.0, a * 0.6), Color(1.0, 0.55, 0.1))
	draw_rect(Rect2(-w / 2.0 + 2.0, base_y - a, w - 4.0 + 1.0, a * 0.55), Color(1.0, 0.85, 0.3))
	draw_rect(Rect2(-1.0, base_y - a * 0.45, 2.0, a * 0.3), Color(1.0, 1.0, 0.8))
	var tip := sin(_t * 9.0)
	draw_rect(Rect2(tip * 1.5 - 0.5, base_y - a - 2.0, 1.0, 2.0), Color(1.0, 0.6, 0.15, 0.8))
