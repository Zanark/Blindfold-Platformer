extends Control

signal invoked(action: String)

const ParcelSkin = preload("res://ui/ParcelSkin.gd")
const DispatchMenu = preload("res://ui/DispatchMenu.gd")
const TubeCabinet = preload("res://ui/TubeCabinet.gd")
const STAGE := Vector2(320, 180)
const TARGET := 48.0
const GAP := 8.0
const PITCH := TARGET + GAP
const RAIL_CAPACITY := 5
const FRAME_HEIGHT := 212.0
const CABINET_INSET := 14.0
const PORTRAIT_ASPECT := 9.0 / 16.0
const PORTRAIT_INSET := 8.0
const PORTRAIT_GAP := 8.0
const PORTRAIT_SIDE_MIN := Vector2(480.0, 256.0)
const SLOT_IDS := ["B1", "B2"]
const PAPER := Color("#fff1cc")
const QUIET := Color("#d0bbcc")
const INK := Color("#21152d")
const AMBER := Color("#ffde70")
const MINT := Color("#8ae2c6")
const CORAL := Color("#ffa28e")
const MENU_CAPACITY := 10

const CONTROL_ART := {
	"GO": "go", "CANCEL": "cancel", "PAUSE": "pause", "RESUME": "resume",
	"RETRY": "retry", "REPLAY": "retry", "PACE": "pace", "NEXT": "next",
	"LEVELS": "rooms", "SETTINGS": "motion", "TITLE": "leave",
	"PLACE": "available", "FINISH": "next",
}

enum Source { MOUSE, TOUCH, KEY }

class RailButton extends Button:
	var action := ""
	var role := ""
	var glyph: TextureRect
	var caption: Label

var _area := Vector2.ZERO
var _pixel_ratio := 1.0
var _stage := Rect2()
var _portrait_edition := false
var _portrait_layout := false
var _portrait_envelope := Rect2()
var _portrait_rail := Rect2()
var _portrait_columns := 3
var _per_line := 1
var _depth := 1
var _view := {"screen": "title"}

var _stage_focus: Panel
var _menu_view: DispatchMenu
var _kicker: Label
var _counter: Label
var _heading: Label
var _detail: Label
var _footer: Label
var _edition: Label
var _slots: Array[RailButton] = []
var _actions: Array[RailButton] = []
var _menus: Array[RailButton] = []
var _focus_style: StyleBoxFlat
var _empty_style := StyleBoxEmpty.new()
var _band_style: StyleBox
var _headrect: Rect2
var _head_inset: Rect2
var _footrect: Rect2
var _night_band: StyleBox
var _pause_band: StyleBox
var _result_band: StyleBox
var _portrait_band: StyleBox
var _portrait_strip: StyleBox
var _icon_cache: Dictionary = {}

var _pressed: RailButton
var _source := -1
var _press_id := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_menu_view = DispatchMenu.new()
	_menu_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_menu_view)

	_stage_focus = Panel.new()
	_stage_focus.name = "StageFocus"
	_stage_focus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_focus.accessibility_name = "Rescue stage"
	add_child(_stage_focus)
	_stage_focus.focus_entered.connect(_draw_stage_focus)
	_stage_focus.focus_exited.connect(_draw_stage_focus)
	for id in CONTROL_ART.values():
		_glyph("controls", id)
	for id in SLOT_IDS:
		_slots.append(_new_button("Shelf" + id))
	for label in ["Go", "Cancel", "PauseResume", "Retry", "Pace"]:
		_actions.append(_new_button("Rail" + label))

	_kicker = _new_label(MINT, HORIZONTAL_ALIGNMENT_LEFT)
	_counter = _new_label(AMBER, HORIZONTAL_ALIGNMENT_RIGHT)
	_heading = _new_label(PAPER)
	_detail = _new_label(PAPER)
	_footer = _new_label(QUIET)
	_edition = _new_label(MINT)
	_heading.add_theme_font_override("font", ParcelSkin.DISPLAY_FONT)
	for slot in MENU_CAPACITY:
		_menus.push_back(_new_button("MenuAction%d" % slot))
	_apply_theme()
	_refresh(true)


func fit(area: Vector2, pixel_ratio: float, portrait_edition := false) -> Rect2:
	# The caller supplies viewport units per CSS pixel, not a second pointer transform.
	var ratio := pixel_ratio if is_finite(pixel_ratio) and pixel_ratio > 0.0 else 1.0
	var physical := area.max(Vector2.ZERO) if area.is_finite() else Vector2.ZERO
	if physical == _area and ratio == _pixel_ratio and portrait_edition == _portrait_edition:
		return _stage
	var changed_theme := ratio != _pixel_ratio or portrait_edition != _portrait_edition
	var was_fitted := _stage.has_area()
	_cancel_press()
	_pixel_ratio = ratio
	_portrait_edition = portrait_edition
	_area = physical
	size = _area
	_stage = Rect2()
	var css := _area / ratio
	if _portrait_edition:
		_portrait_layout = not (css.x > css.y and css.x >= PORTRAIT_SIDE_MIN.x)
		_fit_portrait(css)
	else:
		_portrait_layout = false
		_fit_standard(css)
	if is_node_ready():
		if changed_theme:
			_apply_theme()
		_refresh(was_fitted != _stage.has_area())
	return _stage


func _fit_standard(css: Vector2) -> void:
	_per_line = mini(RAIL_CAPACITY, floori((minf(css.x, css.y) + GAP) / PITCH))
	if _per_line > 0:
		_depth = ceili(float(RAIL_CAPACITY) / _per_line)
		var reserve := _depth * PITCH
		var landscape := css.x > css.y
		var left := reserve + CABINET_INSET if landscape else 8.0
		var right := left
		if landscape and _per_line == RAIL_CAPACITY and css.y >= 320.0:
			right += clampf((css.x - 620.0) * 0.18, 0.0, 88.0)
		var span := css - Vector2(left + right, 24.0 if landscape else 2.0 * reserve)
		var stage_scale := minf(span.x / STAGE.x, span.y / FRAME_HEIGHT)
		if stage_scale > 0.0:
			var stage_size := STAGE * stage_scale
			var origin := Vector2(left + (span.x - stage_size.x) / 2.0, (css.y - stage_size.y) / 2.0)
			_stage = _physical_rect(Rect2(origin, stage_size))


func _fit_portrait(css: Vector2) -> void:
	var stacked := _portrait_layout
	if not stacked and css.y < PORTRAIT_SIDE_MIN.y:
		return
	var width := minf(css.x, maxf(STAGE.x, css.y * PORTRAIT_ASPECT)) if stacked else minf(css.x, 1040.0)
	var extent := Vector2(width, minf(css.y, width / PORTRAIT_ASPECT) if stacked else css.y)
	var envelope := Rect2((css - extent) * 0.5, extent)
	_portrait_envelope = _physical_rect(envelope)
	var content := envelope.grow(-PORTRAIT_INSET)
	if not stacked:
		_per_line = mini(RAIL_CAPACITY, floori((content.size.y + GAP) / PITCH))
		_depth = ceili(float(RAIL_CAPACITY) / _per_line)
		var side := _depth * PITCH + GAP
		content = content.grow_individual(-side, 0.0, -side, 0.0)
	if content.size.x < 3.0 * TARGET + 2.0 * PORTRAIT_GAP:
		return

	# All space is reserved from the fit, not from which actions are currently visible.
	_portrait_columns = 4 if content.size.x >= 4.0 * TARGET + 3.0 * PORTRAIT_GAP else 3
	var tall := extent.y >= 440.0
	var key_h := clampf(TARGET + (extent.y - 360.0) * 0.075, TARGET, 68.0)
	var rail_h := 2.0 * key_h + PORTRAIT_GAP if stacked else 0.0
	var footer_h := 40.0 if tall or not stacked else 18.0
	var available := content.size.y - rail_h - footer_h - 2.0 * PORTRAIT_GAP
	# Reserve the lower landing for the adapter's 16-world-pixel touch lift.
	var lift_ratio := 16.0 / STAGE.y
	var head_h := minf(128.0 if tall else 100.0, available - 54.0 * (1.0 + lift_ratio) - 8.0)
	if head_h < 72.0:
		return
	var stage_h := minf(content.size.x * STAGE.y / STAGE.x, (available - head_h - 8.0) / (1.0 + lift_ratio))
	var thumb := stage_h * lift_ratio + 8.0
	var chrome_h := head_h + rail_h + footer_h + thumb + 2.0 * PORTRAIT_GAP
	var picture := Vector2(stage_h * STAGE.x / STAGE.y, stage_h)
	var top := content.position.y + (content.size.y - stage_h - chrome_h) * 0.42
	var stage_origin := Vector2(content.get_center().x - picture.x / 2.0,
		top + head_h + PORTRAIT_GAP)
	_stage = _physical_rect(Rect2(stage_origin, picture))
	_headrect = _physical_rect(Rect2(content.position.x, top, content.size.x, head_h))
	_head_inset = _headrect.grow_individual(-8.0 * _pixel_ratio, -4.0 * _pixel_ratio,
		-8.0 * _pixel_ratio, -4.0 * _pixel_ratio)
	var rail_top := stage_origin.y + picture.y + thumb
	_portrait_rail = _physical_rect(Rect2(content.position.x, rail_top, content.size.x, rail_h))
	_footrect = _physical_rect(Rect2(content.position.x, rail_top + rail_h + PORTRAIT_GAP,
		content.size.x, footer_h))


func _physical_rect(css_rect: Rect2) -> Rect2:
	return Rect2(css_rect.position * _pixel_ratio, css_rect.size * _pixel_ratio)


func render(view: Dictionary) -> bool:
	if view == _view:
		return false
	var refocus: bool = (view.get("screen", "title") != _view.get("screen", "title")
		or view.get("level_id", "") != _view.get("level_id", "")
		or view.get("confirm", "") != _view.get("confirm", "")
		or view.get("fits", true) != _view.get("fits", true)
		or (view.get("screen") == "paused" and bool(view.get("can_resume", true))
			and not bool(_view.get("can_resume", true))))
	if refocus:
		_cancel_press()
	_view = view.duplicate()
	if is_node_ready():
		_refresh(refocus)
	return true


func focus_stage() -> void:
	_focus(_stage_focus)


func focus_resume() -> void:
	if not is_node_ready() or _screen() != "paused":
		return
	var confirm := str(_view.get("confirm", ""))
	if confirm.is_empty():
		_focus(_actions[2])
	else:
		focus_slot(confirm)


func focus_slot(id: String) -> void:
	var index := SLOT_IDS.find(id)
	if index >= 0 and index < _slots.size():
		_focus(_slots[index])


func has_stage_focus() -> bool:
	return is_instance_valid(_stage_focus) and _stage_focus.has_focus()


func owns_pointer_press() -> bool:
	return _pressed != null and _source != Source.KEY


func slot_at(point: Vector2) -> String:
	if not _is_live(_screen()):
		return ""
	for i in _slots.size():
		var button := _slots[i]
		if button.visible and not button.disabled and button.get_rect().has_point(point):
			return SLOT_IDS[i]
	return ""


func control_at(point: Vector2) -> bool:
	for button in _slots + _actions + _menus:
		if button.visible and button.get_rect().has_point(point):
			return true
	return false


func geometry() -> Dictionary:
	var buttons := {}
	var enabled := {}
	var focused := "stage" if has_stage_focus() else ""
	if is_node_ready():
		for button: RailButton in _slots + _actions + _menus:
			if not button.visible:
				continue
			var id := button.action.to_lower().trim_prefix("take_")
			var rect := button.get_rect()
			buttons[id] = [rect.position.x, rect.position.y, rect.size.x, rect.size.y]
			enabled[id] = not button.disabled
			if button.has_focus():
				focused = id
	var header := {}
	var menu_visible := is_instance_valid(_menu_view) and _menu_view.visible
	if is_node_ready() and not menu_visible:
		header["paper"] = _screen() in ["paused", "miss", "clear"]
		header["panel"] = _rect_array(_headrect)
		header["inset"] = _rect_array(_head_inset)
		header["status"] = _rect_array(_heading.get_rect()) if _heading.visible else []
		header["room"] = _kicker.text if _kicker.visible else ""
		header["progress"] = _counter.text if _counter.visible else ""
		if _portrait_edition:
			header["room_rect"] = _rect_array(_kicker.get_rect()) if _kicker.visible else []
			header["progress_rect"] = _rect_array(_counter.get_rect()) if _counter.visible else []
			header["goal"] = _detail.text if _detail.visible else ""
			header["goal_rect"] = _rect_array(_detail.get_rect()) if _detail.visible else []
	return {
		"viewport": [_area.x, _area.y],
		"stage": _rect_array(_stage),
		"envelope": _rect_array(_portrait_envelope if _portrait_edition else Rect2(Vector2.ZERO, _area)),
		"buttons": buttons,
		"button_enabled": enabled,
		"focus": focused,
		"heading": _menu_view.shown_heading() if menu_visible else (
			_heading.text if is_instance_valid(_heading) and _heading.visible else ""),
		"header": header,
		"portrait_edition": _portrait_edition,
		"portrait_layout": _portrait_layout,
		"zone": str(_view.get("zone", "")),
		"save_status": str(_view.get("save_status", "")),
		"muted": bool(_view.get("muted", false)),
	}


func _rect_array(rect: Rect2) -> Array:
	return [rect.position.x, rect.position.y, rect.size.x, rect.size.y]


func _refresh(refocus: bool) -> void:
	var old_focus := get_viewport().gui_get_focus_owner()
	var focus_was_here := old_focus != null and old_focus.get_parent() == self
	var old_menu := old_focus as RailButton
	var menu_action := old_menu.action if old_menu != null and old_menu in _menus else ""
	var screen := _screen()
	var live := _is_live(screen)
	var in_room := live or screen in ["paused", "miss", "clear"]
	var fitted := _stage.has_area() and bool(_view.get("fits", true))
	_stage_focus.visible = fitted and live
	_stage_focus.focus_mode = Control.FOCUS_ALL if _stage_focus.visible else Control.FOCUS_NONE
	if screen == "gift":
		_stage_focus.accessibility_description = \
			"Take the gift with 1 or 2. Arrows aim for your friend's feet. Enter places. Escape cancels the aim."
	else:
		_stage_focus.accessibility_description = \
			"Space starts the walk. 1 or 2 takes a box. Arrows aim. Enter places."
	_put(_stage_focus, Rect2(_stage.get_center().x - 16.0 * _pixel_ratio,
		_stage.end.y + 3.0 * _pixel_ratio, 32.0 * _pixel_ratio, 3.0 * _pixel_ratio))
	_draw_stage_focus()

	_menu_view.visible = not fitted or not in_room
	if _menu_view.visible:
		for button in _slots + _actions:
			_set_button(button, "", "")
		for label in [_kicker, _counter, _heading, _detail, _footer, _edition]:
			label.hide()
		var menu_view := _view.duplicate()
		menu_view["fits"] = fitted
		menu_view["portrait_edition"] = _portrait_edition
		_layout_dispatch_menu(_menu_view.present(_area, _pixel_ratio, menu_view))
	else:
		for button in _menus:
			_set_button(button, "", "")
		_configure_rails(screen)
		if _portrait_layout:
			_layout_portrait_rail()
		else:
			_layout_rail(_slots, false)
			_layout_rail(_actions, true)
		_layout_status(screen)

	var current_focus := get_viewport().gui_get_focus_owner()
	if refocus:
		_focus_primary(screen)
	elif _menu_view.visible and not menu_action.is_empty():
		if current_focus == null or old_menu.action != menu_action:
			_focus_menu(menu_action)
	elif focus_was_here and current_focus == null:
		_focus_primary(screen)
	elif current_focus == null and screen == "paused":
		focus_resume()
	queue_redraw()


func _layout_dispatch_menu(specs: Array[Dictionary]) -> void:
	for index in _menus.size():
		var button := _menus[index]
		if index >= specs.size():
			_set_button(button, "", "")
			continue
		var spec: Dictionary = specs[index]
		_set_button(button, spec.action, spec.label, spec.enabled, spec.get("accessible", ""),
			spec.role)
		_put(button, spec.rect)


func _configure_rails(screen: String) -> void:
	var live := _is_live(screen)
	var gift := screen == "gift"
	var final_clear := screen == "clear" and bool(_view.get("final_clear", false))
	var compact := _portrait_layout and _portrait_columns == 3
	var held := str(_view.get("held", ""))
	var confirm := str(_view.get("confirm", ""))
	var paused := screen == "paused"
	var can_resume := paused and bool(_view.get("can_resume", true))
	for i in _slots.size():
		var id: String = SLOT_IDS[i]
		var box_state := str(_view.get(id.to_lower() + "_state", ""))
		var available := live and held.is_empty() and bool(_view.get("can_take_" + id.to_lower(), false))
		var reserved := paused and confirm == id
		var hint := "Keep" if reserved else ("Take" if available else ("Held" if held == id else ""))
		if hint.is_empty():
			match box_state:
				"timed":
					hint = "Due"
				"filed":
					hint = "Filed"
				"spent", "lost":
					hint = "Used"
				"":
					hint = "-"
				_:
					hint = "Away"
		var slot_glyph: Texture2D = null
		if available or held == id or reserved:
			slot_glyph = _glyph("seven", "packed") if id == "B1" and _view.get("level_id") == "L01" \
				else _glyph("wood", "whole")
		else:
			var display_icon := "locked" if box_state in ["", "filed", "timed"] else "cleared"
			slot_glyph = _glyph("controls", display_icon)
		var caption := "%s %s" % [hint, id] if _portrait_edition and available else hint
		var accessible := "Take the gift" if gift and available else "%s %s" % [id, hint]
		_set_button(_slots[i], "TAKE_" + id, caption, available or (reserved and can_resume),
			"Continue with " + id if reserved else accessible,
			"primary" if reserved else "slot", slot_glyph)

	if screen == "miss" or screen == "clear":
		if final_clear:
			_set_button(_actions[0], "FINISH", "Finish", true, "Finish the campaign", "primary")
		elif screen == "clear" and bool(_view.get("has_next", false)):
			_set_button(_actions[0], "NEXT", "Next", true, "Next room", "primary")
		else:
			_set_button(_actions[0], "", "")
		if compact:
			_set_button(_actions[1], "TITLE", "Title", true, "Return to title", "quiet")
		else:
			_set_button(_actions[1], "", "")
		_set_button(_actions[2], "LEVELS", "Rooms", true, "Room select", "quiet")
		_set_button(_actions[3], "REPLAY" if screen == "clear" else "RETRY",
			"Replay" if screen == "clear" else "Retry", true, "Replay room" if screen == "clear" else "Retry room",
			"normal" if _actions[0].visible else "primary")
		if compact:
			_set_button(_actions[4], "", "")
		else:
			_set_button(_actions[4], "TITLE", "Title", true, "Return to title", "quiet")
		return

	var pace := int(_view.get("pace", 100))
	var pending := pace != int(_view.get("active_pace", pace))
	var can_change_pace := screen == "ready" or (paused and confirm.is_empty())
	if gift:
		_set_button(_actions[0], "PLACE", "Place", not held.is_empty(), "Place the gift at the aim point", "primary")
	else:
		_set_button(_actions[0], "TITLE" if paused else "GO", "Title" if paused else "Go",
			paused or screen == "ready", "", "quiet" if paused else "primary")
	var cancel_name := "Cancel gift aim" if gift else "Cancel aim"
	_set_button(_actions[1], "SETTINGS" if paused else "CANCEL", "Settings" if paused else "Cancel",
		(confirm.is_empty() if paused else live and not held.is_empty()), "Settings" if paused else cancel_name, "quiet")
	_set_button(_actions[2], "RESUME" if paused else "PAUSE", "Resume" if paused else "Pause",
		live or (can_resume and confirm.is_empty()), "", "primary" if paused else "normal")
	_set_button(_actions[3], "RETRY", "Retry", true, "Retry room", "quiet")
	var pace_caption := "%d%%*" if pending else "%d%%"
	_set_button(_actions[4], "" if compact else "PACE", pace_caption % pace, can_change_pace,
		"%d percent pace. %s" % [pace, "Applies to the next try." if pending else "Change pace."], "quiet")


func _layout_portrait_rail() -> void:
	var gap := PORTRAIT_GAP * _pixel_ratio
	var key_size := Vector2((_portrait_rail.size.x - (_portrait_columns - 1) * gap) / _portrait_columns,
		(_portrait_rail.size.y - gap) * 0.5)
	var grid := [0, 1, 2, 3, 4, 5, -1] if _portrait_columns == 3 \
		else [0, 1, 3, 2, 7, 6, 4]
	var controls := _slots + _actions
	for i in controls.size():
		var cell := int(grid[i])
		if cell >= 0:
			_put(controls[i], Rect2(_portrait_rail.position + Vector2(cell % _portrait_columns,
				floori(float(cell) / _portrait_columns)) * (key_size + Vector2.ONE * gap), key_size))


func _layout_rail(buttons: Array[RailButton], actions: bool) -> void:
	var target := TARGET * _pixel_ratio
	var gap := GAP * _pixel_ratio
	var pitch := PITCH * _pixel_ratio
	var landscape := _area.x > _area.y
	var clearance := _stage.size.y * (FRAME_HEIGHT - STAGE.y) / (2.0 * STAGE.y)
	for i in buttons.size():
		var line := floori(float(i) / _per_line)
		var index := i % _per_line
		var count := mini(_per_line, buttons.size() - line * _per_line)
		var length := count * pitch - gap
		var point: Vector2
		if _portrait_edition:
			point.x = _headrect.end.x + gap + line * pitch if actions \
				else _headrect.position.x - (line + 1) * pitch
			point.y = (_area.y - length) / 2.0 + index * pitch
		elif landscape:
			if actions:
				var well := _area.x - _stage.end.x
				var gutter := maxf(gap, (well - _depth * pitch) * 0.43)
				point.x = _stage.end.x + gutter + line * pitch
			else:
				point.x = _stage.position.x - (line + 1) * pitch - 1.0 * _pixel_ratio
			point.y = (_area.y - length) / 2.0 + index * pitch
		else:
			point.x = (_area.x - length) / 2.0 + index * pitch
			point.y = (_stage.position.y - clearance - (_depth - line) * pitch if actions
				else _stage.end.y + clearance + gap + line * pitch)
		_put(buttons[i], Rect2(point, Vector2(target, target)))


func _layout_status(screen: String) -> void:
	var scale := _pixel_ratio
	var room := "%s / %s" % [_view.get("level_id", ""), _view.get("title", "")]
	var count := "%d/%d" % [int(_view.get("cleared", 0)), int(_view.get("total", 4))]
	var active_pace := int(_view.get("active_pace", _view.get("pace", 100)))
	var note := str(_view.get("note", ""))
	var instruction := str(_view.get("instruction", ""))
	var held := str(_view.get("held", ""))
	var detail := instruction
	var keys := "1/2 Take   /   Arrows Aim   /   Enter Drop   /   P Pause"
	var status := "Ready"
	if screen == "ready":
		keys = "Tap crate, then tap board." if _portrait_edition \
			else "Space Go   /   1-2 Take   /   P Pause"
	elif screen == "running":
		status = "Walking" if held.is_empty() else "%s in hand" % held
		detail = "Find a box. Keep an eye on his shoes." if held.is_empty() \
			else "Drag and release, or choose a spot and tap."
		if _portrait_edition:
			if not instruction.is_empty():
				detail = instruction
			keys = "Tap board or drag to place." if not held.is_empty() else ""
	elif screen == "gift":
		status = "The handoff"
		detail = "Take the gift. Place it at your friend's feet."
		if not held.is_empty():
			detail = "Aim at your friend's feet. Tap to place."
		keys = "Tap beneath your friend's feet." if _portrait_edition \
			else "Aim for your friend's feet.   /   Enter Place   /   Esc Cancel"
	elif screen == "paused":
		note = ""
		var confirm := str(_view.get("confirm", ""))
		status = "Rescue paused" if confirm.is_empty() else "Continue with " + confirm
		detail = str(_view.get("pause_reason", ""))
		if not confirm.is_empty():
			detail = "The crate is still yours. Select %s on the shelf." % confirm
		elif detail.is_empty():
			detail = "Resume when you are ready."
		keys = "Your run is frozen. Nothing moves until Resume."
		if active_pace != int(_view.get("pace", active_pace)):
			keys = "Pace changes apply to the next try."
	elif screen == "miss":
		status = "Delivery mix-up" if bool(_view.get("tray_loaded", false)) else "Missed the catch"
		detail = "Retry starts this room from the rack."
		keys = "The case returns on Retry. Earned clears stay."
	elif screen == "clear":
		if bool(_view.get("final_clear", false)):
			status = "Gift delivered"
			detail = "Choose Finish when you are ready."
			keys = "Finish opens the ending. Replay keeps your clear."
		else:
			status = "Room cleared" if bool(_view.get("has_next", false)) else "Playtest complete"
			detail = "Choose Next when ready, or replay this room."
			keys = "Next waits for you. Replay keeps your clear." if bool(_view.get("has_next", false)) \
				else "%d rooms cleared." % int(_view.get("total", 4))

	var message := note if not note.is_empty() else detail
	var receipt := screen in ["miss", "clear"]
	var paper_band := receipt or screen == "paused"
	_band_style = _result_band if receipt else (_pause_band if paper_band else _night_band)
	if _portrait_edition and not paper_band:
		_band_style = _portrait_band
	_heading.add_theme_color_override("font_color", INK if paper_band else PAPER)
	_detail.add_theme_color_override("font_color", INK if paper_band else PAPER)
	_kicker.add_theme_color_override("font_color", INK if paper_band else MINT)
	_counter.add_theme_color_override("font_color", INK if paper_band else AMBER)
	if _portrait_edition:
		_layout_portrait_status(room, count, active_pace, status, message, keys)
		return

	_edition.hide()
	var clearance := _stage.size.y * (FRAME_HEIGHT - STAGE.y) / (2.0 * STAGE.y)
	var reserve := _depth * PITCH * scale
	var stacked := _area.x <= _area.y
	var cap := maxf(0.0, _stage.position.y - (clearance + reserve if stacked else 3.0 * scale))
	var width := minf(_area.x - 16.0 * scale if stacked else
		maxf(_stage.size.x, minf(_area.x - 16.0 * scale, 360.0 * scale)), 830.0 * scale)
	var left := (_area.x - width) / 2.0
	var head_h := minf(cap, (110.0 if stacked else 92.0) * scale)
	_headrect = Rect2(left, (cap - head_h) / 2.0, maxf(0.0, width), head_h)
	_head_inset = _headrect
	if head_h >= 27.0 * scale and width >= 60.0 * scale:
		_head_inset.position += Vector2(9.0, 5.0) * scale
		_head_inset.size -= Vector2(18.0, 10.0) * scale
	var foot_y := _stage.end.y + clearance + (reserve if stacked else 0.0)
	if _area.y - foot_y < 24.0 * scale and not stacked:
		foot_y = _stage.end.y + 4.0 * scale
	_footrect = Rect2(left, foot_y, width, maxf(0.0, _area.y - foot_y))
	var head := _head_inset
	var prominent := head.size.y >= 77.0 * scale
	_kicker.hide()
	_counter.hide()
	_detail.hide()
	var row_font := 22 if prominent else 14
	var phase_height := _line_height(_heading, row_font)
	var counter := "%s / %d%%" % [count, active_pace]
	var draw_label := head.size.y >= phase_height
	var layered := head.size.y >= 44.0 * scale and head.size.x >= 228.0 * scale
	if draw_label and layered:
		var line_y := head.position.y
		var kicker_h := _line_height(_kicker, 11) + (3.0 if prominent else 1.0) * scale
		var counter_w := minf(98.0 * scale, head.size.x * 0.28)
		_line(_kicker, room.to_upper(), Rect2(head.position,
			Vector2(head.size.x - counter_w - 6.0 * scale, kicker_h)), 11)
		_line(_counter, counter, Rect2(head.end.x - counter_w, line_y, counter_w, kicker_h), 11)
		line_y += kicker_h
		var heading_h := minf(phase_height + 2.0 * scale, head.end.y - line_y)
		_line(_heading, status, Rect2(head.position.x, line_y, head.size.x, heading_h), row_font)
		line_y += heading_h
		_line(_detail, message, Rect2(head.position.x, line_y, head.size.x, head.end.y - line_y),
			14 if prominent else 12, true)
	elif draw_label:
		var status_w := ceilf(ParcelSkin.DISPLAY_FONT.get_string_size(status,
			HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(1, roundi(row_font * scale))).x) + 10.0 * scale
		var right := minf(91.0 * scale, head.size.x * 0.25)
		var side := (head.size.x - status_w) / 2.0
		if side >= 44.0 * scale:
			_line(_kicker, room.to_upper(), Rect2(head.position, Vector2(side, head.size.y)), 11)
			_line(_counter, counter, Rect2(head.end.x - minf(right, side), head.position.y,
				minf(right, side), head.size.y), 11)
			_line(_heading, status, Rect2(head.position.x + side, head.position.y, status_w, head.size.y),
				row_font)
		else:
			_line(_heading, status, head, row_font)
	else:
		_heading.hide()
	var foot_h := minf(_footrect.size.y, 56.0 * scale)
	var foot_top := _footrect.position.y + minf((_footrect.size.y - foot_h) / 2.0, 20.0 * scale)
	var foot_text := keys if _detail.visible else message
	if not _heading.visible:
		foot_text = status + " / " + message
	_line(_footer, foot_text,
		Rect2(_footrect.position.x, foot_top, _footrect.size.x, foot_h), 12, true)


func _layout_portrait_status(room: String, count: String, pace: int, status: String,
		goal: String, keys: String) -> void:
	var scale := _pixel_ratio
	var roomy := _headrect.size.y >= 108.0 * scale or not _portrait_layout
	var head := _head_inset
	var y := head.position.y
	var title_size := 17 if roomy else 13
	var title_h := _line_height(_kicker, title_size)
	_line(_kicker, room, Rect2(head.position, Vector2(head.size.x, title_h)), title_size)
	y += title_h

	var progress := "%s cleared" % count
	var progress_size := 12 if roomy else 11
	var progress_w := _line_width(_counter, progress, progress_size) + scale
	var phase_w := head.size.x - progress_w - 8.0 * scale
	var phase_size := 18 if roomy else 14
	while phase_size > 10 and _line_width(_heading, status, phase_size) > phase_w:
		phase_size -= 1
	var row_h := maxf(_line_height(_counter, progress_size), _line_height(_heading, phase_size))
	_line(_heading, status, Rect2(head.position.x, y, phase_w, row_h), phase_size)
	_line(_counter, progress, Rect2(head.end.x - progress_w, y, progress_w, row_h), progress_size)
	y += row_h
	_line(_detail, goal, Rect2(head.position.x, y, head.size.x, head.end.y - y),
		13 if roomy else 11, true)

	var strip := _footrect.grow_individual(-6.0 * scale, 0.0, -6.0 * scale, 0.0)
	var marker_h := 18.0 * scale if strip.size.y >= 36.0 * scale else 0.0
	_line(_edition, "PORTRAIT EDITION", Rect2(strip.position.x, strip.end.y - marker_h,
		strip.size.x, marker_h), 11)
	var readout: Array[String] = []
	var save := str(_view.get("save_status", ""))
	if not save.is_empty():
		readout.append(save)
	if _view.has("muted") and not bool(_view.get("hosted", false)) and not bool(_view.get("host_muted", false)):
		readout.append("Sound off" if bool(_view["muted"]) else "Sound on")
	if pace != 100:
		readout.append("%d%% pace" % pace)
	var quick_tip := str(_view.get("level_id", "")) == "L01" and _is_live(_screen()) and not keys.is_empty()
	var footer_copy := keys if quick_tip or readout.is_empty() else "  /  ".join(readout)
	_line(_footer, footer_copy, Rect2(strip.position, Vector2(strip.size.x, strip.size.y - marker_h)), 11)


func _focus_primary(screen: String) -> void:
	if _menu_view.visible:
		_focus_menu()
	elif _stage_focus.visible:
		focus_stage()
	elif screen == "paused":
		focus_resume()
		if get_viewport().gui_get_focus_owner() == null:
			_focus(_actions[3])
	elif screen == "miss" or screen == "clear":
		_focus(_actions[0] if _actions[0].visible and not _actions[0].disabled else _actions[3])


func _focus_menu(previous_action := "") -> void:
	var first: RailButton
	for control in _menus:
		if not control.visible or control.disabled:
			continue
		if control.action == previous_action:
			_focus(control)
			return
		if first == null:
			first = control
	_focus(first)


func _focus(control: Control) -> void:
	if is_instance_valid(control) and control.is_visible_in_tree() and control.focus_mode != Control.FOCUS_NONE:
		control.grab_focus()


func _screen() -> String:
	return str(_view.get("screen", "title"))


func _is_live(screen: String) -> bool:
	return screen in ["ready", "running", "gift"]


func _new_button(node_name: String) -> RailButton:
	var button := RailButton.new()
	button.name = node_name
	button.clip_text = true
	button.glyph = TextureRect.new()
	button.glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	button.glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	button.glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(button.glyph)
	button.caption = _new_label(INK, HORIZONTAL_ALIGNMENT_CENTER, button)
	button.resized.connect(_layout_button_face.bind(button))
	button.gui_input.connect(_button_input.bind(button))
	button.focus_exited.connect(_button_blurred.bind(button))
	add_child(button)
	return button


func _glyph(sheet: String, key: String) -> Texture2D:
	var id := sheet + ":" + key
	if not _icon_cache.has(id):
		_icon_cache[id] = ParcelSkin.tile(sheet, key)
	return _icon_cache[id]


func _set_button(button: RailButton, action: String, caption: String, enabled := true, accessible := "",
		role := "normal", glyph: Texture2D = null) -> void:
	if button == _pressed and (button.action != action or not enabled):
		_cancel_press()
	button.action = action
	button.visible = not action.is_empty()
	button.disabled = not enabled or action.is_empty()
	button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL
	var skin_role := role
	if button in _slots:
		skin_role = ("primary" if role == "primary" else "normal") if _portrait_edition \
			else ("tv_primary" if role == "primary" else "tv_slot")
	elif button in _actions:
		skin_role = ("primary" if role == "primary" else "normal") if _portrait_edition \
			else ("tv_primary" if role == "primary" else "tv")
	if button.role != skin_role:
		button.role = skin_role
		ParcelSkin.button(button, skin_role, _pixel_ratio)
	var icon := glyph
	if icon == null and action in CONTROL_ART and button in _actions:
		icon = _glyph("controls", CONTROL_ART[action])
	button.glyph.texture = icon
	button.glyph.modulate = Color(1, 1, 1, 0.60) if button.disabled else Color.WHITE
	button.text = "" if icon != null else caption
	button.caption.text = caption if icon != null else ""
	button.caption.add_theme_color_override("font_color", QUIET if button.disabled else INK)
	button.accessibility_name = caption.replace("\n", " ") if accessible.is_empty() else accessible
	_layout_button_face(button)


func _layout_button_face(button: RailButton) -> void:
	var scale := _pixel_ratio
	var icon := button.glyph.texture != null and button.visible
	button.glyph.visible = icon
	button.caption.visible = icon
	if not icon:
		return
	var pressed := float(button.button_pressed) * scale
	var w := button.size.x
	var h := button.size.y
	_put(button.glyph, Rect2(w * 0.18, h * 0.10 + pressed, w * 0.64, h * 0.47))
	_put(button.caption, Rect2(2.0 * scale, h * 0.55 + pressed,
		maxf(0.0, w - 4.0 * scale), h * 0.37))
	var caption_size := 13.0 if _portrait_edition and w >= 58.0 * scale and h >= 53.0 * scale else 11.0
	button.caption.add_theme_font_size_override("font_size", maxi(1, roundi(caption_size * scale)))


func _button_input(event: InputEvent, button: RailButton) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		button.accept_event()
		if event.device != InputEvent.DEVICE_ID_EMULATION:
			_gesture(button, Source.MOUSE, 0, event, Rect2(Vector2.ZERO, button.size).has_point(event.position))
	elif event is InputEventScreenTouch:
		button.accept_event()
		_gesture(button, Source.TOUCH, event.index, event, Rect2(Vector2.ZERO, button.size).has_point(event.position))
	elif event is InputEventKey and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		if event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
			if not event.pressed and _source == Source.KEY and _press_id == event.keycode:
				_cancel_press()
			return
		button.accept_event()
		if not event.echo:
			_gesture(button, Source.KEY, event.keycode, event, button.has_focus())


func _gesture(button: RailButton, source: int, id: int, event: InputEvent, inside: bool) -> void:
	if event.is_pressed():
		if _pressed == null and inside and not button.disabled and not event.is_canceled():
			_focus(button)
			_pressed = button
			_source = source
			_press_id = id
			button.set_pressed_no_signal(true)
			_layout_button_face(button)
	elif _pressed == button and _source == source and _press_id == id:
		var action := button.action if inside and not event.is_canceled() and not button.disabled else ""
		_cancel_press()
		if not action.is_empty():
			invoked.emit(action)


func _button_blurred(button: RailButton) -> void:
	if button == _pressed:
		_cancel_press()


func _cancel_press() -> void:
	if is_instance_valid(_pressed):
		_pressed.set_pressed_no_signal(false)
		_layout_button_face(_pressed)
	_pressed = null
	_source = -1
	_press_id = -1


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_cancel_press()


func _draw_stage_focus() -> void:
	if _focus_style != null:
		_stage_focus.add_theme_stylebox_override("panel", _focus_style if has_stage_focus() else _empty_style)


func _new_label(color: Color, alignment := HORIZONTAL_ALIGNMENT_CENTER, parent: Node = null) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_color_override("font_color", color)
	(self if parent == null else parent).add_child(label)
	return label


func _line(label: Label, words: String, rect: Rect2, css_size: int, wrap := false) -> void:
	var font_size := maxi(1, roundi(css_size * _pixel_ratio))
	var line_height := _line_height(label, css_size)
	label.visible = not words.is_empty() and rect.size.x > 0.0 and rect.size.y >= line_height
	if not label.visible:
		return
	label.add_theme_font_size_override("font_size", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	label.max_lines_visible = maxi(1, floori(rect.size.y / line_height))
	label.text = words
	if not wrap:
		label.reset_size()
	_put(label, rect)


func _line_height(label: Label, css_size: int) -> float:
	var font_size := maxi(1, roundi(css_size * _pixel_ratio))
	return ceilf(label.get_theme_font("font").get_height(font_size))


func _line_width(label: Label, words: String, css_size: int) -> float:
	var font_size := maxi(1, roundi(css_size * _pixel_ratio))
	return ceilf(label.get_theme_font("font").get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)


func _put(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = rect.size.max(Vector2.ZERO)


func _apply_theme() -> void:
	theme = ParcelSkin.theme(_pixel_ratio)
	for label in [_counter, _heading, _detail]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if label == _counter \
			else (HORIZONTAL_ALIGNMENT_LEFT if _portrait_edition else HORIZONTAL_ALIGNMENT_CENTER)
	_focus_style = _box(Color("#eac477"), AMBER, 1, 2)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		_focus_style.set_expand_margin(side, 0.0)
	_night_band = ParcelSkin.panel("night", _pixel_ratio)
	_pause_band = ParcelSkin.panel("pause", _pixel_ratio)
	_result_band = ParcelSkin.panel("result", _pixel_ratio)
	_portrait_band = _box(Color("#142329"), Color("#36555b"), 1, 4)
	_portrait_strip = _box(Color("#122126"), Color("#36555b"), 1, 4)
	for button in _slots + _actions + _menus:
		if not button.role.is_empty():
			ParcelSkin.button(button, button.role, _pixel_ratio)


func _draw() -> void:
	if not is_instance_valid(_menu_view) or _menu_view.visible or not _stage.has_area():
		return
	var scale := _pixel_ratio
	if _portrait_edition:
		_draw_portrait_chassis(scale)
	else:
		TubeCabinet.paint(self, _area, _stage, _rail_rects(_slots), _rail_rects(_actions), scale,
			bool(_view.get("crt_enabled", true)), str(_view.get("level_id", "")))
	if _band_style != null and _headrect.size.x > 36.0 * scale and _headrect.size.y >= 27.0 * scale:
		draw_style_box(_band_style, _headrect)
		var accent := MINT
		if _screen() == "miss":
			accent = CORAL
		elif _screen() in ["paused", "gift"]:
			accent = AMBER
		draw_rect(Rect2(_headrect.position + Vector2(3.0, 7.0) * scale,
			Vector2(2.0 * scale, _headrect.size.y - 14.0 * scale)), accent)
	if _screen() == "paused":
		draw_rect(_stage, Color(0.09, 0.06, 0.14, 0.19))


func _draw_portrait_chassis(scale: float) -> void:
	# The HUD is above the world texture. Keep the screen opening unpainted.
	var frame := _portrait_envelope
	var shell := Color("#20333a")
	draw_rect(Rect2(frame.position.x, frame.position.y, frame.size.x, _stage.position.y - frame.position.y), shell)
	draw_rect(Rect2(frame.position.x, _stage.end.y, frame.size.x, frame.end.y - _stage.end.y), shell)
	draw_rect(Rect2(frame.position.x, _stage.position.y, _stage.position.x - frame.position.x, _stage.size.y), shell)
	draw_rect(Rect2(_stage.end.x, _stage.position.y, frame.end.x - _stage.end.x, _stage.size.y), shell)
	draw_rect(frame.grow(-scale), Color("#426469"), false, scale)
	draw_rect(_stage.grow(2.0 * scale), Color("#10191d"), false, 2.0 * scale)
	draw_style_box(_portrait_strip, _footrect)


func _rail_rects(buttons: Array[RailButton]) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for button in buttons:
		rects.push_back(button.get_rect())
	return rects


func _box(fill: Color, edge: Color, border_px: int, radius_px: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(maxi(1, roundi(border_px * _pixel_ratio)))
	box.set_corner_radius_all(roundi(radius_px * _pixel_ratio))
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		box.set_content_margin(side, 2.0 * _pixel_ratio)
	return box
