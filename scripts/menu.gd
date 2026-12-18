extends Node
## Main menu with level select. UI is built in code over a scrolling level backdrop.

const FONT := preload("res://assets/fonts/PixelOperator8-Bold.ttf")
const KNIGHT := preload("res://assets/sprites/knight.png")

var _ui: CanvasLayer
var _main: VBoxContainer
var _levels: VBoxContainer
var _controls: VBoxContainer
var _grid: GridContainer
var _tabs: HBoxContainer
var _act_title: Label
var _act := 0
var _dim: ColorRect
var _cam: Camera2D


func _ready() -> void:
	get_tree().paused = false
	RenderingServer.set_default_clear_color(GameState.SKY_DEFAULT)
	_build_backdrop()
	_build_ui()
	_show(_main)


func _build_backdrop() -> void:
	var level: Node = load(GameState.level_path(1)).instantiate()
	add_child(level)
	for n in ["Player", "Hud", "Killzone"]:
		var node := level.get_node_or_null(n)
		if node:
			node.queue_free()
	var cam := Camera2D.new()
	cam.zoom = Vector2(3, 3)
	cam.position = Vector2(180, -20)
	_cam = cam
	add_child(cam)
	cam.make_current()
	var t := create_tween().set_loops()
	t.tween_property(cam, "position:x", 1100.0, 40.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(cam, "position:x", 180.0, 40.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _process(_delta: float) -> void:
	# keep the bottom edge of the view on the bottom of the water (world ends at y=160)
	if _cam:
		var view_h := get_viewport().get_visible_rect().size.y / _cam.zoom.y
		_cam.position.y = 160.0 - view_h / 2.0


func _label(text: String, size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.1, 0.17))
	l.add_theme_constant_override("outline_size", 10)
	l.add_theme_constant_override("line_spacing", 10)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _style(color: Color, border := Color(0.1, 0.1, 0.17)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.border_color = border
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


func _button(text: String, size := 24, min_size := Vector2(360, 56)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color(1, 0.9, 0.4))
	b.add_theme_color_override("font_focus_color", Color(1, 0.9, 0.4))
	b.add_theme_color_override("font_disabled_color", Color(0.6, 0.6, 0.7))
	b.add_theme_stylebox_override("normal", _style(Color(0.16, 0.35, 0.75)))
	b.add_theme_stylebox_override("hover", _style(Color(0.22, 0.45, 0.9), Color(1, 0.85, 0.3)))
	b.add_theme_stylebox_override("focus", _style(Color(0.22, 0.45, 0.9), Color(1, 0.85, 0.3)))
	b.add_theme_stylebox_override("pressed", _style(Color(0.1, 0.25, 0.6)))
	b.add_theme_stylebox_override("disabled", _style(Color(0.25, 0.27, 0.35), Color(0.15, 0.15, 0.2)))
	b.focus_mode = Control.FOCUS_ALL
	return b


func _column() -> VBoxContainer:
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	v.visible = false
	_ui.add_child(v)
	return v


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	add_child(_ui)
	_dim = ColorRect.new()
	_dim.color = Color(0.05, 0.1, 0.25, 0.55)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_dim)

	# --- main ---
	_main = _column()
	var title := _label("KNIGHT KING", 84, Color(1, 0.85, 0.3))
	title.add_theme_constant_override("outline_size", 16)
	_main.add_child(title)
	_main.add_child(_label("A SLIME-SLAYING ADVENTURE", 20))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 24)
	_main.add_child(gap)

	var play_text := "PLAY" if GameState.unlocked == 1 and GameState.best_coins.is_empty() else "CONTINUE  LEVEL %d" % GameState.unlocked
	var play := _button(play_text)
	play.pressed.connect(func():
		if GameState.unlocked == 1 and GameState.best_coins.is_empty() and not GameState.has_seen("cutscene:intro"):
			GameState.mark_seen("cutscene:intro")
			GameState.start_cutscene("intro")
		else:
			GameState.start_level(GameState.unlocked))
	var sel := _button("LEVEL SELECT")
	sel.pressed.connect(func():
		_refresh_levels()
		_show(_levels))
	var chr := _button("CHARACTER / SHOP")
	chr.pressed.connect(func(): CharacterMenu.open(self))
	var ctl := _button("CONTROLS")
	ctl.pressed.connect(func(): _show(_controls))
	var quit := _button("QUIT")
	quit.pressed.connect(func(): get_tree().quit())
	for b in [play, sel, chr, ctl, quit]:
		_center(_main, b)

	# --- level select ---
	_levels = _column()
	_levels.add_child(_label("SELECT LEVEL", 44, Color(1, 0.85, 0.3)))
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 8)
	_center(_levels, _tabs)
	_act_title = _label("", 26, Color(1, 0.95, 0.7))
	_levels.add_child(_act_title)
	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 14)
	_center(_levels, _grid)
	var back := _button("BACK", 22, Vector2(240, 50))
	back.pressed.connect(func(): _show(_main))
	_center(_levels, back)
	var reset := _button("ERASE PROGRESS", 14, Vector2(240, 36))
	reset.pressed.connect(func():
		GameState.reset_progress()
		_refresh_levels())
	_center(_levels, reset)

	# --- controls ---
	_controls = _column()
	_controls.add_child(_label("CONTROLS", 44, Color(1, 0.85, 0.3)))
	_controls.add_child(_label("MOVE:  ARROWS  OR  A / D\nJUMP:  SPACE  OR  W  (HOLD = HIGHER)\nATTACK:  X  OR  J  OR  CLICK\nPOGO:  DOWN + ATTACK IN THE AIR\nPAUSE:  ESC\n\nCOLLECT COINS AND HEARTS\nTOUCH FLAGS TO SAVE YOUR SPOT\nREACH THE LAST FLAG TO WIN", 20))
	var back2 := _button("BACK", 22, Vector2(240, 50))
	back2.pressed.connect(func(): _show(_main))
	_center(_controls, back2)


func _center(parent: Control, child: Control) -> void:
	var c := CenterContainer.new()
	c.add_child(child)
	parent.add_child(c)


func _refresh_levels() -> void:
	for c in _grid.get_children():
		c.queue_free()
	for c in _tabs.get_children():
		c.queue_free()
	var acts: Array = GameState.ACTS
	_act = clampi(_act, 0, acts.size() - 1)
	for a in acts.size():
		var first := int(acts[a]["first"])
		var tb := _button("%d" % (a + 1), 20, Vector2(64, 44))
		tb.disabled = first > GameState.unlocked
		if a == _act:
			tb.add_theme_stylebox_override("normal", _style(Color(0.8, 0.55, 0.1), Color(1, 0.85, 0.3)))
		var idx := a
		tb.pressed.connect(func():
			_act = idx
			_refresh_levels())
		_tabs.add_child(tb)
	var act: Dictionary = acts[_act]
	_act_title.text = "ACT %d  %s" % [_act + 1, String(act["name"]).to_upper()]
	var focus: Button = null
	for i in range(int(act["first"]), int(act["last"]) + 1):
		var open := i <= GameState.unlocked
		var best := int(GameState.best_coins.get(str(i), 0))
		var boss := i == int(act["last"])
		var txt := "%d" % i if open else "%d\nLOCKED" % i
		if open and best > 0:
			txt = "%d\n%d C" % [i, best]
		if boss:
			txt += "\n[BOSS]" if open and best > 0 else ("\n[BOSS]" if open else "")
			txt = "(!) " + txt if open else txt
		var b := _button(txt, 22, Vector2(130, 100))
		b.disabled = not open
		if boss and open:
			b.add_theme_stylebox_override("normal", _style(Color(0.6, 0.15, 0.2), Color(1, 0.4, 0.3)))
		var n := i
		b.pressed.connect(func(): GameState.start_level(n))
		_grid.add_child(b)
		if open and (focus == null or i == GameState.unlocked):
			focus = b
	await get_tree().process_frame
	if focus and is_instance_valid(focus):
		focus.grab_focus()


func _show(which: Control) -> void:
	for c in [_main, _levels, _controls]:
		c.visible = c == which
	_dim.visible = which != _main
	var btn := _first_button(which)
	if btn:
		btn.grab_focus()


func _first_button(node: Node) -> Button:
	for c in node.get_children():
		if c is Button and not c.disabled:
			return c
		var f := _first_button(c)
		if f:
			return f
	return null


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not _main.visible:
		_show(_main)
