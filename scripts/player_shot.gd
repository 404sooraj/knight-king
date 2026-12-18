class_name PlayerShot
extends Area2D
## Player projectile: an arrow (straight, single hit) or a magic orb (pierces, bursts on walls).
## Pooled by the player: call fire() to (re)use. Layers: mask 1 (world) + 4 (enemy hurtboxes).

var kind := "arrow"
var damage := 1
var dir := 1
var speed := 260.0
var _life := 0.0
var _active := false
var _t := 0.0
var _hit_ids := {}


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1 | 4
	monitorable = false
	var cs := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = 4.0
	cs.shape = sh
	add_child(cs)
	area_entered.connect(_on_area)
	body_entered.connect(_on_body)
	_set_active(false)


func fire(at: Vector2, d: int, k: String, dmg: int) -> void:
	kind = k
	damage = dmg
	dir = d
	speed = 280.0 if k == "arrow" else 170.0
	_life = 1.1 if k == "arrow" else 1.6
	_t = 0.0
	_hit_ids.clear()
	global_position = at
	_set_active(true)


func _set_active(on: bool) -> void:
	_active = on
	visible = on
	set_deferred("monitoring", on)
	set_physics_process(on)


func _physics_process(delta: float) -> void:
	_t += delta
	global_position.x += dir * speed * delta
	if kind == "staff":
		global_position.y += sin(_t * 14.0) * 0.6
		if int(_t * 60.0) % 3 == 0:
			Fx.burst(global_position, Color(0.5, 0.7, 1.0), 1, 14.0)
	_life -= delta
	if _life <= 0.0:
		_set_active(false)
	queue_redraw()


func _on_area(area: Area2D) -> void:
	if not _active or _hit_ids.has(area.get_instance_id()):
		return
	_hit_ids[area.get_instance_id()] = true
	var ok := false
	if area.has_method("hit"):
		ok = area.hit(damage, global_position)
	elif area.get_parent() and area.get_parent().has_method("die"):
		area.get_parent().die()
		ok = true
	if kind == "arrow" or not ok:
		_end(ok)


func _on_body(_b: Node2D) -> void:
	if _active:
		_end(false)


func _end(hit: bool) -> void:
	var c := Color(1, 0.9, 0.6) if kind == "arrow" else Color(0.55, 0.75, 1.0)
	Fx.burst(global_position, c, 10 if kind == "staff" else 5, 70.0)
	_set_active(false)


func _draw() -> void:
	if kind == "arrow":
		var d := float(dir)
		draw_line(Vector2(-8 * d, 0), Vector2(5 * d, 0), Color(0.75, 0.55, 0.3), 2.0)
		draw_colored_polygon(PackedVector2Array([Vector2(8 * d, 0), Vector2(4 * d, -3), Vector2(4 * d, 3)]), Color(0.9, 0.92, 1.0))
		draw_line(Vector2(-8 * d, 0), Vector2(-10 * d, -3), Color(0.9, 0.3, 0.3), 1.0)
		draw_line(Vector2(-8 * d, 0), Vector2(-10 * d, 3), Color(0.9, 0.3, 0.3), 1.0)
	else:
		var pulse := 1.0 + 0.2 * sin(_t * 30.0)
		draw_circle(Vector2.ZERO, 6.0 * pulse, Color(0.3, 0.45, 1.0, 0.35))
		draw_circle(Vector2.ZERO, 4.0 * pulse, Color(0.45, 0.7, 1.0))
		draw_circle(Vector2.ZERO, 2.0, Color(0.95, 0.98, 1.0))
