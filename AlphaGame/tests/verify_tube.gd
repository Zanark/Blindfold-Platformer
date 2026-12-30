extends SceneTree

const MainScene = preload("res://app/Main.tscn")
const TubeGeometry = preload("res://ui/TubeGeometry.gd")
const WORLD := Vector2(320, 180)

# Fixed UVs solved offline from the specified curve, not from TubeGeometry at runtime.
const CURVED_UV := {
	Vector2(79, 56): Vector2(0.2618319800, 0.3265403973),
	Vector2(9, 48): Vector2(0.0611347888, 0.2857965975),
	Vector2(311, 48): Vector2(0.9388652112, 0.2857965975),
	Vector2(319.75, 90): Vector2(0.9638212590, 0.5),
	Vector2(112, 108): Vector2(0.3588250646, 0.5918366480),
	Vector2(112, 124): Vector2(0.3588252591, 0.6734619556),
}
# At these symmetric corners |q| is about (0.982, 0.996): inside the
# rectangular extent of the glass, but outside its rounded contour.
const CORNER := 0.026

var _section := ""
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_section = "guard"
	var guard: Vector2 = TubeGeometry.GUARD
	var radius: float = TubeGeometry.PROFILE.z
	# The rounded-box distance increases toward each corner. The logical
	# corner's distance from the arc center therefore bounds all four edges.
	var corner := (Vector2.ONE * radius - guard / (WORLD.y * 0.5 + guard.y)).max(Vector2.ZERO)
	_expect(corner.length() < radius, "the glass encloses the logical image on all four sides")
	for curved in [true, false]:
		_verify_case(Vector2i(1024, 640), 1, false, curved)
		_verify_case(Vector2i(390, 844), 3, true, curved)
	print("Tube: %d failed checks" % _failures)
	quit(1 if _failures else 0)


func _verify_case(css: Vector2i, ratio: int, touch: bool, curved: bool) -> void:
	_section = "%s DPR %d %s CRT %s" % [css, ratio, "touch" if touch else "mouse", "on" if curved else "off"]
	var before := _failures
	var viewport := SubViewport.new()
	viewport.size = css * ratio
	viewport.disable_3d = true
	root.add_child(viewport)
	var flow := MainScene.instantiate() as Control
	viewport.add_child(flow)
	flow.set_process(false)
	flow.set_physics_process(false)
	flow._pixel_ratio = ratio
	flow._fit()
	var frame: Rect2 = flow._stage_rect
	_expect(frame.has_area() and Rect2(Vector2.ZERO, Vector2(viewport.size)).encloses(frame)
		and is_equal_approx(frame.size.x / frame.size.y, WORLD.x / WORLD.y), "the HUD fits the logical screen")
	var surface_rect: Rect2 = flow._surface.get_rect()
	_expect(surface_rect.is_equal_approx(frame), "the texture uses the fitted input rectangle")
	if flow._crt_enabled != curved:
		flow._hud.invoked.emit("SETTINGS")
		flow._hud.invoked.emit("CRT")
		flow._hud.invoked.emit("BACK")
	flow._hud.invoked.emit("LEVELS")
	flow._hud.invoked.emit("ROOM_L01")
	_expect(flow._attempt != null, "selecting L01 opens a real attempt")
	if frame.has_area() and flow._attempt != null:
		_verify_corners(flow, frame, touch, curved)
		_verify_threshold(flow, frame, touch, curved, ratio)
		_verify_edges(flow, frame, touch, curved)
		flow._hud.invoked.emit("RETRY")
		_take_shelf(flow, frame, touch)
		_verify_settings(flow, frame, curved, not touch)
		_verify_clear(flow, frame, touch, curved)
	viewport.free()
	print("Tube %s: %s" % [_section, "PASS" if before == _failures else "FAIL"])


func _verify_corners(flow: Control, frame: Rect2, touch: bool, curved: bool) -> void:
	var ready := _state(flow)
	_same([ready.level_id, ready.phase, ready.tick], ["L01", "ready", 0], "stationary first room")
	for u in [CORNER, 1.0 - CORNER]:
		for v in [CORNER, 1.0 - CORNER]:
			var point := frame.position + frame.size * Vector2(u, v)
			_button(flow, point, true, touch)
			_same(flow._input_adapter.has_gesture(), not curved, "only the flat screen owns a corner press")
			_button(flow, point, false, touch)
	_ticks(flow, 2)
	_same(_state(flow), ready, "corners do not pick up a box or start the walk")


func _verify_threshold(flow: Control, frame: Rect2, touch: bool, curved: bool, ratio: int) -> void:
	# These opposite rack edges are valid in their own modes, but miss B1 with the other map.
	var rack := _display(frame, Vector2(79 if curved else 65, 56), curved)
	for distance in [7.75, 8.0]:
		var drag: bool = distance == 8.0
		var release := rack + Vector2(distance * ratio, 0)
		_button(flow, rack, true, touch)
		_move(flow, release, touch)
		_button(flow, release, false, touch)
		var commands: Array = flow._queued
		_same(commands.size(), 2 if drag else 1, "%s CSS px uses the physical threshold" % distance)
		_same(commands.front() if not commands.is_empty() else [], ["TAKE", "B1"], "visible rack pickup")
		_ticks(flow, 1)
		var state := _state(flow)
		_same([state.held, state.boxes.B1.state, state.motion, state.tick], [
			"" if drag else "B1", "falling" if drag else "held", "ground", 0,
		], "pickup drag commits at the threshold; a tap only reserves")
		flow._hud.invoked.emit("RETRY")


func _verify_edges(flow: Control, frame: Rect2, touch: bool, curved: bool) -> void:
	_take_shelf(flow, frame, touch)
	for logical in [Vector2(9, 48), Vector2(311, 48)]:
		var point := _display(frame, logical, curved)
		_button(flow, point, true, touch)
		_preview(flow, Vector2i(logical), logical, "")
		_button(flow, point, false, touch)
		_ticks(flow, 1)
		var placed := _state(flow)
		_same([placed.boxes.B1.center, placed.boxes.B1.state, placed.motion],
			[logical, "falling", "ground"], "near-side placement commits at the true image position")
		_tap(flow, point, touch)
		_ticks(flow, 1)
		_same(_state(flow).held, "B1", "the same visible near-side box can be picked up again")

	var held_box: Dictionary = _state(flow).boxes.B1
	var edge := _display(frame, Vector2(319.75, 90), curved)
	_button(flow, edge, true, touch)
	_preview(flow, Vector2i(320, 90), Vector2(320, 90), "bounds")
	_button(flow, edge, false, touch)
	_ticks(flow, 1)
	_same(_state(flow).boxes.B1, held_box, "rounding an inside aim to x=320 cannot place the box")

	var corner := frame.position + frame.size * CORNER
	_button(flow, corner, true, touch)
	if not curved:
		_preview(flow, Vector2i(8, 5), Vector2(8, 5), "bounds")
	_button(flow, corner, false, touch)
	if curved:
		_same(flow._queued, [], "rounded glass does not issue a drop command")
	_ticks(flow, 1)
	_same(_state(flow).boxes.B1, held_box, "a corner release cannot consume the held box")

	_button(flow, frame.get_center(), true, touch)
	if touch:
		# Raw finger is just below the fitted frame; the raised logical aim is still inside.
		_move(flow, frame.position + frame.size * Vector2(0.45, 1.01), true)
		var lower := Vector2i(143, 176) if curved else Vector2i(144, 166)
		_preview(flow, lower, Vector2(lower), "bounds" if curved else "")
	var outside := Vector2(frame.end.x + 2.0 * flow._pixel_ratio, frame.get_center().y)
	_move(flow, outside, touch)
	_same(flow._preview.get("reason"), "outside_stage", "the held preview leaves the picture")
	_button(flow, outside, false, touch)
	_same(flow._queued, [["CANCEL"]], "off-stage release cancels only the aim")
	_ticks(flow, 1)
	_same([_state(flow).held, _state(flow).boxes.B1, _state(flow).motion],
		["B1", held_box, "ground"], "off-stage release retains the same held wood and cannot launch")


func _verify_settings(flow: Control, frame: Rect2, curved: bool, landscape: bool) -> void:
	if landscape:
		_expect(_control(flow, "pause").position.x >= frame.end.x, "Pause is on the right-hand GUI shelf")
	var reserved := _state(flow)
	_gui_click(flow, "pause")
	_same(flow._screen, "paused", "the out-of-picture GUI pauses independently of the CRT")
	_gui_click(flow, "settings")
	_gui_click(flow, "pace")
	_gui_click(flow, "motion")
	var settings_buttons: Dictionary = flow._hud.geometry().buttons
	var surface_rect: Rect2 = flow._surface.get_rect()
	var texture: Texture2D = flow._surface.texture
	var hero := flow._stage.get_node_or_null("Milo") as AnimatedSprite2D
	_expect(hero != null, "the native source stage has its animated hero")
	if hero == null:
		return
	var atlas := hero.sprite_frames
	for enabled in [not curved, curved]:
		_gui_click(flow, "crt")
		_ticks(flow, 2)
		_same([flow._screen, flow._crt_enabled, flow._pace, flow._attempt_pace,
			flow._motion_mode, flow._reduced_motion], ["settings", enabled, 75, 100, "reduced", true],
			"CRT toggles preserve settings and the pending pace change")
		_same(_state(flow), reserved, "CRT does not advance, reset or release the paused attempt")
		_same(flow._hud.geometry().buttons, settings_buttons, "settings hit areas do not move")
		_same(flow._surface.get_rect(), surface_rect, "CRT does not move the texture rectangle")
		_same(flow._stage_rect, frame, "CRT does not move the fitted input rectangle")
		_expect(flow._surface.material is ShaderMaterial if enabled else flow._surface.material == null,
			"CRT off really removes the picture material")
		_same([flow._surface.texture, hero.sprite_frames, flow._stage.get_viewport().size],
			[texture, atlas, Vector2i(WORLD)], "the logical viewport and source art are shared by both modes")
		_expect(flow._stage.material == null and flow._hud.material == null,
			"CRT is not applied on the source world or GUI")
	_gui_click(flow, "back")
	_gui_click(flow, "resume")
	_same([flow._screen, flow._confirm], ["paused", "B1"], "resume still requires the reserved slot")
	_gui_click(flow, "b1")
	_same([flow._screen, _state(flow)], ["running", reserved],
		"confirm resumes with the same held box and clock")


func _verify_clear(flow: Control, frame: Rect2, touch: bool, curved: bool) -> void:
	_ticks(flow, 99)
	var target := _display(frame, Vector2(112, 124 if touch else 108), curved)
	if touch:
		_button(flow, _display(frame, Vector2(79, 56), curved), true, true)
		_move(flow, target, true)
	else:
		_button(flow, target, true, false)
	_preview(flow, Vector2i(112, 108), Vector2(112, 104), "")
	_button(flow, target, false, touch)
	_same(flow._queued, [["PLACE", 112, 108]], "release queues only the exact requested center")
	_ticks(flow, 1)
	var placed := _state(flow)
	_same([placed.tick, placed.held, placed.boxes.B1.center, placed.boxes.B1.state, placed.motion],
		[100, "", Vector2(112, 104), "rest", "ground"], "L01 commits the snapped center without launching")
	_ticks(flow, 63)
	_same([_state(flow).tick, _state(flow).boxes.B1.state, _state(flow).motion],
		[163, "rest", "ground"], "no early launch before real shoe contact")
	_ticks(flow, 1)
	_same([_state(flow).tick, _state(flow).boxes.B1.state, _state(flow).motion, _state(flow).foot],
		[164, "spent", "rise", Vector2(98, 112)], "only the intended contact spends the case")
	_ticks(flow, 411)
	_same([flow._screen, _state(flow).tick, flow._cleared.is_empty()],
		["running", 575, true], "the exit has not cleared a tick early")
	_ticks(flow, 1)
	_same([flow._screen, _state(flow).tick, _state(flow).foot, flow._cleared.keys()],
		["clear", 576, Vector2(304, 112), ["L01"]], "this input path clears L01 at the canonical exit tick")


func _take_shelf(flow: Control, frame: Rect2, touch: bool) -> void:
	var slot := _control(flow, "b1")
	_expect(not slot.intersects(frame) and flow._hud.slot_at(slot.get_center()) == "B1",
		"the physical shelf target is not part of the warped picture")
	_tap(flow, slot.get_center(), touch)
	_ticks(flow, 1)
	var state := _state(flow)
	_same([state.held, state.tick, state.foot], ["B1", 0, Vector2(16, 112)], "shelf pickup starts at tick zero")


func _preview(flow: Control, requested: Vector2i, center: Vector2, reason: String) -> void:
	var preview: Dictionary = flow._preview
	_same([preview.get("requested"), preview.get("center"), preview.get("reason"), preview.get("allowed")],
		[requested, center, reason, reason.is_empty()], "logical aim and placement validity")


func _display(frame: Rect2, logical: Vector2, curved: bool) -> Vector2:
	var uv: Vector2 = CURVED_UV[logical] if curved else logical / WORLD
	return frame.position + frame.size * uv


func _control(flow: Control, action: String) -> Rect2:
	var geometry: Dictionary = flow._hud.geometry()
	var rect: Array = geometry.buttons.get(action, [])
	_expect(rect.size() == 4 and geometry.button_enabled.get(action, false), "%s is an enabled GUI target" % action)
	return Rect2(rect[0], rect[1], rect[2], rect[3]) if rect.size() == 4 else Rect2()


func _gui_click(flow: Control, action: String) -> void:
	var rect := _control(flow, action)
	if not rect.has_area():
		return
	var point := rect.get_center()
	_button(flow, point, true, false)
	_expect(flow._hud.owns_pointer_press() and not flow._input_adapter.has_gesture(),
		"%s is owned by native GUI, not the picture adapter" % action)
	_button(flow, point, false, false)


func _tap(flow: Control, point: Vector2, touch: bool) -> void:
	_button(flow, point, true, touch)
	_button(flow, point, false, touch)


func _button(flow: Control, point: Vector2, pressed: bool, touch: bool) -> void:
	if touch:
		var event := InputEventScreenTouch.new()
		event.position = point
		event.pressed = pressed
		flow.get_viewport().push_input(event, true)
	else:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = pressed
		flow.get_viewport().push_input(event, true)


func _move(flow: Control, point: Vector2, touch: bool) -> void:
	if touch:
		var event := InputEventScreenDrag.new()
		event.position = point
		flow.get_viewport().push_input(event, true)
	else:
		var event := InputEventMouseMotion.new()
		event.position = point
		event.global_position = point
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		flow.get_viewport().push_input(event, true)


func _ticks(flow: Control, count: int) -> void:
	for index in count:
		flow._last_update_ms = Time.get_ticks_msec()
		flow._physics_process(1.0 / 60.0)


func _state(flow: Control) -> Dictionary:
	return flow._attempt.snapshot()


func _same(actual: Variant, expected: Variant, details: String) -> void:
	_expect(actual == expected, "%s: expected %s, got %s" % [details, str(expected), str(actual)])


func _expect(condition: bool, details: String) -> void:
	if not condition:
		_failures += 1
		push_error("%s / %s" % [_section, details])
