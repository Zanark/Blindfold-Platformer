extends RefCounted

const Flight = preload("res://simulation/Flight.gd")
const Path = preload("res://simulation/DeckPath.gd")
const RIDE_TICKS := Path.RIDE_TICKS
const DEATH_Y := Flight.DEATH_Y

var _room: Dictionary
var _flight: Flight
var _floor := 0
var _ride := -1
var _origin_tick := 0
var _departed: Array[Dictionary] = []
var _manual_start := true


func station() -> int:
	return _floor


func local_tick() -> int:
	return _flight._tick


func in_transit() -> bool:
	return _ride >= 0


func station_start() -> Vector2:
	return _room.floors[_floor].start + _offset(_floor)


func _init(layout: Dictionary) -> void:
	_room = layout
	_flight = Flight.new(_room.floors.front())


func cancel_drive() -> void:
	_flight.cancel_drive()


func retry_here(replacement: Dictionary = {}) -> bool:
	if _ride >= 0 or _flight._phase != "miss":
		return false
	if not replacement.is_empty():
		if replacement.id != _room.id or replacement.floors.size() != _room.floors.size() \
				or replacement.floors[_floor].start != _room.floors[_floor].start:
			return false
		_room = replacement
	_flight = Flight.new(_room.floors[_floor])
	_manual_start = true
	return true


func step(commands: Array = []) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if _ride >= 0:
		_ride += 1
		if _ride == Path.duration(_room, _floor):
			_departed.append(_flight.snapshot())
			_origin_tick += _departed.back().tick + _ride
			_floor += 1
			_flight = Flight.new(_room.floors[_floor])
			_manual_start = false
			_ride = -1
			events.append({"kind": "arrive", "tick": _origin_tick, "station": _floor})
		return events
	if not _manual_start and _flight.at_rest() and not commands.has("GO"):
		commands = ["GO"] + commands
	events = _flight.step(commands)
	for event: Dictionary in events:
		event.tick += _origin_tick
		event.station = _floor
		if event.kind == "clear" and _floor + 1 < _room.floors.size():
			event.kind = "lift"
			event.vehicle = Path.link(_room, _floor)
			_ride = 0
		if event.has("foot"):
			event.foot += _offset(_floor)
	return events


func _offset(index: int) -> Vector2:
	return Vector2(Path.offset(_room, index))


func _following(landing: Dictionary, after: int, delay: int) -> Dictionary:
	for move: Array in landing.moves:
		if move[0] > after:
			return {"action": move[1], "direction": int(signf(move[2])),
				"remaining": move[0] + delay, "impulse": Flight._jump_impulse(move)}
	return {}


# Extra visor marks are the same scheduled moves as NOW and THEN, not
# predictions from a second simulation or the private solution trace.
func scout(count: int) -> Array[Dictionary]:
	var extra: Array[Dictionary] = []
	if count <= 0:
		return extra
	var pending: int = _room.floors[_floor].moves.size() - _flight._move
	var skip := 2 if in_transit() or pending >= 2 else 1
	for i in range(_floor + int(in_transit()), _room.floors.size()):
		for move: Array in _room.floors[i].moves:
			if i == _floor and move[0] <= local_tick():
				continue
			if skip > 0:
				skip -= 1
			else:
				extra.append({"action": move[1], "direction": signf(move[2]), "impulse": Flight._jump_impulse(move)})
				if extra.size() == count:
					return extra
	return extra


func _scuff(landing: Dictionary, state: Dictionary) -> Dictionary:
	# Telegraph the takeoff, not which hole to cover. Re-project from the
	# runner every tick: a late landing can change when a pause actually starts.
	var x := float(state.foot.x)
	var tick := int(state.tick) + 1
	var velocity := _flight._stride
	for row: Array in landing.moves:
		if row[0] < tick:
			continue
		x += (row[0] - tick) * velocity
		tick = row[0]
		velocity = row[2]
		if row[1] == "JUMP":
			var height := Flight.DECK
			var platforms: Array = landing.get("shelves", []).duplicate()
			if landing.has("balcony"):
				platforms.append(landing.balcony)
			for platform: Rect2 in platforms:
				if x >= platform.position.x and x < platform.end.x:
					height = minf(height, platform.position.y)
			if (state.stable or state.support == "beam") and absf(state.center.x - x) < landing.crane.width * 0.5:
				height = minf(height, state.center.y - 5)
			return {"x": x, "y": height, "direction": int(signf(velocity)), "impulse": Flight._jump_impulse(row)}
	return {}


func snapshot() -> Dictionary:
	var state := _flight.snapshot()
	var count: int = _room.floors.size()
	var lift := Path.progress(_room, _floor, _ride)
	var offset := _offset(_floor)
	var travel := offset.lerp(_offset(_floor + 1), lift) if _ride >= 0 else offset
	var landing: Dictionary = _room.floors[_floor]
	state.takeoff = _scuff(landing, state) if _ride < 0 and state.phase in ["ready", "running"] else {}
	# Only the walker and the camera travel. Each rig stays in its floor's coordinates.
	state.merge({
		"floor_index": _floor, "floor_count": count, "local_tick": state.tick,
		"lift": lift, "travel_x": travel.x, "travel_y": travel.y, "riding": _ride >= 0,
		"vehicle": Path.link(_room, _floor),
		"departed": _departed.duplicate(), "hint": landing.get("hint", ""),
	})
	state.tick += _origin_tick + maxi(0, _ride)
	if state.landed >= 0:
		state.landed += _origin_tick
	state.foot += offset
	if state.ledge_palm.is_finite():
		state.ledge_palm += offset
	state.death_y += state.travel_y
	if _ride >= 0:
		var next: Dictionary = _room.floors[_floor + 1]
		var change: Array = next.moves[0]
		var duration := Path.duration(_room, _floor)
		state.foot = state.foot.lerp(next.start + _offset(_floor + 1), lift)
		state.phase = "running"
		state.motion = "climb" if state.vehicle == "ladder" else ("belt" if state.vehicle == "belt" else "lift")
		state.support = state.vehicle
		state.grounded = state.vehicle != "ladder"
		state.waiting = false
		state.cue = {"action": change[1], "direction": int(signf(change[2])),
			"impulse": Flight._jump_impulse(change),
			"remaining": duration - _ride + change[0], "duration": duration + change[0]}
		state.next_cue = _following(next, change[0], duration - _ride)
	else:
		state.next_cue = _following(landing, state.local_tick + state.cue.remaining, -state.local_tick)
		if not _manual_start and state.phase == "ready":
			state.phase = "running"
		if not _manual_start and state.local_tick < landing.moves[0][0]:
			state.cue.duration += Path.duration(_room, _floor - 1)
		if _floor + 1 < count and state.cue.action == "FINISH":
			var delta := _offset(_floor + 1) - offset
			if delta.y != 0:
				state.cue.action = "UP" if delta.y < 0 else "DOWN"
			else:
				state.cue.action = "RIGHT" if delta.x > 0 else "LEFT"
				state.cue.direction = int(signf(delta.x))
			state.next_cue = _following(_room.floors[_floor + 1], -1,
				state.cue.remaining + Path.duration(_room, _floor))
	return state
