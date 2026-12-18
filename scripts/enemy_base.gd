class_name EnemyBase
extends Node2D
## Ordinary enemy: composes HealthComponent + HurtboxComponent + DamageZone (children named
## "Hurtbox" and "Killzone" in the scene) + VisibleOnScreenEnabler2D. Group "enemy" (and "boss" if is_boss).
## Subclasses override _on_damaged() / _on_died() / _play_death().

signal defeated

@export var max_hp := 1
@export var is_boss := false
@export var invuln_time := 0.35
## Enemies further than this off-screen margin are paused (ignored for bosses).
@export var enabler_rect := Rect2(-48, -64, 96, 80)

var health: HealthComponent
var hurtbox: HurtboxComponent
var zone: DamageZone

var hp: int:
	get: return health.hp if health else 0
var dead: bool:
	get: return health.dead if health else false


func _ready() -> void:
	add_to_group("enemy")
	if is_boss:
		add_to_group("boss")
	health = HealthComponent.new()
	health.name = "Health"
	health.max_hp = max_hp
	health.invuln_time = invuln_time
	add_child(health)
	health.hp = max_hp
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	hurtbox = get_node_or_null("Hurtbox") as HurtboxComponent
	if hurtbox:
		hurtbox.health = health
	zone = get_node_or_null("Killzone") as DamageZone
	if not is_boss:
		var en := VisibleOnScreenEnabler2D.new()
		en.rect = enabler_rect
		add_child(en)


## Compat for player sword/pogo that call target.die().
func die() -> void:
	if health:
		health.take_damage(1, global_position)


func _on_damaged(_amount: int, _from_pos: Vector2) -> void:
	if health.dead:
		return
	Fx.sfx("res://assets/sounds/hurt.wav", -6.0, 1.2)
	Fx.burst(global_position + Vector2(0, -12), Color(1, 1, 1), 8, 80.0)


func _on_died() -> void:
	if zone:
		zone.set_active(false)
	if hurtbox:
		hurtbox.set_active(false)
	Fx.sfx("res://assets/sounds/explosion.wav", -8.0, 0.8 if is_boss else 1.5)
	Fx.burst(global_position + Vector2(0, -8), Color(0.55, 0.8, 0.1), 60 if is_boss else 16, 160.0 if is_boss else 90.0)
	GameState.add_xp(60 if is_boss else 5)
	var fade := _play_death()
	if is_boss:
		defeated.emit()
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, fade)
	tween.tween_callback(queue_free)


## Override to play a death animation. Returns fade-out duration.
func _play_death() -> float:
	return 1.0 if is_boss else 0.4
