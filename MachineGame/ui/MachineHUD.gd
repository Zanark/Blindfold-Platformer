extends Control

signal invoked(action: String)

const BOARD := Vector2(320, 180)
const TARGET := 48.0
const GAP := 8.0
const RIM := 8.0
const SEAM := 12.0
const ROOMS_PER_PAGE := 6
const GAME := "One Step Left"
const INK := Color("#171322")
const PANEL := Color("#2c2638")
const WELL := Color("#100e17")
const LINE := Color("#705565")
const PAPER := Color("#fff1d2")
const SOFT := Color("#d2bfc4")
const GOLD := Color("#ffd079")
const MINT := Color("#a9e5cc")
const CORAL := Color("#ffad94")
const CABINET := Color("#503638")
const TRIM := Color("#c58c69")
const FACES := {
	"normal": Color("#3d354d"), "primary": GOLD, "drive": Color("#30595b"),
	"brake": Color("#67404d"), "set": CORAL, "clear": Color("#356050"),
}
const PICTURE_SCREENS := ["story", "ready", "running", "gift", "paused", "miss", "clear", "end"]

enum Source { NONE, MOUSE, KEY, TOUCH }

var _area := Vector2.ZERO
var _ratio := 1.0
var _unit := 1.0
var _portrait := false
var _picture := Rect2()
var _bezel := Rect2()
var _head := Rect2()
var _rail := Rect2()
var _side := false
var _machine_columns := 4
var _key_height := TARGET
var _view := {"screen": "loading"}
var _title := GAME
var _primary := ""
var _paint: Array[Callable] = []
var _specs: Dictionary = {}
var _buttons: Dictionary = {}
var _style_cache: Dictionary = {}
var _art: Dictionary = {}
var _armed := ""
var _source := Vector3i.ZERO
var _native_source := Vector3i.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	get_window().focus_exited.connect(_cancel_press)
	visibility_changed.connect(_cancel_press)
	for id in ["wordmark", "home", "milo", "seven"]:
		var path := "res://assets/parcel/art/%s.png" % id
		if ResourceLoader.exists(path):
			_art[id] = load(path) as Texture2D
	_refresh(true)


func fit(area: Vector2, pixel_ratio: float, portrait: bool) -> Rect2:
	# The layout is in CSS pixels; Godot's controls and the returned picture use viewport pixels.
	var physical := area.max(Vector2.ZERO) if area.is_finite() else Vector2.ZERO
	var ratio := pixel_ratio if is_finite(pixel_ratio) and pixel_ratio > 0.0 else 1.0
	if physical == _area and ratio == _ratio and portrait == _portrait:
		return _physical(_picture)
	_cancel_press()
	_area = physical
	_ratio = ratio
	_portrait = portrait
	size = physical
	var css := physical / ratio
	var unit := ratio * minf(1.0, minf(css.x / 280.0, css.y / 260.0))
	if unit != _unit:
		_style_cache.clear()
		_unit = unit
	_picture = Rect2()
	if _unit > 0.0:
		_fit_picture(_canvas())
	if is_node_ready():
		_refresh(false)
	return _physical(_picture)


func present(view: Dictionary) -> void:
	if view == _view:
		return
	var screen_changed: bool = view.get("screen", "loading") != _screen()
	if screen_changed or view.get("id") != _view.get("id") \
			or view.get("station_token") != _view.get("station_token") \
			or view.get("page") != _view.get("page") or view.get("beat_index") != _view.get("beat_index"):
		_cancel_press()
	_view = view.duplicate(true)
	if is_node_ready():
		_refresh(screen_changed)


func geometry() -> Dictionary:
	var rectangles := {}
	var enabled := {}
	var focused := ""
	for action in _specs:
		var button: Button = _buttons[action]
		rectangles[action] = button.get_rect()
		enabled[action] = not button.disabled
		if button.has_focus():
			focused = action
	return {
		"stage": _physical(_picture), "buttons": rectangles, "title": _title,
		"screen": _screen(), "portrait": _portrait, "viewport": _area,
		"button_enabled": enabled, "focus": focused,
	}


func _fit_picture(canvas: Rect2) -> void:
	var content := _centered(canvas.grow(-SEAM), Vector2(1160, 660))
	var side_min := 410.0 if content.size.y < 276.0 else 520.0
	_side = content.size.x >= side_min and content.size.x > content.size.y * 1.14
	var rail_h := 0.0
	if _side:
		_machine_columns = 4 if content.size.x >= 740.0 else 2
		_key_height = 56.0 if _machine_columns == 4 else TARGET
		var rail_w := 296.0 if _machine_columns == 4 else 200.0
		var available := content.size - Vector2(rail_w + SEAM + 2.0 * RIM, 2.0 * RIM)
		var picture_size := _contain(Rect2(Vector2.ZERO, available), BOARD).size
		var width := picture_size.x + 2.0 * RIM + SEAM + rail_w
		var left := content.get_center().x - width * 0.5
		_picture = Rect2(left + RIM, content.get_center().y - picture_size.y * 0.5,
			picture_size.x, picture_size.y)
		_bezel = _picture.grow(RIM)
		var rail := Rect2(_bezel.end.x + SEAM, content.position.y, rail_w, content.size.y)
		var rows := 1 if _machine_columns == 4 else 2
		rail_h = rows * (_key_height + GAP) + TARGET
		_head = Rect2(rail.position, Vector2(rail_w, rail.size.y - rail_h - SEAM))
		_rail = Rect2(rail.position.x, rail.end.y - rail_h, rail_w, rail_h)
	else:
		content = _centered(content, Vector2(516, content.size.y))
		_machine_columns = 4
		_key_height = 64.0 if content.size.y >= 470.0 else TARGET
		rail_h = _key_height + GAP + TARGET
		var head_h := clampf(content.size.y * 0.24, 76.0, 134.0)
		var picture_limit := content.size - Vector2(2.0 * RIM, head_h + rail_h + 2.0 * (RIM + SEAM))
		var picture_size := _contain(Rect2(Vector2.ZERO, picture_limit), BOARD).size
		var room_h := head_h + picture_size.y + rail_h + 2.0 * (RIM + SEAM)
		var top := content.position.y + (content.size.y - room_h) * (0.66 if _portrait else 0.53)
		_head = Rect2(content.position.x, top, content.size.x, head_h)
		_picture = Rect2(content.get_center().x - picture_size.x * 0.5, _head.end.y + SEAM + RIM,
			picture_size.x, picture_size.y)
		_bezel = _picture.grow(RIM)
		_rail = Rect2(content.position.x, _bezel.end.y + SEAM, content.size.x, rail_h)


func _refresh(refocus: bool) -> void:
	_paint.clear()
	_specs.clear()
	_primary = ""
	var screen := _screen()
	var canvas := _canvas()
	if canvas.has_area():
		if screen in PICTURE_SCREENS:
			_cabinet(canvas)
			_picture_ui(screen)
		else:
			_fill(canvas, INK)
			match screen:
				"title": _title_ui(canvas)
				"levels": _levels_ui(canvas)
				"settings": _settings_ui(canvas)
				"error": _notice_ui(canvas, "Unable to play", "Return to the title to try again.", "TITLE")
				_: _notice_ui(canvas, "Loading dispatch", "Opening the room register and reading progress.")
	accessibility_name = _title
	accessibility_description = _line("beat_text", _line("note", _line("hint")))
	_apply_buttons(refocus)
	queue_redraw()


func _cabinet(canvas: Rect2) -> void:
	_surround(canvas, _picture, INK)
	_surround(_bezel, _picture, CABINET)
	_surround(_picture.grow(4.0), _picture, LINE.darkened(0.35))
	_surround(_picture.grow(2.0), _picture, WELL)
	for inset in [1.0, 3.0]:
		_fill(Rect2(_bezel.position + Vector2(3, inset), Vector2(_bezel.size.x - 6, 1)),
			TRIM if inset == 1.0 else CABINET.lightened(0.15))
	_fill(Rect2(_bezel.position.x + 3, _bezel.end.y - 2, _bezel.size.x - 6, 1), TRIM.darkened(0.3))
	var top := _head.position.y - 26.0 if not _side else _bezel.position.y - 26.0
	var meters := Rect2(_bezel.position.x, top, _bezel.size.x, 18)
	if top >= 8.0 and meters.size.x >= 170.0:
		_text("DISPATCH TV  /  CH 07", _slice(meters, 0, 16), 11, SOFT)
		for i in 12:
			_fill(Rect2(meters.end.x - 61 + i * 5, meters.position.y + 4, 3, 8), CABINET)
		_fill(Rect2(meters.end.x - 70, meters.position.y + 6, 4, 4), GOLD)
	var foot := _rail.end.y + 10.0 if not _side else _bezel.end.y + 10.0
	if foot + 16 <= canvas.end.y - 5.0 and _bezel.size.x >= 170.0:
		var mode := "CRT" if bool(_view.get("crt", true)) else "RAW"
		_text("PICTURE  /  " + mode, Rect2(_bezel.position.x, foot, _bezel.size.x, 16), 11, SOFT)
		_text("SERVICE SERIES", Rect2(_bezel.position.x, foot, _bezel.size.x, 16), 11, SOFT,
			false, HORIZONTAL_ALIGNMENT_RIGHT)


func _picture_ui(screen: String) -> void:
	var page := _head
	if _side and screen not in ["ready", "running"]:
		var rows_height := TARGET
		if screen in ["paused", "clear"]:
			rows_height = 2.0 * TARGET + GAP
		elif screen == "gift":
			rows_height = _key_height
		page.size.y = _rail.end.y - rows_height - SEAM - page.position.y
	var badge := _line("id", "SERVICE")
	var accent := MINT
	var body := _line("note", _line("hint"))
	var status := _line("status")
	_title = _line("title", GAME)
	match screen:
		"ready":
			badge += "  /  STANDBY"
		"running":
			badge += "  /  IN SERVICE"
		"gift":
			badge += "  /  FINAL HANDOFF"
			accent = GOLD
		"paused":
			badge += "  /  PAUSED"
			status = _title
			_title = "Paused"
			body = _line("note", "Resume when you're ready.")
			accent = GOLD
		"miss":
			badge += "  /  MISSED"
			status = _title
			_title = "Missed the crossing"
			body = _line("note", _line("hint", "Try the crossing again."))
			accent = CORAL
		"clear":
			badge += "  /  CLEAR"
			status = _progress()
			_title = "Step secured" if bool(_view.get("final", false)) else "Room Clear"
			body = _line("note", _line("hint", "Milo made it through."))
		"story":
			var total := maxi(1, int(_view.get("beat_total", 1)))
			var beat := clampi(int(_view.get("beat_index", 0)) + 1, 1, total)
			badge = "INTERCOM  /  %02d OF %02d" % [beat, total]
			_title = _line("beat_actor", "Story")
			body = _line("beat_text", _line("note"))
			status = ""
			accent = GOLD
		"end":
			badge = "DELIVERY COMPLETE  /  NO. 7"
			_title = "One Step Together"
			body = _line("beat_text", _line("note", "This last step was for a friend."))
			status = _progress()
	_panel(page, accent)
	var inner := page.grow(-10.0)
	_text(badge, _slice(inner, 0, 14), 11, accent)
	var title_h := 32.0 if inner.size.y >= 91 else 25.0
	_text(_title, _slice(inner, 15, title_h), 23 if title_h > 25 else 18, PAPER)
	var body_y := 16.0 + title_h
	var status_h := minf(19.0, maxf(0.0, inner.size.y - body_y - 15.0)) if not status.is_empty() else 0.0
	_text(body, _slice(inner, body_y, inner.size.y - body_y - status_h), 15, PAPER, true)
	if status_h > 0.0:
		_text(status, _slice(inner, inner.size.y - status_h, status_h), 12, accent)

	match screen:
		"ready", "running": _station_keys(screen)
		"gift":
			var strip := _bottom(_rail, _key_height)
			var pause_w := maxf(TARGET, strip.size.x * 0.30)
			_key("SEND", _line("action_label", "Latch"),
				Rect2(strip.position, Vector2(strip.size.x - pause_w - GAP, strip.size.y)),
				"primary", bool(_view.get("can_send", true)))
			_key("PAUSE", "Pause", Rect2(strip.end.x - pause_w, strip.position.y, pause_w, strip.size.y))
		"story":
			var strip := _bottom(_rail, TARGET)
			var more := int(_view.get("beat_index", 0)) + 1 < int(_view.get("beat_total", 1))
			_key("STORY_NEXT", "Next Line" if more else "Continue", _cell(strip, 2, 1, 0), "primary")
			_key("SKIP", "Skip Story", _cell(strip, 2, 1, 1))
		"paused":
			_result_keys([["RESUME", "Resume"], ["SETTINGS", "Settings"], ["RETRY", "Retry"], ["TITLE", "Title"]])
		"miss":
			_result_keys([["RETRY", "Retry"], ["LEVELS", "Levels"], ["TITLE", "Title"]])
		"clear":
			var main := ["FINISH", "Finish"] if bool(_view.get("final", false)) else ["NEXT", "Next"]
			_result_keys([main, ["REPLAY", "Replay"], ["LEVELS", "Levels"], ["TITLE", "Title"]])
		"end":
			_result_keys([["REPLAY", "Replay"], ["LEVELS", "Levels"], ["TITLE", "Title"]])


func _station_keys(screen: String) -> void:
	var machine := _slice(_rail, 0, _rail.size.y - TARGET - GAP)
	var util := _bottom(_rail, TARGET)
	var left := _line("left_label", "Left")
	var right := _line("right_label", "Right")
	var rows := 1 if _machine_columns == 4 else 2
	_key("LEFT", "‹  " + left, _cell(machine, _machine_columns, rows, 0),
		"drive", bool(_view.get("can_left", false)), left)
	_key("RIGHT", right + "  ›", _cell(machine, _machine_columns, rows, 1),
		"drive", bool(_view.get("can_right", false)), right)
	_key("SEND", _line("action_label", "Send"), _cell(machine, _machine_columns, rows, 2),
		"primary", bool(_view.get("can_send", false)))
	var braking := bool(_view.get("braking", false))
	_key("BRAKE", "Unbrake" if braking else "Brake", _cell(machine, _machine_columns, rows, 3),
		"set" if braking else "brake", bool(_view.get("can_brake", false)))
	if screen == "ready":
		_key("GO", "Go", _cell(util, 3, 1, 0))
	if bool(_view.get("can_send", false)):
		_primary = "SEND"
	elif screen == "ready":
		_primary = "GO"
	_key("PAUSE", "Pause", _cell(util, 3, 1, 1))
	_key("RETRY", "Retry", _cell(util, 3, 1, 2))
	if screen == "running":
		_text("•  LIVE", _cell(util, 3, 1, 0), 11, MINT, false, HORIZONTAL_ALIGNMENT_CENTER)


func _result_keys(keys: Array) -> void:
	var columns := 2 if keys.size() == 4 else keys.size()
	var rows := ceili(float(keys.size()) / columns)
	var strip := _bottom(_rail, rows * TARGET + (rows - 1) * GAP)
	for i in keys.size():
		_key(keys[i][0], keys[i][1], _cell(strip, columns, rows, i), "primary" if i == 0 else "normal")


func _title_ui(canvas: Rect2) -> void:
	_title = GAME
	var wide := canvas.size.x >= 548.0 and canvas.size.x > canvas.size.y * 1.17
	var frame := _centered(canvas.grow(-SEAM), Vector2(940, 578) if wide else Vector2(456, 578))
	var rail_w := clampf(frame.size.x * 0.37, 214.0, 300.0)
	var rail_h := 198.0 if frame.size.y > 408.0 else 158.0
	var poster := frame
	var rail := frame
	if wide:
		poster.size.x -= rail_w + SEAM
		rail = Rect2(poster.end.x + SEAM, frame.position.y, rail_w, frame.size.y)
	else:
		poster.size.y -= rail_h + SEAM
		rail = Rect2(frame.position.x, poster.end.y + SEAM, frame.size.x, rail_h)
	_panel(poster, GOLD)
	_panel(rail, MINT)
	var scene := _contain(poster.grow(-6.0), BOARD)
	_fill(scene, WELL)
	_texture("home", scene)
	var mark_bounds := Rect2(scene.position + Vector2(10, 9), Vector2(scene.size.x - 20, scene.size.y * 0.29))
	var mark := _contain(mark_bounds, Vector2(160, 40))
	if _art.has("wordmark"):
		_fill(mark.grow(4.0), Color(INK, 0.94))
		_texture("wordmark", mark)
	else:
		_text(GAME, mark_bounds, 30, GOLD, false, HORIZONTAL_ALIGNMENT_CENTER)
	if scene.size.y >= 88:
		var zoom := clampf(floorf(scene.size.y / 55.0), 1.0, 3.0)
		var floor_y := scene.end.y - 7.0
		var center_x := scene.get_center().x
		_fill(Rect2(center_x - 25.0 * zoom, floor_y, 54.0 * zoom, 2.0), GOLD)
		_texture("milo", Rect2(center_x - 26.0 * zoom, floor_y - 32.0 * zoom, 32.0 * zoom, 32.0 * zoom),
			Rect2(0, 0, 32, 32))
		_texture("seven", Rect2(center_x + 9.0 * zoom, floor_y - 16.0 * zoom, 16.0 * zoom, 16.0 * zoom),
			Rect2(0, 0, 16, 16))
	var inner := rail.grow(-10.0)
	var actions_h := 3.0 * TARGET + 2.0 * GAP if wide else 2.0 * TARGET + GAP
	var reserve := inner.size.y - actions_h
	_text("BLINDFOLD PLATFORMER", _slice(inner, 0, 19), 13, MINT)
	var note := _line("note", "Work the machines. Get Milo home.")
	if reserve >= 60.0:
		_text(note, _slice(inner, 19, reserve - 39.0), 14, PAPER, true)
	var y := maxf(19.0, reserve - 21.0)
	var label := "View Ending" if bool(_view.get("finished", false)) \
		else ("Continue" if bool(_view.get("continuing", false)) else "Play")
	_key("PLAY", label, _slice(inner, y, TARGET), "primary")
	y += TARGET + GAP
	if wide:
		_key("LEVELS", "Level Select", _slice(inner, y, TARGET))
		_key("SETTINGS", "Settings", _slice(inner, y + TARGET + GAP, TARGET))
	else:
		var strip := _slice(inner, y, TARGET)
		_key("LEVELS", "Level Select", _cell(strip, 2, 1, 0))
		_key("SETTINGS", "Settings", _cell(strip, 2, 1, 1))
	_text(_receipt(), _bottom(inner, 17), 11, SOFT)


func _levels_ui(canvas: Rect2) -> void:
	_title = "Level Select"
	var rooms: Array = _view.get("rooms", [])
	var total := maxi(int(_view.get("total", 30)), rooms.size())
	var pages := maxi(1, ceili(float(total) / ROOMS_PER_PAGE))
	var page := clampi(int(_view.get("page", 0)), 0, pages - 1)
	var first := page * ROOMS_PER_PAGE if rooms.size() > ROOMS_PER_PAGE else 0
	var frame := _centered(canvas.grow(-SEAM), Vector2(872, 568))
	_panel(frame, GOLD)
	var inner := frame.grow(-10.0)
	var columns := 3 if inner.size.x >= 462.0 or inner.size.y < 296.0 else 2
	var rows := ceili(float(ROOMS_PER_PAGE) / columns)
	var header_h := minf(80.0, inner.size.y - (rows + 1) * TARGET - (rows + 1) * GAP)
	var summary := "PAGE %d / %d  ·  %s" % [page + 1, pages, _progress()]
	if header_h >= 58:
		_text("SERVICE LOG  /  %02d ROOMS" % total, _slice(inner, 0, 14), 11, MINT)
		_text(_title, _slice(inner, 15, 30), 24, PAPER)
		_text(summary, _slice(inner, 46, 16), 12, GOLD)
	else:
		_text(_title, Rect2(inner.position, Vector2(inner.size.x * 0.48, header_h)), 23, PAPER)
		_text(summary, Rect2(inner.position.x + inner.size.x * 0.47, inner.position.y,
			inner.size.x * 0.53, header_h), 12, GOLD, false, HORIZONTAL_ALIGNMENT_RIGHT)
	var grid := _slice(inner, header_h + GAP, inner.size.y - header_h - TARGET - 2.0 * GAP)
	for i in range(mini(ROOMS_PER_PAGE, rooms.size() - first)):
		var room: Dictionary = rooms[first + i]
		var id := str(room.get("id", ""))
		if id.is_empty():
			continue
		var state := str(room.get("state", "locked"))
		var caption := str(room.get("title", id))
		var mark := "CLEAR" if state == "clear" else ("READY" if state == "ready" else "LOCKED")
		var tone := "clear" if state == "clear" else ("primary" if state == "ready" else "normal")
		_key("ROOM_" + id, "%s  /  %s\n%s" % [id, mark, caption], _cell(grid, columns, rows, i),
			tone, state != "locked", "%s, %s, %s" % [id, caption, mark.to_lower()])
		if state == "ready":
			_primary = "ROOM_" + id
	var nav := _bottom(inner, TARGET)
	_key("PAGE_PREV", "‹  Previous", _cell(nav, 3, 1, 0), "normal", page > 0, "Previous page")
	_key("PAGE_NEXT", "Next  ›", _cell(nav, 3, 1, 1), "normal", page + 1 < pages, "Next page")
	_key("BACK", "Back", _cell(nav, 3, 1, 2))


func _settings_ui(canvas: Rect2) -> void:
	_title = "Settings"
	var frame := _centered(canvas.grow(-SEAM), Vector2(590, 462))
	_panel(frame, GOLD)
	var inner := frame.grow(-10.0)
	var controls_h := 2.0 * TARGET + GAP
	var top := minf(84.0, inner.size.y - controls_h - TARGET - 3.0 * GAP)
	_text(_title, _slice(inner, 0, minf(top, 34.0)), 26, PAPER)
	var hosted := bool(_view.get("hosted", false))
	if top >= 52.0:
		var sound_note := "Volume is managed by the host. " if hosted else ""
		_text(sound_note + "CRT changes only the picture.", _slice(inner, 35, top - 35), 13, SOFT, true)
	var grid := _slice(inner, top + GAP, controls_h)
	var motion := _line("motion", "system").capitalize()
	_key("SOUND", "Sound: %s" % ("Host" if hosted else ("Off" if bool(_view.get("muted", false)) else "On")),
		_cell(grid, 2, 2, 0), "normal", not hosted)
	_key("CRT", "CRT: %s" % ("On" if bool(_view.get("crt", true)) else "Off"), _cell(grid, 2, 2, 1))
	_key("PACE", "Pace: %d%%" % int(_view.get("pace", 100)), _cell(grid, 2, 2, 2))
	_key("MOTION", "Motion: " + motion, _cell(grid, 2, 2, 3))
	var reserve := inner.size.y - top - controls_h - TARGET - 2.0 * GAP
	if reserve >= 17.0:
		_text(_receipt(), _slice(inner, grid.end.y - inner.position.y + 3.0, reserve), 12, MINT, true)
	_key("BACK", "Back", _bottom(inner, TARGET), "primary")


func _notice_ui(canvas: Rect2, heading: String, note: String, action := "") -> void:
	_title = heading
	var frame := _centered(canvas.grow(-SEAM), Vector2(520, 208))
	_panel(frame, GOLD)
	var inner := frame.grow(-14.0)
	_text("ONE STEP LEFT  /  SERVICE CHANNEL", _slice(inner, 0, 16), 11, MINT)
	_text(_title, _slice(inner, 20, 42), 28, PAPER)
	var space := inner.size.y - 65.0 - (TARGET + GAP if not action.is_empty() else 0.0)
	_text(_line("note", note), _slice(inner, 65, space), 15, SOFT, true)
	if not action.is_empty():
		_key(action, "Title", _bottom(inner, TARGET), "primary")


func _key(action: String, label: String, rect: Rect2, tone := "normal",
		enabled := true, accessible := "") -> void:
	_specs[action] = {
		"rect": _physical(rect), "label": label, "tone": tone, "enabled": enabled,
		"accessible": label if accessible.is_empty() else accessible,
	}
	if _primary.is_empty() and enabled:
		_primary = action


func _apply_buttons(refocus: bool) -> void:
	var focus := get_viewport().gui_get_focus_owner()
	var retained := str(focus.name) if focus is Button and focus.get_parent() == self else ""
	var armed_spec: Dictionary = _specs.get(_armed, {})
	if not _armed.is_empty():
		var armed_button: Button = _buttons[_armed]
		if armed_spec.is_empty() or not armed_spec["enabled"] or armed_spec["label"] != armed_button.text \
				or armed_spec["rect"] != armed_button.get_rect():
			_cancel_press()
	for action in _buttons:
		if not _specs.has(action):
			var hidden: Button = _buttons[action]
			hidden.hide()
			hidden.disabled = true
			hidden.focus_mode = Control.FOCUS_NONE
	var enabled: Array[Button] = []
	for action in _specs:
		var spec: Dictionary = _specs[action]
		var button := _button(action)
		var rect: Rect2 = spec["rect"]
		button.text = spec["label"]
		button.accessibility_name = spec["accessible"]
		button.tooltip_text = spec["accessible"]
		var active: bool = spec["enabled"]
		_style_button(button, spec["tone"], rect.size)
		button.disabled = not active
		button.focus_mode = Control.FOCUS_ALL if active else Control.FOCUS_NONE
		button.position = rect.position
		button.size = rect.size
		button.show()
		if active:
			enabled.append(button)
	for i in enabled.size():
		enabled[i].focus_next = enabled[i].get_path_to(enabled[(i + 1) % enabled.size()])
		enabled[i].focus_previous = enabled[i].get_path_to(enabled[posmod(i - 1, enabled.size())])
	var same: Button = _buttons.get(retained)
	if not enabled.is_empty() and (refocus or focus == null or (same != null and same not in enabled)):
		var preferred: Button = _buttons.get(_primary)
		if preferred in enabled:
			preferred.grab_focus()
		else:
			enabled[0].grab_focus()


func _button(action: String) -> Button:
	if _buttons.has(action):
		return _buttons[action]
	var button := Button.new()
	button.name = action
	button.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.gui_input.connect(_native_input.bind(action))
	button.button_down.connect(_arm.bind(action))
	button.button_up.connect(_cancel_for.bind(action))
	button.focus_exited.connect(_cancel_for.bind(action))
	button.mouse_exited.connect(_pointer_exit.bind(action))
	button.pressed.connect(_invoke.bind(action))
	add_child(button)
	_buttons[action] = button
	return button


func _arm(action: String) -> void:
	if _armed.is_empty() and _specs.has(action) and _native_source.x != Source.NONE:
		_armed = action
		_source = _native_source


func _native_input(event: InputEvent, action: String) -> void:
	var button: Button = _buttons[action]
	var source := Vector3i.ZERO
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			# ScreenTouch has its own pointer ID; do not also activate via its emulated click.
			button.accept_event()
			return
		source = Vector3i(Source.MOUSE, event.device, event.button_index)
	elif event.is_action("ui_accept", true) and not event.is_echo():
		var code := 0
		if event is InputEventKey:
			code = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		elif event is InputEventJoypadButton:
			code = -1 - event.button_index
		source = Vector3i(Source.KEY, event.device, code)
	elif event is InputEventMouseMotion and _source.x == Source.MOUSE and _armed == action:
		if not Rect2(Vector2.ZERO, button.size).has_point(event.position):
			_cancel_press()
		return
	else:
		return
	if not _armed.is_empty() and (_armed != action or _source != source):
		button.accept_event()
		return
	if event.is_canceled() or (event is InputEventMouseButton and not event.is_pressed() \
			and not Rect2(Vector2.ZERO, button.size).has_point(event.position)):
		_cancel_for(action)
	_native_source = source


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
	var source := Vector3i(Source.TOUCH, event.device, event.index)
	if _armed.is_empty() and event is InputEventScreenTouch and event.is_pressed():
		for action in _specs:
			var button: Button = _buttons[action]
			if button.disabled or not button.get_rect().has_point(point):
				continue
			button.grab_focus()
			_armed = action
			_source = source
			button.toggle_mode = true
			button.set_pressed_no_signal(true)
			get_viewport().set_input_as_handled()
			return
	elif _source == source:
		var button: Button = _buttons[_armed]
		get_viewport().set_input_as_handled()
		if event.is_canceled() or not button.get_rect().has_point(point):
			_cancel_press()
		elif event is InputEventScreenTouch and not event.is_pressed():
			_invoke(_armed)


func _unhandled_key_input(event: InputEvent) -> void:
	var focus := get_viewport().gui_get_focus_owner()
	if focus is Button and focus.get_parent() == self and (
			event.is_action("ui_accept", true) or event.is_action("ui_left")
			or event.is_action("ui_right") or event.is_action("ui_up") or event.is_action("ui_down")):
		get_viewport().set_input_as_handled()


func _cancel_for(action: String) -> void:
	if _armed == action:
		_cancel_press()


func _pointer_exit(action: String) -> void:
	if _source.x == Source.MOUSE:
		_cancel_for(action)


func _cancel_press() -> void:
	if _source.x == Source.TOUCH:
		var button: Button = _buttons[_armed]
		button.set_pressed_no_signal(false)
		button.toggle_mode = false
	_armed = ""
	_source = Vector3i.ZERO


func _invoke(action: String) -> void:
	if _armed != action or not is_visible_in_tree() or not _specs.has(action):
		return
	_cancel_press()
	if bool(_specs[action]["enabled"]):
		invoked.emit(action)


func _style_button(button: Button, tone: String, extent: Vector2) -> void:
	var style_key := "%s@%s" % [tone, _unit]
	if button.get_meta("skin", "") != style_key:
		var face: Color = FACES[tone]
		var bright := tone in ["primary", "set"]
		if not _style_cache.has(tone):
			var focus := StyleBoxFlat.new()
			focus.draw_center = false
			focus.border_color = Color("#d1fff3")
			focus.set_border_width_all(maxi(2, roundi(2.0 * _unit)))
			focus.set_corner_radius_all(roundi(3.0 * _unit))
			var pressed := _cap(face.darkened(0.18), true)
			_style_cache[tone] = {
				"normal": _cap(face), "hover": _cap(face.lightened(0.11)), "pressed": pressed,
				"hover_pressed": pressed, "disabled": _cap(Color("#292535"), true), "focus": focus,
			}
		var styles: Dictionary = _style_cache[tone]
		button.begin_bulk_theme_override()
		for state in styles:
			button.add_theme_stylebox_override(state, styles[state])
		for state in ["font_color", "font_hover_color", "font_pressed_color",
				"font_hover_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(state, INK if bright else PAPER)
		button.add_theme_color_override("font_disabled_color", SOFT.darkened(0.15))
		button.end_bulk_theme_override()
		button.set_meta("skin", style_key)
	var font: Font = button.get_theme_font("font")
	var lines := button.text.split("\n")
	var smallest := maxi(1, roundi(11.0 * _unit))
	var px := maxi(smallest, roundi((14.0 if lines.size() > 1 else 16.0) * _unit))
	while px > smallest:
		var fits := lines.size() * font.get_height(px) <= extent.y - 10.0 * _unit
		for line in lines:
			fits = fits and font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x \
				<= extent.x - 12.0 * _unit
		if fits:
			break
		px -= 1
	if button.get_theme_font_size("font_size") != px:
		button.add_theme_font_size_override("font_size", px)


func _cap(face: Color, pressed := false) -> StyleBoxFlat:
	var cap := StyleBoxFlat.new()
	cap.bg_color = face
	cap.border_color = face.darkened(0.44) if pressed else face.lightened(0.35)
	cap.set_border_width_all(maxi(1, roundi(_unit)))
	cap.border_width_bottom = maxi(1, roundi((1.0 if pressed else 4.0) * _unit))
	cap.shadow_color = WELL
	cap.shadow_size = maxi(1, roundi(_unit))
	cap.shadow_offset = Vector2(0, (0.0 if pressed else 2.0) * _unit)
	cap.set_corner_radius_all(roundi(4.0 * _unit))
	cap.content_margin_left = 5.0 * _unit
	cap.content_margin_right = 5.0 * _unit
	cap.content_margin_top = (5.0 if pressed else 2.0) * _unit
	cap.content_margin_bottom = (2.0 if pressed else 5.0) * _unit
	return cap


func _canvas() -> Rect2:
	return Rect2(Vector2.ZERO, _area / _unit) if _unit > 0.0 else Rect2()


func _physical(rect: Rect2) -> Rect2:
	return Rect2(rect.position * _unit, rect.size * _unit)


func _centered(rect: Rect2, maximum: Vector2) -> Rect2:
	var extent := rect.size.min(maximum).max(Vector2.ZERO)
	return Rect2(rect.get_center() - extent * 0.5, extent)


func _contain(rect: Rect2, aspect: Vector2) -> Rect2:
	var scale_factor := maxf(0.0, minf(rect.size.x / aspect.x, rect.size.y / aspect.y))
	return _centered(rect, aspect * scale_factor)


func _cell(rect: Rect2, columns: int, rows: int, index: int) -> Rect2:
	var count := Vector2(columns, rows)
	var extent := (rect.size - (count - Vector2.ONE) * GAP) / count
	var cell := Vector2(index % columns, floorf(float(index) / columns))
	return Rect2(rect.position + cell * (extent + Vector2.ONE * GAP), extent)


func _slice(rect: Rect2, offset: float, height: float) -> Rect2:
	return Rect2(rect.position + Vector2(0, offset), Vector2(rect.size.x, maxf(0.0, height)))


func _bottom(rect: Rect2, height: float) -> Rect2:
	return _slice(rect, rect.size.y - height, height)


func _screen() -> String:
	return str(_view.get("screen", "loading"))


func _line(key: String, fallback := "") -> String:
	var value := str(_view.get(key, "")).strip_edges()
	return fallback if value.is_empty() else value


func _progress() -> String:
	return "%02d / %02d cleared" % [int(_view.get("cleared", 0)), int(_view.get("total", 30))]


func _receipt() -> String:
	var save := _line("save_status")
	return _progress() + ("  ·  " + save if not save.is_empty() else "")


func _panel(rect: Rect2, accent: Color) -> void:
	_fill(rect, LINE)
	_fill(rect.grow(-1.0), PANEL)
	_fill(Rect2(rect.position, Vector2(rect.size.x, 2)), accent)
	for i in 3:
		_fill(Rect2(rect.end.x - 15 + i * 4, rect.position.y + 6, 2, 3), LINE)


func _surround(outer: Rect2, hole: Rect2, color: Color) -> void:
	_fill(Rect2(outer.position, Vector2(outer.size.x, hole.position.y - outer.position.y)), color)
	_fill(Rect2(outer.position.x, hole.end.y, outer.size.x, outer.end.y - hole.end.y), color)
	_fill(Rect2(outer.position.x, hole.position.y, hole.position.x - outer.position.x, hole.size.y), color)
	_fill(Rect2(hole.end.x, hole.position.y, outer.end.x - hole.end.x, hole.size.y), color)


func _fill(rect: Rect2, color: Color) -> void:
	if rect.has_area():
		_paint.append(draw_rect.bind(_physical(rect), color))


func _texture(id: String, rect: Rect2, source := Rect2()) -> void:
	var texture: Texture2D = _art.get(id)
	if texture == null or not rect.has_area():
		return
	if source.has_area():
		_paint.append(draw_texture_rect_region.bind(texture, _physical(rect), source))
	else:
		_paint.append(draw_texture_rect.bind(texture, _physical(rect), false))


func _text(value: String, rect: Rect2, css_size: int, color: Color, wrap := false,
		align := HORIZONTAL_ALIGNMENT_LEFT, outline := 0.0) -> void:
	if value.is_empty() or not rect.has_area():
		return
	var box := _physical(rect)
	var font := ThemeDB.fallback_font
	var paragraph := TextParagraph.new()
	paragraph.alignment = align
	paragraph.width = box.size.x
	paragraph.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	paragraph.break_flags = TextServer.BREAK_MANDATORY
	if wrap:
		paragraph.break_flags |= TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	var minimum := maxi(1, roundi(maxi(10, css_size - 4) * _unit))
	var px := maxi(minimum, roundi(css_size * _unit))
	while true:
		paragraph.clear()
		paragraph.add_string(value if wrap else value.replace("\n", " "), font, px)
		if px <= minimum or (paragraph.get_size().y <= box.size.y \
				and (wrap or paragraph.get_non_wrapped_size().x <= box.size.x)):
			break
		px -= 1
	var lines := 0
	var height := 0.0
	for i in paragraph.get_line_count():
		var line_height := paragraph.get_line_ascent(i) + paragraph.get_line_descent(i)
		if height + line_height > box.size.y + 0.5:
			break
		height += line_height
		lines += 1
	if lines > 0:
		paragraph.max_lines_visible = lines
		var origin := box.position + Vector2(0, maxf(0.0, (box.size.y - height) * 0.5) if not wrap else 0.0)
		_paint.append(func() -> void:
			if outline > 0.0:
				paragraph.draw_outline(get_canvas_item(), origin, maxi(1, roundi(outline * _unit)), INK)
			paragraph.draw(get_canvas_item(), origin, color))


func _draw() -> void:
	for command in _paint:
		command.call()
