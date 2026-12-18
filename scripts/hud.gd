extends CanvasLayer
## Hearts, coins, toasts, boss bar, pause menu and level-complete screen. Built in code.

const FONT := preload("res://assets/fonts/PixelOperator8-Bold.ttf")
const HEART := preload("res://assets/sprites/heart.png")
const COIN := preload("res://assets/sprites/coin.png")

var coins := 0
var total_coins := 0
var won := false

var _hearts: Array[TextureRect] = []
var _hearts_box: HBoxContainer
var _lv_label: Label
var _coin_label: Label
var _toast: Label
var _toast_tween: Tween
var _overlay: ColorRect
var _overlay_label: Label
var _ability: Label
var _hint: Label
var _level_label: Label
var _boss_bar: Control
var _boss_fill: ColorRect
var _player: Node
var _last_hp := -1
var _win_time := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("hud")
	total_coins = get_tree().get_nodes_in_group("coin").size()

	var box := HBoxContainer.new()
	box.position = Vector2(16, 14)
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	_hearts_box = box
	for i in 3:
		_add_heart()

	var icon := TextureRect.new()
	var atlas := AtlasTexture.new()
	atlas.atlas = COIN
	atlas.region = Rect2(0, 0, 16, 16)
	icon.texture = atlas
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.position = Vector2(16, 58)
	icon.scale = Vector2(2.5, 2.5)
	add_child(icon)

	_coin_label = _make_label(22)
	_coin_label.position = Vector2(62, 62)
	add_child(_coin_label)

	_ability = _make_label(14)
	_ability.position = Vector2(16, 100)
	add_child(_ability)

	_level_label = _make_label(16)
	_level_label.text = "LEVEL %d" % GameState.current_level
	_level_label.anchor_left = 1.0
	_level_label.anchor_right = 1.0
	_level_label.offset_left = -220
	_level_label.offset_right = -16
	_level_label.offset_top = 18
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_level_label)

	_lv_label = _make_label(12)
	_lv_label.anchor_left = 1.0
	_lv_label.anchor_right = 1.0
	_lv_label.offset_left = -360
	_lv_label.offset_right = -16
	_lv_label.offset_top = 48
	_lv_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_lv_label)
	GameState.progress_changed.connect(_refresh_lv)
	_refresh_lv()

	_toast = _make_label(26)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE)
	_toast.anchor_left = 0.0
	_toast.anchor_right = 1.0
	_toast.offset_left = 0
	_toast.offset_right = 0
	_toast.offset_top = 90
	_toast.modulate.a = 0.0
	add_child(_toast)

	_hint = _make_label(14)
	_hint.text = "ARROWS/AD MOVE   SPACE JUMP   X ATTACK   DOWN+X IN AIR = POGO   ESC PAUSE"
	_hint.anchor_left = 0.0
	_hint.anchor_right = 1.0
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_top = -40
	add_child(_hint)
	var ht := create_tween()
	ht.tween_interval(8.0)
	ht.tween_property(_hint, "modulate:a", 0.0, 1.0)

	# boss bar
	_boss_bar = Control.new()
	_boss_bar.visible = false
	_boss_bar.anchor_left = 0.5
	_boss_bar.anchor_right = 0.5
	_boss_bar.offset_left = -200
	_boss_bar.offset_right = 200
	_boss_bar.offset_top = 150
	_boss_bar.offset_bottom = 170
	add_child(_boss_bar)
	var back := ColorRect.new()
	back.color = Color(0.1, 0.1, 0.17)
	back.size = Vector2(400, 20)
	_boss_bar.add_child(back)
	_boss_fill = ColorRect.new()
	_boss_fill.color = Color(0.85, 0.2, 0.3)
	_boss_fill.position = Vector2(3, 3)
	_boss_fill.size = Vector2(394, 14)
	_boss_bar.add_child(_boss_fill)
	var boss_name := _make_label(14)
	boss_name.text = "SLIME KING"
	boss_name.position = Vector2(0, -22)
	boss_name.size = Vector2(400, 20)
	_boss_bar.add_child(boss_name)

	# overlay for pause / win
	_overlay = ColorRect.new()
	_overlay.color = Color(0.05, 0.05, 0.12, 0.7)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.visible = false
	add_child(_overlay)
	_overlay_label = _make_label(28)
	_overlay_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_overlay.add_child(_overlay_label)

	_refresh_coins()
	var touch := preload("res://scripts/touch_controls.gd")
	if touch.wanted():
		_hint.visible = false
		_level_label.offset_right = -96
		_lv_label.offset_right = -96
		add_child(touch.new())
	_add_memorials()
	GameState.flag_changed.connect(_on_flag)


func _on_flag(_f: String) -> void:
	for c in get_children():
		if c.is_in_group("memorial"):
			c.queue_free()
	_add_memorials()


## Lantern (Bram) and cap (Pip) icons appear once those characters have died.
func _add_memorials() -> void:
	var x := 16.0
	for pair in [["bram_dies", "lantern"], ["pip_dies", "cap"]]:
		var path := "res://assets/sprites/cutscene/%s.png" % pair[1]
		if not GameState.has_flag(pair[0]) or not ResourceLoader.exists(path):
			continue
		var icon := TextureRect.new()
		icon.texture = load(path)
		icon.custom_minimum_size = Vector2(32, 32)
		icon.size = Vector2(32, 32)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.position = Vector2(x, 124)
		icon.add_to_group("memorial")
		add_child(icon)
		x += 38.0




func _add_heart() -> void:
	var h := TextureRect.new()
	h.texture = HEART
	h.custom_minimum_size = Vector2(36, 36)
	h.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	h.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hearts_box.add_child(h)
	_hearts.append(h)


func _make_label(size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.1, 0.17))
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_constant_override("line_spacing", 12)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
	if _player and _player.max_hp != _hearts.size():
		while _hearts.size() < _player.max_hp:
			_add_heart()
		_last_hp = -1
	if _player and _player.hp != _last_hp:
		_last_hp = _player.hp
		for i in _hearts.size():
			_hearts[i].modulate = Color.WHITE if i < _last_hp else Color(0.15, 0.15, 0.2, 0.7)
	if _lv_label.text.find(GameState.WEAPON_NAMES[GameState.weapon]) < 0:
		_refresh_lv()
	if _player and _player.has_double_jump and _ability.text == "":
		_ability.text = "DOUBLE JUMP"

	var boss := get_tree().get_first_node_in_group("boss")
	if boss and is_instance_valid(boss) and not boss.dead:
		_boss_bar.visible = true
		_boss_fill.size.x = 394.0 * float(boss.hp) / float(boss.max_hp)
	else:
		_boss_bar.visible = false

	if won:
		_win_time += delta
		if _win_time > 0.8:
			if Input.is_action_just_pressed("ui_accept") or Input.is_action_just_pressed("ui_text_submit"):
				GameState.next_level()
			elif Input.is_action_just_pressed("ui_cancel"):
				GameState.go_menu()
		return

	if Dialogue.active:
		return
	if Input.is_action_just_pressed("ui_cancel"):
		_set_paused(not get_tree().paused)
	elif get_tree().paused:
		if Input.is_key_pressed(KEY_C) and not has_node("CharacterMenu"):
			_open_character()
		elif Input.is_key_pressed(KEY_R):
			GameState.restart_level()
		elif Input.is_key_pressed(KEY_M):
			GameState.go_menu()


func _set_paused(on: bool) -> void:
	get_tree().paused = on
	_overlay.visible = on
	_overlay_label.text = "PAUSED\n\nESC  RESUME\nC  CHARACTER / SHOP\nR  RESTART LEVEL\nM  MAIN MENU"


func _refresh_lv() -> void:
	var pts := "   +%d POINTS (PAUSE>C)" % GameState.stat_points if GameState.stat_points > 0 else ""
	_lv_label.text = "LV %d  XP %d/%d%s\n%s   WALLET %d" % [GameState.level, GameState.xp, GameState.xp_needed(), pts, GameState.WEAPON_NAMES[GameState.weapon], GameState.wallet]


func _open_character() -> void:
	var m := CharacterMenu.open(self)
	m.name = "CharacterMenu"


func add_coin() -> void:
	coins += 1
	GameState.add_coins(1)
	GameState.add_xp(1)
	Fx.sfx("res://assets/sounds/coin.wav", -6.0)
	_refresh_coins()


func _refresh_coins() -> void:
	_coin_label.text = "%d / %d" % [coins, total_coins]


func toast(text: String) -> void:
	_toast.text = text
	_toast.modulate.a = 1.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.6)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.6)


func show_win() -> void:
	if won:
		return
	won = true
	_win_time = -999.0   # hold input until the end dialogue is done
	Dialogue.say_once("L%d_end" % GameState.current_level, _show_win_overlay)


func _show_win_overlay() -> void:
	_win_time = 0.0
	if GameState.complete_level(coins, total_coins):
		return   # the ending cutscene took over
	_overlay.visible = true
	if GameState.current_level >= GameState.LEVEL_COUNT:
		_overlay_label.text = "YOU WIN!\nTHE SLIME KING IS DEFEATED\n\nCOINS THIS LEVEL  %d / %d\nTOTAL COINS  %d\n\nSPACE  MAIN MENU" % [coins, total_coins, GameState.total_best_coins()]
	else:
		_overlay_label.text = "LEVEL %d COMPLETE!\n\nCOINS  %d / %d\n\nSPACE  NEXT LEVEL\nESC  MAIN MENU" % [GameState.current_level, coins, total_coins]
