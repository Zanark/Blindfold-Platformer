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
			or _view.get("offers") != view.get("offers") \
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
	data["shields"] = _shields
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
	_bubble = Rect2()
	_bubble_text = ""
	_tip = Vector2.ZERO
	_score = Rect2()
	_shields = Rect2()
	_ticks.clear()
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
						_subtitle(safe, _line("subtitle"))
			"levels": _map(safe)
			"settings": _settings_ui(safe)
			"ready", "running": _playing(safe)
			"paused": _pause_ui(safe)
			"death": _loss(safe)
			"lesson_done", "lesson_fall", "clear", "end": _result_ui(safe)
			"draft": _draft(safe)
			"sleep": _row(safe, [["MENU", "Wake up"]])
			"tuning": _subtitle(safe, "Milo is picking the next beat...")
			"unavailable":
				_subtitle(safe, "No safe route this time. Lives unchanged.", TARGET + GAP)
				_row(safe, [["REMIX", "Remix"], ["MENU", "Menu"]])
			"loading": _subtitle(safe, "Opening the bedroom…")
	accessibility_name = _title
	_apply_buttons(refocus)
	if _specs.has("PAUSE") and not _buttons.PAUSE.has_meta("draw_icon"):
		var pause: Button = _buttons.PAUSE
		pause.draw.connect(_pause_icon.bind(pause))
		pause.set_meta("draw_icon", true)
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
	_key("PAUSE", "", pause, "normal", true, "Pause")
	if _view.practice:
		var hint := Rect2(rect.end.x + 10, rect.position.y, safe.end.x - rect.end.x - 10, rect.size.y)
		if tall and safe.size.y >= 1.55 * safe.size.x:
			hint = _slice(safe, 0, 108)
			hint.size.x = pause.position.x - GAP - safe.position.x
		else:
			hint = _bottom(hint, minf(100, maxf(60, hint.size.y)))
		_fill(hint, DARK)
		_text(_view.lesson_hint, hint.grow(-6), 15, PAPER, true, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		if _view.endless:
			var tag := Rect2(safe.position, Vector2(95, 28))
			_fill(tag, DARK)
			_text("Mix %d" % (_view.score + 1), tag, 15, GOLD, false, HORIZONTAL_ALIGNMENT_CENTER)
			_shields = _physical(Rect2(pause.position + Vector2(-70, 4), Vector2(30, 18)))
			var count := clampi(_view.get("shields", 0), 0, 3)
			_paint.append(_shield_count.bind(count))
			accessibility_description = "Mix %d. %d lives. %d shields." % [_view.score + 1, _view.lives, count]
		for i in 3:
			var x := pause.position.x - 14 - 9 * (2 - i)
			var indicator := Rect2(x, pause.position.y + 7, 6, 12)
			_fill(indicator.grow(1), INK)
			_fill(indicator, GOLD if i < _view.lives else LINE)
	var paired: bool = _view.get("paired", false)
	if int(_view.floors) > 1 and (not _view.practice or paired):
		for i in int(_view.floors):
			var cell := Vector2(i % 2 - 1, i >> 1) if paired else Vector2(0, i)
			var tick := Rect2(Vector2(safe.end.x - 6, pause.end.y + 11) + cell * 10, Vector2(6, 6))
			_ticks.append(_physical(tick))
			_fill(tick, MINT if i <= _view.floor_index else INK)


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
	var heading := "Mix %d    /    Best %d" % [_view.score + 1, _view.best] if _view.endless else _title
	_text(heading, _slice(inner, 0, 28), 20, PAPER, false, HORIZONTAL_ALIGNMENT_CENTER)
	var track := _line("song")
	if not _line("act").is_empty():
		track = _line("act") + "  /  " + track
	_text(track, _slice(inner, 28, 21), 14, GOLD, false, HORIZONTAL_ALIGNMENT_CENTER)
	_text(_line("trick", _line("lesson_hint")), _slice(inner, 52, 37), 14, PAPER, true, HORIZONTAL_ALIGNMENT_CENTER)
	var keys := _bottom(inner, TARGET * 2 + GAP)
	var info := _slice(inner, 89, keys.position.y - inner.position.y - 89)
	if powers.is_empty() or info.size.y >= 54:
		_text("After drop: tap on beat or hold to hurry", _slice(info, 0, 20), 13, MINT, false, HORIZONTAL_ALIGNMENT_CENTER)
		info = _slice(info, 22, info.size.y - 22)
	if not powers.is_empty():
		_text(powers, info, 12, GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
		accessibility_description = powers
	_key("RESUME", "Resume", _cell(keys, 2, 2, 0), "primary")
	_key("SETTINGS", "Settings", _cell(keys, 2, 2, 1))
	_key("RETRY", "Retry", _cell(keys, 2, 2, 2))
	_key("MENU", "Menu", _cell(keys, 2, 2, 3))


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
	var speaker := _line("speaker", "kai")
	var pad := SPEECH_PAD * _unit
	var right := safe.end.x if film else kai.x - 22 * _unit
	if not film and safe.size.y < 320 * _unit and milo.x > right - 36 * _unit:
		right = minf(right, milo.x - 16 * _unit)
	var limit := minf((210 if film else 188) * _unit, right - safe.position.x - 2 * pad.x)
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


func _balloon(film: bool) -> void:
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
	if film:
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


func _subtitle(safe: Rect2, line: String, offset := 0.0) -> void:
	var box := _centered(safe, Vector2(564, safe.size.y))
	var strip := _bottom(box, 59 if box.size.x < 390 else 43)
	strip.position.y -= offset
	_fill(strip, DARK)
	_text(line, strip.grow(-5), 15, PAPER, true, HORIZONTAL_ALIGNMENT_CENTER)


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
