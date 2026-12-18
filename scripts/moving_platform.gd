extends AnimatableBody2D
## One-way platform that glides back and forth between its start and start + travel.

@export var travel := Vector2(64, 0)
## Seconds for a single one-way trip.
@export var duration := 2.5

var _origin: Vector2
var _time := 0.0


func _ready() -> void:
	_origin = position


func _physics_process(delta: float) -> void:
	_time += delta
	var weight := (1.0 - cos(_time * PI / duration)) / 2.0
	position = _origin + travel * weight
