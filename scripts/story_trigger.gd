class_name StoryTrigger
extends Area2D
## Touch to play dialogue `key` once per run. Optional NPC sprite and a bobbing "!" bubble.

const NPC_PATH := "res://assets/sprites/npcs/%s.png"
const KNIGHT := "res://assets/sprites/knight.png"
const FONT := preload("res://assets/fonts/PixelOperator8-Bold.ttf")

@export var key := ""
## NPC id -> res://assets/sprites/npcs/<npc>.png (4 idle frames, 32x32). Empty = invisible trigger.
@export var npc := ""
## Flag set (via GameState.set_flag) after the dialogue ends.
@export var after_event := ""
@export var show_bubble := true

var _bubble: Label
var _busy := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)
	if GameState.has_seen(key):
		return
	if npc != "":
		_add_npc()
	if show_bubble:
		_add_bubble()


func _add_npc() -> void:
	var path := NPC_PATH % npc
	var tex: Texture2D
	var tint := Color.WHITE
	if ResourceLoader.exists(path):
		tex = load(path)
	else:
		tex = load(KNIGHT)
		tint = Color.from_hsv(float(npc.hash() % 360) / 360.0, 0.5, 1.0)
	var frames := SpriteFrames.new()
	frames.add_animation("idle")
	frames.set_animation_speed("idle", 5.0)
	for i in 4:
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(i * 32, 0, 32, 32)
		frames.add_frame("idle", at)
	var s := AnimatedSprite2D.new()
	s.sprite_frames = frames
	s.modulate = tint
	s.position = Vector2(0, -16)
	s.z_index = 4
	add_child(s)
	s.play("idle")


func _add_bubble() -> void:
	_bubble = Label.new()
	_bubble.text = "!"
	_bubble.add_theme_font_override("font", FONT)
	_bubble.add_theme_font_size_override("font_size", 16)
	_bubble.add_theme_color_override("font_color", Color(1, 0.9, 0.3))
	_bubble.add_theme_color_override("font_outline_color", Color(0.1, 0.1, 0.17))
	_bubble.add_theme_constant_override("outline_size", 6)
	_bubble.position = Vector2(-4, -52 if npc != "" else -44)
	_bubble.z_index = 10
	_bubble.scale = Vector2(0.5, 0.5)
	add_child(_bubble)
	var y := _bubble.position.y
	var t := create_tween().set_loops()
	t.tween_property(_bubble, "position:y", y - 4.0, 0.5).set_trans(Tween.TRANS_SINE)
	t.tween_property(_bubble, "position:y", y, 0.5).set_trans(Tween.TRANS_SINE)


func _on_body_entered(body: Node2D) -> void:
	if _busy or not body.is_in_group("player") or GameState.has_seen(key):
		return
	_busy = true
	if _bubble:
		_bubble.queue_free()
		_bubble = null
	Dialogue.say_once(key, _after)


func _after() -> void:
	if after_event != "":
		GameState.set_flag(after_event)
		Dialogue.event.emit(after_event)
	_busy = false
