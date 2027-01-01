extends "res://ui/MachineHUD.gd"

signal aimed(point: Vector2)
signal dragged(point: Vector2)

const Feed = preload("res://ui/VisorFeed.gd")
const Rig = preload("res://simulation/TowerRig.gd")
const Difficulty = preload("res://campaign/Difficulty.gd")
const WORDMARK := preload("res://art/Title.svg")
const DARK := Color("#121d31eb")
const KEYS := {
	KEY_LEFT: "LEFT", KEY_A: "LEFT", KEY_RIGHT: "RIGHT", KEY_D: "RIGHT",
	KEY_UP: "UP", KEY_W: "UP", KEY_DOWN: "DOWN", KEY_S: "DOWN",
}
const IDLE_POINTER := Vector3i.ZERO
const TOUCH_SLOP := 8.0
const FEED_ASPECT := 1.74
const SPEECH_PAD := Vector2(12, 7)
const OUTTAKES := [
	"Kai: The floor missed its cue.",
	"Kai: Great jump. Wrong postcode.",
	"Kai: One step too many.",
	"Kai: That bridge looked longer from here.",
	"Kai: Right beat. Wrong street.",
	"Kai: That's one way to get downstairs.",
]

var _visor := Feed.new()
var _slot := Rect2()
var _runner := Rect2()
var _clearance := Rect2()
var _marquee := Rect2()
var _bubble := Rect2()
var _bubble_text := ""
var _tip := Vector2.ZERO
var _score := Rect2()
var _speech := TextParagraph.new()
var _counts := TextParagraph.new()
var _ticks: Array[Rect2] = []
var _life_ticks: Array[Rect2] = []
var _rescue_meter := Rect2()
var _shields := Rect2()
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
var _last_aim := Vector2.INF
var _aim_marker := Vector2.INF
var _lesson_marker := Vector2.INF
var _held: Dictionary = {}
var _space := IDLE_POINTER
var host_lifecycle := false


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	_visor.hide()
	add_child(_visor)
	if not host_lifecycle:
		get_window().focus_exited.connect(cancel)
	visibility_changed.connect(cancel)


func cancel() -> void:
	_cancel_press()
	_clear_pointer()
	_held.clear()
	_space = IDLE_POINTER


func _clear_pointer() -> void:
	_pointer = IDLE_POINTER
	_grab = false
	_last_aim = Vector2.INF
	_aim_marker = Vector2.INF
	queue_redraw()


func conducting() -> bool:
	return _view.get("hands_free", false) and (_pointer != IDLE_POINTER or _space != IDLE_POINTER)


func steering() -> bool:
	return _view.get("hooked", false) and (_pointer != IDLE_POINTER or not _held.is_empty())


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
			or _view.get("offers") != view.get("offers") \
			or (_screen() in ["ready", "running"] and view.get("screen") not in ["ready", "running"]) \
			or _view.get("station_token") != view.get("station_token"):
		cancel()
	super.present(view)


func geometry() -> Dictionary:
	var data := super.geometry()
	data["wordmark"] = _marquee
	data["bubble"] = _bubble
	data["bubble_text"] = _bubble_text
	data["bubble_tip"] = _tip
	data["score"] = _score
	data["ticks"] = _ticks.duplicate()
	data["life_ticks"] = _life_ticks.duplicate()
	data["rescue_meter"] = _rescue_meter
	data["shields"] = _shields
	data["visor"] = _visor.get_rect() if _visor.visible else Rect2()
	data["beam"] = _beam
	data["pickup"] = _pickup
	data["hook"] = _hook
	data["runner"] = _runner
	data["clearance"] = _clearance
	data["slot"] = _slot
	data["grab"] = _grab
	data["aim_marker"] = _aim_marker
	data["lesson_marker"] = _lesson_marker
	return data


func accessible_targets() -> Array[Dictionary]:
	var targets: Array[Dictionary] = []
	for spec: Dictionary in _specs.values():
		var box: Rect2 = spec.rect
		if spec.enabled:
			targets.append({"label": spec.accessible, "x": box.position.x / _area.x,
				"y": box.position.y / _area.y, "width": box.size.x / _area.x, "height": box.size.y / _area.y})
	return targets


func _refresh(refocus: bool) -> void:
	_paint.clear()
	_specs.clear()
	_primary = ""
	_visor.hide()
	_marquee = Rect2()
	_bubble = Rect2()
	_bubble_text = ""
	_tip = Vector2.ZERO
	_score = Rect2()
	_lesson_marker = Vector2.INF
	_rescue_meter = Rect2()
	_shields = Rect2()
	_ticks.clear()
	_life_ticks.clear()
	_title = _line("title", "Blindfold Platformer")
	accessibility_description = "Your brother plays VR. You build his way home." if _screen() == "menu" \
		else _line("subtitle", _line("lesson_hint"))
	var area := _canvas()
	if area.has_area():
		var margin := clampf(floorf(minf(area.size.x, area.size.y) * 0.035), 8, 24)
		var safe := area.grow(-margin)
		match _screen():
			"menu": _menu(safe)
			"moving":
				if _view.get("skip", false):
					_key("SKIP", "Skip", Rect2(safe.end.x - 70, safe.position.y, 70, TARGET))
				if not _line("subtitle").is_empty():
					if _line("speaker") in ["kai", "milo"]:
						_dialogue(_physical(safe), _line("subtitle"))
					else:
						_notice(safe, _line("subtitle"))
			"levels": _map(safe)
			"settings": _settings_ui(safe)
			"ready", "running": _playing(safe)
			"rescue":
				var pause := _pause_key(safe)
				_play_status(safe, pause)
				if _view.get("practice", false):
					_play_note(safe, pause, _line("subtitle"))
				else:
					_dialogue(_physical(safe), _line("subtitle"))
			"paused": _pause_ui(safe)
			"death": _loss(safe)
			"lesson_done", "lesson_fall", "clear", "end": _result_ui(safe)
			"draft": _draft(safe)
			"sleep": _row(safe, [["MENU", "Wake up"]])
			"tuning": _notice(safe, "Milo is picking the next beat...")
			"unavailable":
				_notice(safe, "No safe route this time. Lives unchanged.")
				_row(safe, [["REMIX", "Remix"], ["MENU", "Menu"]])
			"loading": _notice(safe, "Opening the bedroom…")
	accessibility_name = _title
	_apply_buttons(refocus)
	if not host_lifecycle and _specs.has("PAUSE") and not _buttons.PAUSE.has_meta("draw_icon"):
		var pause: Button = _buttons.PAUSE
		pause.draw.connect(_pause_icon.bind(pause))
		pause.set_meta("draw_icon", true)
	queue_redraw()


func _menu(safe: Rect2) -> void:
	var height := safe.size.y * (0.25 if safe.size.aspect() >= 1.25 else 0.21)
	var box := _physical(_contain(_slice(safe, 0, maxf(height, 74)), WORDMARK.get_size()))
	_marquee = Rect2(box.position.round(), box.size.round())
	_paint.append(draw_texture_rect.bind(WORDMARK, _marquee, false))
	if _view.get("yt_endless", false):
		_endless_menu(safe)
		return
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
	var demo := _centered(_bottom(safe, TARGET), Vector2(216, TARGET))
	demo.position.y -= rows * (TARGET + GAP)
	_key("RIDE_PRACTICE", "Crane & ledge practice", demo)
	if not _line("save_status").is_empty() and _view.get("unconfirmed", false):
		var below := _marquee.end.y / _unit - safe.position.y + GAP
		_notice(_slice(safe, below, safe.size.y - below), _view.save_status)


func _endless_menu(safe: Rect2) -> void:
	var nav := _centered(_bottom(safe, TARGET), Vector2(456, TARGET))
	var difficulty := _line("difficulty", Difficulty.NORMAL)
	var tight := nav.size.x < 360.0
	_key("ENDLESS", "Play\nEndless" if tight else "Play Endless", _cell(nav, 3, 1, 0), "primary",
		true, "Play Endless")
	_key("DIFFICULTY", "Difficulty\n" + difficulty if tight else "Difficulty: " + difficulty,
		_cell(nav, 3, 1, 1), "normal", true, "Difficulty: " + difficulty)
	_key("SETTINGS", "Settings", _cell(nav, 3, 1, 2))
	var text := "Best: %d mixes" % int(_view.get("best", 0))
	if _view.get("unconfirmed", false):
		text += "  /  " + _line("save_status")
	var ledge := Rect2(nav.position - Vector2(0, 58), Vector2(nav.size.x, 54))
	var guide := "Move the crane. Milo can ride the beam before you drop it."
	if nav.size.x < 300.0:
		guide = "Move the crane. Milo can ride the beam."
	_text(guide, ledge, 13, PAPER,
		true, HORIZONTAL_ALIGNMENT_CENTER, 2)
	_text(text, Rect2(nav.position - Vector2(0, 29), Vector2(nav.size.x, 22)), 12, MINT,
		false, HORIZONTAL_ALIGNMENT_CENTER, 2)


func _settings_ui(safe: Rect2) -> void:
	_title = "Settings"
	var difficulty := bool(_view.get("allow_difficulty", false))
	var box := _centered(safe, Vector2(438, 376 if difficulty else 320))
	_fill(box, DARK)
	var inner := box.grow(-8)
	var nav := _bottom(inner, TARGET)
	var stacked := difficulty and inner.size.y >= 5 * (TARGET + GAP)
	var pad := clampf(inner.size.y - (5 if stacked else 4) * (TARGET + GAP), 0, 42)
	if pad >= 20:
		_text("Settings", _slice(inner, 0, pad), 22, PAPER, false, HORIZONTAL_ALIGNMENT_CENTER)
	var buttons := _slice(inner, pad + GAP, TARGET * 3 + 2 * GAP)
	var hosted := bool(_view.get("hosted", false))
	var sound := "Host" if hosted else ("Off" if _view.get("muted", false) else "On")
	_key("MUSIC", "Music: %d%%" % int(_view.get("music", 100)), _cell(buttons, 2, 3, 0))
	_key("EFFECTS", "Effects: %d%%" % int(_view.get("effects", 100)), _cell(buttons, 2, 3, 1))
	var youtube := bool(_view.get("yt_endless", false))
	if not youtube:
		_key("SOUND", "Sound: " + sound, _cell(buttons, 2, 3, 2), "normal", not hosted)
	_key("CRT", "CRT: " + ("On" if _view.get("crt", true) else "Off"), _cell(buttons, 2, 3, 2 if youtube else 3))
	_key("PACE", "Pace: %d%%" % int(_view.get("pace", 100)), _cell(buttons, 2, 3, 3 if youtube else 4))
	var motion := _cell(buttons, 2, 3, 5)
	if youtube:
		motion = Rect2(Vector2(buttons.position.x, motion.position.y), Vector2(buttons.size.x, motion.size.y))
	_key("MOTION", "Motion: " + _line("motion", "system").capitalize(), motion)
	var room := nav.position.y - buttons.end.y - (TARGET + GAP if stacked else 0.0)
	if room > 17:
		_text(_receipt(), Rect2(inner.position.x, buttons.end.y + 2, inner.size.x, room - 2),
			12, MINT, false, HORIZONTAL_ALIGNMENT_CENTER)
	if difficulty:
		var mode := _line("difficulty", Difficulty.NORMAL)
		var label := "Difficulty: " + mode
		var choice := Rect2(nav.position - Vector2(0, TARGET + GAP), nav.size) if stacked else _cell(nav, 2, 1, 0)
		_key("DIFFICULTY", label if stacked else "Difficulty\n" + mode, choice, "normal", true, label)
		if not stacked:
			nav = _cell(nav, 2, 1, 1)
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
	var pause := _pause_key(safe)
	_play_status(safe, pause)
	var practice := bool(_view.get("practice", false))
	if practice:
		_play_note(safe, pause, _line("lesson_hint"))
		if _view.has("crane_hint"):
			_lesson_marker = _view.crane_hint * _area
	var paired: bool = _view.get("paired", false)
	var floors := int(_view.get("floors", 1))
	if floors > 1 and (not practice or paired):
		for i in floors:
			var cell := Vector2(i % 2 - 1, i >> 1) if paired else Vector2(0, i)
			var tick := Rect2(Vector2(safe.end.x - 6, pause.end.y + 11) + cell * 10, Vector2(6, 6))
			_ticks.append(_physical(tick))
			_fill(tick, MINT if i <= int(_view.get("floor_index", 0)) else INK)


func _pause_key(safe: Rect2) -> Rect2:
	var width := 60.0 if host_lifecycle else TARGET
	var pause := Rect2(safe.end.x - width, safe.position.y, width, TARGET)
	_key("PAUSE", "Pause" if host_lifecycle else "", pause, "normal", true, "Pause")
	return pause


func _play_note(safe: Rect2, pause: Rect2, line: String) -> void:
	var right := pause.position.x
	for badge: Rect2 in [_rescue_meter, _shields, _life_ticks.front() if not _life_ticks.is_empty() else Rect2()]:
		if badge.has_area():
			right = minf(right, badge.position.x / _unit)
	var width := minf(260, right - GAP - safe.position.x)
	_text(line, Rect2(safe.position, Vector2(width, 76)), 13, PAPER, true, HORIZONTAL_ALIGNMENT_LEFT, 2)


func _play_status(safe: Rect2, pause: Rect2) -> void:
	var detail := PackedStringArray()
	if not accessibility_description.is_empty():
		detail.append(accessibility_description)
	var mode := _line("difficulty", Difficulty.NORMAL)
	if _view.has("difficulty"):
		detail.append("Difficulty: %s." % mode)
	if _view.get("endless", false):
		var mix := int(_view.get("score", 0)) + 1
		var tag := Rect2(safe.position, Vector2(95, 28))
		_fill(tag, DARK)
		_text("Mix %d" % mix, tag, 15, GOLD, false, HORIZONTAL_ALIGNMENT_CENTER)
		detail.append("Mix %d." % mix)
	var right := pause.position.x - 5
	var row := pause.position.y + 4
	if _view.has("lives") and _view.get("show_lives", mode != Difficulty.EASY):
		var lives := maxi(0, int(_view.get("lives", 0)))
		for i in 3:
			var x := pause.position.x - 14 - 9 * (2 - i)
			var indicator := Rect2(x, pause.position.y + 7, 6, 12)
			_life_ticks.append(_physical(indicator))
			_fill(indicator.grow(1), INK)
			_fill(indicator, GOLD if i < lives else LINE)
		right = pause.position.x - 38
		detail.append("%d %s." % [lives, "life" if lives == 1 else "lives"])
	var rescues := int(_view.get("rescues", -2))
	if mode != Difficulty.HARD and rescues >= -1:
		_rescue_meter = _physical(Rect2(right - 28, row, 28, 20))
		_paint.append(_rescue_count.bind(rescues))
		right -= 33
		if rescues == -1:
			detail.append("Unlimited crane rescues.")
		else:
			detail.append("%d crane %s left." % [rescues, "rescue" if rescues == 1 else "rescues"])
	if _view.get("endless", false) and _view.has("shields"):
		_shields = _physical(Rect2(right - 30, row, 30, 18))
		var count := clampi(_view.shields, 0, 3)
		_paint.append(_shield_count.bind(count))
		detail.append("%d shields." % count)
	accessibility_description = " ".join(detail)


func _rescue_count(count: int) -> void:
	var center := _rescue_meter.position + Vector2(7, 10) * _unit
	var hook := PackedVector2Array()
	for point: Vector2 in [Vector2(0, -6), Vector2(0, -1), Vector2(-3, 2), Vector2(-3, 4),
			Vector2(-1, 6), Vector2(2, 6), Vector2(4, 4), Vector2(4, 2)]:
		hook.append(center + point * _unit)
	draw_polyline(hook, INK, 4.5 * _unit, true)
	draw_polyline(hook, MINT if count != 0 else SOFT, 2 * _unit, true)
	_outlined("∞" if count == -1 else str(count), center + Vector2(12, 0) * _unit, 13, PAPER)


func _shield_count(count: int) -> void:
	var p := _shields.position + Vector2(8, 9) * _unit
	var shield := PackedVector2Array()
	for corner: Vector2 in [Vector2(0, -7), Vector2(6, -5), Vector2(5, 3),
			Vector2(0, 7), Vector2(-5, 3), Vector2(-6, -5)]:
		shield.append(p + corner * _unit)
	draw_colored_polygon(shield, MINT if count else SOFT)
	shield.append(shield[0])
	draw_polyline(shield, INK, 1.5 * _unit, true)
	_outlined(str(count), _shields.get_center() + Vector2(7, 0) * _unit, 13, PAPER)


func _outlined(line: String, center: Vector2, size_px: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	var px := maxi(1, roundi(size_px * _unit))
	var extent := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	var baseline := (center - extent * 0.5 + Vector2(0, font.get_ascent(px))).round()
	draw_string_outline(font, baseline, line, HORIZONTAL_ALIGNMENT_LEFT, -1, px, maxi(1, roundi(3 * _unit)), INK)
	draw_string(font, baseline, line, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _pause_ui(safe: Rect2) -> void:
	var powers := _line("powers")
	var box := _centered(safe, Vector2(406, 246 if powers.is_empty() else 286))
	_fill(box, DARK)
	var inner := box.grow(-10)
	var heading := "Mix %d    /    Best %d" % [int(_view.get("score", 0)) + 1, int(_view.get("best", 0))] \
		if _view.get("endless", false) else _title
	_text(heading, _slice(inner, 0, 28), 20, PAPER, false, HORIZONTAL_ALIGNMENT_CENTER)
	var track := _line("song")
	if not _line("act").is_empty():
		track = _line("act") + "  /  " + track
	_text(track, _slice(inner, 28, 21), 14, GOLD, false, HORIZONTAL_ALIGNMENT_CENTER)
	var retry := bool(_view.get("retry_allowed", true))
	var note := _line("trick", _line("lesson_hint")) if retry else _line("subtitle")
	_text(note, _slice(inner, 52, 37), 14, PAPER, true, HORIZONTAL_ALIGNMENT_CENTER)
	var keys := _bottom(inner, TARGET * 2 + GAP)
	var info := _slice(inner, 89, keys.position.y - inner.position.y - 89)
	if retry and (powers.is_empty() or info.size.y >= 54):
		_text("After drop: tap on beat or hold to hurry", _slice(info, 0, 20), 13, MINT, false, HORIZONTAL_ALIGNMENT_CENTER)
		info = _slice(info, 22, info.size.y - 22)
	if not powers.is_empty():
		_text(powers, info, 12, GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
		accessibility_description = powers if retry or note.is_empty() else note + " " + powers
	_key("RESUME", "Resume", _cell(keys, 2, 2, 0), "primary")
	_key("SETTINGS", "Settings", _cell(keys, 2, 2, 1))
	if retry:
		_key("RETRY", "Retry", _cell(keys, 2, 2, 2))
	_key("MENU", "Menu", _cell(keys, 2, 2, 3) if retry else _bottom(keys, TARGET))


func _result_ui(safe: Rect2) -> void:
	var line := _line("lesson_result")
	var tally := ""
	if _screen() in ["clear", "end"]:
		line = _line("subtitle")
		if _view.endless:
			tally = "%d cleared" % _view.score
			line = line.trim_prefix(tally + "   /   ")
	if _view.get("bars", 0) > 0 or _view.get("played", false):
		var duets := "Duets %d/%d" % [_view.bars, _view.floors]
		if _view.endless:
			tally += "   ·   %s\nRun %d   ·   Best %d" % [duets, _view.run_duets, _view.best_duets]
		else:
			var separator := "\n" if _screen() == "end" and safe.size.x < 400 else "   ·   "
			tally = "%s%sBest %d/%d" % [duets, separator, _view.record, _view.floors]
	accessibility_description = line if tally.is_empty() else line + "\n" + tally
	if not tally.is_empty():
		_counter(_physical(safe), tally)
	_dialogue(_physical(safe), line)


func _counter(safe: Rect2, tally: String) -> void:
	var edge := maxi(1, roundi(3 * _unit))
	_counts.clear()
	_counts.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_counts.width = -1
	_counts.add_string(tally, ThemeDB.fallback_font, maxi(1, roundi(12 * _unit)))
	var extent := _counts.get_size().ceil()
	_counts.width = extent.x
	var origin := Vector2(safe.end.x - extent.x - edge, safe.position.y + edge).round()
	_score = Rect2(origin, extent).grow(edge)
	_paint.append(func() -> void:
		_counts.draw_outline(get_canvas_item(), origin, edge, INK)
		_counts.draw(get_canvas_item(), origin, MINT))


func _dialogue(safe: Rect2, line: String) -> void:
	if line.is_empty():
		return
	var kai: Vector2 = _view.get("kai", Vector2(0.81, 0.25)) * _area
	var milo: Vector2 = _view.get("milo", Vector2(0.5, 0.62)) * _area
	var film := _screen() in ["moving", "end"]
	var rescue := _screen() == "rescue"
	var speaker := _line("speaker", "kai")
	var pad := SPEECH_PAD * _unit
	var right := safe.end.x if film else kai.x - 22 * _unit
	if not film and not rescue and safe.size.y < 320 * _unit and milo.x > right - 36 * _unit:
		right = minf(right, milo.x - 16 * _unit)
	var available := safe.size.x if rescue else right - safe.position.x
	var limit := minf((148 if rescue else (210 if film else 188)) * _unit, available - 2 * pad.x)
	var prefix := speaker.capitalize() + ": "
	if film and not line.begins_with(prefix):
		accessibility_description = prefix + accessibility_description
	_bubble_text = line.trim_prefix(prefix)
	_speech.clear()
	_speech.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND \
		| TextServer.BREAK_ADAPTIVE | TextServer.BREAK_TRIM_EDGE_SPACES
	_speech.width = floorf(limit)
	_speech.add_string(_bubble_text, ThemeDB.fallback_font, maxi(1, roundi(13 * _unit)))
	var extent := _speech.get_size().ceil() + 2 * pad
	if rescue:
		_rescue_dialogue(safe, kai, milo, extent)
		return
	var at := Vector2(right - extent.x, kai.y - extent.y * 0.5)
	if film:
		# Only the bedroom camera supplies two face anchors. Keep the tail on the
		# speaker's side even as the camera closes in on the joined hands.
		var face := milo if speaker == "milo" else kai
		var scale := minf(_area.x, _area.y)
		var reserve := scale * 0.08
		var offset := 14 * _unit
		at.x = clampf(face.x - extent.x * 0.55, safe.position.x, right - extent.x)
		at.y = minf(kai.y, milo.y) - reserve - offset - extent.y
		_tip = Vector2(face.x, face.y - reserve)
		var blocker: Rect2 = _specs.SKIP.rect if _specs.has("SKIP") else _score
		var space := Rect2(at, extent).expand(_tip).grow(GAP * _unit)
		if at.y < 3 * _unit or (blocker.has_area() and space.intersects(blocker)):
			at.y = minf(maxf(kai.y, milo.y) + scale * 0.40 + offset, safe.end.y - extent.y)
			_tip.y = at.y - offset
	else:
		var ceiling := safe.position.y
		# The last tower ride reframes the deck. Reserve the walker's upper body too.
		var bottom := lerpf(kai.y, milo.y, 0.42)
		if _score.has_area() and right > _score.position.x - GAP * _unit:
			var below := _score.end.y + GAP * _unit
			var left := _score.position.x - GAP * _unit - extent.x
			if below + extent.y > bottom and left >= safe.position.x:
				at.x = left
			else:
				ceiling = below
		at.y = maxf(ceiling, minf(at.y, bottom - extent.y))
		_tip = kai + Vector2(-4, 3) * _unit
	_bubble = Rect2(at.round(), extent)
	_paint.append(_balloon.bind(film))


func _rescue_dialogue(safe: Rect2, kai: Vector2, milo: Vector2, extent: Vector2) -> void:
	var pause: Rect2 = _specs.PAUSE.rect
	var above := Vector2(clampf(kai.x - extent.x * 0.66, safe.position.x, safe.end.x - extent.x),
		kai.y - 28 * _unit - extent.y)
	var beside := Vector2(kai.x - 18 * _unit - extent.x,
		clampf(kai.y - extent.y * 0.5, safe.position.y, safe.end.y - extent.y))
	var controls: Array[Rect2] = [pause, _rescue_meter, _shields]
	controls.append_array(_life_ticks)
	for at: Vector2 in [above, beside]:
		var tip := kai - Vector2(3, 6) * _unit if at == above else kai + Vector2(-4, 3) * _unit
		var box := Rect2(at.round(), extent)
		var space := box.expand(tip)
		if safe.encloses(space) and not box.grow(4 * _unit).has_point(milo) \
				and not controls.any(func(control: Rect2) -> bool: return space.intersects(control)):
			_bubble = box
			_tip = tip
			_paint.append(_balloon.bind(at == above))
			return
	_bubble_text = ""
	_play_note(Rect2(safe.position / _unit, safe.size / _unit),
		Rect2(pause.position / _unit, pause.size / _unit), _line("subtitle"))


func _balloon(vertical_tail: bool) -> void:
	var rim := maxi(1, roundi(2 * _unit))
	var paper := StyleBoxFlat.new()
	paper.bg_color = PAPER
	paper.border_color = INK
	paper.set_border_width_all(rim)
	paper.set_corner_radius_all(roundi(9 * _unit))
	paper.shadow_color = Color(WELL, 0.36)
	paper.shadow_size = roundi(2 * _unit)
	paper.shadow_offset = Vector2(0, 2) * _unit
	draw_style_box(paper, _bubble)
	var join := _bubble.get_center()
	var span := Vector2(0, 6) * _unit
	if vertical_tail:
		join.x = clampf(_tip.x - 12 * _unit, _bubble.position.x + 15 * _unit, _bubble.end.x - 15 * _unit)
		join.y = _bubble.end.y - rim if _tip.y > join.y else _bubble.position.y + rim
		span = Vector2(6, 0) * _unit
	else:
		join.x = _bubble.end.x - rim
		join.y = clampf(_tip.y - 6 * _unit, _bubble.position.y + 15 * _unit, _bubble.end.y - 15 * _unit)
	var tail := PackedVector2Array([join - span, _tip, join + span])
	draw_colored_polygon(tail, PAPER)
	draw_polyline(tail, INK, rim, true)
	_speech.draw(get_canvas_item(), (_bubble.position + SPEECH_PAD * _unit).round(), INK)


func _loss(safe: Rect2) -> void:
	var quip: String = OUTTAKES[(_view.index + 3 - _view.lives) % OUTTAKES.size()]
	if _view.get("bridge_left", false):
		quip = "Kai: At least the beam landed."
	if _view.endless:
		quip = "Mixes %d  /  Best %d     Duets %d" % [_view.score, _view.best, _view.run_duets]
	accessibility_description = quip
	_text(quip, _slice(safe, safe.size.y * 0.75, 44), 14, INK, true, HORIZONTAL_ALIGNMENT_CENTER)


func _row(safe: Rect2, items: Array, offset := 0.0, maximum := 458.0) -> void:
	var box := _centered(safe, Vector2(minf(maximum, items.size() * 156), safe.size.y))
	var row := _bottom(box, TARGET)
	row.position.y -= offset
	for i in items.size():
		_key(items[i][0], items[i][1], _cell(row, items.size(), 1, i), "primary" if i == 0 else "normal")


func _notice(safe: Rect2, line: String) -> void:
	accessibility_description = line
	var top := _centered(_slice(safe, 0, minf(56, safe.size.y)), Vector2(420, 56))
	_text(line, top, 14, PAPER, true, HORIZONTAL_ALIGNMENT_CENTER, 2)


func _draft(safe: Rect2) -> void:
	if not _view.get("endless", false):
		return
	var offers: Array = _view.offers
	_title = "Choose an upgrade"
	var across := safe.size.x >= offers.size() * (208 + GAP) - GAP
	var columns := offers.size() if across else 1
	var rows := 1 if across else offers.size()
	var width := columns * (222 + GAP) - GAP if across else 306.0
	var height := (90 if across else 74) * rows + GAP * (rows - 1)
	var box := _centered(safe, Vector2(width, height + 30))
	_paint.append(_outlined.bind(_title, _physical(_slice(box, 0, 22)).get_center(), 16, PAPER))
	var cards := _slice(box, 30, box.size.y - 30)
	for i in offers.size():
		var offer: Dictionary = offers[i]
		var action := "PICK_%d" % i
		var rect := _cell(cards, columns, rows, i)
		var label := "%s, rank %d of 3. %s" % [offer.name, offer.rank, offer.description]
		_key(action, "", rect, "upgrade", true, label)
		var button := _button(action)
		var inner := Rect2(12, 5, rect.size.x - 24, rect.size.y - 12)
		var header := _slice(inner, 0, 20 if inner.size.y < 60 else 26)
		header.size.x -= 44
		var rank := Rect2(header.end.x + 4, header.position.y, 40, header.size.y)
		var effect := _slice(inner, header.size.y, inner.size.y - header.size.y)
		_card_label(button, "Title", offer.name, header, 14 if header.size.y < 24 else 15, GOLD)
		_card_label(button, "Rank", "%d / 3" % offer.rank, rank, 12, MINT)
		_card_label(button, "Effect", offer.description, effect, 12 if effect.size.y < 40 else 13, PAPER)


func _style_button(button: Button, tone: String, extent: Vector2) -> void:
	if tone != "upgrade":
		super._style_button(button, tone, extent)
		return
	if button.get_meta("upgrade_scale", 0.0) == _unit:
		return
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var frame := StyleBoxFlat.new()
		frame.set_corner_radius_all(roundi(10 * _unit))
		frame.set_border_width_all(maxi(1, roundi((2 if state == "focus" else 1) * _unit)))
		frame.border_color = GOLD if state == "focus" else Color("#8199ae")
		frame.draw_center = state != "focus"
		frame.bg_color = DARK
		if state == "hover":
			frame.bg_color = Color("#283853")
		elif state in ["pressed", "hover_pressed"]:
			frame.bg_color = Color("#215354")
		button.add_theme_stylebox_override(state, frame)
	button.set_meta("upgrade_scale", _unit)


func _card_label(button: Button, field: String, text: String, rect: Rect2, css_size: int, color: Color) -> void:
	var label := button.get_node_or_null(field) as Label
	if label == null:
		label = Label.new()
		label.name = field
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.clip_text = true
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_color", color)
		if field == "Effect":
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		elif field == "Rank":
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		button.add_child(label)
	var area := _physical(rect)
	var px := maxi(1, roundi(css_size * _unit))
	var font := label.get_theme_font("font")
	while field == "Title" and px > 10 * _unit \
			and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > area.size.x:
		px -= 1
	label.add_theme_font_size_override("font_size", px)
	label.text = text
	label.update_minimum_size()
	label.position = area.position
	label.size = area.size


func _pause_icon(button: Button) -> void:
	var p := button.size * 0.5 - Vector2(0, 1) * _unit
	for x in [-8, 3]:
		button.draw_rect(Rect2(p + Vector2(x, -9) * _unit, Vector2(5, 18) * _unit), PAPER)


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
	if _aim_marker.is_finite():
		draw_arc(_aim_marker, 6 * _unit, 0, TAU, 20, INK, 4 * _unit, true)
		draw_arc(_aim_marker, 6 * _unit, 0, TAU, 20, PAPER, 1.5 * _unit, true)
		draw_circle(_aim_marker, 1.5 * _unit, PAPER, true, -1, true)
	if _lesson_marker.is_finite():
		draw_arc(_lesson_marker, 10 * _unit, 0, TAU, 24, INK, 4 * _unit, true)
		draw_arc(_lesson_marker, 10 * _unit, 0, TAU, 24, PAPER, 2 * _unit, true)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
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
	if event.device == InputEvent.DEVICE_ID_EMULATION or \
			(event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT):
		return
	var id := Vector3i(Source.TOUCH, event.device, event.index) if touch \
		else Vector3i(Source.MOUSE, event.device, MOUSE_BUTTON_LEFT)
	var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
	var edge := event is InputEventScreenTouch or event is InputEventMouseButton
	var lost: bool = event.is_canceled() \
		or (event is InputEventMouseMotion and not (event.button_mask & MOUSE_BUTTON_MASK_LEFT))
	if free:
		# Like a piano key, the note sounds on contact. Lifting ends haste.
		if _pointer == id:
			if lost or (edge and not event.is_pressed()) or not _available(point, true):
				_clear_pointer()
			get_viewport().set_input_as_handled()
		elif edge and event.is_pressed() and not lost and not conducting() \
				and _armed.is_empty() and _available(point, true):
			_pointer = id
			invoked.emit("BEAT")
			get_viewport().set_input_as_handled()
		else:
			super._input(event)
		return
	if _pointer == id:
		if lost or not Rect2(Vector2.ZERO, _area).has_point(point):
			_clear_pointer()
		elif edge and not event.is_pressed():
			var available := _available(point)
			var drop := _grab and available
			if available:
				_steer(point)
			_clear_pointer()
			if drop:
				invoked.emit("RELEASE")
		elif not edge:
			_steer(point)
		get_viewport().set_input_as_handled()
		return
	if edge and event.is_pressed() and not lost and _pointer == IDLE_POINTER \
			and _space == IDLE_POINTER and _armed.is_empty() and _available(point):
		_pointer = id
		var slop := TOUCH_SLOP * _unit if touch else 0.0
		var practice_aim := _lesson_marker.is_finite() and point.distance_to(_lesson_marker) <= 24 * _unit
		_grab = not practice_aim \
			and (point.distance_to(_hook) <= 26.0 * _unit + slop or _pickup.grow(slop).has_point(point))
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
	var target := point * _field_scale - _field_offset - Vector2(0, _beam_origin_y)
	if not _grab and _lesson_marker.is_finite() and point.distance_to(_lesson_marker) <= 24 * _unit:
		target = _view.crane_target
	var direct := _grab and _pointer.x == Source.TOUCH
	if _grab:
		var motion := point - _origin
		if direct:
			# The small transition damps finger jitter but preserves exact larger drags.
			motion.y *= smoothstep(0.75, 2.5, absf(motion.y) / _unit)
			var marker := (point - Vector2(0, 28) * _unit).clamp(Vector2.ONE * 9 * _unit,
				_area - Vector2.ONE * 9 * _unit)
			_aim_marker = marker if _available(marker) else Vector2.INF
		elif absf(motion.y) <= 4 * _unit:
			motion.y = 0
		target = _initial + motion * _field_scale
		queue_redraw()
	if _last_aim.is_equal_approx(target):
		return
	# Keep the initial pickup on the same aim path as taps and mouse input.
	var moved := _last_aim.is_finite()
	_last_aim = target
	if moved and direct:
		dragged.emit(target)
	else:
		aimed.emit(target)


func _keyboard(event: InputEventKey, live: bool) -> bool:
	var code := event.keycode
	if event.pressed and (event.alt_pressed or event.meta_pressed or event.ctrl_pressed):
		return false
	if event.pressed and not event.echo:
		var pausable := live or _screen() == "rescue"
		if (code == KEY_P or (code == KEY_ESCAPE and not host_lifecycle)) and (pausable or _screen() == "paused"):
			invoked.emit("PAUSE" if pausable else "RESUME")
			return true
		if code == KEY_R and live:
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
		elif not event.echo and _space == IDLE_POINTER and _pointer == IDLE_POINTER and _armed.is_empty():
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
