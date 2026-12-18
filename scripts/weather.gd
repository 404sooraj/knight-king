class_name Weather
extends CanvasLayer
## Screen-space ambient effects drawn in code (no assets, one draw call per frame).
## kinds: clouds, fireflies, leaves, snow, rain, storm, rays, fog, stars. Several can be combined.
## Level.gd picks them per act via Weather.for_level().

const PX := 3.0   # chunky pixel size

var kinds: Array = []
var _canvas: Control
var _p := {}      # kind -> array of particles [x, y, speed, phase, size]
var _t := 0.0
var _flash := 0.0
var _shoot: Array = []   # shooting star [pos, vel, life]
var _size := Vector2(1152, 648)


static func for_level(level: int) -> Array:
	var act := GameState.act_of(level)
	var k: Array
	match act:
		0: k = []
		1: k = ["rays"]
		2: k = ["leaves"]
		3: k = ["snow"]
		4: k = ["rain", "fog"]
		_: k = ["storm"] if level < 28 else ["fog"]
	var t := GameState.time_of_day(level)
	if t == "night":
		k += ["stars", "moon"]
		if act <= 2:
			k.append("fireflies")
	elif t == "day" or t == "dawn":
		if act <= 2 and not k.has("rays"):
			k.append("clouds")
	if t == "dusk" and act <= 2:
		k.append("fireflies")
	return k


static func attach(parent: Node, level: int) -> void:
	var w := Weather.new()
	w.kinds = for_level(level)
	parent.add_child(w)


func _ready() -> void:
	layer = 0
	follow_viewport_enabled = false
	_canvas = Control.new()
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_all)
	add_child(_canvas)
	_size = get_viewport().get_visible_rect().size
	var counts := {"clouds": 7, "fireflies": 26, "leaves": 40, "snow": 90, "rain": 110, "storm": 170, "rays": 6, "fog": 9, "stars": 50, "moon": 1}
	for k in kinds:
		var arr := []
		for i in counts.get(k, 20):
			arr.append([randf() * _size.x, randf() * _size.y, randf_range(0.6, 1.4), randf() * TAU, randf_range(0.7, 1.5)])
		_p[k] = arr


func _process(delta: float) -> void:
	_t += delta
	_size = get_viewport().get_visible_rect().size
	if "storm" in kinds:
		_flash = maxf(_flash - delta * 3.0, 0.0)
		if randf() < delta * 0.12:
			_flash = 1.0
	if "stars" in kinds and randf() < delta * 0.25:
		_shoot.append([Vector2(randf() * _size.x, randf() * _size.y * 0.3), Vector2(420, 190), 0.9])
	for s in _shoot:
		s[0] += s[1] * delta
		s[2] -= delta
	_shoot = _shoot.filter(func(s): return s[2] > 0.0)
	for k in _p:
		for q in _p[k]:
			_step(k, q, delta)
	_canvas.queue_redraw()


func _step(k: String, q: Array, d: float) -> void:
	var w := _size.x
	var h := _size.y
	match k:
		"snow":
			q[1] += 40.0 * q[2] * d
			q[0] += sin(_t + q[3]) * 14.0 * d
		"rain":
			q[1] += 520.0 * q[2] * d
			q[0] -= 90.0 * d
		"storm":
			q[1] += 700.0 * q[2] * d
			q[0] -= 260.0 * d
		"leaves":
			q[1] += 45.0 * q[2] * d
			q[0] += (30.0 + sin(_t * 1.5 + q[3]) * 30.0) * d
		"fireflies":
			q[0] += sin(_t * 0.7 + q[3]) * 14.0 * d
			q[1] += cos(_t * 0.9 + q[3] * 2.0) * 10.0 * d
		"clouds":
			q[0] += 10.0 * q[2] * d
		"fog":
			q[0] += 6.0 * q[2] * d
		"rays":
			pass
	if q[1] > h + 10.0:
		q[1] = -10.0
		q[0] = randf() * w
	if q[0] > w + 120.0:
		q[0] = -120.0
	elif q[0] < -120.0:
		q[0] = w + 100.0


func _r(c: Control, x: float, y: float, w: float, h: float, col: Color) -> void:
	c.draw_rect(Rect2(snappedf(x, PX), snappedf(y, PX), w, h), col)


func _draw_all() -> void:
	var c := _canvas
	var w := _size.x
	var h := _size.y
	for k in kinds:
		var arr: Array = _p.get(k, [])
		match k:
			"clouds":
				for q in arr:
					var y: float = 20.0 + fmod(q[1], h * 0.4)
					for b in 4:
						_r(c, q[0] + b * 18.0 * q[4], y - (b % 2) * 6.0, 30.0 * q[4], 12.0, Color(1, 1, 1, 0.55))
					_r(c, q[0], y + 12.0, 90.0 * q[4], 6.0, Color(0.85, 0.92, 1, 0.45))
			"fireflies":
				for q in arr:
					var a := 0.35 + 0.65 * absf(sin(_t * 1.6 + q[3]))
					_r(c, q[0], q[1], PX, PX, Color(0.8, 1.0, 0.4, a))
					_r(c, q[0] - PX, q[1] - PX, PX * 3.0, PX * 3.0, Color(0.8, 1.0, 0.4, a * 0.18))
			"leaves":
				var cols := [Color(0.9, 0.45, 0.1), Color(0.8, 0.2, 0.1), Color(0.95, 0.7, 0.2)]
				for q in arr:
					_r(c, q[0], q[1], PX * 2.0, PX, cols[int(q[3] * 3.0) % 3])
					_r(c, q[0] + PX * (1.0 if sin(_t * 4.0 + q[3]) > 0 else 0.0), q[1] + PX, PX, PX, cols[int(q[3] * 3.0) % 3].darkened(0.25))
			"snow":
				for q in arr:
					_r(c, q[0], q[1], PX * q[4], PX * q[4], Color(1, 1, 1, 0.85))
			"rain":
				for q in arr:
					c.draw_line(Vector2(q[0], q[1]), Vector2(q[0] + 4.0, q[1] - 14.0 * q[2]), Color(0.7, 0.8, 1.0, 0.5), 2.0)
			"storm":
				for q in arr:
					c.draw_line(Vector2(q[0], q[1]), Vector2(q[0] + 12.0, q[1] - 26.0 * q[2]), Color(0.65, 0.75, 1.0, 0.55), 2.0)
				c.draw_rect(Rect2(0, 0, w, h), Color(0.05, 0.05, 0.15, 0.18))
				if _flash > 0.0:
					c.draw_rect(Rect2(0, 0, w, h), Color(0.85, 0.9, 1.0, 0.35 * _flash))
			"rays":
				for i in arr.size():
					var q: Array = arr[i]
					var x0: float = fmod(q[0] * 0.6, w)
					var a := 0.05 + 0.04 * sin(_t * 0.6 + q[3])
					var wd: float = 40.0 * q[4]
					c.draw_colored_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x0 + wd, 0), Vector2(x0 + wd + h * 0.5, h), Vector2(x0 + h * 0.5 - wd * 0.3, h)]), Color(1.0, 0.9, 0.55, a))
			"fog":
				for q in arr:
					var y: float = h * 0.6 + fmod(q[1], h * 0.4)
					c.draw_rect(Rect2(q[0] - 120.0, y, 300.0 * q[4], 36.0), Color(0.75, 0.75, 0.9, 0.07))
			"moon":
				var m := Vector2(w * 0.82, h * 0.2)
				c.draw_circle(m, 46.0, Color(0.8, 0.85, 1.0, 0.08))
				c.draw_circle(m, 34.0, Color(0.85, 0.9, 1.0, 0.12))
				c.draw_circle(m, 24.0, Color(0.96, 0.96, 0.85))
				c.draw_circle(m + Vector2(9, -4), 20.0, Color(0.1, 0.12, 0.3, 0.0))
				c.draw_circle(m + Vector2(-7, 5), 3.5, Color(0.8, 0.8, 0.7))
				c.draw_circle(m + Vector2(6, -8), 2.5, Color(0.8, 0.8, 0.7))
				c.draw_circle(m + Vector2(5, 9), 2.0, Color(0.82, 0.82, 0.72))
			"stars":
				for q in arr:
					var a := 0.3 + 0.7 * absf(sin(_t * 1.2 + q[3]))
					_r(c, q[0], fmod(q[1], h * 0.5), PX if q[4] < 1.2 else PX * 1.5, PX, Color(1, 1, 1, a * 0.8))
	for s in _shoot:
		var p: Vector2 = s[0]
		for i in 8:
			c.draw_rect(Rect2(p - s[1].normalized() * i * 7.0, Vector2(PX, PX)), Color(1.0, 0.8 - i * 0.08, 0.5, s[2] * (1.0 - i / 8.0)))
