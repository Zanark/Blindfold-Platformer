extends "res://shared/CampaignProgress.gd"

const Deck = preload("res://campaign/PairedDeck.gd")
const Difficulty = preload("res://campaign/Difficulty.gd")
const FAMILY := "bp23-brothers-v1"
const FULL := 3
const LEVELS := [100, 50, 0]
const LOUD := Vector2i(100, 100)

var lives := FULL
var best := 0
var best_duets := 0
var duets := {}
var mix := LOUD
var difficulty := Difficulty.NORMAL


func set_difficulty(mode: String) -> void:
	if loaded and mode in Difficulty.MODES and difficulty != mode:
		difficulty = mode
		_mutated()


func adjust(part: int) -> void:
	if not loaded or part not in [0, 1]:
		return
	mix[part] = LEVELS[(LEVELS.find(mix[part]) + 1) % LEVELS.size()]
	_mutated()


func finish_room(id: String, bars: int) -> void:
	var index := _ids.find(id)
	if not loaded or index < 0 or index > _cleared.size():
		return
	var improved := bars > int(duets.get(id, 0)) and bars <= crossings(index)
	if improved:
		duets[id] = bars
	if index == _cleared.size():
		record_clear(id)
	elif improved:
		_mutated()


func crossings(index: int) -> int:
	if index < 0 or index >= MAX_ROOMS:
		return 0
	return Deck.ROWS * (2 if _edition.ends_with("portrait") else 1)


func _mix_limit(score: int) -> int:
	return score * crossings(0)


func record_mix(score: int, bars := 0) -> void:
	if loaded and score >= 1 and bars >= 0 and bars <= _mix_limit(score) and (score > best or bars > best_duets):
		best = maxi(best, score)
		best_duets = maxi(best_duets, bars)
		_mutated()


func lose_life() -> void:
	if loaded and lives > 0:
		lives -= 1
		_mutated()


func restart_run() -> void:
	if loaded and lives != FULL:
		lives = FULL
		_mutated()


func _load_native() -> void:
	_native_path = "user://%s-%s.json" % [FAMILY, _edition]
	super._load_native()


func _start_web() -> void:
	# The preview database is shared, but not its keys. A foreign hosted payload
	# must fail closed rather than being replaced with an empty save.
	_edition = FAMILY + ":" + _edition
	super._start_web()


func _finish_load(writable: bool, data: Dictionary) -> void:
	lives = data.get("lives", FULL)
	best = data.get("best", 0)
	best_duets = data.get("best_duets", 0)
	duets = data.get("duets", {})
	mix = Vector2i(data.get("music", 100), data.get("effects", 100))
	difficulty = data.get("difficulty", Difficulty.NORMAL)
	super._finish_load(writable, data)


func _encode(rooms: Array, preferences: Dictionary) -> String:
	return _payload(rooms, preferences, lives, best, duets, best_duets, mix, difficulty)


func _payload(rooms: Array, preferences: Dictionary, remaining: int, record := 0,
		parts := {}, high := 0, levels := LOUD, mode := Difficulty.NORMAL) -> String:
	var data := {"cleared": rooms, "settings": preferences, "lives": remaining}
	# Defaults are absent so both earlier generations of the family save stay canonical.
	if record > 0:
		data.best = record
	if not parts.is_empty():
		data.duets = parts
	if high > 0:
		data.best_duets = high
	if levels.x != 100:
		data.music = levels.x
	if levels.y != 100:
		data.effects = levels.y
	if mode != Difficulty.NORMAL:
		data.difficulty = mode
	return FAMILY + ":" + JSON.stringify(data)


func _decode(raw: Variant) -> Dictionary:
	if not raw is String or not raw.begins_with(FAMILY + ":") or raw.to_utf8_buffer().size() > MAX_SAVE_BYTES:
		return {}
	var data: Variant = JSON.parse_string(raw.substr(FAMILY.length() + 1))
	if not data is Dictionary or not data.get("lives") in [0.0, 1.0, 2.0, 3.0]:
		return {}
	var rooms: Variant = data.get("cleared")
	var prefs: Variant = data.get("settings")
	if not rooms is Array or rooms.size() > _ids.size() or not prefs is Dictionary \
			or prefs.size() != DEFAULT_SETTINGS.size():
		return {}
	for i in rooms.size():
		if not rooms[i] is String or rooms[i] != _ids[i]:
			return {}
	for key in DEFAULT_SETTINGS:
		if key == "pace" and prefs.get(key) in [75.0, 100.0]:
			prefs[key] = int(prefs[key])
		if not _valid_setting(key, prefs.get(key)):
			return {}
	data.lives = int(data.lives)
	for key in ["best", "best_duets", "music", "effects"]:
		if not data.has(key):
			continue
		var value: Variant = data[key]
		if not value is float or not is_finite(value) or floorf(value) != value or value < 0 or value > 2147483647:
			return {}
		data[key] = int(value)
	var record := int(data.get("best", 0))
	var high := int(data.get("best_duets", 0))
	var levels := Vector2i(data.get("music", 100), data.get("effects", 100))
	var mode: Variant = data.get("difficulty", Difficulty.NORMAL)
	if not mode is String or mode not in Difficulty.MODES \
			or high > _mix_limit(record) or levels.x not in LEVELS or levels.y not in LEVELS:
		return {}
	var parts: Variant = data.get("duets", {})
	if not parts is Dictionary or parts.size() > rooms.size():
		return {}
	for id: String in parts:
		var index: int = rooms.find(id)
		var bars: Variant = parts[id]
		if index < 0 or not bars is float or not is_finite(bars) or floorf(bars) != bars \
				or bars < 1 or bars > crossings(index):
			return {}
		parts[id] = int(bars)
	return data if raw == _payload(rooms, prefs, data.lives, record, parts, high, levels, mode) else {}
