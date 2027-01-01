extends "res://app/PlaySession.gd"

const Route = preload("res://campaign/Route.gd")
const Director = preload("res://campaign/Director.gd")
const PowerDeck = preload("res://campaign/PowerDeck.gd")
const Difficulty = preload("res://campaign/Difficulty.gd")
const Practice = preload("res://campaign/Practice.gd")
const RescueProgress = preload("res://campaign/RescueProgress.gd")
const PlayablesProgress = preload("res://campaign/PlayablesProgress.gd")
const Attempt = preload("res://simulation/Attempt.gd")
const Duet = preload("res://simulation/Duet.gd")
const Songbook = preload("res://audio/Songbook.gd")
const Stage = preload("res://world/Stage.gd")
const Bedroom = preload("res://cinema/Bedroom.gd")
const Fall = preload("res://ui/FallScene.gd")
const Doorway = preload("res://ui/Doorway.gd")
const HUD = preload("res://ui/RescueHUD.gd")
const Sound = preload("res://audio/BrothersAudio.gd")
const Glass = preload("res://shared/CrtScreen.gdshader")
const HarborGlass = preload("res://ui/HarborScreen.gdshader")
const PAGES_THEATRE_PIXELS := 160_000.0

const DRIVE := ["LEFT", "RIGHT", "UP", "DOWN", "STOP_X", "STOP_Y", "RELEASE"]
const HOLD_TICKS := 16
const HURRY_STEPS := 3
const DOOR_TIME := 0.42
const RESCUE_TIME := 1.65
const STILL_RESCUE_TIME := 0.65
const HOLD := {"clear": 2.25, "lesson_done": 4.0, "lesson_fall": 2.0, "death": 2.15, "end": 2.8}
const PICKS := ["PICK_0", "PICK_1", "PICK_2"]
const DURATIONS := {"start": 14.0, "home": 9.0, "tutorial": 1.45, "levels": 1.0,
	"settings": 0.9, "exit": 3.6}
const OPENING := [
	[0.0, "Kai: He needs a bigger rug."],
	[2.3, "Kai: Milo! That's the door!"],
	[4.3, "Kai: His earphones! He can't hear me."],
	[6.7, "Kai: The gate locked behind him!"],
	[8.9, "Kai: I can see his steps. I can't pause them."],
	[11.4, "Kai: Foreman's stopped traffic. I've got the crane."],
]
const HOMECOMING := [
	[2.16, "Kai: Got you."],
	[4.3, "Kai: Back on the rug."],
	[6.4, "Kai: You only used half of it."],
]
const REUNION := "Milo: I saved you a spot."

var _save := RescueProgress.new()
var _other_save: RescueProgress
var _pages: JavaScriptObject
var _playables: JavaScriptObject
var _pages_screen := ""
var _playables_controls := ""
var _hud := HUD.new()
var _stage := Stage.new()
var _bedroom := Bedroom.new()
var _fall := Fall.new()
var _shutter := Doorway.new()
var _reveal := 0.0
var _view_pending := false
var _audio := Sound.new()
var _world := SubViewport.new()
var _theatre := SubViewport.new()
var _surface := TextureRect.new()
var _glass := ShaderMaterial.new()
var _shade := ColorRect.new()

var _attempt: Attempt
var _director: Director
var _previous: Director
var _standby: Director
var _upcoming: Director
var _standby_key := ""
var _rng := RandomNumberGenerator.new()
var _endless := false
var _mix_seed := 0
var _score := 0
var _run_lives := RescueProgress.FULL
var _practice_lives := RescueProgress.FULL
var _story_rescues := Difficulty.CRANE_USES
var _practice_rescues := Difficulty.CRANE_USES
var _run_rescues := Difficulty.CRANE_USES
var _powers: PowerDeck
var _offers: Array = []
var _protected := false
var _healing_credit := {}
var _grace := 0
var _run_duets := 0
var _duet: Duet
var _song := {}
var _hurry_at := -1
var _retrying := false
var _checkpoint := false
var _rerolls := 0
var _attempt_id := 0
var _layout: Dictionary = {}
var _state: Dictionary = {}
var _queued: Array = []
var _quarter := 0
var _room_index := 0
var _page := 0
var _lesson := -1
var _touch := false
var _shot := "idle"
var _destination := ""
var _returning := false
var _elapsed := 0.0
var _seconds := 0.0
var _fade := 0.0
var _subtitle := ""


func _ready() -> void:
	_select_layout()
	if _yt_endless:
		_save.free()
		_save = PlayablesProgress.new()
		if OS.has_feature("web"):
			_playables = JavaScriptBridge.get_interface("PlayablesEndless")
	elif OS.has_feature("web") and OS.has_feature("github_pages"):
		_pages = JavaScriptBridge.get_interface("BlindfoldPages")
		if _pages != null:
			_portrait = _pages.phone
	_rng.randomize()
	if get_viewport() == get_window():
		get_window().title = "Blindfold Platformer | Watch My Feet"
	_menu_screen = "menu"
	_touch = _portrait or DisplayServer.is_touchscreen_available()
	_hud.host_lifecycle = _yt_endless
	_progress = _save
	_progress.process_mode = PROCESS_MODE_ALWAYS
	_world.disable_3d = true
	_theatre.own_world_3d = true
	if _pages != null or _yt_endless:
		_stage.cache_scenery()
	for viewport in [_world, _theatre]:
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(viewport)
	_world.add_child(_stage)
	_theatre.add_child(_bedroom)
	_surface.mouse_filter = MOUSE_FILTER_IGNORE
	_surface.texture_filter = TEXTURE_FILTER_NEAREST
	_surface.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_glass.shader = HarborGlass if _pages != null or _yt_endless else Glass
	if _glass.shader == Glass:
		_glass.set_shader_parameter("geometry", Vector4.ZERO)
		_glass.set_shader_parameter("guard_pixels", Vector2.ZERO)
		_glass.set_shader_parameter("strength", 0.28)
	_shade.mouse_filter = MOUSE_FILTER_IGNORE
	_shade.color = Color("#18172c")
	_shade.hide()
	for node in [_surface, _fall, _shade, _hud, _shutter, _audio, _progress]:
		add_child(node)
	_hud.invoked.connect(_act)
	_hud.aimed.connect(_aim)
	_hud.dragged.connect(func(point: Vector2) -> void: _aim(point, true))
	_progress.changed.connect(_on_progress)
	get_viewport().size_changed.connect(_fit)
	_bind_browser()
	_fit()
	_progress.start(Route.IDS, _portrait)


func _switch_layout() -> void:
	if _screen != "menu" or _pages == null or _save.hosted:
		return
	_hud.cancel()
	# Keep an outstanding IndexedDB write attached to its original edition.
	if _other_save == null:
		_other_save = RescueProgress.new()
		_other_save.process_mode = PROCESS_MODE_ALWAYS
		add_child(_other_save)
	_progress.changed.disconnect(_on_progress)
	var previous := _save
	_save = _other_save
	_other_save = previous
	_progress = _save
	_progress.changed.connect(_on_progress)
	_screen = "loading"
	_portrait = not _portrait
	_touch = _portrait or DisplayServer.is_touchscreen_available()
	_pages.setMode(_portrait)
	_fit()
	if _save.loaded:
		_on_progress()
	else:
		_save.start(Route.IDS, _portrait)


func _fit() -> void:
	var resized := _measure()
	if _yt_endless and resized:
		_release_owned_input()
	_stage_rect = _hud.fit(_window_size, _pixel_ratio, _portrait)
	_surface.size = _window_size
	_shade.size = _window_size
	_shutter.size = _window_size
	_glass.set_shader_parameter("pixel_density", _pixel_ratio)
	if not _stage_rect.has_area():
		if not _yt_endless:
			_pause("Hidden")
		return
	_world.size = Stage.field_size(_window_size, _portrait, _layout.get("pitch", 0))
	var scale_factor := minf(1.0, 1152.0 / maxf(_window_size.x, _window_size.y))
	if _pages != null or _yt_endless:
		scale_factor = minf(scale_factor, sqrt(PAGES_THEATRE_PIXELS / (_window_size.x * _window_size.y)))
	_theatre.size = Vector2i((_window_size * scale_factor).round()).max(Vector2i(2, 2))
	if resized and not _yt_endless:
		_pause("Resized")
	if not _host_frozen:
		_refresh()


func _live() -> bool:
	return _screen in ["ready", "running"]


func _controllable() -> bool:
	return _live() and not _host_frozen and _stage_rect.has_area() and not _state.riding \
		and _state.block == "hooked" and not _queued.has("RELEASE")


func _hands_free() -> bool:
	return _screen == "running" and (_state.riding or _state.block != "hooked")


func _hurry() -> bool:
	return _hands_free() and _hurry_at >= 0 and _state.tick >= _hurry_at \
		and _hud.conducting() and (not _state.riding or _state.lift < 0.8)


func _respond() -> void:
	if not _hands_free():
		return
	_hurry_at = _state.tick + HOLD_TICKS
	var note := _duet.tap(_state.tick)
	if not note.is_empty():
		_audio.play_note(note.pitch, note.precise, note.ending)
	_state.duet = _duet.snapshot(_state.tick, false)
	_refresh()


func _pause(_reason: String) -> void:
	_hud.cancel()
	if not _live() and _screen != "rescue":
		return
	_queued.clear()
	_hurry_at = -1
	_state.duet = _duet.snapshot(_state.tick, false)
	_attempt.cancel_drive()
	_paused_screen = _screen
	_screen = "paused"
	_audio.observe([], "ready")
	_refresh()


func _release_owned_input() -> void:
	if _attempt != null and _hud.steering():
		_attempt.cancel_drive()
	_hud.cancel()
	_queued.clear()
	_hurry_at = -1


func _suspend_host() -> void:
	if not _yt_endless:
		super._suspend_host()
		return
	_release_owned_input()
	_audio.set_output(false)


func _resume() -> void:
	if _screen != "paused" or _host_frozen or not _stage_rect.has_area():
		return
	if not (_yt_endless or _progress.hosted) and _document != null \
			and (bool(_document.hidden) or not bool(_document.hasFocus())):
		return
	_screen = _paused_screen
	_paused_screen = ""
	_pace = _progress.settings.pace
	_last_update_ms = Time.get_ticks_msec()
	_audio.transport(_state.tick, _pace, false)
	_refresh()
	_audio.observe([], _screen)


func _aim(target: Vector2, drag := false) -> void:
	if not _controllable() or not target.is_finite():
		return
	var command: Variant = {"drag": target} if drag else target
	if not _queued.is_empty() and (_queued.back() is Vector2 or _queued.back() is Dictionary):
		_queued[-1] = command
	else:
		_queued.append(command)


func _act(action: String) -> void:
	if _host_frozen or _screen == "loading" or not _stage_rect.has_area():
		return
	if _yt_endless and (action in ["LAYOUT", "START", "CONTINUE", "TUTORIAL", "RIDE_PRACTICE", "LEVELS", "EXIT", "SOUND"]
			or action.begins_with("ROOM_")):
		return
	if _screen == "draft":
		var slot := PICKS.find(action)
		var extra_rescue: bool = slot >= 0 and slot < _offers.size() and _offers[slot].id == "spare"
		if slot >= 0 and _powers.pick(_score, slot):
			if extra_rescue:
				_run_rescues += 1
			_offers = []
			_screen = "clear"
			_subtitle = ""
			_elapsed = HOLD["clear"]
			_audio.cue("next")
			_refresh()
		return
	if HOLD.has(_screen):
		return
	if action == "BEAT":
		_respond()
		return
	if action in DRIVE:
		if _controllable():
			_queued.append(action)
		return
	if _screen == "moving":
		if action == "SKIP" and _shot in ["start", "home"]:
			_finish_move()
		return
	if _screen in ["tuning", "unavailable"]:
		if action == "MENU":
			_menu()
		elif action == "REMIX" and _screen == "unavailable":
			_mix_seed = _rng.randi()
			_begin(_room_index)
		return
	_audio_authorized = not _headless
	_gate_audio()
	if action.begins_with("ROOM_"):
		if _screen == "levels":
			var index := Route.IDS.find(action.trim_prefix("ROOM_"))
			if index >= 0 and index <= _save.cleared.size():
				_begin(index)
				_fade_in()
		return
	match action:
		"LAYOUT":
			_switch_layout()
		"ENDLESS":
			if _screen == "menu":
				if _yt_endless:
					_start_mix()
				else:
					_move("tutorial", "endless")
		"START":
			if _screen == "menu":
				_move("start", "new")
		"CONTINUE":
			if _screen == "menu":
				if _save.cleared.size() == Route.IDS.size():
					_move("home", "end")
				else:
					_move("levels", "continue")
		"TUTORIAL":
			if _screen == "menu":
				_move("tutorial", "practice")
		"RIDE_PRACTICE":
			if _screen == "menu":
				_practice_rescues = Difficulty.CRANE_USES
				_practice_lives = RescueProgress.FULL
				_begin(0, Practice.CABLE_LESSON)
		"EXIT":
			if _screen == "menu":
				_move("exit", "sleep")
		"LEVELS":
			if _screen == "menu":
				_page = mini(4, _save.cleared.size() / 6)
				_move("levels", "levels")
		"PREV", "MORE":
			if _screen == "levels":
				_page = clampi(_page + (1 if action == "MORE" else -1), 0, 4)
				_refresh()
		"SETTINGS":
			if _screen == "menu":
				_settings_from = "menu"
				if _yt_endless:
					_screen = "settings"
					_refresh()
				else:
					_move("settings", "settings")
			elif _screen == "paused":
				_settings_from = "paused"
				_screen = "settings"
				_refresh()
		"PACE", "CRT", "MOTION", "SOUND", "RETRY_SAVE":
			if _screen == "settings":
				_update_setting(action)
		"DIFFICULTY":
			if (_yt_endless and _screen == "menu") or (_screen == "settings" and _settings_from == "menu"):
				_save.set_difficulty(Difficulty.next(_save.difficulty))
		"MUSIC", "EFFECTS":
			if _screen == "settings":
				_save.adjust(0 if action == "MUSIC" else 1)
		"BACK":
			if _screen == "settings" and _settings_from == "paused":
				_screen = "paused"
				_refresh()
			elif _screen in ["levels", "settings"]:
				if _yt_endless:
					_menu()
				else:
					_move(_screen, "menu", true)
		"MENU":
			if _screen in ["sleep", "paused"]:
				_menu()
		"PAUSE": _pause("Paused")
		"RESUME": _resume()
		"RETRY":
			if _attempt != null and (_live() or (_screen == "paused" and _paused_screen != "rescue")):
				_begin(_room_index, _lesson, true)


func _menu() -> void:
	_shutter.hide()
	_reveal = 0.0
	_paused_screen = ""
	_attempt = null
	_director = null
	_previous = null
	_standby = null
	_upcoming = null
	_powers = null
	_offers = []
	_healing_credit.clear()
	_protected = false
	_grace = 0
	_endless = false
	_score = 0
	_run_duets = 0
	_duet = null
	_song = {}
	_state = {}
	_layout = {}
	_queued.clear()
	_lesson = -1
	_screen = "menu"
	_shot = "idle"
	_subtitle = ""
	_audio.stop_all()
	_audio.cue("menu")
	_fade_in()
	_refresh()


func _move(shot: String, destination: String, back := false) -> void:
	_shot = shot
	_destination = destination
	_returning = back
	_elapsed = 0.0
	_screen = "moving"
	_subtitle = _dialogue()
	_queued.clear()
	match destination:
		"endless":
			_mix_seed = _rng.randi()
			_line_up(1, true)
		"new": _line_up(1, false)
		"continue": _line_up(_save.cleared.size() + 1, false)
		_: _standby = null
	_audio.stop_all()
	_audio.cue("endless" if destination == "endless" else ("menu" if back else shot))
	_refresh()


func _duration() -> float:
	if _destination == "endless":
		return 3.2
	return 0.72 if _returning else DURATIONS[_shot]


func _dialogue() -> String:
	var words := ""
	for line: Array in OPENING if _shot == "start" else (HOMECOMING if _shot == "home" else []):
		if _elapsed >= line[0]:
			words = line[1]
	return words


func _finish_move() -> void:
	_subtitle = ""
	_elapsed = 0.0
	match _destination:
		"new":
			if _save.difficulty != Difficulty.EASY:
				_save.restart_run()
			_begin(0)
		"continue":
			_begin(_save.cleared.size())
		"endless":
			_start_mix(false)
		"practice":
			_practice_rescues = Difficulty.CRANE_USES
			_practice_lives = RescueProgress.FULL
			_begin(0, 0)
		"end":
			_screen = "end"
			_subtitle = REUNION
			_refresh()
		"menu":
			_shot = "idle"
			_screen = "menu"
			_refresh()
		"sleep":
			_screen = "sleep"
			_audio.stop_all()
			_refresh()
			if not OS.has_feature("web"):
				get_tree().quit()
		_:
			_screen = _destination
			_refresh()


func _start_mix(fresh_seed := true) -> void:
	_endless = true
	_score = 0
	_run_duets = 0
	_run_lives = RescueProgress.FULL
	_run_rescues = Difficulty.CRANE_USES
	if fresh_seed:
		_mix_seed = _rng.randi()
	_powers = PowerDeck.new(_mix_seed, _save.difficulty)
	_offers = []
	_begin(0)


func _lives() -> int:
	if _lesson >= 0:
		return _practice_lives
	return _run_lives if _endless else _save.lives


func _rescues() -> int:
	if _save.difficulty == Difficulty.EASY:
		return -1
	if _save.difficulty == Difficulty.HARD:
		return 0
	if _lesson >= 0:
		return _practice_rescues
	return _run_rescues if _endless else _story_rescues


func _catch_fall() -> bool:
	match _rescues():
		-1: return true
		0: return false
	if _lesson >= 0:
		_practice_rescues -= 1
	elif _endless:
		_run_rescues -= 1
	else:
		_story_rescues -= 1
	return true


func _request_key(number: int, endless: bool, retry: bool) -> String:
	return "%d:%d:%d:%d" % [number, int(endless), _mix_seed, _attempt_id if retry else -1]


func _line_up(number: int, endless: bool, retry := false) -> void:
	var key := _request_key(number, endless, retry)
	if _standby != null and _standby_key == key:
		return
	var repeat := _director.blueprint if retry and _director != null else {}
	_standby = Director.new(number, _portrait, endless, _mix_seed, _rng.randi(), repeat, _layout if retry else {})
	_standby_key = key


func _begin(index: int, lesson := -1, retry := false, checkpoint := false) -> void:
	if index < 0 or index >= Route.IDS.size() or (not _endless and index > _save.cleared.size()):
		return
	_hud.cancel()
	_queued.clear()
	_audio.stop_all()
	_retrying = retry
	_checkpoint = checkpoint
	_rerolls = 0
	_protected = false
	_grace = 0
	_lesson = lesson
	_room_index = index
	if lesson >= 0:
		if checkpoint and _attempt.retry_here():
			_duet.reset_floor(_attempt.station())
			_ready_hook()
		else:
			_launch(Practice.room(lesson, _portrait))
		return
	if not _endless and _save.difficulty != Difficulty.EASY and _save.lives == 0:
		_save.restart_run()
	if not retry:
		_upcoming = null
		_healing_credit.clear()
		if _endless:
			_powers.begin_room()
	_previous = _director if retry else null
	var number := _score + 1 if _endless else index + 1
	_line_up(number, _endless, retry)
	_director = _standby
	_standby = null
	_screen = "tuning"
	_subtitle = ""
	_fall.hide()
	if not _director.finished:
		_present_hud()
	_rehearse()


func _rehearse(budget := 4000) -> void:
	_director.advance(budget)
	if not _director.finished:
		return
	if _director.room.is_empty() and _previous != null and _rerolls < 2:
		# Never silently reuse the failed dance. Try another independently
		# rehearsed roll on the same site before declaring it unavailable.
		_rerolls += 1
		_director = Director.new(_score + 1 if _endless else _room_index + 1, _portrait,
			_endless, _mix_seed, _rng.randi(), _previous.blueprint, _layout)
		return
	if _checkpoint and not _director.room.is_empty():
		_director.keep_crossings(_previous, _attempt.station())
	_previous = null
	if _director.room.is_empty():
		_shutter.hide()
		_screen = "unavailable"
		_present_hud()
		return
	if _checkpoint and _attempt.retry_here(_director.room):
		_layout = _director.room
		_duet.reset_floor(_attempt.station())
		_ready_hook()
		return
	_launch(_director.room)


func _launch(room: Dictionary) -> void:
	_layout = room
	_world.size = Stage.field_size(_window_size, _portrait, room.pitch)
	_attempt = Attempt.new(_layout)
	_song = Songbook.track(_score + 1 if _endless else _room_index + 1, _endless, _mix_seed)
	_duet = Duet.new(_song, _powers.rank("beat") if _endless else 0)
	_ready_hook()


func _ready_hook() -> void:
	_hud.cancel()
	_queued.clear()
	_hurry_at = -1
	_attempt_id += 1
	_state = _attempt.snapshot()
	_state.touch_tick = -1
	_state.duet = {}
	_screen = "ready"
	_paused_screen = ""
	_subtitle = ""
	_quarter = 0
	_pace = _save.settings.pace
	_last_update_ms = Time.get_ticks_msec()
	_audio.begin(_layout.zone, _attempt_id, _song)
	_audio.transport(_state.tick, _pace, false)
	_refresh()
	if _lesson < 0:
		var number := _score + 1 if _endless else _room_index + 1
		_line_up(number, _endless, true)
		if _upcoming == null and (_endless or number < Route.IDS.size()):
			_upcoming = Director.new(number + 1, _portrait, _endless, _mix_seed, _rng.randi())
	if _retrying:
		_audio.cue("reset")
	if _shutter.visible:
		_reveal = 1.0
		_shutter.frame(1, _stage.doorway_center())
	elif not _retrying:
		_fade_in()


func _physics_process(_delta: float) -> void:
	if not _live() or _host_frozen or not _stage_rect.has_area():
		return
	var now := Time.get_ticks_msec()
	if not _yt_endless and _screen == "running" and now - _last_update_ms >= 250:
		_pause("Interrupted")
		return
	_last_update_ms = now
	_tick_once()


func _tick_once() -> void:
	if not _live() or _host_frozen or (_screen == "ready" and _queued.is_empty()):
		return
	if _grace > 0:
		if _queued.is_empty():
			_grace -= 1
			_present_attempt()
			return
		_grace = 0
	if _screen == "running":
		_quarter += 3 if _pace == 75 else 4
		if _quarter < 4:
			return
		_quarter -= 4
	# A hold only spends unsteerable time. Simulate every intermediate
	# collision, and give the approach to the next hook back at normal pace.
	# Give a final drag sample one motor step before dropping at its actual position.
	var finish_drag: bool = _queued.size() >= 2 and _queued.back() == "RELEASE" and _queued[-2] is Dictionary
	if finish_drag:
		_queued.pop_back()
	var fast := _hurry()
	for i in (HURRY_STEPS if fast else 1):
		var events := _attempt.step(_queued)
		_queued.clear()
		_state = _attempt.snapshot()
		var landing: Dictionary = _layout.floors[_state.floor_index]
		var before := _duet.bars
		_duet.advance(_state, events, landing.get("finish_tick", 0))
		_screen = _state.phase
		if _endless:
			if _state.local_tick == 0 and not _state.riding:
				_grace = _powers.rank("breath") * 60
			if _duet.bars > before and not _healing_credit.has(_state.floor_index):
				_healing_credit[_state.floor_index] = true
				if _powers.bank_duet():
					_run_lives = mini(RescueProgress.FULL, _run_lives + 1)
		_audio.transport(_state.tick, _pace, fast)
		_audio.observe(events, "ready" if _grace > 0 else _screen)
		if not _hurry():
			break
	_state.duet = _duet.snapshot(_state.tick, _hurry())
	_state.touch_tick = _duet.touch_tick
	if finish_drag and _controllable():
		_queued.append("RELEASE")
	if _screen == "miss":
		_handle_fall()
	elif _screen == "clear":
		_elapsed = 0
		if _lesson >= 0:
			_screen = "lesson_done"
		elif _endless:
			_score += 1
			_run_duets += _duet.bars
			_subtitle = _layout.line
			_offers = _powers.draft(_score)
			_save.record_mix(_score, _run_duets)
		else:
			_subtitle = _layout.line
			_save.finish_room(_layout.id, _duet.bars)
		_audio.cue("encore" if _endless and _score % 30 == 0 else Sound.KNOCKS.get(_layout.id, "next"))
		if _lesson < 0 and _upcoming != null:
			_standby = _upcoming
			_standby_key = _request_key(_score + 1 if _endless else _room_index + 2, _endless, false)
			_upcoming = null
	_present_attempt()


func _present_attempt() -> void:
	# Web can run several physics steps before one visible frame.
	if (_pages != null or _yt_endless) and _live():
		_view_pending = true
	else:
		_refresh()


func _handle_fall() -> void:
	_elapsed = 0
	_hud.cancel()
	if _catch_fall():
		_screen = "rescue"
		_subtitle = "Rescue crane at work." if _lesson >= 0 else "Kai: Hold on. I've got you."
		_audio.cue("rescue")
	elif _lesson >= 0:
		_practice_lives -= 1
		_screen = "lesson_fall"
		_audio.cue("fall")
	else:
		_screen = "death"
		if _endless:
			_protected = _powers.absorb()
			if not _protected:
				_run_lives -= 1
		else:
			_save.lose_life()
		_audio.cue("reset" if _protected else "fall")


func _rescue_duration() -> float:
	return STILL_RESCUE_TIME if _reduced_motion() else RESCUE_TIME


func _process(delta: float) -> void:
	if _host_frozen or not _stage_rect.has_area():
		return
	if _view_pending:
		_refresh()
	# Rehearse the retry first, then the next room. A door never admits an
	# unchecked course, even when a slow device runs out of spare frames.
	if _standby != null and not _standby.finished and _screen in ["moving", "ready", "running", "clear", "death", "rescue", "draft"]:
		_standby.advance(1200 if _live() else 4500)
	elif _live() and _upcoming != null and not _upcoming.finished:
		_upcoming.advance(1200)
	_seconds += delta
	if _reveal > 0:
		_reveal = maxf(0.0, _reveal - delta / DOOR_TIME)
		_shutter.frame(_reveal, _stage.doorway_center())
	if _fade > 0:
		_fade = maxf(0.0, _fade - delta * 4.5)
		_shade.modulate.a = _fade
		_shade.visible = _fade > 0
	if _screen == "tuning":
		_rehearse()
	elif _screen == "rescue":
		_elapsed += delta
		if _elapsed >= _rescue_duration() and (_lesson >= 0 or _standby == null or _standby.finished):
			_begin(_room_index, _lesson, true, true)
		else:
			_show_rescue()
	elif HOLD.has(_screen):
		_transition(delta)
	elif _screen == "moving":
		var previous := _elapsed
		_elapsed += delta
		if _elapsed >= _duration():
			_finish_move()
			return
		if _shot == "home" and previous < 2.16 and _elapsed >= 2.16:
			_audio.cue("answer")
		_film()
		_subtitle = _dialogue()
		if _shot in ["start", "home"]:
			_present_hud()
	elif _screen == "menu" and not _reduced_motion():
		_film()


func _show_door() -> void:
	var taps := Sound.taps(_layout.id, 1.0 if _reduced_motion() else _elapsed)
	var step := smoothstep(0.95, 1.85, _elapsed)
	_stage.through_door(step, taps if _lesson < 0 else Vector3i.ZERO)
	_world.render_target_update_mode = SubViewport.UPDATE_ONCE


func _show_rescue() -> void:
	_stage.present_rescue(minf(1, _elapsed / _rescue_duration()), _state.foot, _attempt.station_start())
	_world.render_target_update_mode = SubViewport.UPDATE_ONCE


func _transition(delta: float) -> void:
	_elapsed += delta
	var hold: float = HOLD[_screen]
	var exit := _screen in ["clear", "lesson_done"]
	if exit:
		_show_door()
		if _elapsed >= hold and not _offers.is_empty():
			_screen = "draft"
			_refresh()
			return
	elif _screen == "death":
		_fall.present(_window_size, _pixel_ratio, _elapsed, _lives(), _reduced_motion(), _protected)
	elif _screen == "end" and not _reduced_motion():
		_film()
	if _elapsed < hold:
		return
	if not _reduced_motion():
		var focus := _stage.doorway_center() if exit else Vector2(0.5, 0.5)
		_shutter.frame((_elapsed - hold) / DOOR_TIME, focus)
		if _elapsed < hold + DOOR_TIME:
			return
	if _standby != null and not _standby.finished and _screen in ["clear", "death"]:
		return
	match _screen:
		"lesson_done":
			if _lesson + 1 < Practice.LESSONS.size():
				_begin(0, _lesson + 1)
			else:
				_shutter.hide()
				_menu()
		"lesson_fall":
			if _practice_lives == 0:
				_practice_lives = RescueProgress.FULL
			_begin(0, _lesson, true)
		"death":
			if _endless and _run_lives == 0:
				_start_mix()
			else:
				_begin(_room_index, -1, true, _lives() > 0)
		"clear":
			if _endless:
				_begin(_score % Route.IDS.size())
			elif _room_index + 1 < Route.IDS.size():
				_begin(_room_index + 1)
			else:
				_shutter.hide()
				_move("home", "end")
				_fade_in()
		"end":
			_shutter.hide()
			_menu()


func _fade_in() -> void:
	_fade = 0.0 if _reduced_motion() else 1.0
	_shade.modulate.a = _fade
	_shade.visible = _fade > 0


func _film() -> void:
	var progress := 1.0
	if _screen == "moving":
		progress = clampf(_elapsed / _duration(), 0, 1)
		if _shot == "start":
			progress = clampf((_elapsed - 1.2) / 9.6, 0, 1)
		if _returning:
			progress = 1.0 - progress
	_bedroom.present(_shot, progress, _seconds, _window_size.aspect(), _reduced_motion())
	_theatre.render_target_update_mode = SubViewport.UPDATE_ONCE


func _gate_audio() -> void:
	_audio.set_mix(_save.mix.x, _save.mix.y)
	_audio.set_output(_audio_authorized and not _host_frozen and not _save.settings.muted \
		and (not _save.hosted or _save.host_audio) and _stage_rect.has_area() \
		and not _screen in ["paused", "loading", "sleep"])


func _refresh() -> void:
	_view_pending = false
	if not _stage_rect.has_area() or (_yt_endless and _host_frozen):
		return
	_gate_audio()
	var field := _live() or _screen in ["paused", "rescue", "lesson_done", "lesson_fall", "clear", "draft"] \
		or (_screen == "settings" and _settings_from == "paused")
	_fall.visible = _screen == "death"
	_surface.visible = not _fall.visible
	if _fall.visible:
		_fall.present(_window_size, _pixel_ratio, _elapsed, _lives(), _reduced_motion(), _protected)
	elif field:
		_surface.texture = _world.get_texture()
		_surface.material = _glass if _save.settings.crt else null
		var origin := _stage.present(_layout, _state, _reduced_motion(), _lesson >= 0)
		_world.render_target_update_mode = SubViewport.UPDATE_ONCE
		if _screen in ["clear", "lesson_done", "draft"]:
			_show_door()
		elif _screen == "rescue" or _paused_screen == "rescue":
			_show_rescue()
		if _live():
			var landing: Dictionary = _layout.floors[_state.floor_index]
			if _endless:
				_state.grace = _grace
				_state.scout = _attempt.scout(_powers.rank("scout"))
			_hud.bind_rig(_state, _world.size, origin,
				_stage.hook_on_field(), _stage.beam_on_field(), landing.crane.width, _reduced_motion(), _lesson >= 0, _pace)
	else:
		_surface.texture = _theatre.get_texture()
		_surface.material = null
		_film()
	_present_hud()
	_check_interactive()


func _present_hud() -> void:
	var model := _save.settings
	model.merge({
		"screen": _screen, "page": _page, "cleared": _save.cleared.size(), "lives": _lives(),
		"difficulty": _save.difficulty, "rescues": _rescues(), "show_lives": _save.difficulty != Difficulty.EASY,
		"allow_difficulty": _settings_from == "menu",
		"retry_allowed": _paused_screen != "rescue",
		"layout_switch": _pages != null and not _save.hosted, "yt_endless": _yt_endless,
		"endless": _endless, "score": _score, "best": _save.best, "index": _room_index,
		"music": _save.mix.x, "effects": _save.mix.y, "hands_free": _hands_free(),
		"save_status": _save.status, "hosted": _save.hosted, "title": _layout.get("title", "Blindfold Platformer"),
		"unconfirmed": _save.status in [ProgressStore.SESSION_ONLY, ProgressStore.SAVE_UNCONFIRMED] \
			and "--transient" not in OS.get_cmdline_user_args(),
		"subtitle": _subtitle, "skip": _shot == "start",
		"hooked": _controllable(), "practice": _lesson >= 0, "floors": _state.get("floor_count", 1),
		"paired": _layout.get("paired", false),
		"floor_index": _state.get("floor_index", 0),
		"station_token": "%d:%d" % [_attempt_id, _state.get("floor_index", 0)],
	})
	if _screen in ["clear", "lesson_done", "lesson_fall", "rescue"]:
		model.merge(_stage.dialogue_anchors())
	elif _screen in ["moving", "end"] and not _subtitle.is_empty():
		model.merge(_bedroom.dialogue_anchors())
		model.speaker = "milo" if _screen == "end" else "kai"
	if _endless:
		if _save.difficulty == Difficulty.NORMAL:
			model.shields = _powers.shields
		model.protected = _protected
		if _screen == "draft":
			model.offers = _offers
		if _screen == "paused":
			model.powers = _powers.summary()
	if _screen == "levels":
		model.rooms = []
		for i in range(_page * 6, _page * 6 + 6):
			var id := Route.IDS[i]
			var count := int(_save.duets.get(id, 0))
			model.rooms.append({"id": id, "index": i, "title": Route.STORY[id][1],
				"duets": count, "max_bars": _save.crossings(i) if count else 0})
	if _screen in ["paused", "death", "clear", "end"] and _duet != null:
		model.trick = _layout.get("trick", "")
		model.act = _layout.get("act", "")
		model.song = _song.name
		model.bars = _duet.bars
		model.played = _duet.played
		model.record = _save.duets.get(_layout.id, 0)
		model.run_duets = _run_duets
		model.best_duets = _save.best_duets
	if _screen == "death":
		model.bridge_left = _state.stable and not _state.crossed
	elif _screen == "clear" and _endless:
		model.subtitle = "%d cleared   /   %s" % [_score, _subtitle]
	if _lesson >= 0:
		var card: Dictionary = Practice.LESSONS[_lesson]
		model.last_lesson = _lesson == Practice.LESSONS.size() - 1
		model.lesson_hint = card.touch if _touch else card.keys
		if _state.riding:
			model.lesson_hint = "Follow the belt to the next hook." if _state.vehicle == "belt" \
				else "Two bridges down. Up the ladder!"
		elif _state.floor_index > 0 and not _hands_free():
			model.lesson_hint = "Two bridges on this floor. Watch the dots in pairs." if _state.floor_index == 2 \
				else "New beam. Cover the second gap."
		elif _hands_free():
			model.lesson_hint = "Tap anywhere when the note crosses the box. Or hold to hurry. Both are optional."
		if _lesson == Practice.CABLE_LESSON and _controllable():
			_cable_hint(model)
		model.lesson_result = ("%d practice %s left. Retrying the lesson." %
				[_practice_lives, "life" if _practice_lives == 1 else "lives"]) if _screen == "lesson_fall" else card.result
	_hud.present(model)
	if _pages != null or _playables != null:
		_describe_page()


func _cable_hint(model: Dictionary) -> void:
	var floor: Dictionary = _layout.floors[0]
	var target := Vector2.INF
	if _screen == "ready":
		target = Vector2(floor.crane.x, floor.crane.cable)
	elif _state.ledge_palm.is_finite():
		model.lesson_hint = "The robot pulls itself up."
	elif _state.support == "beam" and _state.waiting:
		var transfer: Vector2 = floor.transfer + Vector2(0, floor.crane.get("rise", 0))
		if _state.target.is_equal_approx(transfer):
			model.lesson_hint = "Watch the beam carry the robot."
		else:
			target = transfer
			model.lesson_hint = "Now aim at the right ring."
	elif not _state.crossed:
		model.lesson_hint = "Watch the robot land on the beam."
	else:
		model.lesson_hint = "The crane stays attached."
	if target.is_finite():
		# Float the ring above the wood so it reads as an aim point, not a pickup.
		var point := Vector2(_stage._origin) + target + Vector2(0, _state.pivot.y - 12.0)
		model.crane_hint = point / Vector2(_world.size)
		model.crane_target = target


func _describe_page() -> void:
	var title: String = _layout.get("title", "Blindfold Platformer: Endless" if _yt_endless else "Blindfold Platformer")
	var detail := _hud.accessibility_description
	if _live():
		detail = "Hook %d of %d" % [_state.floor_index + 1, _state.floor_count]
		if _state.riding:
			detail += ", " + _state.vehicle
	elif _screen == "draft":
		detail = "Choose one upgrade."
		for offer: Dictionary in _offers:
			detail += " %s %d of 3. %s" % [offer.name, offer.rank, offer.description]
	if _screen != "rescue":
		detail += " Difficulty: " + _save.difficulty + "."
	if _yt_endless:
		if _screen == "menu":
			detail += " Best: %d mixes." % _save.best
			if not _save.status.is_empty():
				detail += " " + _save.status + "."
		var controls := JSON.stringify(_hud.accessible_targets())
		if controls != _playables_controls:
			_playables_controls = controls
			_playables.controls(controls)
	if _lesson == Practice.CABLE_LESSON and _live():
		var lesson := "Ready"
		if _state.get("ledge_palm", Vector2.INF).is_finite():
			lesson = "Grabbing the ledge"
		elif _state.support == "beam" and _state.block == "hooked" and _state.waiting:
			lesson = "Riding the attached beam"
		elif _screen == "running":
			lesson = "Jumping to the beam"
		detail += " " + lesson + "."
	if _live() or _screen == "death":
		if _save.difficulty == Difficulty.EASY:
			detail += " Unlimited crane rescues."
		else:
			detail += " %d %s." % [_lives(), "life" if _lives() == 1 else "lives"]
			if _save.difficulty == Difficulty.NORMAL:
				detail += " %d crane %s left." % [_rescues(), "rescue" if _rescues() == 1 else "rescues"]
	var key := _screen + title + detail
	if key != _pages_screen:
		_pages_screen = key
		var bridge := _playables if _yt_endless else _pages
		bridge.describe(_screen, title, detail)
