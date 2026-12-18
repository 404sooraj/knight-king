extends Node
## Autoload "Music": the single owner of background music.
## Two players crossfade; track ids and the boss -> track map live in data/music.json.
## Requesting the id that is already playing does nothing (no restart).

const DATA_PATH := "res://data/music.json"
const SILENT_DB := -60.0
const FALLBACK := {"adventure": {"path": "res://assets/music/time_for_adventure.mp3", "volume_db": -14.0}}

var current_id := ""          ## id of the track that is playing (or fading in), "" when stopped
var pitch := 1.0              ## mood pitch (set_mood), applied to every player
var mood_db := 0.0            ## mood volume offset (set_mood)

var _tracks: Dictionary = {}
var _bosses: Dictionary = {}
var _phases: Dictionary = {}
var _default := "adventure"
var _streams: Dictionary = {}  # id -> AudioStream (loaded once)
var _players: Array[AudioStreamPlayer] = []
var _tweens: Array = [null, null]
var _active := -1             # index of the player carrying current_id


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_data()
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.volume_db = SILENT_DB
		p.bus = &"Master"
		add_child(p)
		_players.append(p)
	play(_default, 0.0)


## Start track `id` with a crossfade of `fade` seconds. No-op if it is already the current track.
func play(id: String, fade := 1.0) -> void:
	if id == current_id and _active >= 0 and _players[_active].playing:
		return
	var stream := _get_stream(id)
	if stream == null:
		push_warning("Music: unknown or missing track '%s'" % id)
		return
	var old := _active
	_active = 1 - old if old >= 0 else 0
	current_id = id
	var p := _players[_active]
	p.stream = stream
	p.pitch_scale = pitch
	p.volume_db = SILENT_DB if fade > 0.0 else _target_db(id)
	p.play()
	_fade_to(_active, _target_db(id), fade)
	if old >= 0:
		_fade_to(old, SILENT_DB, fade, true)


## Fade the music out and stop it.
func stop(fade := 1.0) -> void:
	current_id = ""
	for i in _players.size():
		if _players[i].playing:
			_fade_to(i, SILENT_DB, fade, true)
	_active = -1


## Grief / mood hook: pitch multiplier (tempo follows) and volume offset in dB for whatever plays.
func set_mood(new_pitch: float, volume_db: float) -> void:
	pitch = clampf(new_pitch, 0.5, 1.5)
	mood_db = volume_db
	for p in _players:
		p.pitch_scale = pitch
	if _active >= 0 and current_id != "":
		_players[_active].volume_db = _target_db(current_id)


## Start the fight track for a boss id (data/music.json "bosses"); `phase` can map to a harder
## variant ("phases", e.g. slime_king phase 3 -> boss_5_rage). Unknown bosses keep the current track.
func play_for_boss(boss_id: String, phase := 1, fade := 0.6) -> void:
	var id: String = _bosses.get(boss_id, "")
	var ph: Dictionary = _phases.get(boss_id, {})
	for k in ph:
		if phase >= int(k):
			id = ph[k]
	if id != "":
		play(id, fade)


func _target_db(id: String) -> float:
	return float(_tracks.get(id, {}).get("volume_db", -12.0)) + mood_db


func _fade_to(i: int, db: float, fade: float, stop_after := false) -> void:
	var p := _players[i]
	if _tweens[i] != null and _tweens[i].is_valid():
		_tweens[i].kill()
	if fade <= 0.0:
		p.volume_db = db
		if stop_after:
			p.stop()
		return
	var t := create_tween()
	t.tween_property(p, "volume_db", db, fade)
	if stop_after:
		t.tween_callback(p.stop)
	_tweens[i] = t


func _get_stream(id: String) -> AudioStream:
	if _streams.has(id):
		return _streams[id]
	var path: String = _tracks.get(id, {}).get("path", "")
	if path == "" or not ResourceLoader.exists(path):
		return null
	var s: AudioStream = load(path)
	if s != null and "loop" in s:   # AudioStreamMP3 and AudioStreamOggVorbis both loop via .loop
		s.loop = true
	_streams[id] = s
	return s


func _load_data() -> void:
	_tracks = FALLBACK
	if not FileAccess.file_exists(DATA_PATH):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		push_warning("Music: bad %s" % DATA_PATH)
		return
	_tracks = data.get("tracks", FALLBACK)
	_bosses = data.get("bosses", {})
	_phases = data.get("phases", {})
	_default = str(data.get("default", "adventure"))
