extends "verify_brothers.gd"

var _notes := 0
var _bars := 0
var _restored := 0
var _saved_frames := 0


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--transient" not in args:
		printerr("Use --transient for the duet input replay.")
		quit(2)
		return
	for arg in args:
		if arg.begins_with("--frames="):
			_frames = arg.trim_prefix("--frames=")
			if DisplayServer.get_name() == "headless" or not _frames.is_absolute_path() \
					or DirAccess.dir_exists_absolute(_frames) or DirAccess.make_dir_recursive_absolute(_frames) != OK:
				printerr("A new absolute folder and a graphical renderer are required.")
				quit(2)
				return
	_sample = "--sample" in args
	_windows()
	for phone in [false, true]:
		_open(phone)
		_press("START")
		_press("SKIP")
		await _controls()
		for endless in [false, true]:
			if endless:
				_press("ENDLESS")
				_complete("ready")
			for i in (2 if _sample else (31 if endless else 30)):
				if not _check(_game._screen == "ready", "no ready hook"):
					break
				var floors: int = _game._layout.floors.size()
				var score_before := _game._run_duets
				if i == 0:
					await _checkpoint()
				if endless and i == 18:
					# The real run has earned every rank. Use up the nets,
					# then let the next set of safe phrases repair a life.
					_check(_game._state.scout.size() == 3, "missing three cues from Scout")
					var lives := _game._lives()
					for miss in _game._rescues() + _game._powers.shields + 1:
						_omit()
						_advance()
					_check(_game._lives() == lives - 1 and _game._powers.shields == 0,
						"net charges did not survive a checkpoint")
				if i == 1:
					_press("PAUSE")
					_press("SETTINGS")
					_press("PACE")
					_press("MOTION")
					_press("SOUND")
					_press("BACK")
					_press("RESUME")
					_check(_game._pace == 75 and _game._save.settings.muted and not _game._audio._output
						and _game._reduced_motion(), "muted slow visual reply")
				await _perform(i)
				if endless and i == 18:
					_check(_game._lives() == Brothers.RescueProgress.FULL, "Patch Kit failed to heal on safe duets")
				if i == 1:
					_game._save.set_setting("pace", 100)
					_game._save.set_setting("motion", "system")
					_game._save.set_setting("muted", false)
				if _failures:
					break
				_check(_game._duet.bars == floors, "the score must count only safe crossings")
				_bars += floors
				if endless:
					_mix_clears += 1
					_check(_game._score == i + 1 and _game._run_duets == score_before + floors
						and _game._save.best_duets == _game._run_duets, "one mix once")
				else:
					_clears += 1
					_check(_game._save.duets.get(Route.IDS[i], 0) == floors, "story duet not recorded")
				if i == 0:
					await _snap("duet-" + ("mix" if endless else "story"))
				if endless:
					await _choose_power(i + 1)
				elif i == 29:
					_advance("moving")
					_complete("end")
					await _snap("duet-home")
					_advance("menu")
				else:
					_advance()
			if _failures:
				break
			if _game._screen == "ready":
				_to_menu()
			if not endless:
				_press("LEVELS")
				_complete("levels")
				var id := "ROOM_L02" if _sample else "ROOM_L30"
				_check("duets" in _game._hud._buttons[id].accessibility_name, "map did not keep the duet")
				await _snap("duet-map")
				_press("BACK")
				_complete("menu")
		await _close_view()
		if _failures:
			break
	print("Duets: %d story, %d mixes, %d bars, %d notes, %d rerolled checkpoints, %d ticks saved by holding. %d failures."
		% [_clears, _mix_clears, _bars, _notes, _restored, _saved_frames, _failures])
	quit(int(_failures > 0))


func _windows() -> void:
	var end := 100 + Brothers.Director.MIN_REPLY_TICKS
	for beat in [24, 26, 28, 30, 32]:
		for offset in beat:
			var shortest := Brothers.Duet.new({"beat": beat, "rhythm": [2], "notes": [60]})
			var clock := {"tick": 101 + offset, "local_tick": 101, "floor_index": 0}
			shortest.advance(clock, [{"kind": "dispatch", "mode": "release"}], end)
			_check(not shortest.targets.is_empty() and shortest.targets[0] >= clock.tick + shortest.LEAD \
				and shortest.targets.back() + shortest.WINDOW < offset + end, "reply overran the shortest walk")
			for target in shortest.targets:
				shortest.tap(target)
			_check(shortest.complete() and shortest.bars == 0, "a tune alone credited the crossing")
			clock.tick = offset + end
			shortest.advance(clock, [{"kind": "lift"}, {"kind": "lift"}], end)
			_check(shortest.bars == 1 and shortest.snapshot(clock.tick, false).result == "safe",
				"lift should credit and confirm exactly once")
	var line := Brothers.Duet.new({"beat": 30, "rhythm": [2, 3], "notes": [60, 62, 67]})
	var state := {"tick": 1, "local_tick": 1, "floor_index": 0}
	line.advance(state, [{"kind": "dispatch", "mode": "release"}], 149)
	var first := line.targets[0]
	_check(line.tap(2).is_empty() and not line.played, "choosing to hurry should not be marked wrong")
	_check(line.tap(first - 18).is_empty(), "early tap earned a note")
	_check(not line.tap(first).is_empty() and line.tap(first).is_empty(), "one press per note")
	_check(not line.tap(line.targets[1] + line.WINDOW).is_empty(), "inclusive late edge")
	state.tick = line.targets.back() + line.WINDOW + 1
	line.advance(state, [], 149)
	_check(line.tap(state.tick).is_empty() and line.bars == 0 and not line.complete(), "missed note was banked")
	line.reset_floor(1)
	line.advance(state, [{"kind": "dispatch", "mode": "tray"}], 220)
	_check(line.targets.is_empty(), "automatic bridge must not consume the player's touch")
	line.advance(state, [{"kind": "dispatch", "mode": "release"}], 220)
	state.tick = line.targets[0] + line.WINDOW + 1
	line.advance(state, [], 220)
	_check(line.snapshot(state.tick, false).result.is_empty(), "watching should not flash missed notes")
	line.reset_floor(1)
	line.advance(state, [{"kind": "dispatch", "mode": "release"}], state.local_tick + 30)
	_check(line.targets.is_empty() and not line.complete(), "a late release made an unplayable note")


func _controls() -> void:
	_press("PAUSE")
	_press("SETTINGS")
	var normal := _view.size
	for viewport in [Vector2i(320, 568), Vector2i(960, 270)]:
		_fit(viewport, 3 if viewport.y > viewport.x else 1)
		_targets(["PACE", "CRT", "MOTION", "MUSIC", "EFFECTS", "SOUND", "BACK"])
	_fit(normal)
	_press("MUSIC")
	_press("EFFECTS")
	_press("EFFECTS")
	_check(_game._save.mix == Vector2i(50, 0), "independent sound levels")
	await _snap("duet-settings")
	_press("BACK")
	await _snap("duet-pause")
	_press("RESUME")
	var hud := _game._hud
	var x := 210 if _game._state.pivot.x < 155 else 94
	var target := Vector2(x, 27)
	var pos := (target + hud._field_offset + Vector2(0, hud._beam_origin_y)) / hud._field_scale
	var pad: Vector2 = hud.geometry().visor.get_center()
	_pointer(pad, true)
	_pointer(pad, false)
	_check(_game._queued.is_empty(), "the visor aimed a hooked beam")
	_pointer(pos, true)
	_pointer(pos, false)
	_game._tick_once()
	_check(_game._state.target.is_equal_approx(target) and _game._state.block == "hooked",
		"tap aim must address both motors without a release")
	_retry()
	var ticks := 0
	var interrupted := false
	var sped := false
	var position := Vector2(_view.size) * Vector2(0.68, 0.58)
	while _game._live() and ticks < 2500:
		var state := _game._state
		if state.floor_index > 0:
			_check(state.local_tick == 0 and not hud.conducting(), "hold escaped into a fresh station")
			_pointer(position, false)
			_check(_game._queued.is_empty() and state.block == "hooked", "late lift detached a new beam")
			_saved_frames += state.tick - ticks
			break
		if state.block == "hooked":
			_drive(state)
		elif not hud.conducting():
			_pointer(position, true)
			_pointer(position, false, 0, false, 3)
			_check(hud.conducting(), "a different device released the hold")
			if _phone:
				_pointer(position, false, 2)
				_check(hud.conducting(), "unrelated finger cancelled the note")
			if not interrupted:
				_pointer(position, false, 0, true)
				_check(not hud.conducting(), "cancelled touch continued to hurry")
				_key(KEY_SPACE, true)
				_key(KEY_SPACE, false, 3)
				_check(hud.conducting(), "foreign keyboard released the hold")
				_key(KEY_SPACE, false)
				_check(not hud.conducting(), "Space did not release")
				_pointer(position, true)
		if _game._hurry():
			sped = true
			if not interrupted:
				interrupted = true
				_game._on_web_interrupt([])
				_pointer(position, false)
				_press("RESUME")
				_check(not hud.conducting() and not _game._hurry(), "held input survived interruption")
				continue
		_game._tick_once()
		ticks += 1
	_check(sped and interrupted and _game._state.floor_index == 1 and _game._state.tick > ticks,
		"holding did not shorten the unsteerable part")
	_retry()


func _drive(state: Dictionary) -> void:
	if not state.riding:
		for row: Array in _game._director.inputs[state.floor_index]:
			if row[0] == state.local_tick:
				_gesture(row[1], state)


func _answer(state: Dictionary) -> void:
	var live: Dictionary = state.duet
	if live.is_empty() or live.upcoming.is_empty() or live.upcoming[0] != 0:
		return
	var count: int = live.hit
	if _phone or _notes % 2:
		var pad: Vector2 = _game._hud.geometry().visor.get_center()
		_pointer(pad, true)
		_pointer(pad, false)
	else:
		_key(KEY_SPACE, true)
		_key(KEY_SPACE, false)
	_check(_game._state.duet.hit == count + 1 and _game._queued.is_empty(), "beat changed the motor or did not sound")
	_notes += 1


func _checkpoint() -> void:
	var room := _game._layout.duplicate(true)
	var lives := _game._lives()
	var rescues := _game._rescues()
	var points := _game._score
	var arrival := {}
	for frame in 3600:
		var s := _game._state
		if not _game._live():
			break
		if s.floor_index == 0:
			_drive(s)
			_answer(s)
			if _phone and not _game._endless and s.riding and is_equal_approx(s.lift, 0.5):
				_check(s.vehicle == "belt" and s.travel_y == 0, "left the row after one beam")
				await _snap("L01-belt")
		elif arrival.is_empty():
			arrival = s.duplicate(true)
		_game._tick_once()
	if not _check(_game._screen == "rescue" and _game._duet.bars == 1 and not arrival.is_empty(),
			"omitting the second rescue should fall after one completed duet"):
		return
	_game._process(1.1)
	if not _game._endless:
		await _snap("duet-fall")
	_advance()
	for i in 10:
		_game._tick_once()
	var fresh := _game._state
	_check(_game._screen == "ready" and fresh.local_tick == 0 and fresh.floor_index == 1
		and fresh.tick == arrival.tick and fresh.foot == arrival.foot and fresh.departed == arrival.departed
		and fresh.hook == arrival.hook and fresh.block == "hooked"
		and _game._layout.floors[0] == room.floors[0] and _game._layout.floors[1].gap == room.floors[1].gap
		and _game._layout.floors[1].moves != room.floors[1].moves,
		"checkpoint must retain the first bridge and change the second dance")
	_check(_game._duet.bars == 1 and _game._lives() == lives and _game._rescues() == rescues - 1 \
		and _game._score == points, "crane checkpoint changed life or score")
	_restored += 1


func _perform(index: int) -> void:
	var capture := not _frames.is_empty() and (not _game._endless or index in [0, 1, 5, 11, 18, 26, 29, 30])
	var label := "mix-%02d" % (index + 1) if _game._endless else str(_game._layout.id)
	var shown := false
	var answered := false
	var banked := false
	var last_tick := -1
	var vehicles := {}
	var breath := false
	var saw_pad := false
	for frame in 2000 * _game._layout.floors.size():
		if not _game._live():
			break
		var s := _game._state
		_visor(frame == 0)
		if _game._endless and index == 18:
			if not breath and s.floor_index == 1 and s.local_tick == 0:
				var held: int = s.tick
				_check(_game._grace == 180, "wrong Breather duration")
				for i in 30:
					_game._tick_once()
				_check(_game._state.tick == held and _game._grace == 150, "Breather spent a physical tick")
				breath = true
			if not s.duet.is_empty() and s.duet.window == 12:
				saw_pad = true
		if s.tick != last_tick:
			_drive(s)
			last_tick = s.tick
		if capture and _phone and not _game._endless and index < 2 and s.riding \
				and not vehicles.has(s.vehicle) and is_equal_approx(s.lift, 0.5):
			vehicles[s.vehicle] = true
			if s.vehicle != "belt":
				await _snap(label + "-" + s.vehicle)
		if capture and not s.duet.is_empty():
			if not banked and index == 0 and s.duet.result == "safe":
				await _snap(label + "-safe")
				banked = true
			if not shown and not s.duet.upcoming.is_empty() and s.duet.upcoming[0] == 18:
				await _snap(label + "-phrase")
				shown = true
			elif not answered and index == 0 and s.duet.hit and s.duet.flash == 10:
				await _snap(label + "-hit")
				answered = true
		_answer(s)
		_game._tick_once()
	if _game._endless and index == 18:
		_check(breath and saw_pad, "missing Breather or Beat Pad")
	_check(_game._screen == "clear" and _game._state.tick == _game._director.summary.ticks,
		"playing the tune changed a physical crossing")
