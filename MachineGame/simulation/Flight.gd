extends RefCounted

const Rig = preload("res://simulation/TowerRig.gd")
const DECK := Rig.DECK
const DEATH_Y := 180.0
const BEARING := 2.0
const TRAY_TICKS := 23
const HATCH_TICKS := 26
const GATE_TICKS := 14
const GATE_CLEARANCE := 8.0
const STEP := 1.0 / 60.0
const JUMP_SPEED := 157.0
const COYOTE_TICKS := 6
const GRIP_REACH := 4.0
const GRIP_DEPTH := 13.0
const GRIP_SPEED := 108.0
const HANG_TICKS := 5
const CLIMB_TICKS := 11
const DRIVE := {
	"LEFT": Vector2i(0, -1), "RIGHT": Vector2i(0, 1), "STOP_X": Vector2i(0, 0),
	"UP": Vector2i(1, -1), "DOWN": Vector2i(1, 1), "STOP_Y": Vector2i(1, 0),
}


class Surface:
	var kind: String
	var span: Vector2
	var y: float

	func _init(material: String, bounds: Vector2, top: float) -> void:
		kind = material
		span = bounds
		y = top


var _room: Dictionary
var _rig: Rig
var _terrain: Array[Surface] = []
var _tick := 0
var _phase := "ready"
var _reason := ""
var _foot: Vector2
var _motion := "ground"
var _support := ""
var _coyote_until := -1
var _move := 0
var _stride := 0.0
var _waiting := false
var _vertical := 0.0
var _drift := 0.0
var _air_top := INF
var _can_grip := false
var _under_beam := false
var _facing := 1
var _distance := 0.0
var _ledge: Surface
var _palm := Vector2.INF
var _grip_foot: Vector2
var _grip_facing := 1
var _grip_tick := 0
var _launched := false
var _contact := false
var _block := "hooked"
var _stable := false
var _bump := false
var _bearing := ""
var _center: Vector2
var _speed := Vector2.ZERO
var _impact: Vector2
var _landed := -1
var _tray := 0
var _hatch: Surface
var _gate: Dictionary
var _gate_call := false
var _gate_open := 0.0
var _gate_blocked := false
var _events: Array[Dictionary] = []


func _init(layout: Dictionary) -> void:
	_room = layout
	_rig = Rig.new(layout, _balanced)
	_center = _rig.beam()
	_foot = layout.start
	_gate = layout.get("gate", {})
	for move: Array in layout.moves:
		if move[1] != "WAIT":
			_facing = int(signf(move[2]))
			break
	_build_terrain()
	_stable = _balanced(_center)
	var ground := _surface(_foot.x, _foot.y, _stable)
	if ground != null and is_equal_approx(ground.y, _foot.y):
		_support = ground.kind
	else:
		_motion = "fall"
		_air_top = _foot.y


func _build_terrain() -> void:
	var openings: Array[Vector2] = [_room.gap]
	openings.append_array(_room.get("cuts", []))
	for key in ["leap", "tray"]:
		if _room.has(key):
			openings.append(_room[key])
	openings.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var bounds := Vector2(60, 249) if _room.crane.has("rise") else Vector2(0, 320)
	var edge := bounds.x
	for hole in openings:
		if hole.x >= bounds.y:
			break
		if hole.x > edge:
			_terrain.append(Surface.new("deck", Vector2(edge, hole.x), DECK))
		edge = maxf(edge, hole.y)
	if edge < bounds.y:
		_terrain.append(Surface.new("deck", Vector2(edge, bounds.y), DECK))
	for key in ["balcony", "stop"]:
		if _room.has(key):
			var ledge: Rect2 = _room[key]
			_terrain.append(Surface.new(key, Vector2(ledge.position.x, ledge.end.x), ledge.position.y))
	for shelf: Rect2 in _room.get("shelves", []):
		_terrain.append(Surface.new("shelf", Vector2(shelf.position.x, shelf.end.x), shelf.position.y))
	if _room.has("hatch"):
		_hatch = Surface.new("hatch", _room.gap, DECK)
		_terrain.append(_hatch)


func step(commands: Array) -> Array[Dictionary]:
	_events = []
	if _phase in ["miss", "clear"]:
		return _events
	var previous := _center
	var was_hooked := _block == "hooked"
	var before_velocity := _rig.velocity
	for input: Variant in commands:
		_control(input)
	if at_rest():
		return _events
	_tick += 1
	_advance_hatch()
	_advance_gate()
	_rig.advance()
	_advance_tray()
	_move_block()
	# Keep impacts before footwork cues, but don't count mounting the beam as a collision.
	var before_foot := _foot
	var was_rider := _support == "beam"
	var was_gripping := _ledge != null
	var after_rig := _events.size()
	_walk(previous, was_hooked, before_velocity)
	var overlap := _block in ["hooked", "air"] and not _stable \
		and not was_rider and _support != "beam" and not was_gripping and _ledge == null \
		and absf(_center.x - before_foot.x) < _rig.width * 0.5 + 4.0 \
		and _center.y + Rig.HEIGHT * 0.5 > before_foot.y - 18.0 and _center.y - Rig.HEIGHT * 0.5 < before_foot.y
	if overlap and not _bump:
		_events.insert(after_rig, {"kind": "thud", "tick": _tick, "station": 0,
			"reason": "bump", "foot": before_foot})
	_bump = overlap
	return _events


func cancel_drive() -> void:
	if _rig.hooked and _phase == "running":
		_rig.cancel_drive()


func at_rest() -> bool:
	return _phase == "ready"


func _control(input: Variant) -> void:
	if not _rig.hooked:
		_emit("reject", {"reason": "released"})
		return
	if input is Vector2 and input.is_finite():
		_rig.aim(input)
	elif input is Dictionary and input.get("drag") is Vector2 and input.drag.is_finite():
		_rig.aim(input.drag, true)
	elif input is String and DRIVE.has(input):
		var axis: Vector2i = DRIVE[input]
		_rig.drive(axis.x, axis.y)
		if axis.y == 0:
			return
	elif input is String and input == "RELEASE":
		_speed = _rig.velocity
		_impact = _rig.first_hit(_center, _speed)
		_rig.detach()
		_block = "air"
		_stable = false
		_emit("dispatch", {"mode": "release", "center": _center, "velocity": _speed})
	elif not (input is String and input == "GO" and at_rest()):
		_emit("reject", {"reason": "unknown_command"})
		return
	if at_rest():
		_phase = "running"
		_emit("drive")
		_advance_hatch()


func _bearing_at(point: Vector2) -> String:
	# Only the guide asks whether a marked opening has a full bearing at both ends.
	if point.y != DECK - Rig.HEIGHT * 0.5 or not _balanced(point):
		return ""
	var reach := _rig.width * 0.5 - BEARING
	for key in ["gap", "leap", "tray"]:
		if _room.has(key):
			var span: Vector2 = _room[key]
			if point.x - reach <= span.x and point.x + reach >= span.y:
				return key
	for cut: Vector2 in _room.get("cuts", []):
		if point.x - reach <= cut.x and point.x + reach >= cut.y:
			return "cut"
	return ""


func _balanced(point: Vector2) -> bool:
	# The beam's centre of mass must project between its outermost actual contacts.
	# One bank is sufficient for a counterbalanced overhang.
	var left := INF
	var right := -INF
	for surface in _terrain:
		if not is_equal_approx(surface.y, point.y + Rig.HEIGHT * 0.5):
			continue
		var a := maxf(surface.span.x, point.x - _rig.width * 0.5)
		var b := minf(surface.span.y, point.x + _rig.width * 0.5)
		if a < b:
			left = minf(left, a)
			right = maxf(right, b)
	return left <= point.x and point.x <= right


func _move_block() -> void:
	if _block == "hooked":
		_center = _rig.beam()
		_stable = is_zero_approx(_rig.velocity.y) and _balanced(_center)
		return
	if _block != "air":
		return
	var dt := STEP
	var force := _rig.load_accel
	if _center.y + Rig.HEIGHT * 0.5 <= DECK:
		var hit := _rig.sweep(_center, _speed, dt)
		if hit.inward != 0:
			if hit.time > 0.0 or _speed.x != 0.0:
				_emit("thud", {"center": hit.point})
			_center = hit.point
			_speed = Vector2(0, _speed.y + Rig.GRAVITY * hit.time)
			dt -= hit.time
			if force.x * hit.inward > 0:
				force.x = 0.0
			# A wall arrests sideways motion, but the deck may still be hit this tick.
			hit = _rig.sweep(_center, _speed, dt, force.x == 0.0)
		if hit.point.is_finite() and _balanced(hit.point):
			_seat(hit.point)
			return
		if hit.point.y + Rig.HEIGHT * 0.5 < DECK:
			_emit("thud", {"center": hit.point})
	_center = Rig.ballistic(_center, _speed, force, dt)
	_speed += force * dt
	if _center.y - Rig.HEIGHT * 0.5 > DEATH_Y:
		_block = "lost"


func _seat(point: Vector2) -> void:
	_center = point
	_speed = Vector2.ZERO
	_impact = point
	_landed = _tick
	_bearing = _bearing_at(point)
	_block = "seated"
	_stable = true
	_emit("lock", {"center": point, "bearing": _bearing})


func _advance_hatch() -> void:
	if _hatch == null or _tick < _room.hatch:
		return
	var elapsed: int = _tick - _room.hatch
	if elapsed == 0:
		_emit("hatch")
		return
	if elapsed >= HATCH_TICKS:
		_terrain.erase(_hatch)
		_hatch = null
	else:
		_hatch.span.y = lerpf(_room.gap.y, _room.gap.x, float(elapsed) / HATCH_TICKS)
	if _block == "seated" and not _balanced(_center):
		_block = "air"
		_stable = false
		_bearing = ""
		_landed = -1
		_impact = Vector2.INF


func _advance_gate() -> void:
	if not _gate_call:
		return
	var duration := mini(GATE_TICKS, _gate.finish - _gate.start)
	_gate_open = clampf(1.0 - float(_gate.finish - _tick) / duration, 0.0, 1.0)
	if _tick == _gate.finish:
		_gate_call = false
		_emit("gate_open")


func _walk_step(travel: float) -> float:
	_gate_blocked = false
	if _gate.is_empty() or _gate_open == 1.0 or travel * _gate.facing <= 0.0:
		return travel
	if _foot.y < _gate.y - Rig.HEIGHT or _foot.y > _gate.y:
		return travel
	var limit: float = _gate.x - _gate.facing * GATE_CLEARANCE
	var ahead: float = (limit - _foot.x) * _gate.facing
	if ahead >= -0.001 and travel * _gate.facing > ahead:
		_gate_blocked = true
		return limit - _foot.x
	return travel


func _advance_tray() -> void:
	if not _room.has("tray") or _tray == TRAY_TICKS:
		return
	if _tray == 0:
		if _motion != "ground" or not _inside(_foot.x, _room.plate):
			return
		_emit("dispatch", {"automatic": true, "mode": "tray"})
	_tray += 1
	if _tray == TRAY_TICKS:
		_terrain.append(Surface.new("tray", _room.tray, DECK))
		_emit("open")


func _walk(previous: Vector2, was_hooked: bool, before_velocity: Vector2) -> void:
	_launched = false
	var from := _foot
	var was_rider := was_hooked and _support == "beam"
	var carrying := was_rider and _block == "hooked"
	var carry := _center - previous if carrying else Vector2.ZERO
	var momentum := _rig.velocity if carrying else before_velocity
	var holding := _block == "hooked"
	if was_rider and not carrying and not _supported_at(_foot.x):
		_motion = "fall"
		_support = ""
		_air_top = _foot.y
		_can_grip = true
		_drift = momentum.x
		_vertical = momentum.y
	if _move < _room.moves.size() and _room.moves[_move][0] == _tick:
		var cue: Array = _room.moves[_move]
		_move += 1
		var action: String = cue[1]
		var takeoff := action in ["JUMP", "DROP"]
		var supported := _motion == "ground" and (carrying or _supported_at(_foot.x))
		var coyote := action == "JUMP" and _motion == "fall" and _tick <= _coyote_until
		if action == "WAIT":
			_waiting = true
			if supported:
				_stride = 0.0
			# The worker hears the cue even when an odd landing delays the pause.
			if not _gate.is_empty() and _tick == _gate.start:
				_gate_call = true
				_emit("gate_call")
		elif not takeoff or supported or coyote:
			_waiting = false
			_stride = cue[2]
			_facing = int(signf(_stride))
			if takeoff:
				var falling_speed := _vertical if coyote else (momentum.y if carrying else 0.0)
				if not coyote:
					_air_top = _foot.y
					_drift = momentum.x if carrying else 0.0
				_can_grip = true
				carry = Vector2.ZERO
				_coyote_until = -1
				_launched = action == "JUMP"
				_motion = "jump" if _launched else "drop"
				# Deliver the same impulse, without erasing any speed gained in the fall.
				_vertical = falling_speed - _jump_impulse(cue)
		_emit("move", {"action": action, "direction": _facing, "launched": _launched})
	if _ledge != null:
		_climb()
		return
	_foot.y += carry.y
	var travel := _walk_step(_stride + carry.x + _drift * STEP)
	_foot.x += travel
	_distance += clampf((travel - carry.x - _drift * STEP) * signf(_stride), 0.0, absf(_stride))
	var at_exit := _at_exit()
	if at_exit and not carrying:
		_foot.x = _room.exit
	var walking := _motion == "ground"
	if carrying and walking and _try_ledge(from, true):
		return
	# Give a deliberate hop the same short reach at a raised face as at a missed bank.
	if not walking and _can_grip and _try_ledge(from, false, true):
		return
	var surface := _surface(_foot.x, _foot.y - Rig.HEIGHT if walking else _foot.y,
		not holding or carrying)
	if holding and walking and not carrying:
		# Step onto the timber from an exposed end, not up through its underside.
		var half := _rig.width * 0.5
		var top := _center.y - Rig.HEIGHT * 0.5
		if absf(from.x - previous.x) >= half and absf(_foot.x - _center.x) <= half \
				and top >= _foot.y - Rig.HEIGHT and top <= _foot.y \
				and (surface == null or top < surface.y):
			surface = Surface.new("beam", Vector2(_center.x - half, _center.x + half), top)
	if not walking or surface == null or surface.y > _foot.y + Rig.HEIGHT:
		# Only a step off a real surface grants grace; a vanished or unseated surface doesn't.
		if walking:
			if not is_zero_approx(travel - carry.x) and (carrying or _supported_at(from.x)):
				_coyote_until = _tick + COYOTE_TICKS
			_air_top = from.y
			_can_grip = _support == "beam"
			if carrying:
				# Walk-off starts ballistically at the old pose, with the load's real velocity.
				_drift = momentum.x
				_vertical = momentum.y
				_foot.y = from.y
		_support = ""
		_foot.y += (_vertical + Rig.GRAVITY * STEP * 0.5) * STEP
		_vertical += Rig.GRAVITY * STEP
		_air_top = minf(_air_top, _foot.y)
		if _foot.y > DEATH_Y:
			_phase = "miss"
			_motion = "fallen"
			_reason = "fall"
			_emit("miss", {"reason": _reason, "foot": _foot})
			return
		var beam := _hooked_landing(from, previous) if holding else null
		var on_beam := beam != null and (surface == null or beam.y < surface.y)
		if on_beam:
			surface = beam
		elif _vertical < 0 or surface == null or _foot.y < surface.y:
			if _can_grip and _try_ledge(from, false, false):
				return
			if walking or (_foot.y > DECK and _vertical >= 0):
				_motion = "fall"
			return
		_distance = 0.0
	_land(surface, at_exit)


func _at_exit() -> bool:
	return _move == _room.moves.size() and (_foot.x - _room.exit) * (_room.exit - _room.start.x) >= 0


func _land(surface: Surface, at_exit: bool) -> void:
	_motion = "ground"
	_coyote_until = -1
	_vertical = 0.0
	_drift = 0.0
	_air_top = INF
	_can_grip = false
	_under_beam = false
	if _waiting:
		# A long flight can outlast both WAIT and the next takeoff.
		# Resume the stride on landing without adding a belated jump.
		var last: Array = _room.moves[_move - 1]
		_waiting = last[1] == "WAIT"
		_stride = last[2]
		if not _waiting:
			_facing = int(signf(_stride))
	_foot.y = surface.y
	_support = surface.kind
	if _support == "beam" and not _contact:
		_contact = true
		_emit("foot", {"foot": _foot, "support": _support})
	if at_exit and (_block != "hooked" or _support != "beam") \
			and (not _room.has("exit_y") or is_equal_approx(surface.y, float(_room.exit_y))) \
			and (_support == "beam" or _inside(_room.exit, surface.span)):
		_foot.x = _room.exit
		_phase = "clear"
		_emit("clear", {"foot": _foot})


func _hooked_landing(from: Vector2, previous: Vector2) -> Surface:
	var half := _rig.width * 0.5
	var top := _center.y - Rig.HEIGHT * 0.5
	var before := from.y - (previous.y - Rig.HEIGHT * 0.5)
	var after := _foot.y - top
	if absf(_foot.x - _center.x) > half:
		_under_beam = false
		return null
	if (before > 0.0) == (after > 0.0) and before != 0.0 and after != 0.0:
		return null
	var phase := 0.0 if is_equal_approx(before, after) else before / (before - after)
	if absf(lerpf(from.x - previous.x, _foot.x - _center.x, phase)) > half:
		return null
	if before > 0.0:
		# Passing up through the suspended load cannot set up a landing on it.
		_under_beam = true
		return null
	if after < 0.0 or _under_beam:
		return null
	return Surface.new("beam", Vector2(_center.x - half, _center.x + half), top)


func _try_ledge(from: Vector2, riding: bool, above_floor := false) -> bool:
	var direction := signf(_foot.x - from.x)
	if direction == 0 or not riding and (_vertical < 0 or _vertical > GRIP_SPEED):
		return false
	var nearest := INF
	var corner := Vector2.ZERO
	var caught: Surface
	for surface in _terrain:
		if surface.kind in ["hatch", "stop"] or surface.span.y - surface.span.x < GRIP_REACH * 2.0 \
				or (not riding and _air_top > surface.y) or (above_floor and surface.y >= from.y):
			continue
		var edge := surface.span.x if direction > 0 else surface.span.y
		var ahead := (edge - from.x) * direction
		var near := (edge - _foot.x) * direction
		if ahead <= 0 or near > GRIP_REACH or ahead >= nearest:
			continue
		var grip_x := _foot.x if near > 0 else edge - direction * 0.25
		var elapsed := clampf((grip_x - from.x) / (_foot.x - from.x), 0.0, 1.0)
		var grip_y := lerpf(from.y, _foot.y, elapsed)
		if grip_y <= surface.y or grip_y - surface.y > GRIP_DEPTH:
			continue
		# An adjoining or overhead top can hide the face or block the pull-up.
		var stand_x := edge + direction * GRIP_REACH
		var outside := edge - direction * 0.25
		var backed := false
		for other in _terrain:
			if other != surface and other.y <= surface.y and surface.y - other.y <= GRIP_DEPTH \
					and (_inside(outside, other.span) or _inside(stand_x, other.span)):
				backed = true
				break
		if backed:
			continue
		if not _gate.is_empty() and _gate_open < 1.0 and direction == _gate.facing \
				and absf(surface.y - _gate.y) <= Rig.HEIGHT \
				and (edge - (_gate.x - _gate.facing * GATE_CLEARANCE)) * direction >= -GRIP_REACH:
			continue
		caught = surface
		corner = Vector2(grip_x, grip_y)
		nearest = ahead
	if caught == null:
		return false
	_ledge = caught
	_grip_facing = int(direction)
	_palm = Vector2(caught.span.x if direction > 0 else caught.span.y, caught.y)
	_foot = corner
	_grip_foot = _foot
	_grip_tick = _tick
	_motion = "ledge_hang"
	_support = ""
	_vertical = 0.0
	_drift = 0.0
	_coyote_until = -1
	_distance = 0.0
	return true


func _climb() -> void:
	var age := _tick - _grip_tick
	if age < HANG_TICKS:
		return
	_motion = "ledge_climb"
	var progress := _ledge_progress()
	var crest := Vector2(_grip_foot.x, _palm.y)
	var top := _palm + Vector2(_grip_facing * GRIP_REACH, 0)
	# Raise the soles outside the face, then step inward on the actual top.
	_foot = _grip_foot.lerp(crest, progress * 1.5) if progress < 2.0 / 3.0 \
		else crest.lerp(top, progress * 3.0 - 2.0)
	if progress == 1.0:
		var surface := _ledge
		_ledge = null
		_palm = Vector2.INF
		var at_exit := _at_exit() and _inside(_room.exit, surface.span)
		_land(surface, at_exit)


func _ledge_progress() -> float:
	return clampf(float(_tick - _grip_tick - HANG_TICKS) / CLIMB_TICKS, 0.0, 1.0) \
		if _ledge != null else 0.0


func _supported_at(x: float) -> bool:
	var underfoot := _surface(x, _foot.y)
	return underfoot != null and is_equal_approx(underfoot.y, _foot.y)


func _surface(x: float, ceiling: float, allow_beam := true) -> Surface:
	var ground: Surface
	for surface in _terrain:
		if surface.y >= ceiling and _inside(x, surface.span) and (ground == null or surface.y < ground.y):
			ground = surface
	if not allow_beam or (not _stable and _block != "hooked"):
		return ground
	var half := _rig.width * 0.5
	var inset := half - absf(_center.x - x)
	if inset < 0:
		return ground
	var top := _center.y - Rig.HEIGHT * 0.5
	if _block == "seated" and inset < 6.0:
		# Ease the step across a supported end, even if the purchase is very narrow.
		# A free end stays level so walking off it starts a real descent.
		var edge := _center.x + signf(x - _center.x) * half
		for surface in _terrain:
			if is_equal_approx(surface.y, top + Rig.HEIGHT) and _inside(edge, surface.span):
				top = surface.y - Rig.HEIGHT * inset / 6.0
				break
	if (top >= ceiling or is_equal_approx(top, ceiling)) and (ground == null or top < ground.y):
		return Surface.new("beam", Vector2(_center.x - half, _center.x + half), top)
	return ground


static func _jump_impulse(move: Array) -> float:
	if move[1] != "JUMP":
		return 0.0
	return float(move[3]) if move.size() > 3 and move[3] > 0 else JUMP_SPEED


func _cue() -> Dictionary:
	var start := int(_room.moves[_move - 1][0]) if _move > 0 else 0
	if _move < _room.moves.size():
		var move: Array = _room.moves[_move]
		return {"action": move[1], "remaining": move[0] - _tick, "duration": move[0] - start,
			"direction": _facing if move[1] == "WAIT" else int(signf(move[2])), "impulse": _jump_impulse(move)}
	var left := maxi(0, ceili((_room.exit - _foot.x) / _stride)) if _stride != 0 else 0
	return {"action": "FINISH", "remaining": left, "duration": left + _tick - start,
		"direction": _facing, "impulse": 0.0}


func snapshot() -> Dictionary:
	var aim := _impact
	var guide := PackedVector2Array()
	if _rig.hooked:
		aim = Vector2.INF
		if _center.y + Rig.HEIGHT * 0.5 <= DECK:
			var hit := _rig.sweep(_center, _rig.velocity)
			aim = hit.point
			guide = _rig.guide(aim, hit.time)
	return {
		"id": _room.id, "zone": _room.zone, "phase": _phase, "tick": _tick,
		"foot": _foot, "facing": _grip_facing if _ledge != null else _facing, "motion": _motion, "stride": _distance,
		"ledge_palm": _palm, "ledge_progress": _ledge_progress(),
		"vertical": _vertical, "cue": _cue(), "reason": _reason, "active": -1, "stations": [],
		"grounded": _motion == "ground", "support": _support, "launched": _launched, "death_y": DEATH_Y,
		"waiting": _motion == "ground" and (_waiting or _gate_blocked),
		"gate_open": _gate_open, "gate_call": _gate_call,
		"draft": _rig.load_accel.x, "cover": _hatch.span if _hatch != null else Vector2.ZERO,
		"hatch_left": maxi(0, int(_room.get("hatch", 0)) - _tick),
		"pivot": _rig.pivot, "hook": _rig.hook, "cable": _rig.cable, "target": _rig.target,
		"line": _rig.line.duplicate(), "tension": _rig.tension, "resting": _rig.resting,
		"guard": _rig.obstructed, "center": _center, "block": _block, "landed": _landed,
		"guide": guide,
		"impact": aim, "aligned": not _bearing_at(aim).is_empty(), "bearing": _bearing,
		"stable": _stable, "velocity": _rig.velocity if _rig.hooked else _speed, "bump": _bump,
		"crossed": _contact, "tray": float(_tray) / TRAY_TICKS,
	}


func _emit(kind: String, extra := {}) -> void:
	var event := {"kind": kind, "tick": _tick, "station": 0}
	event.merge(extra)
	_events.append(event)


static func _inside(x: float, span: Vector2) -> bool:
	return x >= span.x and x < span.y
