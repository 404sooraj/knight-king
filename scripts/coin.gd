extends Area2D



func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	var hud := get_tree().get_first_node_in_group("hud")
	if hud:
		hud.add_coin()
	Fx.burst(global_position, Color(1.0, 0.85, 0.2), 6, 40.0)
	queue_free()
