extends Control

const WIDTH := 136
const HEIGHT := 78
const CENTER := WIDTH >> 1
const FRAME := Rect2i(0, 0, WIDTH, HEIGHT)
const BAR_WIDTH := 94
const TICKS_PER_TENTH := 6.0
const BASE_JUMP := 157.0
const NOTE_LEAD := 42
const NOTE_RANGE := Vector2i(31, 82)
const RESPONSES := {"hit": "HIT", "sweet": "PERFECT", "early": "EARLY", "late": "LATE",
	"pass": "PASS", "safe": "SAFE"}
const INK := Color("#0b0923")
const ICE := Color("#f5ffff")
const CYAN := Color("#54ffea")
const LILAC := Color("#c0b3ff")
const PINK := Color("#ff867f")
const GOLD := Color("#ffda60")
const LIGHTS := {
	"LEFT": CYAN, "RIGHT": CYAN, "UP": LILAC, "DOWN": LILAC,
	"JUMP": GOLD, "DROP": PINK, "WAIT": Color("#ffb97b"), "FINISH": GOLD,
}
const ARROW := [
	".....#.....", "....###....", "...#####...", "..#######..", ".#########.",
	"###########", "....###....", "....###....", "....###....", "....###....", "....###....",
]
const LEAP := [
	"..#########", "..#########", "..#########", "......#####", ".....######",
	"....###.###", "...###..###", "..###...###", ".###....###", "###........", "##.........",
]
const DIGITS := [
	[7, 5, 5, 5, 7], [2, 6, 2, 2, 7], [7, 1, 7, 4, 7], [7, 1, 7, 1, 7], [5, 5, 7, 1, 1],
	[7, 4, 7, 1, 7], [7, 4, 7, 5, 7], [7, 1, 1, 1, 1], [7, 5, 7, 5, 7], [7, 5, 7, 1, 7],
]
# Five-bit scanlines keep both sizes of lettering independent of host fonts.
const LETTERS := {
	"A": [14, 17, 17, 31, 17, 17, 17],
	"B": [30, 17, 17, 30, 17, 17, 30],
	"C": [15, 16, 16, 16, 16, 16, 15], "Y": [17, 17, 10, 4, 4, 4, 4],
	">": [24, 12, 6, 3, 6, 12, 24],
	"M": [17, 27, 21, 21, 17, 17, 17], "I": [31, 4, 4, 4, 4, 4, 31],
	"L": [16, 16, 16, 16, 16, 16, 31], "O": [14, 17, 17, 17, 17, 17, 14],
	"V": [17, 17, 17, 17, 17, 10, 4], "R": [30, 17, 17, 30, 20, 18, 17],
	"E": [31, 16, 16, 30, 16, 16, 31], "F": [31, 16, 16, 30, 16, 16, 16],
	"T": [31, 4, 4, 4, 4, 4, 4], "G": [14, 17, 16, 23, 17, 17, 14],
	"H": [17, 17, 17, 31, 17, 17, 17], "J": [31, 2, 2, 2, 2, 18, 12],
	"U": [17, 17, 17, 17, 17, 17, 14], "P": [30, 17, 17, 30, 16, 16, 16],
	"D": [30, 17, 17, 17, 17, 17, 30], "N": [17, 17, 25, 21, 19, 17, 17],
	"S": [15, 16, 16, 14, 1, 1, 30], "W": [17, 17, 17, 21, 21, 21, 10],
}

var _pixels := Image.create_empty(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8)
var _stage := Image.create_empty(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8)
var _texture: ImageTexture
var _last_stage := []
var _last_frame := []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func present(state: Dictionary, reduced: bool, robots := false, pace := 100) -> void:
	var cue: Dictionary = state.get("cue", {})
	var following: Dictionary = state.get("next_cue", {})
	var phase := str(state.get("phase", "ready"))
	var action := str(cue.get("action", ""))
	var live := LIGHTS.has(action) and phase not in ["clear", "miss"]
	if not live:
		action = "FINISH" if phase == "clear" else ""
	var later := str(following.get("action", "")) if live else ""
	var direction := _direction(action, cue)
	var power := _power(action, cue)
	var later_direction := _direction(later, following)
	var later_power := _power(later, following)
	var tint: Color = LIGHTS.get(action, CYAN)
	var duet: Dictionary = state.get("duet", {}) if phase == "running" else {}
	var playing := not duet.is_empty()
	var scout: Array = state.get("scout", [])
	var grace := ceili(int(state.get("grace", 0)) / TICKS_PER_TENTH)
	var stage := [live, action, direction, power, later, later_direction, later_power, robots, playing]

	# WAIT is a scheduled beat. Once it lands, only the tapping feet are waiting;
	# the main sign and its clock already belong to the next move.
	var tapping := live and (action == "WAIT" or bool(state.get("waiting", false)))
	var remaining := int(cue.get("remaining", -1)) if live else -1
	var duration := int(cue.get("duration", 0))
	var timed := remaining >= 0 and duration > 0
	var fill := ceili(BAR_WIDTH * clampf(float(remaining) / duration, 0, 1)) if timed else -1
	var tenths := ceili(remaining * 100.0 / (TICKS_PER_TENTH * pace)) if remaining >= 0 else -1
	var beat := 0
	if live and phase == "running" and not reduced:
		beat = (int(state.get("tick", 0)) >> 2) % 8
	var frame := [fill, tenths, beat, tapping, reduced, scout, grace]
	if playing:
		frame.append_array([duet.fast, duet.complete, duet.hit, duet.total, duet.window,
			duet.result if duet.flash > 0 else ""])
		frame.append_array(duet.upcoming)
	if stage != _last_stage:
		_backdrop(action, direction, power, tint, robots, playing)
		if LIGHTS.has(later):
			_badge(118, LILAC)
			_text("THEN", 107, 5, 1, LILAC)
			_symbol(113, 14, 1, later, later_direction, later_power, LIGHTS[later])
		_stage.blit_rect(_pixels, FRAME, Vector2i.ZERO)
		_last_stage = stage
	elif frame == _last_frame:
		return
	else:
		_pixels.blit_rect(_stage, FRAME, Vector2i.ZERO)
	_last_frame = frame

	_equalizer(beat)
	if live:
		var progress := 1.0 - float(fill) / BAR_WIDTH if timed else 0.0
		_obstacle(action, direction, power, tint, 0.5 if reduced else progress * progress)
	if tapping:
		_shoes(beat, robots, playing)
	if playing:
		_duet(duet, reduced)
	elif not scout.is_empty():
		_box(3, 52, 130, 13, INK)
		_text("LATER", 11, 55, 1, LILAC)
		for i in scout.size():
			var move: Dictionary = scout[i]
			_symbol(61 + i * 26, 53, 1, move.action, _direction(move.action, move),
				_power(move.action, move), LIGHTS[move.action])
	if grace > 0:
		_box(5, 67, BAR_WIDTH + 2, 8, INK)
		_text("AIM", 42, 67, 1, CYAN)
		_clock(-1, grace, CYAN)
	else:
		_clock(fill, tenths, tint)
	if _texture == null:
		_texture = ImageTexture.create_from_image(_pixels)
		queue_redraw()
	else:
		_texture.update(_pixels)


func _direction(action: String, cue: Dictionary) -> int:
	if action in ["JUMP", "DROP"]:
		return signi(int(cue.get("direction", 0)))
	return int(action == "RIGHT") - int(action == "LEFT")


func _power(action: String, cue: Dictionary) -> int:
	if action != "JUMP":
		return 0
	# The same four notches drive the sign, the preview and the hurdle.
	var impulse := float(cue.get("impulse", BASE_JUMP))
	return clampi(3 + roundi((impulse - BASE_JUMP) / 26.0), 1, 4)


func _draw() -> void:
	if _texture != null:
		draw_texture_rect(_texture, Rect2(Vector2.ZERO, size), false)


func _box(x: int, y: int, w: int, h: int, color: Color) -> void:
	_pixels.fill_rect(Rect2i(x, y, w, h), color)


func _backdrop(action: String, direction: int, power: int, tint: Color, robots: bool, playing: bool) -> void:
	_pixels.fill(INK)
	_box(1, 1, WIDTH - 2, HEIGHT - 2, Color("#625b97"))
	_box(2, 2, WIDTH - 4, HEIGHT - 4, INK)
	_box(2, 2, WIDTH - 4, 49, Color("#171638"))
	_box(2, 14, WIDTH - 4, 10, Color("#21204b"))
	_box(2, 24, WIDTH - 4, 6, Color("#39316a"))
	_box(2, 30, WIDTH - 4, 4, Color("#65478d"))
	_box(2, 34, WIDTH - 4, 2, Color("#c06c9b"))
	for side: int in [-1, 1]:
		for i in 8:
			var h := 2 + (i * 11 + side) % 7
			_box(CENTER + side * (25 + 5 * i) - 2, 36 - h, 4, h, Color("#292251"))
		if not playing:
			_note(CENTER + side * 30, 22, LILAC if side < 0 else PINK)
	_badge(17, tint)
	_text("BOT" if robots else "MILO", 9 if robots else 6, 5, 1, ICE)
	_text("VR", 12, 16, 1, CYAN)
	for z in 17:
		var span := 12 + z * 3
		var y := 35 + z
		_box(CENTER - span, y, 2 * span, 1, Color("#332d65") if z in [4, 9, 15] else Color("#221e48"))
		for side: int in [-1, 1]:
			var edge := CENTER + side * span
			_box(edge - 2, y, 5, 1, Color("#4a60ac"))
			_box(edge - 1, y, 3, 1, CYAN)
			_box(CENTER + side * (span >> 1), y, 1, 1, Color("#655c98"))
	_keyboard(action, direction, tint, playing)
	if not action.is_empty():
		var x := CENTER + 1 - 6 * action.length()
		_text(action, x, 4, 2, Color("#66558a"))
		_text(action, x, 3, 2, ICE)
		_symbol(CENTER - 11, 20, 2, action, direction, power, tint)


func _badge(x: int, tint: Color) -> void:
	_box(x - 13, 1, 27, 1, tint)
	_box(x - 14, 3, 29, 24, INK)
	_box(x - 13, 27, 27, 1, Color("#736da9"))


func _keyboard(action: String, direction: int, tint: Color, playing: bool) -> void:
	_box(3, 52, 130, 1, LILAC)
	for i in 13:
		var x := 3 + i * 10
		if playing:
			_box(x, 53, 9, 11, Color("#302d58"))
			continue
		var lit := i == 6 + direction * 3 and not action.is_empty()
		if action == "WAIT":
			lit = i in [4, 8]
		_box(x, 53, 9, 11, Color("#636997"))
		_box(x, 53, 9, 9, tint if lit else Color("#c3d9fc"))
		_box(x + 1, 61, 7, 1, ICE)
	for i in [0, 1, 3, 4, 5, 7, 8, 10, 11]:
		var x: int = 10 + 10 * i
		_box(x, 53, 5, 6, INK)
		_box(x + 1, 53, 3, 4, Color("#373763"))


func _duet(duet: Dictionary, reduced: bool) -> void:
	if duet.fast:
		_box(36, 53, 64, 12, INK)
		_text(">>HURRY>>", 42, 55, 1, CYAN)
		return
	var pending: Array = duet.upcoming
	var result := str(duet.result) if duet.flash > 0 else ""
	if pending.is_empty() or duet.complete:
		_box(3, 53, 85, 12, INK)
		_text("DUET" if result == "safe" else "NOTES", 8, 55, 1, ICE)
		for i in int(duet.total):
			_box(43 + 7 * i, 55, 5, 7, CYAN if i < duet.hit else Color("#48456e"))
	else:
		_note_lane(pending, duet.window, reduced)

	# Keep the answer separate: an early tap must not hide the next chance.
	var label: String = RESPONSES.get(result, "HOLD>>")
	var success := result in ["hit", "sweet", "safe"]
	var tint := GOLD if result == "sweet" else CYAN
	_box(89, 53, 44, 12, tint if success else INK)
	var ink := PINK if result in ["early", "late"] else LILAC
	_text(label, 111 - 3 * label.length(), 55, 1, INK if success else ink)


func _note_lane(pending: Array, window: int, reduced: bool) -> void:
	# Signed room ticks place the stem, not elapsed render time or the movement cue.
	var lead := maxi(NOTE_LEAD, window + 3)
	var pixels_per_tick := float(NOTE_RANGE.y - NOTE_RANGE.x) / (lead + window)
	var radius := roundi(window * pixels_per_tick)
	var target := NOTE_RANGE.x + radius
	var on_beat := absi(int(pending[0])) <= window
	_box(3, 53, 22, 12, CYAN if on_beat else INK)
	_text("TAP", 6, 55, 1, INK if on_beat else ICE)
	_box(target - radius, 53, 2 * radius + 1, 12, CYAN)
	_box(target - radius, 54, 2 * radius + 1, 10, Color("#155363") if on_beat else INK)
	for side: int in [-1, 1]:
		_box(target + side * radius, 54, 1, 3, CYAN)
		_box(target + side * radius, 61, 1, 3, CYAN)
	_box(target - 1, 53, 3, 2, ICE)
	_box(target - 1, 63, 3, 2, ICE)
	for ticks: int in pending:
		if ticks < -window or ticks > lead:
			continue
		var shift := ticks
		if reduced:
			# Three distinct lead positions, then hold still for the entire true window.
			var step := (lead - window) / 3.0
			shift = 0 if ticks <= window else window + roundi(ceili((ticks - window) / step) * step)
		_note(target + roundi(shift * pixels_per_tick), 54, ICE if absi(ticks) <= window else GOLD)


func _note(x: int, y: int, color: Color) -> void:
	_box(x, y, 2, 8, color)
	_box(x + 2, y + 1, 3, 2, color)
	_box(x + 4, y + 3, 1, 1, color)
	_box(x - 3, y + 6, 5, 3, color)
	_box(x - 4, y + 7, 4, 3, color)


func _symbol(x: int, y: int, unit: int, action: String, direction: int, power: int, tint: Color) -> void:
	if action == "FINISH":
		_box(x + unit, y, unit, 11 * unit, tint)
		_checks(x + 2 * unit, y, 2 * unit)
		return
	if action == "WAIT":
		for i in [1, 7]:
			var bar: int = x + i * unit
			_box(bar - 1, y, 3 * unit + 2, 10 * unit, INK)
			_box(bar, y + unit, 3 * unit, 8 * unit, tint)
			_box(bar, y + unit, 3 * unit, 3 * unit, ICE)
		return
	var diagonal := action in ["JUMP", "DROP"] and direction != 0
	var shape := LEAP if diagonal else ARROW
	for pad: int in [1, 0]:
		for i in 11:
			for j in 11:
				if shape[i][j] == ".":
					continue
				var u := j
				var v := i
				if action in ["LEFT", "RIGHT"]:
					u = i if direction < 0 else 10 - i
					v = j
				elif diagonal and direction < 0:
					u = 10 - j
				if action in ["DROP", "DOWN"]:
					v = 10 - v
				var color := INK if pad else (ICE if v < 4 and unit > 1 else tint)
				_box(x + u * unit - pad, y + v * unit - pad, unit + 2 * pad, unit + 2 * pad, color)
	if power:
		var jet := x + (12 if direction < 0 else -4) * unit
		_box(jet - 1, y + unit - 1, 3 * unit + 2, 7 * unit + 2, INK)
		for i in 4:
			_box(jet, y + (7 - 2 * i) * unit, 3 * unit, unit, tint if i < power else Color("#4d477a"))


func _checks(x: int, y: int, tile: int, cols := 4, rows := 3) -> void:
	for row in rows:
		for col in cols:
			_box(x + col * tile, y + row * tile, tile, tile, ICE if (row + col) % 2 else INK)


func _equalizer(beat: int) -> void:
	for side: int in [-1, 1]:
		for i in 5:
			var x := CENTER + side * (62 - 4 * i) - 1
			var h := 2 + absi((beat + 3 * i) % 8 - 4) * 2
			_box(x, 47 - i - h, 3, h, Color("#645ab4"))
			_box(x, 47 - i - h, 3, 1, PINK if i == 2 else LILAC)


func _obstacle(action: String, direction: int, power: int, tint: Color, depth: float) -> void:
	var y := 46 + roundi(6 * depth)
	var radius := 15 + roundi(20 * depth) + 2 * power
	var left := CENTER - radius
	for side: int in [-1, 1]:
		for z in range(y - 3, y):
			_box(CENTER + side * (12 + 3 * (z - 35)) - 1, z, 3, 1, ICE)
	match action:
		"JUMP":
			var high := power + roundi(power * depth)
			_box(left - 1, y - high, 2 * radius + 2, high + 2, INK)
			_box(left, y - high + 1, 2 * radius, high, PINK)
			for dx in range(2, 2 * radius - high, 7):
				for row in high:
					_box(left + dx + row, y - row, 2, 1, ICE)
		"DROP":
			for row in 5:
				_box(left - row, y - 4 + row, 2 * (radius + row), 1, INK)
			_box(left, y - 4, 2 * radius, 1, tint)
			_box(left - 4, y, 2 * radius + 8, 1, tint)
			for dx in range(2, 2 * radius - 1, 6):
				_box(left + dx, y - 3, 2, 2, Color("#a34577"))
		"FINISH":
			var tile := 2 + roundi(depth * 2)
			_checks(CENTER - 6 * tile, y - tile * 2 + 1, tile, 12, 2)
		"LEFT", "RIGHT":
			var x := CENTER + direction * (15 + roundi(15 * depth))
			var half := 5 + roundi(depth * 4)
			_box(x - half - 1, y - 4, 2 * half + 2, 6, INK)
			_box(x - half, y - 3, 2 * half, 4, tint)
			_box(x - half + 1, y - 3, 2 * half - 2, 1, ICE)
		"UP", "DOWN", "WAIT":
			_box(left, y - 2, 2 * radius, 3, tint)
			_box(left + 1, y - 2, 2 * radius - 2, 1, ICE)


func _shoes(beat: int, robots: bool, playing: bool) -> void:
	for side: int in [-1, 1]:
		var x := CENTER + side * (28 if playing else 20)
		var y := (31 if playing else 63) - maxi(0, 3 - 2 * absi(beat - (2 if side < 0 else 6)))
		_box(x - 7, y - 3, 14, 5, INK)
		_box(x - 5 - side, y - 5, 10, 6, INK)
		_box(x - 4 - side * 2, y - 8, 8, 5, INK)
		_box(x - 3 - side * 2, y - 7, 6, 3, PINK if robots else LILAC)
		var shoe := Color("#ff9f39") if robots else GOLD
		_box(x - 4 - side, y - 4, 8, 4, shoe)
		_box(x - 6, y - 2, 12, 2, shoe)
		_box(x - 5, y, 10, 1, ICE)


func _clock(fill: int, tenths: int, tint: Color) -> void:
	if fill >= 0:
		_box(5, 67, BAR_WIDTH + 2, 8, Color("#443969"))
		if fill > 0:
			_box(6, 68, fill, 6, tint)
			_box(5 + fill, 68, 1, 6, ICE)
		for i in 3:
			_box(29 + i * 24, 72, 1, 3, INK)
	if tenths >= 0:
		var seconds := str(floori(tenths / 10.0))
		var x := 117 - seconds.length() * 8
		for digit in seconds:
			_glyph(DIGITS[int(digit)], x, 65, 3, 2, ICE)
			x += 8
		_box(117, 73, 2, 2, tint)
		_glyph(DIGITS[tenths % 10], 121, 65, 3, 2, ICE)
		_glyph([7, 8, 6, 1, 14], 128, 70, 4, 1, tint)


func _text(value: String, x: int, y: int, weight: int, color: Color) -> void:
	for letter in value:
		_glyph(LETTERS[letter], x, y, 5, weight, color)
		x += 6 * weight


func _glyph(rows: Array, x: int, y: int, bits: int, unit: int, color: Color) -> void:
	for i in rows.size():
		for j in bits:
			if rows[i] & (1 << (bits - j - 1)):
				_box(x + j * unit, y + i * unit, unit, unit, color)
