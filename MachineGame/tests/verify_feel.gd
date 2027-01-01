extends SceneTree

const Flight = preload("res://simulation/Flight.gd")
const Rig = preload("res://simulation/TowerRig.gd")
const Attempt = preload("res://simulation/Attempt.gd")
const Rehearsal = preload("res://simulation/Rehearsal.gd")

var _failures := 0


func _initialize() -> void:
	_coyote()
	_replay()
	_motors()
	_narrow_landing()
	print("Feel: %d failures." % _failures)
	quit(int(_failures > 0))


func _floor(moves: Array, start := Vector2(103, Flight.DECK)) -> Dictionary:
	return {"id": "L01", "zone": "home", "moves": moves, "start": start, "exit": 250.0,
		"gap": Vector2(104, 230), "crane": {"x": 100, "width": 36, "cable": 30}}


func _jumped(events: Array[Dictionary]) -> bool:
	return events.any(func(event: Dictionary): return event.kind == "move" \
		and event.action == "JUMP" and event.launched)


func _coyote() -> void:
	for late in [1, 6, 7]:
		var sim := Flight.new(_floor([[1, "RIGHT", 1.0], [1 + late, "JUMP", 1.25, 120],
			[2 + late, "JUMP", 1.25, 155]]))
		_check(not _jumped(sim.step(["GO", "JUMP"])), "manual jump overrode the schedule")
		_check(sim.snapshot().motion == "fall" and not sim.snapshot().grounded,
			"grace turned a missing floor into support")
		for i in late - 1:
			_check(not _jumped(sim.step([])), "jump before its scheduled cue")
		var from := sim.snapshot()
		_check(_jumped(sim.step([])) == (late <= 6), "wrong grace at offset %d" % late)
		if late <= 6:
			var state := sim.snapshot()
			_check(state.motion == "jump" and not state.grounded and state.support.is_empty() \
				and state.foot.x > from.foot.x and state.foot.y < from.foot.y \
				and is_equal_approx(state.vertical, from.vertical - 120.0 + Rig.GRAVITY * Flight.STEP),
				"grace did not execute the scheduled physical jump")
		_check(not _jumped(sim.step([])), "second jump while still airborne")

	var dropped := Flight.new(_floor([[1, "DROP", 1.0], [2, "JUMP", 1.25]]))
	dropped.step(["GO"])
	_check(not dropped.snapshot().grounded and not _jumped(dropped.step([])),
		"an intentional DROP granted an air jump")
	var late_drop := Flight.new(_floor([[1, "RIGHT", 1.0], [2, "DROP", 4.0]]))
	late_drop.step(["GO"])
	late_drop.step([])
	_check(late_drop.snapshot().foot.x == 105.0 and late_drop.snapshot().motion == "fall",
		"DROP consumed the jump grace instead of continuing the fall")
	var airborne := Flight.new(_floor([[1, "JUMP", 1.25]], Vector2(110, Flight.DECK)))
	_check(not _jumped(airborne.step(["GO"])), "spawn in air granted a jump")

	var hatch := _floor([[28, "JUMP", 1.25]], Vector2(120, Flight.DECK))
	hatch.hatch = 1
	var withdrawn := Flight.new(hatch)
	withdrawn.step(["GO"])
	for i in 26:
		withdrawn.step([])
	_check(not withdrawn.snapshot().grounded and not _jumped(withdrawn.step([])),
		"disappearing hatch granted a jump without a step")

	var beam := _floor([[1, "RIGHT", 1.25], [7, "JUMP", 1.25]], Vector2(117, Flight.DECK - Rig.HEIGHT))
	beam.crane.cable = Flight.DECK - Rig.RAIL_Y - Rig.SLING - Rig.HEIGHT
	var beam_edge := Flight.new(beam)
	_check(beam_edge.snapshot().support == "beam", "beam fixture did not start on real support")
	beam_edge.step(["GO"])
	for i in 5:
		beam_edge.step([])
	_check(_jumped(beam_edge.step([])), "walk off a counterbalanced beam lacked grace")


func _replay() -> void:
	var landing := _floor([[180, "RIGHT", 1.0], [203, "JUMP", 1.1]], Vector2(82, Flight.DECK))
	landing.leap = Vector2(100, 119)
	landing.gap = Vector2(146, 174)
	landing.exit = 210.0
	landing.crane = {"x": 110, "width": 44, "cable": 35}
	var room := {"id": landing.id, "zone": landing.zone, "floors": [landing], "pitch": 0, "run": 0}
	var paths := [[[0, Vector2(160, 65)], [155, "RELEASE"]]]
	var replay := Rehearsal.new(room, paths)
	replay.advance(Rehearsal.LIMIT)
	_check(replay.passed and replay.jumps == 1, "rehearsal refused a real, grace-assisted rescue: " + replay.reason)
	var live := Attempt.new(room)
	var launch_tick := -1
	for i in replay.ticks:
		var commands := []
		for row: Array in paths[0]:
			if row[0] == i:
				commands.append(row[1])
		if _jumped(live.step(commands)):
			launch_tick = live.local_tick()
	var state := live.snapshot()
	_check(launch_tick == 203 and state.phase == "clear" and state.grounded and state.crossed \
		and state.tick == replay.ticks, "live replay did not earn the same grounded beam crossing")
	var omitted := Rehearsal.new(room, paths, true)
	omitted.advance(Rehearsal.LIMIT)
	_check(omitted.passed and omitted.reason == "fall", "grace bypassed the missing rescue")

	var first := _floor([[1, "RIGHT", 1.0]])
	var rewind_room := {"id": first.id, "floors": [first], "pitch": 0, "run": 0}
	var rewind := Attempt.new(rewind_room)
	rewind.step(["GO"])
	for i in 60:
		rewind.step()
	var retry := rewind_room.duplicate(true)
	retry.floors[0].gap.x = 102
	retry.floors[0].moves = [[1, "JUMP", 1.0]]
	_check(rewind.retry_here(retry) and rewind.local_tick() == 0 \
		and not _jumped(rewind.step(["GO"])), "rewind carried stale grace into a new attempt")


func _motors() -> void:
	var floor := _floor([[300, "RIGHT", 1.0]])
	var aim := Flight.new(floor)
	var drag := Flight.new(floor)
	var target := Vector2(190, 60)
	var origin := Vector2(aim.snapshot().pivot.x, aim.snapshot().cable)
	var before := origin
	var bounded := true
	var steady := Vector2.ZERO
	var start_aim := Vector2.ZERO
	var start_drag := Vector2.ZERO
	var first := Vector2.ZERO
	var first_drag := Vector2.ZERO
	for tick in 60:
		aim.step([target] if tick == 0 else [])
		drag.step([{"drag": target}] if tick == 0 else [])
		var state := drag.snapshot()
		var next := Vector2(state.pivot.x, state.cable)
		steady = steady.max((next - before).abs() / Flight.STEP)
		bounded = bounded and state.hook.distance_to(state.pivot) <= state.cable + 0.002 and state.tension >= 0
		before = next
		if tick == 0:
			var normal := aim.snapshot()
			first = Vector2(normal.pivot.x, normal.cable) - origin
			first_drag = next - origin
		if tick == 5:
			var normal := aim.snapshot()
			start_aim = Vector2(normal.pivot.x, normal.cable) - origin
			start_drag = next - origin
	_check(first_drag.x > 1.2 * first.x and first_drag.y > 1.2 * first.y \
		and start_drag.x > start_aim.x and start_drag.y > start_aim.y,
		"drag did not move the trolley and drum sooner")
	_check(bounded and steady.x <= Rig.DRIVE_SPEED + 0.001 and steady.y <= Rig.LIFT_SPEED + 0.001,
		"drag exceeded motor bounds or broke the cable constraint")
	var released := drag.snapshot()
	var events := drag.step(["RELEASE"])
	_check(events.any(func(event: Dictionary): return event.kind == "dispatch" \
		and event.center == released.center and event.velocity == released.velocity),
		"release did not use the actual load pose and momentum")

	var key := Flight.new(floor)
	var after_drag := Flight.new(floor)
	key.step(["RIGHT", "DOWN"])
	after_drag.step([{"drag": target}, "RIGHT", "DOWN"])
	for tick in 30:
		var commands := ["STOP_X", "STOP_Y"] if tick == 10 else []
		key.step(commands)
		after_drag.step(commands)
	_check(key.snapshot() == after_drag.snapshot(), "drag assist leaked into held or stopped key input")

	floor.stop = Rect2(156, 95, 8, 7)
	floor.crane.cable = 45
	var blocked := Flight.new(floor)
	blocked.step([{"drag": Vector2(210, 55)}])
	var guard := false
	var clear_left := true
	for tick in 60:
		blocked.step([])
		var state := blocked.snapshot()
		guard = guard or state.guard
		clear_left = clear_left and state.center.x + floor.crane.width * 0.5 <= floor.stop.position.x + 0.001
	_check(guard and clear_left, "a touch drag passed a post without clearance")
	blocked.step([{"drag": Vector2(210, 14)}])
	for tick in 100:
		blocked.step([])
	_check(blocked.snapshot().center.x > floor.stop.end.x, "the interlock did not allow a safe hoist")

	print("Aim vs drag after six ticks: trolley %.3f -> %.3f px, drum %.3f -> %.3f px; peaks %.3f/%.3f px/s."
		% [start_aim.x, start_drag.x, start_aim.y, start_drag.y, steady.x, steady.y])


func _narrow_landing() -> void:
	# L22's seventh hook: holding the faster ramp until release misses the rim.
	var floor := {"id": "L22", "zone": "market", "start": Vector2(226, 128), "exit": 82,
		"gap": Vector2(120, 158), "cuts": [Vector2(167, 191)], "shelves": [Rect2(169, 94, 15, 7)],
		"crane": {"x": 211, "rise": 31, "cable": 77, "width": 44}, "draft": -28,
		"moves": [[120, "JUMP", -9.0 / 35.0, 104.0], [155, "WAIT", 0.0], [185, "LEFT", -0.9],
			[193, "JUMP", -1.0, 189.0], [264, "LEFT", -1.28]]}
	var sim := Flight.new(floor)
	var commands := {0: {"drag": Vector2(211, 40)}, 52: {"drag": Vector2(139, 40)}, 188: "RELEASE"}
	for tick in 320:
		sim.step([commands[tick]] if commands.has(tick) else [])
	var state := sim.snapshot()
	_check(state.crossed and state.phase == "clear", "short touch response lost the narrow L22 crossing")


func _check(ok: bool, reason: String) -> void:
	if not ok:
		_failures += 1
		printerr(reason)
