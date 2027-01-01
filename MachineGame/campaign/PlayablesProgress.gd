extends "res://campaign/RescueProgress.gd"

const PLAYABLES_SCHEMA := "bp37-endless-v1:"
const MAX_MIXES := 9_999_999
var _bests := {}


func _start_web() -> void:
	var window := JavaScriptBridge.get_interface("window")
	if window != null:
		_bridge = window.ParcelPlayables
	hosted = _bridge != null and _bridge.mode == "youtube"
	if not hosted:
		_finish_load(false, {})
		return
	_callback = JavaScriptBridge.create_callback(_on_web_event)
	get_tree().create_timer(ASYNC_TIMEOUT, false, false, true).timeout.connect(_on_load_timeout)
	_bridge.bind(_callback)


func _load_native() -> void:
	_finish_load(false, {})


func mark_game_ready() -> void:
	if not _game_ready and _bridge != null:
		_game_ready = true
		_bridge.ready()


func set_difficulty(mode: String) -> void:
	if not loaded or mode not in Difficulty.MODES or difficulty == mode:
		return
	difficulty = mode
	_use_best()
	_mutated()


func record_mix(score: int, bars := 0) -> void:
	if not loaded or score < 1 or score > MAX_MIXES or bars < 0 or bars > _mix_limit(score):
		return
	if score > best or bars > best_duets:
		_bests[difficulty] = [maxi(best, score), maxi(best_duets, bars)]
		_use_best()
		_mutated()


func _use_best() -> void:
	var record: Array = _bests.get(difficulty, [0, 0])
	best = record[0]
	best_duets = record[1]


func _finish_load(writable: bool, data: Dictionary) -> void:
	_bests = data.get("bests", {})
	var progress := {}
	if not data.is_empty():
		progress = {"cleared": [], "settings": data.settings, "difficulty": data.difficulty,
			"music": data.music, "effects": data.effects}
		var record: Array = _bests.get(data.difficulty, [0, 0])
		progress.best = record[0]
		progress.best_duets = record[1]
	super._finish_load(writable, progress)


func _encode(_rooms: Array, preferences: Dictionary) -> String:
	return _endless_payload(preferences, difficulty, _bests, mix)


func _endless_payload(preferences: Dictionary, mode: String, records: Dictionary, levels: Vector2i) -> String:
	return PLAYABLES_SCHEMA + JSON.stringify({"settings": preferences, "difficulty": mode,
		"bests": records, "music": levels.x, "effects": levels.y})


func _decode(raw: Variant) -> Dictionary:
	if not raw is String or not raw.begins_with(PLAYABLES_SCHEMA) or raw.to_utf8_buffer().size() > MAX_SAVE_BYTES:
		return {}
	var data: Variant = JSON.parse_string(raw.substr(PLAYABLES_SCHEMA.length()))
	if not data is Dictionary or data.size() != 5:
		return {}
	var prefs: Variant = data.get("settings")
	var mode: Variant = data.get("difficulty")
	var records: Variant = data.get("bests")
	if not mode is String or mode not in Difficulty.MODES or not prefs is Dictionary \
			or prefs.size() != DEFAULT_SETTINGS.size() \
			or not records is Dictionary or records.size() > Difficulty.MODES.size():
		return {}
	for key: String in DEFAULT_SETTINGS:
		if key == "pace" and prefs.get(key) in [75.0, 100.0]:
			prefs[key] = int(prefs[key])
		if not _valid_setting(key, prefs.get(key)):
			return {}
	for key: String in records:
		var record: Variant = records[key]
		if key not in Difficulty.MODES or not record is Array or record.size() != 2:
			return {}
		if not _whole(record[0], 1, MAX_MIXES) or not _whole(record[1], 0, _mix_limit(int(record[0]))):
			return {}
		records[key] = [int(record[0]), int(record[1])]
	if not _whole(data.get("music"), 0, 100) or not _whole(data.get("effects"), 0, 100):
		return {}
	var levels := Vector2i(int(data.music), int(data.effects))
	if levels.x not in LEVELS or levels.y not in LEVELS:
		return {}
	data.music = levels.x
	data.effects = levels.y
	return data if raw == _endless_payload(prefs, mode, records, levels) else {}


static func _whole(value: Variant, low: int, high: int) -> bool:
	return value is float and is_finite(value) and value == floorf(value) and value >= low and value <= high
