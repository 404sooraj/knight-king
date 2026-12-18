extends CanvasLayer
## On-screen controls for touch devices. Multi-touch aware: each finger drives one button and
## presses the same input actions the keyboard uses, so no gameplay code needs to know about touch.
## Shown only when a touchscreen is available (or env KK_TOUCH=1 for desktop testing).

const FONT := preload("res://assets/fonts/PixelOperator8-Bold.ttf")

# name -> {action, label, pos (px), r (radius)}
var _buttons := {}
var _fingers := {}   # finger index -> button name
var _down := {}      # button name -> pressed
var _canvas: Control
var _menu_box: VBoxContainer
var _hud: Node


static func wanted() -> bool:
	return DisplayServer.is_touchscreen_available() or OS.get_environment("KK_TOUCH") == "1"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 5
	if not wanted():
		queue_free()
		return
	_hud = get_parent()

	_canvas = Control.new()
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_buttons)
	add_child(_canvas)

	_menu_box = VBoxContainer.new()
	_menu_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_menu_box.add_theme_constant_override("separation", 14)
	_menu_box.visible = false
	add_child(_menu_box)

	_canvas.resized.connect(_layout)
	_layout()


func _layout() -> void:
	var s := _canvas.size
	if s.x < 10.0:
		s = get_viewport().get_visible_rect().size
	var r := clampf(s.y * 0.11, 44.0, 90.0)
	var m := r * 0.7
	var by := s.y - m - r
	_buttons = {
		"left": {"action": "ui_left", "label": "<", "pos": Vector2(m + r, by), "r": r},
		"right": {"action": "ui_right", "label": ">", "pos": Vector2(m + r * 3.4, by), "r": r},
		"jump": {"action": "ui_accept", "label": "JUMP", "pos": Vector2(s.x - m - r * 1.3, s.y - m - r * 1.3), "r": r * 1.3},
		"attack": {"action": "attack", "label": "HIT", "pos": Vector2(s.x - m - r * 4.0, s.y - m - r), "r": r},
		"down": {"action": "ui_down", "label": "v", "pos": Vector2(s.x - m - r * 3.7, s.y - m - r * 3.0), "r": r * 0.7},
		"pause": {"action": "ui_cancel", "label": "II", "pos": Vector2(s.x - 56.0, 56.0), "r": 30.0},
	}
	_canvas.queue_redraw()


func _process(_delta: float) -> void:
	var paused := get_tree().paused
	var won: bool = _hud != null and _hud.get("won") == true
	var talking: bool = Dialogue.active
	# gameplay buttons hide during dialogue / pause / win screens
	var show_pad := not talking and not paused and not won
	if _canvas.visible != show_pad:
		_canvas.visible = show_pad
		if not show_pad:
			_release_all()
	var want_menu := (paused or won) and not talking
	if want_menu and not _menu_box.visible:
		_build_menu(won)
	_menu_box.visible = want_menu
	if not want_menu and _menu_box.get_child_count() > 0:
		for c in _menu_box.get_children():
			c.queue_free()


func _build_menu(won: bool) -> void:
	for c in _menu_box.get_children():
		c.queue_free()
	var items: Array = []
	if won:
		items = [["NEXT LEVEL", func(): GameState.next_level()], ["MAIN MENU", func(): GameState.go_menu()]]
	else:
		items = [
			["RESUME", func(): _tap_action("ui_cancel")],
			["RESTART LEVEL", func(): GameState.restart_level()],
			["MAIN MENU", func(): GameState.go_menu()],
		]
	for it in items:
		var b := Button.new()
		b.text = it[0]
		b.custom_minimum_size = Vector2(320, 64)
		b.add_theme_font_override("font", FONT)
		b.add_theme_font_size_override("font_size", 22)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.16, 0.35, 0.75)
		sb.border_color = Color(0.1, 0.1, 0.17)
		sb.set_border_width_all(4)
		sb.set_corner_radius_all(6)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("pressed", sb)
		b.add_theme_stylebox_override("hover", sb)
		b.pressed.connect(it[1])
		_menu_box.add_child(b)
	_menu_box.position.y += 90.0


func _tap_action(a: String) -> void:
	Input.action_press(a)
	await get_tree().process_frame
	Input.action_release(a)


func _hit(p: Vector2) -> String:
	var best := ""
	var best_d := 1e9
	for n in _buttons:
		var b: Dictionary = _buttons[n]
		var d: float = p.distance_to(b["pos"])
		if d <= b["r"] * 1.25 and d < best_d:  # generous hit area
			best = n
			best_d = d
	return best


func _input(e: InputEvent) -> void:
	if not _canvas.visible:
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			_set_finger(e.index, _hit(e.position))
		else:
			_set_finger(e.index, "")
	elif e is InputEventScreenDrag:
		_set_finger(e.index, _hit(e.position))


func _set_finger(idx: int, btn: String) -> void:
	var old: String = _fingers.get(idx, "")
	if old == btn:
		return
	if old != "":
		_fingers.erase(idx)
		_refresh(old)
	if btn != "":
		_fingers[idx] = btn
		_refresh(btn)


func _refresh(btn: String) -> void:
	var pressed := _fingers.values().has(btn)
	if _down.get(btn, false) == pressed:
		return
	_down[btn] = pressed
	var action: String = _buttons[btn]["action"]
	if pressed:
		Input.action_press(action)
	else:
		Input.action_release(action)
	_canvas.queue_redraw()


func _release_all() -> void:
	for n in _down.keys():
		if _down[n]:
			Input.action_release(_buttons[n]["action"])
	_down.clear()
	_fingers.clear()
	_canvas.queue_redraw()


func _draw_buttons() -> void:
	for n in _buttons:
		var b: Dictionary = _buttons[n]
		var on: bool = _down.get(n, false)
		var c := Color(1, 1, 1, 0.55 if on else 0.22)
		_canvas.draw_circle(b["pos"], b["r"], Color(0.05, 0.08, 0.2, 0.35 if not on else 0.55))
		_canvas.draw_arc(b["pos"], b["r"], 0.0, TAU, 40, c, 4.0)
		var fs := int(b["r"] * (0.5 if b["label"].length() > 1 else 0.9))
		var size := FONT.get_string_size(b["label"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		_canvas.draw_string(FONT, b["pos"] + Vector2(-size.x / 2.0, size.y * 0.3), b["label"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.9 if on else 0.6))
