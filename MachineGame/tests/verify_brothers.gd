extends SceneTree

const Main = preload("res://app/Main.tscn")
const Brothers = preload("res://app/Brothers.gd")
const Route = preload("res://campaign/Route.gd")
const Family = preload("res://campaign/RescueProgress.gd")
const Previous = preload("res://shared/CampaignProgress.gd")

var _game: Brothers
var _view: SubViewport
var _frames := ""
var _phone := false
var _failures := 0
var _drops := 0
var _clears := 0
var _rides := 0
var _poses := 0
var _finger := Vector2.ZERO
var _initial := Vector2.ZERO
var _origin := Vector2.ZERO
var _exit_frames := 0
var _mix_clears := 0
var _mix_releases := 0
var _expected := 0
var _checks := 0
var _sample := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_sample = "--sample" in args
	for arg in args:
		if arg.begins_with("--save-test="):
			_saves(arg.trim_prefix("--save-test="))
			print("Brothers persistence: %d failures." % _failures)
			quit(int(_failures > 0))
			return
		if arg.begins_with("--frames="):
			_frames = arg.trim_prefix("--frames=")
			if DisplayServer.get_name() == "headless" or not _frames.is_absolute_path() \
					or DirAccess.dir_exists_absolute(_frames) or DirAccess.make_dir_recursive_absolute(_frames) != OK:
				printerr("Provide a new absolute frame directory and a graphical renderer.")
				quit(2)
				return
	if "--transient" not in args:
		printerr("Use --transient for play tests.")
		quit(2)
		return
	if "--clock-only" in args:
		await _clock()
		quit(int(_failures > 0))
		return
	if "--bedtime" in args:
		_open(false)
		_press("EXIT")
		_game._process(3.5)
		_check(_game._screen == "moving" and _game._bedroom._quilt.visible, "bedtime before quit")
		if _failures:
			quit(1)
			return
		print("Brothers bedtime: asleep, awaiting native exit.")
		_game._process(0.2)
		process_frame.connect(_watch_exit)
		return
	for card: Array in Route.STORY.values():
		_kai_line(card[2])
	for zone: Array in Brothers.Director.Mix.BANTER.values():
		for line: String in zone:
			_kai_line(line)
	for phone in [false, true]:
		_open(phone)
		await _menu()
		await _training()
		await _play()
		await _endless()
		await _close_view()
	_check(_clears == (6 if _sample else 60) and _rides == _expected - _clears and _drops == _expected,
		"incomplete gesture route")
	_check(_mix_clears == (4 if _sample else 62), "incomplete endless cycle")
	if not _frames.is_empty():
		await _clock()
	print("Endless: %d clears, %d gesture releases; %d live visor checks." % [_mix_clears, _mix_releases, _checks])
	print("Brothers: %d rooms, %d gesture releases, %d rides, %d camera samples, %d failures."
		% [_clears, _drops, _rides, _poses, _failures])
	quit(int(_failures > 0))


func _kai_line(line: String) -> void:
	_check(line.begins_with("Kai: ") and line.count(":") == 1, "Milo cannot hear the harbor: " + line)


func _watch_exit() -> void:
	_exit_frames += 1
	if _exit_frames > 2:
		printerr("The native process did not exit.")
		quit(1)


func _open(phone: bool) -> void:
	_phone = phone
	_view = SubViewport.new()
	_view.size = Vector2i(390, 844) if phone else Vector2i(1024, 640)
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_game = Main.instantiate()
	_view.add_child(_game)
	_game.set_process(false)
	_game.set_physics_process(false)
	_game._rng.seed = 7041 if phone else 4533
	_check(_game._screen == "menu" and _game._portrait == phone and not _game._shade.visible,
		"launch into visible bedroom")


func _menu() -> void:
	var normal := _view.size
	var ratios := [Vector2i(320, 568), Vector2i(390, 844)] if _phone else \
		[Vector2i(640, 360), Vector2i(960, 270), Vector2i(1024, 640)]
	for css: Vector2i in ratios:
		_fit(css, 3 if _phone else 1)
		_targets(["START", "ENDLESS", "LEVELS", "TUTORIAL", "SETTINGS", "EXIT", "RIDE_PRACTICE"])
		_check(not _game._hud.geometry().buttons.has("LAYOUT"), "non-Pages menu exposed the layout switch")
		_game._act("LAYOUT")
		_check(_game._portrait == _phone and _game._screen == "menu", "unguarded layout change")
		_pages_menu()
		_title()
		await _snap("menu-%dx%d" % [css.x, css.y])
		_camera()
	_fit(normal)
	_game._process(0.46)
	_title()
	await _snap("menu")
	if not _phone and not _frames.is_empty():
		_check(Brothers.HUD.WORDMARK.get_image().save_png(_frames.path_join("title.png")) == OK, "title art")
	_press("LEVELS")
	_complete("levels")
	_check(not _game._hud.geometry().wordmark.has_area(), "logo stayed over the map")
	_check(not _game._hud.geometry().button_enabled.ROOM_L02, "L02 is locked")
	_game._act("ROOM_L30")
	_check(_game._screen == "levels", "locked room bypass")
	_press("MORE")
	_check(_game._page == 1, "map next page")
	_press("PREV")
	await _snap("levels")
	_press("BACK")
	_complete("menu")
	_press("SETTINGS")
	_complete("settings")
	_targets(["PACE", "MOTION", "SOUND", "CRT", "MUSIC", "EFFECTS", "DIFFICULTY", "BACK"])
	await _snap("settings")
	_press("PACE")
	_press("MOTION")
	_check(_game._reduced_motion() and _game._save.settings.pace == 75, "slow and reduced")
	_press("SOUND")
	_check(_game._save.settings.muted and not _game._audio._output, "mute")
	_press("SOUND")
	_press("BACK")
	_complete("menu")
	_press("EXIT")
	_game._process(3.49)
	_check(_game._screen == "moving" and _game._bedroom._quilt.visible, "sleep animation")
	await _snap("sleep")
	# Complete the actual process-exit path in the separate --bedtime invocation.
	_game._menu()
	_game._process(0.3)


func _pages_menu() -> void:
	var hud := _game._hud
	var menu := hud._view.duplicate(true)
	menu.layout_switch = true
	for cleared in [0, 1, 30]:
		menu.cleared = cleared
		hud.present(menu)
		var actions := ["START", "ENDLESS", "LEVELS", "TUTORIAL", "SETTINGS", "EXIT", "LAYOUT", "RIDE_PRACTICE"]
		if cleared:
			actions.append("CONTINUE")
		_targets(actions)
		var button: Button = hud._buttons.LAYOUT
		_check(button.accessibility_name == ("Desktop mode" if _phone else "Phone mode"),
			"layout button must name the destination")
		var font := button.get_theme_font("font")
		for line in button.text.split("\n"):
			_check(font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x \
				<= button.size.x - 8 * hud._unit, "clipped layout control")
	_game._present_hud()


func _title() -> void:
	var ui := _game._hud.geometry()
	var mark: Rect2 = ui.wordmark
	var screen := Rect2(Vector2.ZERO, Vector2(_view.size))
	_check(screen.encloses(mark) and mark.size.x >= Brothers.HUD.WORDMARK.get_width() * _game._pixel_ratio
		and absf(mark.get_center().x - screen.get_center().x) <= 1, "title outside safe area or illegible")
	for button: Rect2 in ui.buttons.values():
		_check(not mark.intersects(button), "logo covers a menu choice")
	var scene := _game._bedroom
	for actor: Sprite3D in [scene._kai, scene._milo]:
		var top := actor.texture.get_image().get_used_rect().position.y
		var head := actor.to_global(Vector3.UP * (16 - top) * actor.pixel_size)
		var y := scene._camera.unproject_position(head).y * _view.size.y / _game._theatre.size.y
		_check(mark.end.y < y, "logo masks a brother")
	if not _frames.is_empty():
		print("Marquee: ", _view.size, " ", mark)


func _camera() -> void:
	var scene := _game._bedroom
	var camera := scene._camera
	var aspect := Vector2(_view.size).aspect()
	for shot in ["start", "home", "exit"]:
		var start: Transform3D
		for i in 31:
			scene.present(shot, i / 30.0, i / 6.0, aspect, false)
			_poses += 1
			if i == 0:
				start = camera.global_transform
			for actor: Sprite3D in [scene._kai, scene._milo]:
				var pixels := actor.texture.get_image().get_used_rect()
				for x in [pixels.position.x, pixels.end.x]:
					for y in [pixels.position.y, pixels.end.y]:
						var at := Vector3(x - 16, 16 - y, 0) * actor.pixel_size
						if actor.flip_h:
							at.x *= -1
						var pos := actor.to_global(at)
						var point := camera.unproject_position(pos)
						_check(not camera.is_position_behind(pos) and Rect2(Vector2.ZERO,
							Vector2(_game._theatre.size)).grow(1.0).has_point(point),
							"%s at %d: actor outside camera at %s" % [shot, i, point])
		_check(camera.global_transform != start, shot + " stationary camera")
	_game._refresh()


func _training() -> void:
	_press("TUTORIAL")
	_game._process(1.38)
	await _snap("handheld")
	_complete("ready")
	_check(_game._stage._robots and _game._lesson == 0, "robot practice")
	_key(KEY_SPACE, true)
	_key(KEY_SPACE, false)
	_game._tick_once()
	_check(_game._state.block == "air", "Space did not detach")
	var tick: int = _game._state.tick
	for i in 4:
		_game._tick_once()
	_check(_game._state.tick == tick + 3, "75% clock")
	_wait_for_fall()
	_check(_game._screen == "rescue" and _game._save.lives == 3 and _game._rescues() == 2,
		"practice used its own crane charge")
	_advance()
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	_press("SETTINGS")
	_press("PACE")
	_press("MOTION")
	_press("BACK")
	_press("RESUME")
	_check(not _game._reduced_motion() and _game._pace == 100, "practice resume")
	_check(_game._story_rescues == 3, "practice spent the story crane")
	var rise := 25 if _phone else 0
	var first := [[0, Vector2(155, 34 + rise)], [155, "RELEASE"]]
	var lessons := [
		[first],
		[[[0, Vector2(215, 16 + rise)], [60, Vector2(134, 16 + rise)], [216, "RELEASE"]]],
		[[[0, Vector2(161, 32 + rise)], [138, "RELEASE"]]],
		[[[0, Vector2(154, 34 + rise)], [136, "RELEASE"]]],
		[[[0, Vector2(149, 31 + rise)], [141, "RELEASE"]]],
		[[[0, Vector2(124, 36 + rise)], [157, "RELEASE"]]],
	]
	if _phone:
		lessons.back().append_array([
			[[0, Vector2(153, 59)], [155, "RELEASE"]], first,
			[[0, Vector2(136, 59)], [155, "RELEASE"]],
		])
	for i in lessons.size():
		if i > 0:
			_advance()
			_check(_game._lesson == i, "wrong automatic lesson")
		await _snap("robots-%d" % (i + 1))
		await _replay(lessons[i], true)
		if not _check(_game._screen == "lesson_done", "robot lesson %d did not finish" % (i + 1)):
			return
		_check(_game._save.cleared.is_empty() and _game._save.lives == 3, "tutorial wrote progress")
	_advance()
	_check(_game._lesson == Brothers.Practice.CABLE_LESSON, "tutorial skipped the cable lesson")
	_press("PAUSE")
	_press("MENU")
	_press("RIDE_PRACTICE")
	_check(_game._lesson == Brothers.Practice.CABLE_LESSON and _game._screen == "ready",
		"direct practice did not start a fresh cable lesson")
	await _cable_lesson()
	_advance("menu")


func _cable_lesson() -> void:
	var ready: Vector2 = _game._hud.geometry().lesson_marker
	if not _check(ready.is_finite(), "missing first cable aim ring"):
		return
	_pointer(ready, true)
	_pointer(ready, false)
	var boarded := Vector2.INF
	var transfer_tick := -1
	var hang := false
	var climb := false
	var shelf := false
	for i in 512:
		_game._tick_once()
		var state := _game._state
		if not _check(state.block == "hooked", "practice aim dropped the cable"):
			return
		if not boarded.is_finite() and state.support == "beam" and state.waiting:
			boarded = state.foot
			transfer_tick = state.tick + (90 if _phone else 1)
		elif state.tick == transfer_tick:
			var transfer: Vector2 = _game._hud.geometry().lesson_marker
			if not _check(transfer.is_finite() and transfer.x > ready.x, "missing raised-bank aim ring"):
				return
			await _snap("cable-riding")
			_pointer(transfer, true)
			_pointer(transfer, false)
		elif not hang and state.motion == "ledge_hang":
			hang = boarded.is_finite() and state.foot.x > boarded.x + 20 \
				and state.ledge_palm == Vector2(180, 108)
			await _snap("cable-ledge")
		climb = climb or (hang and state.motion == "ledge_climb")
		shelf = shelf or (climb and state.grounded and state.support == "shelf" and state.foot.y == 108)
		if not _game._live():
			break
	_check(hang and climb and shelf and _game._screen == "lesson_done",
		"attached ride and automatic climb did not reach the raised exit")
	_check(_game._save.cleared.is_empty() and _game._save.lives == 3 and _game._practice_rescues == 3,
		"cable practice wrote progress or spent a rescue")


func _play() -> void:
	_press("START")
	for i in 28:
		_game._process(0.49)
		_kai_line(_game._subtitle)
		_speaker("kai")
		await _snap("start-%02d" % i)
	_check(_game._screen == "moving" and _game._bedroom._west.rotation.z > 1.0, "raised bridge")
	_complete("ready")
	_check(not _game._stage._robots and _game._state.id == "L01", "start the actual walk")
	var initial_size := _view.size
	if _phone:
		for css in [Vector2i(320, 568), Vector2i(390, 844), Vector2i(640, 360), Vector2i(960, 270)]:
			_fit(css, 3 if css.y > css.x else 1)
			_press("RESUME")
			_targets(["PAUSE"])
			_visor(true)
			_check(_game._hud.geometry().stage.size == Vector2(_view.size), "stage is not full bleed")
			_check(_game._hud._available(_game._hud.geometry().beam.get_center()), "beam behind UI")
		_fit(initial_size)
		_press("RESUME")
	_targets(["PAUSE"])
	_visor(true)
	_check(_game._hud.geometry().buttons.size() == 1, "only pause belongs over the game")
	_interrupt()
	await _lives()
	for index in (3 if _sample else Route.IDS.size()):
		var id := Route.IDS[index]
		if not _check(_game._screen == "ready" and _game._state.id == id, "not ready for " + id):
			return
		if _phone:
			_fit(Vector2i(320, 568), 3)
			_press("RESUME")
			_visor(true)
			_fit(initial_size)
			_press("RESUME")
		await _snap(id + "-ready")
		if index == 3 and not _frames.is_empty():
			var pixels := _game._world.get_texture().get_image().get_data()
			_game._save.set_setting("crt", false)
			await _snap("L04-raw")
			_check(_game._world.get_texture().get_image().get_data() == pixels, "CRT changed the source")
			_game._save.set_setting("crt", true)
		_expected += _game._layout.floors.size()
		_check(_game._layout.floors.size() == (16 if _phone else 8), "incomplete level " + id)
		await _replay(_game._director.inputs, false)
		if not _check(_game._save.cleared.size() == index + 1 and _game._save.lives == 3, id + " credit"):
			return
		_clears += 1
		if _sample and index == 2:
			_advance()
			_to_menu()
			return
		if index < 29:
			_check(_game._screen == "clear" and _game._subtitle == _game._layout.line, id + " missing story")
			if index in [5, 8, 9, 10, 23, 27]:
				var heels := index in [10, 23, 27]
				_game._process(0.4)
				_check(_game._stage._taps == (Vector3i(0, 3, 0) if heels else Vector3i(2, 0, 0)),
					"earphones: Kai must follow Milo's feet")
				_game._process(0.52)
				_check(_game._stage._taps == Vector3i(2, 3 if heels else 0, 2 if index == 9 else 0),
					"wrong source for a tap")
			if index in [0, 10, 18, 23, 27, 28]:
				await _snap(id + "-clear")
			if index == 0:
				_game._process(1.38)
				_check(_game._stage._entry > 0 and _game._stage._entry < 1, "Milo skipped the door")
				await _snap("L01-enter")
				_game._process(Brothers.HOLD["clear"] - 1.38 + Brothers.DOOR_TIME * 0.5)
				_check(_game._shutter.visible and is_equal_approx(_game._shutter._amount, 0.5),
					"door transition did not close smoothly")
				await _snap("L01-shutter")
			_advance()
			_check(_game._layout.id == Route.IDS[index + 1] and _game._state.tick == 0,
				"wrong room or live clock behind the door")
			if index == 0:
				_to_menu()
				_title()
				await _snap("menu-continue")
				_press("CONTINUE")
				_complete("ready")
	_advance("moving")
	_check(_game._screen == "moving" and _game._shot == "home", "only L30 earns homecoming")
	for i in 17:
		_game._process(0.5)
		if not _game._subtitle.is_empty():
			_speaker("kai")
		await _snap("home-%02d" % i)
	_complete("end")
	_speaker("milo")
	_check(_game._subtitle.begins_with("Milo: ") and _game._bedroom._milo.texture in [
		_game._bedroom._people.frame("milo", "dance", 0), _game._bedroom._people.frame("milo", "dance", 1)],
		"Milo spoke before the headset was off")
	await _snap("end")
	_advance("menu")
	_press("LEVELS")
	_complete("levels")
	_check(_game._page == 4, "last unlocked page")
	_press("ROOM_L29")
	_check(_game._state.id == "L29" and _game._save.cleared.size() == 30, "replay keeps clears")
	_press("PAUSE")
	_press("MENU")


func _endless() -> void:
	var campaign := _game._save.cleared
	var lives := _game._save.lives
	_press("ENDLESS")
	_complete("ready")
	if not _check(_game._endless and _game._score == 0 and _game._run_lives == 3, "endless entry"):
		return
	var original := _game._director.blueprint.duplicate(true)
	var first := _game._layout.duplicate(true)
	_retry()
	_check(_game._director.blueprint == original and _game._layout != first,
		"retry should change Milo's steps, not the site")
	for i in (2 if _sample else 31):
		if not _check(_game._screen == "ready" and _game._layout.id == Route.IDS[i % 30],
				"endless room %d" % (i+1)):
			return
		if i in [0, 1, 5, 10, 15, 22, 26, 29, 30]:
			await _snap("mix-%02d" % (i+1))
		await _replay(_game._director.inputs, false)
		if not _check(_game._screen == "clear" and _game._score == i + 1 and _game._save.best == i + 1,
				"unearned or missing endless point at %d" % (i+1)):
			return
		_mix_clears += 1
		_game._act("RETRY")
		_check(_game._screen == "clear", "score farming through a clear replay")
		if i in [0, 29, 30]:
			await _snap("mix-%02d-clear" % (i+1))
		await _choose_power(i + 1)
	var saved_best := _game._score
	var site := _game._director.blueprint.duplicate(true)
	var deck := _game._powers
	var shields := deck.shields
	if not _sample:
		for id: String in deck.eligible():
			_check(deck.rank(id) == 3, "run did not finish the " + id + " upgrade path")
	var cranes := _game._rescues()
	for i in cranes:
		_omit()
		_check(_game._screen == "rescue" and _game._lives() == 3 and deck.shields == shields
			and _game._rescues() == cranes - i - 1, "Endless did not use a finite crane charge first")
		_advance()
	for i in shields:
		_omit()
		_check(_game._lives() == 3 and _game._protected and deck.shields == shields - i - 1
			and _game._fall.accessibility_name == "Safe", "net did not take the fall")
		if i == 0:
			await _snap("net")
		_advance()
		_check(deck.shields == shields - i - 1, "checkpoint refreshed the net")
	for n in range(2, -1, -1):
		_omit()
		if not _check(_game._screen == "death" and _game._run_lives == n, "endless life %d" % n):
			return
		_game._process(1.35)
		if n == 0:
			_no_refund()
			await _snap("mix-over")
		_advance()
		if n > 0:
			_check(_game._director.blueprint == site and _game._score == saved_best and _game._powers == deck,
				"endless retry lost the run")
	_check(_game._score == 0 and _game._run_lives == 3 and _game._rescues() == 3 and _game._save.best == saved_best \
		and _game._powers != deck and _game._powers.summary().is_empty() and _game._powers.shields == 0,
		"new run or high score")
	_to_menu()
	_check(not _game._endless and _game._save.cleared == campaign and _game._save.lives == lives,
		"endless changed the story")


func _speaker(who: String) -> void:
	var ui := _game._hud.geometry()
	var actors := _game._bedroom.dialogue_anchors()
	var face: Vector2 = actors[who] * ui.viewport
	var other: Vector2 = actors["kai" if who == "milo" else "milo"] * ui.viewport
	_check(ui.bubble.has_area() and Rect2(Vector2.ZERO, ui.viewport).encloses(ui.bubble)
		and not ui.bubble.has_point(face) and not ui.bubble.has_point(other)
		and ui.bubble_tip.distance_to(face) < ui.bubble_tip.distance_to(other),
		"speech detached from " + who + " at " + str(_game._elapsed))


func _retry() -> void:
	var last: Array = _game._layout.floors[0].moves
	_press("PAUSE")
	_press("RETRY")
	_check(_game._layout.floors[0].moves != last, "pause retry repeated the opening dance")


func _to_menu() -> void:
	_press("PAUSE")
	_press("MENU")
	_game._process(0.3)


func _omit() -> void:
	_key(KEY_LEFT, true)
	_key(KEY_LEFT, false)
	_game._tick_once()
	_wait_for_fall()


func _advance(expected := "ready") -> void:
	var buttons: Dictionary = _game._hud.geometry().buttons
	_check(buttons.is_empty() or (_game._screen == "rescue" and buttons.keys() == ["PAUSE"]),
		"a result still requires a button")
	# Simulated gameplay steps do not run the background preparation clock.
	if _game._standby != null:
		_game._standby.advance(0)
	_game._process(5.0)
	_settle()
	_check(_game._screen == expected, "automatic transition expected " + expected + ", got " + _game._screen)


func _choose_power(cleared: int) -> void:
	if cleared > _game._powers.eligible().size() * Brothers.PowerDeck.MAX_RANK:
		_advance()
		return
	_advance("draft")
	if not _check(not _game._offers.is_empty(), "no powers after a clear"):
		return
	var cards := _game._offers.duplicate(true)
	_targets(Brothers.PICKS.slice(0, cards.size()))
	var tick: int = _game._state.tick
	_game._act("NEXT")
	_game._act("PICK_3")
	_game._process(6.0)
	_game._tick_once()
	_check(_game._state.tick == tick and _game._offers == cards and _game._screen == "draft",
		"draft advanced or rerolled by itself")
	if cleared in [1, 8, 15, 18]:
		await _snap("draft-%02d" % cleared)
	var slot := (cleared - 1) % cards.size()
	var card: Dictionary = cards[slot]
	if cleared == 1 and not _phone:
		_key(KEY_ENTER, true)
		_key(KEY_ENTER, false)
	else:
		_press(Brothers.PICKS[slot])
	_game._act("PICK_0")
	_check(_game._powers.rank(card.id) == card.rank and _game._offers.is_empty(),
		"power did not apply exactly once")
	_advance()
	_check(_game._powers.shields == _game._powers.rank("net") and _game._state.tick == 0,
		"next room did not start fresh")


func _clock() -> void:
	_open(false)
	_press("START")
	_press("SKIP")
	_game._process(0.3)
	_game.set_physics_process(true)
	for i in 14000:
		if not _game._live():
			break
		var state := _game._state
		if not state.riding:
			for row: Array in _game._director.inputs[state.floor_index]:
				if row[0] == state.local_tick:
					_gesture(row[1], state)
		await physics_frame
	_check(_game._screen == "clear" and _game._state.crossed, "native clock with mouse input")
	print("Native clock: %s at tick %d." % [_game._screen, _game._state.tick])
	await _close_view()


func _close_view() -> void:
	_game._audio.stop_all()
	if not _game._headless:
		# The last cue can still be in the mixer's queue after a scripted run.
		await create_timer(0.22).timeout
	_view.free()
	await process_frame


func _interrupt() -> void:
	var hook: Vector2 = _game._hud.geometry().hook
	_pointer(hook, true)
	_drag(hook + Vector2(50, 0))
	_game._tick_once()
	if _phone:
		_pointer(hook, false, 2)
		_check(_game._hud.geometry().grab, "a second touch released the beam")
	_pointer(hook, false, 0, true)
	_game._tick_once()
	_check(_game._state.block == "hooked" and not _game._hud.geometry().grab, "cancelled release")
	_pointer(hook, true)
	_game._on_web_interrupt([])
	_pointer(hook, false)
	_check(_game._screen == "paused", "focus interruption")
	var held := _game._state.duplicate(true)
	_game._tick_once()
	_check(held == _game._state, "pause changed the clock")
	_press("RESUME")
	_game._tick_once()
	_check(_game._state.block == "hooked", "stale release after resume")
	_key(KEY_R, true)
	_key(KEY_R, false)
	_settle()
	_key(KEY_RIGHT, true)
	_key(KEY_UP, true)
	for i in 16:
		_game._tick_once()
	_key(KEY_RIGHT, false)
	_key(KEY_UP, false)
	_check(_game._state.pivot.x > held.pivot.x and _game._state.cable < held.cable, "held steering keys")
	_retry()
	_check(_game._screen == "ready" and _game._save.lives == 3, "voluntary retry")
	var point := Vector2(_view.size) * Vector2(0.64, 0.74)
	_pointer(point, true)
	_pointer(point, false)
	_game._tick_once()
	_check(_game._state.block == "hooked" and _game._state.target.x > _game._state.pivot.x,
		"tap outside the beam aims only")
	_retry()


func _lives() -> void:
	for n in range(2, -1, -1):
		_omit()
		_check(_game._screen == "rescue" and _game._lives() == 3 and _game._rescues() == n \
			and _game._state.foot.y > _game._state.death_y and _game._surface.visible,
			"Normal must spend a crane before a life")
		_advance()
	for n in range(3, 0, -1):
		var hook: Vector2 = _game._hud.geometry().hook
		_pointer(hook, true)
		_pointer(hook, false)
		_game._tick_once()
		for i in 45:
			_game._tick_once()
		_check(_game._screen == "running" and _game._save.lives == n and _game._state.block == "seated",
			"an imperfect placement was judged before the walk")
		if n == 3:
			await _snap("misplaced")
		_wait_for_fall()
		_check(_game._screen == "death" and _game._state.foot.y > _game._state.death_y
			and _game._fall.visible and not _game._surface.visible and _game._save.lives == n - 1,
			"dedicated death scene after crossing the plane")
		for i in 6:
			_game._tick_once()
			_game._process(0.3)
			if n != 2:
				await _snap("death-%d-%d" % [n - 1, i])
		_check(_game._save.lives == n - 1 and _game._save.cleared.is_empty(), "duplicate fall")
		if n == 1:
			_no_refund()
		var moves: Array = _game._layout.floors[_game._state.floor_index].moves
		_advance()
		_check(_game._layout.floors[_game._state.floor_index].moves != moves, "fall replayed the failed dance")
		_check(_game._screen == "ready" and _game._save.lives == (3 if n == 1 else n - 1),
			"life balance on retry")
		_check(_game._rescues() == 0, "retry replenished a Story-session charge")


func _no_refund() -> void:
	_game._act("HERE")
	_check(_game._screen == "death" and _game._lives() == 0 and not _game._hud.geometry().buttons.has("HERE"),
		"a last-life fall offered a free checkpoint")


func _wait_for_fall() -> void:
	for i in 1350:
		if not _game._live():
			break
		_visor(false)
		_game._tick_once()


func _replay(inputs: Array, training: bool) -> void:
	var id := str(_game._layout.id)
	var riding := false
	var before := _depth_positions()
	var action_sent := false
	var endless := _game._endless
	var mark := ""
	for frame in 1600 * inputs.size():
		var state := _game._state
		if not _game._live():
			return
		_visor(frame == 0)
		if not state.riding:
			riding = false
			for row: Array in inputs[state.floor_index]:
				if state.local_tick == row[0]:
					_gesture(row[1], state)
					if not training and row[1] is String:
						if endless:
							_mix_releases += 1
						else:
							_drops += 1
						action_sent = true
		elif not riding:
			riding = true
			if not training and not endless:
				_rides += 1
				_check(_game._save.cleared.size() == _game._room_index, id + " premature lift credit")
		if not training and not endless and id == "L01" and state.riding \
				and state.floor_index == (1 if _phone else 0) and is_equal_approx(state.lift, 0.5):
			_rotate_lift(before)
		if not training and not endless and not _frames.is_empty():
			if (id == "L01" or id == "L04") and frame % 12 == 0:
				await _snap("%s-motion-%03d" % [id, frame / 12])
			if state.floor_index != 0 and state.local_tick == 0:
				await _snap("%s-floor-%d" % [id, state.floor_index + 1])
			if _phone and state.riding and id in ["L01", "L02"] and is_equal_approx(state.lift, 0.5):
				await _snap("%s-%s-%d" % [id, state.vehicle, state.floor_index])
			var landing: Dictionary = _game._layout.floors[state.floor_index]
			if id == "L25" and landing.has("hatch") and state.local_tick == landing.hatch + 13:
				await _snap("L25-hatch-%d" % (state.floor_index + 1))
			if id == "L30" and state.floor_index + 1 == state.floor_count and state.cue.remaining == 6 \
					and state.cue.action == "FINISH":
				await _snap("L30-door")
			if state.gate_call and mark.is_empty():
				mark = "gate"
				await _snap(id + "-gate")
			if state.launched and mark != "jump":
				mark = "jump"
				await _snap(id + "-jump")
		if endless and _game._score == 0 and not _frames.is_empty() and state.launched and mark.is_empty():
			mark = "jump"
			await _snap("mix-01-jump")
		if not training and not endless and id == "L01" and action_sent and not state.riding \
				and state.floor_index == 0 and state.foot.x >= 170:
			_depth_check(before)
			action_sent = false
		_game._tick_once()
	_check(false, id + " timeout")


func _visor(at_start: bool) -> void:
	var hud := _game._hud
	var screen := hud._visor.get_rect()
	var ratio := _game._pixel_ratio
	_checks += 1
	_check(hud._visor.visible and screen.has_area() and screen.position.x <= 25 * ratio \
		and screen.end.y >= _view.size.y - 25 * ratio, "feed not anchored bottom-left")
	var state := _game._state
	var stage := _game._stage
	var feet := hud._runner.position * hud._field_scale + Vector2(15, 32)
	_check(feet.is_equal_approx(Vector2(stage._camera + stage._foot)), "HUD and drawn shoes disagree")
	if at_start or state.local_tick == 0:
		var css := Vector2(_view.size) / ratio
		var old := clampf(roundf(css.x * (0.34 if css.y > css.x else 0.165)), 108, 170)
		_check(screen.size.x > old * ratio, "feed not larger than the previous HUD")
		if _phone and css.y >= css.x * 1.5 and state.floor_count > 1:
			var deck := stage._floor_origin(state.floor_index).y + Brothers.Stage.DECK
			var row_size := 2 if _game._layout.get("paired", false) else 1
			if state.floor_index < state.floor_count - row_size:
				var receiving: int = deck + _game._layout.pitch
				_check(receiving >= 32 and (receiving + 10.0) / hud._field_scale.y < screen.position.y,
					"receiving deck outside play or hidden by visor")
			else:
				var previous: int = deck - _game._layout.pitch
				_check(previous >= 0 and previous - 128 < _game._world.size.y,
					"last ride looks past the end of the tower")
	_check(not screen.intersects(hud._runner) and (not hud._clearance.has_area() or
		not screen.intersects(hud._clearance)), "feed hides walker, hook or beam")
	_check(not screen.intersects(hud._buttons.PAUSE.get_rect()), "feed overlaps Pause")


func _gesture(command: Variant, state: Dictionary) -> void:
	if command is Vector2:
		if state.local_tick == 0:
			_origin = _game._hud.geometry().beam.get_center()
			_initial = Vector2(state.pivot.x, state.cable)
			_pointer(_origin, true)
			_check(_game._hud.geometry().grab, "beam not grabbable in " + str(_game._layout.id))
		_finger = _origin + (command - _initial) * Vector2(_view.size) / Vector2(_game._world.size)
		_drag(_finger)
	else:
		_check(command == "RELEASE", "unexpected gesture")
		_pointer(_finger, false)
		_check(_game._queued.has("RELEASE"), "no release in " + str(_game._layout.id))


func _depth_positions() -> Array[Vector2]:
	var offsets: Array[Vector2] = []
	for i in 5:
		offsets.append(_game._stage._depth._planes[i].position)
	return offsets


func _depth_check(start: Array[Vector2]) -> void:
	var now := _depth_positions()
	var x := 0.0
	for i in now.size():
		var dx := start[i].x - now[i].x
		_check(dx > x, "distance order of moving background layers")
		x = dx
	var hook := _game._stage.hook_on_field()
	_game._save.set_setting("motion", "reduced")
	for layer in _depth_positions():
		_check(layer == Vector2.ZERO, "reduced motion moved a decorative plane")
	_check(_game._stage.hook_on_field() == hook, "parallax changed physical aim")
	_game._save.set_setting("motion", "full")
	_check(_depth_positions() == now, "unfreezing scenery lost the camera")


func _rotate_lift(before: Array[Vector2]) -> void:
	var state := _game._state.duplicate(true)
	var old_size := _view.size
	var current := _depth_positions()
	if _phone:
		_check(state.floor_index == 1 and state.vehicle == "ladder" and state.travel_y == _game._layout.pitch * 0.5,
			"the first climb should follow the second beam")
		_check(current[4].y - before[4].y > current[1].y - before[1].y and current[1].y != before[1].y,
			"vertical differential motion")
	else:
		_check(state.travel_x == 160 and state.travel_y == 0, "bay transfer midpoint")
	_fit(Vector2i(844, 390))
	_check(_game._screen == "paused" and _game._portrait == _phone and _game._state == state, "rotation switched course")
	_fit(old_size)
	_press("RESUME")
	_check(_game._state == state and _game._screen == "running", "lost lift on resize")


func _fit(css: Vector2i, ratio := 1) -> void:
	_game._pixel_ratio = ratio
	_view.size = css * ratio
	_game._fit()


func _complete(expected: String) -> void:
	_game._process(15)
	_settle()
	_game._process(0.3)
	_check(_game._screen == expected, "expected " + expected)


func _targets(actions: Array) -> void:
	var bounds := Rect2(Vector2.ZERO, Vector2(_view.size))
	var seen: Array[Rect2] = []
	for action in actions:
		var rect: Rect2 = _game._hud.geometry().buttons.get(action, Rect2())
		_check(bounds.grow(0.01).encloses(rect) and minf(rect.size.x, rect.size.y) >= 47.99 * _game._pixel_ratio,
			"control " + action + " outside viewport or too small")
		for other in seen:
			_check(not rect.grow(7.99 * _game._pixel_ratio).intersects(other), "control separation")
		seen.append(rect)


func _press(action: String) -> void:
	var rect: Rect2 = _game._hud.geometry().buttons.get(action, Rect2())
	if _check(rect.has_area(), "missing button " + action):
		_pointer(rect.get_center(), true)
		_pointer(rect.get_center(), false)
		_settle()


func _settle() -> void:
	for roll in 3:
		if _game._screen != "tuning":
			break
		_game._rehearse(0)
	if _game._screen in ["tuning", "unavailable"]:
		_check(false, "admission failure: " + _game._director.last_rejection)
	if _game._screen == "ready" and (_game._fade > 0.0 or _game._reveal > 0.0):
		_game._process(0.5)


func _key(code: Key, down: bool, device := 0) -> void:
	var event := InputEventKey.new()
	event.device = device
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	_view.push_input(event, true)


func _pointer(point: Vector2, down: bool, index := 0, cancelled := false, device := 0) -> void:
	if _phone:
		var touch := InputEventScreenTouch.new()
		touch.device = device
		touch.position = point
		touch.index = index
		touch.pressed = down
		touch.canceled = cancelled
		_view.push_input(touch, true)
	else:
		var mouse := InputEventMouseButton.new()
		mouse.device = device
		mouse.position = point
		mouse.global_position = point
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = down
		mouse.canceled = cancelled
		_view.push_input(mouse, true)


func _drag(point: Vector2) -> void:
	if _phone:
		var swipe := InputEventScreenDrag.new()
		swipe.position = point
		_view.push_input(swipe, true)
	else:
		var motion := InputEventMouseMotion.new()
		motion.position = point
		motion.global_position = point
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		_view.push_input(motion, true)


func _snap(label: String) -> void:
	if _frames.is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var name := ("phone-" if _phone else "wide-") + label + ".png"
	var image := _view.get_texture().get_image()
	_check(image.get_size() == _view.size and image.save_png(_frames.path_join(name)) == OK, name)


func _saves(isolation: String) -> void:
	var home := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	var prefix := isolation.simplify_path().replace("\\", "/").trim_suffix("/") + "/"
	var old_path := "user://%s-landscape.json" % Previous.NAMESPACE
	if not _check(isolation.is_absolute_path() and home.begins_with(prefix)
			and not FileAccess.file_exists(old_path) and "--transient" not in OS.get_cmdline_user_args(),
			"new isolated profile required"):
		return
	for edition in ["landscape", "portrait"]:
		for suffix in [".json", ".json.bak"]:
			if not _check(not FileAccess.file_exists("user://" + Family.FAMILY + "-" + edition + suffix),
					"existing family profile"):
				return
	var legacy := Previous.new()
	root.add_child(legacy)
	legacy.start(Route.IDS, false)
	legacy.record_clear("L01")
	legacy.free()
	var bytes := FileAccess.get_file_as_bytes(old_path)
	if not _check(not bytes.is_empty(), "legacy save not written"):
		return
	var store := _load_family(false)
	_check(store.cleared.is_empty() and not store.record_clear("L30"), "legacy or unearned unlock")
	store.record_clear("L01")
	store.lose_life()
	store.set_setting("motion", "reduced")
	store.set_difficulty(Brothers.Difficulty.HARD)
	store.free()
	store = _load_family(true)
	_check(store.lives == 3 and store.cleared.is_empty() and store.settings.motion == "system" \
		and store.difficulty == Brothers.Difficulty.NORMAL, "phone isolation")
	store.set_difficulty(Brothers.Difficulty.EASY)
	for n in 3:
		store.lose_life()
	store.free()
	store = _load_family(false)
	_check(store.lives == 2 and store.cleared == ["L01"] and store.settings.motion == "reduced" \
		and store.difficulty == Brothers.Difficulty.HARD,
		"landscape settings and lives")
	_check(store.best == 0, "old save should have no best")
	store.record_mix(17)
	store.record_mix(9)
	store.free()
	store = _load_family(false)
	_check(store.best == 17 and store.lives == 2 and store.cleared == ["L01"],
		"record reload must keep story lives and levels")
	_check(store.duets.is_empty() and store.best_duets == 0 and store.mix == Vector2i(100, 100),
		"pre-duet profile must not need a migration")
	store.finish_room("L01", 2)
	store.finish_room("L01", 1)
	store.record_mix(5, 7)
	store.adjust(0)
	store.adjust(1)
	store.adjust(1)
	store.free()
	store = _load_family(false)
	_check(store.best == 17 and store.best_duets == 7 and store.duets == {"L01": 2}
		and store.mix == Vector2i(50, 0) and store.lives == 2, "song records or levels did not survive reload")
	for invalid in [store._payload(["L01"], store.settings, 2, 1, {"L01": 9}),
			store._payload(["L01"], store.settings, 2, 1, {"L02": 1}),
			store._payload(["L01"], store.settings, 2, 1, {}, 9),
			store._payload([], store.settings, 2, 1, {}, 0, Family.LOUD, "Impossible"),
			store._payload([], store.settings, 2, 1, {}, 0, Vector2i(57, 50))]:
		_check(store._decode(invalid).is_empty(), "impossible music record accepted")
	_check(store._decode(bytes.get_string_from_utf8()).is_empty()
		and store._decode(store._payload([], store.settings, 4)).is_empty(), "foreign or impossible payload")
	store.free()
	store = _load_family(true)
	_check(store.lives == 0 and store.cleared.is_empty() and store.best == 0 and store.duets.is_empty()
		and store.best_duets == 0 and store.mix == Vector2i(100, 100) \
		and store.difficulty == Brothers.Difficulty.EASY, "last life reload and song isolation")
	var old := store._payload(["L01"], store.settings, 2, 1, {"L01": 3}, 3)
	_check(store._decode(old).get("duets", {}) == {"L01": 3}, "pre-pair record lost or inflated")
	store.record_mix(1, 16)
	store.record_mix(1, 17)
	store.restart_run()
	store.free()
	for phone in [false, true]:
		store = _load_family(phone)
		if phone:
			_check(store.best_duets == 16, "a full eight-row mix failed to reload or over-counted")
		var complete := {}
		for i in Route.IDS.size():
			var count := store.crossings(i)
			complete[Route.IDS[i]] = count
			store.finish_room(Route.IDS[i], count)
		store.record_mix(9999999, 39999996)
		store.free()
		store = _load_family(phone)
		_check(store.cleared == Route.IDS and store.duets == complete and store.best_duets == 39999996 \
			and store._native_primary.to_utf8_buffer().size() <= Family.MAX_SAVE_BYTES,
			"full duet map refused on reload")
		store.free()
	_check(bytes == FileAccess.get_file_as_bytes(old_path), "previous save changed")


func _load_family(phone: bool) -> Family:
	var store := Family.new()
	root.add_child(store)
	store.start(Route.IDS, phone)
	return store


func _check(condition: bool, detail: String) -> bool:
	if not condition:
		_failures += 1
		if _failures < 20:
			printerr("%s / %s: %s" % [_view.size if is_instance_valid(_view) else Vector2i.ZERO,
				_game._screen if is_instance_valid(_game) else "save", detail])
	return condition
