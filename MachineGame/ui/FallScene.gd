extends Control

const People = preload("res://art/People.gd")
const PAPER := Color("#fff3da")
const INK := Color("#191c36")
const TEAL := Color("#64d3ca")
const DEEP := Color("#237178")
const MUSTARD := Color("#ffcf54")
const CORAL := Color("#e65c56")
const FADED := Color("#c6bda8")
const HOP := [0, 2, 4, 5, 5, 4, 2, 0]

# Hand-lettered title: width, then nine scanlines, most significant pixel first.
const TYPE := {
	" ": [2],
	"L": [6, 48, 48, 48, 48, 48, 48, 48, 63, 63],
	"O": [7, 62, 127, 99, 99, 99, 99, 99, 127, 62],
	"S": [6, 31, 48, 48, 48, 30, 3, 3, 3, 62],
	"a": [5, 0, 0, 14, 1, 15, 17, 17, 17, 15],
	"e": [6, 0, 0, 0, 30, 51, 63, 48, 51, 30],
	"f": [5, 7, 15, 12, 31, 31, 12, 12, 12, 12],
	"i": [2, 3, 3, 0, 3, 3, 3, 3, 3, 3],
	"l": [3, 6, 6, 6, 6, 6, 6, 6, 6, 3],
	"o": [6, 0, 0, 0, 30, 51, 51, 51, 51, 30],
	"s": [6, 0, 0, 0, 31, 48, 62, 31, 3, 62],
	"t": [5, 0, 12, 12, 31, 31, 12, 12, 15, 7],
	"u": [6, 0, 0, 0, 51, 51, 51, 51, 51, 31],
	"v": [6, 0, 0, 0, 51, 51, 51, 51, 30, 12],
}

var _people := People.new()
var _title: Texture2D
var _beat := 0
var _left := -1
var _caught := false
var _density := 1.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST


func present(area: Vector2, ratio: float, elapsed: float, lives: int, reduced: bool, caught := false) -> void:
	var bounds := area.max(Vector2.ZERO) if area.is_finite() else Vector2.ZERO
	var density := ratio if is_finite(ratio) and ratio > 0 else 1.0
	var left := clampi(lives, 0, 3)
	# Sample the caller's clock. Resizing, pausing or retrying never restarts a tween.
	var beat := 28 if reduced else floori(maxf(0.0, elapsed) * 12.0)
	if size == bounds and density == _density and beat == _beat and left == _left and caught == _caught:
		return
	if left != _left or caught != _caught:
		var heading := "Safe" if caught else ("Out of lives" if left == 0 else "Life lost")
		if _title == null or (left == 0) != (_left == 0) or caught != _caught:
			_title = _lettering(heading)
		accessibility_name = heading
		accessibility_description = "%d of 3 lives remaining." % left
	_caught = caught
	size = bounds
	_density = density
	_beat = beat
	_left = left
	queue_redraw()


func _draw() -> void:
	if _title == null or size.x <= 0 or size.y <= 0:
		return
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	var fit := minf(size.x / 64.0, size.y / 88.0)
	var pixel := floorf(fit) if fit >= 1.0 else fit
	var shore := (size * Vector2(0.5, 0.36)).round()
	draw_set_transform(shore, 0, Vector2.ONE * pixel)
	_sunset()
	_canal()
	for side: int in [-1, 1]:
		draw_set_transform(shore, 0, Vector2(side * pixel, pixel))
		_bank(side < 0)
	draw_set_transform(shore, 0, Vector2.ONE * pixel)
	_milo()
	# The lifted visor makes Milo's cell as tall as Kai's. Keep both pairs of soles on the quay.
	var tall := roundf(pixel * 1.25) if pixel >= 3.0 else pixel * 1.25
	draw_set_transform(shore, 0, Vector2(-tall, tall))
	_kai()
	draw_set_transform(Vector2.ZERO)
	_status()


func _sunset() -> void:
	for y in range(-14, 10):
		var half := floori(sqrt(14.5 * 14.5 - y * y))
		_bar(-half, y - 10, 2 * half + 1, 1, MUSTARD)
	_bar(-15, -18, 10, 1, PAPER)
	_bar(7, -13, 9, 1, PAPER)
	_bar(-15, -6, 6, 1, PAPER)
	_bar(-29, -14, 6, 1, MUSTARD)
	_bar(24, -8, 5, 1, MUSTARD)


func _bank(tall: bool) -> void:
	var stem := 6 if tall else 4
	_bar(24, -stem, 1, stem, DEEP)
	_bar(24, -stem - 2, 1, 3, CORAL)
	_bar(26, -3, 1, 3, DEEP)
	_bar(27, -4, 1, 2, DEEP)
	_bar(22, -2, 1, 2, TEAL)
	_bar(21, -3, 1, 2, TEAL)
	_bar(6, 0, 25, 2, INK)
	_bar(7, 2, 20, 2, DEEP)
	_bar(9, 4, 10, 1, INK)
	_bar(8, 2, 5, 1, TEAL)
	_bar(21, 2, 2, 1, TEAL)


func _canal() -> void:
	var drift := roundi(2 * sin(_beat * 0.22))
	_bar(-7, 1, 14, 4, DEEP)
	_bar(-6, 1, 12, 1, TEAL)
	_bar(-11, 4, 22, 2, TEAL)
	_bar(-14, 6, 24, 1, DEEP)
	_bar(-7, 7, 16, 1, TEAL)
	_bar(-4 + drift, 2, 5, 1, PAPER)
	_bar(1 - drift, 4, 3, 1, PAPER)
	_bar(-1 + drift, 6, 4, 1, MUSTARD)
	_bar(12 + drift, 6, 4, 1, DEEP)
	_bar(-6 - drift, 9, 7, 1, TEAL)
	if _beat < 10:
		var t := _beat / 10.0
		for i in range(-1, 2):
			var height := 10 - absi(i) * 4
			var y := 1 - roundi(height * 4 * t * (1 - t))
			_bar(i * roundi(2 + t * 4), y, 1, 2, DEEP)
			_bar(i * roundi(2 + t * 4), y, 1, 1, TEAL)


func _milo() -> void:
	var x := -11 - mini(_beat, 3)
	var lift: int = HOP[_beat] if _beat < HOP.size() else 0
	var pose := "shock" if _beat < 8 else ("sad" if _beat < 12 or _left == 0 else "off")
	var step := int(_beat >= 14 and _beat % 36 < 31) if pose == "off" else (_beat >> 1) % 2
	draw_texture(_people.frame("milo", pose, step), Vector2(x - 16, -32 - lift))
	if _beat >= 2 and _beat < 8:
		_bar(x - 8, -21 - lift, 1, 3, CORAL)
		_bar(x - 11, -18 - lift, 2, 1, CORAL)
		_bar(x - 10, -17 - lift, 2, 1, CORAL)


func _kai() -> void:
	# Local +x points toward Milo. Kai gets to the edge a beat after the hop.
	var x := -14 + clampi(_beat - 1, 0, 2)
	var pose := "reach"
	var step := int(_beat % 32 >= 26)
	if _beat < 3:
		pose = "shock"
	elif _beat < 12:
		step = int(_beat >= 5)
	elif _beat < 21:
		pose = "sad"
		step = int(_beat >= 14)
		var y := -21 + ((_beat - 12) >> 1)
		_bar(x - 9, y, 1, 3, DEEP)
		_bar(x - 10, y + 1, 2, 2, TEAL)
	elif _left == 0:
		pose = "sad"
	elif _beat < 26:
		pose = "relief"
	draw_texture(_people.frame("kai", pose, step), Vector2(x - 16, -32))
	if pose == "sad":
		_facepalm(x, mini(6, 3 * mini(_beat - 12, 20 - _beat)))


func _facepalm(x: int, lift: int) -> void:
	var hand := x - 7 + (lift >> 1)
	var y := -9 - lift
	_bar(x - 6, y + 3, 4, lift + 3, INK)
	_bar(x - 5, y + 4, 2, lift + 1, Color("#2867d6"))
	_bar(hand + 1, y, 4, 6, INK)
	_bar(hand, y + 1, 6, 4, INK)
	_bar(hand + 1, y + 1, 4, 4, Color.WHITE)
	_bar(hand + 4, y + 3, 1, 2, PAPER)


func _status() -> void:
	var width := _title.get_width()
	var pitch := minf(size.x * 0.84 / width, maxf(3 * _density, size.y * 0.01))
	pitch = minf(minf(size.y / 85.0, size.x * 0.92 / width), maxf(1.0, roundf(pitch)))
	var extent := (_title.get_size() * pitch).round()
	var at := (size * Vector2(0.5, 0.55) - extent * 0.5).round()
	var offset := roundf(pitch * 0.5)
	draw_texture_rect(_title, Rect2(at + Vector2(offset, offset), extent), false, MUSTARD)
	draw_texture_rect(_title, Rect2(at, extent), false, INK)
	var dot := roundf(maxf(2 * _density, size.y / 220.0))
	dot = minf(dot, minf(size.y / 150.0, size.x / 100.0))
	draw_set_transform((size * Vector2(0.5, 0.675)).round(), 0, Vector2.ONE * dot)
	for i in 3:
		_pip((i - 1) * 14 - 4, i)
	draw_set_transform(Vector2.ZERO)


func _pip(x: int, index: int) -> void:
	var rim := INK if index < _left else (CORAL if index == _left and not _caught else FADED)
	var fill := MUSTARD if index < _left else PAPER
	_bar(x + 2, -4, 5, 9, rim)
	_bar(x + 1, -3, 7, 7, rim)
	_bar(x, -2, 9, 5, rim)
	_bar(x + 2, -3, 5, 7, fill)
	_bar(x + 1, -2, 7, 5, fill)
	if index < _left:
		_bar(x + 2, -2, 3, 1, PAPER)
		_bar(x + 2, 3, 5, 1, CORAL)
	elif index == _left and not _caught:
		for n in mini(_beat + 2, 8):
			_bar(x + 7 - n, n - 4, 2, 2, CORAL)


func _lettering(text: String) -> Texture2D:
	var width := -1
	for letter in text:
		width += int(TYPE[letter][0]) + 1
	var mask := Image.create_empty(width, 9, false, Image.FORMAT_RGBA8)
	var cursor := 0
	for letter in text:
		var glyph: Array = TYPE[letter]
		var span: int = glyph[0]
		for row in range(1, glyph.size()):
			for col in span:
				if glyph[row] & (1 << (span - col - 1)):
					mask.set_pixel(cursor + col, row - 1, Color.WHITE)
		cursor += span + 1
	return ImageTexture.create_from_image(mask)


func _bar(x: int, y: int, width: int, height: int, color: Color) -> void:
	draw_rect(Rect2(x, y, width, height), color)
