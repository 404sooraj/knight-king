extends Area2D
## Collectible. "heart" restores one heart, "double_jump" unlocks a second jump in the air.

@export_enum("heart", "double_jump") var kind := "heart"

const HEART := preload("res://assets/sprites/heart.png")
const FRUIT := preload("res://assets/sprites/fruit.png")

var _sprite: Sprite2D


func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if kind == "heart":
		_sprite.texture = HEART
		_sprite.scale = Vector2(1.6, 1.6)
	else:
		var atlas := AtlasTexture.new()
		atlas.atlas = FRUIT
		atlas.region = Rect2(0, 16, 16, 16)
		_sprite.texture = atlas
		_sprite.scale = Vector2(1.3, 1.3)
	add_child(_sprite)

	var tween := create_tween().set_loops()
	tween.tween_property(_sprite, "position:y", -3.0, 0.6).set_trans(Tween.TRANS_SINE)
	tween.tween_property(_sprite, "position:y", 3.0, 0.6).set_trans(Tween.TRANS_SINE)


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	var hud := get_tree().get_first_node_in_group("hud")
	if kind == "heart":
		if body.hp >= body.max_hp:
			return  # keep it for when you need it
		body.heal()
		Fx.sfx("res://assets/sounds/power_up.wav", -8.0, 1.4)
		Fx.burst(global_position, Color(1.0, 0.3, 0.4), 10, 60.0)
		if hud:
			hud.toast("+1 HEART")
	else:
		body.unlock_double_jump()
		Fx.sfx("res://assets/sounds/power_up.wav", -4.0, 0.9)
		Fx.burst(global_position, Color(1.0, 0.8, 0.2), 24, 100.0)
		if hud:
			hud.toast("DOUBLE JUMP! PRESS JUMP IN AIR")
	queue_free()
