class_name WarpFx
extends Node2D
## Level-to-level teleport beam. play_out() beams the player away; play_in() beams them into the next level.
## Drawn in code (no assets): light column, ground ring and rising sparkles.

const DURATION := 1.25
var _t := 0.0
var _out := true
var _player: Node2D
var _sparks: Array = []


static func play_out(player: Node2D) -> void:
	await _run(player, true)


static func play_in(player: Node2D) -> void:
	await _run(player, false)


static func _run(player: Node2D, out: bool) -> void:
	var fx := WarpFx.new()
	fx._out = out
	fx._player = player
	fx.z_index = 50
	player.get_parent().add_child(fx)
	fx.global_position = player.global_position + Vector2(0, 8)
	player.input_lock = DURATION + 0.2
	Fx.sfx("res://assets/sounds/power_up.wav", -4.0, 0.6 if out else 1.2)
	for i in 24:
		fx._sparks.append([randf_range(-9.0, 9.0), randf(), randf_range(30.0, 90.0)])
	await fx.tree_exited


func _process(delta: float) -> void:
	_t += delta
	var k := clampf(_t / DURATION, 0.0, 1.0)
	# k 0..1: beam opens (0-.25), player dissolves/forms (.25-.7), beam closes (.7-1)
	var body := clampf((k - 0.25) / 0.45, 0.0, 1.0)
	var amt := body if not _out else 1.0 - body   # 1 = fully visible
	if is_instance_valid(_player):
		var glow := 1.0 + (1.0 - amt) * 2.0
		_player.modulate = Color(glow, glow, glow * 1.1, amt if (amt > 0.0 or not _out) else 0.0)
		if _out:
			_player.scale = Vector2(1.0 - (1.0 - amt) * 0.4, 1.0 + (1.0 - amt) * 0.6)
		else:
			_player.scale = Vector2(1.0 - (1.0 - amt) * 0.4, 1.0 + (1.0 - amt) * 0.6)
	queue_redraw()
	if _t >= DURATION:
		if is_instance_valid(_player) and not _out:
			_player.modulate = Color.WHITE
			_player.scale = Vector2.ONE
		queue_free()


func _draw() -> void:
	var k := clampf(_t / DURATION, 0.0, 1.0)
	var open := clampf(k / 0.25, 0.0, 1.0)
	var close := clampf((k - 0.7) / 0.3, 0.0, 1.0)
	var w := 9.0 * open * (1.0 - close) + 1.0 * (1.0 - close) * open
	var h := 150.0 * open
	var a := 1.0 - close * 0.8
	# glow layers
	draw_rect(Rect2(-w * 1.9, -h, w * 3.8, h), Color(0.3, 0.7, 1.0, 0.12 * a))
	draw_rect(Rect2(-w * 1.4, -h, w * 2.8, h), Color(0.4, 0.8, 1.0, 0.2 * a))
	draw_rect(Rect2(-w, -h, w * 2.0, h), Color(0.6, 0.9, 1.0, 0.55 * a))
	draw_rect(Rect2(-w * 0.45, -h, w * 0.9, h), Color(0.95, 1.0, 1.0, 0.9 * a))
	draw_rect(Rect2(-w, -h, 2.0, h), Color(0.8, 1.0, 1.0, a))
	draw_rect(Rect2(w - 2.0, -h, 2.0, h), Color(0.8, 1.0, 1.0, a))
	# ground ring
	var rw := 14.0 * (open + 0.3 * sin(_t * 20.0)) * (1.0 - close * 0.5)
	for i in 28:
		var ang := TAU * i / 28.0
		draw_rect(Rect2(cos(ang) * rw - 1.0, sin(ang) * rw * 0.28 - 1.0, 2.0, 2.0), Color(0.8, 1.0, 1.0, a))
	# rising sparkles
	for s in _sparks:
		var y := -fmod(s[1] * h + _t * s[2], maxf(h, 1.0))
		draw_rect(Rect2(s[0] * open - 1.0, y, 2.0, 2.0), Color(1, 1, 1, a * 0.9))
