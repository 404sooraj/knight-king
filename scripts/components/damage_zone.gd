class_name DamageZone
extends Area2D
## Hurts the player on contact. instakill kills outright (pits), otherwise player.hurt().
## contact_repeat re-applies damage while the player stays inside (checked every repeat_interval s).

@export var damage := 1
@export var instakill := false
@export var contact_repeat := false
@export var repeat_interval := 0.4

var _acc := 0.0


func _init() -> void:
	collision_layer = 8
	collision_mask = 2


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	set_physics_process(contact_repeat)


func _physics_process(delta: float) -> void:
	if not monitoring:
		return
	_acc += delta
	if _acc < repeat_interval:
		return
	_acc = 0.0
	for b in get_overlapping_bodies():
		_apply(b)


func _on_body_entered(body: Node2D) -> void:
	_apply(body)


func _apply(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	if instakill:
		body.die()
	else:
		body.hurt(global_position)


func set_active(on: bool) -> void:
	set_deferred("monitoring", on)
