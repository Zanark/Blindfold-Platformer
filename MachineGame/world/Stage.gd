extends Node2D

const Rig = preload("res://simulation/TowerRig.gd")
const Path = preload("res://simulation/DeckPath.gd")
const People = preload("res://art/People.gd")
const SIZE := Vector2i(320, 200)
const PHONE_FIELD := Vector2i(214, 244)
const DECK := int(Rig.DECK)
const JIB := Vector2i(46, 315)
const INK := Color("#1c1d35")
const SHADE := Color("#39405a")
const STEEL := Color("#637c93")
const EDGE := Color("#a7c5cd")
const LIGHT := Color("#fff1c9")
const GOLD := Color("#ffcb4b")
const SOCK := Color("#f5ff3c")
const RUST := Color("#b65c3d")
const STOP := Color("#ff675c")
const MINT := Color("#63f3d1")
const PLATFORM_TILE := Rect2i(48, -48, 224, 200)
const PLATFORM_RAIL := Rect2i(48, -48, 224, 144)
const PLATFORM_DECK := Rect2i(48, DECK, 224, 24)
const FIXED_RAILS := ["home", "works", "market", "roof", "bedroom"]
const RESCUE_TEAL := Color("#246e76")
const RESCUE_DROP := Vector2i(0, 7)
const RESCUE_CATCH := 0.28
const RESCUE_LIFT := 0.37
const RESCUE_SETTLED := 0.94
const ENAMEL := {
	"home": Color("#ffc052"), "works": Color("#ffaf37"), "sewer": Color("#78d1b8"),
	"plant": Color("#df8774"), "return": Color("#91c7e2"), "market": Color("#e87561"),
	"roof": Color("#a9b5e3"), "garden": Color("#95c57b"), "bedroom": Color("#f4ac8d"),
}

var _depth := preload("res://world/HarborDepth.gd").new()
var _people := People.new()
var _rescue := Node2D.new()
var _cache_platforms := false
var _platforms: Dictionary[int, PlatformTile] = {}
var _pen: CanvasItem = self
var _room: Dictionary = {}
var _state: Dictionary = {}
var _waiting: Array[Dictionary] = []
var _extent := SIZE
var _origin := Vector2i.ZERO
var _camera := Vector2i.ZERO
var _foot := Vector2i.ZERO
var _step := Vector2i.ZERO
var _offset := Vector2i.ZERO
var _tower := false
var _still := false
var _robots := false
var _foreman := false
var _beat := 0
var _taps := Vector3i.ZERO
var _entry := 0.0
var _mast := 0
var _booth := Vector2i.ZERO
var _paint := GOLD
var _rescue_progress := 0.0
var _rescue_fall := Vector2i.ZERO
var _rescue_start := Vector2i.ZERO


class PlatformTile extends SubViewport:
	var painter := Node2D.new()
	var key: Array = []
	var holes: Array[Vector2] = []
	var rail := false
	var deck := false
	var rail_y := 0
	var rail_zone := ""

	func _init() -> void:
		size = PLATFORM_TILE.size
		disable_3d = true
		transparent_bg = true
		render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(painter)


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_depth)
	# Keep the catch in front of the harbor's foreground cutouts.
	_rescue.z_index = 2
	_rescue.hide()
	_rescue.draw.connect(_draw_rescue)
	add_child(_rescue)


func cache_scenery() -> void:
	_depth.cache_scenery = true
	_cache_platforms = true


static func field_size(view: Vector2, tower := false, pitch := 0) -> Vector2i:
	var minimum := PHONE_FIELD if tower else SIZE
	if view.x <= 0 or view.y <= 0:
		return minimum
	if tower and pitch != 0 and view.y >= view.x * 1.5:
		# Show the receiving deck as well as the active one above the visor.
		# Its apron occupies at most 35% of the screen width, including margins.
		var above := 185 if pitch > 0 else 78
		minimum.y = ceili((above + absi(pitch) + 24) / (1.0 - 0.35 * view.aspect()))
	var scale_factor := minf(view.x / minimum.x, view.y / minimum.y)
	return Vector2i((view / scale_factor).round())


static func field_origin(extent: Vector2i, pitch := 0) -> Vector2i:
	var deck := roundi(extent.y * (0.55 if extent.y > extent.x else 0.62))
	if pitch != 0 and extent.y > extent.x:
		# Frame the next walk, not an equal amount of empty air above and below.
		var bottom := extent.y - ceili(extent.x * 0.35) - 24
		var headroom := minf(bottom, absf(pitch) + 78.0)
		var descent := clampf(bottom - pitch, 185, maxf(185, extent.y * 0.5))
		deck = roundi(lerpf(deck, headroom if pitch < 0 else descent, smoothstep(314, 407, extent.y)))
	return Vector2i((extent.x - SIZE.x) >> 1, deck - DECK)


func present(room: Dictionary, state: Dictionary, reduced: bool, robots := false) -> Vector2i:
	_rescue.hide()
	if _room.get("floors") != room.floors:
		_waiting.clear()
		for landing: Dictionary in room.floors:
			var rig := Rig.new(landing)
			_waiting.append({"pivot": rig.pivot, "hook": rig.hook, "line": rig.line,
				"center": rig.beam(), "block": "hooked", "cable": rig.cable, "tray": 0.0})
	_room = room
	_state = state
	_tower = room.floors[0].crane.has("rise")
	_robots = robots or room.get("robots", false)
	_foreman = not _robots and (room.zone in ["home", "works"] or room.id == "L18")
	_still = reduced
	_beat = 0 if reduced else (int(state.tick) >> 4) % 2
	if state.phase != "clear":
		_taps = Vector3i.ZERO
		_entry = 0.0
	_paint = ENAMEL[room.zone]
	_mast = 256 if _tower else 295
	_extent = Vector2i(get_viewport_rect().size) if is_inside_tree() else (PHONE_FIELD if _tower else SIZE)
	var anchor := field_origin(_extent, room.pitch)
	_origin = anchor
	# Ease the last ride back toward the deck we just left. There is no
	# next floor to frame, and looking past the tower wastes half the screen.
	var last_row: int = room.floors.size() - (2 if room.get("paired", false) else 1)
	if _tower and last_row > 0 and state.floor_index >= last_row - 1:
		var weight: float = 1.0 if state.floor_index >= last_row else state.lift
		_origin.y = roundi(lerpf(anchor.y, field_origin(_extent, -room.pitch).y, weight))
	_step = Vector2i(room.get("run", 0), room.pitch)
	var travel := Vector2(state.get("travel_x", 0.0), state.travel_y)
	var pan := Vector2i(travel.round())
	_camera = _origin - pan
	# Snap the relative motion once, so rider and car never judder against the pan.
	_foot = pan + Vector2i((state.foot - travel).round())
	var next := mini(state.floor_index + 1, room.floors.size() - 1)
	var rail_y := roundi(lerpf(state.pivot.y, _waiting[next].pivot.y, state.lift))
	_booth = Vector2i(_mast - (7 if _tower else 17), rail_y + 28)
	if _step.x != 0 and not _still:
		_booth.x -= signi(_step.x) * roundi(8 * sin(TAU * state.lift))
	_depth.present(room, state, _extent, anchor, _camera, reduced)
	if _cache_platforms and _tower and is_inside_tree():
		_prepare_platforms()
	queue_redraw()
	return _origin


func present_rescue(progress: float, from_world: Vector2, start_world: Vector2) -> void:
	_rescue_progress = 1.0 if _still else clampf(progress, 0.0, 1.0)
	# Frame the whole sling and leave a few pixels for the final drop into it.
	var lo := Vector2(21, 74)
	var hi := Vector2(_extent) - Vector2(21, 9)
	var camera := Vector2(_camera)
	_rescue_fall = Vector2i((from_world + camera).clamp(lo, hi - Vector2(RESCUE_DROP)).round())
	_rescue_start = Vector2i((start_world + camera).clamp(lo, hi).round())
	if not _rescue.visible:
		_rescue.show()
		queue_redraw()
	_rescue.queue_redraw()


# The walker is in world space. Cable and beam coordinates belong to their landing.
func _floor_origin(index: int) -> Vector2i:
	return _camera + Path.offset(_room, index)


func dialogue_anchors() -> Dictionary:
	var size := Vector2(_extent)
	return {"kai": Vector2(_origin + _booth + Vector2i(-18, -16)) / size,
		"milo": Vector2(_camera + _foot) / size}


func _live(index: int) -> Dictionary:
	if index == _state.floor_index:
		return _state
	return _state.departed[index] if index < _state.floor_index else _waiting[index]


func _floor_visible(at: Vector2i) -> bool:
	return at.y >= -190 and at.y <= _extent.y + 72 \
		and at.x >= -SIZE.x - 32 and at.x <= _extent.x + 32


func _prepare_platforms() -> void:
	var fixed_rail: bool = _room.zone in FIXED_RAILS or (_room.zone == "return" and _room.id == "L18")
	for i in _room.floors.size():
		if not _floor_visible(_floor_origin(i)):
			continue
		var landing: Dictionary = _room.floors[i]
		var y := roundi(_live(i).pivot.y)
		var cache_rail := fixed_rail and y >= 2 and y <= 85
		var key := [_room.zone, y if cache_rail else null, landing.gap,
			landing.get("cuts"), landing.get("leap"), landing.get("tray")]
		var tile: PlatformTile = _platforms.get(i)
		if tile != null and tile.key == key:
			continue
		var holes := _holes(landing)
		var cache_deck := not holes.any(func(hole: Vector2) -> bool: return int(hole.x) > 249)
		if tile == null:
			tile = PlatformTile.new()
			tile.painter.draw.connect(_bake_platform.bind(tile))
			add_child(tile)
			_platforms[i] = tile
		tile.key = key.duplicate(true)
		tile.holes = holes
		tile.rail = cache_rail
		tile.deck = cache_deck
		tile.rail_y = y
		tile.rail_zone = _room.zone
		tile.painter.queue_redraw()
		tile.render_target_update_mode = SubViewport.UPDATE_ONCE


func _bake_platform(tile: PlatformTile) -> void:
	# Keep moving hardware between the same opaque layers.
	if not _tower or tile.rail_zone != _room.zone \
			or (tile.rail and tile.rail_zone == "return" and _room.id != "L18"):
		tile.key.clear()
		return
	var offset := _offset
	_pen = tile.painter
	_at(-PLATFORM_TILE.position)
	if tile.rail:
		_rail({"pivot": Vector2(0, tile.rail_y), "cable": 0})
	if tile.deck:
		_deck(tile.holes)
	_pen = self
	_offset = offset


func _platform_slice(tile: PlatformTile, area: Rect2i) -> void:
	draw_texture_rect_region(tile.get_texture(), Rect2(area),
		Rect2(area.position - PLATFORM_TILE.position, area.size))


func hook_on_field() -> Vector2:
	return Vector2(_floor_origin(_state.floor_index)) + _state.hook


func beam_on_field() -> Vector2:
	return Vector2(_floor_origin(_state.floor_index)) + _state.center


func through_door(progress: float, taps: Vector3i) -> void:
	_entry = progress
	_taps = taps
	queue_redraw()


func doorway_center() -> Vector2:
	return Vector2(_camera + _foot - Vector2i(0, 15)) / Vector2(_extent)


func _draw() -> void:
	if _room.is_empty():
		return
	var floors: Array = _room.floors
	var focus := int(_state.floor_index)
	_at(_origin)
	_story_details()
	_at(_camera)
	if _tower:
		var spans := [0]
		if _room.get("paired", false):
			spans.append(Path.span(_room))
		for column: int in spans:
			_column(column + _mast, -_camera.y, _extent.y - _camera.y)
			_box(column + 57, -_camera.y, 3, _extent.y, SHADE)
			_box(column + 59, -_camera.y, 1, _extent.y, STEEL)
		for i in range(floors.size() - 1):
			if Path.link(_room, i) != "belt":
				_lift_track(i, floors[i], floors[i + 1])
	elif _step.x != 0:
		for i in range(floors.size() - 1):
			var seam := maxi(i * _step.x, (i + 1) * _step.x)
			if seam + _camera.x >= -72 and seam + _camera.x < _extent.x + 72:
				_join_jibs(seam)
	for i in floors.size():
		var at := _floor_origin(i)
		if not _floor_visible(at):
			continue
		_at(at)
		var live := _live(i)
		var landing: Dictionary = floors[i]
		var tile: PlatformTile = _platforms.get(i) if _cache_platforms and _tower else null
		_inner_bank(roundi(live.pivot.y))
		if tile != null and tile.rail:
			_platform_slice(tile, PLATFORM_RAIL)
		else:
			_rail(live)
		if landing.get("draft", 0) != 0:
			_windsock(roundi(live.pivot.y), landing.draft)
		if i == floors.size() - 1:
			_at(at + Vector2i(0, int(landing.get("exit_y", DECK)) - DECK))
			_exit(int(landing.exit), live.get("phase") == "clear")
			_at(at)
		_walk(landing, live, tile if tile != null and tile.deck else null)
		if _tower and i >= focus and not (i == focus and _state.riding) \
				and Path.link(_room, i) in ["lift", "pulley"]:
			_lift_car(Vector2i(landing.exit, DECK), 1 if landing.exit > 160 else -1)
		if i != focus or _state.riding:
			_rigging(landing, live, false)
	# A single control carriage passes the idle hardware, behind the playable rig.
	_at(_origin)
	var rail_y := _booth.y - 28
	_cab(_booth.x, _booth.y)
	if _foreman:
		if _room.id == "L18" and not _tower:
			_line(Vector2i(JIB.x, rail_y - 6), Vector2i(34, rail_y - 10), INK, 3)
			_cutoff(24, rail_y + 20)
		else:
			_cutoff(70 if _tower else 37, rail_y + 24)
	_at(_camera)
	if _step.x != 0:
		for i in range(floors.size() - 1):
			_transfer(i, floors[i], floors[i + 1])
	elif _tower:
		if _room.get("paired", false):
			for i in range(0, floors.size() - 1, 2):
				_belt(i, floors[i], floors[i + 1])
		if _state.riding and _state.vehicle in ["lift", "pulley"]:
			_lift_car(_foot, 1 if floors[focus].exit > 160 else -1)
	if not _state.riding:
		_at(_floor_origin(focus))
		if not _state.get("takeoff", {}).is_empty():
			_takeoff(_state.takeoff)
		_rigging(floors[focus], _state, true)
	_at(_camera)
	if not _rescue.visible:
		_runner()
	if _taps != Vector3i.ZERO:
		var side := 1 if _camera.x + _foot.x < _extent.x / 2 else -1
		_sounds(_foot.x + 20 * side, _foot.y, _taps.y, GOLD)
		_at(_origin)
		_sounds(_booth.x - 19, rail_y + 15, _taps.x, MINT)
		_sounds(_booth.x - 8, _booth.y + 28, _taps.z, STEEL)
	_at(Vector2i.ZERO)


func _draw_rescue() -> void:
	_pen = _rescue
	_at(Vector2i.ZERO)
	var t := _rescue_progress
	var start := _rescue_start
	var caught := _rescue_fall + RESCUE_DROP
	var top := mini(caught.y, start.y)
	var travel_y := maxi(66, top - 50)
	var rail := maxi(11, top - 112)
	var foot := caught
	var sling := caught
	if t < RESCUE_CATCH:
		var reach := smoothstep(0.0, RESCUE_CATCH, t)
		var stowed := maxi(travel_y, mini(start.y - 12, caught.y - 18))
		sling.y = roundi(lerpf(stowed, caught.y, reach))
		foot.y = roundi(lerpf(_rescue_fall.y, caught.y, reach * reach))
	else:
		# Reel up before crossing the deck; lower the load only over the start.
		foot.x = roundi(lerpf(caught.x, start.x, smoothstep(0.59, 0.81, t)))
		var raised := lerpf(caught.y, travel_y, smoothstep(RESCUE_LIFT, 0.59, t))
		foot.y = roundi(lerpf(raised, start.y, smoothstep(0.81, RESCUE_SETTLED, t)))
		sling = foot
	var latched := t >= RESCUE_CATCH
	var spread := 15 - roundi(4.0 * smoothstep(RESCUE_CATCH, RESCUE_LIFT, t))
	var head := sling - Vector2i(0, 33)
	var left := mini(caught.x, start.x) - 15
	var right := maxi(caught.x, start.x) + 15
	var lamp := MINT if latched else GOLD

	_box(left, rail - 2, right - left + 1, 5, INK)
	_box(left + 2, rail - 1, right - left - 3, 2, RESCUE_TEAL)
	_box(left + 3, rail - 1, right - left - 5, 1, EDGE)
	for x in [left + 3, right - 3]:
		_box(x - 3, rail - 6, 7, 9, INK)
		_box(x - 2, rail - 5, 5, 6, RESCUE_TEAL)
		_box(x - 1, rail - 4, 3, 2, EDGE)

	_line(Vector2i(sling.x, rail + 8), head, INK, 3)
	_line(Vector2i(sling.x, rail + 8), head, LIGHT)
	_box(sling.x - 9, rail - 3, 19, 12, INK)
	_box(sling.x - 8, rail - 2, 17, 10, RESCUE_TEAL)
	_box(sling.x - 7, rail - 2, 15, 1, EDGE)
	_box(sling.x - 1, rail - 1, 3, 7, LIGHT)
	_box(sling.x - 3, rail + 1, 7, 3, LIGHT)
	_box(sling.x + 5, rail + 3, 2, 3, lamp)
	for side in [-1, 1]:
		var pin := sling + Vector2i(side * spread, -8)
		_line(head, pin, INK, 3)
		_line(head, pin, EDGE)
	_box(head.x - 4, head.y - 2, 9, 5, INK)
	_box(head.x - 3, head.y - 1, 7, 3, lamp)

	var pose := "idle" if t >= RESCUE_SETTLED else "fall"
	_actor("runner" if _robots else "milo", pose, foot, _state.facing, int(latched and pose == "fall"))
	_box(sling.x - spread + 2, sling.y, (spread - 2) * 2 + 1, 5, INK)
	_box(sling.x - spread + 3, sling.y + 1, (spread - 3) * 2 + 1, 2, RESCUE_TEAL)
	_box(sling.x - 5, sling.y + 1, 11, 1, lamp)
	for side in [-1, 1]:
		var pin := sling + Vector2i(side * spread, -8)
		var toe := sling + Vector2i(side * (spread - 4), 2)
		_line(pin, toe, INK, 5)
		_line(pin, toe, RESCUE_TEAL, 3)
		_box(pin.x - 1, pin.y - 2, 3, 3, lamp)
	_pen = self


func _sounds(x: int, y: int, count: int, color: Color) -> void:
	for n in count:
		var height := 5 + n * 2
		var point := Vector2i(x - 7 + n * 6, y - height)
		_line(point, point + Vector2i(n - 1, -4), INK, 4)
		_line(point, point + Vector2i(n - 1, -4), color, 2)


func _story_details() -> void:
	if _robots:
		return
	match _room.id:
		"L23":
			var drift := 0 if _still else roundi((_state.foot.x - _state.get("travel_x", 0) - 160) * 0.22)
			for i in 2:
				var at := Vector2(_origin) + Vector2(149 + 20 * i + drift, 94)
				draw_set_transform(at, 0, Vector2(1 if i == 0 else -1, 1.2))
				draw_texture(_people.frame("milo" if i == 0 else "kai", "reach", _beat),
					Vector2(-16, -32), Color(INK, 0.37))
		"L25":
			var fall := 0 if _still else int(_state.tick) * 2
			for drop in 34:
				var x := posmod(drop * 79, _extent.x) - _origin.x
				var y := posmod(drop * 43 + fall, _extent.y) - _origin.y
				_line(Vector2i(x, y), Vector2i(x - 2, y + 6), Color(EDGE, 0.38))
		"L27":
			# Five reflected blue sleeves, plus the one brother in the real booth.
			for i in 5:
				var at := Vector2(_origin) + Vector2(103 + i * 26, 76 + absi(i - 2) * 3)
				draw_set_transform(at, 0, Vector2(1 if i % 2 else -1, 1))
				draw_texture(_people.frame("kai", "signal", _beat), Vector2(-16, -32),
					Color(0.67, 0.95, 1, 0.36))
				draw_line(Vector2(-12, 0), Vector2(-10, -28), Color(EDGE, 0.4))
	_at(_origin)


func _at(point: Vector2i) -> void:
	_offset = point
	_pen.draw_set_transform(Vector2(point))


func _box(x: int, y: int, w: int, h: int, color: Color) -> void:
	if w > 0 and h > 0:
		_pen.draw_rect(Rect2(x, y, w, h), color)


func _line(a: Vector2i, b: Vector2i, color: Color, width := 1) -> void:
	var edge := Vector2(0.5, 0.5) if width % 2 else Vector2.ZERO
	_pen.draw_line(Vector2(a) + edge, Vector2(b) + edge, color, width)


func _actor(who: String, pose: String, foot: Vector2i, facing: int, step := 0) -> void:
	_pen.draw_set_transform(Vector2(_offset + foot), 0.0, Vector2(facing, 1))
	_pen.draw_texture(_people.frame(who, pose, step), Vector2(-16, -32))
	_pen.draw_set_transform(Vector2(_offset))


func _accent_age(event: String) -> int:
	# Both timestamps belong to the room clock, including after a transfer.
	var at := int(_state.get(event, -1))
	var age := int(_state.tick) - at
	if at < 0 or age < 0 or age >= 12:
		return -1
	return 0 if _still else age


func _runner() -> void:
	var motion: String = _state.motion
	if motion == "fallen":
		return
	var foot := _foot
	if _entry > 0.0 and not _still:
		var step := floori(8 * _entry)
		var size := 1.0 - _entry * 0.42
		var recess := Vector2(0, -_entry * 6 - absf(sin(_entry * TAU * 2)))
		draw_set_transform(Vector2(_offset + foot) + recess, 0, Vector2(_state.facing, 1) * size)
		draw_texture(_people.frame("runner" if _robots else "milo", "walk", step),
			Vector2(-16, -32), Color(1, 1, 1, 1.0 - smoothstep(0.4, 0.95, _entry)))
		draw_set_transform(Vector2(_offset))
		return
	if _state.riding and _state.vehicle == "ladder":
		var rung := floori(_state.lift * Path.rungs(_room, _state.floor_index))
		var hand := 1 if rung % 2 or _still else -1
		_actor("runner" if _robots else "milo", "walk", foot, _state.facing, 0 if _still else rung % 4)
		for side in [-1, 1]:
			var y := foot.y - (21 if side == hand else 15)
			_box(foot.x + side * 8 - 2, y, 5, 5, INK)
			_box(foot.x + side * 8 - 1, y + 1, 3, 3, LIGHT)
		return
	if motion == "ledge_hang" or motion == "ledge_climb":
		var palm: Vector2 = _state.get("ledge_palm", Vector2.INF)
		if palm.is_finite():
			_ledge_pose(foot, Vector2i(palm.round()), _state.facing,
				float(_state.get("ledge_progress", 0.0)))
			return
	var touch := _accent_age("touch_tick")
	if touch >= 0 and _state.support == "beam":
		var spread := touch >> 2
		for side: int in [-1, 1]:
			var a := foot + Vector2i(side * (7 + spread), -1 - spread)
			var b := a + Vector2i(side * 2, -1)
			_line(a, b, INK, 3)
			_line(a, b, LIGHT)
	if _state.get("waiting", false):
		_shuffle(foot, _state.facing)
		return
	var step := 0
	var pose := "idle"
	match motion:
		"belt":
			pose = "walk"
			step = 0 if _still else int(_state.tick / 5) % 4
		"fall", "drop":
			pose = "fall"
			step = int(_state.vertical > 80 and not _still)
		"jump":
			pose = "jump" if _state.vertical < 30 else "fall"
			step = int(absf(_state.vertical) < 30 and not _still)
			if not _still and _state.vertical < 0:
				_spring_heel(foot)
		"ground":
			_box(foot.x - 6, foot.y, 12, 2, Color(INK, 0.44))
			if _state.phase == "running" and _state.stride > 0:
				pose = "walk"
				step = 0 if _still else floori(_state.stride / 3.0) % 4
			elif _state.phase == "ready":
				pose = "play"
	_actor("runner" if _robots else "milo", pose, foot, _state.facing, step)


func _ledge_pose(foot: Vector2i, palm: Vector2i, facing: int, progress: float) -> void:
	var airborne := not _still and progress < 0.75
	var tucked := airborne and progress >= 0.3
	var pose := "idle" if _robots or not airborne else ("jump" if tucked else "fall")
	# Lean away from the wall, then move over the planted hand. Keep the
	# sprite's sole on the simulated foot in reduced motion.
	var lean := 0 if _still else roundi(6.0 * (1.0 - smoothstep(0.42, 1.0, progress)))
	var sprite_foot := foot + Vector2i(-lean * facing, 2 if airborne and not _robots else 0)
	_actor("runner" if _robots else "milo", pose, sprite_foot, facing, int(tucked))
	var shoulder := sprite_foot + Vector2i(3 * facing, -9 - int(tucked))
	var elbow := shoulder + (palm - shoulder) / 2 + Vector2i(-facing, 2 if shoulder.y <= palm.y else 0)
	var pixel := Vector2(0.5, 0.5)
	var arm := PackedVector2Array([Vector2(shoulder) + pixel, Vector2(elbow) + pixel,
		Vector2(palm) + pixel])
	_pen.draw_polyline(arm, People.INK.A, 5)
	_pen.draw_polyline(arm, People.INK.E if _robots else People.INK.C, 3)
	_box(palm.x - 2, palm.y - 2, 5, 4, People.INK.A)
	_box(palm.x - 1, palm.y - 1, 3, 2, People.INK.Y if _robots else People.INK.L)


func _shuffle(foot: Vector2i, facing: int) -> void:
	# A frantic little moonwalk. The shoes skid; the registered foot never moves.
	var tick := 0 if _still else int(_state.tick)
	var step := (tick / 3) % 4
	if (tick / 12) % 2:
		step = 3 - step
	_box(foot.x - 7, foot.y, 14, 2, Color(INK, 0.44))
	if not _still:
		for i in 2:
			var age := (tick + i * 6) % 12
			var x := foot.x - facing * (5 + age)
			var y := foot.y - 2 - age * age / 22
			var size := 3 - age / 4
			_box(x - 1, y - 1, size + 2, size, Color(INK, 0.6))
			_box(x, y - 1, size, size - 1, LIGHT)
		_box(foot.x - (11 if facing > 0 else -5), foot.y - 2, 6, 1, SOCK)
	_actor("runner" if _robots else "milo", "walk", foot, facing, step)


func _spring_heel(foot: Vector2i) -> void:
	# The coil belongs to the shoe, not a new load-bearing platform.
	for move: Array in _room.floors[_state.floor_index].moves:
		var age := int(_state.local_tick) - int(move[0])
		if age < 0 or age >= 12 or move[1] != "JUMP" or move.size() < 4:
			continue
		var height := roundi(clampf(move[3] / 18.0, 4, 11) * sin(PI * (age + 1) / 13.0))
		var heel := foot - Vector2i(3 * _state.facing, 3)
		var a := heel
		for i in 4:
			var b := heel + Vector2i(2 if i % 2 else -2, roundi(height * (i + 1) * 0.25))
			_line(a, b, INK, 3)
			_line(a, b, GOLD)
			a = b
		_box(heel.x - 3, heel.y + height, 7, 2, INK)
		_box(heel.x - 2, heel.y + height, 5, 1, LIGHT)
		return


func _takeoff(mark: Dictionary) -> void:
	var direction := int(mark.direction)
	var rise := clampi(roundi(mark.impulse / 46.0), 2, 4)
	var foot := Vector2i(roundi(mark.x), roundi(mark.y))
	for i in 2:
		var tip := foot + Vector2i(direction * (i * 5 - 2), -4 - i * rise)
		var heel := tip + Vector2i(-direction * 3, 2)
		_line(heel, tip, INK, 5)
		_line(heel, tip, SOCK, 3)
		_box(tip.x - 1, tip.y - 1, 2, 2, SOCK)


func _join_jibs(seam: int) -> void:
	var y := int(Rig.RAIL_Y) - 8
	var left := seam - SIZE.x + JIB.y
	var right := seam + JIB.x
	_box(left, y, right - left, 5, INK)
	_box(left, y + 1, right - left, 2, STEEL)
	for x in range(left, right, 12):
		_box(x, y - 1, 4, 7, SHADE)
		_box(x + 1, y, 2, 2, EDGE)


func _transfer(index: int, landing: Dictionary, upcoming: Dictionary) -> void:
	var a := _step * index + Vector2i(landing.exit, DECK)
	var b := _step * (index + 1) + Vector2i(upcoming.start.round())
	if maxi(a.x, b.x) + _camera.x < -30 or mini(a.x, b.x) + _camera.x > _extent.x + 30:
		return
	_tram_track(a, b)
	var parked: bool = index < _state.floor_index
	var car := b if parked else a
	if index == _state.floor_index and _state.riding:
		car = _foot
	_tram(car, a, b, parked)


func _lift_track(index: int, landing: Dictionary, upcoming: Dictionary) -> void:
	var a := Path.offset(_room, index) + Vector2i(landing.exit, DECK)
	var b := Path.offset(_room, index + 1) + Vector2i(upcoming.start.round())
	if maxi(a.y, b.y) + _camera.y < -24 or mini(a.y, b.y) + _camera.y > _extent.y + 56:
		return
	var side := 1 if landing.exit > 160 else -1
	var kind := Path.link(_room, index)
	if kind == "ladder":
		var count := Path.rungs(_room, index)
		for edge in [-8, 8]:
			var x := Vector2i(edge, 0)
			_line(a + x, b + x, INK, 4)
			_line(a + x, b + x, _paint, 2)
		for j in count + 1:
			var pin := Vector2i(Vector2(a).lerp(Vector2(b), float(j) / count).round())
			_box(pin.x - 8, pin.y, 17, 4, INK)
			_box(pin.x - 7, pin.y, 15, 2, LIGHT if j % 3 == 0 else STEEL)
		return
	if kind == "pulley":
		var car := b if index < _state.floor_index else a
		if index == _state.floor_index and _state.riding:
			car = _foot
		_pulley(a, b, car, side)
		return
	var shift := Vector2i(12 * side, 0)
	_line(a + shift, b + shift, SHADE, 3)
	_line(a + shift, b + shift, EDGE)
	var joints := maxi(1, absi(b.y - a.y) / 24)
	for j in joints + 1:
		var pin := Vector2i(Vector2(a + shift).lerp(Vector2(b + shift), float(j) / joints).round())
		_box(pin.x - 2, pin.y - 1, 5, 2, SHADE)


func _belt(index: int, landing: Dictionary, upcoming: Dictionary) -> void:
	var a := Path.offset(_room, index) + Vector2i(landing.exit, DECK)
	if a.y + _camera.y < -10 or a.y + _camera.y > _extent.y:
		return
	var b := Path.offset(_room, index + 1) + Vector2i(upcoming.start.round())
	var side := signi(b.x - a.x)
	var left := mini(a.x, b.x)
	var width := absi(b.x - a.x)
	var moving: bool = _state.riding and _state.floor_index == index
	var travel := 0 if _still or not moving else (_foot.x - a.x)
	var tint := MINT if moving else _paint
	_box(left - 3, a.y, width + 7, 10, INK)
	_box(left, a.y, width, 2, STEEL)
	for i in range(6, width - 6, 10):
		var x := left + 6 + posmod(i - 6 + travel, width - 12)
		_box(x, a.y + 3, 2, 2, tint)
		_box(x + side * 2, a.y + 5, 2, 1, tint)
		_box(x, a.y + 6, 2, 2, tint)
	for x in [a.x, b.x]:
		_roller(x, a.y + 5, travel)


func _pulley(a: Vector2i, b: Vector2i, car: Vector2i, side: int) -> void:
	var top := mini(a.y, b.y) - 40
	var hub := Vector2i(a.x + 10 * side, top)
	var counter := Vector2i(a.x + 20 * side, a.y + b.y - car.y - 20)
	_box(hub.x - 13, top - 10, 27, 5, INK)
	_box(hub.x - 12, top - 9, 25, 2, _paint)
	for end in [car + Vector2i(0, -26), counter]:
		var pin := Vector2i(end.x, top)
		_line(pin, end, INK, 3)
		_line(pin, end, LIGHT)
	_wheel(hub, _paint, 0 if _still else car.y - a.y)
	_stripes(counter - Vector2i(4, 7), Vector2i(9, 14))


func _tram_track(a: Vector2i, b: Vector2i) -> void:
	# Both running surfaces follow the actual ride, including balcony arrivals.
	a.y += 7
	b.y += 7
	var left := a if a.x < b.x else b
	var right := b if a.x < b.x else a
	_box(left.x - 12, left.y - 3, 12, 7, INK)
	_box(right.x, right.y - 3, 12, 7, INK)
	_line(a, b, INK, 7)
	for dy in [-2, 2]:
		var shift := Vector2i(0, dy)
		_box(left.x - 12, left.y + dy, 12, 1, EDGE)
		_box(right.x, right.y + dy, 12, 1, EDGE)
		_line(a + shift, b + shift, EDGE)
	var ties := maxi(1, absi(b.x - a.x) / 12)
	for i in ties + 1:
		var pin := Vector2i(Vector2(a).lerp(Vector2(b), float(i) / ties).round())
		_box(pin.x - 1, pin.y - 3, 3, 7, SHADE)
		_box(pin.x, pin.y - 1, 1, 3, MINT)


func _roller(x: int, y: int, travel: int) -> void:
	var center := Vector2i(x, y)
	draw_circle(Vector2(center), 4, INK)
	draw_circle(Vector2(center), 3, STEEL)
	var spoke := Vector2i((Vector2.from_angle(travel * 0.25) * 2).round())
	_line(center - spoke, center + spoke, LIGHT)


func _tram(at: Vector2i, a: Vector2i, b: Vector2i, parked: bool) -> void:
	var direction := signi(_step.x)
	var tint := STEEL if parked else MINT
	if not parked:
		var x := at.x + direction * 11
		_box(x - 1, at.y - 13, 3, 14, INK)
		_box(x - 2, at.y - 13, 5, 3, tint)
		_line(Vector2i(x, at.y - 9), at + Vector2i(direction * 5, 0), SHADE, 2)
	# The two bogies follow the incline independently; Milo's platform stays level.
	for side: int in [-8, 8]:
		var x := at.x + side
		var t := clampf(inverse_lerp(a.x, b.x, x), 0, 1)
		var y := roundi(lerpf(a.y, b.y, t)) + 7
		_box(x - 2, at.y + 3, 5, y - at.y - 2, INK)
		_roller(x, y, 0 if _still else at.x)
	_box(at.x - 14, at.y, 29, 5, INK)
	_box(at.x - 13, at.y, 27, 2, tint)
	_box(at.x - 6, at.y + 3, 13, 1, STEEL if parked else GOLD)


func _lift_car(at: Vector2i, side: int) -> void:
	_box(at.x + side * 10 - 1, at.y - 27, 3, 29, INK)
	_box(at.x - 11, at.y - 28, 23, 4, INK)
	_box(at.x - 10, at.y - 27, 21, 2, MINT)
	_box(at.x - 11, at.y, 23, 5, INK)
	_box(at.x - 10, at.y, 21, 2, MINT)
	_box(at.x + side * 12 - 2, at.y - 9, 5, 12, SHADE)
	_box(at.x + side * 12 - 1, at.y - 8, 3, 5, EDGE)


func _inner_bank(rail_y: int) -> void:
	# The crane runs on the fenced, far quay. The broken walk is in front of the channel.
	var start := _mast - 37
	var end := SIZE.x if _step.x != 0 else _extent.x - _offset.x
	if _room.get("paired", false):
		end = mini(end, _mast + 9)
	if _room.zone in ["works", "sewer", "plant", "garden"]:
		var top := rail_y - 4
		_box(start, top, 2, 90 - top, STEEL)
		_box(start + 2, top, 35, 89 - top, Color("#9ad6ec", 0.18))
		if _room.zone in ["plant", "garden"]:
			for x in [start + 9, start + 13]:
				_line(Vector2i(x, 74), Vector2i(x + 10, 64), Color(LIGHT, 0.52))
		else:
			for x in range(start + 5, _mast, 5):
				_box(x, top, 1, 89 - top, Color(SHADE, 0.42))
			for y in range(75, top, -6):
				_box(start, y, 37, 1, Color(SHADE, 0.42))
	for x in range(start, end, 16):
		_box(x, 77, 2, 13, SHADE)
		_box(x, 77, 1, 11, EDGE)
	for y in [78, 84]:
		_box(start, y, end - start, 2, SHADE)
		_box(start, y, end - start, 1, EDGE)
	_box(start - 2, 89, end - start + 2, 8, SHADE)
	_box(start - 1, 89, end - start + 1, 2, STEEL)
	_box(start, 95, end - start, 2, INK)
	for x in [start + 4, _mast]:
		_box(x - 3, 97, 7, 9, SHADE)
		_box(x - 2, 97, 2, 8, STEEL)
	if _room.zone in ["market", "roof", "garden", "bedroom"]:
		_line(Vector2i(start + 4, 105), Vector2i(_mast, 120), SHADE, 3)
		_box(_mast - 3, 105, 7, 23, SHADE)
		_box(_mast - 2, 105, 2, 23, STEEL)
		return
	var tide := 0 if _still else (int(_state.tick) >> 3) % 12
	for i in 6:
		var x := start - 12 + (i * 13) % 19
		var y := 103 + i * 4
		_box(x, y, end - x, 4, Color("#398d9e", 0.35 - i * 0.035))
		var drift := absi((tide + i * 3) % 12 - 6)
		_box(x + 6 + drift, y, 8 + i, 1, Color("#b4f3ed", 0.65))
		_box(_mast - 6 + drift, y + 2, 9, 1, Color(SHADE, 0.6))


func _column(x: int, top: int, bottom: int) -> void:
	for side in [-6, 5]:
		_box(x + side, top, 3, bottom - top, SHADE)
		_box(x + side, top, 1, bottom - top, _paint)
	for y in range(top - posmod(top, 18), bottom, 18):
		if _room.zone in ["home", "works"]:
			_line(Vector2i(x - 4, y), Vector2i(x + 5, y + 9), RUST, 2)
			_line(Vector2i(x + 5, y + 9), Vector2i(x - 4, y + 18), _paint, 2)
		else:
			_box(x - 4, y, 10, 2, STEEL)


func _rail(live: Dictionary) -> void:
	var y := roundi(live.pivot.y)
	var lo := 67 if _tower else JIB.x
	var hi := 263 if _tower else JIB.y
	var span := hi - lo
	if not _tower:
		_column(_mast, y - 6, 89)
		_box(_mast - 12, 85, 26, 5, INK)
		_box(_mast - 10, 85, 22, 2, _paint)
	var spin := 0 if _still else floori((live.pivot.x + live.cable) / 3.0)
	match _room.zone:
		"home", "works":
			_boom(lo, hi, y)
		"sewer":
			_pipe(lo, hi, y - 15)
			_box(lo - 2, y - 12, 7, 34, SHADE)
			_box(lo, y - 12, 2, 30, _paint)
			_wheel(Vector2i(lo + 1, y + 9), _paint, spin)
			for x in range(lo + 32, hi, 46):
				_box(x, y - 16, 4, 10, INK)
				_box(x, y - 15, 2, 8, STEEL)
		"plant":
			_pipe(lo, hi, y - 19)
			_box(lo - 6, y - 17, 15, 28, INK)
			_box(lo - 4, y - 14, 11, 21, STEEL)
			_box(lo - 3, y - 13, 3, 19, EDGE)
			var rod := y + 14 + absi(spin % 12 - 6)
			_box(lo - 1, y + 8, 5, rod - y - 8, INK)
			_box(lo, y + 8, 2, rod - y - 8, EDGE)
			_box(lo - 6, rod, 15, 4, SHADE)
			_box(lo - 5, rod, 13, 2, _paint)
			for x in [lo + 22, hi - 30]:
				_box(x, y - 15, 7, 11, SHADE)
				_box(x + 1, y - 15, 2, 10, _paint)
		"return":
			_line(Vector2i(lo, y - 7), Vector2i(_mast, y - 29), SHADE)
			_line(Vector2i(_mast, y - 29), Vector2i(_mast, y - 6), INK, 4)
			_line(Vector2i(_mast - 35, y - 7), Vector2i(_mast, y - 29), STEEL, 3)
			if _room.id != "L18":
				_box(lo + 2, y - 5, 4, 15, SHADE)
				_box(lo - 6, y + 1, 20, 10, INK)
				_box(lo - 4, y + 2, 16, 7, RUST)
				for turn in range(lo - 4 + spin % 4, lo + 12, 4):
					_line(Vector2i(turn, y + 3), Vector2i(turn - 1, y + 8), GOLD, 2)
				for x in [lo - 8, lo + 12]:
					_box(x, y - 1, 4, 14, INK)
					_box(x + 1, y, 2, 10, _paint)
		"market":
			for x in range(lo, hi, 12):
				var cloth := Color("#f9d5a1") if (x - lo) % 24 == 0 else _paint
				_box(x, y - 19, mini(12, hi - x), 12, cloth)
				_box(x, y - 11, mini(12, hi - x), 4, cloth.darkened(0.19))
				_box(x + 2, y - 7, mini(8, hi - x - 2), 2, cloth.darkened(0.28))
			_box(lo, y - 20, span, 2, SHADE)
		"roof":
			_box(lo, y - 13, span, 7, SHADE)
			_box(lo, y - 14, span, 2, EDGE)
			for x in range(lo + 6, hi, 24):
				_box(x, y - 11, 2, 3, STEEL)
			for x in [lo + 10, _mast - 21]:
				_line(Vector2i(x, y - 13), Vector2i(x + 12, y - 27), INK, 2)
				_line(Vector2i(x + 12, y - 27), Vector2i(x + 24, y - 13), STEEL, 2)
			_box(lo + 22, y - 28, _mast - lo - 30, 2, STEEL)
		"garden":
			_pipe(lo, hi, y - 15)
			for x in range(lo + 8, hi - 8, 42):
				_box(x, y - 15, 4, 10, SHADE)
				_box(x - 1, y - 17, 6, 3, EDGE)
			_box(lo - 5, y - 15, 6, 21, SHADE)
			_box(lo - 7, y + 4, 10, 3, _paint)
			if not _still:
				var drop := (int(_state.tick) >> 1) % 22
				_box(lo - 3, y + 9 + drop, 2, 3, Color("#99edef"))
		"bedroom":
			_box(lo, y - 13, span, 6, RUST)
			_box(lo, y - 14, span, 2, LIGHT)
			for x in [lo + 6, hi - 15]:
				_box(x, y - 20, 5, 17, SHADE)
				_box(x - 2, y - 18, 9, 2, _paint)
	_box(lo, y - 8, span, 5, INK)
	_box(lo + 1, y - 7, span - 2, 2, _paint)
	_box(lo, y - 10, 3, 8, INK)
	_box(lo, y - 9, 2, 3, STOP)
	if _tower:
		_box(58, y - 7, lo - 58, 3, SHADE)


func _boom(lo: int, hi: int, y: int) -> void:
	var peak := Vector2i(_mast, y - (46 if _tower else 35))
	for x in [lo + 12, lo + 95, hi - 1]:
		_line(peak, Vector2i(x, y - 16), SHADE)
	for side in [-9, 9]:
		_line(peak, Vector2i(_mast + side, y - 15), _paint, 3)
	_box(_mast - 2, peak.y - 2, 5, 5, INK)
	_box(_mast - 1, peak.y - 3, 3, 4, STOP)
	for x in range(lo, hi - 13, 14):
		_line(Vector2i(x, y - 7), Vector2i(x + 7, y - 16), RUST, 2)
		_line(Vector2i(x + 7, y - 16), Vector2i(x + 14, y - 7), _paint, 2)
	_box(lo + 5, y - 18, hi - lo - 5, 4, INK)
	_box(lo + 6, y - 17, hi - lo - 7, 2, GOLD)
	if not _tower:
		for i in 3:
			_box(hi - 12, y - 3 + i * 5, 13, 5, INK)
			_box(hi - 11, y - 3 + i * 5, 11, 2, STEEL)


func _pipe(lo: int, hi: int, y: int) -> void:
	_box(lo, y, hi - lo, 7, SHADE)
	_box(lo, y + 1, hi - lo, 3, _paint)
	_box(lo, y + 1, hi - lo, 1, LIGHT)


func _wheel(at: Vector2i, tint: Color, spin: int) -> void:
	draw_circle(Vector2(at), 10, INK)
	draw_circle(Vector2(at), 8, tint)
	draw_circle(Vector2(at), 6, SHADE)
	for i in 2:
		var angle := (spin % 8 + i * 8) * PI / 16.0
		var arm := Vector2i((Vector2.from_angle(angle) * 7).round())
		_line(at - arm, at + arm, tint, 2)
	_box(at.x - 2, at.y - 2, 5, 5, INK)
	_box(at.x - 1, at.y - 1, 3, 3, EDGE)


func _windsock(rail_y: int, draft: float) -> void:
	var side := int(signf(draft))
	var strength := clampf(inverse_lerp(18, 55, absf(draft)), 0, 1)
	var length := roundi(14 + strength * 14)
	var x := 160 - side * 22
	var y := maxi(rail_y - 30, 10 - _origin.y)
	_box(x - 1, mini(y, rail_y - 8), 3, absi(y - rail_y + 8) + 1, INK)
	_box(x - 2, y - 3, 5, 6, INK)
	_box(x - 1, y - 2, 3, 4, LIGHT)
	for i in length:
		var t := float(i) / length
		var flutter := 0.0 if _still else sin(_state.tick * 0.15 - t * 5.0)
		var center := y + roundi((1 - strength) * 6 * t * t + t * flutter)
		var radius := roundi(4 - t * 2)
		var at := x + side * (i + 3)
		_box(at, center - radius, 1, 2 * radius + 1, INK)
		_box(at, center - radius + 1, 1, 2 * radius - 1, STOP if (i / 5) % 2 == 0 else LIGHT)


func _cab(x: int, y: int) -> void:
	_box(x - 17, y - 35, 33, 35, INK)
	_box(x - 15, y - 31, 29, 25, Color("#386582"))
	_box(x - 13, y - 30, 26, 19, Color("#6da7bc"))
	_box(x - 19, y - 36, 37, 6, INK)
	_box(x - 18, y - 35, 35, 3, _paint)
	_box(x - 18, y - 35, 33, 1, LIGHT)
	_box(x + 5, y - 17, 7, 13, SHADE)
	var moving: bool = _state.block == "hooked" and _state.phase == "running"
	var duet: Dictionary = _state.get("duet", {})
	var pose := "reach" if moving else "watch"
	if _state.motion in ["fall", "fallen"] or _state.get("bump", false):
		pose = "shock"
	elif _state.phase == "clear":
		pose = "signal"
	elif not moving and not duet.is_empty() and not duet.fast \
			and duet.flash > 0 and duet.result in ["hit", "sweet"]:
		pose = "relief"
	_actor("operator" if _robots else "kai", pose, Vector2i(x + 2, y - 2), -1, _beat)
	var lean := signi(roundi(_state.target.x - _state.pivot.x)) if moving else 0
	_line(Vector2i(x - 10, y - 7), Vector2i(x - 10 + lean * 3, y - 12), INK, 2)
	_box(x - 11 + lean * 3, y - 13, 3, 3, STOP)
	_box(x - 16, y - 9, 10, 6, INK)
	_box(x - 15, y - 8, 6, 2, MINT if moving else EDGE)
	_box(x - 18, y - 5, 35, 8, INK)
	_box(x - 17, y - 4, 33, 4, _paint)
	_box(x - 17, y - 4, 30, 1, LIGHT)
	_box(x + 8, y - 2, 5, 1, SHADE)
	if _step.x != 0:
		for side in [-11, 11]:
			_roller(x + side, y - 34, 0 if _still else x - _camera.x)
	elif _tower:
		_box(_mast - 6, y + 3, 14, 4, INK)
		_box(_mast - 5, y + 4, 12, 2, EDGE)


func _beacon(live: Dictionary) -> Color:
	if live.get("gate_open", 0.0) >= 1.0:
		return MINT
	if live.get("gate_call", false) and not _still and (int(live.tick) / 8) % 2:
		return RUST
	return GOLD


func _cutoff(x: int, y: int) -> void:
	var stop: bool = _state.guard or _state.get("bump", false) or _state.motion in ["fall", "fallen"]
	var clear: bool = _state.get("support") == "beam" or _state.riding or _state.phase == "clear"
	var light := STOP if stop else (MINT if clear else GOLD)
	var open := float(_state.get("gate_open", 0.0))
	var pulling: bool = _state.get("gate_call", false) or (open > 0 and open < 1)
	if pulling or open > 0:
		light = _beacon(_state)
	_box(x - 13, y - 31, 3, 32, SHADE)
	_box(x - 13, y - 31, 26, 3, INK)
	_box(x - 12, y - 30, 24, 1, _paint)
	_box(x - 15, y, 34, 5, INK)
	_box(x - 14, y, 32, 2, _paint)
	var pose := "reach" if stop or _state.phase == "ready" else ("signal" if clear else "watch")
	var foot := Vector2i(x - 3, y)
	var end := Vector2i(x + (3 if stop else 13), y - (9 if stop else 12))
	if pulling:
		# He has to put his whole weight on the lever. Keep its knob in his glove.
		pose = "reach"
		foot.x += 1 - roundi(6 * open)
		if not _still:
			var gate: Dictionary = _room.floors[_state.floor_index].gate
			if _state.local_tick < gate.start + 7:
				pose = "shock"
			foot.y -= roundi(4 * sin(PI * open))
		end = foot + Vector2i(14, -8)
	elif open >= 1.0:
		pose = "relief" if not clear else "signal"
		end = Vector2i(x + 5, y - 8)
	_actor("foreman", pose, foot, 1, _beat)
	_box(x + 9, y - 27, 2, 27, INK)
	_box(x + 6, y - 26, 8, 12, INK)
	_box(x + 8, y - 25, 4, 4, STOP)
	_box(x + 8, y - 25, 2, 1, LIGHT)
	_box(x + 8, y - 19, 4, 4, light)
	_box(x + 6, y - 8, 11, 8, SHADE)
	_box(x + 7, y - 7, 9, 2, STOP)
	_line(Vector2i(x + 9, y - 3), end, INK, 3)
	_box(end.x - 2, end.y - 2, 6, 5, INK)
	_box(end.x - 1, end.y - 1, 4, 3, STOP)


func _barrier(gate: Dictionary, live: Dictionary) -> void:
	var x := roundi(gate.x)
	var y := roundi(gate.y)
	var side := int(gate.facing)
	var open := float(live.get("gate_open", 0.0))
	var top := y - 26
	var tip := y - roundi(open * 26)
	var post := x + side * 5
	_box(post - 1, top, 2, 26, SHADE)
	_box(post - 2, y - 2, 5, 3, STEEL)
	_box(post - 1, y - 4, 3, 3, _beacon(live))
	_box(x - 2, top, 5, tip - top, INK)
	for row in range(top, tip):
		_box(x - 1, row, 3, 1, LIGHT if (tip - row) % 8 < 4 else STOP)
	if tip > top:
		_box(x - 3, tip - 2, 7, 2, INK)
	_box(x - 6, top - 6, 13, 7, INK)
	_box(x - 5, top - 5, 11, 3, STEEL)
	_box(x - 3, top - 11, 7, 8, INK)
	_box(x - 2, top - 10, 5, 5, _beacon(live))
	_box(x - 1, top - 10, 2, 1, LIGHT)
	if not _foreman:
		var hinge := Vector2i(post, top - 2)
		var arm := hinge + Vector2i(6 * side, roundi(4 - 9 * open))
		_line(hinge, arm, INK, 3)
		_line(hinge, arm, EDGE)
		_box(arm.x - 1, arm.y - 1, 3, 3, _beacon(live))


func _exit(x: int, open: bool) -> void:
	if _room.zone == "bedroom":
		var left := x < 160
		var sill := x - 22 if left else x
		_box(x - 16, DECK - 40, 32, 40, SHADE)
		_box(x - 13, DECK - 37, 26, 37, Color("#ffbd80"))
		_box(x - 10, DECK - 33, 20, 33, LIGHT)
		_box(x - 18, DECK - 42, 36, 5, RUST)
		for side in [-13, 9]:
			_box(x + side, DECK - 37, 5, 32, _paint)
			_box(x + side, DECK - 19, 5, 3, RUST)
		for i in range(0, 23, 5):
			_box(sill + i, DECK - 10, 2, 10, SHADE)
		_box(sill - 1, DECK - 12, 24, 3, INK)
		_box(sill - 1, DECK - 12, 24, 1, _paint)
		return
	# The final doorway is distinct from the small stop gates along the walk.
	var approach := 0.0
	if _state.floor_index == _room.floors.size() - 1 and not _still:
		approach = 1.0 - smoothstep(10, 42, absf(_state.foot.x - _state.travel_x - x))
	var light := MINT if open or approach > 0.5 else GOLD
	_box(x - 15, DECK - 37, 31, 37, INK)
	_box(x - 13, DECK - 35, 27, 35, _paint)
	_box(x - 11, DECK - 32, 23, 32, INK)
	_box(x - 9, DECK - 30, 19, 30, SHADE)
	_box(x - 7, DECK - 28, 15, 28, Color("#11162c") if open else INK)
	for side in [-1, 1]:
		_box(x + side * 12 - 1, DECK - 31, 2, 30, light)
		var panel := 0 if open else roundi(10 * (1.0 - approach))
		_box(x - 10 if side < 0 else x + 11 - panel, DECK - 32, panel, 32, STEEL)
	_box(x - 17, DECK - 40, 35, 5, INK)
	_box(x - 15, DECK - 39, 31, 2, light)
	_box(x - 7, DECK - 45, 15, 12, INK)
	for i in 5:
		_box(x - i, DECK - 44 + i, 2 * i + 1, 1, light)
	_box(x - 1, DECK - 39, 3, 4, light)


func _holes(landing: Dictionary) -> Array[Vector2]:
	var holes: Array[Vector2] = [landing.gap]
	holes.append_array(landing.get("cuts", []))
	for key in ["leap", "tray"]:
		if landing.has(key):
			holes.append(landing[key])
	holes.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	return holes


func _deck(holes: Array[Vector2]) -> void:
	var x := 60 if _tower else 0
	for hole in holes:
		_bank(x, int(hole.x), DECK)
		x = maxi(x, int(hole.y))
	_bank(x, 249 if _tower else SIZE.x, DECK)


func _walk(landing: Dictionary, live: Dictionary, tile: PlatformTile) -> void:
	var holes := _holes(landing) if tile == null else tile.holes
	if tile == null:
		_deck(holes)
	else:
		_platform_slice(tile, PLATFORM_DECK)
	if landing.has("hatch"):
		_hatch(landing, live)
	for shelf: Rect2 in landing.get("shelves", []):
		_shelf(Rect2i(shelf), holes, roundi(live.pivot.y))
	if landing.has("balcony"):
		var ledge: Rect2 = landing.balcony
		_bank(int(ledge.position.x), int(ledge.end.x), int(ledge.position.y))
	if landing.has("rug"):
		var rug: Vector2 = landing.rug
		_box(int(rug.x), DECK, int(rug.y - rug.x), 9, INK)
		for stitch in range(int(rug.x), int(rug.y) - 2, 4):
			_box(stitch, DECK, 2, 1, LIGHT)
		for j in 5:
			_box(int(rug.y) - j, DECK - j, j + 1, 1, _paint)
	if landing.has("stop"):
		var post := Rect2i(landing.stop)
		var mid := post.get_center().x
		_box(mid - 2, post.end.y, 4, DECK - post.end.y, SHADE)
		_box(mid - 1, post.end.y, 1, DECK - post.end.y, EDGE)
		_box(mid - 5, DECK - 2, 10, 2, INK)
		_stripes(post.position, post.size)
		_box(post.position.x, post.position.y, post.size.x, 1, STOP if live.get("guard") else LIGHT)
	if landing.has("tray"):
		var tray: Vector2 = landing.tray
		var plate: Vector2 = landing.plate
		var y := DECK + roundi(26 * (1 - smoothstep(0, 1, live.tray)))
		var mid := roundi((tray.x + tray.y) * 0.5)
		var w := int(tray.y - tray.x)
		_box(mid - 3, y + 4, 6, DECK + 38 - y, INK)
		_box(mid - 2, y + 4, 2, DECK + 37 - y, STEEL)
		_box(int(tray.x), y, w, 7, INK)
		_box(int(tray.x) + 1, y + 1, w - 2, 4, STOP)
		_box(int(tray.x), y, w, 2, LIGHT if live.tray == 1.0 else _paint)
		_box(int(plate.x), DECK, int(plate.y - plate.x), 2, MINT if live.tray > 0 else STOP)
	if landing.has("gate"):
		_barrier(landing.gate, live)


func _hatch(landing: Dictionary, live: Dictionary) -> void:
	var gap: Vector2 = landing.gap
	var span: Vector2 = live.get("cover", gap)
	var left := int(live.get("hatch_left", landing.hatch))
	var x := roundi(gap.x)
	var end := roundi(gap.y)
	var tip := x if span == Vector2.ZERO else roundi(span.y)
	var warning := left <= 45 and tip > x
	var lamp := GOLD if warning and (_still or (left / 8) % 2 == 0) else STOP
	_box(x - 10, DECK + 1, 10, 10, INK)
	_box(end, DECK + 1, 4, 9, INK)
	_roller(x - 5, DECK + 6, end - tip)
	_box(end + 1, DECK + 2, 2, 6, lamp)
	if tip <= x:
		return
	_box(x, DECK, tip - x, 9, INK)
	_box(x, DECK, tip - x, 2, lamp if warning else LIGHT)
	for j in range(tip - 5, x, -7):
		_line(Vector2i(j + 2, DECK + 3), Vector2i(j, DECK + 5), lamp)
		_line(Vector2i(j, DECK + 5), Vector2i(j + 2, DECK + 7), lamp)
	_box(tip - 1, DECK, 1, 9, lamp)
	if warning:
		_box(x, DECK + 9, roundi((tip - x) * left / 45.0), 2, GOLD)


func _shelf(rect: Rect2i, holes: Array[Vector2], rail: int) -> void:
	var x := rect.position.x
	var y := rect.position.y
	var w := rect.size.x
	var h := rect.size.y
	var post := -1
	for point: int in [rect.get_center().x, x + 2, rect.end.x - 2]:
		if not holes.any(func(span: Vector2) -> bool: return point >= span.x and point < span.y):
			post = point
			break
	if post < 0:
		for pin: int in [x + 3, rect.end.x - 4]:
			_box(pin, rail - 4, 1, y - rail + 4, Color(SHADE, 0.68))
			_box(pin - 1, rail, 3, 2, STEEL)
	else:
		_box(post - 2, y + h, 4, DECK - y - h, SHADE)
		_box(post - 1, y + h, 1, DECK - y - h, EDGE)
		if DECK - y - h > 6:
			var corner := rect.end.x - 3 if post <= rect.get_center().x else x + 2
			_line(Vector2i(post, DECK - 3), Vector2i(corner, y + h), SHADE, 2)
	_box(x, y, w, h, INK)
	_box(x, y, w, 2, LIGHT)
	_box(x + 1, y + 3, w - 2, h - 4, STEEL)
	for bolt in range(x + 2, rect.end.x - 2, 6):
		_box(bolt, y + 3, 2, 2, _paint)


func _bank(start: int, end: int, y: int) -> void:
	var w := end - start
	if w <= 0:
		return
	if _tower and end == 249:
		_box(249, y + 3, 7, 5, SHADE)
	var brace := mini(13, (w - 3) >> 1)
	var base := DECK if y < DECK else (_extent.y - _offset.y if not _tower else y + brace + 10)
	var support := start + (w >> 1)
	if w > 40:
		support = end - 15 if start <= 60 else start + 15
	_box(support - 2, y + 8, 4, base - y - 8, SHADE)
	_box(support - 2, y + 10, 1, base - y - 10, STEEL)
	if brace > 3:
		for side in [-1, 1]:
			var x := start + 2 if side < 0 else end - 2
			_line(Vector2i(x, y + 7), Vector2i(x - side * brace, y + 8 + brace), SHADE, 3)
			_box(x - side * brace - 1, y + 8, 3, brace + 2, SHADE)
	_box(start, y, w, 10, INK)
	_box(start, y, w, 2, LIGHT)
	_box(start, y + 3, w, 5, SHADE)
	_box(start, y + 3, w, 1, STEEL)
	for x in range(start + 5, end - 3, 22):
		_box(x, y + 5, 2, 1, EDGE)
	for x in [start, end - 3]:
		_box(x, y + 3, 3, 5, _paint)


func _stripes(at: Vector2i, size: Vector2i) -> void:
	draw_rect(Rect2(at, size), INK)
	for j in range(1, size.y - 1):
		for i in range(1 - j, size.x - 1, 6):
			var left := maxi(1, i)
			_box(at.x + left, at.y + j, mini(size.x - 1, i + 3) - left, 1, GOLD)


func _rigging(landing: Dictionary, live: Dictionary, active: bool) -> void:
	var pivot := Vector2i(live.pivot.round())
	var hook := Vector2i(live.hook.round())
	var beam := Vector2i(live.center.round())
	var width := int(landing.crane.width)
	var attached: bool = live.block == "hooked"
	var signal_color := MINT if active and live.get("aligned") else LIGHT
	if active and attached and not live.get("resting"):
		_guide(live, beam, width, signal_color)
	var rope: PackedVector2Array = live.line
	for j in range(1, rope.size()):
		var a := Vector2i(rope[j - 1].round())
		var b := Vector2i(rope[j].round())
		for side in [-2, 2]:
			_line(a + Vector2i(side, 0), b + Vector2i(side, 0), INK)
		_line(a, b, Color(LIGHT, 0.66))
	_box(pivot.x - 10, pivot.y - 10, 21, 8, INK)
	_box(pivot.x - 9, pivot.y - 9, 19, 4, _paint)
	for side in [-7, 7]:
		_box(pivot.x + side - 2, pivot.y - 9, 5, 5, INK)
		_box(pivot.x + side - 1, pivot.y - 8, 3, 3, EDGE)
	_box(pivot.x - 6, pivot.y - 6, 13, 7, INK)
	_box(pivot.x - 3, pivot.y - 4, 7, 3, signal_color)
	_stripes(hook - Vector2i(5, 4), Vector2i(11, 8))
	var spread := (width >> 1) - 9
	var base := hook.y + int(Rig.SLING)
	_box(hook.x - spread, base - 2, spread * 2 + 1, 2, INK)
	for side in [-1, 1]:
		var lug := Vector2i(hook.x + spread * side, base - 1)
		_line(hook + Vector2i(0, 3), lug, INK, 2)
		_box(lug.x - 2, lug.y - 2, 5, 3, INK)
		_box(lug.x - 1, lug.y - 1, 3, 1, GOLD if attached else EDGE)
	if live.block != "lost":
		var lock_age := _accent_age("landed") if active and live.block == "seated" else -1
		_beam(beam, width, lock_age)
		if active and live.block in ["hooked", "air"] and landing.get("draft", 0) != 0:
			_gust(beam, width, landing.draft)


func _gust(beam: Vector2i, width: int, draft: float) -> void:
	var side := int(signf(draft))
	for i in ceili(absf(draft) / 20.0):
		var tip := beam - Vector2i(side * ((width >> 1) - 1 + 6 * i), 9)
		for dy in [-2, 2]:
			var tail := tip + Vector2i(-side * 2, dy)
			_line(tail, tip, INK, 3)
			_line(tail, tip, LIGHT)


func _guide(live: Dictionary, beam: Vector2i, width: int, color: Color) -> void:
	var impact: Vector2 = live.impact
	if not impact.is_finite():
		return
	for point: Vector2 in live.guide:
		var dot := Vector2i(point.round())
		if dot.y > beam.y + 5:
			_box(dot.x - 1, dot.y - 1, 3, 3, Color(INK, 0.53))
			_box(dot.x, dot.y, 1, 1, color)
	var x := roundi(impact.x) - (width >> 1)
	var y := roundi(impact.y) - (int(Rig.HEIGHT) >> 1)
	_box(x, y, width, int(Rig.HEIGHT), Color(INK, 0.17))
	for side in 2:
		var edge := x + side * (width - 1)
		_box(edge, y, 1, 10, color)
		_box(edge - side * 5, y, 6, 2, color)
		_box(edge - side * 5, y + 8, 6, 2, color)


func _beam(center: Vector2i, width: int, lock_age: int) -> void:
	var x := center.x - (width >> 1)
	var y := center.y - (int(Rig.HEIGHT) >> 1)
	_box(x, y, width, int(Rig.HEIGHT), INK)
	_box(x + 1, y + 1, width - 2, 8, RUST)
	_box(x + 1, y + 1, width - 2, 5, Color("#eb8f39"))
	_box(x + 1, y + 1, width - 2, 2, GOLD)
	_box(x + 2, y + 1, width - 4, 1, LIGHT)
	_box(x + 2, y + 7, width - 4, 1, GOLD)
	for nail in range(x + 11, x + width - 10, 11):
		_box(nail, y + 4, 5, 1, RUST)
	for end in [x + 3, x + width - 9]:
		_box(end, y, 6, 10, INK)
		_box(end + 1, y + 1, 4, 8, MINT if lock_age >= 0 else STEEL)
		_box(end + 2, y + 2, 2, 2, LIGHT)
		_box(end + 2, y + 6, 2, 2, SHADE)
		if lock_age >= 0:
			_box(end + 1, y + 7 - (lock_age >> 1), 4, 1, LIGHT)
