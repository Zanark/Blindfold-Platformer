extends RefCounted

const Flight = preload("res://simulation/Flight.gd")
const RIDE_TICKS := 112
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


func _init(layout: Dictionary) -> void:
	_room = layout
	_flight = Flight.new(_room.floors.front())


func cancel_drive() -> void:
	_flight.cancel_drive()


func retry_here() -> bool:
	if _ride >= 0 or _flight._phase != "miss":
		return false
	# The arrived decks and the room clock at this landing are already
	# immutable. Only the failed motor and walker need to be reset.
	_flight = Flight.new(_room.floors[_floor])
	_manual_start = true
	return true


func step(commands: Array = []) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if _ride >= 0:
		_ride += 1
		if _ride == RIDE_TICKS:
			_departed.append(_flight.snapshot())
			_origin_tick += _departed.back().tick + RIDE_TICKS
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
			_ride = 0
		if event.has("foot"):
			event.foot += _offset(_floor)
	return events


func _offset(index: int) -> Vector2:
	return Vector2(_room.get("run", 0), _room.pitch) * index


func _following(landing: Dictionary, after: int, delay: int) -> Dictionary:
	for move: Array in landing.moves:
		if move[0] > after:
			return {"action": move[1], "direction": int(signf(move[2])),
				"remaining": move[0] + delay, "impulse": Flight._jump_impulse(move)}
	return {}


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
			if state.stable and absf(state.center.x - x) < landing.crane.width * 0.5:
				height = minf(height, state.center.y - 5)
			return {"x": x, "y": height, "direction": int(signf(velocity)), "impulse": Flight._jump_impulse(row)}
	return {}


func snapshot() -> Dictionary:
	var state := _flight.snapshot()
	var count: int = _room.floors.size()
	var lift := smoothstep(0, RIDE_TICKS, maxi(0, _ride))
	var offset := _offset(_floor)
	var travel := offset + _offset(1) * lift
	var landing: Dictionary = _room.floors[_floor]
	state.takeoff = _scuff(landing, state) if _ride < 0 and state.phase in ["ready", "running"] else {}
	# Only the walker and the camera travel. Each rig stays in its floor's coordinates.
	state.merge({
		"floor_index": _floor, "floor_count": count, "local_tick": state.tick,
		"lift": lift, "travel_x": travel.x, "travel_y": travel.y, "riding": _ride >= 0,
		"departed": _departed.duplicate(true), "hint": landing.get("hint", ""),
	})
	state.tick += _origin_tick + maxi(0, _ride)
	if state.landed >= 0:
		state.landed += _origin_tick
	state.foot += offset
	state.death_y += state.travel_y
	if _ride >= 0:
		var next: Dictionary = _room.floors[_floor + 1]
		var change: Array = next.moves[0]
		state.foot = state.foot.lerp(next.start + _offset(_floor + 1), lift)
		state.phase = "running"
		state.motion = "lift"
		state.support = "lift"
		state.waiting = false
		state.cue = {"action": change[1], "direction": int(signf(change[2])),
			"impulse": Flight._jump_impulse(change),
			"remaining": RIDE_TICKS - _ride + change[0], "duration": RIDE_TICKS + change[0]}
		state.next_cue = _following(next, change[0], RIDE_TICKS - _ride)
	else:
		state.next_cue = _following(landing, state.local_tick + state.cue.remaining, -state.local_tick)
		if not _manual_start and state.phase == "ready":
			state.phase = "running"
		if not _manual_start and state.local_tick < landing.moves[0][0]:
			state.cue.duration += RIDE_TICKS
		if _floor + 1 < count and state.cue.action == "FINISH":
			if _room.pitch != 0:
				state.cue.action = "UP" if _room.pitch < 0 else "DOWN"
			else:
				state.cue.action = "RIGHT" if _room.run > 0 else "LEFT"
				state.cue.direction = int(signf(_room.run))
			state.next_cue = _following(_room.floors[_floor + 1], -1, state.cue.remaining + RIDE_TICKS)
	return state
