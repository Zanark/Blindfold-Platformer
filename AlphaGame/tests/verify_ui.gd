extends SceneTree

const MainScene = preload("res://app/Main.tscn")
const ROOM_COUNT := 30
const PAGE_SIZE := 6
const FINALE := "L30"
const WORLD := Vector2(320, 180)
const TARGET_SIZE := 48.0
const TARGET_GAP := 8.0
const CSS_EPSILON := 0.01

var _section := ""
var _failures := 0
var _rescues: Dictionary = {}
var _first_miss: Dictionary = {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not OS.get_cmdline_user_args().has("--transient"):
		printerr("UI verification requires --transient to keep real saves untouched.")
		quit(2)
		return
	_section = "campaign witness inputs"
	if not _load_witnesses():
		quit(1)
		return
	_run_section("ordered campaign, pages and finale", _verify_rooms)
	_run_section("settings and held-attempt resume", _verify_settings)
	_run_section("320x740 standard DPR 3", _verify_layout.bind(Vector2(320, 740), 3.0, false))
	_run_section("568x320 standard", _verify_layout.bind(Vector2(568, 320), 1.0, false))
	_run_section("640x360 standard DPR 3", _verify_layout.bind(Vector2(640, 360), 3.0, false))
	_run_section("320x568 portrait DPR 3", _verify_layout.bind(Vector2(320, 568), 3.0, true))
	_run_section("390x844 portrait DPR 3", _verify_layout.bind(Vector2(390, 844), 3.0, true))
	_run_section("320x320 portrait at 1:1", _verify_layout.bind(Vector2(320, 320), 1.0, true))
	_run_section("320x1138 tall portrait", _verify_layout.bind(Vector2(320, 1138), 1.0, true))
	_run_section("640x360 embedded portrait", _verify_layout.bind(Vector2(640, 360), 1.0, true, true))
	_run_section("960x270 portrait with side rails", _verify_layout.bind(Vector2(960, 270), 1.0, true, true))
	_run_section("portrait shelf tap and held drag", _verify_held_touch)
	_run_section("limited-size error", _verify_too_small)
	print("UI shell: %d failed checks" % _failures)
	quit(1 if _failures else 0)


func _run_section(label: String, verify: Callable) -> void:
	_section = label
	var before := _failures
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1024, 640)
	viewport.disable_3d = true
	root.add_child(viewport)
	var flow := MainScene.instantiate() as Control
	viewport.add_child(flow)
	flow.set_process(false)
	flow.set_physics_process(false)
	var completed: Variant = verify.call(flow)
	if completed != true and before == _failures:
		_expect(false, "section did not finish")
	viewport.free()
	print("UI %s: %s" % [label, "PASS" if before == _failures else "FAIL"])


func _load_witnesses() -> bool:
	var before := _failures
	for zone in ["base", "market", "roof", "garden"]:
		var path := "res://tests/fixtures/campaign-%s.json" % zone
		var rows: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not rows is Array:
			_expect(false, "%s does not contain a witness array" % path)
			continue
		for row: Dictionary in rows:
			if row.phase == "clear" and not _rescues.has(row.id):
				_rescues[row.id] = row
			elif row.id == "L01" and row.phase == "miss" and _first_miss.is_empty():
				_first_miss = row
	for number in range(1, ROOM_COUNT + 1):
		var id := "L%02d" % number
		_expect(_rescues.has(id), "%s has no clear witness" % id)
	_expect(not _first_miss.is_empty(), "L01 has no miss witness")
	return _failures == before


func _verify_rooms(flow: Control) -> bool:
	_fit(flow, Vector2(1024, 640))
	_use_flat_picture(flow)
	_idle(flow, "title")
	_room_options(flow, 0)
	for action in ["ROOM_L01", "ROOM_PAGE_NEXT", "NEXT", "FINISH", "REPLAY_FINALE"]:
		flow._on_hud_action(action)
	_idle(flow, "title")
	_click(flow, "levels")
	_idle(flow, "select")
	_room_buttons(flow, 0, 0)
	_same(flow._hud.geometry().get("focus"), "room_l01", "the first available room owns focus")
	flow._on_hud_action("ROOM_PAGE_PREV")
	_room_buttons(flow, 0, 0)
	for action in ["ROOM_L02", "ROOM_L30", "ROOM_L31", "PLAY"]:
		flow._on_hud_action(action)
		_idle(flow, "select")
	for page in range(1, 5):
		_click(flow, "room_page_next")
		_room_buttons(flow, page, 0)
		if page == 1:
			_same(flow._hud.geometry().get("focus"), "room_page_next", "paging keeps an enabled key focused")
	flow._on_hud_action("ROOM_PAGE_NEXT")
	_room_buttons(flow, 4, 0)
	flow._on_hud_action("ROOM_L30")
	_idle(flow, "select")
	_click(flow, "room_page_prev")
	_room_buttons(flow, 3, 0)
	_click(flow, "back")
	_idle(flow, "title")

	_click(flow, "play")
	var cleared: Array[String] = []
	for number in range(1, ROOM_COUNT + 1):
		var id := "L%02d" % number
		if not _stationary_entry(flow, id):
			return false
		_review_portrait_copy(flow, "%s entry" % id)
		if id == "L01":
			flow._on_hud_action("LEVELS")
			_same(flow._screen, "ready", "a live room cannot open the selector")
			if not _reach_verdict(flow, _first_miss):
				return false
			_review_portrait_copy(flow, "L01 miss receipt")
			var miss := _state(flow)
			flow._on_hud_action("NEXT")
			flow._on_hud_action("FINISH")
			_frames(flow, 12)
			_same([flow._screen, _state(flow)], ["miss", miss], "a miss cannot advance the route")
			_room_options(flow, 0)
			_click(flow, "retry")
			if not _stationary_entry(flow, id):
				return false
		if id == FINALE:
			var gift := _state(flow)
			for action in ["NEXT", "FINISH", "GO"]:
				flow._on_hud_action(action)
			_frames(flow, 12)
			_same([flow._screen, _state(flow)], ["gift", gift], "the finale needs a gift, not merely entry")
			_room_options(flow, number - 1)
		if not _reach_verdict(flow, _rescues[id]):
			return false
		_review_portrait_copy(flow, "%s clear receipt" % id)
		cleared.append(id)
		_same(flow._progress.cleared, cleared, "%s earns exactly its own ordered clear" % id)
		if id in ["L01", "L29", FINALE]:
			var verdict := _state(flow)
			flow._on_hud_action("NEXT" if id == FINALE else "FINISH")
			_frames(flow, 12)
			_same([flow._screen, _state(flow)], ["clear", verdict], "%s waits at its verdict" % id)
		if number == 1:
			if not _verify_replay(flow):
				return false
		elif number == PAGE_SIZE:
			_click(flow, "levels")
			_idle(flow, "select")
			_room_options(flow, number)
			_room_buttons(flow, 1, number)
			_same(flow._hud.geometry().get("focus"), "room_l07", "select opens at the next chapter's frontier")
			_click(flow, "room_page_prev")
			_room_buttons(flow, 0, number)
			_click(flow, "room_page_next")
			_click(flow, "room_l07")
		elif id != FINALE:
			_click(flow, "next")
	return _verify_ending(flow)


func _verify_replay(flow: Control) -> bool:
	_room_options(flow, 1)
	_click(flow, "replay")
	if not _stationary_entry(flow, "L01") or not _reach_verdict(flow, _rescues["L01"]):
		return false
	_room_options(flow, 1)
	_click(flow, "title")
	_idle(flow, "title")
	_click(flow, "levels")
	_room_buttons(flow, 0, 1)
	_click(flow, "room_l01")
	if not _stationary_entry(flow, "L01"):
		return false
	_click(flow, "pause")
	_click(flow, "title")
	_idle(flow, "title")
	_click(flow, "play")
	return true


func _verify_ending(flow: Control) -> bool:
	_room_options(flow, ROOM_COUNT)
	_same(flow._hud.geometry().get("focus"), "finish", "the final verdict focuses Finish, not Next")
	_expect(not flow._hud.geometry().buttons.has("next"), "the finale does not offer a next room")
	_click(flow, "finish")
	_same([flow._screen, flow._hud.geometry().get("heading")], ["end", "Rescue Complete"],
		"only finishing a real gift clear opens the ending")
	_click(flow, "levels")
	_room_buttons(flow, 4, ROOM_COUNT)
	_click(flow, "back")
	_click(flow, "play")
	_idle(flow, "end")
	_click(flow, "replay_finale")
	if not _stationary_entry(flow, FINALE):
		return false
	if not _reach_verdict(flow, _rescues[FINALE]):
		return false
	_room_options(flow, ROOM_COUNT)
	return true


func _room_options(flow: Control, cleared: int) -> void:
	var options: Array[Dictionary] = flow._room_options()
	var ids: Array = []
	var statuses: Array = []
	var expected_ids: Array = []
	var expected_statuses: Array = []
	for option in options:
		ids.append(option.get("id"))
		statuses.append(option.get("status"))
		_expect(not str(option.get("title", "")).is_empty() and not str(option.get("zone", "")).is_empty(),
			"%s has room title and zone metadata" % str(option.get("id")))
	for i in ROOM_COUNT:
		expected_ids.append("L%02d" % (i + 1))
		expected_statuses.append("cleared" if i < cleared else ("available" if i == cleared else "locked"))
	_same(ids, expected_ids, "room options follow route order")
	_same(statuses, expected_statuses, "%d clears expose only the next uncleared room" % cleared)
	_same(flow._cleared.size(), cleared, "progress comes from actual room clears")


func _room_buttons(flow: Control, page: int, cleared: int) -> void:
	var geometry: Dictionary = flow._hud.geometry()
	var buttons: Dictionary = geometry.get("buttons", {})
	var enabled: Dictionary = geometry.get("button_enabled", {})
	var expected: Array[String] = []
	for i in range(page * PAGE_SIZE, (page + 1) * PAGE_SIZE):
		var action := "room_l%02d" % (i + 1)
		expected.append(action)
		_same(enabled.get(action), i <= cleared, "%s respects the unlock frontier" % action)
	var visible_rooms := buttons.keys().filter(func(action: String) -> bool: return action.begins_with("room_l"))
	_same(visible_rooms, expected, "page %d has exactly six consecutive tickets" % (page + 1))
	_same(enabled.get("room_page_prev"), page > 0, "Previous is available only after the first page")
	_same(enabled.get("room_page_next"), (page + 1) * PAGE_SIZE < ROOM_COUNT,
		"Next is available only before the last page")
	var focus: String = geometry.get("focus", "")
	_expect(buttons.has(focus) and enabled.get(focus, false), "selector focus stays on an enabled key")


func _reach_verdict(flow: Control, witness: Dictionary) -> bool:
	var commands: Array = witness.commands
	var command_index := 0
	var cleared_before: int = flow._cleared.size()
	for tick in range(int(witness.tick) + 1):
		while command_index < commands.size() and int(commands[command_index][0]) == tick:
			var command: Array = commands[command_index]
			match command[1]:
				"PLACE":
					_tap(flow, _display(flow, Vector2(command[2], command[3])))
				"TAKE":
					flow._on_hud_action("TAKE_" + command[2])
				"GO", "CANCEL":
					flow._on_hud_action(command[1])
				_:
					_expect(false, "unexpected UI witness command %s" % str(command))
					return false
			command_index += 1
		_frames(flow, 1)
		if witness.id == "L01" and witness.phase == "clear" and tick == int(commands.back()[0]):
			_same([_state(flow).boxes.B1.state, flow._cleared.size()], ["rest", cleared_before],
				"native pointer release commits wood without unlocking another room")
		if flow._screen in ["clear", "miss", "paused"]:
			break
	var actual := [flow._screen, _state(flow).get("tick"), command_index]
	var expected := [witness.phase, int(witness.tick), commands.size()]
	_same(actual, expected, "%s UI witness reaches its real verdict" % witness.id)
	return actual == expected


func _use_flat_picture(flow: Control) -> void:
	# Replay fixture coordinates directly; curved targeting is qualified by verify_tube.gd.
	flow._on_hud_action("SETTINGS")
	if flow._crt_enabled:
		flow._on_hud_action("CRT")
	if not flow._hosted and not flow._muted:
		flow._on_hud_action("SOUND")
	flow._on_hud_action("BACK")


func _display(flow: Control, logical: Vector2) -> Vector2:
	var frame: Rect2 = flow._stage_rect
	return frame.position + frame.size * logical / WORLD


func _verify_settings(flow: Control) -> bool:
	_fit(flow, Vector2(1024, 640))
	flow._on_hud_action("SETTINGS")
	_idle(flow, "settings")
	_same(flow._motion_mode, "system", "native settings initially follow the system")
	_same(flow._hud.geometry().buttons.has("sound"), not flow._hosted, "only nonhosted settings offer Sound")
	if not flow._hosted:
		for expected in [true, false]:
			_click(flow, "sound")
			_same(flow._muted, expected, "native Sound toggles mute in both directions")
	var system_motion: bool = flow._reduced_motion
	for expected: Array in [["reduced", true], ["full", false], ["system", system_motion]]:
		flow._on_hud_action("MOTION")
		_same([flow._motion_mode, flow._reduced_motion], expected, "motion mode and effective preference")
	for expected in [75, 100]:
		flow._on_hud_action("PACE")
		_same(flow._pace, expected, "title settings toggle pace in both directions")
	flow._on_hud_action("BACK")
	_idle(flow, "title")
	flow._on_hud_action("PLAY")
	if not _stationary_entry(flow, "L01"):
		return false
	flow._on_hud_action("TAKE_B1")
	_frames(flow, 31)
	var held := _state(flow)
	_same([flow._screen, held.get("held"), held.get("tick")], ["running", "B1", 30],
		"the live attempt has a reserved box")
	flow._on_hud_action("PAUSE")
	flow._on_hud_action("SETTINGS")
	_same(flow._screen, "settings", "pause opens settings without discarding the attempt")
	flow._on_hud_action("PACE")
	_frames(flow, 20)
	_same(_state(flow), held, "settings leave the live hand, pose and clock untouched")
	_same([flow._pace, flow._attempt_pace], [75, 100], "new pace is pending")
	flow._on_hud_action("BACK")
	_same(flow._screen, "paused", "Back from pause settings returns to pause")
	_same(_state(flow), held, "Back keeps the same attempt and reservation")
	flow._on_hud_action("RESUME")
	flow._on_hud_action("TAKE_B2")
	_frames(flow, 4)
	_same([flow._screen, flow._confirm], ["paused", "B1"], "resume needs the reserved slot")
	_same(_state(flow), held, "an unconfirmed hand stays frozen")
	flow._on_hud_action("TAKE_B1")
	_frames(flow, 4)
	_same([flow._screen, _state(flow).get("held"), _state(flow).get("tick")], ["running", "B1", 34],
		"the confirmed hand runs at the old pace")
	flow._on_hud_action("RETRY")
	if not _stationary_entry(flow, "L01"):
		return false
	var retried := _state(flow)
	_expect(retried.get("attempt_id") != held.get("attempt_id"), "Retry creates a fresh attempt")
	_same([retried.get("held"), retried.get("boxes", {}).get("B1", {}).get("state")], ["", "rack"],
		"Retry restores the original shelf supply")
	_same(flow._attempt_pace, 75, "Retry adopts the pending pace")
	flow._on_hud_action("GO")
	_frames(flow, 5)
	_same(_state(flow).get("tick"), 3, "the retried walk actually uses the new pace")
	return true


func _verify_layout(flow: Control, css: Vector2, ratio: float, portrait: bool, side_rails := false) -> bool:
	_fit(flow, css, ratio, portrait)
	var geometry: Dictionary = flow._hud.geometry()
	_same(geometry.get("portrait_edition"), portrait, "the native fit uses the requested edition")
	_same(geometry.get("portrait_layout"), portrait and not side_rails, "the fit reflows without changing editions")
	_expect(flow._surface.get_rect().is_equal_approx(flow._stage_rect), "picture and input use the same fitted stage")
	_expect(flow._crt_enabled and flow._surface.material is ShaderMaterial,
		"the fresh profile enables the stage CRT material")
	var title_actions := ["play", "levels", "settings"]
	var settings_actions := ["pace", "motion", "crt", "back"]
	if not flow._hosted:
		settings_actions.append("sound")
	_controls(flow, css, ratio, title_actions)
	_click(flow, "levels")
	_idle(flow, "select")
	_controls(flow, css, ratio, ["room_l01", "room_page_next", "back"])
	_room_buttons(flow, 0, 0)
	_click(flow, "room_page_next")
	_room_buttons(flow, 1, 0)
	_controls(flow, css, ratio, ["room_page_prev", "room_page_next", "back"])
	_click(flow, "back")
	_click(flow, "settings")
	_controls(flow, css, ratio, settings_actions)
	_click(flow, "back")
	_controls(flow, css, ratio, title_actions)
	_click(flow, "play")
	if not _stationary_entry(flow, "L01"):
		return false
	_controls(flow, css, ratio, ["go", "b1", "pause", "retry"])
	_thumb_keys(flow, ["go", "b1"])
	if portrait:
		_touch_prompt(flow, "Tap crate")
	_click(flow, "b1")
	_frames(flow, 5)
	_same([flow._screen, _state(flow).get("held")], ["running", "B1"], "taking from the shelf starts the walk")
	_controls(flow, css, ratio, ["cancel", "pause", "retry"])
	if portrait:
		_touch_prompt(flow, "Tap board")
	_click(flow, "pause")
	_controls(flow, css, ratio, ["resume", "retry", "settings"])
	_thumb_keys(flow, ["resume", "retry"])
	geometry = flow._hud.geometry()
	_same(geometry.get("focus"), "resume", "pause focuses Resume")
	var header: Dictionary = geometry.get("header", {})
	var status := _rect(header.get("status", []))
	var panel := _rect(header.get("panel", []))
	var panel_inset := panel.grow((-4.0 + CSS_EPSILON) * ratio)
	_expect(geometry.get("heading") == "Rescue paused" and status.has_area() and panel_inset.encloses(status),
		"pause heading stays fully inside its real card border")
	_expect(not str(header.get("progress", "")).is_empty(), "the compact card still shows progress")
	_click(flow, "settings")
	_controls(flow, css, ratio, settings_actions)
	var held := _state(flow)
	var fitted: Rect2 = flow._stage_rect
	for enabled in [false, true, false]:
		_click(flow, "crt")
		_frames(flow, 4)
		_same([flow._screen, flow._crt_enabled, flow._surface.material is ShaderMaterial],
			["settings", enabled, enabled], "CRT toggles the stage material without leaving Settings")
		_same(flow._stage_rect, fitted, "CRT does not reflow the stage")
		_same(_state(flow), held, "CRT does not advance or reset the suspended attempt")
		_controls(flow, css, ratio, settings_actions)
	_click(flow, "back")
	_click(flow, "retry")
	if not _stationary_entry(flow, "L01") or not _reach_verdict(flow, _first_miss):
		return false
	_controls(flow, css, ratio, ["retry", "levels", "title"])
	_thumb_keys(flow, ["retry"])
	_same(flow._hud.geometry().get("focus"), "retry", "a miss focuses Retry")
	_click(flow, "retry")
	if not _stationary_entry(flow, "L01") or not _reach_verdict(flow, _rescues["L01"]):
		return false
	_controls(flow, css, ratio, ["next", "replay", "levels", "title"])
	_thumb_keys(flow, ["next"])
	_same(flow._hud.geometry().get("focus"), "next", "a clear focuses Next")
	return true


func _controls(flow: Control, css: Vector2, ratio: float, required: Array) -> void:
	var geometry: Dictionary = flow._hud.geometry()
	var buttons: Dictionary = geometry.get("buttons", {})
	var enabled: Dictionary = geometry.get("button_enabled", {})
	var stage := _rect(geometry.get("stage", []))
	var viewport := Rect2(Vector2.ZERO, css * ratio).grow(CSS_EPSILON * ratio)
	var live: bool = flow._screen in ["ready", "running", "gift"]
	var in_room: bool = live or flow._screen in ["paused", "clear", "miss"]
	var bounds := viewport
	var portrait: bool = geometry.get("portrait_edition", false)
	if in_room and portrait:
		bounds = _rect(geometry.get("envelope", [])).grow(CSS_EPSILON * ratio)
		_expect(viewport.encloses(bounds), "the portrait chassis fits the embed")
	var context := str(flow._screen) + ": "
	_expect(stage.has_area() and bounds.encloses(stage), context + "stage fits the viewport")
	_expect(not str(geometry.get("heading", "")).is_empty(), context + "heading is visible")
	for action in required:
		_expect(buttons.has(action) and enabled.get(action, false), context + action + " is operable")
	var seen: Dictionary = {}
	var half_gap := (TARGET_GAP - CSS_EPSILON) * 0.5 * ratio
	for action in buttons:
		var target := _rect(buttons[action])
		var size := target.size / ratio
		_expect(minf(size.x, size.y) >= TARGET_SIZE - CSS_EPSILON and bounds.encloses(target),
			context + action + " fits at no less than 48 CSS px per side")
		for prior in seen:
			var other: Rect2 = seen[prior]
			_expect(not target.grow(half_gap).intersects(other.grow(half_gap)),
				context + action + " stays at least 8 CSS px from " + prior)
		seen[action] = target
		if in_room:
			_expect(not target.intersects(stage), context + action + " is outside the live stage")
			if portrait:
				var header: Dictionary = geometry.get("header", {})
				_expect(not target.intersects(_rect(header.get("panel", []))),
					context + action + " does not cover the instructions")
	var focus: String = geometry.get("focus", "")
	if live:
		_same(focus, "stage", context + "entry gives keyboard focus to the stage")
	else:
		_expect(buttons.has(focus) and enabled.get(focus, false), context + "an enabled control has focus")


func _thumb_keys(flow: Control, actions: Array) -> void:
	var geometry: Dictionary = flow._hud.geometry()
	if not geometry.get("portrait_layout", false):
		return
	var stage := _rect(geometry.stage)
	for action in actions:
		var target := _rect(geometry.buttons.get(action, []))
		_expect(target.has_area() and target.position.y >= stage.end.y + (TARGET_GAP - CSS_EPSILON) * flow._pixel_ratio,
			"%s: %s is at least 8 CSS px below the picture for thumb reach" % [flow._screen, action])


func _touch_prompt(flow: Control, starts_with: String) -> void:
	var label: Label = flow._hud._footer
	var font := label.get_theme_font("font")
	var size := label.get_theme_font_size("font_size")
	_expect(label.visible and label.text.begins_with(starts_with)
		and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= label.size.x,
		"%s: the contextual tap instruction is visible without truncation" % flow._screen)


func _review_portrait_copy(flow: Control, description: String) -> void:
	for css in [Vector2(320, 568), Vector2(390, 844), Vector2(640, 360)]:
		flow._hud.fit(css, 1.0, true)
		for label: Label in [flow._hud._kicker, flow._hud._heading, flow._hud._counter, flow._hud._detail]:
			var full := label.visible and label.get_line_count() > 0
			if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
				var font := label.get_theme_font("font")
				var size := label.get_theme_font_size("font_size")
				full = full and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= label.size.x
			else:
				full = full and label.get_visible_line_count() == label.get_line_count()
			_expect(full, "%s at %s: all of '%s' fits" % [description, css, label.text])
	flow._hud.fit(flow.get_viewport_rect().size, flow._pixel_ratio, flow._portrait_edition)


func _verify_held_touch(flow: Control) -> bool:
	_fit(flow, Vector2(320, 568), 3.0, true)
	_use_flat_picture(flow)
	_click(flow, "play")
	if not _stationary_entry(flow, "L01"):
		return false
	var shelf := _button_rect(flow, "b1").get_center()
	var box := Vector2(112, 104)
	var target := _display(flow, box)
	_touch(flow, shelf, true)
	_touch(flow, shelf, false)
	_frames(flow, 1)
	var taken := _state(flow)
	_same([taken.get("held"), taken.get("tick")], ["B1", 0], "a shelf tap holds wood without dropping")
	_fit(flow, Vector2(960, 270), 1.0, true)
	_same([flow._screen, flow._hud.geometry().get("portrait_layout"), _state(flow)], ["paused", false, taken],
		"a short wide reflow pauses and preserves the exact hand and clock")
	_fit(flow, Vector2(320, 568), 3.0, true)
	_click(flow, "resume")
	_click(flow, "b1")
	_same([flow._screen, _state(flow)], ["running", taken], "confirming the hand resumes without a placement")
	_frames(flow, 99)
	_touch(flow, target, true)
	var extra := _display(flow, box + Vector2(32, 0))
	_touch(flow, extra, true, 1)
	_touch(flow, extra, false, 1)
	_same(flow._queued, [], "a second finger cannot release the first finger's held aim")
	_touch(flow, target, false)
	_frames(flow, 1)
	_placed_first_box(flow, box, "a second tap places without the drag-only finger lift")

	_click(flow, "retry")
	if not _stationary_entry(flow, "L01"):
		return false
	_touch(flow, shelf, true)
	_frames(flow, 100)
	var raised_target := _display(flow, box + Vector2(0, 16))
	var drag := InputEventScreenDrag.new()
	drag.position = raised_target
	flow.get_viewport().push_input(drag, true)
	_same(flow._preview.get("requested"), Vector2i(box), "a held drag lifts the aim above the finger")
	_same(flow._queued, [], "drag preview does not spend the held box")
	_touch(flow, raised_target, false)
	_frames(flow, 1)
	_placed_first_box(flow, box, "the matching drag release places at the raised aim")
	return true


func _placed_first_box(flow: Control, at: Vector2, description: String) -> void:
	var state := _state(flow)
	var box: Dictionary = state.get("boxes", {}).get("B1", {})
	_same([state.get("held"), box.get("center"), box.get("state")], ["", at, "rest"], description)


func _button_rect(flow: Control, action: String) -> Rect2:
	var geometry: Dictionary = flow._hud.geometry()
	var rect := _rect(geometry.get("buttons", {}).get(action, []))
	_expect(rect.has_area() and geometry.get("button_enabled", {}).get(action, false),
		"%s: %s is a real enabled button" % [flow._screen, action])
	return rect


func _click(flow: Control, action: String) -> void:
	var rect := _button_rect(flow, action)
	if rect.has_area():
		_tap(flow, rect.get_center())


func _tap(flow: Control, point: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = pressed
		flow.get_viewport().push_input(event, true)


func _touch(flow: Control, point: Vector2, pressed: bool, index := 0) -> void:
	var event := InputEventScreenTouch.new()
	event.position = point
	event.pressed = pressed
	event.index = index
	flow.get_viewport().push_input(event, true)


func _verify_too_small(flow: Control) -> bool:
	_fit(flow, Vector2(1024, 640))
	var title: String = flow._hud.geometry().get("heading", "")
	_fit(flow, Vector2(180, 100))
	var geometry: Dictionary = flow._hud.geometry()
	_expect(not _rect(geometry.get("stage", [])).has_area(), "no stage at the limited viewport")
	var heading := str(geometry.get("heading", ""))
	_expect(not heading.is_empty() and heading != title, "the size error replaces the title heading")
	var enabled: Dictionary = geometry.get("button_enabled", {})
	_expect(not true in enabled.values(), "the size error cannot offer a working Play control")
	for action in ["PLAY", "LEVELS", "SETTINGS"]:
		flow._on_hud_action(action)
		_idle(flow, "title")
	return true


func _fit(flow: Control, css: Vector2, ratio := 1.0, portrait := false) -> void:
	var viewport := flow.get_viewport() as SubViewport
	flow._portrait_edition = portrait
	flow._pixel_ratio = ratio
	viewport.size = Vector2i(css * ratio)
	flow._fit()


func _rect(values: Array) -> Rect2:
	if values.size() != 4:
		return Rect2()
	return Rect2(values[0], values[1], values[2], values[3])


func _idle(flow: Control, screen: String) -> void:
	_frames(flow, 12)
	_same([flow._screen, flow._attempt == null], [screen, true], "idle " + screen + " does not start Milo")


func _stationary_entry(flow: Control, id: String) -> bool:
	var initial := _state(flow)
	_frames(flow, 12)
	var screen := "gift" if id == FINALE else "ready"
	var ready: bool = flow._screen == screen and initial.get("level_id") == id and initial.get("tick") == 0
	_expect(ready, "%s opens at %s tick zero (got %s / %s)" % [id, screen, flow._screen, initial.get("level_id")])
	_same(_state(flow), initial, "%s waits for input after entry" % id)
	_same(flow._hud.geometry().get("focus"), "stage", "%s starts with keyboard focus on the picture" % id)
	return ready


func _state(flow: Control) -> Dictionary:
	return flow._attempt.snapshot() if flow._attempt != null else {}


func _frames(flow: Control, count: int) -> void:
	for frame in count:
		# Manually stepped tests exercise ticks, not the wall-clock interruption guard.
		flow._last_update_ms = Time.get_ticks_msec()
		flow._physics_process(1.0 / 60.0)


func _same(actual: Variant, expected: Variant, details: String) -> void:
	_expect(actual == expected, "%s: expected %s, got %s" % [details, str(expected), str(actual)])


func _expect(condition: bool, details: String) -> void:
	if not condition:
		_failures += 1
		push_error("%s / %s" % [_section, details])
