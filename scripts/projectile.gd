class_name Projectile
extends Area2D
## Pooled projectile. Never instantiate directly: use ProjectilePool.fire().

@export var radius := 4.0
@export var color := Color(1.0, 0.45, 0.2)
@export var lifetime := 4.0
@export var arc_gravity := 0.0
@export var hits_world := true

var velocity := Vector2.ZERO
var damage := 1
var _life := 0.0
var _pool: Array
var active := false


func _init() -> void:
	collision_layer = 8
	collision_mask = 3 # world + player


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	if not active:
		_set_active(false)


func launch(pos: Vector2, vel: Vector2, dmg: int) -> void:
	position = pos
	velocity = vel
	damage = dmg
	_life = lifetime
	_set_active(true)


func _physics_process(delta: float) -> void:
	velocity.y += arc_gravity * delta
	position += velocity * delta
	_life -= delta
	if _life <= 0.0:
		release()


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		body.hurt(global_position)
		release()
	elif hits_world:
		release()


func release() -> void:
	if not active:
		return
	_set_active(false)
	_pool.append(self)


func _set_active(on: bool) -> void:
	active = on
	visible = on
	set_physics_process(on)
	set_deferred("monitoring", on)


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius, Color(0.1, 0.1, 0.17))
	draw_circle(Vector2.ZERO, radius - 1.0, color)
