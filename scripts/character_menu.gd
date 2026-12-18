class_name CharacterMenu
extends CanvasLayer
## Character screen: STATS (spend points) and SHOP (buy gear with coins). Built in code; works with
## keyboard focus, mouse and touch. Open with CharacterMenu.open(parent). Esc/Close removes it.

const FONT := preload("res://assets/fonts/PixelOperator8-Bold.ttf")
signal closed

var _tab := "stats"
var _body: VBoxContainer
var _head: Label
var _first: Button


static func open(parent: Node) -> CharacterMenu:
	var m := CharacterMenu.new()
	parent.add_child(m)
	return m


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.04, 0.1, 0.92)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 40
	root.offset_right = -40
	root.offset_top = 20
	root.offset_bottom = -20
	root.add_theme_constant_override("separation", 10)
	add_child(root)
	_head = _label(18)
	_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_head)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 12)
	root.add_child(tabs)
	for t in [["stats", "STATS"], ["shop", "SHOP"]]:
		var b := _btn(t[1], 18, Vector2(170, 44), Color(0.16, 0.35, 0.75))
		b.pressed.connect(func(): _tab = t[0]; _rebuild())
		tabs.add_child(b)
	var close := _btn("CLOSE", 18, Vector2(170, 44), Color(0.6, 0.2, 0.25))
	close.pressed.connect(_close)
	tabs.add_child(close)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 8)
	scroll.add_child(_body)
	GameState.progress_changed.connect(_rebuild)
	_rebuild()


func _input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	closed.emit()
	queue_free()


func _rebuild() -> void:
	_head.text = "LV %d   XP %d/%d   COINS %d   POINTS %d\nHEARTS %d   SWORD %d   ARROW %d   MAGIC %d   SPEED %d%%" % [
		GameState.level, GameState.xp, GameState.xp_needed(), GameState.wallet, GameState.stat_points,
		GameState.max_hp(), GameState.damage("sword"), GameState.damage("bow"), GameState.damage("staff"),
		int(GameState.speed_mult() * 100.0)]
	for c in _body.get_children():
		c.queue_free()
	_first = null
	if _tab == "stats":
		for st in GameState.STAT_NAMES:
			var row := _row("%s  %d" % [GameState.STAT_NAMES[st], GameState.stats[st]], GameState.STAT_DESC[st])
			var b := _btn("+", 22, Vector2(64, 44), Color(0.2, 0.6, 0.3))
			b.disabled = GameState.stat_points <= 0
			b.pressed.connect(func(): GameState.spend_stat(st))
			row.add_child(b)
			_track(b)
	else:
		for slot in ["sword", "bow", "staff", "armor", "helm", "boots"]:
			var eq := GameState.equipped(slot)
			var nxt := GameState.next_item(slot)
			var have: String = eq.get("name", "none") if slot != "sword" or not eq.is_empty() else "RUSTY SWORD"
			var row := _row("%s: %s" % [slot.to_upper(), have], "" if nxt.is_empty() else "NEXT: %s (%s)" % [nxt["name"], nxt["desc"]])
			if nxt.is_empty():
				var l := _label(14)
				l.text = "MAX"
				row.add_child(l)
			else:
				var b := _btn("BUY %d" % int(nxt["cost"]), 16, Vector2(150, 44), Color(0.75, 0.55, 0.1))
				b.disabled = GameState.wallet < int(nxt["cost"])
				b.pressed.connect(func(): GameState.buy(nxt))
				row.add_child(b)
				_track(b)
	if _first:
		_first.call_deferred("grab_focus")


func _track(b: Button) -> void:
	if _first == null and not b.disabled:
		_first = b


func _row(title: String, sub: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var t := _label(18)
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(t)
	var s := _label(12)
	s.text = sub
	s.modulate = Color(0.8, 0.85, 1.0)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(s)
	row.add_child(v)
	_body.add_child(row)
	return row


func _label(size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.1, 0.17))
	l.add_theme_constant_override("outline_size", 6)
	return l


func _btn(text: String, size: int, min_size: Vector2, col: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", size)
	for n in ["normal", "hover", "focus", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = col if n != "disabled" else Color(0.25, 0.27, 0.35)
		if n in ["hover", "focus"]:
			sb.bg_color = col.lightened(0.2)
			sb.border_color = Color(1, 0.85, 0.3)
		else:
			sb.border_color = Color(0.1, 0.1, 0.17)
		sb.set_border_width_all(4)
		sb.set_corner_radius_all(6)
		b.add_theme_stylebox_override(n, sb)
	b.add_theme_color_override("font_disabled_color", Color(0.6, 0.6, 0.7))
	return b
