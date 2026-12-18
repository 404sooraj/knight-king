extends CanvasLayer
## Bottom dialogue panel: portrait, speaker name, typewriter text, blinking advance arrow.
## Driven by Dialogue.run(). Space / X / Enter / click advance (finish typing first); Esc skips all.

const FONT := preload("res://assets/fonts/PixelOperator8-Bold.ttf")
const DEFAULT_COLOR := Color(1, 1, 1)

signal _closed

var _lines: Array = []
var _speakers := {}
var _on_event: Callable
var _i := 0
var _open := false
var _opened_at := 0
var _portrait: TextureRect
var _name: Label
var _text: Typewriter
var _arrow: Polygon2D
var _panel: PanelContainer
var _portraits := {}


func _ready() -> void:
	var anchor := Control.new()
	anchor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(anchor)

	_panel = PanelContainer.new()
	_panel.anchor_left = 0.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = 48
	_panel.offset_right = -48
	_panel.offset_top = -216
	_panel.offset_bottom = -24
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.08, 0.17, 0.94)
	sb.border_color = Color(0.95, 0.85, 0.4)
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(16)
	_panel.add_theme_stylebox_override("panel", sb)
	anchor.add_child(_panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	_panel.add_child(row)

	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(144, 144)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.add_child(_portrait)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 10)
	row.add_child(col)

	_name = Label.new()
	_style_label(_name, 20)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	col.add_child(_name)

	_text = Typewriter.new()
	_style_label(_text, 20)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.add_theme_constant_override("line_spacing", 10)
	_text.revealed.connect(func(): _arrow.visible = true)
	col.add_child(_text)

	_arrow = Polygon2D.new()
	_arrow.polygon = PackedVector2Array([Vector2(0, 0), Vector2(18, 0), Vector2(9, 12)])
	_arrow.color = Color(1, 0.9, 0.4)
	_arrow.visible = false
	_panel.add_child(_arrow)


func _style_label(l: Label, size: int) -> void:
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.1, 0.17))
	l.add_theme_constant_override("outline_size", 6)


## Shows `lines`, calls on_event(name) for each line carrying "event". Awaitable.
func run(lines: Array, speakers: Dictionary, on_event: Callable) -> void:
	_lines = lines
	_speakers = speakers
	_on_event = on_event
	_i = 0
	_open = true
	_opened_at = Engine.get_process_frames()
	visible = true
	_show_line()
	await _closed
	visible = false


func _show_line() -> void:
	var line: Dictionary = _lines[_i] if typeof(_lines[_i]) == TYPE_DICTIONARY else {"text": str(_lines[_i])}
	var who := str(line.get("who", "narrator"))
	var sp: Dictionary = _speakers.get(who, {})
	if sp.is_empty() and who != "narrator":
		push_warning("Dialogue: unknown speaker '%s'" % who)
	var col := Color.from_string(str(sp.get("color", "#ffffff")), DEFAULT_COLOR)
	_name.text = str(sp.get("name", who.to_upper() if who != "narrator" else ""))
	_name.add_theme_color_override("font_color", col)
	_name.visible = _name.text != ""
	var tex := _get_portrait(str(sp.get("portrait", "")))
	_portrait.texture = tex
	_portrait.visible = tex != null
	_arrow.visible = false
	_text.add_theme_color_override("font_color", Color(0.75, 0.82, 1.0) if who == "narrator" else Color.WHITE)
	_text.start(str(line.get("text", "")))
	if line.has("event"):
		_on_event.call(str(line["event"]))
	_fit_arrow()


func _fit_arrow() -> void:
	_arrow.position = Vector2(_panel.size.x - 40.0, _panel.size.y - 30.0)


func _get_portrait(path: String) -> Texture2D:
	if path == "":
		return null
	if _portraits.has(path):
		return _portraits[path]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path)
	_portraits[path] = tex
	return tex


func _process(_delta: float) -> void:
	if _open and not _text.is_done():
		return
	if _open:
		_arrow.modulate.a = 0.4 + 0.6 * absf(sin(Time.get_ticks_msec() / 260.0))
		_arrow.position.y = _panel.size.y - 30.0 + 3.0 * sin(Time.get_ticks_msec() / 180.0)


func _input(e: InputEvent) -> void:
	if not _open or Engine.get_process_frames() == _opened_at:
		return
	if e.is_action_pressed("ui_cancel"):
		_skip_all()
	elif _is_advance(e):
		_advance()
	else:
		return
	get_viewport().set_input_as_handled()


func _is_advance(e: InputEvent) -> bool:
	if e is InputEventKey and e.pressed and not e.echo:
		return e.keycode in [KEY_SPACE, KEY_X, KEY_ENTER, KEY_KP_ENTER, KEY_Z, KEY_J]
	return e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT


func _advance() -> void:
	if not _text.is_done():
		_text.finish()
		return
	_i += 1
	if _i >= _lines.size():
		_close()
	else:
		_show_line()


func _skip_all() -> void:
	# still fire events on the lines we skip
	for j in range(_i + 1, _lines.size()):
		if typeof(_lines[j]) == TYPE_DICTIONARY and _lines[j].has("event"):
			_on_event.call(str(_lines[j]["event"]))
	_close()


func _close() -> void:
	_open = false
	_closed.emit()
