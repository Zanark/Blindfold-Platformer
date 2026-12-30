extends RefCounted

const DISPLAY_FONT: FontFile = preload("res://assets/parcel/art/display/letters.fnt")
const WORDMARK: Texture2D = preload("res://assets/parcel/art/wordmark.png")
const HOME: Texture2D = preload("res://assets/parcel/art/home.png")
const WORKS: Texture2D = preload("res://assets/parcel/art/works.png")
const APP_ICON: Texture2D = preload("res://assets/parcel/art/app_icon.png")

const _NORMAL: StyleBoxTexture = preload("res://assets/parcel/styles/ui_button-normal.tres")
const _PRIMARY: StyleBoxTexture = preload("res://assets/parcel/styles/ui_button-primary.tres")
const _HOVER: StyleBoxTexture = preload("res://assets/parcel/styles/ui_button-hover.tres")
const _PRESSED: StyleBoxTexture = preload("res://assets/parcel/styles/ui_button-pressed.tres")
const _DISABLED: StyleBoxTexture = preload("res://assets/parcel/styles/ui_button-disabled.tres")
const _FOCUS: StyleBoxTexture = preload("res://assets/parcel/styles/ui_focus-focus.tres")
const _NIGHT: StyleBoxTexture = preload("res://assets/parcel/styles/ui_panel-night.tres")
const _PAPER: StyleBoxTexture = preload("res://assets/parcel/styles/ui_panel-paper.tres")
const _PAUSE: StyleBoxTexture = preload("res://assets/parcel/styles/ui_panel-pause.tres")
const _RESULT: StyleBoxTexture = preload("res://assets/parcel/styles/ui_panel-result.tres")
const _INK := Color("#141020")
const _CREAM := Color("#fff1cc")
const _BUTTON_SKIN := &"_parcel_skin"
const _TV_ROLES := ["tv", "tv_primary", "tv_slot"]

# Selected single-row sheets from AlphaAssets/art.json: texture, cell size, ordered keys.
const _SHEETS := {
	"controls": [preload("res://assets/parcel/art/controls.png"), Vector2(16, 16),
		["go", "cancel", "pause", "resume", "retry", "leave", "next", "rooms",
			"mute", "sound", "pace", "motion", "available", "locked", "cleared", "selected"]],
	"ui_pip": [preload("res://assets/parcel/art/ui_pip.png"), Vector2(12, 12),
		["locked", "current", "clear"]],
	"ui_slot": [preload("res://assets/parcel/art/ui_slot.png"), Vector2(32, 32),
		["empty", "ready", "selected", "reserved", "locked"]],
	"ui_badge": [preload("res://assets/parcel/art/ui_badge.png"), Vector2(24, 24),
		["home", "works", "sewer", "plant", "return", "bedroom"]],
	"ui_button": [preload("res://assets/parcel/art/ui_button.png"), Vector2(32, 20),
		["normal", "hover", "pressed", "disabled", "primary"]],
	"ui_panel": [preload("res://assets/parcel/art/ui_panel.png"), Vector2(48, 40),
		["paper", "night", "pause", "result"]],
	"ui_focus": [preload("res://assets/parcel/art/ui_focus.png"), Vector2(32, 32), ["focus"]],
	"milo": [preload("res://assets/parcel/art/milo.png"), Vector2(32, 32),
		["ready", "breathe", "wide_a", "pass_a", "wide_b", "pass_b", "contact",
			"rise", "tuck", "drop", "fall", "land", "recover", "stop"]],
	"seven": [preload("res://assets/parcel/art/seven.png"), Vector2(16, 16),
		["packed", "split", "patched", "split_patched"]],
	"wood": [preload("res://assets/parcel/art/wood.png"), Vector2(16, 16),
		["whole", "crack", "open", "chips"]],
	"wordmark": [WORDMARK, Vector2(160, 40), ["title"]],
	"app_icon": [APP_ICON, Vector2(128, 128), ["mark"]],
	"home": [HOME, Vector2(320, 180), ["yard"]],
	"works": [WORKS, Vector2(320, 180), ["site"]],
}


class TVButtonFace extends StyleBox:
	var scale: float
	var tone: Color
	var recessed: bool

	func _draw(canvas: RID, rect: Rect2) -> void:
		var unit := minf(scale, minf(rect.size.x, rect.size.y) / 12.0)
		if unit <= 0.0:
			return
		_chamfer(canvas, rect, 4.0 * unit, Color("#261d18"))
		var well := rect.grow(-unit)
		var gloss := tone.lightened(0.38)
		var shade := tone.darkened(0.44)
		_chamfer(canvas, well, 3.0 * unit, gloss if recessed else shade)
		var bevel := well
		bevel.size.y -= 2.0 * unit
		_chamfer(canvas, bevel, 3.0 * unit, shade if recessed else gloss)
		var face := well.grow(-unit)
		face.position.y += (2.0 if recessed else 1.0) * unit
		face.size.y -= 2.0 * unit
		_chamfer(canvas, face, 2.0 * unit, tone)

	func _chamfer(canvas: RID, rect: Rect2, cut: float, color: Color) -> void:
		var a := rect.position
		var b := rect.end
		var points := PackedVector2Array([
			Vector2(a.x + cut, a.y), Vector2(b.x - cut, a.y),
			Vector2(b.x, a.y + cut), Vector2(b.x, b.y - cut),
			Vector2(b.x - cut, b.y), Vector2(a.x + cut, b.y),
			Vector2(a.x, b.y - cut), Vector2(a.x, a.y + cut),
		])
		RenderingServer.canvas_item_add_polygon(canvas, points, PackedColorArray([color]))


static func theme(ratio: float) -> Theme:
	var scale := _valid_scale(ratio)
	var skin := Theme.new()
	var styles := _button_styles("normal", scale)
	for state in styles:
		skin.set_stylebox(state, &"Button", styles[state])
	var colors := _button_colors("normal")
	for state in colors:
		skin.set_color(state, &"Button", colors[state])
	skin.set_font_size(&"font_size", &"Button", _body_size(scale))
	return skin


static func button(control: Button, role: String, ratio: float) -> void:
	var scale := _valid_scale(ratio)
	var applied := [role, scale]
	control.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if control.get_meta(_BUTTON_SKIN, []) == applied:
		return
	control.begin_bulk_theme_override()
	var styles := _button_styles(role, scale)
	for state in styles:
		control.add_theme_stylebox_override(state, styles[state])
	var colors := _button_colors(role)
	for state in colors:
		control.add_theme_color_override(state, colors[state])
	control.add_theme_font_size_override(&"font_size", _body_size(scale))
	control.end_bulk_theme_override()
	control.set_meta(_BUTTON_SKIN, applied)


static func panel(role: String, ratio: float) -> StyleBox:
	var source := _NIGHT
	match role:
		"paper": source = _PAPER
		"pause": source = _PAUSE
		"result": source = _RESULT
	return _sliced(source, _valid_scale(ratio), Vector2(12, 10))


static func tile(id: String, key: String) -> Texture2D:
	if not _SHEETS.has(id):
		return null
	var sheet: Array = _SHEETS[id]
	var frames: Array = sheet[2]
	var index := frames.find(key)
	if index == -1:
		return null
	var cell: Vector2 = sheet[1]
	var crop := AtlasTexture.new()
	crop.atlas = sheet[0]
	crop.region = Rect2(Vector2(index * cell.x, 0), cell)
	crop.filter_clip = true
	return crop


static func _button_styles(role: String, scale: float) -> Dictionary:
	if role in _TV_ROLES:
		return _tv_styles(role, scale)
	var source := _NORMAL
	var padding := Vector2(8, 4)
	match role:
		"primary": source = _PRIMARY
		"quiet": source = _NIGHT
		"slot": padding = Vector2(4, 4)
	var normal := _sliced(source, scale, padding)
	if role == "slot":
		normal.texture = tile("ui_slot", "ready")
		normal.region_rect = Rect2(Vector2.ZERO, normal.texture.get_size())
	var pressed := _sliced(_PRESSED, scale, padding)
	return {
		&"normal": normal,
		&"hover": _sliced(_HOVER, scale, padding),
		&"pressed": pressed,
		&"hover_pressed": pressed,
		&"disabled": _sliced(_DISABLED, scale, padding),
		&"focus": _sliced(_FOCUS, scale, Vector2.ZERO, 4.0),
	}


static func _tv_styles(role: String, scale: float) -> Dictionary:
	var tone := Color("#b5a591")
	if role == "tv_primary":
		tone = Color("#e7ad54")
	elif role == "tv_slot":
		tone = Color("#9b8a78")
	var padding := Vector2(4, 4) if role == "tv_slot" else Vector2(8, 4)
	var pressed := _tv_face(Color("#efaa48"), scale, padding, true)
	return {
		&"normal": _tv_face(tone, scale, padding),
		&"hover": _tv_face(tone.lightened(0.13), scale, padding),
		&"pressed": pressed,
		&"hover_pressed": pressed,
		&"disabled": _tv_face(Color("#58504a"), scale, padding, true),
		&"focus": _sliced(_FOCUS, scale, Vector2.ZERO, 4.0),
	}


static func _tv_face(tone: Color, scale: float, padding: Vector2, recessed := false) -> StyleBox:
	var style := TVButtonFace.new()
	style.scale = scale
	style.tone = tone
	style.recessed = recessed
	_set_margins(style, scale, padding)
	return style


static func _button_colors(role: String) -> Dictionary:
	var face := _CREAM if role == "quiet" else _INK
	return {
		&"font_color": face,
		&"font_focus_color": face,
		&"font_hover_color": _INK,
		&"font_pressed_color": _INK,
		&"font_hover_pressed_color": _INK,
		&"font_disabled_color": _CREAM,
	}


static func _sliced(source: StyleBoxTexture, scale: float, padding: Vector2,
		outset: float = 0.0) -> StyleBoxTexture:
	var style := source.duplicate() as StyleBoxTexture
	style.texture = source.texture.duplicate() as AtlasTexture
	style.region_rect = source.region_rect
	# Texture margins address the original six-pixel cuts; scale layout margins only.
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_expand_margin(side, outset * scale)
	_set_margins(style, scale, padding)
	return style


static func _set_margins(style: StyleBox, scale: float, padding: Vector2) -> void:
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		var inset := padding.x if side == SIDE_LEFT or side == SIDE_RIGHT else padding.y
		style.set_content_margin(side, inset * scale)


static func _valid_scale(ratio: float) -> float:
	return ratio if is_finite(ratio) and ratio > 0.0 else 1.0


static func _body_size(scale: float) -> int:
	return maxi(1, roundi(16.0 * scale))
