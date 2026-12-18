class_name HurtboxComponent
extends Area2D
## Enemy-side target for player attacks (layer value 4). Forwards hits to a HealthComponent.

@export var health: HealthComponent
## Optional directional shield: while shield_active, hits from the side the owner faces (shield_dir = -1/+1)
## are blocked (signal `blocked`, no damage) unless the attacker is shield_open_above px above this node (pogo).
@export var shield_active := false
@export var shield_dir := 0
@export var shield_open_above := 40.0

signal blocked(from_pos: Vector2)


func _init() -> void:
	collision_layer = 4
	collision_mask = 0


## Returns true if damage was applied.
func hit(amount: int, from_pos := Vector2.ZERO) -> bool:
	if shield_active and shield_dir != 0 and signf(from_pos.x - global_position.x) == shield_dir \
			and from_pos.y > global_position.y - shield_open_above:
		blocked.emit(from_pos)
		return false
	return health != null and health.take_damage(amount, from_pos)


## Enables/disables being hit (safe to call from physics callbacks).
func set_active(on: bool) -> void:
	set_deferred("monitorable", on)
