class_name Killzone
extends DamageZone
## Pits / hazards. Thin alias of DamageZone, defaults to instakill. Kept for scene paths.


func _init() -> void:
	super()
	instakill = true
