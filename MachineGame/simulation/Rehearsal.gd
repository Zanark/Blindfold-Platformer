extends RefCounted

const Attempt = preload("res://simulation/Attempt.gd")
const Rig = preload("res://simulation/TowerRig.gd")
const LIMIT := 1350

var done := false
var passed := false
var reason := ""
var ticks := 0
var jumps := 0
var doors := 0

var _model: Attempt
var _paths: Array
var _wait_only: bool
var _count: int
var _cursor := 0
var _feet := 0
var _drops := 0


func _init(room: Dictionary, paths: Array, wait_only := false) -> void:
	_count = room.floors.size()
	_wait_only = wait_only
	_paths = paths
	if _count == 0 or _count != paths.size():
		_end(false, "missing route")
		return
	for index in _count:
		var floor_data: Dictionary = room.floors[index]
		if not _legal(floor_data, paths[index]):
			_end(false, "not a playable motor trace")
			return
	_model = Attempt.new(room)


static func _legal(landing: Dictionary, path: Array) -> bool:
	if path.size() < 2 or path[0].size() != 2 or path[0][0] != 0 or path.back().size() != 2 \
			or not path.back()[1] is String or path.back()[1] != "RELEASE" or landing.moves.is_empty():
		return false
	var last := -1
	var rise := float(landing.crane.get("rise", 0))
	for i in path.size():
		var row: Array = path[i]
		if row.size() != 2 or not row[0] is int or row[0] <= last or row[0] >= LIMIT:
			return false
		last = row[0]
		if i == path.size() - 1:
			break
		var motor: Variant = row[1]
		if not motor is Vector2 or not motor.is_finite():
			return false
		if motor.x < (90 if rise > 0 else Rig.MIN_X) or motor.x > (217 if rise > 0 else Rig.MAX_X) \
				or motor.y < Rig.MIN_LINE or motor.y > Rig.MAX_LINE + rise:
			return false
	last = 0
	for beat: Array in landing.moves:
		if beat.size() < 3 or not beat[0] is int or beat[0] <= last or beat[0] >= LIMIT \
				or not is_finite(beat[2]) or beat[1] not in ["LEFT", "RIGHT", "JUMP", "DROP", "WAIT"]:
			return false
		if (beat[1] == "WAIT") != is_zero_approx(beat[2]):
			return false
		last = beat[0]
	return landing.moves.back()[1] != "WAIT"


func advance(steps: int) -> void:
	for i in steps:
		if done:
			return
		var station := _model.station()
		var now := _model.local_tick()
		var commands := []
		if now >= LIMIT or ticks >= _count * (LIMIT + Attempt.RIDE_TICKS):
			_end(false, "no exit")
			return
		if not _model.in_transit():
			if _wait_only:
				if now == 0:
					commands.append("GO")
			elif _cursor < _paths[station].size() and _paths[station][_cursor][0] == now:
				commands.append(_paths[station][_cursor][1])
				_cursor += 1
		ticks += 1
		for event: Dictionary in _model.step(commands):
			match event.kind:
				"thud":
					if not _wait_only and event.get("reason") == "bump":
						_end(false, "rushed the runner")
						return
				"move":
					if not _wait_only and event.action == "JUMP":
						if not event.launched:
							_end(false, "missed takeoff")
							return
						jumps += 1
				"gate_open": doors += 1
				"dispatch":
					if event.mode == "release":
						_drops += 1
				"foot": _feet += 1
				"reject":
					_end(false, "refused input")
					return
				"miss":
					var state := _model.snapshot()
					_end(_wait_only and event.reason == "fall" and state.foot.y > state.death_y, "fall")
					return
				"clear", "lift":
					if _wait_only or _feet != station + 1 or _drops != station + 1 \
							or _cursor != _paths[station].size():
						_end(false, "unused rescue")
						return
					_cursor = 0
					if event.kind == "clear":
						var state := _model.snapshot()
						_end(station == _count - 1 and state.phase == "clear" and state.grounded, "exit")
						return


func _end(ok: bool, why: String) -> void:
	done = true
	passed = ok
	reason = why
