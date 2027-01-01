extends "verify_brothers.gd"


func _run() -> void:
	if not "--yt-endless" in OS.get_cmdline_user_args() or not "--transient" in OS.get_cmdline_user_args():
		printerr("Use -- --transient --yt-endless.")
		quit(2)
		return
	_open(true)
	var progress := _game._save as Brothers.PlayablesProgress
	_check(progress != null and _game._portrait and not progress.hosted and not progress._writable,
		"local Endless preview must not read or write a save")
	_menu_contract()
	_cloud_codec(progress)
	await _playables_run(progress)
	await _close_view()
	print("Playables: %d failures." % _failures)
	quit(int(_failures > 0))


func _menu_contract() -> void:
	for css in [Vector2i(280, 996), Vector2i(320, 568), Vector2i(390, 844), Vector2i(620, 620),
			Vector2i(1400, 400), Vector2i(960, 270)]:
		_fit(css, 2 if css.x < 400 else 1)
		_targets(["ENDLESS", "DIFFICULTY", "SETTINGS"])
		_check(_game._hud.geometry().buttons.size() == 3 and _game._portrait,
			"non-Endless control or changed course")
		_press("SETTINGS")
		_check(_game._screen == "settings" and not _game._hud.geometry().buttons.has("SOUND"),
			"Playables has a competing mute control")
		_press("BACK")
		_check(_game._screen == "menu", "settings did not return")
	_fit(Vector2i(390, 844))
	for action in ["START", "CONTINUE", "LEVELS", "TUTORIAL", "RIDE_PRACTICE", "EXIT", "LAYOUT", "ROOM_L01"]:
		_game._act(action)
		_check(_game._screen == "menu", "non-Endless action accepted: " + action)


func _cloud_codec(progress: Brothers.PlayablesProgress) -> void:
	var fresh := progress._encode([], progress.settings)
	_check(fresh.begins_with(progress.PLAYABLES_SCHEMA) and not progress._decode(fresh).is_empty(),
		"first cloud save not canonical")
	progress.record_mix(3, 23)
	_press("DIFFICULTY")
	_check(progress.difficulty == Brothers.Difficulty.HARD and progress.best == 0,
		"difficulty did not isolate records")
	progress.record_mix(4, 42)
	progress.adjust(0)
	var encoded := progress._encode([], progress.settings)
	var restored := progress._decode(encoded)
	_check(not restored.is_empty() and restored.bests == {"Normal": [3, 23], "Hard": [4, 42]}
		and restored.difficulty == "Hard" and restored.music == 50, "cloud record/setting round trip")
	_check(progress._decode(encoded.replace("[4,42]", "[4,65]")).is_empty() \
		and progress._decode(encoded.replace("\"Hard\"", "\"Unknown\"")).is_empty() \
		and progress._decode(encoded + " ").is_empty() \
		and progress._decode("bp23-brothers-v1:" + encoded.get_slice(":", 1)).is_empty(),
		"corrupt, impossible, or foreign data was accepted")
	progress._finish_load(false, restored)
	_check(progress.best == 4 and progress.best_duets == 42, "selected records not restored")
	progress._finish_load(false, {})


func _playables_run(progress: Brothers.PlayablesProgress) -> void:
	_press("ENDLESS")
	_settle()
	if not _check(_game._screen == "ready" and _game._endless and _game._layout.floors.size() == 16, "Endless start"):
		return
	# The host's input and resize lifecycle are also tested against an actual
	# Web export; this native driver follows only the admitted motor trace.
	var trace: Array = _game._director.inputs
	for _frame in trace.size() * 1500:
		if not _game._live():
			break
		var state := _game._state
		if not state.riding:
			for row: Array in trace[state.floor_index]:
				if row[0] == state.local_tick:
					if row[1] is Vector2:
						_game._aim(row[1])
					else:
						_game._act(row[1])
		_game._tick_once()
		if _game._view_pending:
			_game._refresh()
	if not _check(_game._screen == "clear" and _game._score == 1 and progress.best == 1,
			"real room didn't bank a personal best"):
		return
	_advance("draft")
	_targets(Brothers.PICKS.slice(0, _game._offers.size()))
	var cards := _game._offers.duplicate(true)
	var tick := int(_game._state.tick)
	progress.hosted = true
	progress.host_paused = true
	progress.changed.emit()
	_check(_game._host_frozen and _game.get_tree().paused and not RenderingServer.render_loop_enabled,
		"host did not freeze the real game")
	_game._act("PICK_0")
	_game._process(5)
	_check(_game._state.tick == tick and _game._offers == cards and not _game._audio._output,
		"paused draft processed controls, time, or audio")
	progress.host_paused = false
	progress.changed.emit()
	progress.hosted = false
	_check(_game._screen == "draft" and RenderingServer.render_loop_enabled, "host resume changed screen")
	_press("PICK_0")
	_advance()
	var state := _game._state.duplicate(true)
	_fit(Vector2i(780, 360))
	_check(_game._portrait and _game._screen == "ready" and _game._state == state, "resize reset the run")
