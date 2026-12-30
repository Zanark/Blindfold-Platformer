extends SceneTree

const Catalog = preload("res://data/CampaignCatalog.gd")
const AttemptModel = preload("res://simulation/Attempt.gd")
const FIXTURES := ["base", "market", "roof", "garden"]
const FINALE := "L30"
const TERMINAL := ["clear", "miss"]
const MAX_MOVING_TICK := 3600
const LATE_WAIT := 36000

var _failures: Array[String] = []
var _layouts: Dictionary = {}
var _clears: Dictionary = {}
var _attempt_id := 0
var _fixture_count := 0
var _misses := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var shell := "--shell" in args
	if shell and "--transient" not in args:
		printerr("Campaign shell smoke requires --transient to avoid writing a real save.")
		quit(2)
		return
	_verify_catalog()
	for fixture in FIXTURES:
		_verify_fixture("res://tests/fixtures/campaign-%s.json" % fixture)
	_verify_same_tick()
	_verify_late_gift()
	for id in Catalog.IDS:
		_expect(_clears.has(id), "%s has no independently verified clear" % id)
	_expect(_misses > 0, "No contrast witness reached its expected miss.")
	if shell and _failures.is_empty():
		var completed: Variant = await _verify_shell()
		if not completed and _failures.is_empty():
			_expect(false, "Full-route shell did not complete.")
	for failure in _failures:
		printerr("Campaign: " + failure)
	print("Campaign %s: %d fixture witnesses, %d/%d independent clears, %d contrast misses, %d failed checks." % [
		"PASS" if _failures.is_empty() else "FAIL", _fixture_count, _clears.size(),
		Catalog.IDS.size(), _misses, _failures.size(),
	])
	quit(0 if _failures.is_empty() else 1)


func _verify_catalog() -> void:
	var expected: Array[String] = []
	for number in range(1, 31):
		expected.append("L%02d" % number)
	_same(Catalog.IDS, expected, "Declared campaign order")
	var catalog := Catalog.new()
	_same(catalog.error, "", "Catalog validation")
	_same(catalog.get_layout("L31"), {}, "No fallback for an unknown room")
	for id in expected:
		var layout := catalog.get_layout(id)
		if _valid_layout(id, layout):
			_layouts[id] = layout


func _valid_layout(id: String, layout: Dictionary) -> bool:
	if not _expect(layout.get("id") == id, "%s layout is missing or names another room" % id):
		return false
	var boxes: Variant = layout.get("boxes")
	if not _expect(boxes is Dictionary and boxes.has("B1"), "%s has no initial B1 definition" % id):
		return false
	for box_id in boxes:
		var row: Variant = boxes[box_id]
		if not _expect(row is Array and row.size() >= 3 and _point_in_world(row.slice(1, 3)),
				"%s has an invalid initial position for %s" % [id, box_id]):
			return false
	var decks: Variant = layout.get("decks")
	var exit_position: Variant = layout.get("exit")
	if id == FINALE:
		var gift: Variant = layout.get("gift")
		if not _expect(decks == [] and exit_position == null and gift is Dictionary,
				"L30 must have a stationary gift instead of a moving exit"):
			return false
		var bounds: Variant = gift.get("accept")
		return _expect(_point_in_world(gift.get("milo")) and _point_in_world(gift.get("friend"))
				and bounds is Array and bounds.size() == 4
				and _point_in_world(bounds.slice(0, 2)) and _point_in_world(bounds.slice(2, 4))
				and bounds[0] < bounds[2] and bounds[1] < bounds[3], "L30 gift geometry is invalid")
	if not _expect(not layout.has("gift") and decks is Array and decks.size() >= 2
			and _point_in_world(exit_position), "%s needs steel spans and a moving-room exit" % id):
		return false
	var start_supported := false
	var exit_supported := false
	for deck in decks:
		if not _expect(deck is Array and deck.size() == 3 and _point_in_world([deck[0], deck[2]])
				and _point_in_world([deck[1], deck[2]]) and deck[0] < deck[1],
				"%s has an invalid steel span: %s" % [id, str(deck)]):
			return false
		start_supported = start_supported or (deck[0] <= 16 and 16 < deck[1])
		exit_supported = exit_supported or (
			deck[0] <= exit_position[0] and exit_position[0] < deck[1] and deck[2] == exit_position[1])
	if not _expect(start_supported and exit_supported, "%s start or exit is unsupported" % id):
		return false
	if layout.has("tray"):
		var tray: Variant = layout["tray"]
		if not _expect(tray is Dictionary and tray.get("pads") is Array and not tray["pads"].is_empty()
				and _numeric(tray.get("speed")) and tray["speed"] > 0
				and _numeric(tray.get("dock_x")) and tray["dock_x"] <= 320,
				"%s has invalid tray geometry" % id):
			return false
		for pad in tray["pads"]:
			if not _expect(_point_in_world(pad) and pad[0] <= tray["dock_x"],
					"%s has an invalid tray pad: %s" % [id, str(pad)]):
				return false
	if layout.has("bin") and not _expect(_point_in_world(layout["bin"]), "%s has an invalid bin" % id):
		return false
	if layout.has("pipes"):
		if not _expect(layout["pipes"] is Array, "%s has no pipe geometry array" % id):
			return false
		for pipe in layout["pipes"]:
			if not _expect(pipe is Dictionary and _point_in_world(pipe.get("at")) and _point_in_world(pipe.get("to")),
					"%s has an invalid pipe inlet or outlet" % id):
				return false
	return true


func _verify_fixture(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.READ)
	if not _expect(file != null, "%s could not be opened (%s)" % [path, error_string(FileAccess.get_open_error())]):
		return
	var json := JSON.new()
	if not _expect(json.parse(file.get_as_text()) == OK,
			"%s:%d: %s" % [path, json.get_error_line(), json.get_error_message()]):
		return
	if not _expect(json.data is Array and not json.data.is_empty(), "%s must contain a nonempty array" % path):
		return
	for index in json.data.size():
		var witness := _parse_witness(json.data[index], "%s row %d" % [path.get_file(), index + 1])
		if witness.is_empty():
			continue
		_fixture_count += 1
		var result := _replay(witness)
		if result == "clear":
			_promote_clear(witness)
		elif result == "miss":
			_misses += 1


func _parse_witness(row: Variant, source: String) -> Dictionary:
	if not _expect(row is Dictionary and row.get("id") is String and row["id"] in Catalog.IDS,
			"%s must name a declared campaign ID" % source):
		return {}
	var id: String = row["id"]
	var label := "%s %s [%s]" % [id, row.get("case", "witness"), source]
	var phase: Variant = row.get("phase")
	var terminal_tick: Variant = row.get("tick")
	if not _expect(phase in TERMINAL and _integer_between(terminal_tick, 0, MAX_MOVING_TICK)
			and (id != FINALE or terminal_tick == 0) and row.get("commands") is Array
			and row.get("case", "") is String and row.get("reason", "") is String,
			"%s has an invalid phase, expected tick, commands, case or reason" % label):
		return {}
	var batches: Dictionary = {}
	var previous_tick := 0
	for command in row["commands"]:
		if not _expect(command is Array and command.size() >= 2
				and _integer_between(command[0], previous_tick, 2147483647)
				and _valid_command(command), "%s has an invalid or out-of-order command: %s" % [label, str(command)]):
			return {}
		var tick := int(command[0])
		if not _expect(id == FINALE or tick <= terminal_tick, "%s has a command after the expected verdict" % label):
			return {}
		var batch: Array = batches.get_or_add(tick, [])
		batch.append(command.slice(1))
		previous_tick = tick
	var witness := {"id": id, "label": label, "phase": phase, "tick": int(terminal_tick), "batches": batches}
	if row.has("reason"):
		witness["reason"] = row["reason"]
	return witness


func _valid_command(command: Array) -> bool:
	match command[1]:
		"GO", "CANCEL":
			return command.size() == 2
		"TAKE":
			return command.size() == 3 and command[2] is String
		"PLACE":
			return command.size() == 4 and _integer_between(command[2], -2147483648, 2147483647) \
				and _integer_between(command[3], -2147483648, 2147483647)
	return false


func _new_attempt(id: String) -> AttemptModel:
	_attempt_id += 1
	return AttemptModel.new(_layouts[id], _attempt_id)


func _replay(witness: Dictionary) -> String:
	var id: String = witness.id
	var label: String = witness.label
	if not _layouts.has(id):
		return ""
	var before := _failures.size()
	var attempt := _new_attempt(id)
	var state := attempt.snapshot()
	var gift := id == FINALE
	var initial_phase := "gift" if gift else "ready"
	_same([state.get("level_id"), state.get("attempt_id"), state.get("phase"), state.get("tick")],
		[id, _attempt_id, initial_phase, 0], label + " fresh attempt")
	_same(attempt.step([]), [], label + " idle entry emits nothing")
	_same(attempt.snapshot(), state, label + " idle entry does not advance")
	var batches: Dictionary = witness.batches
	var ticks: Array = batches.keys() if gift else range(int(witness.tick) + 1)
	var valid_phases := [initial_phase if gift else "running", "clear", "miss"]
	var delivered_batches := 0
	var trace: Array[Dictionary] = []
	for tick in ticks:
		if state.get("phase") in TERMINAL:
			break
		var commands: Array = batches.get(tick, [])
		if not commands.is_empty():
			delivered_batches += 1
		var events := attempt.step(commands)
		state = attempt.snapshot()
		var clock: int = 0 if gift else tick
		if not _expect(state.get("tick") == clock and state.get("phase") in valid_phases,
				"%s at witness tick %d: unexpected phase or clock %s/%s" % [
					label, tick, str(state.get("phase")), str(state.get("tick")),
				]):
			break
		for event in events:
			_same(event.get("simulation_tick"), clock, label + " event tick at %d" % tick)
			_append_event(trace, event, label)
	_same(delivered_batches, batches.size(), label + " all command batches reached their tick")
	_same([state.get("phase"), state.get("tick")], [witness.phase, witness.tick], label + " terminal phase/tick")
	if witness.has("reason"):
		_same(state.get("reason"), witness.reason, label + " terminal reason")
	_verify_verdict(trace, witness, gift)
	if state.get("phase") in TERMINAL:
		_same(attempt.step([["GO"], ["TAKE", "B1"], ["PLACE", 72, 144]]), [],
			label + " terminal commands emit nothing")
		_same(attempt.snapshot(), state, label + " terminal snapshot stays frozen")
	return str(state.get("phase")) if _failures.size() == before else ""


func _append_event(trace: Array[Dictionary], event: Dictionary, label: String) -> void:
	_same(event.get("attempt_id"), _attempt_id, label + " event attempt")
	var sequence: Variant = event.get("sequence")
	var previous: Variant = trace.back().get("sequence") if not trace.is_empty() else -1
	_expect(sequence is int and previous is int and sequence > previous, label + " event sequence increased")
	trace.append(event)


func _verify_verdict(trace: Array[Dictionary], witness: Dictionary, gift: bool) -> void:
	var verdicts: Array = []
	var gifts: Array = []
	for event in trace:
		match event.get("kind"):
			"clear", "miss":
				verdicts.append([event.get("kind"), event.get("simulation_tick")])
				if event.get("kind") == "miss" and witness.has("reason"):
					_same(event.get("reason"), witness.reason, witness.label + " miss event reason")
			"gift":
				gifts.append(event.get("simulation_tick"))
			"end":
				_expect(false, witness.label + " emitted an ending rather than a model verdict")
	_same(verdicts, [[witness.phase, witness.tick]], witness.label + " one terminal event")
	_same(gifts, [0] if gift and witness.phase == "clear" else [], witness.label + " gift event ticks")


func _promote_clear(witness: Dictionary) -> void:
	if not _clears.has(witness.id):
		_clears[witness.id] = witness


func _verify_same_tick() -> void:
	if not _layouts.has("L01"):
		return
	var first := _new_attempt("L01")
	var last := _new_attempt("L01")
	var take := ["TAKE", "B1"]
	var place := ["PLACE", 112, 104]
	var forward := first.step([take, place])
	var reverse := last.step([place, take])
	_same(_event_kinds(forward), ["select", "place"], "L01 same-tick TAKE then PLACE commits")
	_same(_event_kinds(reverse), ["reject", "select"], "L01 same-tick PLACE before TAKE is rejected")
	_same(last.snapshot().get("held"), "B1", "L01 rejected early PLACE does not buffer a release")
	_same([first.snapshot().get("tick"), last.snapshot().get("tick")], [0, 0],
		"L01 neither command order spends an extra tick")


func _verify_late_gift() -> void:
	if not _layouts.has(FINALE):
		return
	var attempt := _new_attempt(FINALE)
	var original := attempt.snapshot()
	_same([original.get("phase"), original.get("tick")], ["gift", 0], "L30 starts untimed")
	for index in LATE_WAIT:
		if not attempt.step([]).is_empty() or attempt.snapshot().get("tick") != 0:
			_expect(false, "L30 idle gift advanced or emitted an event on update %d" % (index + 1))
			return
	_same(attempt.snapshot(), original, "L30 long wait preserves the entire tableau")
	var gift: Dictionary = _layouts[FINALE].gift
	var bounds: Array = gift.accept
	var valid := ["PLACE", floori((bounds[0] + bounds[2]) / 2.0), floori((bounds[1] + bounds[3]) / 2.0)]
	var wrong := ["PLACE", int(gift.milo[0]), int(gift.milo[1])]
	var take := ["TAKE", "B1"]
	var refused := attempt.step([["GO"], valid])
	_same(_event_kinds(refused), ["reject"], "L30 a bare release cannot gift an unheld box")
	_same(attempt.snapshot(), original, "L30 GO and a bare release leave the offer pending")
	var returned := attempt.step([take, wrong])
	_same(_event_kinds(returned), ["select", "return"], "L30 the wrong recipient returns the case")
	_same(attempt.snapshot(), original, "L30 invalid placement restores the stationary gift")
	var accepted := attempt.step([take, valid])
	var state := attempt.snapshot()
	_same(_event_kinds(accepted), ["select", "gift", "clear"], "L30 gift precedes same-tick credit")
	_same([state.get("phase"), state.get("tick")], ["clear", 0], "L30 a genuine offer clears with no clock")
	_same(state.get("foot"), original.get("foot"), "L30 accepting the offer does not march Milo away")
	var case_box: Dictionary = state.get("boxes", {}).get("B1", {})
	_same([case_box.get("state"), case_box.get("center")],
		["accepted", Vector2(gift.friend[0], gift.friend[1] + 8)], "L30 the restored case lands at the friend's shoes")
	var witness := _parse_witness({
		"id": FINALE, "case": "late-retry", "phase": "clear", "tick": 0,
		"commands": [[LATE_WAIT, "GO"], [LATE_WAIT, "TAKE", "B1"], [LATE_WAIT] + wrong,
			[LATE_WAIT + 1, "TAKE", "B1"], [LATE_WAIT + 1] + valid],
	}, "native finale")
	_verify_verdict(accepted, witness, true)
	_same(attempt.step([take, valid]), [], "L30 terminal gift cannot be awarded twice")
	_same(attempt.snapshot(), state, "L30 terminal gift remains frozen")
	if _replay(witness) == "clear":
		_clears[FINALE] = witness


func _verify_shell() -> bool:
	var scene := load("res://app/Main.tscn") as PackedScene
	if not _expect(scene != null, "Shell main scene could not be loaded"):
		return false
	var flow := scene.instantiate() as Control
	var script: Script = flow.get_script() if flow != null else null
	if not _expect(script != null and script.can_instantiate(),
			"Shell Flow failed to load; check the runtime scripts and imported assets."):
		if flow != null:
			flow.free()
		return false
	root.add_child(flow)
	if not _expect(is_instance_valid(flow.get("_hud")), "Shell Flow did not initialize its HUD."):
		flow.free()
		return false
	flow.set_physics_process(false)
	flow.set_process(false)
	# A headless window may not provide enough display pixels for the normal fit.
	if not flow._stage_rect.has_area():
		flow._stage_rect = flow._hud.fit(Vector2(1024, 640), 1.0)
	if not _expect(flow._screen == "title" and flow._cleared.is_empty(), "Shell needs a fresh transient title"):
		flow.free()
		return false
	flow._hud.invoked.emit("SETTINGS")
	if not flow._muted:
		flow._hud.invoked.emit("SOUND")
	flow._hud.invoked.emit("BACK")
	flow._hud.invoked.emit("PLAY")
	for index in Catalog.IDS.size():
		if not _play_shell_room(flow, Catalog.IDS[index], index):
			flow.free()
			return false
		flow._hud.invoked.emit("FINISH" if index == Catalog.IDS.size() - 1 else "NEXT")
		await process_frame
	_same(flow._screen, "end", "Shell Finish after the real gift enters END")
	flow.free()
	if _failures.is_empty():
		print("Campaign shell PASS: 29 safe exits, 1 untimed gift, deliberate Next/Finish, transient progress.")
	return _failures.is_empty()


func _play_shell_room(flow: Control, id: String, index: int) -> bool:
	var gift := id == FINALE
	var expected := "gift" if gift else "ready"
	if not _expect(flow._attempt != null and flow._screen == expected
			and flow._attempt.snapshot().get("level_id") == id and flow._attempt.snapshot().get("tick") == 0,
			"%s shell did not open a fresh %s room" % [id, expected]):
		return false
	if gift:
		flow._hud.invoked.emit("FINISH")
		if not _expect(flow._screen == "gift" and flow._cleared.size() == index,
				"Shell accepted Finish before a genuine L30 offer"):
			return false
	var witness: Dictionary = _clears[id]
	var batches: Dictionary = witness.batches
	var ticks: Array = batches.keys() if gift else range(int(witness.tick) + 1)
	for tick in ticks:
		flow._queued.append_array(batches.get(tick, []))
		flow._physics_process(1.0 / 60.0)
		if not _expect(flow._attempt != null, "%s shell lost the current attempt at tick %d" % [id, tick]):
			return false
		var state: Dictionary = flow._attempt.snapshot()
		var clock: int = 0 if gift else tick
		if not _expect(state.get("tick") == clock and flow._screen in ["running", "gift", "clear"],
				"%s shell stalled or left play at witness tick %d (%s)" % [id, tick, flow._screen]):
			return false
		if gift and flow._screen == "gift":
			flow._hud.invoked.emit("FINISH")
			if not _expect(flow._screen == "gift" and flow._cleared.size() == index,
					"Shell accepted Finish after an invalid L30 offer"):
				return false
	if not _expect(flow._screen == "clear" and flow._cleared.has(id) and flow._cleared.size() == index + 1,
			"%s shell did not grant exactly its own clear" % id):
		return false
	if id in ["L19", "L29"]:
		flow._hud.invoked.emit("FINISH")
		return _expect(flow._screen == "clear" and flow._cleared.size() == index + 1,
			"%s shell Finish must not treat a moving-room clear as END" % id)
	return true


func _event_kinds(events: Array[Dictionary]) -> Array:
	return events.map(func(event: Dictionary) -> Variant: return event.get("kind"))


func _point_in_world(value: Variant) -> bool:
	return value is Array and value.size() == 2 and _numeric(value[0]) and _numeric(value[1]) \
		and value[0] >= 0 and value[0] <= 320 and value[1] >= 0 and value[1] <= 180


func _integer_between(value: Variant, low: int, high: int) -> bool:
	return _numeric(value) and value >= low and value <= high and value == floorf(value)


func _numeric(value: Variant) -> bool:
	return value is int or (value is float and is_finite(value))


func _same(actual: Variant, expected: Variant, label: String) -> void:
	if actual != expected:
		_failures.append("%s: expected %s, got %s" % [label, str(expected), str(actual)])


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		_failures.append(message)
	return condition
