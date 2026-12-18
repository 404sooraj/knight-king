extends Node2D
## Level exit door, drawn in code. Locked (boss alive): dark with bars. Open: glowing portal.

var open := true
var _t := 0.0
var _light: PointLight2D


func _ready() -> void:
	_light = Torch.make_light(Color(0.4, 0.8, 1.0), 0.9, 130.0)
	_light.position = Vector2(0, -18)
	add_child(_light)


func _process(delta: float) -> void:
	_t += delta
	_light.enabled = open
	_light.energy = 0.8 + 0.2 * sin(_t * 3.0)
	queue_redraw()


func _draw() -> void:
	var stone := Color(0.42, 0.44, 0.52)
	var dark := Color(0.16, 0.17, 0.24)
	# arch frame
	draw_rect(Rect2(-14, -38, 28, 38), dark)
	draw_rect(Rect2(-14, -38, 4, 38), stone)
	draw_rect(Rect2(10, -38, 4, 38), stone)
	draw_rect(Rect2(-14, -40, 28, 4), stone)
	draw_rect(Rect2(-10, -36, 20, 36), Color(0.05, 0.05, 0.1))
	if open:
		var p := 0.5 + 0.5 * sin(_t * 3.0)
		draw_rect(Rect2(-10, -36, 20, 36), Color(0.25, 0.7, 1.0, 0.35 + 0.2 * p))
		for i in 6:
			var y := -34.0 + fposmod(i * 7.0 - _t * 18.0, 34.0)
			var w := 14.0 - absf(y + 17.0) * 0.18
			draw_rect(Rect2(-w / 2.0 + sin(_t * 2.0 + i) * 2.0, y, w, 2), Color(0.8, 0.95, 1.0, 0.55))
		draw_rect(Rect2(-4, -36, 8, 36), Color(0.9, 1.0, 1.0, 0.18 + 0.12 * p))
		draw_circle(Vector2(0, -18), 20.0, Color(0.4, 0.8, 1.0, 0.07))
	else:
		for x in [-7, -2, 3, 8]:
			draw_rect(Rect2(x - 1, -36, 2, 36), Color(0.3, 0.3, 0.38))
		draw_rect(Rect2(-10, -22, 20, 2), Color(0.3, 0.3, 0.38))
