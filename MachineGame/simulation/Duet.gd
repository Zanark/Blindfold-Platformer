extends RefCounted

# The clock is the room's 60 Hz clock, not the speaker or the frame rate.
const LEAD := 32
const WINDOW := 9
const SWEET := 3
const FLASH := 14
const MIN_INTERVAL := 10

var bars := 0
var touch_tick := -1
var played := false
var targets: Array[int] = []
var _song: Dictionary
var _window: int
var _index := 0
var _station := 0
var _hit := 0
var _note := 0
var _pressed := -MIN_INTERVAL
var _flash_end := 0
var _result := ""
var _banked := false


func _init(song: Dictionary, bonus_ticks := 0) -> void:
	_song = song
	_window = WINDOW + clampi(bonus_ticks, 0, 3)


func reset_floor(station: int) -> void:
	_station = station
	touch_tick = -1
	targets.clear()
	_index = 0
	_hit = 0
	_pressed = -MIN_INTERVAL
	_flash_end = 0
	_result = ""
	_banked = false


func _schedule(tick: int, finish: int) -> void:
	var beat: int = _song.beat
	var next := ceili(float(tick + LEAD) / beat) * beat
	var gaps: Array = _song.rhythm
	_note = _station * 2
	# The rehearsed exit is a musical horizon only. A late drop can leave
	# room for a shorter reply; never extend the walk to fit a note.
	while next + _window < finish and targets.size() < 6:
		targets.append(next)
		var space: int = gaps[(_station + targets.size() - 1) % gaps.size()]
		next += space * (beat >> 1)


func advance(state: Dictionary, events: Array, finish_tick: int) -> void:
	for event: Dictionary in events:
		match event.kind:
			"arrive":
				reset_floor(state.floor_index)
			"dispatch":
				if event.mode == "release":
					var finish: int = state.tick - state.local_tick + finish_tick
					_schedule(state.tick, finish if finish_tick > 0 else state.tick + 145)
			"foot":
				touch_tick = state.tick
			"lift", "clear":
				if not _banked and complete():
					bars += 1
					# Finishing the melody isn't a rescue. Confirm it on the lift.
					_flash(state.tick, "safe", 2 * FLASH)
				_banked = true
	while _index < targets.size() and state.tick > targets[_index] + _window:
		_index += 1
		if _pressed >= 0 and not _banked:
			_flash(state.tick, "pass")


func complete() -> bool:
	return not targets.is_empty() and _hit == targets.size()


func tap(tick: int) -> Dictionary:
	if _banked or targets.is_empty() or complete():
		return {}
	# An immediate hold to hurry is not a mistimed attempt at the first note.
	if tick < targets.front() - 2 * _window or tick > targets.back() + 2 * _window:
		return {}
	played = true
	var previous := _pressed
	_pressed = tick
	if tick - previous < MIN_INTERVAL:
		return {}
	if _index >= targets.size() or tick < targets[_index] - _window:
		var late := _index > 0 and tick - targets[_index - 1] <= _window * 2
		_flash(tick, "late" if late else "early")
		return {}
	var error := absi(tick - targets[_index])
	if error > _window:
		return {}
	var pitch: int = _song.notes[(_index + _note) % _song.notes.size()]
	_index += 1
	_hit += 1
	_flash(tick, "sweet" if error <= SWEET else "hit")
	return {"pitch": pitch, "precise": error <= SWEET, "ending": complete()}


func _flash(tick: int, result: String, duration := FLASH) -> void:
	_flash_end = tick + duration
	_result = result


func snapshot(tick: int, fast: bool) -> Dictionary:
	if not fast:
		if targets.is_empty() or (_banked and not complete()):
			return {}
		if _index == targets.size() and tick >= _flash_end:
			return {}
	var upcoming: Array[int] = []
	if not fast:
		for i in range(_index, targets.size()):
			upcoming.append(targets[i] - tick)
	return {"upcoming": upcoming, "window": _window, "hit": _hit, "total": targets.size(),
		"flash": maxi(0, _flash_end - tick), "result": _result if tick < _flash_end else "",
		"fast": fast, "complete": complete()}
