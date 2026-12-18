extends CharacterBody2D

const BASE_SPEED := 100.0
const JUMP_VELOCITY := -270.0

# movement feel
const ACCEL := 900.0
const FRICTION := 1100.0
const AIR_ACCEL := 600.0
const AIR_FRICTION := 400.0
const FALL_GRAVITY_MULT := 1.25
const MAX_FALL_SPEED := 420.0
const COYOTE_TIME := 0.12
const JUMP_BUFFER := 0.12
const JUMP_CUT := 0.5
const DOUBLE_JUMP_MULT := 0.9
const POGO_BOUNCE := -250.0
const CORNER_NUDGE := 4
const SWORD_REST_DEG := 235.0  # sheathed at the waist, pointing down and back
const SWORD_REST_SCALE := Vector2(0.75, 0.75)
const SWORD_REST_POS := Vector2(-1, -8)
const SWORD_HAND_POS := Vector2(7, -9)
const ATTACK_TIME := 0.24
const ATTACK_COOLDOWN := 0.34

var max_hp := 3
var speed := BASE_SPEED
var hp := 3
var facing := 1
var dead := false
var respawn_position := Vector2.ZERO
var has_double_jump := false
## Seconds during which player input is ignored (set by Dialogue after it closes).
var input_lock := 0.0

var _attack_timer := 0.0
var _cooldown := 0.0
var _invuln := 0.0
var _knock := 0.0
var _swing_tween: Tween
var _coyote := 0.0
var _buffer := 0.0
var _air_jumps := 1
var _pogo_t := 0.0
var _pogo_grace := 0.0

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var pivot: Node2D = $Pivot
@onready var sword: Sprite2D = $Pivot/SwordSprite
@onready var slash: AnimatedSprite2D = $Pivot/Slash
@onready var hitbox: Area2D = $Pivot/Hitbox
@onready var pogo_box: Area2D = $PogoBox
var _held: Node2D
var _trail: Array = []   # [msec, position] samples while grounded (safe spots to return to)
var _trail_t := 0.0
var _shots: Array[PlayerShot] = []


func _ready() -> void:
	add_to_group("player")
	respawn_position = global_position
	has_double_jump = GameState.has_double_jump or GameState.current_level >= 9
	_setup_inputs()
	hitbox.area_entered.connect(_on_hitbox_area_entered)
	pogo_box.area_entered.connect(_on_pogo_area_entered)
	animated_sprite.play("idle")
	sword.rotation_degrees = SWORD_REST_DEG
	sword.position = SWORD_REST_POS
	sword.scale = SWORD_REST_SCALE
	sword.z_index = -2  # behind the knight while sheathed
	_held = preload("res://scripts/held_weapon.gd").new()
	_held.position = Vector2(8, -4)
	_held.z_index = 1
	pivot.add_child(_held)
	max_hp = GameState.max_hp()
	hp = max_hp
	speed = BASE_SPEED * GameState.speed_mult()
	if not GameState.has_weapon(GameState.weapon):
		GameState.weapon = "sword"
	_apply_weapon_visuals()
	if GameState.warp_in:
		GameState.warp_in = false
		call_deferred("_warp_in")
	var glow := Torch.make_light(Color(1.0, 0.85, 0.6), 0.45, 90.0)
	glow.position = Vector2(0, -10)
	add_child(glow)
	GameState.progress_changed.connect(_on_progress)
	GameState.leveled_up.connect(_on_level_up)


## Registers the attack key (X / J / left mouse) and WASD alternatives at runtime.
func _setup_inputs() -> void:
	_add_keys("attack", [KEY_X, KEY_J])
	_add_keys("swap", [KEY_Q, KEY_TAB])
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("attack", click)
	_add_keys("ui_left", [KEY_A])
	_add_keys("ui_right", [KEY_D])
	_add_keys("ui_accept", [KEY_W, KEY_UP])
	_add_keys("ui_down", [KEY_S])


func _add_keys(action: StringName, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)


func _physics_process(delta: float) -> void:
	if dead:
		return
	if input_lock > 0.0:
		input_lock -= delta
		if not is_on_floor():
			velocity += get_gravity() * delta
		velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
		move_and_slide()
		return

	_record_trail(delta)
	_attack_timer = maxf(_attack_timer - delta, 0.0)
	_cooldown = maxf(_cooldown - delta, 0.0)
	_knock = maxf(_knock - delta, 0.0)
	_invuln = maxf(_invuln - delta, 0.0)
	_pogo_grace = maxf(_pogo_grace - delta, 0.0)
	_buffer = maxf(_buffer - delta, 0.0)

	# gravity: lighter going up, heavier coming down, capped
	if not is_on_floor():
		var mult := 1.0 if velocity.y < 0.0 else FALL_GRAVITY_MULT
		velocity += get_gravity() * mult * delta
		velocity.y = minf(velocity.y, MAX_FALL_SPEED)
		_coyote = maxf(_coyote - delta, 0.0)
	else:
		_coyote = COYOTE_TIME
		_air_jumps = 1

	# jump: buffer + coyote + double jump + variable height
	if Input.is_action_just_pressed("ui_accept"):
		_buffer = JUMP_BUFFER
		if _coyote <= 0.0 and has_double_jump and _air_jumps > 0 and _knock <= 0.0:
			_air_jumps -= 1
			_buffer = 0.0
			velocity.y = JUMP_VELOCITY * DOUBLE_JUMP_MULT
			$JumpSound.pitch_scale = 1.4
			$JumpSound.play()
			Fx.burst(global_position, Color(1, 1, 1, 0.9), 8, 50.0)
	if _buffer > 0.0 and _coyote > 0.0 and _knock <= 0.0:
		_buffer = 0.0
		_coyote = 0.0
		velocity.y = JUMP_VELOCITY
		$JumpSound.pitch_scale = 1.0
		$JumpSound.play()
	if Input.is_action_just_released("ui_accept") and velocity.y < 0.0:
		velocity.y *= JUMP_CUT

	if Input.is_action_just_pressed("swap"):
		_swap_weapon()
	if Input.is_action_just_pressed("attack") and _cooldown <= 0.0:
		_attack()

	if _pogo_t > 0.0:
		_pogo_t -= delta
		if _pogo_t <= 0.0 or is_on_floor():
			_end_pogo()

	# horizontal movement with acceleration / friction
	var direction := Input.get_axis("ui_left", "ui_right")
	if _knock <= 0.0:
		var grounded := is_on_floor()
		if direction != 0:
			facing = 1 if direction > 0 else -1
			var accel := ACCEL if grounded else AIR_ACCEL
			velocity.x = move_toward(velocity.x, direction * speed, accel * delta)
		else:
			var fric := FRICTION if grounded else AIR_FRICTION
			velocity.x = move_toward(velocity.x, 0.0, fric * delta)

	_corner_correct(delta)

	animated_sprite.flip_h = facing < 0
	if _attack_timer <= 0.0:
		pivot.scale.x = facing

	move_and_slide()
	_update_animation()

	# blink while invulnerable
	var a := 0.35 if _invuln > 0.0 and int(_invuln * 14.0) % 2 == 0 else 1.0
	animated_sprite.modulate.a = a
	sword.modulate.a = a
	_held.modulate.a = a


## If the head clips a block corner while rising, slide sideways instead of bonking.
func _corner_correct(delta: float) -> void:
	if velocity.y >= 0.0:
		return
	var motion := Vector2(0, velocity.y * delta)
	if not test_move(global_transform, motion):
		return
	for i in range(1, CORNER_NUDGE + 1):
		for side in [-1, 1]:
			var t := global_transform.translated(Vector2(side * i, 0))
			if not test_move(t, motion):
				global_position.x += side * i
				return


func _update_animation() -> void:
	var anim := "idle"
	if _knock > 0.0:
		anim = "hit"
	elif not is_on_floor():
		anim = "jump"
	elif absf(velocity.x) > 5.0:
		anim = "run"
	if animated_sprite.animation != anim:
		animated_sprite.play(anim)


func _on_progress() -> void:
	var was := max_hp
	max_hp = GameState.max_hp()
	if max_hp > was:
		hp += max_hp - was
	hp = mini(hp, max_hp)
	speed = BASE_SPEED * GameState.speed_mult()


func _on_level_up(lv: int) -> void:
	max_hp = GameState.max_hp()
	hp = max_hp
	Fx.burst(global_position + Vector2(0, -12), Color(1, 0.9, 0.3), 30, 110.0)
	Fx.sfx("res://assets/sounds/power_up.wav", -4.0)
	var hud := get_tree().get_first_node_in_group("hud")
	if hud:
		hud.toast("LEVEL UP!  LV %d" % lv)


func _swap_weapon() -> void:
	GameState.cycle_weapon()
	_apply_weapon_visuals()
	Fx.burst(global_position + Vector2(0, -14), Color(0.9, 0.9, 1.0), 6, 40.0)
	var hud := get_tree().get_first_node_in_group("hud")
	if hud:
		hud.toast(GameState.WEAPON_NAMES[GameState.weapon])


func _apply_weapon_visuals() -> void:
	var w := GameState.weapon
	sword.visible = w == "sword"
	_held.visible = w != "sword"
	_held.kind = "bow" if w == "bow" else "staff"


func _fire_shot() -> void:
	_cooldown = 0.42 if GameState.weapon == "bow" else 0.75
	pivot.scale.x = facing
	_held.kick()
	$SwingSound.pitch_scale = 1.6 if GameState.weapon == "bow" else 0.7
	$SwingSound.play()
	var shot: PlayerShot = null
	for sh in _shots:
		if not sh.visible:
			shot = sh
			break
	if shot == null:
		shot = PlayerShot.new()
		get_parent().add_child(shot)
		_shots.append(shot)
	shot.fire(global_position + Vector2(facing * 12, -6), facing, GameState.weapon, GameState.damage())


func _attack() -> void:
	if GameState.weapon != "sword":
		_fire_shot()
		return
	$SwingSound.pitch_scale = 1.0
	if not is_on_floor() and Input.is_action_pressed("ui_down"):
		_pogo()
		return
	_cooldown = ATTACK_COOLDOWN
	_attack_timer = ATTACK_TIME
	pivot.scale.x = facing
	$SwingSound.play()

	hitbox.set_deferred("monitoring", true)
	slash.visible = true
	slash.frame = 0
	slash.play("slash")

	if _swing_tween:
		_swing_tween.kill()
	sword.z_index = 0  # in front while swinging
	sword.rotation_degrees = SWORD_REST_DEG - 360.0
	sword.position = SWORD_REST_POS
	_swing_tween = create_tween()
	# draw: hip -> raised behind the head
	_swing_tween.set_parallel(true)
	_swing_tween.tween_property(sword, "position", SWORD_HAND_POS, 0.05)
	_swing_tween.tween_property(sword, "scale", Vector2.ONE, 0.05)
	_swing_tween.tween_property(sword, "rotation_degrees", -80.0, 0.05)
	_swing_tween.chain().tween_property(sword, "rotation_degrees", 110.0, 0.13) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_swing_tween.chain().tween_callback(func():
		hitbox.set_deferred("monitoring", false)
		slash.visible = false)
	# sheathe again
	_swing_tween.chain().tween_callback(func(): sword.z_index = -2)
	_swing_tween.chain().tween_property(sword, "position", SWORD_REST_POS, 0.12)
	_swing_tween.parallel().tween_property(sword, "rotation_degrees", SWORD_REST_DEG, 0.12)
	_swing_tween.parallel().tween_property(sword, "scale", SWORD_REST_SCALE, 0.12)


## Down + attack in the air: sword points down, bounce off enemies.
func _pogo() -> void:
	_cooldown = ATTACK_COOLDOWN
	_pogo_t = 0.28
	$SwingSound.play()
	if _swing_tween:
		_swing_tween.kill()
	hitbox.set_deferred("monitoring", false)
	slash.visible = false
	pogo_box.set_deferred("monitoring", true)
	sword.z_index = 0
	sword.position = Vector2(0, -9)
	sword.rotation_degrees = 180.0
	sword.scale = Vector2.ONE


func _end_pogo() -> void:
	_pogo_t = 0.0
	pogo_box.set_deferred("monitoring", false)
	sword.z_index = -2
	sword.position = SWORD_REST_POS
	sword.rotation_degrees = SWORD_REST_DEG
	sword.scale = SWORD_REST_SCALE


func _on_pogo_area_entered(area: Area2D) -> void:
	if _strike(area):
		velocity.y = POGO_BOUNCE
		_air_jumps = 1
		_pogo_grace = 0.3
		Fx.burst(global_position + Vector2(0, 4), Color(1, 1, 1), 6, 50.0)
		_end_pogo()


func heal(amount := 1) -> void:
	hp = mini(hp + amount, max_hp)


func unlock_double_jump() -> void:
	has_double_jump = true
	GameState.has_double_jump = true


func _on_hitbox_area_entered(area: Area2D) -> void:
	_strike(area)


## Damages whatever owns the hit Area2D. Returns true if it was a valid target.
func _strike(area: Area2D) -> bool:
	if area.has_method("hit"):
		area.hit(GameState.damage(), global_position)
		return true
	var target := area.get_parent()
	if target and target.has_method("die"):
		target.die()
		return true
	return false


## Called by enemies. Knocks the player back and removes one heart.
func hurt(from_position: Vector2) -> void:
	if dead or _invuln > 0.0 or _pogo_grace > 0.0 or _pogo_t > 0.0:
		return
	hp -= 1
	if hp <= 0:
		die()
		return
	$HurtSound.play()
	_invuln = 1.2 + GameState.extra_invuln()
	_knock = 0.25
	var away := signf(global_position.x - from_position.x)
	if away == 0.0:
		away = -float(facing)
	velocity = Vector2(away * 150.0, -190.0)


func _warp_in() -> void:
	WarpFx.play_in(self)


func _record_trail(delta: float) -> void:
	_trail_t += delta
	if _trail_t < 0.2 or not is_on_floor() or _invuln > 1.0:
		return
	_trail_t = 0.0
	_trail.append([Time.get_ticks_msec(), global_position])
	if _trail.size() > 12:
		_trail.pop_front()


## Last grounded spot from before the fall (about a second back), else the checkpoint.
func _safe_spot() -> Vector2:
	var now := Time.get_ticks_msec()
	for i in range(_trail.size() - 1, -1, -1):
		if now - int(_trail[i][0]) >= 900:
			return _trail[i][1]
	return respawn_position


## Instakill hazards (pits) cost one heart and put you back where you were; the checkpoint is only
## for when the last heart is gone.
func die() -> void:
	if dead:
		return
	if hp > 1:
		hp -= 1
		_end_pogo()
		global_position = _safe_spot() + Vector2(0, -2)
		velocity = Vector2.ZERO
		_invuln = 2.0 + GameState.extra_invuln()
		_knock = 0.0
		$HurtSound.play()
		var cam := get_node_or_null("Camera2D") as Camera2D
		if cam:
			cam.reset_smoothing()
		Fx.burst(global_position + Vector2(0, -12), Color(0.8, 0.95, 1.0), 14, 80.0)
		return
	dead = true
	_end_pogo()
	hp = 0
	velocity = Vector2.ZERO
	hitbox.set_deferred("monitoring", false)
	pogo_box.set_deferred("monitoring", false)
	slash.visible = false
	$HurtSound.play()
	animated_sprite.modulate.a = 1.0

	if global_position.y > 100.0:
		animated_sprite.hide()
		sword.hide()
		Fx.burst(global_position, Color(0.8, 0.95, 1.0), 18, 90.0)
	else:
		animated_sprite.play("death")

	await get_tree().create_timer(1.1).timeout
	_respawn()


func _respawn() -> void:
	global_position = respawn_position
	velocity = Vector2.ZERO
	hp = max_hp   # out of hearts: back at the checkpoint with a fresh set
	dead = false
	_invuln = 2.5 + GameState.extra_invuln()
	_knock = 0.0
	animated_sprite.show()
	_apply_weapon_visuals()
	var cam := get_node_or_null("Camera2D") as Camera2D
	if cam:
		cam.reset_smoothing()
