class_name Fx
extends RefCounted
## Tiny helpers for one-shot particles and sounds.


static func burst(pos: Vector2, color: Color, amount := 14, speed := 70.0) -> void:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = 0.5
	p.direction = Vector2.UP
	p.spread = 80.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector2(0, 260)
	p.scale_amount_min = 1.5
	p.scale_amount_max = 2.5
	p.color = color
	p.z_index = 20
	p.global_position = pos
	var scene: Node = (Engine.get_main_loop() as SceneTree).current_scene
	scene.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


static func sfx(path: String, volume_db := 0.0, pitch := 1.0) -> void:
	var a := AudioStreamPlayer.new()
	a.stream = load(path)
	a.volume_db = volume_db
	a.pitch_scale = pitch
	((Engine.get_main_loop() as SceneTree).current_scene).add_child(a)
	a.play()
	a.finished.connect(a.queue_free)
