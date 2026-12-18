class_name HealthComponent
extends Node
## Hit points with optional post-hit invulnerability. No per-frame work (timestamp based).

signal changed(hp: int, max_hp: int)
signal damaged(amount: int, from_pos: Vector2)
signal died

@export var max_hp := 1
@export var invuln_time := 0.0

var hp := 1
var dead := false
var _inv_until_ms := 0


func _ready() -> void:
	hp = max_hp


## Resets to full health (call after changing max_hp at runtime).
func reset() -> void:
	hp = max_hp
	dead = false
	_inv_until_ms = 0
	changed.emit(hp, max_hp)


func is_invulnerable() -> bool:
	return Time.get_ticks_msec() < _inv_until_ms


## Returns true if the damage was applied.
func take_damage(n: int, from_pos := Vector2.ZERO) -> bool:
	if dead or n <= 0 or is_invulnerable():
		return false
	hp = maxi(hp - n, 0)
	if invuln_time > 0.0:
		_inv_until_ms = Time.get_ticks_msec() + int(invuln_time * 1000.0)
	changed.emit(hp, max_hp)
	damaged.emit(n, from_pos)
	if hp <= 0:
		dead = true
		died.emit()
	return true


func heal(n: int) -> void:
	if dead or n <= 0:
		return
	hp = mini(hp + n, max_hp)
	changed.emit(hp, max_hp)
