extends Node2D
## Bow or staff held by the player (drawn in code). Flips with the pivot; recoils when fired.

var kind := "bow"
var _recoil := 0.0


func kick() -> void:
	_recoil = 1.0


func _process(delta: float) -> void:
	_recoil = maxf(_recoil - delta * 6.0, 0.0)
	queue_redraw()


func _draw() -> void:
	if kind == "bow":
		var pull := _recoil * 3.0
		draw_arc(Vector2(2, 0), 8.0, -PI / 2.2, PI / 2.2, 10, Color(0.62, 0.38, 0.2), 2.0)
		draw_line(Vector2(2 + 8 * cos(PI / 2.2), -8 * sin(PI / 2.2)), Vector2(2 - pull, 0), Color(0.9, 0.9, 0.9), 1.0)
		draw_line(Vector2(2 + 8 * cos(PI / 2.2), 8 * sin(PI / 2.2)), Vector2(2 - pull, 0), Color(0.9, 0.9, 0.9), 1.0)
	else:
		draw_line(Vector2(0, 8), Vector2(0, -9), Color(0.5, 0.32, 0.18), 2.0)
		var g := 1.0 + _recoil * 0.8
		draw_circle(Vector2(0, -11), 4.0 * g, Color(0.35, 0.5, 1.0, 0.45))
		draw_circle(Vector2(0, -11), 2.5, Color(0.55, 0.8, 1.0))
		draw_circle(Vector2(0, -11), 1.0, Color.WHITE)
