extends RefCounted

const START_X := 16.0
const WALK_STEP := 0.5
const WORLD_SIZE := Vector2(320, 180)
const STAGE_BOUNDS := Rect2(Vector2.ZERO, WORLD_SIZE)
const BOX_HALF := 8.0
const SNAP_REACH := 6.0
const SHOE_REACH := 14.0
const PAD_REACH := 12.0
const INTAKE_REACH := 12.0
const FALL_LIMIT := 168.0
const EXIT_LIMIT := 312.0
const JUMP_TICKS := 160

class Wood:
	var state: String
	var center: Vector2
	var at: int
	var trigger: String
	var release_y: float
	var release_tick: int

	func _init(row: Array) -> void:
		state = String(row[0])
		center = Vector2(float(row[1]), float(row[2]))
		match state:
			"timed":
				at = int(row[3])
			"reserve", "gift":
				trigger = String(row[3])


class Pipe:
	var center: Vector2
	var to: Vector2
	var mode: String
	var delay: int
	var not_before: int
	var cargo := ""
	var due := -1


var _attempt_id: int
var _level_id: String
var _decks: Array
var _exit: Vector2
var _glass_x: float
var _wrong_y: float
var _box_ids: Array[String] = []
var _boxes: Dictionary[String, Wood] = {}
var _pipes: Array[Pipe] = []
var _bin_center := Vector2.INF
var _gift := {}

var _tick := 0
var _sequence := 0
var _phase := "ready"
var _foot: Vector2
var _motion := "ground"
var _support := -1
var _supported_distance := 0.0
var _arc_origin_y: float
var _arc_age := 0
var _held := ""
var _reason := ""

var _pads: Array[Vector2] = []
var _dock_x: float
var _tray_speed: float
var _tray_phase := ""
var _tray_center: Vector2
var _tray_origin_x: float
var _board_tick: int
var _cargo := ""


func _init(layout: Dictionary, attempt_id: int) -> void:
	_attempt_id = attempt_id
	_level_id = String(layout["id"])
	_decks = layout["decks"].duplicate(true)
	_glass_x = float(layout.get("glass_x", INF))
	_wrong_y = float(layout.get("wrong_y", INF))
	if layout.has("gift"):
		var finale: Dictionary = layout["gift"]
		var accept: Array = finale["accept"]
		var top_left := _point(accept)
		var bottom_right := Vector2(float(accept[2]), float(accept[3]))
		_phase = "gift"
		_foot = _point(finale["milo"])
		_gift = {
			"milo": _foot,
			"friend": _point(finale["friend"]),
			"accept": Rect2(top_left, bottom_right - top_left),
		}
	else:
		_exit = _point(layout["exit"])
		_support = _first_crossed_deck(START_X, -INF, INF)
		assert(_support >= 0, "A moving room needs support at x=16.")
		_foot = Vector2(START_X, float(_decks[_support][2]))

	var definitions: Dictionary = layout["boxes"]
	for box_id: String in definitions:
		_box_ids.append(box_id)
		_boxes[box_id] = Wood.new(definitions[box_id])
	_box_ids.sort()

	for inlet: Dictionary in layout.get("pipes", []):
		var pipe := Pipe.new()
		pipe.center = _point(inlet["at"])
		pipe.to = _point(inlet["to"])
		pipe.mode = String(inlet["mode"])
		pipe.delay = int(inlet["delay"])
		pipe.not_before = int(inlet.get("not_before", 0))
		_pipes.append(pipe)
	if layout.has("bin"):
		_bin_center = _point(layout["bin"])

	if layout.has("tray"):
		var rail: Dictionary = layout["tray"]
		for pad: Array in rail["pads"]:
			_pads.append(_point(pad))
		_dock_x = float(rail["dock_x"])
		_tray_speed = float(rail["speed"])
		_tray_phase = "idle"
		_tray_center = _pads[0]


func step(commands: Array) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if _is_terminal():
		return events
	if _phase == "running":
		_tick += 1
		_advance_runner(events)
		_advance_tray(events)
		_advance_wood(events)
		_dispatch_arrivals(events)

	for command: Variant in commands:
		if command is Array and not command.is_empty():
			_apply_command(command, events)
			if _is_terminal():
				break

	if _phase == "running" and not _check_clear(events):
		_check_launch(events)
		_board_tray(events)
		_check_miss(events)
	return events


func snapshot() -> Dictionary:
	var boxes := {}
	for box_id: String in _box_ids:
		var box: Wood = _boxes[box_id]
		var visible := {"state": box.state, "center": box.center}
		if box.state == "timed":
			visible["at"] = box.at
		boxes[box_id] = visible

	var pipes: Array[Dictionary] = []
	for pipe: Pipe in _pipes:
		pipes.append({
			"center": pipe.center, "to": pipe.to, "mode": pipe.mode,
			"cargo": pipe.cargo, "due": pipe.due,
		})

	var tray := {}
	if not _tray_phase.is_empty():
		tray = {
			"phase": _tray_phase,
			"center": _tray_center,
			"cargo": _cargo,
			"loaded": not _cargo.is_empty(),
		}
	var state := {
		"attempt_id": _attempt_id,
		"level_id": _level_id,
		"tick": _tick,
		"phase": _phase,
		"foot": _foot,
		"motion": _motion,
		"supported_distance": _supported_distance,
		"held": _held,
		"reason": _reason,
		"boxes": boxes,
		"tray": tray,
		"pipes": pipes,
	}
	if not _gift.is_empty():
		state["gift"] = _gift.duplicate()
	return state


func can_take(box_id: String) -> bool:
	return _take_rejection(box_id).is_empty()


func placement(center: Vector2i) -> Dictionary:
	var requested := Vector2(center)
	if _is_terminal():
		return _placement_result(requested, "terminal")
	if _held.is_empty():
		return _placement_result(requested, "no_selection")
	if _phase == "gift":
		if not STAGE_BOUNDS.has_point(requested):
			return _placement_result(requested, "bounds")
		var accept: Rect2 = _gift["accept"]
		if accept.has_point(requested):
			var friend: Vector2 = _gift["friend"]
			return _placement_result(friend + Vector2(0, BOX_HALF), "", "gift")
		return _placement_result(_boxes[_held].center, "", "return")
	if requested.x < BOX_HALF or requested.x > WORLD_SIZE.x - BOX_HALF:
		return _placement_result(requested, "bounds")
	if requested.y < BOX_HALF or requested.y > WORLD_SIZE.y - BOX_HALF:
		return _placement_result(requested, "bounds")
	if requested.x >= _glass_x:
		return _placement_result(requested, "glass")

	for index in _pipes.size():
		var pipe := _pipes[index]
		if _within_square(requested, pipe.center, INTAKE_REACH):
			if not pipe.cargo.is_empty():
				return _placement_result(requested, "busy")
			var result := _placement_result(pipe.center, "", "pipe")
			result["pipe_index"] = index
			return result
	if _within_square(requested, _bin_center, INTAKE_REACH):
		return _placement_result(_bin_center, "", "bin")

	var resolved := requested
	var best_delta := INF
	var lowest_y := -INF
	for deck: Array in _decks:
		if not _spans(deck, requested.x):
			continue
		var top := float(deck[2])
		lowest_y = maxf(lowest_y, top)
		var rest_y := top - BOX_HALF
		var distance := absf(requested.y - rest_y)
		if distance <= SNAP_REACH and (distance < best_delta or (
				distance == best_delta and rest_y < resolved.y)):
			best_delta = distance
			resolved.y = rest_y

	for deck: Array in _decks:
		if _spans(deck, resolved.x) and absf(resolved.y - float(deck[2])) < BOX_HALF:
			return _placement_result(requested, "deck_overlap")
	if lowest_y != -INF and resolved.y > lowest_y:
		return _placement_result(requested, "below_deck")
	return _placement_result(resolved)


func _advance_runner(events: Array[Dictionary]) -> void:
	var previous_y := _foot.y
	_foot.x = START_X + _tick * WALK_STEP
	if _motion == "ground":
		if _spans(_decks[_support], _foot.x):
			_supported_distance += WALK_STEP
		else:
			_support = -1
			_motion = "fall"
			_arc_origin_y = previous_y
			_arc_age = 0
		return

	# These binary fractions are exact at world scale; only presentation may round.
	_arc_age += 1
	if _motion == "fall":
		_foot.y = _arc_origin_y + (_arc_age * _arc_age) / 128.0
	else:
		_foot.y = _arc_origin_y + (_arc_age * (_arc_age - JUMP_TICKS)) / 128.0
		_motion = "rise" if _foot.y < previous_y else "descent"
	if _foot.y <= previous_y:
		return

	var crossed := _first_crossed_deck(_foot.x, previous_y, _foot.y)
	if crossed >= 0:
		_support = crossed
		_foot.y = float(_decks[_support][2])
		_motion = "ground"
		_supported_distance = 0.0
		_emit(events, "land", {"foot": _foot})


func _advance_tray(events: Array[Dictionary]) -> void:
	if _tray_phase != "moving":
		return
	_tray_center.x = minf(_dock_x, _tray_origin_x + _tray_speed * (_tick - _board_tick))
	var loaded := not _cargo.is_empty()
	if loaded:
		var cargo: Wood = _boxes[_cargo]
		cargo.center = _tray_center
	if _tray_center.x < _dock_x:
		return

	_tray_phase = "docked"
	var arrival := {"center": _tray_center, "loaded": loaded}
	if loaded:
		arrival["box_id"] = _cargo
	_emit(events, "dock", arrival)
	if loaded:
		var cargo: Wood = _boxes[_cargo]
		cargo.state = "filed"
		_emit(events, "file", {"box_id": _cargo, "center": cargo.center})


func _advance_wood(events: Array[Dictionary]) -> void:
	for box_id: String in _box_ids:
		var box: Wood = _boxes[box_id]
		if box.state != "falling":
			continue
		var previous_bottom := box.center.y + BOX_HALF
		var age := _tick - box.release_tick
		box.center.y = box.release_y + (age * age) / 64.0
		var crossed := _first_crossed_deck(box.center.x, previous_bottom, box.center.y + BOX_HALF)
		if crossed >= 0:
			box.center.y = float(_decks[crossed][2]) - BOX_HALF
			box.state = "rest"
			_emit(events, "settle", {"box_id": box_id, "center": box.center})
		elif box.center.y - BOX_HALF > WORLD_SIZE.y:
			box.state = "lost"


func _dispatch_arrivals(events: Array[Dictionary]) -> void:
	for box_id: String in _box_ids:
		var box: Wood = _boxes[box_id]
		if box.state == "timed" and box.at == _tick:
			_begin_drop(box)
			_emit(events, "supply", {"box_id": box_id, "center": box.center})
		elif box.state == "piped":
			for index in _pipes.size():
				var pipe := _pipes[index]
				if pipe.cargo == box_id and pipe.due == _tick:
					_deliver(index, box, events)
					break


func _deliver(index: int, box: Wood, events: Array[Dictionary]) -> void:
	var pipe := _pipes[index]
	var box_id := pipe.cargo
	pipe.cargo = ""
	pipe.due = -1
	box.center = pipe.to
	match pipe.mode:
		"drop":
			_begin_drop(box)
		"rack":
			box.state = "rack"
		"file":
			box.state = "filed"
	var delivery := {"box_id": box_id, "center": box.center, "mode": pipe.mode, "pipe_index": index}
	_emit(events, "deliver", delivery)
	if pipe.mode == "file":
		_emit(events, "file", {"box_id": box_id, "center": box.center})


func _apply_command(command: Array, events: Array[Dictionary]) -> void:
	match command[0]:
		"GO":
			if command.size() == 1:
				_start(events)
		"TAKE":
			if command.size() == 2 and command[1] is String:
				_take(command[1], events)
		"PLACE":
			if command.size() == 3 and _is_grid_coordinate(command[1]) and _is_grid_coordinate(command[2]):
				_place(Vector2i(int(command[1]), int(command[2])), events)
		"CANCEL":
			if command.size() == 1:
				_cancel(events)


func _cancel(events: Array[Dictionary]) -> void:
	if not _held.is_empty():
		_emit(events, "cancel", {"box_id": _held, "center": _boxes[_held].center})


func _start(events: Array[Dictionary]) -> void:
	if _phase == "ready":
		_phase = "running"
		_dispatch_arrivals(events)


func _take(box_id: String, events: Array[Dictionary]) -> void:
	var reason := _take_rejection(box_id)
	var box: Wood = _boxes.get(box_id)
	if not reason.is_empty():
		var rejection := {"box_id": box_id, "reason": reason}
		if box != null:
			rejection["center"] = box.center
		_emit(events, "reject", rejection)
		return

	_start(events)
	var reclaimed := box.state == "carried"
	if reclaimed:
		_cargo = ""
	box.state = "held"
	_held = box_id
	var selection := {"box_id": box_id, "center": box.center}
	_emit(events, "select", selection)
	if reclaimed:
		_emit(events, "reclaim", selection)


func _take_rejection(box_id: String) -> String:
	if _is_terminal():
		return "terminal"
	if not _held.is_empty():
		return "hand_full"
	var box: Wood = _boxes.get(box_id)
	if box == null:
		return "unknown_box"
	if box.state != "rack" and not _is_live_wood(box.state):
		return "unavailable"
	if not STAGE_BOUNDS.has_point(box.center):
		return "bounds"
	if box.center.x >= _glass_x:
		return "glass"
	return ""


func _place(center: Vector2i, events: Array[Dictionary]) -> void:
	var result := placement(center)
	var resolved: Vector2 = result["center"]
	if not result["allowed"]:
		if _phase == "gift" and result["reason"] == "bounds":
			_cancel(events)
		else:
			_emit(events, "reject", {"box_id": _held, "center": resolved, "reason": result["reason"]})
		return

	var box_id := _held
	var box: Wood = _boxes[box_id]
	_held = ""
	box.center = resolved
	var placed := {"box_id": box_id, "center": resolved}
	match result.get("route", ""):
		"pipe":
			var index: int = result["pipe_index"]
			var pipe := _pipes[index]
			box.state = "piped"
			pipe.cargo = box_id
			pipe.due = maxi(_tick + pipe.delay, pipe.not_before)
			placed.merge({"pipe_index": index, "mode": pipe.mode, "to": pipe.to, "due": pipe.due})
			_emit(events, "post", placed)
		"bin":
			box.state = "binned"
			_emit(events, "bin", placed)
		"return":
			box.state = "rack"
			_emit(events, "return", placed)
		"gift":
			box.state = "accepted"
			_phase = "clear"
			_emit(events, "gift", placed)
			_emit(events, "clear", {"foot": _foot})
		_:
			var bottom := resolved.y + BOX_HALF
			if _first_crossed_deck(resolved.x, bottom, bottom) >= 0:
				box.state = "rest"
			else:
				_begin_drop(box)
			_emit(events, "place", placed)


func _begin_drop(box: Wood) -> void:
	box.state = "falling"
	box.release_y = box.center.y
	box.release_tick = _tick


func _check_clear(events: Array[Dictionary]) -> bool:
	if _motion == "ground" and _foot.y == _exit.y and _foot.x >= _exit.x and _foot.x < EXIT_LIMIT:
		_phase = "clear"
		_emit(events, "clear", {"foot": _foot})
		return true
	return false


func _check_launch(events: Array[Dictionary]) -> void:
	if _motion == "rise":
		return
	var winner := ""
	var nearest := INF
	for box_id: String in _box_ids:
		var box: Wood = _boxes[box_id]
		var distance := absf(_foot.x - box.center.x)
		if _is_live_wood(box.state) and distance <= SHOE_REACH and distance < nearest:
			if absf(_foot.y - box.center.y) <= BOX_HALF:
				winner = box_id
				nearest = distance
	if winner.is_empty():
		return

	var spent: Wood = _boxes[winner]
	spent.state = "spent"
	if winner == _cargo:
		_cargo = ""
	_motion = "rise"
	_support = -1
	_arc_origin_y = _foot.y
	_arc_age = 0
	_emit(events, "launch", {"box_id": winner, "center": spent.center, "foot": _foot})
	for box_id: String in _box_ids:
		var box: Wood = _boxes[box_id]
		if box.trigger != winner:
			continue
		match box.state:
			"reserve":
				box.state = "rack"
			"gift":
				_begin_drop(box)
			_:
				continue
		_emit(events, "supply", {"box_id": box_id, "center": box.center})


func _board_tray(events: Array[Dictionary]) -> void:
	if _tray_phase != "idle":
		return
	for pad: Vector2 in _pads:
		for box_id: String in _box_ids:
			var box: Wood = _boxes[box_id]
			if box.state != "falling":
				continue
			if not _within_square(box.center, pad, PAD_REACH):
				continue
			_cargo = box_id
			_tray_phase = "moving"
			_tray_center = pad
			_tray_origin_x = pad.x
			_board_tick = _tick
			box.state = "carried"
			box.center = pad
			_emit(events, "board", {"box_id": box_id, "center": pad, "loaded": true})
			return


func _check_miss(events: Array[Dictionary]) -> void:
	if _motion == "ground" and _foot.y == _wrong_y:
		_reason = "bypass"
	elif (_motion == "fall" or _motion == "descent") and _foot.y >= FALL_LIMIT:
		_reason = "fall"
	elif _foot.x >= EXIT_LIMIT:
		_reason = "overshoot"
	else:
		return
	_phase = "miss"
	_emit(events, "miss", {"foot": _foot, "reason": _reason})


func _first_crossed_deck(x: float, from_y: float, to_y: float) -> int:
	var crossed := -1
	var first_y := INF
	for i in _decks.size():
		var deck: Array = _decks[i]
		var top := float(deck[2])
		if top >= from_y and top <= to_y and top < first_y and _spans(deck, x):
			crossed = i
			first_y = top
	return crossed


func _is_terminal() -> bool:
	return _phase == "clear" or _phase == "miss"


func _emit(events: Array[Dictionary], kind: String, fields: Dictionary) -> void:
	var event := {
		"kind": kind,
		"attempt_id": _attempt_id,
		"simulation_tick": _tick,
		"sequence": _sequence,
	}
	event.merge(fields)
	events.append(event)
	_sequence += 1


static func _point(row: Array) -> Vector2:
	return Vector2(float(row[0]), float(row[1]))


static func _spans(deck: Array, x: float) -> bool:
	return x >= float(deck[0]) and x < float(deck[1])


static func _is_live_wood(state: String) -> bool:
	return state == "rest" or state == "falling" or state == "carried"


static func _within_square(center: Vector2, anchor: Vector2, reach: float) -> bool:
	return absf(center.x - anchor.x) <= reach and absf(center.y - anchor.y) <= reach


static func _placement_result(center: Vector2, reason := "", route := "") -> Dictionary:
	var result := {"allowed": reason.is_empty(), "center": center, "reason": reason}
	if not route.is_empty():
		result["route"] = route
	return result


static func _is_grid_coordinate(value: Variant) -> bool:
	# JSON may supply an integral float; never round an input in the model.
	return (value is int or (value is float and value == floorf(value))) \
			and value >= -2147483648 and value <= 2147483647
