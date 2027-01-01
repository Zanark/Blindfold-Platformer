extends SceneTree

const HUD = preload("res://ui/RescueHUD.gd")
const AREA := Vector2(390, 844)
const FIELD := Vector2i(320, 696)
const OFFSET := Vector2i(17, 97)
const INITIAL := Vector2(124, 34)
const RAIL := 43.0
const BEAM_Y := RAIL + 15.0

var _view: SubViewport
var _hud: HUD
var _events: Array = []
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for ratio in [1, 3]:
		_view = SubViewport.new()
		_view.size = Vector2i(AREA * ratio)
		root.add_child(_view)
		_hud = HUD.new()
		_view.add_child(_hud)
		_hud.aimed.connect(func(target: Vector2) -> void: _events.append(["aim", target]))
		_hud.dragged.connect(func(target: Vector2) -> void: _events.append(["drag", target]))
		_hud.invoked.connect(func(action: String) -> void: _events.append(action))
		_hud.fit(AREA * ratio, ratio, true)
		_live()
		_grab_and_flick(ratio)
		_tap_and_mouse(ratio)
		_interruptions(ratio)
		_view.free()
	print("Touch: two densities, %d failures." % _failures)
	quit(int(_failures > 0))


func _live() -> void:
	var point := Vector2(OFFSET) + Vector2(INITIAL.x, RAIL + INITIAL.y)
	_hud.bind_rig({"pivot": Vector2(INITIAL.x, RAIL), "cable": INITIAL.y,
		"foot": Vector2(92, 128), "travel_x": 0, "travel_y": 0, "block": "hooked", "riding": false},
		FIELD, OFFSET, point, point + Vector2(0, 15), 52, false, false)
	_hud.present({"screen": "ready", "hooked": true})


func _grab_and_flick(ratio: int) -> void:
	var ui := _hud.geometry()
	var beam: Rect2 = ui.beam
	var pickup: Rect2 = ui.pickup
	var point := beam.get_center()
	point.x = pickup.end.x + 6 * ratio
	var scale := Vector2(FIELD) / (AREA * ratio)
	_events.clear()
	_touch(point, true)
	_check(_hud.geometry().grab and _matches(0, "aim", INITIAL), "forgiving pickup jumped the target")
	var marker: Vector2 = _hud.geometry().aim_marker
	_check(marker.is_finite() and marker.y < point.y and _hud.geometry().beam == beam,
		"press must mark aim immediately, not move the physical beam")
	_touch(point + Vector2(20, 30) * ratio, true, 1)
	_swipe(point + Vector2(20, 30) * ratio, 1)
	_touch(point, false, 1)
	_swipe(point + Vector2(20, 30) * ratio, 0, 5)
	_touch(point, false, 0, 5, true)
	_mouse_drag(point + Vector2(20, 30) * ratio, InputEvent.DEVICE_ID_EMULATION)
	_check(_events.size() == 1 and _hud.geometry().grab, "another finger, device or emulated mouse steered")

	_swipe(point + Vector2(0, 0.5) * ratio)
	_check(_events.size() == 1, "subpixel jitter moved the winch")
	_swipe(point + Vector2(0, 1.75) * ratio)
	var delta := _y_at(1) - INITIAL.y
	_check(delta > 0 and delta < 1.75 * ratio * scale.y, "small vertical travel must ease in")
	_swipe(point + Vector2(0, -3) * ratio)
	_check(_matches(2, "drag", INITIAL - Vector2(0, 3 * ratio) * scale),
		"touch should reach full travel before the old 4px threshold")
	var flick := Vector2(24, -11) * ratio
	_touch(point + flick, false)
	_check(_events.size() == 5 and _matches(3, "drag", INITIAL + flick * scale)
		and _events[4] == "RELEASE", "last touch coordinate must arrive before release")
	_check(not _hud.geometry().grab and not _hud.geometry().aim_marker.is_finite()
		and _hud.geometry().beam == beam, "release left the marker visible or moved the beam")


func _tap_and_mouse(ratio: int) -> void:
	var scale := Vector2(FIELD) / (AREA * ratio)
	var point: Vector2 = _hud.geometry().beam.get_center()
	_events.clear()
	_touch(point, true)
	_touch(point, false)
	_check(_events.size() == 2 and _matches(0, "aim", INITIAL) and _events[1] == "RELEASE",
		"a simple drop should not request accelerated motion")
	_events.clear()
	var empty := Vector2(280, 400) * ratio
	var final := empty + Vector2(8, -6) * ratio
	_touch(empty, true)
	_touch(final, false)
	_check(_events.size() == 2 and _matches(1, "aim", final * scale - Vector2(OFFSET) - Vector2(0, BEAM_Y)),
		"off-rig touch should aim without releasing")
	_events.clear()
	_mouse_button(point, true)
	_mouse_drag(point + Vector2(3, 3) * ratio)
	_mouse_button(point + Vector2(7, 9) * ratio, false)
	_check(_events.size() == 4 and _matches(1, "aim", INITIAL + Vector2(3, 0) * ratio * scale)
		and _matches(2, "aim", INITIAL + Vector2(7, 9) * ratio * scale) and _events[3] == "RELEASE",
		"mouse coordinates or unchanged mouse deadzone")


func _interruptions(ratio: int) -> void:
	var point: Vector2 = _hud.geometry().hook
	var blocked: Vector2 = _hud.geometry().buttons.PAUSE.get_center()
	var outside := Vector2(-1, point.y)
	for end: Vector2 in [point, blocked, outside]:
		_touch(point, true)
		_events.clear()
		_touch(end, false, 0, 4, end == point)
		_check(_events.is_empty() and not _hud.geometry().grab, "cancelled, UI or outside release committed")
	_touch(point, true)
	_events.clear()
	_swipe(outside)
	_touch(point, false)
	_check(_events.is_empty(), "pointer return after leaving the viewport released the beam")
	_mouse_button(point, true)
	_events.clear()
	_mouse_drag(point + Vector2(10, 0), 0, 0)
	_mouse_button(point, false)
	_check(_events.is_empty(), "mouse motion without a held button must cancel")
	_touch(point, true)
	_events.clear()
	_hud.present({"screen": "paused", "endless": false, "hooked": true})
	_live()
	_touch(point, false)
	_check(_events.is_empty() and not _hud.geometry().aim_marker.is_finite(), "pause kept the previous grab")
	_touch(point, true)
	_events.clear()
	_hud.fit(AREA * ratio + Vector2(1, 0), ratio, true)
	_touch(point, false)
	_check(_events.is_empty() and not _hud.geometry().grab, "resize kept the previous grab")


func _touch(point: Vector2, down: bool, index := 0, device := 4, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.device = device
	event.index = index
	event.position = point
	event.pressed = down
	event.canceled = canceled
	_view.push_input(event, true)


func _swipe(point: Vector2, index := 0, device := 4) -> void:
	var event := InputEventScreenDrag.new()
	event.device = device
	event.index = index
	event.position = point
	_view.push_input(event, true)


func _mouse_button(point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	_view.push_input(event, true)


func _mouse_drag(point: Vector2, device := 0, mask := MOUSE_BUTTON_MASK_LEFT) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	event.device = device
	event.button_mask = mask
	_view.push_input(event, true)


func _matches(index: int, kind: String, target: Vector2) -> bool:
	return index < _events.size() and _events[index] is Array and _events[index][0] == kind \
		and _events[index][1].is_equal_approx(target)


func _y_at(index: int) -> float:
	return _events[index][1].y if index < _events.size() and _events[index] is Array else -INF


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		printerr(message)
