extends "res://ui/MachineHUD.gd"

signal aimed(point: Vector2)

const Feed = preload("res://ui/VisorFeed.gd")
const Rig = preload("res://simulation/TowerRig.gd")
const WORDMARK := preload("res://art/Title.svg")
const DARK := Color("#121d31eb")
const KEYS := {
	KEY_LEFT: "LEFT", KEY_A: "LEFT", KEY_RIGHT: "RIGHT", KEY_D: "RIGHT",
	KEY_UP: "UP", KEY_W: "UP", KEY_DOWN: "DOWN", KEY_S: "DOWN",
}
const IDLE_POINTER := Vector3i.ZERO
const FEED_ASPECT := 1.74
const OUTTAKES := [
	"Milo: Was the floor optional?",
	"Kai: Great jump. Wrong postcode.",
	"Milo: I added a step.   Kai: I noticed.",
	"Kai: The bridge was for your feet, not the dramatic effect.",
	"Milo: I nailed the beat.   Kai: You missed the street.",
	"Kai: That's one way to get downstairs.",
]

var _visor := Feed.new()
var _slot := Rect2()
var _runner := Rect2()
var _clearance := Rect2()
var _marquee := Rect2()
var _hook := Vector2.ZERO
var _beam := Rect2()
var _pickup := Rect2()
var _beam_origin_y := 0.0
var _controls := Vector2.ZERO
var _field_scale := Vector2.ONE
var _field_offset := Vector2.ZERO
var _grab := false
var _pointer := IDLE_POINTER
var _origin := Vector2.ZERO
var _initial := Vector2.ZERO
var _held: Dictionary = {}
var _space := IDLE_POINTER


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	_visor.hide()
	add_child(_visor)
	get_window().focus_exited.connect(cancel)
	visibility_changed.connect(cancel)


func cancel() -> void:
	_cancel_press()
	_pointer = IDLE_POINTER
	_held.clear()
	_space = IDLE_POINTER
	_grab = false
	queue_redraw()


func conducting() -> bool:
	return _view.get("hands_free", false) and (_pointer != IDLE_POINTER or _space != IDLE_POINTER)


func fit(area: Vector2, pixel_ratio: float, portrait: bool) -> Rect2:
	if area != _area or pixel_ratio != _ratio or portrait != _portrait:
		cancel()
	super.fit(area, pixel_ratio, portrait)
	_picture = _canvas()
	return Rect2(Vector2.ZERO, area)


func bind_rig(state: Dictionary, extent: Vector2i, offset: Vector2i, hook: Vector2,
		beam: Vector2, width: float, reduced: bool, practice: bool, pace := 100) -> void:
	_field_scale = Vector2(extent) / _area.max(Vector2.ONE)
	_field_offset = offset
	_hook = hook / _field_scale
	var extent_px := Vector2(width, 10) / _field_scale
	_beam = Rect2(beam / _field_scale - extent_px * 0.5, extent_px)
	var pad := maxf(15 * _unit, (TARGET * _unit - _beam.size.y) * 0.5)
	_pickup = _beam.grow_individual(15 * _unit, pad, 15 * _unit, pad)
	_beam_origin_y = state.pivot.y + Rig.SLING + Rig.HEIGHT * 0.5
	_controls = Vector2(state.pivot.x, state.cable)
	var feet: Vector2 = Vector2(offset) + (state.foot - Vector2(state.travel_x, state.travel_y)).round()
	_runner = Rect2((feet - Vector2(15, 32)) / _field_scale, Vector2(30, 38) / _field_scale)
	_clearance = Rect2()
	if not state.riding and state.block != "lost":
		_clearance = _beam.grow(3 * _unit)
		if state.block == "hooked":
			_clearance = _clearance.merge(Rect2(_hook, Vector2.ZERO).grow(17 * _unit))
	_place_feed()
	_visor.present(state, reduced, practice, pace)
	queue_redraw()


func _place_feed() -> void:
	if not _slot.has_area():
		return
	var width := _slot.size.x
	# During a plunge the player or a dropped beam can enter the apron. Keep
	# the bottom-left corner fixed and retract just enough for that frame.
	for obstacle: Rect2 in [_runner, _clearance]:
		if obstacle.has_area() and _slot.grow(4 * _unit).intersects(obstacle):
			var left := obstacle.position.x - _slot.position.x - 4 * _unit
			var below := _slot.end.y - obstacle.end.y - 4 * _unit
			width = minf(width, maxf(left, below * FEED_ASPECT))
	width = maxf(0, floorf(width))
	var h := floorf(width / FEED_ASPECT)
	_visor.position = Vector2(_slot.position.x, _slot.end.y - h)
	_visor.size = Vector2(width, h)


func present(view: Dictionary) -> void:
	if (_view.get("hooked", false) and not view.get("hooked", false)) \
			or _view.get("hands_free", false) != view.get("hands_free", false) \
			or _view.get("station_token") != view.get("station_token"):
		cancel()
	super.present(view)


func geometry() -> Dictionary:
	var data := super.geometry()
	data["wordmark"] = _marquee
	data["visor"] = _visor.get_rect() if _visor.visible else Rect2()
	data["beam"] = _beam
	data["pickup"] = _pickup
	data["hook"] = _hook
	data["runner"] = _runner
	data["clearance"] = _clearance
	data["slot"] = _slot
	data["grab"] = _grab
	return data


func _refresh(refocus: bool) -> void:
	_paint.clear()
	_specs.clear()
	_primary = ""
	_visor.hide()
	_marquee = Rect2()
	_title = _line("title", "Blindfold Platformer")
	var area := _canvas()
	if area.has_area():
		var margin := clampf(floorf(minf(area.size.x, area.size.y) * 0.035), 8, 24)
		var safe := area.grow(-margin)
		match _screen():
			"menu": _menu(safe)
			"moving":
				if not _line("subtitle").is_empty():
					_subtitle(safe, _line("subtitle"))
				if _view.get("skip", false):
					_key("SKIP", "Skip", Rect2(safe.end.x - 70, safe.position.y, 70, TARGET))
			"levels": _map(safe)
			"settings": _settings_ui(safe)
			"ready", "running": _playing(safe)
			"paused": _pause_ui(safe)
			"death": _loss(safe)
			"lesson_done", "lesson_fall": _lesson_result(safe)
			"clear": _clear_ui(safe)
			"end":
				_duet_result(safe)
				_subtitle(safe, "Milo: Now you do the big finish.", TARGET + GAP)
				_row(safe, [["MENU", "Menu"], ["LEVELS", "Levels"], ["REPLAY", "Replay"]])
			"sleep": _row(safe, [["MENU", "Wake up"]])
			"tuning": _subtitle(safe, "Milo is picking the next beat...")
			"unavailable":
				_subtitle(safe, "No safe route this time. Lives unchanged.", TARGET + GAP)
				_row(safe, [["REMIX", "Remix"], ["MENU", "Menu"]])
			"loading": _subtitle(safe, "Opening the bedroom…")
	accessibility_name = _title
	accessibility_description = "Your brother plays VR. You build his way home." if _screen() == "menu" \
		else _line("subtitle", _line("lesson_hint"))
	_apply_buttons(refocus)
	for action in ["PAUSE", "RETRY"]:
		if _specs.has(action) and not _buttons[action].has_meta("draw_icon"):
			var button: Button = _buttons[action]
			button.draw.connect(_icon.bind(button, action))
			button.set_meta("draw_icon", true)
	queue_redraw()


func _menu(safe: Rect2) -> void:
	var height := safe.size.y * (0.25 if safe.size.aspect() >= 1.25 else 0.21)
	var box := _physical(_contain(_slice(safe, 0, maxf(height, 74)), WORDMARK.get_size()))
	_marquee = Rect2(box.position.round(), box.size.round())
	_paint.append(draw_texture_rect.bind(WORDMARK, _marquee, false))
	var keys := [["START", "Start game"], ["ENDLESS", "Endless"], ["LEVELS", "Levels"],
		["TUTORIAL", "Tutorial"], ["SETTINGS", "Settings"], ["EXIT", "Exit"]]
	var switchable: bool = _view.get("layout_switch", false)
	if switchable:
		keys.append(["LAYOUT", "Desktop mode" if _portrait else "Phone mode"])
	if int(_view.cleared) > 0 or _view.lives < 3:
		keys.insert(0, ["CONTINUE", "Homecoming" if _view.cleared == 30 else "Continue"])
	var rows := 1
	if safe.size.x >= keys.size() * 86:
		_row(safe, keys, 0, 940)
	else:
		var compact := switchable and safe.size.y < 350
		var cols := 4 if keys.size() > 6 and (safe.size.x >= 336 or compact) else 3
		rows = ceili(float(keys.size()) / cols)
		var bounds := _bottom(safe, rows * (TARGET + GAP) - GAP)
		for i in keys.size():
			var rect := _cell(bounds, cols, rows, i)
			if i == keys.size() - 1 and keys.size() % cols != 0:
				rect.size.x = bounds.end.x - rect.position.x
			var caption: String = keys[i][1]
			if switchable and rect.size.x < 94:
				caption = "Home" if caption == "Homecoming" else caption.replace(" ", "\n")
			_key(keys[i][0], caption, rect, "primary" if i == 0 else "normal", true, keys[i][1])
	if not _line("save_status").is_empty() and _view.get("unconfirmed", false):
		_subtitle(safe, _view.save_status, maxi(2, rows) * (TARGET + GAP) + 2)


func _settings_ui(safe: Rect2) -> void:
	_title = "Settings"
	var box := _centered(safe, Vector2(438, 320))
	_fill(box, DARK)
	var inner := box.grow(-8)
	var nav := _bottom(inner, TARGET)
	var pad := clampf(inner.size.y - 4 * (TARGET + GAP), 0, 42)
	if pad >= 20:
		_text("Settings", _slice(inner, 0, pad), 22, PAPER, false, HORIZONTAL_ALIGNMENT_CENTER)
	var buttons := _slice(inner, pad + GAP, TARGET * 3 + 2 * GAP)
	var sound := "Host" if _view.hosted else ("Off" if _view.muted else "On")
	_key("MUSIC", "Music: %d%%" % _view.music, _cell(buttons, 2, 3, 0))
	_key("EFFECTS", "Effects: %d%%" % _view.effects, _cell(buttons, 2, 3, 1))
	_key("SOUND", "Sound: " + sound, _cell(buttons, 2, 3, 2), "normal", not _view.hosted)
	_key("CRT", "CRT: " + ("On" if _view.crt else "Off"), _cell(buttons, 2, 3, 3))
	_key("PACE", "Pace: %d%%" % _view.pace, _cell(buttons, 2, 3, 4))
	_key("MOTION", "Motion: " + str(_view.motion).capitalize(), _cell(buttons, 2, 3, 5))
	var room := nav.position.y - buttons.end.y
	if room > 17:
		_text(_receipt(), Rect2(inner.position.x, buttons.end.y + 2, inner.size.x, room - 2),
			12, MINT, false, HORIZONTAL_ALIGNMENT_CENTER)
	_key("BACK", "Back", nav, "primary")


func _map(safe: Rect2) -> void:
	var panel := _centered(safe, Vector2(586, 347 if safe.size.x < 450 else 290))
	_fill(panel, DARK)
	var box := panel.grow(-10)
	var cols := 2 if box.size.x < 430 and box.size.y >= 280 else 3
	var rows := 6 / cols
	var h := minf(46, box.size.y - (rows + 1) * (TARGET + GAP))
	var header := "Levels     %d / 5" % [int(_view.page) + 1]
	if _view.rooms.any(func(r: Dictionary) -> bool: return r.duets > 0):
		header += "    Duets"
	_text(header, _slice(box, 0, h), 22, PAPER,
		false, HORIZONTAL_ALIGNMENT_CENTER)
	var grid := _slice(box, h + 2, box.size.y - h - 2 - GAP - TARGET)
	for i in 6:
		var item: Dictionary = _view.rooms[i]
		var active: bool = item.index <= _view.cleared
		var caption := str(item.id)
		var accessible := str(item.title)
		if item.duets > 0:
			caption += "   %d/%d" % [item.duets, item.max_bars]
			accessible += ", %d of %d duets" % [item.duets, item.max_bars]
		if active and grid.size.x / cols > 116:
			caption += "\n" + str(item.title)
		if not active:
			caption += "  ·  Locked"
		var tone := "primary" if item.index == _view.cleared else "drive"
		_key("ROOM_" + str(item.id), caption, _cell(grid, cols, rows, i), tone, active, accessible)
		if active and item.index == _view.cleared:
			_primary = "ROOM_" + str(item.id)
	var nav := _bottom(box, TARGET)
	_key("PREV", "Previous", _cell(nav, 3, 1, 0), "normal", _view.page > 0)
	_key("BACK", "Back", _cell(nav, 3, 1, 1))
	_key("MORE", "Next", _cell(nav, 3, 1, 2), "normal", _view.page < 4)


func _playing(safe: Rect2) -> void:
	var tall := safe.size.y > safe.size.x
	var w := minf(safe.size.x * (0.57 if tall else 0.295), _canvas().size.y * 0.44)
	if not tall:
		var side_space := (safe.size.x - _canvas().size.y * 1.6) * 0.5 - 6
		w = maxf(w, minf(side_space, safe.size.x * 0.26))
	w = floorf(minf(w, 460))
	var rect := _bottom(safe, w / FEED_ASPECT)
	rect.size.x = w
	_slot = _physical(rect)
	_place_feed()
	_visor.show()
	var pause := Rect2(safe.end.x - TARGET, safe.position.y, TARGET, TARGET)
	var retry := Rect2(pause.position - Vector2(TARGET + GAP, 0), pause.size)
	_key("PAUSE", "", pause, "normal", true, "Pause")
	_key("RETRY", "", retry, "normal", true, "Retry")
	if _view.practice:
		var hint := Rect2(rect.end.x + 10, rect.position.y, safe.end.x - rect.end.x - 10, rect.size.y)
		if tall and safe.size.y >= 1.55 * safe.size.x:
			hint = _slice(safe, 0, 108)
			hint.size.x = retry.position.x - GAP - safe.position.x
		else:
			hint = _bottom(hint, minf(100, maxf(60, hint.size.y)))
		_fill(hint, DARK)
		_text(_view.lesson_hint, hint.grow(-6), 15, PAPER, true, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		if _view.endless:
			var tag := Rect2(safe.position, Vector2(95, 28))
			_fill(tag, DARK)
			_text("Mix %d" % (_view.score + 1), tag, 15, GOLD, false, HORIZONTAL_ALIGNMENT_CENTER)
		for i in 3:
			var x := retry.position.x - 14 - 9 * (2 - i)
			var indicator := Rect2(x, retry.position.y + 7, 6, 12)
			_fill(indicator.grow(1), INK)
			_fill(indicator, GOLD if i < _view.lives else LINE)
		if int(_view.floors) > 1:
			for i in int(_view.floors):
				_fill(Rect2(safe.end.x - 6, pause.end.y + 11 + i * 10, 6, 6),
					MINT if i <= _view.floor_index else INK)


func _pause_ui(safe: Rect2) -> void:
	var box := _centered(safe, Vector2(406, 246))
	_fill(box, DARK)
	var inner := box.grow(-10)
	var heading := "Mix %d    /    Best %d" % [_view.score + 1, _view.best] if _view.endless else _title
	_text(heading, _slice(inner, 0, 28), 20, PAPER, false, HORIZONTAL_ALIGNMENT_CENTER)
	var track := _line("song")
	if not _line("act").is_empty():
		track = _line("act") + "  /  " + track
	_text(track, _slice(inner, 28, 21), 14, GOLD, false, HORIZONTAL_ALIGNMENT_CENTER)
	_text(_line("trick", _line("lesson_hint")), _slice(inner, 52, 37), 14, PAPER, true, HORIZONTAL_ALIGNMENT_CENTER)
	_text("After drop: tap on beat or hold to hurry", _slice(inner, 89, 20), 13, MINT, false, HORIZONTAL_ALIGNMENT_CENTER)
	var keys := _bottom(inner, TARGET * 2 + GAP)
	_key("RESUME", "Resume", _cell(keys, 2, 2, 0), "primary")
	_key("SETTINGS", "Settings", _cell(keys, 2, 2, 1))
	_key("RETRY", "Retry", _cell(keys, 2, 2, 2))
	_key("MENU", "Menu", _cell(keys, 2, 2, 3))


func _lesson_result(safe: Rect2) -> void:
	var passed := _screen() == "lesson_done"
	var last: bool = _view.last_lesson
	_subtitle(safe, _view.lesson_result, TARGET + GAP)
	if passed:
		_row(safe, [["START" if last else "LESSON", "Start game" if last else "Next"],
			["RETRY", "Practice"], ["MENU", "Menu"]])
	else:
		_row(safe, [["RETRY", "Try again"], ["MENU", "Menu"]])


func _duet_result(safe: Rect2) -> void:
	if _view.get("bars", 0) > 0 or _view.get("played", false):
		var top := _bottom(_centered(safe, Vector2(450, safe.size.y)), 27)
		top.position.y -= TARGET + GAP + (62 if safe.size.x < 390 else 46)
		var line := "Duets %d/%d" % [_view.bars, _view.floors]
		if _view.endless:
			line += "    Run %d    Best %d" % [_view.run_duets, _view.best_duets]
		else:
			line += "    Best %d/%d" % [_view.record, _view.floors]
		_fill(top, DARK)
		_text(line, top, 15, MINT, false, HORIZONTAL_ALIGNMENT_CENTER)


func _clear_ui(safe: Rect2) -> void:
	_duet_result(safe)
	_subtitle(safe, _line("subtitle"), TARGET + GAP)
	if _view.endless:
		_row(safe, [["NEXT", "Next mix"], ["MENU", "Menu"]])
	else:
		_row(safe, [["NEXT", "Next"], ["RETRY", "Replay"], ["MENU", "Menu"]])


func _loss(safe: Rect2) -> void:
	var again := "Retry" if _view.lives > 0 else "Continue"
	var quip: String = OUTTAKES[(_view.index + 3 - _view.lives) % OUTTAKES.size()]
	if _view.get("bridge_left", false):
		quip = "Milo: Perfect landing!    Kai: For the beam."
	var choices := []
	if _view.lives > 0:
		choices.append(["HERE", "Here" if safe.size.x < 330 else "Retry here"])
		again = "Shuffle"
	elif _view.endless:
		again = "New run"
	choices.append(["RETRY", again])
	if _view.endless:
		quip = "Mixes %d  /  Best %d     Duets %d" % [_view.score, _view.best, _view.run_duets]
	else:
		choices.append(["LEVELS", "Levels"])
	choices.append(["MENU", "Menu"])
	_row(safe, choices, 0, 538)
	var room := safe.size.y * 0.26 - TARGET - GAP
	if room >= 24:
		var line := _slice(safe, safe.size.y * 0.74, minf(room, 44.0))
		_text(quip, line, 15, INK, true, HORIZONTAL_ALIGNMENT_CENTER)


func _row(safe: Rect2, items: Array, offset := 0.0, maximum := 458.0) -> void:
	var box := _centered(safe, Vector2(minf(maximum, items.size() * 156), safe.size.y))
	var row := _bottom(box, TARGET)
	row.position.y -= offset
	for i in items.size():
		_key(items[i][0], items[i][1], _cell(row, items.size(), 1, i), "primary" if i == 0 else "normal")


func _subtitle(safe: Rect2, line: String, offset := 0.0) -> void:
	var box := _centered(safe, Vector2(564, safe.size.y))
	var strip := _bottom(box, 59 if box.size.x < 390 else 43)
	strip.position.y -= offset
	_fill(strip, DARK)
	_text(line, strip.grow(-5), 15, PAPER, true, HORIZONTAL_ALIGNMENT_CENTER)


func _icon(button: Button, action: String) -> void:
	if not button.text.is_empty():
		return
	var p := button.size * 0.5 - Vector2(0, 1) * _unit
	if action == "PAUSE":
		for x in [-8, 3]:
			button.draw_rect(Rect2(p + Vector2(x, -9) * _unit, Vector2(5, 18) * _unit), PAPER)
	else:
		button.draw_arc(p, 9 * _unit, -PI * 0.75, PI, 24, PAPER, 3 * _unit, true)
		button.draw_colored_polygon(PackedVector2Array([p + Vector2(-9, -12) * _unit,
			p + Vector2(-9, -2) * _unit, p + Vector2(1, -2) * _unit]), PAPER)


func _draw() -> void:
	super._draw()
	if _visor.visible and _visor.size.x > 0:
		draw_rect(_visor.get_rect().grow(2 * _unit), WELL)
	if _view.get("hooked", false):
		var radius := (_unit * 16 if _grab else _unit * 13)
		for side in 2:
			var angle := side * PI + 0.6
			draw_arc(_hook, radius, angle, angle + 1.94, 18, INK, 3.5 * _unit, true)
			draw_arc(_hook, radius, angle, angle + 1.94, 18, MINT if _grab else PAPER, 1.8 * _unit, true)


func _input(event: InputEvent) -> void:
	var live := _screen() in ["ready", "running"]
	if event is InputEventKey and _keyboard(event, live):
		get_viewport().set_input_as_handled()
		return
	var free: bool = _view.get("hands_free", false)
	if not live or (not _view.get("hooked", false) and not free):
		super._input(event)
		return
	var touch := event is InputEventScreenTouch or event is InputEventScreenDrag
	if not touch and not (event is InputEventMouseMotion or event is InputEventMouseButton):
		return
	if not touch and (event.device == InputEvent.DEVICE_ID_EMULATION or
			(event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT)):
		return
	var id := Vector3i(Source.TOUCH, event.device, event.index) if touch \
		else Vector3i(Source.MOUSE, event.device, MOUSE_BUTTON_LEFT)
	var point: Vector2 = event.position
	var press := event is InputEventScreenTouch or event is InputEventMouseButton
	if free:
		# Like a piano key, the note sounds on contact. Lifting ends haste.
		if _pointer == id:
			if event.is_canceled() or (press and not event.is_pressed()) or not _available(point, true):
				_pointer = IDLE_POINTER
			get_viewport().set_input_as_handled()
		elif press and event.is_pressed() and not event.is_canceled() and not conducting() \
				and _armed.is_empty() and _available(point, true):
			_pointer = id
			invoked.emit("BEAT")
			get_viewport().set_input_as_handled()
		else:
			super._input(event)
		return
	if _pointer == id:
		if event.is_canceled() or (press and not event.is_pressed()):
			var drop := _grab and not event.is_canceled() and _available(point)
			_pointer = IDLE_POINTER
			_grab = false
			if drop:
				invoked.emit("RELEASE")
			queue_redraw()
		else:
			_steer(point)
		get_viewport().set_input_as_handled()
		return
	if press and event.is_pressed() and not event.is_canceled() and _pointer == IDLE_POINTER \
			and _armed.is_empty() and _available(point):
		_pointer = id
		_grab = point.distance_to(_hook) <= 26.0 * _unit or _pickup.has_point(point)
		_origin = point
		_initial = _controls
		_steer(point)
		get_viewport().set_input_as_handled()
		return
	super._input(event)


func _available(point: Vector2, allow_visor := false) -> bool:
	if not Rect2(Vector2.ZERO, _area).has_point(point) or (not allow_visor and _visor.get_rect().has_point(point)):
		return false
	for spec: Dictionary in _specs.values():
		if spec.rect.has_point(point):
			return false
	return true


func _steer(point: Vector2) -> void:
	# Off-rig taps select both motor targets without a sustained drag.
	if not _grab:
		aimed.emit(point * _field_scale - _field_offset - Vector2(0, _beam_origin_y))
		return
	var motion := (point - _origin) * _field_scale
	var x := _initial.x + motion.x
	var y := _initial.y + (motion.y if absf(point.y - _origin.y) > 4 * _unit else 0.0)
	aimed.emit(Vector2(x, y))


func _keyboard(event: InputEventKey, live: bool) -> bool:
	var code := event.keycode
	if event.pressed and (event.alt_pressed or event.meta_pressed or event.ctrl_pressed):
		return false
	if event.pressed and not event.echo:
		if code in [KEY_P, KEY_ESCAPE] and (live or _screen() == "paused"):
			invoked.emit("PAUSE" if live else "RESUME")
			return true
		if code == KEY_R and (live or _screen() in ["death", "lesson_fall"]):
			invoked.emit("RETRY")
			return true
		if code == KEY_ESCAPE and _screen() in ["settings", "levels"]:
			invoked.emit("BACK")
			return true
	if not live:
		return false
	if code == KEY_SPACE:
		var source := Vector3i(Source.KEY, event.device, code)
		if not event.pressed or event.is_canceled():
			if _space == source:
				_space = IDLE_POINTER
				if not event.is_canceled() and _view.get("hooked", false):
					invoked.emit("RELEASE")
		elif not event.echo and _space == IDLE_POINTER and _armed.is_empty():
			if _view.get("hands_free", false) and not conducting():
				_space = source
				invoked.emit("BEAT")
			elif _view.get("hooked", false):
				_space = source
		return true
	if not KEYS.has(code):
		return false
	if event.echo or not _view.get("hooked", false):
		return true
	var command: String = KEYS[code]
	var x_axis := command in ["LEFT", "RIGHT"]
	if event.pressed:
		_held[code] = command
		invoked.emit(command)
	elif _held.erase(code):
		var held := "STOP_X" if x_axis else "STOP_Y"
		for item: String in _held.values():
			if (item in ["LEFT", "RIGHT"]) == x_axis:
				held = item
		invoked.emit(held)
	return true
