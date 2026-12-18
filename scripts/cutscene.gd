extends Control
## Story cutscene player. Reads Dialogue.cutscenes[GameState.pending_cutscene]:
## {"next":"level:1"|"menu"|"cutscene:id", "pages":[{bg, text, actors:[{id,x,y,scale,flip}], music_db}]}
## Space/X/click: finish text, then next page. Esc: skip everything.

const FONT := preload("res://assets/fonts/PixelOperator8-Bold.ttf")
const ACTOR_DIR := "res://assets/sprites/cutscene/%s.png"

var _pages: Array = []
var _next := "menu"
var _i := 0
var _bg: ColorRect
var _stage: Control
var _text: Typewriter
var _hint: Label
var _tweens: Array[Tween] = []
var _done := false
var _opened_at := 0


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color.BLACK)
	var id := GameState.pending_cutscene
	var cs: Dictionary = Dialogue.cutscenes.get(id, {})
	_pages = cs.get("pages", [])
	_next = str(cs.get("next", "menu"))
	if id == "ending" and _next == "menu":
		_next = "cutscene:credits"   # ending always rolls into the credits
	if _pages.is_empty():
		push_warning("Cutscene: '%s' missing or empty in story.json" % id)
		_finish()
		return
	_build()
	_opened_at = Engine.get_process_frames()
	_show_page()


func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg = ColorRect.new()
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)
	_stage = Control.new()
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)

	_text = Typewriter.new()
	_text.chars_per_sec = 38.0
	_text.anchor_left = 0.0
	_text.anchor_right = 1.0
	_text.anchor_top = 1.0
	_text.anchor_bottom = 1.0
	_text.offset_left = 120
	_text.offset_right = -120
	_text.offset_top = -220
	_text.offset_bottom = -60
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label_style(_text, 24)
	_text.add_theme_constant_override("line_spacing", 14)
	add_child(_text)

	_hint = Label.new()
	_hint.text = "SPACE  NEXT      ESC  SKIP"
	_hint.anchor_left = 1.0
	_hint.anchor_right = 1.0
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_left = -360
	_hint.offset_right = -16
	_hint.offset_top = -32
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label_style(_hint, 12)
	_hint.modulate.a = 0.6
	add_child(_hint)


func _label_style(l: Label, size: int) -> void:
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.1))
	l.add_theme_constant_override("outline_size", 8)


func _show_page() -> void:
	var page: Dictionary = _pages[_i]
	for t in _tweens:
		t.kill()
	_tweens.clear()
	for c in _stage.get_children():
		c.queue_free()
	var col := Color.from_string(str(page.get("bg", "#000000")), Color.BLACK)
	var bt := create_tween()
	bt.tween_property(_bg, "color", col, 0.5)
	_tweens.append(bt)
	if page.has("music_db"):
		var m := get_node_or_null("/root/Music")
		if m and m.has_method("set_mood"):
			m.set_mood(1.0, float(page["music_db"]))
	var actors: Array = page.get("actors", [])
	for k in actors.size():
		_add_actor(actors[k], k)
	_text.start(str(page.get("text", "")))


func _add_actor(a: Dictionary, order: int) -> void:
	var id := str(a.get("id", ""))
	var path := ACTOR_DIR % id
	var view := get_viewport_rect().size
	var sc := float(a.get("scale", 4))
	var node: Control
	var size := Vector2(32, 32)
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path)
		var h := tex.get_height()
		var frames := 1
		if tex.get_width() > h and tex.get_width() % h == 0:
			frames = tex.get_width() / h   # horizontal strip of square frames
		size = Vector2(h, h) if frames > 1 else tex.get_size()
		var sprite := TextureRect.new()
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.texture = tex
		sprite.stretch_mode = TextureRect.STRETCH_KEEP
		node = Control.new()
		node.clip_contents = frames > 1
		node.add_child(sprite)
		if frames > 1:
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(0, 0, h, h)
			sprite.texture = at
			sprite.size = size
			var tw := create_tween().set_loops()
			for f in frames:
				tw.tween_callback(func(): at.region = Rect2(f * h, 0, h, h))
				tw.tween_interval(0.18)
			_tweens.append(tw)
	else:
		var r := ColorRect.new()
		r.color = Color.from_hsv(float(id.hash() % 360) / 360.0, 0.45, 0.85)
		r.size = size
		node = Control.new()
		node.add_child(r)
		var l := Label.new()
		l.text = id.to_upper()
		_label_style(l, 6)
		r.add_child(l)
	node.size = size
	node.pivot_offset = size / 2.0
	node.scale = Vector2(sc * (-1.0 if a.get("flip", false) else 1.0), sc)
	var target := Vector2(view.x * float(a.get("x", 0.5)), view.y * float(a.get("y", 0.5))) - size / 2.0
	node.position = target + Vector2(0, 40)
	node.modulate.a = 0.0
	_stage.add_child(node)
	var t := create_tween()
	t.tween_interval(0.15 * order)
	t.set_parallel(true)
	t.tween_property(node, "modulate:a", 1.0, 0.6)
	t.tween_property(node, "position", target, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.chain().tween_callback(func(): _bob(node, target.y, order))
	_tweens.append(t)


func _bob(node: Control, y: float, order: int) -> void:
	if not is_instance_valid(node):
		return
	var t := create_tween().set_loops()
	t.tween_property(node, "position:y", y - 4.0, 1.1 + 0.15 * order).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(node, "position:y", y + 2.0, 1.1 + 0.15 * order).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tweens.append(t)


func _input(e: InputEvent) -> void:
	if _done or _pages.is_empty() or Engine.get_process_frames() == _opened_at:
		return
	if e.is_action_pressed("ui_cancel"):
		_finish()
	elif (e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_SPACE, KEY_X, KEY_ENTER, KEY_KP_ENTER]) \
			or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		_advance()
	else:
		return
	get_viewport().set_input_as_handled()


func _advance() -> void:
	if not _text.is_done():
		_text.finish()
		return
	_i += 1
	if _i >= _pages.size():
		_finish()
	else:
		_show_page()


func _finish() -> void:
	if _done:
		return
	_done = true
	var m := get_node_or_null("/root/Music")
	if m and m.has_method("set_mood"):
		var g := GameState.grief()
		m.set_mood(g.y, 0.0)
	GameState.goto(_next)
