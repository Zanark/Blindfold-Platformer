extends SceneTree

const MainScene = preload("res://app/Main.tscn")

var _failures: Array[String] = []


func _initialize() -> void:
	_verify.call_deferred()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _frames(flow: Control, count: int) -> void:
	for index in count:
		flow._physics_process(1.0 / 60.0)


func _verify() -> void:
	var flow := MainScene.instantiate() as Control
	root.add_child(flow)
	flow.set_process(false)
	flow.set_physics_process(false)
	# Headless display drivers can report a tiny window regardless of project settings.
	flow._stage_rect = flow._hud.fit(Vector2(1024, 640), 1.0)
	_expect(flow._screen == "title" and flow._attempt == null, "Title must not start a walk.")
	flow._on_hud_action("PLAY")
	if flow._attempt == null:
		push_error("A fitted playtest failed to open the first room.")
		quit(1)
		return
	_frames(flow, 25)
	_expect(flow._screen == "ready" and flow._attempt.snapshot().tick == 0,
		"Entering a room must not move Milo or consume a clock tick.")

	flow._on_hud_action("TAKE_B1")
	_frames(flow, 1)
	var state: Dictionary = flow._attempt.snapshot()
	_expect(state.phase == "running" and state.held == "B1" and state.tick == 0,
		"A shelf TAKE must reserve wood and start at tick zero.")
	_frames(flow, 30)
	flow._queued.push_back(["PLACE", 112, 104])
	flow._pause("Interrupted before the queued release.")
	_frames(flow, 60)
	state = flow._attempt.snapshot()
	_expect(state.tick == 30 and state.held == "B1", "Pause must drop queued commits, not held wood.")
	flow._on_hud_action("RESUME")
	_frames(flow, 10)
	_expect(flow._screen == "paused" and flow._confirm == "B1" and flow._attempt.snapshot().tick == 30,
		"Resume alone must not restart a held attempt.")
	flow._on_hud_action("TAKE_B2")
	_expect(flow._screen == "paused", "A different slot must not confirm the reservation.")
	flow._on_hud_action("TAKE_B1")
	_frames(flow, 1)
	state = flow._attempt.snapshot()
	_expect(state.tick == 31 and state.held == "B1", "Confirming the reservation must not place or retake.")

	flow._on_hud_action("RETRY")
	state = flow._attempt.snapshot()
	_expect(state.phase == "ready" and state.held == "" and state.boxes.B1.state == "rack" and state.tick == 0,
		"Retry must restore the same stationary room with its original supply.")
	flow._on_hud_action("PACE")
	flow._on_hud_action("GO")
	_frames(flow, 1)
	_frames(flow, 240)
	_expect(flow._attempt.snapshot().tick == 180, "Practice pace must advance 180 ticks in 240 updates.")
	flow._on_hud_action("PAUSE")
	flow._on_hud_action("PACE")
	flow._on_hud_action("RESUME")
	_frames(flow, 4)
	_expect(flow._attempt.snapshot().tick == 183, "A pending pace change must not alter a live attempt.")
	flow._on_hud_action("RETRY")
	flow._on_hud_action("TAKE_B1")
	_frames(flow, 1)
	_frames(flow, 99)
	flow._queued.push_back(["PLACE", 112, 104])
	_frames(flow, 477)
	_expect(flow._screen == "clear" and flow._cleared.has("L01"),
		"Only the resolved safe exit should publish the room clear.")
	flow._on_hud_action("REPLAY")
	_expect(flow._screen == "ready" and flow._cleared.has("L01"),
		"Replaying the room must not revoke the existing in-session clear.")

	if _failures.is_empty():
		print("Flow PASS: stationary entry, pause priority, reservation, retry, pace, retained clear.")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)
