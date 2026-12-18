class_name Typewriter
extends Label
## Label that reveals its text character by character. Shared by dialogue box and cutscenes.

signal revealed

@export var chars_per_sec := 45.0

var _t := 0.0
var _total := 0


func _init() -> void:
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)


func start(msg: String) -> void:
	text = msg
	visible_characters = 0
	_total = msg.length()
	_t = 0.0
	set_process(_total > 0)
	if _total == 0:
		revealed.emit()


func is_done() -> bool:
	return visible_characters < 0 or visible_characters >= _total


func finish() -> void:
	if is_done():
		return
	visible_characters = -1
	set_process(false)
	revealed.emit()


func _process(delta: float) -> void:
	_t += delta * chars_per_sec
	var n := int(_t)
	if n >= _total:
		finish()
	elif n != visible_characters:
		visible_characters = n
