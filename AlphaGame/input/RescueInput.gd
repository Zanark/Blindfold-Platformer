class_name RescueInput
extends RefCounted

const TubeGeometry = preload("res://ui/TubeGeometry.gd")

signal interrupted(reason: String)

const WORLD_SIZE := Vector2(320.0, 180.0)
const BOX_HALF := Vector2(8.0, 8.0)
const BOX_IDS := ["B1", "B2"]
const DRAG_CSS := 8.0
const FINGER_LIFT := 16.0
const REPEAT_DELAY := 0.18
const REPEAT_INTERVAL := 0.04

enum PointerKind { NONE, MOUSE, TOUCH }

var _attempt_id := -1
var _commands: Array = []
var _pending_take := ""
var _take_dispatched := false
var _take_tick := -1
var _take_phase := ""
var _aim_box := ""
var _requested := Vector2i.ZERO
var _aim_inside := true
var _aim_at_pickup := true

var _owner := Vector3i.ZERO
var _extra_contacts: Dictionary = {}
var _press_box := ""
var _press_is_pickup := false
var _down := Vector2.ZERO
var _threshold_squared := 0.0
var _dragging := false

var _keys: Dictionary = {}
var _repeat_key := 0
var _repeat_direction := Vector2i.ZERO
var _repeat_step := 1
var _repeat_remaining := 0.0
var _curved := false


func bind(next_attempt_id: int) -> void:
	_attempt_id = next_attempt_id
	suspend()
	_aim_box = ""
	_requested = Vector2i.ZERO
	_aim_inside = true
	_aim_at_pickup = true


func suspend() -> void:
	_retire_pointer()
	_extra_contacts.clear()
	_keys.clear()
	stop_repeat()
	_commands.clear()
	_clear_pending_take()


func handle(
	event: InputEvent, stage_rect: Rect2, pixel_ratio: float, model: Object,
	slot_at: Callable, keyboard_on_stage: bool, curved := false
) -> bool:
	_curved = curved
	if not keyboard_on_stage:
		stop_repeat()
	if event is InputEventKey:
		return _handle_key(event, model, keyboard_on_stage)
	# Godot's emulated mouse events remain available to native GUI controls.
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return false
	if event is InputEventScreenTouch:
		var contact := Vector3i(PointerKind.TOUCH, event.device, event.index)
		if event.canceled:
			if contact != _owner:
				return _extra_contacts.erase(contact)
			suspend()
			interrupted.emit("pointercancel")
			return true
		return _pointer_edge(
			contact, event.pressed, event.position, stage_rect, pixel_ratio, model, slot_at
		)
	if event is InputEventScreenDrag:
		return _pointer_move(
			Vector3i(PointerKind.TOUCH, event.device, event.index), event.position, stage_rect, slot_at
		)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		return _pointer_edge(
			Vector3i(PointerKind.MOUSE, event.device, 0), event.pressed, event.position,
			stage_rect, pixel_ratio, model, slot_at
		)
	if event is InputEventMouseMotion:
		return _pointer_move(
			Vector3i(PointerKind.MOUSE, event.device, 0), event.position, stage_rect, slot_at
		)
	return false


func take(id: String, model: Object) -> bool:
	if has_gesture():
		return false
	var state := _snapshot(model)
	return _live(state) and _selection(state).is_empty() and _queue_take(id, state, model)


func cancel(model: Object) -> void:
	_retire_pointer()
	stop_repeat()
	var state := _snapshot(model)
	if _live(state):
		var held := _selection(state)
		if not held.is_empty():
			_queue_cancel(state, held)


func drain() -> Array:
	var batch := _commands
	_commands = []
	if not _pending_take.is_empty():
		_take_dispatched = true
	return batch


func commands_applied() -> void:
	# Acknowledge the drained batch after the fixed tick, not on transfer to the shell.
	if _take_dispatched:
		_clear_pending_take()


func preview(model: Object) -> Dictionary:
	var state := _snapshot(model)
	var held := _selection(state) if not state.is_empty() else ""
	var requested := _requested if not held.is_empty() else Vector2i.ZERO
	var result := {
		"held": held, "requested": requested, "center": Vector2(requested),
		"allowed": false, "reason": ""
	}
	if held.is_empty():
		return result
	if not _aim_inside:
		result.reason = "outside_stage"
	elif not _live(state):
		result.reason = "inactive"
	elif state.get("held", "") != held:
		result.reason = "pending_take"
	else:
		var placement: Dictionary = model.placement(requested)
		result.center = placement["center"]
		result.allowed = placement["allowed"]
		result.reason = placement["reason"]
	return result


func update_repeat(delta: float, model: Object) -> void:
	if _repeat_key == 0:
		return
	if delta >= 0.25 or not is_finite(delta):
		stop_repeat()
		return
	if delta <= 0.0:
		return
	_repeat_remaining -= delta
	if _repeat_remaining > 0.000000001:
		return
	var state := _snapshot(model)
	if not _live(state) or _selection(state).is_empty():
		stop_repeat()
		return
	while _repeat_remaining <= 0.000000001:
		_step_aim(_repeat_direction * _repeat_step)
		_repeat_remaining += REPEAT_INTERVAL


func stop_repeat() -> void:
	_repeat_key = 0


func has_gesture() -> bool:
	return _owner != Vector3i.ZERO


func _pointer_edge(
	contact: Vector3i, pressed: bool, position: Vector2, stage_rect: Rect2,
	pixel_ratio: float, model: Object, slot_at: Callable
) -> bool:
	if not pressed:
		if contact != _owner:
			return _extra_contacts.erase(contact)
		_latch_drag(position)
		var drop := not _press_box.is_empty() and (not _press_is_pickup or _dragging)
		var box := _press_box
		var raised := _owner.x == PointerKind.TOUCH and _dragging
		_retire_pointer()
		if drop:
			var state := _snapshot(model)
			if _live(state) and _selection(state) == box:
				_aim_pointer(position, stage_rect, raised, slot_at)
				if _aim_inside:
					_queue_place()
				else:
					_queue_cancel(state, box)
		return true

	if contact == _owner or _extra_contacts.has(contact):
		return true
	if has_gesture():
		_extra_contacts[contact] = true
		return true
	if not stage_rect.has_area():
		return false
	var slot := _slot(position, slot_at)
	var in_stage := stage_rect.has_point(position) and _in_world(_world_point(position, stage_rect))
	if slot.is_empty() and not in_stage:
		return false
	var state := _snapshot(model)
	if not _live(state):
		return false

	stop_repeat()
	_owner = contact
	_down = position
	var ratio := pixel_ratio if is_finite(pixel_ratio) and pixel_ratio > 0.0 else 1.0
	_threshold_squared = (DRAG_CSS * ratio) ** 2
	var held := _selection(state)
	if not held.is_empty():
		if in_stage and slot.is_empty():
			_press_box = held
			_aim_pointer(position, stage_rect, false, Callable())
	elif not slot.is_empty():
		if _queue_take(slot, state, model):
			_press_box = slot
			_press_is_pickup = true
	else:
		var target := _hit_box(_world_point(position, stage_rect), state, model)
		if not target.is_empty():
			_track_take(target, state)
			_press_box = target
			_press_is_pickup = true
	return true


func _pointer_move(
	contact: Vector3i, position: Vector2, stage_rect: Rect2, slot_at: Callable
) -> bool:
	if contact != _owner:
		return _extra_contacts.has(contact)
	_latch_drag(position)
	if not _press_box.is_empty() and (not _press_is_pickup or _dragging) and _aim_box == _press_box:
		_aim_pointer(position, stage_rect, _owner.x == PointerKind.TOUCH and _dragging, slot_at)
	return true


func _retire_pointer() -> void:
	_owner = Vector3i.ZERO
	_press_box = ""
	_press_is_pickup = false
	_dragging = false


func _latch_drag(position: Vector2) -> void:
	_dragging = _dragging or position.distance_squared_to(_down) >= _threshold_squared


func _aim_pointer(position: Vector2, stage_rect: Rect2, raised: bool, slot_at: Callable) -> void:
	_aim_at_pickup = false
	_aim_inside = false
	if not stage_rect.has_area():
		return
	var clearance := stage_rect
	if raised:
		clearance.size.y += FINGER_LIFT * stage_rect.size.y / WORLD_SIZE.y
	if not clearance.has_point(position) or not _slot(position, slot_at).is_empty():
		return
	var point := _world_point(position, stage_rect)
	if raised:
		point.y -= FINGER_LIFT
	# Test the unrounded aim first; a legal tap near the edge can round to 320 or 180.
	_aim_inside = _in_world(point)
	_requested = _rounded(point)


func _handle_key(event: InputEventKey, model: Object, keyboard_on_stage: bool) -> bool:
	var key := event.keycode if event.keycode != 0 else event.physical_keycode
	var identity := event.physical_keycode if event.physical_keycode != 0 else key
	if not event.pressed and _keys.erase(identity):
		if _repeat_key == identity:
			stop_repeat()
		return true
	if key == KEY_SHIFT:
		_repeat_step = 8 if event.pressed else 1
		return false
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		stop_repeat()
		return false
	var direction := _arrow_direction(key)
	if direction == Vector2i.ZERO and key not in [KEY_1, KEY_2, KEY_KP_1, KEY_KP_2, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		return false
	if not keyboard_on_stage:
		return _keys.has(identity)
	if not event.pressed or event.echo or _keys.has(identity):
		return true
	if has_gesture():
		_keys[identity] = true
		return true
	var state := _snapshot(model)
	if not _live(state):
		return false
	_keys[identity] = true
	var held := _selection(state)
	if direction != Vector2i.ZERO:
		if not held.is_empty():
			_repeat_step = 8 if event.shift_pressed else 1
			_step_aim(direction * _repeat_step)
			_repeat_key = identity
			_repeat_direction = direction
			_repeat_remaining = REPEAT_DELAY
	elif key == KEY_SPACE:
		if state.get("phase", "") == "ready":
			_commands.append(["GO"])
	elif key == KEY_ENTER or key == KEY_KP_ENTER:
		if not held.is_empty() and _aim_inside:
			_queue_place()
	elif held.is_empty():
		_queue_take("B1" if key == KEY_1 or key == KEY_KP_1 else "B2", state, model)
	return true


func _step_aim(step: Vector2i) -> void:
	_requested = (_requested + step).clamp(Vector2i.ZERO, Vector2i(WORLD_SIZE) - Vector2i.ONE)
	_aim_at_pickup = false
	_aim_inside = true


func _snapshot(model: Object) -> Dictionary:
	if model == null:
		return {}
	var state: Dictionary = model.snapshot()
	if _attempt_id >= 0 and state.get("attempt_id", _attempt_id) != _attempt_id:
		return {}
	return state


func _selection(state: Dictionary) -> String:
	var held: String = state.get("held", "")
	if _take_dispatched and (
		not held.is_empty() or state.get("tick", -1) != _take_tick or state.get("phase", "") != _take_phase
	):
		_clear_pending_take()
	if held.is_empty():
		held = _pending_take
	if held != _aim_box:
		_aim_box = held
		_aim_at_pickup = true
	if _aim_at_pickup:
		_set_pickup_aim(state, held)
	return held


func _set_pickup_aim(state: Dictionary, id: String) -> void:
	_requested = _rounded(_box_center(state, id))
	_aim_at_pickup = true
	_aim_inside = true


func _queue_take(id: String, state: Dictionary, model: Object) -> bool:
	if id.is_empty() or not model.can_take(id):
		return false
	_track_take(id, state)
	return true


func _track_take(id: String, state: Dictionary) -> void:
	stop_repeat()
	_commands.append(["TAKE", id])
	_pending_take = id
	_take_dispatched = false
	_take_tick = state.get("tick", -1)
	_take_phase = state.get("phase", "")
	_aim_box = id
	_set_pickup_aim(state, id)


func _clear_pending_take() -> void:
	_pending_take = ""
	_take_dispatched = false


func _queue_place() -> void:
	_commands.append(["PLACE", _requested.x, _requested.y])


func _queue_cancel(state: Dictionary, held: String) -> void:
	_set_pickup_aim(state, held)
	_commands.append(["CANCEL"])


func _hit_box(point: Vector2, state: Dictionary, model: Object) -> String:
	var boxes: Dictionary = state.get("boxes", {})
	var candidates: Array[String] = []
	var nearest := INF
	for id in BOX_IDS:
		if not boxes.has(id):
			continue
		var center := _box_center(state, id)
		if not Rect2(center - BOX_HALF, BOX_HALF * 2.0).has_point(point):
			continue
		var distance := point.distance_squared_to(center)
		if distance < nearest:
			candidates.push_front(id)
			nearest = distance
		else:
			candidates.push_back(id)
	for id in candidates:
		if model.can_take(id):
			return id
	return ""


static func _live(state: Dictionary) -> bool:
	return state.get("phase", "") in ["ready", "running", "gift"]


static func _box_center(state: Dictionary, id: String) -> Vector2:
	var boxes: Dictionary = state.get("boxes", {})
	var box: Dictionary = boxes.get(id, {})
	return box.get("center", Vector2.ZERO)


static func _slot(position: Vector2, slot_at: Callable) -> String:
	return slot_at.call(position) if slot_at.is_valid() else ""


func _world_point(position: Vector2, stage_rect: Rect2) -> Vector2:
	if _curved:
		return TubeGeometry.from_display(position, stage_rect, WORLD_SIZE)
	return (position - stage_rect.position) / stage_rect.size * WORLD_SIZE


static func _in_world(point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, WORLD_SIZE).has_point(point)


static func _rounded(point: Vector2) -> Vector2i:
	return Vector2i(floori(point.x + 0.5), floori(point.y + 0.5))


static func _arrow_direction(key: int) -> Vector2i:
	match key:
		KEY_LEFT: return Vector2i.LEFT
		KEY_RIGHT: return Vector2i.RIGHT
		KEY_UP: return Vector2i.UP
		KEY_DOWN: return Vector2i.DOWN
	return Vector2i.ZERO
