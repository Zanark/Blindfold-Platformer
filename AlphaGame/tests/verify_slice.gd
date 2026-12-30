extends SceneTree

const Catalog = preload("res://data/SliceCatalog.gd")
const AttemptModel = preload("res://simulation/Attempt.gd")

# Observable projection of BP-13 paper-results.jsonl; state-only details are checked at the relevant ticks.
const L01_CLEAR := [[164, "launch", "B1", Vector2(98, 112)], [324, "land", Vector2(178, 112)]]
const L04_CLEAR := [[264, "launch", "B1", Vector2(148, 108.5)], [414, "land", Vector2(223, 96)]]
const L04_EARLY := [[164, "launch", "B1", Vector2(98, 96)]]
const L05_APPROACH := [
	[84, "launch", "B1", Vector2(58, 96)],
	[244, "land", Vector2(138, 96)],
	[320, "supply", "B2"],
	[320, "board", "B2", 184.0],
]
const L06_FINISH := [[360, "launch", "B1", Vector2(196, 108.5)], [510, "land", Vector2(271, 96)]]
const L06_EARLY := [[120, "board", "B1", 184.0], [248, "file", "B1"]]

var _catalog := Catalog.new()
var _attempt: AttemptModel
var _attempt_id := 0
var _label := ""
var _trace: Array
var _cursor: int
var _next_tick: int
var _events: Array[Dictionary] = []
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var rooms := _selected_rooms()
	if rooms.is_empty():
		printerr("Usage: --headless --script res://tests/verify_slice.gd [-- --rooms=L01,L04,L05,L06]")
		quit(2)
		return
	_verify_catalog(rooms)
	for id in rooms:
		var before := _failures
		match id:
			"L01": _verify_l01()
			"L04": _verify_l04()
			"L05": _verify_l05()
			"L06": _verify_l06()
		print("BP-13 %s: %s" % [id, "PASS" if before == _failures else "FAIL"])
	print("BP-13 model proofs [%s]: %d attempts, %d failed checks" % [
		", ".join(rooms), _attempt_id, _failures,
	])
	quit(1 if _failures else 0)


func _selected_rooms() -> Array[String]:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		return Catalog.IDS
	if args.size() != 1 or not args[0].begins_with("--rooms="):
		return []
	var rooms: Array[String] = []
	for id in args[0].trim_prefix("--rooms=").split(","):
		if not id in Catalog.IDS or id in rooms:
			return []
		rooms.append(id)
	return rooms


func _verify_catalog(rooms: Array[String]) -> void:
	_label = "catalog"
	_same(Catalog.IDS, ["L01", "L04", "L05", "L06"], "slice scope/order")
	_same(_catalog.get_layout("L02"), {}, "no fallback for out-of-slice ID")
	for id in rooms:
		var layout := _catalog.get_layout(id)
		_same(layout.get("id"), id, "layout identity")
		if layout.get("id") != id:
			continue
		var original := layout.duplicate(true)
		layout["decks"][0][0] = -1
		layout["boxes"]["B1"][0] = "changed"
		if layout.has("tray"):
			layout["tray"]["pads"][0][0] = -1
		_same(_catalog.get_layout(id), original, "%s nested values are independent" % id)


func _verify_l01() -> void:
	_begin("L01", "first rescue", [[0, "TAKE", "B1"], [100, "PLACE", 112, 104]])
	var original := _attempt.snapshot()
	_same(_attempt.step([]), [], "waiting emits nothing")
	_same(_attempt.snapshot(), original, "waiting does not consume tick zero")
	var refused := _attempt.step([["TAKE", "B2"], ["PLACE", 112, 104]])
	_same(refused.map(func(event: Dictionary) -> Variant: return event.get("reason")),
		["unknown_box", "no_selection"], "illegal ready actions report why")
	_same(_attempt.snapshot(), original, "illegal ready actions do not start motion")
	_same(_attempt.can_take("B1"), true, "original rack exposed")
	_advance_to(0)
	_same(_attempt.snapshot().get("foot"), Vector2(16, 112), "TAKE starts without motion")
	_same(_attempt.snapshot().get("held"), "B1", "tick-zero TAKE selects")
	for y in [98, 104, 105, 110]:
		var aim := _attempt.placement(Vector2i(112, y))
		_same(aim.get("allowed"), true, "flush snap preview at y=%d" % y)
		_same(Vector2(aim.get("center", Vector2.ZERO)), Vector2(112, 104), "preview snaps to steel")
	_advance_to(100)
	_same(_attempt.snapshot().get("foot"), Vector2(66, 112), "place is not contact")
	_same(_attempt.snapshot().get("supported_distance"), 50.0, "stride follows supported movement")
	_same(_box("B1").get("state"), "rest", "placed flush on actual deck")
	_advance_to(163)
	_same(_attempt.snapshot().get("foot"), Vector2(97.5, 112), "toe remains 14.5 px away")
	_same(_event_ticks("launch"), [], "no rounded early contact")
	_advance_to(164)
	_same(_box("B1").get("state"), "spent", "contact spends one identity at the lower corner")
	_same(_attempt.snapshot().get("motion"), "rise", "contact detaches the sole")
	_advance_to(324)
	_same(_attempt.snapshot().get("phase"), "running", "landing is not exit")
	_same(_attempt.snapshot().get("supported_distance"), 0.0, "stride resets on landing")
	_finish(576, "clear", L01_CLEAR)
	_same(_attempt.snapshot().get("foot"), Vector2(304, 112), "grounded at the actual exit")

	_begin("L01", "TAKE on the contact tick", [
		[0, "TAKE", "B1"], [100, "PLACE", 112, 104], [164, "TAKE", "B1"],
	])
	_advance_to(164)
	_same(_attempt.snapshot().get("held"), "B1", "hold the would-be contact instead of breaking")
	_same(_box("B1").get("center"), Vector2(112, 104), "held outline covers the same corner")
	_same(_attempt.snapshot().get("motion"), "ground", "held wood cannot launch")
	_finish(309, "fall", [])

	_begin("L01", "retry with GO only", [[0, "GO"]])
	original["attempt_id"] = _attempt_id
	_same(_attempt.snapshot(), original, "fresh attempt restores rack, selection and starting pose")
	_advance_to(0)
	_same(_attempt.snapshot().get("foot"), Vector2(16, 112), "GO starts without motion")
	_finish(309, "fall", [])


func _verify_l04() -> void:
	_begin("L04", "open-air transfer", [[0, "TAKE", "B1"], [264, "PLACE", 152, 112]])
	_advance_to(224)
	_same(_attempt.snapshot().get("foot"), Vector2(128, 96), "exclusive edge starts fall at age zero")
	_same(_attempt.snapshot().get("motion"), "fall", "right edge is unsupported")
	_finish(576, "clear", L04_CLEAR)

	_begin("L04", "early ledge contrast", [[0, "TAKE", "B1"], [96, "PLACE", 112, 88]])
	_finish(369, "fall", L04_EARLY)

	for tick in [246, 247, 279, 280]:
		_begin("L04", "same center, place at t%d" % tick, [[0, "TAKE", "B1"], [tick, "PLACE", 152, 112]])
		var passes: bool = tick == 247 or tick == 279
		_finish(576 if passes else 320, "clear" if passes else "fall", null)


func _verify_l05() -> void:
	_begin("L05", "automatic supplied rescue", [[0, "TAKE", "B1"], [44, "PLACE", 72, 88]])
	_advance_to(319)
	_same(_attempt.can_take("B2"), false, "timed silhouette is not wood")
	_same(_box("B2").get("at"), 320, "scheduled supply tick")
	_same(_tray().get("phase"), "idle", "no boarding from the silhouette")
	_advance_to(320)
	_same(_tray().get("center"), Vector2(184, 116), "boarding starts at age zero")
	_same(_tray().get("cargo"), "B2", "only real supplied wood boards")
	_advance_to(360)
	_same(_box("B2").get("state"), "spent", "carried wood made second rescue")
	_same(_tray().get("loaded"), false, "carrier continues after break")
	_finish(576, "clear", L05_APPROACH + [
		[360, "launch", "B2", Vector2(196, 108.5)], [510, "land", Vector2(271, 96)],
	])
	_same(_docks(), [[448, false]], "empty mesh really arrives")

	_begin("L05", "GO never reaches the chute", [[0, "GO"]])
	_finish(224, "fall", [])

	_begin("L05", "remove the wood, leave the moving mesh", [
		[0, "TAKE", "B1"], [44, "PLACE", 72, 88], [319, "TAKE", "B2"], [321, "TAKE", "B2"],
	])
	_advance_to(320)
	_same(_tray().get("cargo"), "B2", "early refusal did not buffer a TAKE")
	_advance_to(360)
	_same(_tray().get("center"), Vector2(204, 116), "same mesh position as successful catch")
	_same(_tray().get("loaded"), false, "reclaimed wood is no longer on the mesh")
	_same(_attempt.snapshot().get("foot"), Vector2(196, 108.5), "same sole/mesh overlap")
	_same(_attempt.snapshot().get("motion"), "fall", "mesh does not launch")
	_finish(416, "fall", L05_APPROACH + [[321, "reclaim", "B2", Vector2(184.5, 116)]],
		[[319, "B2", "unavailable"]])
	_same(_docks(), [], "miss freezes the in-flight mesh")


func _verify_l06() -> void:
	_begin("L06", "early shipment files but Milo falls", [[0, "TAKE", "B1"], [120, "PLACE", 184, 116]])
	var original := _attempt.snapshot()
	_advance_to(248)
	_same(_tray().get("phase"), "docked", "loaded arrival is real")
	_same(_tray().get("loaded"), true, "parcel remains intact at the locker")
	_same(_box("B1").get("state"), "filed", "enclosed cargo cannot be reused")
	_same(_attempt.can_take("B1"), false, "cannot take a filed parcel")
	_same(_attempt.snapshot().get("phase"), "running", "receipt is not a verdict")
	_finish(416, "fall", L06_EARLY)
	_same(_docks(), [[248, true]], "one loaded dock at t248")

	_begin("L06", "retry and moving catch", [[0, "TAKE", "B1"], [320, "PLACE", 184, 116]])
	original["attempt_id"] = _attempt_id
	_same(_attempt.snapshot(), original, "retry restores unused tray, clock and original cargo")
	_advance_to(359)
	_same(_tray().get("center"), Vector2(203.5, 116), "loaded travel before contact")
	_same(_tray().get("cargo"), "B1", "original identity is riding")
	_same(_event_ticks("launch"), [], "one tick earlier is above the cargo")
	_finish(576, "clear", [[320, "board", "B1", 184.0]] + L06_FINISH)
	_same(_docks(), [[448, false]], "moving catch leaves one empty arrival")

	_verify_l06_regrab(184, Vector2(216, 116))
	_verify_l06_regrab(215, Vector2(231.5, 116))

	_begin("L06", "glass rejects the next tick", [[0, "TAKE", "B1"], [120, "PLACE", 184, 116], [216, "TAKE", "B1"]])
	_advance_to(215)
	_same(_tray().get("center"), Vector2(231.5, 116), "last exposed half-pixel")
	_same(_attempt.can_take("B1"), true, "reachable before, not after, the glass")
	_advance_to(216)
	_same(_tray().get("center"), Vector2(232, 116), "first covered center")
	_same(_attempt.can_take("B1"), false, "glass equality rejects TAKE at command tick")
	_same(_tray().get("cargo"), "B1", "blocked TAKE never detaches cargo")
	_finish(416, "fall", L06_EARLY, [[216, "B1", "glass"]])
	_same(_docks(), [[248, true]], "covered load still arrives")

	_begin("L06", "freehand counterexample", [[0, "TAKE", "B1"], [360, "PLACE", 206, 112]])
	_finish(576, "clear", L06_FINISH)
	_same(_tray().get("phase"), "idle", "direct clear never uses the mechanism")
	_same(_docks(), [], "no arrival to stamp")

	_verify_rejected_placements()


func _verify_l06_regrab(tick: int, center: Vector2) -> void:
	_begin("L06", "regrab at t%d" % tick, [
		[0, "TAKE", "B1"], [120, "PLACE", 184, 116], [tick, "TAKE", "B1"], [360, "PLACE", 206, 112],
	])
	_advance_to(tick)
	_same(_attempt.snapshot().get("held"), "B1", "same identity is selected again")
	_same(_tray().get("center"), center, "taking cargo does not rewind carrier")
	_same(_tray().get("loaded"), false, "moving mesh is empty after regrab")
	_finish(576, "clear", [[120, "board", "B1", 184.0], [tick, "reclaim", "B1", center]] + L06_FINISH)
	_same(_docks(), [[248, false]], "same ticket and dock tick after regrab")


func _verify_rejected_placements() -> void:
	_begin("L06", "illegal releases then shoe beats tray", [
		[0, "TAKE", "B1"], [120, "PLACE", 232, 116], [121, "PLACE", 7, 48],
		[122, "PLACE", 112, 95], [123, "PLACE", 112, 105], [360, "PLACE", 184, 116],
	])
	_advance_to(0)
	_same(_attempt.placement(Vector2i(231, 116)).get("allowed"), true, "integer target before glass is legal")
	_same(_attempt.placement(Vector2i(8, 48)).get("allowed"), true, "stage minimum x is inclusive")
	var refused := []
	var invalid := [
		[Vector2i(232, 116), "glass"], [Vector2i(7, 48), "bounds"],
		[Vector2i(112, 95), "deck_overlap"], [Vector2i(112, 105), "below_deck"],
	]
	for i in invalid.size():
		var aim := _attempt.placement(invalid[i][0])
		_same([aim.get("allowed"), aim.get("reason")], [false, invalid[i][1]],
			"preview rejects %s" % invalid[i][0])
		refused.append([120 + i, "B1", invalid[i][1]])
	_advance_to(123)
	_same(_attempt.snapshot().get("held"), "B1", "illegal releases preserve selection")
	_finish(576, "clear", L06_FINISH, refused)
	_same(_tray().get("phase"), "idle", "sole at the pad wins before a ticket can be used")
	_same(_docks(), [], "no empty dock without an actual trip")


func _begin(id: String, label: String, trace: Array) -> void:
	_label = "%s %s" % [id, label]
	_attempt_id += 1
	_attempt = AttemptModel.new(_catalog.get_layout(id), _attempt_id)
	_trace = trace
	_cursor = 0
	_next_tick = 0
	_events.clear()
	var state := _attempt.snapshot()
	_same(state.get("level_id"), id, "level identity")
	_same(state.get("attempt_id"), _attempt_id, "new attempt identity")
	_same(state.get("phase"), "ready", "starts ready")
	_same(state.get("tick"), 0, "starts at tick zero")


func _advance_to(last_tick: int) -> void:
	while _next_tick <= last_tick:
		if _attempt.snapshot().get("phase") in ["clear", "miss"]:
			break
		var commands: Array = []
		while _cursor < _trace.size() and _trace[_cursor][0] == _next_tick:
			commands.append(_trace[_cursor].slice(1))
			_cursor += 1
		var previous_sequence := -1
		for event in _attempt.step(commands):
			_same(event.get("attempt_id"), _attempt_id, "event belongs to this attempt")
			_same(event.get("simulation_tick"), _next_tick, "event belongs to this tick")
			var sequence: Variant = event.get("sequence")
			_same(sequence is int and sequence > previous_sequence, true, "events are ordered within tick")
			if sequence is int:
				previous_sequence = sequence
			_events.append(event)
		var state := _attempt.snapshot()
		if state.get("tick") != _next_tick or state.get("phase") == "ready":
			_same([state.get("tick"), state.get("phase") == "ready"], [_next_tick, false], "eligible step")
			break
		_next_tick += 1
	_same(_attempt.snapshot().get("tick"), last_tick, "reached requested simulation tick")


func _finish(tick: int, result: String, paper: Variant, rejected: Array = []) -> void:
	_advance_to(tick)
	var state := _attempt.snapshot()
	var cleared := result == "clear"
	_same(state.get("phase"), "clear" if cleared else "miss", "terminal phase")
	if not cleared:
		_same(state.get("reason"), result, "miss reason")
	_same(_event_ticks("clear"), [tick] if cleared else [], "clear event count and tick")
	_same(_event_ticks("miss"), [] if cleared else [tick], "miss event count and tick")
	var refusals: Array = []
	for event in _events:
		if event.get("kind") == "reject":
			refusals.append([event.get("simulation_tick"), event.get("box_id"), event.get("reason")])
	_same(refusals, rejected, "ordered rejected commands and causes")
	if paper != null:
		_same(_paper_projection(), paper, "ordered paper event projection")
	_same(_cursor, _trace.size(), "every authored command reached its tick")
	_same(_attempt.step([["GO"], ["TAKE", "B1"], ["PLACE", 112, 104]]), [], "terminal commands emit nothing")
	_same(_attempt.snapshot(), state, "terminal snapshot does not advance")


func _paper_projection() -> Array:
	var result: Array = []
	for event in _events:
		var row := [event.get("simulation_tick"), event.get("kind")]
		match event.get("kind"):
			"launch": row.append_array([event.get("box_id"), event.get("foot")])
			"land": row.append(event.get("foot"))
			"board": row.append_array([event.get("box_id"), event.get("center", Vector2.ZERO).x])
			"reclaim": row.append_array([event.get("box_id"), event.get("center")])
			"supply", "file": row.append(event.get("box_id"))
			_: continue
		result.append(row)
	return result


func _event_ticks(kind: String) -> Array:
	var ticks: Array = []
	for event in _events:
		if event.get("kind") == kind:
			ticks.append(event.get("simulation_tick"))
	return ticks


func _docks() -> Array:
	var arrivals: Array = []
	for event in _events:
		if event.get("kind") == "dock":
			arrivals.append([event.get("simulation_tick"), event.get("loaded")])
	return arrivals


func _box(id: String) -> Dictionary:
	return _attempt.snapshot().get("boxes", {}).get(id, {})


func _tray() -> Dictionary:
	return _attempt.snapshot().get("tray", {})


func _same(actual: Variant, expected: Variant, detail: String) -> void:
	if actual != expected:
		_failures += 1
		push_error("%s / %s: expected %s, got %s" % [_label, detail, str(expected), str(actual)])
