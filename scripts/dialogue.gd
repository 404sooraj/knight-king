extends Node
## Autoload. The one dialogue API: say(key), say_once(key), play(lines).
## Data: data/story.json -> {"speakers":{...}, "dialogues":{key:[{who,text,event?}]}, "cutscenes":{...}}.

signal finished(key: String)
signal event(name: String)

const BOX_SCENE := "res://assets/scenes/dialogue_box.tscn"
const INPUT_LOCK := 0.2

var story_path := "res://data/story.json"
var active := false
var speakers := {}
var dialogues := {}
var cutscenes := {}

var _box: Node
var _queue: Array = []   # [lines, key, done]
var _loaded := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	reload()


func reload() -> void:
	speakers = {}
	dialogues = {}
	cutscenes = {}
	_loaded = true
	if not FileAccess.file_exists(story_path):
		push_warning("Dialogue: %s not found" % story_path)
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(story_path))
	if typeof(data) != TYPE_DICTIONARY:
		push_warning("Dialogue: %s is not a valid JSON object" % story_path)
		return
	speakers = data.get("speakers", {})
	dialogues = data.get("dialogues", {})
	cutscenes = data.get("cutscenes", {})


func has(key: String) -> bool:
	return dialogues.has(key)


## Play dialogue `key`. `done` is always called (also when the key is missing).
func say(key: String, done := Callable()) -> void:
	if not dialogues.has(key):
		push_warning("Dialogue: missing key '%s'" % key)
		if done.is_valid():
			done.call()
		return
	_enqueue(dialogues[key], key, done)


## Like say() but only the first time this run (GameState.seen). Missing keys do not mark seen.
func say_once(key: String, done := Callable()) -> void:
	if GameState.has_seen(key) or not dialogues.has(key):
		if not dialogues.has(key) and not GameState.has_seen(key):
			push_warning("Dialogue: missing key '%s'" % key)
		if done.is_valid():
			done.call()
		return
	GameState.mark_seen(key)
	_enqueue(dialogues[key], key, done)


func play(lines: Array, done := Callable()) -> void:
	_enqueue(lines, "", done)


func _enqueue(lines: Array, key: String, done: Callable) -> void:
	if lines.is_empty():
		if done.is_valid():
			done.call()
		return
	_queue.append([lines, key, done])
	if not active:
		_run_queue()


func _run_queue() -> void:
	active = true
	var was_paused := get_tree().paused
	while not _queue.is_empty():
		var item: Array = _queue.pop_front()
		get_tree().paused = true
		if _box == null or not is_instance_valid(_box):
			_box = (load(BOX_SCENE) as PackedScene).instantiate()
			add_child(_box)
		await _box.run(item[0], speakers, _on_line_event)
		if _queue.is_empty():
			get_tree().paused = was_paused
			_lock_player()
		finished.emit(item[1])
		if (item[2] as Callable).is_valid():
			(item[2] as Callable).call()
	# stay "active" one more frame so Esc/Space presses do not leak into pause/jump handlers
	await get_tree().process_frame
	active = false
	if not _queue.is_empty():
		_run_queue()
	elif _box and is_instance_valid(_box):
		_box.queue_free()
		_box = null


func _on_line_event(ev: String) -> void:
	GameState.set_flag(ev)
	event.emit(ev)


func _lock_player() -> void:
	var p := get_tree().get_first_node_in_group("player")
	if p and "input_lock" in p:
		p.input_lock = INPUT_LOCK
