extends Control

const ParcelSkin = preload("res://ui/ParcelSkin.gd")
const TARGET := 48.0
const GAP := 8.0
const TITLE := "One Step Left"
const ROOMS_PER_PAGE := 6
const ROOM_COUNT := 30
const CHAPTER_NOTES := [
	"Milo thinks he's playing solo. His next step says otherwise.",
	"The city collects the boxes. Your job is still Milo.",
	"The loudest machines don't always need the biggest rescue.",
	"Lights ahead. Keep following the route home.",
	"One last delivery. This one is for a friend.",
]
const NIGHT := Color("#121725")
const INK := Color("#26212c")
const MUTED_INK := Color("#514154")
const CREAM := Color("#fff3da")
const GOLD := Color("#ffd486")
const MINT := Color("#b5e5ce")
const STROKE := Color("#7d5663")

var _ratio := 1.0
var _heading := ""
var _labels: Array[Label] = []
var _label_count := 0
var _button_theme: Theme
var _paint: Array[Callable] = []
var _actions: Array[Dictionary] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func present(area: Vector2, ratio: float, view: Dictionary) -> Array[Dictionary]:
	var next_ratio := ratio if is_finite(ratio) and ratio > 0.0 else 1.0
	if _button_theme == null or next_ratio != _ratio:
		_button_theme = ParcelSkin.theme(next_ratio)
	_ratio = next_ratio
	size = area.max(Vector2.ZERO) if area.is_finite() else Vector2.ZERO
	var canvas := size / _ratio
	_paint.clear()
	_actions = []
	_heading = ""
	_label_count = 0
	var screen := str(view.get("screen", "title"))
	var portrait := bool(view.get("portrait_edition", false)) and canvas.x <= canvas.y
	var frame := Rect2(Vector2.ZERO, canvas)
	var minimum_height := 256.0 if screen == "select" else 200.0
	var too_small := not bool(view.get("fits", true)) or canvas.x < 224.0 or canvas.y < minimum_height
	if screen in ["loading", "title", "select", "settings", "end", "error"] or too_small:
		_fill(frame, NIGHT)
	if screen == "loading":
		var note := str(view.get("note", "")).strip_edges()
		_notice(canvas, "Loading dispatch",
			"Preparing the room register and reading your progress." if note.is_empty() else note, "", portrait)
	elif too_small:
		var leave := ""
		if screen in ["select", "settings"]:
			leave = "BACK"
		elif screen in ["end", "error"]:
			leave = "TITLE"
		_notice(canvas, "Make the window larger to play", "The stage and controls need more room.", leave, portrait)
	else:
		match screen:
			"title":
				_title_screen(canvas, view, portrait)
			"select":
				_room_screen(canvas, view, portrait)
			"settings":
				_settings_screen(canvas, view, portrait)
			"end":
				_end_screen(canvas, view, portrait)
			"error":
				var note := str(view.get("note", ""))
				_notice(canvas, "Unable to play",
					"Return to the title to try again." if note.is_empty() else note, "TITLE", portrait)
	for i in range(_label_count, _labels.size()):
		_labels[i].hide()
	queue_redraw()
	return _actions


func shown_heading() -> String:
	return _heading


func _title_screen(canvas: Vector2, view: Dictionary, portrait: bool) -> void:
	var maximum := Vector2(464, 680) if canvas.x <= canvas.y else Vector2(928, 512)
	var frame := _menu_frame(canvas, maximum, portrait)
	var compact := frame.size.x < 480.0 or frame.size.y < 320.0
	_panel(frame, "night")
	var inner := frame.grow(-8.0 if compact else -18.0)
	var side_by_side := not portrait and inner.size.x >= 318.0 and inner.size.x >= inner.size.y * 1.1 \
		and inner.size.y >= 3.0 * TARGET + 2.0 * GAP + 12.0
	var stacked := side_by_side or (not portrait and inner.size.y >= 386.0)
	var button_height := 54.0 if inner.size.y >= 386.0 else TARGET
	var poster := inner
	var rail := inner
	if side_by_side:
		rail.size.x = clampf(floorf(inner.size.x * 0.36), 112.0, 282.0)
		rail.position.x = inner.end.x - rail.size.x
		poster.size.x = rail.position.x - inner.position.x - 12.0
		_perforate(Rect2(poster.end.x + 5.0, inner.position.y + 4.0, 2.0, inner.size.y - 8.0), true)
	else:
		var rail_height := 3.0 * button_height + 2.0 * GAP + 72.0 if stacked \
			else 2.0 * button_height + GAP + (64.0 if inner.size.y >= 340.0
				else (52.0 if inner.size.y >= 266.0 else 28.0))
		poster.size.y -= rail_height + 10.0
		rail.position.y = poster.end.y + 10.0
		rail.size.y = rail_height
		_perforate(Rect2(inner.position.x + 4.0, poster.end.y + 4.0, inner.size.x - 8.0, 2.0))

	var title := str(view.get("title", TITLE))
	var note := str(view.get("note", ""))
	_poster(poster, TITLE if title.is_empty() else title,
		"Move the boxes. Save Milo." if note.is_empty() else note, portrait)
	_title_ticket(rail, view, stacked, button_height)


func _poster(rect: Rect2, title: String, note: String, portrait: bool) -> void:
	var caption_height := 66.0 if rect.size.y >= 232.0 else 46.0
	if rect.size.y < 108.0:
		caption_height = 28.0
	var scene := Rect2(rect.position, Vector2(rect.size.x, rect.size.y - caption_height))
	var caption := Rect2(Vector2(rect.position.x, scene.end.y), Vector2(rect.size.x, caption_height))
	if portrait:
		caption.position.y = rect.position.y
		scene.position.y = caption.end.y
	_fill(rect, INK)
	_backdrop(scene.grow(-1.0), ParcelSkin.HOME)
	if scene.size.y >= 38.0:
		var short_scene := scene.size.y < 84.0 and scene.size.x >= 136.0
		var mark_width := minf(scene.size.x - (68.0 if short_scene else 12.0), 480.0)
		mark_width = minf(mark_width, 160.0 * maxf(1.0, floorf(mark_width / 160.0)))
		mark_width = minf(mark_width, (scene.size.y - 16.0) * 4.0)
		var mark_size := Vector2(mark_width, mark_width / 4.0)
		var mark := Rect2(Vector2(scene.position.x + 7.0 if short_scene else scene.get_center().x - mark_size.x / 2.0,
			scene.position.y + clampf(scene.size.y * 0.11, 5.0, 26.0)), mark_size)
		_fill(mark.grow(4.0), Color(NIGHT, 0.86))
		_texture(mark, ParcelSkin.WORDMARK)

		var floor_y := scene.end.y - 6.0
		var actor_scale := minf(floorf((floor_y - mark.end.y - 3.0) / 32.0),
			clampf(floorf(scene.size.x / 76.0), 1.0, 5.0))
		if short_scene:
			actor_scale = 1.0
		if actor_scale >= 1.0:
			var center_x := scene.end.x - 33.0 if short_scene else scene.get_center().x
			_fill(Rect2(center_x - 29.0 * actor_scale, floor_y, 58.0 * actor_scale, 2.0), GOLD)
			_texture(Rect2(center_x - 28.0 * actor_scale, floor_y - 32.0 * actor_scale,
				32.0 * actor_scale, 32.0 * actor_scale), ParcelSkin.tile("milo", "ready"))
			_texture(Rect2(center_x + 9.0 * actor_scale, floor_y - 17.0 * actor_scale,
				16.0 * actor_scale, 16.0 * actor_scale), ParcelSkin.tile("seven", "packed"))
	_fill(Rect2(caption.position, Vector2(caption.size.x, 2.0)), GOLD)
	var heading_height := caption_height - (22.0 if caption_height >= 46.0 else 7.0)
	_title(title, Rect2(caption.position + Vector2(5, 4),
		Vector2(caption.size.x - 10.0, heading_height)), 32 if caption_height > 46.0 else 16,
		CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	if caption_height >= 46.0:
		_text(note, Rect2(caption.position.x + 5.0, caption.end.y - 20.0, caption.size.x - 10.0, 17.0),
			12, MINT, HORIZONTAL_ALIGNMENT_CENTER)


func _title_ticket(rect: Rect2, view: Dictionary, stacked: bool, height: float) -> void:
	_panel(rect, "paper")
	var inner := rect.grow(-6.0)
	var y := inner.position.y
	var rows := 3 if stacked else 2
	var actions_height := height * rows + GAP * (rows - 1)
	var save := str(view.get("save_status", "")).strip_edges()
	var footer_height := 16.0 if inner.size.y >= actions_height + 16.0 else 0.0
	if not save.is_empty() and inner.size.y >= actions_height + 36.0:
		footer_height = 32.0
	var has_masthead := inner.size.y >= actions_height + footer_height + 20.0
	if has_masthead:
		var masthead := "DEPT. OF BOX SAFETY" if inner.size.x >= 184.0 else "BOX SAFETY"
		_text(masthead, Rect2(inner.position, Vector2(inner.size.x, 17.0)), 16, INK,
			HORIZONTAL_ALIGNMENT_CENTER, true)
		y += 18.0
	y += maxf(0.0, (inner.end.y - y - actions_height - footer_height) / 2.0)
	var total := _total(view)
	var frontier := clampi(int(view.get("frontier", view.get("cleared", 0))), 0, total)
	var continuing := bool(view.get("has_continuation", frontier > 0 and frontier < total))
	var finished := total > 0 and frontier == total
	var play_label := "View Ending" if finished else ("Continue" if continuing else "Play")
	_action("PLAY", play_label, Rect2(inner.position.x, y, inner.size.x, height), "primary", true,
		"Continue with the next uncleared room" if continuing and not finished else play_label)
	y += height + GAP
	var secondary_width := inner.size.x if rows == 3 else (inner.size.x - GAP) / 2.0
	var level_label := "Level Select" if _fits_button("Level Select", secondary_width) else "Levels"
	_action("LEVELS", level_label, Rect2(inner.position.x, y, secondary_width, height),
		"normal", true, "Level Select")
	_action("SETTINGS", "Settings",
		Rect2(inner.position.x if rows == 3 else inner.end.x - secondary_width,
			y + height + GAP if rows == 3 else y, secondary_width, height))
	if footer_height >= 16.0:
		var progress := _progress(view)
		if footer_height < 32.0 and not save.is_empty():
			progress += " · " + save
		_text(progress, Rect2(inner.position.x, inner.end.y - footer_height, inner.size.x, 16.0),
			12, MUTED_INK, HORIZONTAL_ALIGNMENT_CENTER)
	if footer_height >= 32.0:
		_text(save, Rect2(inner.position.x, inner.end.y - 16.0, inner.size.x, 16.0),
			11, MUTED_INK, HORIZONTAL_ALIGNMENT_CENTER)


func _room_screen(canvas: Vector2, view: Dictionary, portrait: bool) -> void:
	var rooms: Array = view.get("rooms", [])
	var pages := maxi(1, ceili(float(rooms.size()) / ROOMS_PER_PAGE))
	var page := clampi(int(view.get("room_page", 0)), 0, pages - 1)
	var first := page * ROOMS_PER_PAGE
	var count := mini(ROOMS_PER_PAGE, rooms.size() - first)
	var frame := _menu_frame(canvas, Vector2(900, 590), portrait)
	var compact := frame.size.y < 248.0
	var inner := frame.grow(-4.0 if compact else -10.0)
	_panel(frame, "night")

	var columns := 3 if inner.size.x >= 500.0 or inner.size.y < 348.0 else 2
	var rows := maxi(1, ceili(float(count) / columns))
	var head_height := minf(128.0 if inner.size.y >= 460.0 else 76.0,
		inner.size.y - TARGET - rows * (TARGET + 15.0) - GAP * (rows + 1))
	var head := Rect2(inner.position, Vector2(inner.size.x, head_height))
	var footer_y := inner.end.y - TARGET
	var grid := Rect2(inner.position.x, head.end.y + GAP, inner.size.x,
		footer_y - head.end.y - 2.0 * GAP)
	var chapter := "Chapter %d / %d" % [page + 1, pages]
	var serial := ""
	var first_zone := ""
	if count > 0:
		serial = "%s-%s" % [rooms[first].get("id", ""), rooms[first + count - 1].get("id", "")]
		first_zone = str(rooms[first].get("zone", ""))
	_chapter_header(head, chapter, serial, first_zone, page, view)

	var ticket_size := (grid.size - Vector2(GAP * (columns - 1), GAP * (rows - 1))) \
		/ Vector2(columns, rows)
	for slot in count:
		var index := first + slot
		var previous := "" if index == 0 else str(rooms[index - 1].get("id", ""))
		var origin := grid.position + Vector2(slot % columns, floori(float(slot) / columns)) \
			* (ticket_size + Vector2.ONE * GAP)
		_room_ticket(Rect2(origin, ticket_size), rooms[index], previous)
	if count == 0:
		_text("No rooms are available.", grid, 14, MINT, HORIZONTAL_ALIGNMENT_CENTER)

	var nav_width := minf(144.0, (inner.size.x - 2.0 * GAP) / 3.0)
	var nav_size := Vector2(nav_width, TARGET)
	var previous_label := "Previous" if _fits_button("Previous", nav_width) else "Prev"
	_action("ROOM_PAGE_PREV", previous_label, Rect2(Vector2(inner.position.x, footer_y), nav_size),
		"normal", page > 0, "Previous chapter")
	_action("ROOM_PAGE_NEXT", "Next",
		Rect2(Vector2(inner.position.x + nav_width + GAP, footer_y), nav_size),
		"normal", page + 1 < pages, "Next chapter")
	_action("BACK", "Back", Rect2(Vector2(inner.end.x - nav_width, footer_y), nav_size),
		"quiet", true, "Back to title")


func _chapter_header(rect: Rect2, chapter: String, serial: String, zone: String,
		page: int, view: Dictionary) -> void:
	var width := rect.size.x
	if rect.size.y >= 100.0:
		var art_width := minf(180.0, rect.size.x * 0.29)
		var art := Rect2(rect.end.x - art_width, rect.position.y + 2.0, art_width, rect.size.y - 10.0)
		_backdrop(art, ParcelSkin.HOME if zone in ["home", "return", "bedroom"] else ParcelSkin.WORKS)
		_fill(Rect2(art.position, Vector2(art.size.x, 2.0)), GOLD)
		width -= art_width + GAP
	if rect.size.y < 58.0:
		var split := width * 0.62
		_title("Level Select", Rect2(rect.position, Vector2(split, rect.size.y)), 22, CREAM)
		_text(chapter, Rect2(rect.position + Vector2(split, 0), Vector2(width - split, rect.size.y)),
			12, MINT, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		_title("Level Select", Rect2(rect.position, Vector2(width, 24.0)), 25, CREAM)
		var chapter_line := chapter if serial.is_empty() else "%s  ·  %s" % [chapter, serial]
		_text(chapter_line, Rect2(rect.position + Vector2(0, 24), Vector2(width, 16.0)), 13, GOLD)
		var note: String = CHAPTER_NOTES[mini(page, CHAPTER_NOTES.size() - 1)]
		var progress := _progress(view)
		var save := str(view.get("save_status", "")).strip_edges()
		if rect.size.y >= 100.0 and not save.is_empty():
			progress += " · " + save
		var footer := rect.end.y - 18.0
		var note_height := footer - rect.position.y - 40.0
		if note_height >= 15.0:
			_text(note, Rect2(rect.position + Vector2(0, 40), Vector2(width, note_height)),
				13, CREAM, HORIZONTAL_ALIGNMENT_LEFT, false, true)
		_text(progress, Rect2(rect.position.x, footer, width, 16.0), 11, MINT)
	_perforate(Rect2(rect.position.x, rect.end.y - 1.0, rect.size.x, 1.0))


func _room_ticket(rect: Rect2, room: Dictionary, previous: String) -> void:
	var id := str(room.get("id", ""))
	var title := str(room.get("title", id))
	var zone := str(room.get("zone", "")).capitalize()
	var effort := int(room.get("effort", 0))
	var status := str(room.get("status", "locked"))
	var cleared := status == "cleared"
	var enabled := cleared or status == "available"
	var stamp := "Replay" if cleared else ("Ready" if enabled else "Locked")
	var status_copy := "Cleared. Replay this room." if cleared else "Available to play."
	if not enabled:
		status_copy = "Locked. Clear %s first." % ("the previous room" if previous.is_empty() else previous)
	var accessible := "%s, %s. %s." % [id, title, zone] if not zone.is_empty() else "%s, %s." % [id, title]
	if effort > 0:
		accessible += " Effort %d." % effort
	accessible += " " + status_copy
	var role := "primary" if status == "available" else "normal"

	_panel(rect, "paper")
	var inset := Vector2(4.0, clampf((rect.size.y - TARGET - 15.0) / 2.0, 0.0, 4.0))
	var inner := Rect2(rect.position + inset, rect.size - inset * 2.0)
	var caption := _room_caption(title, inner.size.x)
	var height := _button_height(caption)
	if not _fits_button(caption, inner.size.x) or height > inner.size.y:
		caption = id
		height = TARGET
	if inner.size.y < height + 13.0:
		var compact_caption := id + "\n" + stamp
		if not _fits_button(compact_caption, inner.size.x) or _button_height(compact_caption) > inner.size.y:
			compact_caption = id
		_action("ROOM_" + id, compact_caption, inner, role, enabled, accessible)
		return

	var ticket_text := Rect2(inner.position + Vector2(2, 0),
		Vector2(inner.size.x - 4.0, inner.size.y - height))
	var stamp_color := Color("#29564b") if enabled else Color("#7b3041")
	var stamp_line := "%s · %s" % [id, stamp]
	var stamp_width := ticket_text.size.x
	if stamp_width >= 112.0:
		var icon := "cleared" if cleared else ("available" if enabled else "locked")
		_texture(Rect2(ticket_text.end.x - 13.0, ticket_text.position.y, 13.0, 13.0),
			ParcelSkin.tile("controls", icon))
		stamp_width -= 16.0
	_text(stamp_line, Rect2(ticket_text.position, Vector2(stamp_width, minf(16.0, ticket_text.size.y))),
		12, stamp_color)
	if ticket_text.size.y >= 32.0:
		var detail := zone
		if effort > 0:
			detail = "Effort %d" % effort if zone.is_empty() else "%s · Effort %d" % [zone, effort]
		_text(detail, Rect2(ticket_text.position + Vector2(0, 17), Vector2(ticket_text.size.x, 16.0)),
			11, MUTED_INK)
	if ticket_text.size.y >= 44.0:
		_perforate(Rect2(ticket_text.position.x, ticket_text.end.y - 6.0, ticket_text.size.x, 1.0))
	_action("ROOM_" + id, caption, Rect2(inner.position.x, inner.end.y - height, inner.size.x, height),
		role, enabled, accessible)


func _settings_screen(canvas: Vector2, view: Dictionary, portrait: bool) -> void:
	var from_pause := str(view.get("return_from", "title")) == "paused"
	var frame := _menu_frame(canvas, Vector2(640, 438), portrait)
	var subtitle := "Paused rescue" if from_pause else "Rescue preferences"
	var host_muted := bool(view.get("host_muted", false))
	if host_muted:
		subtitle += " · Host muted"
	var inner := _register(frame, "Settings", subtitle)
	var y := inner.position.y + TARGET + GAP
	var body_height := inner.end.y - y
	var pace := int(view.get("pace", 100))
	var pace_note := "Pace changes apply to the next try." if from_pause else "100% standard · 75% practice"
	var mode := str(view.get("motion_mode", "system"))
	var effective := "reduced" if bool(view.get("reduced_motion", false)) else "full"
	var motion_note := "Follows device: %s motion." % effective
	if mode == "reduced":
		motion_note = "Reduces optional effects."
	elif mode == "full":
		motion_note = "Allows optional effects."
	var preferences := [
		{"id": "PACE", "name": "Pace", "value": "%d%%" % pace, "icon": "pace", "hint": pace_note,
			"short": "Next try only" if from_pause else ("Standard" if pace == 100 else "Practice")},
		{"id": "MOTION", "name": "Motion", "value": mode.capitalize(), "icon": "motion", "hint": motion_note,
			"short": effective.capitalize() if mode == "system" else "Optional effects"},
		{"id": "CRT", "name": "CRT", "value": "On" if bool(view.get("crt_enabled", true)) else "Off",
			"icon": "", "hint": "Curved glass and RGB phosphors. Off shows the original pixels.", "short": "Tube picture"},
	]
	if view.has("muted") and not bool(view.get("hosted", false)) and not host_muted:
		preferences.append({
			"id": "SOUND", "name": "Sound", "value": "Off" if bool(view.get("muted", false)) else "On",
			"icon": "sound", "hint": "Mute or unmute game audio.", "short": "Game audio",
		})
	var count := preferences.size()
	var columns := 1 if body_height >= 62.0 * count + GAP * (count - 1) else 2
	var rows := ceili(float(count) / columns)
	var row_height := (body_height - GAP * (rows - 1)) / rows
	var column_width := (inner.size.x - GAP * (columns - 1)) / columns
	for i in count:
		var option: Dictionary = preferences[i]
		var width := inner.size.x if i == count - 1 and i % columns == 0 else column_width
		var rect := Rect2(inner.position.x + (i % columns) * (column_width + GAP),
			y + floori(float(i) / columns) * (row_height + GAP), width, row_height)
		if columns == 1:
			_preference(rect, option.id, option.name, option.value, option.hint, option.icon)
		else:
			_compact_preference(rect, option.id, option.name, option.value, option.short, option.hint)
	_action("BACK", "Back", _back_rect(inner), "quiet", true,
		"Back to paused rescue" if from_pause else "Back to title")


func _compact_preference(rect: Rect2, action: String, label: String, value: String,
		short_hint: String, hint: String) -> void:
	_panel(rect, "paper")
	var inner := rect.grow(-minf(4.0, (rect.size.y - TARGET) / 2.0))
	var button := Rect2(inner.position.x, inner.end.y - TARGET, inner.size.x, TARGET)
	var caption := value
	var title_height := button.position.y - inner.position.y
	if title_height >= 13.0:
		_text("%s · %s" % [label, short_hint], Rect2(inner.position, Vector2(inner.size.x, title_height)),
			11, MUTED_INK, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		caption = "%s: %s" % [label, value]
		if not _fits_button(caption, button.size.x):
			caption = label + "\n" + value
	_action(action, caption, button, "normal", true, "%s: %s. %s" % [label, value, hint])


func _preference(rect: Rect2, action: String, label: String, value: String, hint: String, icon := "") -> void:
	_panel(rect, "paper")
	var inner := rect.grow(-5.0)
	var button_width := clampf(inner.size.x * 0.36, 89.0, 144.0)
	var button := Rect2(inner.end.x - button_width, inner.get_center().y - TARGET / 2.0,
		button_width, TARGET)
	var label_x := inner.position.x + 3.0
	if inner.size.x >= 288.0 and not icon.is_empty():
		_texture(Rect2(label_x, inner.get_center().y - 12.0, 24.0, 24.0), ParcelSkin.tile("controls", icon))
		label_x += 32.0
	var width := button.position.x - label_x - 8.0
	var text_height := minf(64.0, inner.size.y)
	var title_y := inner.get_center().y - text_height * 0.5
	_text(label, Rect2(label_x, title_y, width, 16.0), 16, INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	_text(hint, Rect2(label_x, title_y + 17.0, width, text_height - 17.0), 11, MUTED_INK,
		HORIZONTAL_ALIGNMENT_LEFT, false, true)
	_action(action, value, button, "normal", true, "%s: %s. %s" % [label, value, hint])


func _end_screen(canvas: Vector2, view: Dictionary, portrait: bool) -> void:
	var frame := _menu_frame(canvas, Vector2(864, 538), portrait)
	_panel(frame, "night")
	var inner := frame.grow(-10.0)
	var single_row := inner.size.x >= 416.0 and not portrait
	var height := 54.0 if inner.size.y >= 368.0 else TARGET
	var rail_height := height if single_row else height * 2.0 + GAP
	var body := Rect2(inner.position, Vector2(inner.size.x, inner.size.y - rail_height - GAP))
	var caption_height := 98.0 if body.size.y >= 160.0 else minf(66.0, body.size.y)
	var scene := Rect2(body.position, Vector2(body.size.x, body.size.y - caption_height))
	var caption := Rect2(body.position.x, scene.end.y, body.size.x, caption_height)
	if portrait:
		caption.position.y = body.position.y
		scene.position.y = caption.end.y
	_backdrop(scene, ParcelSkin.HOME)
	var actor_scale := minf(5.0, floorf(minf((scene.size.y - 12.0) / 32.0, scene.size.x / 72.0)))
	if actor_scale >= 1.0:
		var floor_y := scene.end.y - 9.0
		var middle := scene.get_center().x
		_fill(Rect2(middle - 29.0 * actor_scale, floor_y, 58.0 * actor_scale, 2.0), GOLD)
		_texture(Rect2(middle - 28.0 * actor_scale, floor_y - 32.0 * actor_scale,
			32.0 * actor_scale, 32.0 * actor_scale), ParcelSkin.tile("milo", "stop"))
		_texture(Rect2(middle + 9.0 * actor_scale, floor_y - 16.0 * actor_scale,
			16.0 * actor_scale, 16.0 * actor_scale), ParcelSkin.tile("seven", "patched"))

	_fill(caption, INK)
	_fill(Rect2(caption.position, Vector2(caption.size.x, 2.0)), GOLD)
	var headline_height := 34.0 if caption_height >= 82.0 else 24.0
	var text_width := caption.size.x - 12.0
	var left := caption.position.x + 6.0
	_title("Rescue Complete", Rect2(left, caption.position.y + 3.0, text_width, headline_height),
		30, CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	var note := str(view.get("note", "")).strip_edges()
	if note.is_empty():
		note = "Milo thought it was a solo run. It took both of you to get home."
	var note_y := caption.position.y + headline_height + 3.0
	_text(note, Rect2(left, note_y, text_width, caption.end.y - 18.0 - note_y),
		14, CREAM, HORIZONTAL_ALIGNMENT_CENTER, false, true)
	var progress := _progress(view)
	var save := str(view.get("save_status", "")).strip_edges()
	if not save.is_empty():
		progress += " · " + save
	_text(progress, Rect2(left, caption.end.y - 17.0, text_width, 15.0),
		12, MINT, HORIZONTAL_ALIGNMENT_CENTER)

	var y := body.end.y + GAP
	var width := (inner.size.x - 2.0 * GAP) / 3.0 if single_row else (inner.size.x - GAP) / 2.0
	_action("REPLAY_FINALE", "Replay Finale", Rect2(inner.position.x, y,
		width if single_row else inner.size.x, height), "primary", true, "Replay the final delivery")
	_action("LEVELS", "Levels", Rect2(inner.position.x + width + GAP if single_row else inner.position.x,
		y if single_row else y + height + GAP, width, height), "normal", true, "Level Select")
	_action("TITLE", "Title", Rect2(inner.end.x - width,
		y if single_row else y + height + GAP, width, height), "quiet", true, "Return to title")


func _register(frame: Rect2, title: String, subtitle: String) -> Rect2:
	_panel(frame, "night")
	var inner := frame.grow(-8.0)
	var back := _back_rect(inner)
	var width := back.position.x - inner.position.x - GAP
	_title(title, Rect2(inner.position, Vector2(width, 28.0)), 24, CREAM)
	_text(subtitle, Rect2(inner.position.x, inner.position.y + 28.0, width, 18.0), 12, MINT)
	var line_y := inner.position.y + TARGET + 3.0
	_perforate(Rect2(inner.position.x + 2.0, line_y, inner.size.x - 4.0, 1.0))
	return inner


func _notice(canvas: Vector2, heading: String, note: String, leave: String, portrait: bool) -> void:
	_heading = heading
	var frame := _menu_frame(canvas, Vector2(478, 208), portrait)
	if not frame.has_area():
		return
	_panel(frame, "night")
	var inner := frame.grow(-minf(10.0, minf(frame.size.x, frame.size.y) * 0.10))
	var content := inner.size.min(Vector2(452, 188))
	inner = Rect2(inner.get_center() - content / 2.0, content)
	var can_leave := not leave.is_empty() and inner.size.y >= 70.0 and inner.size.x >= 64.0
	var available := inner.size.y - TARGET - 4.0 if can_leave else inner.size.y
	var title_height := minf(60.0, available * 0.56)
	_text(heading, Rect2(inner.position, Vector2(inner.size.x, title_height)),
		20, CREAM, HORIZONTAL_ALIGNMENT_CENTER, false, true)
	var detail_y := inner.position.y + title_height
	var detail_end := inner.position.y + available
	_text(note, Rect2(inner.position.x, detail_y, inner.size.x, detail_end - detail_y),
		13, MINT, HORIZONTAL_ALIGNMENT_CENTER, false, true)
	if can_leave:
		var width := minf(152.0, inner.size.x)
		var label := "Back to title" if leave == "TITLE" and _fits_button("Back to title", width) else "Back"
		_action(leave, label, Rect2(inner.get_center().x - width / 2.0, inner.end.y - TARGET,
			width, TARGET), "quiet")


func _menu_frame(canvas: Vector2, maximum: Vector2, portrait: bool) -> Rect2:
	return _centered(canvas, canvas if portrait else maximum)


func _centered(canvas: Vector2, maximum: Vector2) -> Rect2:
	var margin := minf(24.0, maxf(1.0, minf(canvas.x, canvas.y) * 0.033))
	var extent := (canvas - Vector2.ONE * margin * 2.0).max(Vector2.ZERO).min(maximum)
	return Rect2((canvas - extent) / 2.0, extent)


func _back_rect(inner: Rect2) -> Rect2:
	return Rect2(inner.end.x - 76.0, inner.position.y, 76.0, TARGET)


func _total(view: Dictionary) -> int:
	var rooms: Array = view.get("rooms", [])
	return maxi(0, int(view.get("total", ROOM_COUNT if rooms.is_empty() else rooms.size())))


func _progress(view: Dictionary) -> String:
	var total := _total(view)
	return "%d/%d cleared" % [clampi(int(view.get("cleared", view.get("frontier", 0))), 0, total), total]


func _room_caption(title: String, width: float) -> String:
	var words := title.split(" ", false)
	if words.size() < 2 or _fits_button(title, width):
		return title
	var balanced := title
	var narrowest := INF
	for i in range(1, words.size()):
		var first := " ".join(words.slice(0, i))
		var second := " ".join(words.slice(i))
		var longest := maxf(_button_line_width(first), _button_line_width(second))
		if longest < narrowest:
			balanced = first + "\n" + second
			narrowest = longest
	return balanced


func _button_line_width(text: String) -> float:
	var font := get_theme_default_font()
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		_button_theme.get_font_size("font_size", "Button")).x


func _fits_button(text: String, width: float) -> bool:
	var padding := _button_theme.get_stylebox("normal", "Button").get_minimum_size()
	for line in text.split("\n"):
		if _button_line_width(line) + padding.x > width * _ratio:
			return false
	return true


func _button_height(text: String) -> float:
	var padding := _button_theme.get_stylebox("normal", "Button").get_minimum_size()
	var size_px := _button_theme.get_font_size("font_size", "Button")
	var height := get_theme_default_font().get_height(size_px) * (1 + text.count("\n")) + padding.y
	return maxf(TARGET, ceilf(height / _ratio))


func _action(action: String, label: String, rect: Rect2, role := "normal",
		enabled := true, accessible := "") -> void:
	_actions.append({
		"action": action, "label": label, "rect": Rect2(rect.position * _ratio, rect.size * _ratio),
		"enabled": enabled, "role": role, "accessible": label if accessible.is_empty() else accessible,
	})


func _title(words: String, rect: Rect2, point_size: int, color: Color,
		align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	_heading = words
	_text(words, rect, point_size, color, align, true)


func _text(words: String, rect: Rect2, point_size: int, color: Color,
		align := HORIZONTAL_ALIGNMENT_LEFT, display := false, wrap := false) -> void:
	var pixels := _pixel_rect(rect)
	if words.is_empty() or not pixels.has_area():
		return
	var font := ParcelSkin.DISPLAY_FONT if display else get_theme_default_font()
	var font_size := maxi(1, roundi(point_size * _ratio))
	while font_size > 1 and (font.get_height(font_size) > pixels.size.y
			or (not wrap and font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > pixels.size.x)):
		font_size -= 1
	if font.get_height(font_size) > pixels.size.y:
		return
	if _label_count == _labels.size():
		var new_label := Label.new()
		new_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		new_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		new_label.clip_text = true
		add_child(new_label)
		_labels.append(new_label)
	var label := _labels[_label_count]
	_label_count += 1
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = align
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	label.text = words
	label.position = pixels.position
	label.size = pixels.size
	while wrap and font_size > 1 and label.get_visible_line_count() < label.get_line_count():
		font_size -= 1
		label.add_theme_font_size_override("font_size", font_size)
		label.size = pixels.size
	label.show()


func _perforate(rect: Rect2, vertical := false) -> void:
	var length := rect.size.y if vertical else rect.size.x
	for tick in range(0, int(length) - 2, 7):
		var offset := Vector2(0, tick) if vertical else Vector2(tick, 0)
		_fill(Rect2(rect.position + offset, Vector2(2, 2) if vertical else Vector2(3, 1)), STROKE)


func _pixel_rect(rect: Rect2) -> Rect2:
	var top_left := (rect.position * _ratio).round()
	return Rect2(top_left, (rect.end * _ratio).round() - top_left)


func _fill(rect: Rect2, color: Color) -> void:
	if rect.has_area():
		_paint.append(draw_rect.bind(_pixel_rect(rect), color))


func _panel(rect: Rect2, role: String) -> void:
	if rect.has_area():
		_paint.append(draw_style_box.bind(ParcelSkin.panel(role, _ratio), _pixel_rect(rect)))


func _texture(rect: Rect2, texture: Texture2D) -> void:
	if texture != null and rect.has_area():
		_paint.append(draw_texture_rect.bind(texture, _pixel_rect(rect), false))


func _backdrop(rect: Rect2, texture: Texture2D) -> void:
	if texture == null or not rect.has_area():
		return
	var pixels := _pixel_rect(rect)
	var source_size := texture.get_size()
	var scale_factor := maxf(pixels.size.x / source_size.x, pixels.size.y / source_size.y)
	if scale_factor > 0.0:
		var crop := pixels.size / scale_factor
		_paint.append(draw_texture_rect_region.bind(texture, pixels, Rect2((source_size - crop) / 2.0, crop)))


func _draw() -> void:
	for mark in _paint:
		mark.call()
