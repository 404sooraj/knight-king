extends Area2D
## Touch to save your respawn point. If is_goal is set, touching it finishes the level.

@export var is_goal := false

var activated := false
var locked := false
var _door: Node2D

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	sprite.play("inactive")
	add_to_group("checkpoint")
	if is_goal:
		add_to_group("goal")
		sprite.hide()
		_door = preload("res://scripts/door.gd").new()
		add_child(_door)


func lock() -> void:
	locked = true
	if _door:
		_door.open = false
	else:
		modulate = Color(0.5, 0.5, 0.6, 0.8)


func unlock() -> void:
	locked = false
	modulate = Color.WHITE
	if _door:
		_door.open = true
	Fx.burst(global_position + Vector2(0, -20), Color(1.0, 0.85, 0.3), 24, 90.0)
	# re-test in case the player is already standing here
	for body in get_overlapping_bodies():
		_on_body_entered(body)


func _on_body_entered(body: Node2D) -> void:
	if activated or locked or not body.is_in_group("player"):
		return
	activated = true
	body.respawn_position = global_position + Vector2(0, -2)
	Fx.sfx("res://assets/sounds/power_up.wav", -6.0)
	Fx.burst(global_position + Vector2(0, -26), Color(1.0, 0.85, 0.3), 20, 80.0)
	sprite.play("raise")
	var hud := get_tree().get_first_node_in_group("hud")
	if is_goal and hud:
		hud.show_win()
	elif hud:
		hud.toast("CHECKPOINT")
	await sprite.animation_finished
	sprite.play("active")
