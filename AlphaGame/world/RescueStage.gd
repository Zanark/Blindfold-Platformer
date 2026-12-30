class_name RescueStage
extends Node2D

const LOGICAL_SIZE := Vector2i(320, 180)
const FOOT_PIVOT := Vector2(16, 32)
const CASE_PIVOT := Vector2(8, 8)
const RECEIPT_INK := Color("#090912")
const SIGN_INK := Color("#fff1cc")
const BYPASS_INK := Color("#c1a8ca")
const GIFT_INK := Color("#ade6cf")
const GRIPPABLE := ["rack", "rest", "falling", "carried"]
const ROUTES := {
	"rack": ["LOOP", Color("#a0ccb7"), 1],
	"drop": ["DROP", Color("#ebc181"), 2],
	"file": ["FILE", Color("#ceafd9"), 3],
}
const BiomeScenery := preload("res://world/BiomeScenery.gd")
const MILO := preload("res://assets/parcel/animations/milo.tres")
const OFFER := preload("res://assets/parcel/animations/offer.tres")
const FRIEND := preload("res://assets/parcel/animations/friend.tres")
const WOOD := preload("res://assets/parcel/animations/wood.tres")
const SEVEN := preload("res://assets/parcel/animations/seven.tres")
const HOME := preload("res://assets/parcel/art/home.png")
const WORKS := preload("res://assets/parcel/art/works.png")
const SEWER := preload("res://assets/parcel/art/sewer.png")
const PLANT := preload("res://assets/parcel/art/plant.png")
const ALLEY := preload("res://assets/parcel/art/alley.png")
const BEDROOM := preload("res://assets/parcel/art/bedroom.png")
const LETTERS := preload("res://assets/parcel/art/letters.png")

# Horizontal sheets: texture, untrimmed cell size, anchor.
const TILES := {
	&"address": [preload("res://assets/parcel/art/address.png"), Vector2(32, 48), Vector2(16, 48)],
	&"aim": [preload("res://assets/parcel/art/aim.png"), Vector2(20, 20), Vector2(10, 10)],
	&"bin": [preload("res://assets/parcel/art/bin.png"), Vector2(20, 20), Vector2(10, 10)],
	&"chute": [preload("res://assets/parcel/art/chute.png"), Vector2(24, 24), Vector2(12, 24)],
	&"clerk": [preload("res://assets/parcel/art/clerk.png"), Vector2(16, 24), Vector2(8, 24)],
	&"exit": [preload("res://assets/parcel/art/exit.png"), Vector2(16, 16), Vector2(8, 16)],
	&"hard_hat": [preload("res://assets/parcel/art/hard_hat.png"), Vector2(80, 16), Vector2(40, 16)],
	&"locker": [preload("res://assets/parcel/art/locker.png"), Vector2(24, 24), Vector2(12, 12)],
	&"pad": [preload("res://assets/parcel/art/pad.png"), Vector2(20, 20), Vector2(10, 10)],
	&"pane": [preload("res://assets/parcel/art/pane.png"), Vector2(16, 16), Vector2.ZERO],
	&"pipe": [preload("res://assets/parcel/art/pipe.png"), Vector2(16, 16), Vector2(8, 8)],
	&"port": [preload("res://assets/parcel/art/port.png"), Vector2(24, 24), Vector2(12, 12)],
	&"rail": [preload("res://assets/parcel/art/rail.png"), Vector2(16, 8), Vector2.ZERO],
	&"rack": [preload("res://assets/parcel/art/rack.png"), Vector2(20, 20), Vector2(10, 10)],
	&"slip": [preload("res://assets/parcel/art/slip.png"), Vector2(96, 12), Vector2(48, 6)],
	&"soles": [preload("res://assets/parcel/art/soles.png"), Vector2(24, 6), Vector2(12, 3)],
	&"steel": [preload("res://assets/parcel/art/steel.png"), Vector2(16, 16), Vector2.ZERO],
	&"stripe_gate": [preload("res://assets/parcel/art/stripe_gate.png"), Vector2(24, 24), Vector2(12, 12)],
	&"ticket": [preload("res://assets/parcel/art/ticket.png"), Vector2(12, 8), Vector2(6, 4)],
	&"tray": [preload("res://assets/parcel/art/tray.png"), Vector2(16, 8), Vector2.ZERO],
}

var _hero: AnimatedSprite2D
var _overlay: Node2D
var _layout: Dictionary = {}
var _snapshot: Dictionary = {}
var _preview: Dictionary = {}
var _attempt_id: Variant
var _level_id := ""
var _gift: Dictionary = {}
var _tick := 0
var _reduced_motion := false
var _event_tick := -1
var _event_sequence := -1
var _launch_tick := -1
var _land_tick := -1
var _dock_loaded: Variant
var _breaks: Dictionary = {}
var _outlet_releases: Dictionary[int, int] = {}


func _ready() -> void:
	_setup()


## Supply the current immutable layout and resolved view; keep this node at the 320x180 origin.
func present(layout: Dictionary, snapshot: Dictionary, preview: Dictionary, events: Array,
		reduced_motion: bool) -> void:
	_setup()
	var attempt_id: Variant = snapshot.get("attempt_id")
	var level_id := str(snapshot.get("level_id", layout.get("id", "")))
	if attempt_id != _attempt_id or level_id != _level_id:
		_attempt_id = attempt_id
		_level_id = level_id
		_event_tick = -1
		_event_sequence = -1
		_launch_tick = -1
		_land_tick = -1
		_dock_loaded = null
		_breaks.clear()
		_outlet_releases.clear()
	_layout = layout
	_snapshot = snapshot.duplicate(true)
	_gift = _snapshot.get("gift", _layout.get("gift", {}))
	_preview = preview.duplicate()
	_tick = int(snapshot.get("tick", 0))
	_reduced_motion = reduced_motion
	_consume_events(events)
	_present_hero()
	queue_redraw()
	_overlay.queue_redraw()


func _setup() -> void:
	if _hero != null:
		return
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hero = AnimatedSprite2D.new()
	_hero.name = &"Milo"
	_hero.sprite_frames = MILO
	_hero.centered = false
	_hero.offset = -FOOT_PIVOT
	_hero.hide()
	add_child(_hero)
	_overlay = Node2D.new()
	_overlay.name = &"AimOverlay"
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)


func _consume_events(events: Array) -> void:
	var boxes: Dictionary = _snapshot.get("boxes", {})
	for item in events:
		if not (item is Dictionary):
			continue
		var event: Dictionary = item
		if event.get("attempt_id") != _attempt_id:
			continue
		var tick := int(event.get("simulation_tick", -1))
		var sequence := int(event.get("sequence", -1))
		if tick < 0 or tick > _tick or tick < _event_tick:
			continue
		if tick == _event_tick and sequence <= _event_sequence:
			continue
		_event_tick = tick
		_event_sequence = sequence
		match str(event.get("kind", "")):
			"launch":
				_launch_tick = tick
				var id := str(event.get("box_id", ""))
				var box: Dictionary = boxes.get(id, {})
				if not id.is_empty() and not _breaks.has(id):
					_breaks[id] = {
						"tick": tick,
						"center": _point(event.get("center", box.get("center", Vector2.ZERO))),
						"foot": _point(event.get("foot", _snapshot.get("foot", Vector2.ZERO))),
					}
			"land":
				_land_tick = tick
			"dock":
				_dock_loaded = event.get("loaded")
			"deliver":
				_outlet_releases[int(event.get("pipe_index", -1))] = tick


func _present_hero() -> void:
	_hero.visible = not _gift.is_empty() or _snapshot.has("foot")
	if not _hero.visible:
		return
	if not _gift.is_empty():
		var milo := _point(_gift["milo"])
		var faces_left := _point(_gift["friend"]).x < milo.x
		if _hero.sprite_frames != OFFER:
			_hero.sprite_frames = OFFER
		_hero.position = _pixel(milo)
		_pose(&"look_left" if faces_left else &"offer_right")
		return
	if _hero.sprite_frames != MILO:
		_hero.sprite_frames = MILO
	_hero.position = _pixel(_point(_snapshot["foot"]))
	match str(_snapshot.get("phase", "ready")):
		"ready":
			_pose(&"ready")
			return
		"clear":
			_pose(&"stop")
			return
	match str(_snapshot.get("motion", "ground")):
		"rise":
			var age := _tick - _launch_tick if _launch_tick >= 0 else 2
			_pose(&"seq_jump", _frame_at_tick(MILO, &"seq_jump", age, true))
		"descent":
			_pose(&"seq_descent")
		"fall":
			_pose(&"seq_step_off")
		_:
			var recovery := -1
			if _land_tick >= 0 and _land_tick > _launch_tick:
				recovery = _frame_at_tick(MILO, &"seq_recover", _tick - _land_tick)
			if recovery >= 0:
				_pose(&"seq_recover", recovery)
			else:
				var distance := float(_snapshot.get("supported_distance", 0.0))
				_pose(&"seq_stride", posmod(floori(distance / 3.0), 4))


func _pose(animation: StringName, frame: int = 0) -> void:
	_hero.animation = animation
	_hero.set_frame_and_progress(frame, 0.0)


func _draw() -> void:
	if _layout.is_empty():
		return
	_draw_backdrop()
	if _level_id == "L01":
		_cell(&"address", 0, Vector2(18, 112))
		_cell(&"address", 1, Vector2(109, 146))
	elif _level_id == "L04":
		_cell(&"hard_hat", 0, Vector2(188, 39))
		_cell(&"hard_hat", 1, Vector2(253, 96))
	if _layout.has("glass_x"):
		_draw_pane(int(_layout["glass_x"]))
	var pipes: Array = _snapshot.get("pipes", _layout.get("pipes", []))
	var inlets: Array = _layout.get("pipes", [])
	for i in pipes.size():
		_draw_pipe_run(pipes[i], inlets[i] if i < inlets.size() else {})
	_draw_decks()
	if _layout.get("exit") != null:
		_cell(&"exit", int(_snapshot.get("phase") == "clear"), _point(_layout["exit"]))
	if not _gift.is_empty():
		_draw_gift_target()

	var boxes: Dictionary = _snapshot.get("boxes", {})
	if _layout.has("bin"):
		_draw_bin(_point(_layout["bin"]), _has_box_state(boxes, "binned"))
	_draw_supplies(boxes)
	var tray_spec: Dictionary = _layout.get("tray", {})
	var tray: Dictionary = _snapshot.get("tray", {})
	var pads: Array = tray_spec.get("pads", [])
	var tray_phase := str(tray.get("phase", "idle"))
	var has_rail := not pads.is_empty()
	var dock_center := Vector2.ZERO
	if has_rail:
		var pad := _point(pads[0])
		dock_center = Vector2(float(tray_spec["dock_x"]), pad.y)
		_draw_rail(pads, dock_center, tray_phase, tray)
	for i in pipes.size():
		_draw_pipe_ports(i, pipes[i], inlets[i] if i < inlets.size() else {})
	for id in boxes:
		var box: Dictionary = boxes[id]
		var state := str(box.get("state", ""))
		if state in GRIPPABLE or state in ["filed", "accepted"]:
			_draw_case(str(id), _point(box["center"]))
	for pipe: Dictionary in pipes:
		if pipe.get("mode") == "file":
			_draw_pipe_file(_point(pipe["to"]), boxes)
	if has_rail:
		_draw_locker(dock_center, tray_phase, tray)
	if not _gift.is_empty():
		var friend := _point(_gift["friend"])
		draw_texture(FRIEND.get_frame_texture(&"at_sill", 0), _pixel(friend) - FOOT_PIVOT)
		if _snapshot.get("phase") != "clear":
			_cell(&"soles", 0, friend)
	_draw_breaks()


func _draw_backdrop() -> void:
	if BiomeScenery.paint(self, _layout):
		return
	var fallback := "home" if _level_id == "L01" else "works"
	var texture: Texture2D
	match str(_layout.get("zone", fallback)):
		"home": texture = HOME
		"sewer": texture = SEWER
		"plant": texture = PLANT
		"return": texture = ALLEY
		"bedroom": texture = BEDROOM
		_: texture = WORKS
	draw_texture(texture, Vector2.ZERO)


func _draw_decks() -> void:
	var wrong_y := float(_layout.get("wrong_y", INF))
	for deck in _layout.get("decks", []):
		var start := int(deck[0])
		var end := int(deck[1])
		var y := int(deck[2])
		var wrong := y == wrong_y
		for x in range(start, end, 16):
			var width := mini(end - x, 16)
			var frame := 0 if x == start else 1
			if x + width == end and end < LOGICAL_SIZE.x:
				frame = 3 if x == start else 2
			_cell(&"steel", frame, Vector2(x, y), Vector2(width, 16), null,
					Color("#a28aaf") if wrong else Color.WHITE)
		if wrong:
			draw_rect(Rect2(start, y, end - start, 3), RECEIPT_INK)
			for x in range(start, end, 6):
				draw_rect(Rect2(x, y, mini(3, end - x), 2), BYPASS_INK)
			if end - start >= 40:
				_badge("BYPASS", Vector2(end - 38, y + 5), BYPASS_INK)


func _draw_pane(x: int) -> void:
	for y in range(0, LOGICAL_SIZE.y, 16):
		_cell(&"pane", 0, Vector2(x, y), Vector2(16, mini(16, LOGICAL_SIZE.y - y)))
	var sign := Vector2(x + 5, 6)
	draw_rect(Rect2(sign - Vector2(2, 1), Vector2(64, 10)), RECEIPT_INK)
	_print_pixels("HAND LIMIT", sign, SIGN_INK)


func _draw_pipe_run(pipe: Dictionary, spec: Dictionary) -> void:
	var center := _pixel(_point(pipe.get("center", pipe.get("at"))))
	var outlet := _pixel(_point(pipe["to"]))
	var marks: Array = ROUTES[pipe["mode"]]
	var ink: Color = marks[1]
	var count: int = marks[2]
	var lane := minf(center.y, outlet.y) - (30 if pipe["mode"] == "file" else 18)
	if pipe["mode"] == "drop" and outlet.y - center.y >= 28:
		lane = center.y + 18
	var wrong_y := float(_layout.get("wrong_y", INF))
	if lane >= wrong_y - 5 and lane < wrong_y + 20:
		lane = wrong_y - 8
	lane = maxf(lane, 8)
	var a := Vector2(center.x, lane)
	var b := Vector2(outlet.x, lane)
	var run := PackedVector2Array([center, a, b, outlet])
	draw_polyline(run, RECEIPT_INK, 8)
	draw_polyline(run, ink.darkened(0.55), 4)
	for i in range(1, run.size()):
		var start := run[i - 1]
		var segment := run[i] - start
		var step := segment.sign()
		var cut := Vector2(1, 4) if step.x != 0.0 else Vector2(4, 1)
		var offset := Vector2(0, -2) if step.x != 0.0 else Vector2(-2, 0)
		for p in range(9, int(segment.length()) - 8, 18):
			for j in count:
				draw_rect(Rect2(start + step * (p + 2 * j) + offset, cut), ink.darkened(0.18))
	var due := int(pipe.get("due", -1))
	if str(pipe.get("cargo", "")) != "" and int(spec.get("not_before", 0)) == 0:
		var delay := maxi(int(spec.get("delay", 1)), 1)
		var progress := 0.5 if _reduced_motion else clampf(1.0 - float(due - _tick) / delay, 0.0, 1.0)
		draw_rect(Rect2(_pixel(a.lerp(b, progress)) - Vector2(2, 2), Vector2(4, 4)), ink)


func _draw_pipe_ports(index: int, pipe: Dictionary, spec: Dictionary) -> void:
	var center := _point(pipe.get("center", pipe.get("at")))
	var outlet := _point(pipe["to"])
	var mode := str(pipe["mode"])
	var marks: Array = ROUTES[mode]
	var caption: String = marks[0]
	var ink: Color = marks[1]
	var count: int = marks[2]
	var cargo := str(pipe.get("cargo", ""))
	var released := _tick - int(_outlet_releases.get(index, -100)) < 12
	_cell(&"port", 0 if mode == "rack" else 2, center)
	_pipe_pips(center + Vector2(0, -11), count, ink)
	if not cargo.is_empty():
		_cell(&"port", 4, center)
	_badge(caption, center - Vector2(caption.length() * 3, 24), ink)

	match mode:
		"rack":
			var collar := outlet + Vector2(signf(center.x - outlet.x) * 13, 0)
			_cell(&"pipe", 2, collar)
			_pipe_pips(collar + Vector2(0, -8), count, ink)
		"drop":
			if int(spec.get("not_before", 0)) > 0:
				var chamber := outlet - Vector2(0, 24)
				draw_rect(Rect2(_pixel(chamber) - Vector2(9, 8), Vector2(18, 19)),
						RECEIPT_INK)
				if not cargo.is_empty():
					_draw_case(cargo, chamber)
				_cell(&"stripe_gate", 2 if released else int(not cargo.is_empty()), chamber)
			_cell(&"port", 3, outlet)
			_pipe_pips(outlet + Vector2(0, -9), count, SIGN_INK if released else ink)


func _pipe_pips(at: Vector2, count: int, ink: Color) -> void:
	var origin := _pixel(at) - Vector2(2 * count, 1)
	draw_rect(Rect2(origin, Vector2(4 * count + 1, 4)), RECEIPT_INK)
	for i in count:
		draw_rect(Rect2(origin + Vector2(1 + i * 4, 1), Vector2(3, 2)), ink)


func _draw_pipe_file(outlet: Vector2, boxes: Dictionary) -> void:
	var loaded := false
	for box: Dictionary in boxes.values():
		if box["state"] == "filed" and _point(box["center"]) == outlet:
			loaded = true
			break
	_cell(&"locker", int(loaded), outlet)
	_pipe_pips(outlet + Vector2(0, -10), 3, ROUTES["file"][1])
	_badge("FILED" if loaded else "FILE", outlet + Vector2(13, -4), ROUTES["file"][1])


func _draw_bin(center: Vector2, received: bool) -> void:
	_cell(&"bin", int(received), center)
	if received and _level_id == "L13":
		var receipt := Vector2(clampf(center.x + 26, 48, LOGICAL_SIZE.x - 48), center.y + 19)
		_cell(&"slip", 0, receipt)
		_print_pixels("SAMPLE DECLINED", receipt - Vector2(45, 4), RECEIPT_INK)
	else:
		var caption := "RETURNED" if received else "BIN"
		_badge(caption, center + Vector2(12, -4), SIGN_INK)


func _draw_gift_target() -> void:
	if _snapshot.get("phase") == "clear":
		return
	var accept: Variant = _gift["accept"]
	var target: Rect2
	if accept is Array:
		var top_left := _point(accept)
		target = Rect2(top_left, Vector2(float(accept[2]), float(accept[3])) - top_left)
	else:
		target = Rect2(accept)
	var inside := bool(_preview.get("allowed", false)) and _preview.has("requested") \
			and target.has_point(_point(_preview["requested"]))
	var ink := SIGN_INK if inside else GIFT_INK
	draw_rect(target, Color(0.16, 0.13, 0.19, 0.46 if inside else 0.28))
	var left := int(target.position.x)
	var top := int(target.position.y)
	var right := int(target.end.x)
	var bottom := int(target.end.y)
	# Solid included edges; dotted excluded edges, kept inside the actual pixel region.
	draw_rect(Rect2(left, top, right - left, 1), ink)
	draw_rect(Rect2(left, top, 1, bottom - top), ink)
	for x in range(left + 3, right, 4):
		draw_rect(Rect2(x, bottom - 1, mini(2, right - x), 1), ink)
	for y in range(top + 3, bottom, 4):
		draw_rect(Rect2(right - 1, y, 1, mini(2, bottom - y)), ink)
	if bottom <= LOGICAL_SIZE.y - 12:
		_badge("GIFT", Vector2(target.get_center().x - 12, bottom + 2), ink)


func _draw_supplies(boxes: Dictionary) -> void:
	var supplies: Dictionary = _layout.get("boxes", {})
	var racks: Dictionary[Vector2, int] = {}
	for id in supplies:
		var definition: Array = supplies[id]
		var box: Dictionary = boxes.get(id, {})
		var state := str(box.get("state", ""))
		var origin := Vector2(float(definition[1]), float(definition[2]))
		match str(definition[0]):
			"rack", "reserve":
				var frame := 0 if state == "rack" else 1
				racks[origin] = 2 if state == "reserve" or racks.get(origin) == 2 \
						else mini(frame, racks.get(origin, 1))
			"timed":
				var pending := state == "timed"
				var housing := Vector2(origin.x, maxf(24, origin.y - 70))
				_cell(&"chute", 0 if pending else 3, housing)
				if pending:
					var until_dispatch := int(box.get("at", definition[3])) - _tick
					if until_dispatch >= 0 and until_dispatch <= 36:
						_cell(&"chute", 1, _point(box.get("center", origin)) + Vector2(0, 12))
			"gift":
				_cell(&"chute", 2 if state == "gift" else 3, origin - Vector2(0, 17))
				if state == "gift":
					_cell(&"chute", 1, origin + Vector2(0, 12))
	for origin in racks:
		_cell(&"rack", racks[origin], origin)


func _draw_rail(pads: Array, dock: Vector2, phase: String, tray: Dictionary) -> void:
	var start := int(_point(pads[0]).x) - 8
	for point in pads:
		start = mini(start, int(_point(point).x) - 8)
	var end := int(dock.x) + 8
	for x in range(start, end, 16):
		var width := mini(end - x, 16)
		var frame := 0 if x == start else 1
		if x + width == end:
			frame = 2
		_cell(&"rail", frame, Vector2(x, dock.y + 11), Vector2(width, 8))
	for point in pads:
		_cell(&"pad", int(phase != "idle"), _point(point))
	_cell(&"ticket", int(phase != "idle"), dock + Vector2(0, 20))
	if phase == "moving" or phase == "docked":
		var center := _point(tray.get("center", dock))
		_cell(&"tray", 0, center + Vector2(-16, 8))
		_cell(&"tray", 2, center + Vector2(0, 8))


func _draw_locker(dock: Vector2, phase: String, tray: Dictionary) -> void:
	var arrived := phase == "docked"
	var loaded := bool(tray.get("loaded", false) if _dock_loaded == null else _dock_loaded)
	var frame := 0
	if arrived:
		frame = 1 if loaded else 2
	_cell(&"locker", frame, dock)
	_cell(&"clerk", 0 if not arrived else (2 if loaded else 1), dock + Vector2(28, 21))
	if not arrived:
		return
	if loaded:
		var center := dock + Vector2(1, 42)
		_cell(&"slip", 0, center)
		_print_pixels("PARCEL SAFE", center - Vector2(33, 4), RECEIPT_INK)
	else:
		var stamp := dock + Vector2(-7, 37)
		draw_rect(Rect2(stamp - Vector2(2, 1), Vector2(34, 10)), RECEIPT_INK)
		_print_pixels("EMPTY", stamp, SIGN_INK)


func _draw_case(id: String, center: Vector2) -> void:
	var texture: Texture2D = WOOD.get_frame_texture(&"whole", 0)
	match _case_skin(id):
		"seven":
			texture = SEVEN.get_frame_texture(&"packed", 0)
		"patched":
			texture = SEVEN.get_frame_texture(&"patched", 0)
	draw_texture(texture, _pixel(center) - CASE_PIVOT)


func _draw_breaks() -> void:
	for id in _breaks:
		var split: Dictionary = _breaks[id]
		var frame := _frame_at_tick(WOOD, &"seq_break", _tick - int(split["tick"]))
		if frame < 0:
			continue
		if _reduced_motion:
			frame = mini(frame, 1)
		var texture: Texture2D = WOOD.get_frame_texture(&"seq_break", frame)
		if frame == 0:
			match _case_skin(str(id)):
				"seven":
					texture = SEVEN.get_frame_texture(&"split", 0)
				"patched":
					texture = SEVEN.get_frame_texture(&"split_patched", 0)
		var center: Vector2 = split["center"]
		draw_texture(texture, _pixel(center) - CASE_PIVOT)
		if frame == 0:
			# Put the first notch at the resolved shoe seam, not at the pointer or box center.
			var foot: Vector2 = split["foot"]
			var toe := _pixel(foot) + Vector2(6 if foot.x <= center.x else -6, -1)
			var corner := _pixel(center) - CASE_PIVOT
			var notch := toe.clamp(corner, corner + Vector2(15, 15))
			draw_rect(Rect2(notch, Vector2.ONE), RECEIPT_INK)
			if not _level_id in ["L01", "L04", "L05", "L06"]:
				_cell(&"soles", 0, foot)


func _draw_overlay() -> void:
	var boxes: Dictionary = _snapshot.get("boxes", {})
	var held := str(_snapshot.get("held", ""))
	if held.is_empty():
		for id in boxes:
			var box: Dictionary = boxes[id]
			if str(box.get("state", "")) in GRIPPABLE:
				var center := _point(box["center"])
				# The exact center controls the visible grip; 231.5 may draw at x232.
				if Rect2(Vector2.ZERO, Vector2(LOGICAL_SIZE)).has_point(center) \
						and center.x < float(_layout.get("glass_x", LOGICAL_SIZE.x)):
					_cell(&"aim", 0, center, Vector2.ZERO, _overlay)
		return
	var held_box: Dictionary = boxes.get(held, {})
	if str(_preview.get("held", "")) != held or not _preview.has("requested"):
		if held_box.has("center"):
			_cell(&"aim", 2, _point(held_box["center"]), Vector2.ZERO, _overlay)
		return
	var requested := _point(_preview["requested"])
	var allowed := bool(_preview.get("allowed", false))
	var aim_center := _point(_preview.get("center", requested)) if allowed else requested
	_cell(&"aim", 1, requested, Vector2.ZERO, _overlay)
	_cell(&"aim", 2 if allowed else 3, aim_center, Vector2.ZERO, _overlay)


func _case_skin(id: String) -> String:
	var skins: Dictionary = _layout.get("skins", {})
	var story_case := id == "B1" and not _gift.is_empty()
	var skin := str(skins.get(id, "seven" if id == "B1" and (_level_id == "L01" or story_case) else "wood"))
	return "patched" if story_case and skin == "seven" else skin


func _cell(sheet: StringName, frame: int, anchor: Vector2, clip: Vector2 = Vector2.ZERO,
		canvas: CanvasItem = null, ink: Color = Color.WHITE) -> void:
	var entry: Array = TILES[sheet]
	var cell_size: Vector2 = entry[1]
	var pivot: Vector2 = entry[2]
	var size := cell_size if clip == Vector2.ZERO else clip
	var target: CanvasItem = self if canvas == null else canvas
	target.draw_texture_rect_region(entry[0], Rect2(_pixel(anchor) - pivot, size),
			Rect2(Vector2(frame * cell_size.x, 0), size), ink)


func _badge(message: String, at: Vector2, ink: Color) -> void:
	var width := message.length() * 6
	var top_left := _pixel(at).clamp(Vector2(2, 1),
			Vector2(LOGICAL_SIZE.x - width - 2, LOGICAL_SIZE.y - 9))
	draw_rect(Rect2(top_left - Vector2(2, 1), Vector2(width + 4, 10)), RECEIPT_INK)
	_print_pixels(message, top_left, ink)


func _print_pixels(message: String, top_left: Vector2, ink: Color) -> void:
	for i in range(message.length()):
		var glyph := message.unicode_at(i) - 32
		var source := Vector2((glyph % 16) * 6, floori(glyph / 16.0) * 8)
		draw_texture_rect_region(LETTERS, Rect2(_pixel(top_left) + Vector2(6 * i, 0), Vector2(6, 8)),
				Rect2(source, Vector2(6, 8)), ink)


static func _frame_at_tick(frames: SpriteFrames, animation: StringName, age: int,
		hold_last: bool = false) -> int:
	var remaining := float(age)
	var count := frames.get_frame_count(animation)
	for frame in range(count):
		remaining -= frames.get_frame_duration(animation, frame)
		if remaining < 0.0:
			return frame
	return count - 1 if hold_last else -1


static func _point(value: Variant) -> Vector2:
	if value is Array:
		return Vector2(float(value[0]), float(value[1]))
	return Vector2(value)


static func _pixel(point: Vector2) -> Vector2:
	return Vector2(floorf(point.x + 0.5), floorf(point.y + 0.5))


static func _has_box_state(boxes: Dictionary, state: String) -> bool:
	for box: Dictionary in boxes.values():
		if box["state"] == state:
			return true
	return false
