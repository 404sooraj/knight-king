extends EnemyBase
## Patrolling slime. Tunables: speed, max_hp, patrol_range, is_boss (see EnemyBase).

@export var speed := 60.0
# Max distance from the start point before turning around (0 = only turn on walls)
@export var patrol_range := 0.0

var direction := 1
var origin_x := 0.0
var _stun := 0.0

@onready var ray_cast_left: RayCast2D = $RayCastLeft
@onready var ray_cast_right: RayCast2D = $RayCastRight
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	super()
	origin_x = position.x


func _physics_process(delta: float) -> void:
	if dead:
		return
	if _stun > 0.0:
		_stun -= delta
		return

	if ray_cast_left.is_colliding():
		direction = 1
		animated_sprite.flip_h = false
	elif ray_cast_right.is_colliding():
		direction = -1
		animated_sprite.flip_h = true

	if patrol_range > 0.0:
		if position.x > origin_x + patrol_range:
			direction = -1
			animated_sprite.flip_h = true
		elif position.x < origin_x - patrol_range:
			direction = 1
			animated_sprite.flip_h = false

	position.x += direction * speed * delta


func _on_damaged(amount: int, from_pos: Vector2) -> void:
	super(amount, from_pos)
	if dead:
		return
	_stun = 0.25
	animated_sprite.modulate = Color(3, 1, 1)
	create_tween().tween_property(animated_sprite, "modulate", Color.WHITE, 0.3)


func _play_death() -> float:
	animated_sprite.play("death")
	return super()
