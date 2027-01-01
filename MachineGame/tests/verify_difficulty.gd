extends "verify_brothers.gd"

const Difficulty = Brothers.Difficulty


func _run() -> void:
	if "--transient" not in OS.get_cmdline_user_args():
		quit(2)
		return
	for phone in [false, true]:
		_open(phone)
		_check(_game._save.difficulty == Difficulty.NORMAL, "new profile must default to Normal")
		_settings()
		_final_drag()
		_easy()
		_hard()
		await _normal_endless()
		await _close_view()
	print("Difficulty: %d failures." % _failures)
	quit(int(_failures > 0))


func _settings() -> void:
	_press("SETTINGS")
	_complete("settings")
	var size := _view.size
	for css: Vector2i in [Vector2i(280, 260), Vector2i(320, 568), size]:
		_fit(css, 2 if css.x == 320 else 1)
		_targets(["DIFFICULTY", "PACE", "MOTION", "SOUND", "CRT", "MUSIC", "EFFECTS", "BACK"])
	for mode: String in [Difficulty.HARD, Difficulty.EASY, Difficulty.NORMAL]:
		_press("DIFFICULTY")
		_check(_game._save.difficulty == mode \
			and mode in _game._hud._buttons.DIFFICULTY.accessibility_name, "difficulty didn't cycle or expose its name")
	_press("BACK")
	_complete("menu")


func _final_drag() -> void:
	if not _phone:
		return
	_press("TUTORIAL")
	_complete("ready")
	var point: Vector2 = _game._hud.geometry().beam.get_center()
	var pivot: Vector2 = _game._state.pivot
	_pointer(point, true)
	_pointer(point + Vector2(48, -12), false)
	_game._tick_once()
	_check(_game._state.block == "hooked" and _game._state.pivot.x > pivot.x and _game._queued == ["RELEASE"],
		"last touch sample did not get a physics step before release")
	_game._tick_once()
	_check(_game._state.block == "air" and _game._queued.is_empty(), "final touch sample delayed or repeated release")
	_to_menu()


func _story(mode: String) -> void:
	_game._save.set_difficulty(mode)
	_press("START")
	_press("SKIP")
	_check(_game._screen == "ready", "story start")


func _easy() -> void:
	_game._save.lose_life()
	_story(Difficulty.EASY)
	for _i in 4:
		_omit()
		if not _check(_game._screen == "rescue" and _game._rescues() == -1 and _game._save.lives == 2
				and not _game._hud._view.show_lives and not _game._fall.visible, "Easy spent a crane or a life"):
			return
		var speech := _game._hud.geometry()
		var kai: Vector2 = _game._stage.dialogue_anchors().kai * speech.viewport
		_check(speech.bubble.has_area() and speech.bubble_tip.distance_to(kai) < 10 * _game._hud._unit,
			"live rescue did not put the line on Kai's cab")
		var lost := _game._state.duplicate(true)
		_game._process(0.42)
		_press("PAUSE")
		var time := _game._elapsed
		_game._act("RETRY")
		_game._process(3)
		_check(_game._screen == "paused" and _game._paused_screen == "rescue" and _game._elapsed == time
			and _game._state == lost, "pause or retry moved the assisted runner")
		_press("SETTINGS")
		_check(not _game._hud.geometry().button_enabled.get("DIFFICULTY", false), "difficulty changed during play")
		_game._act("DIFFICULTY")
		_check(_game._save.difficulty == Difficulty.EASY, "controller accepted forbidden difficulty change")
		_press("BACK")
		_press("RESUME")
		_advance()
		_check(_game._state.local_tick == 0 and not _game._state.crossed and _game._save.cleared.is_empty(),
			"easy catch bypassed the puzzle")
	_to_menu()
	_press("TUTORIAL")
	_complete("ready")
	_omit()
	_check(_game._screen == "rescue" and _game._lesson == 0 and _game._save.lives == 2, "Easy lesson did not rescue")
	_advance()
	_to_menu()
	_press("ENDLESS")
	_complete("ready")
	_omit()
	_check(_game._screen == "rescue" and _game._rescues() == -1 and _game._run_lives == 3
		and _game._score == 0 and not _game._hud.geometry().shields.has_area(), "Easy Endless spent lives or showed a shield")
	_advance()
	_to_menu()


func _hard() -> void:
	_story(Difficulty.HARD)
	_omit()
	_check(_game._screen == "death" and _game._rescues() == 0 and _game._lives() == 2
		and _game._fall.visible, "Hard must lose a life without a crane")
	_advance()
	_to_menu()
	_press("TUTORIAL")
	_complete("ready")
	_omit()
	_check(_game._screen == "lesson_fall" and _game._practice_lives == 2 and _game._save.lives == 2,
		"Hard lesson didn't spend a practice-only life")
	_advance()
	_to_menu()
	_press("ENDLESS")
	_complete("ready")
	_check("net" not in _game._powers.eligible() and "spare" not in _game._powers.eligible(),
		"Hard drafted out of immediate life loss")
	_check(not _game._hud.geometry().rescue_meter.has_area() and not _game._hud.geometry().shields.has_area(),
		"Hard Endless advertised protection")
	_omit()
	_check(_game._screen == "death" and _game._run_lives == 2, "Hard Endless did not spend a life")
	_advance()
	_to_menu()


func _normal_endless() -> void:
	_game._save.set_difficulty(Difficulty.NORMAL)
	_press("ENDLESS")
	_complete("ready")
	for idx in 3:
		_omit()
		_check(_game._screen == "rescue" and _game._rescues() == 2 - idx and _game._run_lives == 3,
			"Normal run did not have exactly three uses")
		_advance()
	_omit()
	_check(_game._screen == "death" and _game._run_lives == 2 and _game._rescues() == 0, "Normal ran out without a loss")
	_advance()
	# Advance the real draft until the seeded card is offered; take other cards
	# via the same UI in the meantime. Verify the controller adds a charge once.
	for idx in 6:
		await _replay(_game._director.inputs, false)
		_advance("draft")
		var slot := -1
		for i in _game._offers.size():
			if _game._offers[i].id == "spare":
				slot = i
		_press(Brothers.PICKS[maxi(0, slot)])
		_game._act("PICK_0")
		_advance()
		_check(_game._rescues() == int(slot >= 0), "draft didn't grant exactly one finite rescue")
		if slot >= 0:
			_omit()
			_check(_game._screen == "rescue" and _game._rescues() == 0 and _game._run_lives == 2,
				"Spare Hook did not protect a real fall")
			_advance()
			return
	_check(false, "fixture seed did not offer Spare Hook")
