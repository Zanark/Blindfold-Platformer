extends RefCounted

const SIZE := Vector2i(320, 180)
const ROOMS := {
	"market": ["L20", "L21", "L22"],
	"roof": ["L23", "L24", "L25", "L26"],
	"garden": ["L27", "L28", "L29"],
}
const LETTERS := {
	"A": "010101111101101", "C": "011100100100011", "D": "110101101101110",
	"E": "111100110100111", "F": "111100110100100", "G": "011100101101011",
	"H": "101101111101101", "I": "111010010010111", "K": "101101110101101",
	"L": "100100100100111",
	"M": "101111111101101", "N": "110101101101101", "O": "010101101101010",
	"P": "110101110100100", "R": "110101110101101", "S": "011100010001110",
	"T": "111010010010010", "U": "101101101101111", "X": "101101010101101",
	"Y": "101101010010010",
}

static var _textures: Dictionary = {}


## Draw at the logical origin of the stage's nearest-filtered canvas, before gameplay.
static func paint(canvas: CanvasItem, layout: Dictionary) -> bool:
	var zone := str(layout.get("zone", ""))
	if not ROOMS.has(zone):
		return false
	var rooms: Array = ROOMS[zone]
	var room := maxi(0, rooms.find(str(layout.get("id", ""))))
	var key: String = rooms[room]
	var texture: ImageTexture = _textures.get(key)
	if texture == null:
		texture = ImageTexture.create_from_image(_compose(zone, room, key))
		_textures[key] = texture
	canvas.draw_texture(texture, Vector2.ZERO)
	return true


static func _compose(zone: String, room: int, key: String) -> Image:
	var ink := PixelPlane.new(SIZE, 15319 + key.substr(1).to_int() * 7919)
	match zone:
		"market":
			_market(ink, room)
		"roof":
			_roof(ink, room)
		"garden":
			_garden(ink, room)
	return ink.image


class PixelPlane:
	var image: Image
	var rng := RandomNumberGenerator.new()
	var bounds: Rect2i

	func _init(size: Vector2i, seed_value: int) -> void:
		bounds = Rect2i(Vector2i.ZERO, size)
		image = Image.create_empty(size.x, size.y, false, Image.FORMAT_RGB8)
		rng.seed = seed_value

	func box(x: int, y: int, w: int, h: int, color: Color) -> void:
		if w > 0 and h > 0:
			var rect := bounds.intersection(Rect2i(x, y, w, h))
			if rect.has_area():
				image.fill_rect(rect, color)

	func dot(x: int, y: int, color: Color) -> void:
		if x >= 0 and x < bounds.size.x and y >= 0 and y < bounds.size.y:
			image.set_pixel(x, y, color)

	func line(x0: int, y0: int, x1: int, y1: int, color: Color) -> void:
		var dx := absi(x1 - x0)
		var dy := -absi(y1 - y0)
		var sx := 1 if x0 < x1 else -1
		var sy := 1 if y0 < y1 else -1
		var error := dx + dy
		while true:
			dot(x0, y0, color)
			if x0 == x1 and y0 == y1:
				break
			var step := error * 2
			if step >= dy:
				error += dy
				x0 += sx
			if step <= dx:
				error += dx
				y0 += sy

	func path(points: Array, color: Color, ox: int = 0, oy: int = 0) -> void:
		for i in range(1, points.size()):
			var a: Array = points[i - 1]
			var b: Array = points[i]
			line(ox + int(a[0]), oy + int(a[1]), ox + int(b[0]), oy + int(b[1]), color)

	func poly(points: Array, color: Color) -> void:
		var top := bounds.size.y
		var bottom := 0
		for point in points:
			top = mini(top, int(point[1]))
			bottom = maxi(bottom, int(point[1]))
		for y in range(maxi(0, top), mini(bounds.size.y, bottom)):
			var hits: Array[int] = []
			var scan := y + 0.5
			for i in range(points.size()):
				var a: Array = points[i - 1]
				var b: Array = points[i]
				if (float(a[1]) > scan) != (float(b[1]) > scan):
					var t := (scan - float(a[1])) / float(b[1] - a[1])
					hits.append(ceili(lerpf(float(a[0]), float(b[0]), t) - 0.5))
			hits.sort()
			for i in range(0, hits.size() - 1, 2):
				box(hits[i], y, hits[i + 1] - hits[i], 1, color)

	func oval(cx: int, cy: int, rx: int, ry: int, color: Color) -> void:
		for y in range(-ry, ry + 1):
			var t := float(y) / float(ry)
			var span := floori(float(rx) * sqrt(1.0 - t * t))
			box(cx - span, cy + y, span * 2 + 1, 1, color)

	func stamp(x: int, y: int, rows: Array, colors: Dictionary) -> void:
		for dy in range(rows.size()):
			var row: String = rows[dy]
			for dx in range(row.length()):
				var code := row[dx]
				if colors.has(code):
					dot(x + dx, y + dy, colors[code])


static func _wash(p: PixelPlane, hues: Array) -> void:
	const STOPS := [0, 49, 121, 179]
	for band in range(STOPS.size() - 1):
		var a: Color = hues[band]
		var b: Color = hues[band + 1]
		for y in range(STOPS[band], STOPS[band + 1] + 1):
			var t := float(y - STOPS[band]) / float(STOPS[band + 1] - STOPS[band])
			p.box(0, y, SIZE.x, 1, a.lerp(b, t))


static func _quiet_air(p: PixelPlane, shade: Color) -> void:
	# Keep the middle of the picture behind soles and cases, not on their plane.
	for y in range(45, 154):
		var veil := 0.65 * smoothstep(45.0, 74.0, y) * (1.0 - smoothstep(123.0, 154.0, y))
		for x in range(SIZE.x):
			p.dot(x, y, p.image.get_pixel(x, y).lerp(shade, veil))


static func _stars(p: PixelPlane, count: int, lower: int, color: Color) -> void:
	for i in range(count):
		var x := p.rng.randi_range(7, 312)
		var y := p.rng.randi_range(5, lower)
		p.dot(x, y, color.darkened(p.rng.randf_range(0.0, 0.32)))
		if i % 9 == 0:
			p.box(x, y, 2, 1, color)
			p.dot(x, y + 1, color.darkened(0.28))


static func _letters(p: PixelPlane, x: int, y: int, text: String, color: Color) -> void:
	for i in range(text.length()):
		var glyph: String = LETTERS.get(text[i], "")
		for bit in range(glyph.length()):
			if glyph[bit] == "1":
				p.dot(x + i * 4 + bit % 3, y + floori(float(bit) / 3.0), color)


static func _cable(p: PixelPlane, x0: int, y0: int, x1: int, y1: int, sag: int,
		color: Color) -> void:
	var last_y := y0
	for x in range(x0, x1 + 1):
		var y := _cable_y(x, x0, y0, x1, y1, sag)
		p.line(x, last_y, x, y, color)
		last_y = y


static func _cable_y(x: int, x0: int, y0: int, x1: int, y1: int, sag: int) -> int:
	var t := float(x - x0) / float(x1 - x0)
	return roundi(lerpf(y0, y1, t) + 4.0 * sag * t * (1.0 - t))


static func _market(p: PixelPlane, room: int) -> void:
	var wash: Array = [
		[Color("#433051"), Color("#805065"), Color("#664452"), Color("#2d2132")],
		[Color("#513445"), Color("#976052"), Color("#715057"), Color("#2e222e")],
		[Color("#4d2b48"), Color("#774257"), Color("#65415c"), Color("#2d1f33")],
	][room]
	_wash(p, wash)
	_stars(p, 26, 42, Color("#c08a7b"))
	_market_roofline(p, 118, wash[2].darkened(0.08), wash[2].lightened(0.09))
	_market_roofline(p, 149, Color("#4b3448"), Color("#654552"))
	match room:
		0:
			_shop(p, -12, 4, 79, Color("#895353"), Color("#583845"))
			_shop(p, 249, 15, 82, Color("#70424a"), Color("#482e40"))
			_shop_sign(p, 8, 24, "SOUP", Color("#dca681"))
			_shop_sign(p, 272, 35, "CAFE", Color("#d3a384"))
			_awning(p, -9, 43, 46, Color("#b56a58"), Color("#dba076"))
			_awning(p, 238, 58, 93, Color("#a3545b"), Color("#c88970"))
			_shop_crest(p, 25, 82, false)
			_market_string(p, [37, 18, 286, 12, 13], [66, 104, 151, 196, 241])
		1:
			_shop(p, -14, 22, 107, Color("#956555"), Color("#624048"))
			_shop(p, 220, -1, 122, Color("#775361"), Color("#49374d"))
			_shop_sign(p, 8, 33, "TEA HOUSE", Color("#e6bc84"))
			_shop_sign(p, 255, 17, "SAFFRON", Color("#dfaf7c"))
			_awning(p, -9, 65, 117, Color("#946057"), Color("#c59466"))
			_awning(p, 212, 34, 120, Color("#7d5065"), Color("#bb7c68"))
			_shop_crest(p, 59, 117, true)
			_market_string(p, [14, 8, 240, 15, 15], [40, 88, 132, 175, 221])
			_lantern(p, 278, 51, true)
		2:
			_shop(p, -18, 8, 91, Color("#854759"), Color("#543447"))
			_shop(p, 235, 8, 104, Color("#854759"), Color("#543447"))
			_market_gate(p)
			_shop_sign(p, 279, 19, "CLOSED", Color("#d5a589"))
			_awning(p, -12, 45, 63, Color("#a95265"), Color("#d48b71"))
			_awning(p, 256, 51, 74, Color("#a95265"), Color("#d48b71"))
			_shutter(p, 11, 124, 26)
			_shutter(p, 279, 122, 34)
			_market_string(p, [3, 27, 316, 27, 9], [42, 84, 121, 161, 202, 241, 279])
	_market_alley(p, room)
	_quiet_air(p, Color("#352938"))


static func _market_roofline(p: PixelPlane, base_y: int, wall: Color, lamp: Color) -> void:
	var x := -12
	while x < SIZE.x:
		var w := p.rng.randi_range(17, 33)
		var y := base_y - p.rng.randi_range(17, 43)
		var ridge := y - p.rng.randi_range(6, 12)
		p.poly([[x - 3, y + 1], [x + 4, ridge + 3], [x + w - 9, ridge],
			[x + w + 3, y + 2], [x + w, y + 5], [x + w, 180], [x, 180],
			[x, y + 5]], wall)
		p.line(x + 4, ridge + 3, x + w - 9, ridge, wall.lightened(0.075))
		if p.rng.randi_range(0, 2) != 0:
			p.box(x + w - 9, ridge - 4, 4, 8, wall)
			p.box(x + w - 10, ridge - 4, 6, 1, wall.lightened(0.035))
		for wx in range(x + 4, x + w - 3, 8):
			var wy := y + p.rng.randi_range(7, 12)
			p.box(wx, wy, 3, 6, wall.darkened(0.17))
			if p.rng.randi_range(0, 4) < 2:
				p.box(wx + 1, wy + 2, 1, 3, lamp)
		x += w + p.rng.randi_range(0, 3)


static func _shop(p: PixelPlane, x: int, y: int, w: int, plaster: Color, side: Color) -> void:
	var ink := Color("#392738")
	var trim := plaster.lightened(0.23)
	p.box(x, y + 9, w, 180 - y, ink)
	p.box(x + 3, y + 12, w - 6, 180 - y, plaster)
	p.poly([[x + w - 14, y + 13], [x + w, y + 7], [x + w, 180],
		[x + w - 14, 180]], side)
	p.poly([[x - 5, y + 13], [x + 3, y + 4], [x + 11, y],
		[x + w - 9, y], [x + w + 4, y + 12], [x + w - 1, y + 16],
		[x - 4, y + 17]], ink)
	p.path([[x - 3, y + 12], [x + 4, y + 4], [x + 11, y + 1],
		[x + w - 9, y + 1], [x + w + 3, y + 12]], side.lightened(0.22))
	for course in range(3):
		var ty := y + 5 + course * 3
		for tx in range(x + 6 + (course % 2) * 4, x + w - 6, 8):
			p.path([[tx, ty], [tx + 2, ty + 1], [tx + 5, ty + 1]], side.lightened(0.11))
	for i in range(38):
		var bx := p.rng.randi_range(x + 4, x + w - 17)
		var by := p.rng.randi_range(y + 19, 173)
		p.box(bx, by, p.rng.randi_range(2, 7), 1, plaster.darkened(0.14))
		if i % 3 == 0:
			p.box(bx + 1, by + 1, 3, 1, plaster.lightened(0.05))
	for wx in range(x + 9, x + w - 15, 25):
		_shop_window(p, wx, y + 19, side, trim, false)
		_shop_window(p, wx + 2, 131 + (wx % 4), side, trim, true)
	p.box(x + 3, y + 17, 2, 180 - y, side)
	p.box(x + w - 15, y + 15, 2, 180 - y, ink)
	p.box(x + w - 16, y + 18, 1, 180 - y, trim.darkened(0.19))


static func _shop_window(p: PixelPlane, x: int, y: int, frame: Color, trim: Color,
		tall: bool) -> void:
	var h := 26 if tall else 15
	p.poly([[x, y + 6], [x + 3, y + 2], [x + 7, y], [x + 12, y + 1],
		[x + 16, y + 6], [x + 16, y + h], [x, y + h]], frame.darkened(0.3))
	p.path([[x, y + h - 1], [x, y + 6], [x + 3, y + 2], [x + 7, y],
		[x + 12, y + 1], [x + 16, y + 6]], trim.darkened(0.28))
	var pane := Color("#a96755") if tall else Color("#bc8163")
	p.box(x + 4, y + 6, 4, h - 9, pane)
	p.box(x + 9, y + 6, 3, h - 9, pane.darkened(0.11))
	p.box(x + 4, y + 10, 8, 1, frame)
	p.box(x - 1, y + h, 18, 2, frame)


static func _shop_sign(p: PixelPlane, x: int, y: int, text: String, color: Color) -> void:
	var width := text.length() * 4 + 8
	p.box(x + 1, y - 4, 1, 6, Color("#45293b"))
	p.box(x + width - 2, y - 4, 1, 6, Color("#45293b"))
	p.box(x, y, width, 10, Color("#4e2c42"))
	p.box(x + 1, y + 1, width - 2, 1, color.darkened(0.39))
	p.box(x + 1, y + 8, width - 2, 1, color.darkened(0.53))
	_letters(p, x + 5, y + 3, text, color)


static func _shop_crest(p: PixelPlane, x: int, y: int, tea: bool) -> void:
	p.oval(x, y, 13, 11, Color("#654550"))
	p.oval(x, y, 10, 8, Color("#8a6058"))
	var glaze := Color("#ba8a6c")
	if tea:
		p.stamp(x - 7, y - 5, [".....bb.......", "....bbb.......", ".b.bbbbbb..bb.",
			".bbbbbbbbbb..b", "..bbbbbbbbb.bb", "...bbbbbbbbb..", "....bbbbb.....",
			"..............", "...ssssssss..."], {"b": glaze, "s": glaze.darkened(0.26)})
	else:
		p.stamp(x - 7, y - 6, [".....s...s....", "....s...s.....", ".....s...s....",
			"..............", ".bbbbbbbbbbbb.", "..bbbbbbbbbb..", "...bbbbbbbb...",
			"....bbbbbb....", "....ssssss...."], {"b": glaze, "s": glaze.darkened(0.26)})


static func _shutter(p: PixelPlane, x: int, y: int, w: int) -> void:
	var oak := Color("#69454f")
	var stud := Color("#9b665b")
	p.poly([[x, y + 28], [x, y + 7], [x + 5, y + 2], [x + 10, y],
		[x + w - 9, y], [x + w - 4, y + 2], [x + w, y + 7], [x + w, y + 28]],
		Color("#412c3e"))
	p.box(x + 3, y + 8, w - 6, 19, oak)
	p.box(x + 6, y + 5, w - 12, 3, oak)
	for ix in range(x + 6, x + w - 4, 4):
		p.box(ix, y + 7, 1, 20, oak.darkened(0.3))
		p.box(ix + 1, y + 9 + ix % 4, 1, 13, oak.lightened(0.05))
	var mid := x + (w >> 1)
	p.path([[x + 3, y + 22], [mid, y + 11], [x + w - 3, y + 22]], stud)
	p.box(mid, y + 14, 1, 13, oak.darkened(0.44))
	p.box(mid - 2, y + 17, 5, 2, stud.darkened(0.09))


static func _awning(p: PixelPlane, x: int, y: int, w: int, cloth: Color, light: Color) -> void:
	var shadow := Color("#4b2d42")
	p.poly([[x + 6, y], [x + w - 6, y], [x + w + 2, y + 14],
		[x + w - 3, y + 19], [x + 3, y + 19], [x - 2, y + 14]], shadow)
	for fold in range(0, w, 8):
		var end := mini(fold + 8, w)
		var a := x + fold
		var b := x + end
		var skew := roundi(5.0 - (float(fold) + 4.0) * 10.0 / float(w))
		var color := cloth if (fold >> 3) % 2 == 0 else light
		p.poly([[a + skew, y + 1], [b + skew, y + 1], [b, y + 12],
			[a, y + 12]], color)
		p.line(a + skew, y + 2, a, y + 11, color.darkened(0.21))
		p.box(a + 1, y + 12, b - a - 1, 3, color.darkened(0.09))
		p.box(a + 2, y + 15, b - a - 3, 2, color.darkened(0.26))
		p.box(a + 3, y + 17, b - a - 5, 1, shadow)
		p.box(a + skew + 1, y + 1, b - a - 2, 1, color.lightened(0.16))


static func _market_gate(p: PixelPlane) -> void:
	var posts := Color("#492b3c")
	for x in [57, 245]:
		p.box(x, 26, 15, 122, posts)
		p.box(x + 2, 26, 2, 115, Color("#93595d"))
		p.box(x + 4, 36, 7, 20, Color("#6a3b4b"))
		p.box(x - 3, 30, 21, 4, Color("#61364a"))
		for dy in [52, 126]:
			p.path([[4, dy], [7, dy - 4], [10, dy], [7, dy + 6], [4, dy]], Color("#a16565"), x)
	p.poly([[48, 28], [53, 24], [65, 24], [88, 12], [115, 6], [204, 6],
		[231, 12], [254, 24], [266, 24], [272, 28], [266, 34], [249, 33],
		[226, 23], [198, 17], [121, 17], [93, 23], [70, 33], [53, 34]], posts)
	p.path([[50, 27], [65, 26], [90, 14], [115, 8], [204, 8], [229, 14],
		[254, 26], [269, 27]], Color("#b5746a"))
	p.path([[56, 31], [69, 30], [92, 20], [121, 14], [197, 14], [225, 20],
		[249, 30], [264, 31]], Color("#784453"))
	for x in [116, 130, 146, 160, 174, 189, 202]:
		p.stamp(x - 2, 10, ["..a..", ".aba.", "ab.ba", ".aba.", "..a.."],
			{"a": Color("#a36261"), "b": Color("#714252")})
	_shop_sign(p, 163, 19, "NIGHT MARKET", Color("#e2ad7b"))


static func _market_string(p: PixelPlane, cord: Array, lamps: Array) -> void:
	var x0 := int(cord[0])
	var y0 := int(cord[1])
	var x1 := int(cord[2])
	var y1 := int(cord[3])
	var sag := int(cord[4])
	_cable(p, x0, y0, x1, y1, sag, Color("#38283a"))
	for i in range(lamps.size()):
		var x := int(lamps[i])
		var y := _cable_y(x, x0, y0, x1, y1, sag)
		_lantern(p, x, y, i % 3 == 1)


static func _lantern(p: PixelPlane, x: int, y: int, long: bool) -> void:
	for dy in range(-9, 22):
		for dx in range(-14, 15):
			var px := x + dx
			var py := y + dy
			if px < 0 or px >= SIZE.x or py < 0 or py >= SIZE.y:
				continue
			var d := dx * dx + (dy - 7) * (dy - 7)
			if d < 196:
				var light := 0.18 * (1.0 - float(d) / 196.0)
				var color := p.image.get_pixel(px, py).lerp(Color("#cf8f65"), light)
				p.dot(px, py, color)
	p.box(x, y, 1, 5, Color("#462c3d"))
	var colors := {"k": Color("#59323f"), "s": Color("#a9524f"),
		"o": Color("#da8254"), "g": Color("#f0af68"), "h": Color("#ffda93")}
	if long:
		p.stamp(x - 5, y + 3, [
			"...kkkkk...", "..ksgggsk..", ".ksgghgosk.", ".ksgghgosk.", ".ksghhgosk.",
			".ksgghgosk.", ".ksggggosk.", "..ksggosk..", "...kkkkk...", ".....o.....",
			".....o.....", "....oso....",
		], colors)
	else:
		p.stamp(x - 5, y + 3, [
			"...kkkkk...", "..soggogs..", ".soghhhgos.", "ksgghhhgosk",
			"ksoggggosk.", ".ksogoosk..", "..kkkkkk...", ".....o.....", "....oso....",
		], colors)


static func _market_alley(p: PixelPlane, room: int) -> void:
	p.poly([[-1, 170], [45, 159], [111, 153], [181, 154], [249, 161], [321, 174],
		[321, 180], [-1, 180]], Color("#362735"))
	for i in range(95):
		var x := p.rng.randi_range(2, 316)
		var y := p.rng.randi_range(157, 179)
		var w := p.rng.randi_range(2, 8)
		var c := Color("#62404d") if i % 5 == 0 else Color("#4b3444")
		p.box(x, y, w, 1, c)
		p.dot(x + w, y + 1, c.darkened(0.12))
	for x in [7, 25, 46, 79 + room * 12, 234 - room * 11, 268, 286, 305]:
		var y := p.rng.randi_range(160, 174)
		var c := Color("#9c5750") if int(x) % 2 else Color("#75616a")
		_pottery(p, int(x), y, p.rng.randi_range(4, 8), c)
	for x in [60 + room * 11, 259 - room * 9]:
		var y := p.rng.randi_range(158, 168)
		p.oval(x, y + 6, 12, 5, Color("#2f2435"))
		p.oval(x, y + 2, 10, 4, Color("#765048"))
		p.oval(x, y + 2, 8, 2, Color("#4b3241"))
		for i in range(7):
			var px := int(x) + p.rng.randi_range(-6, 6)
			p.oval(px, y + p.rng.randi_range(-2, 1), 2, 2,
				Color("#bc7560") if i % 2 else Color("#d29968"))
		p.path([[x - 9, y + 4], [x - 4, y + 6], [x + 5, y + 6], [x + 9, y + 4]],
			Color("#9e6953"))


static func _pottery(p: PixelPlane, x: int, y: int, w: int, glaze: Color) -> void:
	p.oval(x, y + 6, w + 2, 2, Color("#302334"))
	p.poly([[x - 2, y - 8], [x + 3, y - 8], [x + 3, y - 5], [x + w, y - 1],
		[x + w, y + 3], [x + w - 2, y + 6], [x - w + 2, y + 6], [x - w, y + 2],
		[x - w + 1, y - 2], [x - 2, y - 5]], glaze.darkened(0.28))
	p.path([[x - 2, y - 7], [x - 2, y - 4], [x - w + 2, y], [x - w + 2, y + 3]],
		glaze.lightened(0.17))
	p.box(x - w + 2, y + 1, w + 1, 2, glaze)
	p.box(x - 3, y - 9, 7, 2, glaze)
	p.box(x - 1, y - 9, 4, 1, glaze.darkened(0.41))


static func _roof(p: PixelPlane, room: int) -> void:
	var wash: Array = [
		[Color("#202c55"), Color("#435d82"), Color("#656985"), Color("#313654")],
		[Color("#20274e"), Color("#3d6381"), Color("#5b778e"), Color("#26384f")],
		[Color("#222645"), Color("#3e547e"), Color("#65698e"), Color("#303252")],
		[Color("#182a48"), Color("#2d5576"), Color("#596e86"), Color("#283852")],
	][room]
	_wash(p, wash)
	_stars(p, 32, 54, Color("#98acbd"))
	_cloud(p, 31 + 33 * room, 16, 82, wash[1].darkened(0.11), wash[1].lightened(0.13))
	_cloud(p, 173 + 18 * (room % 2), 51 + 4 * room, 98,
		wash[1].lightened(0.11), wash[2].darkened(0.08))
	_city(p, 126, wash[2].darkened(0.25), wash[2].lightened(0.11))
	_city(p, 151, Color("#353d60"), Color("#7d8499"))
	match room:
		0:
			_roof_house(p, -13, 61, 88, Color("#323e62"), Color("#516789"))
			_roof_house(p, 252, 81, 85, Color("#303d60"), Color("#577494"))
			_aerial(p, 34, 62, 48, -1)
			_aerial(p, 65, 63, 31, 1)
			_aerial(p, 277, 82, 44, -1)
			_cable(p, 34, 51, 65, 55, 6, Color("#222d4c"))
			_roof_sign(p, 103, 26, "ROOFTOP", Color("#7cc2cb"), false)
			_windsock(p, 308, 26)
		1:
			_roof_house(p, -17, 91, 93, Color("#354666"), Color("#5c778e"))
			_roof_house(p, 235, 72, 97, Color("#344663"), Color("#527b93"))
			_tank(p, 21, 33)
			_roof_sign(p, 128, 37, "PANORAMA", Color("#bed2d2"), false)
			_roof_sign(p, 241, 53, "ON AIR", Color("#e1a79e"), true)
			_aerial(p, 298, 77, 50, 1)
			_cable(p, 49, 80, 298, 49, 8, Color("#303d5c"))
			_gulls(p, 194, 19)
		2:
			_roof_house(p, -9, 83, 66, Color("#303554"), Color("#5d6889"))
			_roof_house(p, 239, 74, 91, Color("#323b5d"), Color("#607998"))
			_aerial(p, 24, 84, 55, 1)
			_dish(p, 264, 40)
			_roof_sign(p, 77, 19, "SIGNAL", Color("#8ab6db"), false)
			_cable(p, 23, 63, 275, 71, 3, Color("#343d60"))
			_roof_service(p, 296, 144)
		3:
			_roof_house(p, -12, 72, 83, Color("#293d5c"), Color("#48728c"))
			_roof_house(p, 255, 67, 82, Color("#2a425e"), Color("#53829a"))
			_relay_mast(p, 209, 12)
			_aerial(p, 36, 73, 43, 1)
			_aerial(p, 284, 67, 36, -1)
			_roof_sign(p, 260, 46, "RELAY", Color("#8bc5c8"), true)
			_cable(p, 36, 52, 209, 52, 13, Color("#243754"))
			_cable(p, 209, 52, 285, 53, 8, Color("#243754"))
			_roof_service(p, 29, 131)
	_roof_lower(p, room)
	_quiet_air(p, Color("#2c3850"))


static func _cloud(p: PixelPlane, x: int, y: int, w: int, base: Color, rim: Color) -> void:
	p.poly([[x, y + 7], [x + 13, y + 5], [x + 22, y + 5], [x + 26, y + 2],
		[x + 38, y + 1], [x + 43, y + 3], [x + 56, y + 3], [x + 60, y + 5],
		[x + w - 13, y + 5], [x + w, y + 8], [x + w - 23, y + 10],
		[x + 16, y + 10]], base)
	p.path([[x + 12, y + 6], [x + 22, y + 6], [x + 27, y + 3], [x + 38, y + 2],
		[x + 43, y + 4], [x + 56, y + 4]], rim)
	p.box(x + w - 16, y + 4, 15, 1, base)
	p.box(x + w - 6, y + 11, 12, 1, base)
	p.box(x - 8, y + 9, 9, 1, rim.darkened(0.06))


static func _city(p: PixelPlane, ridge: int, wall: Color, light: Color) -> void:
	var x := -6
	while x < SIZE.x:
		var w := p.rng.randi_range(10, 25)
		var y := ridge - p.rng.randi_range(7, 37)
		var top := p.rng.randi_range(0, 7)
		p.box(x, y, w, 180 - y, wall)
		p.box(x + w - 4, y + 1, 4, 180 - y, wall.darkened(0.075))
		p.box(x + 2, y - top, w - 6, top + 1, wall)
		p.box(x + 1, y - top - 1, w - 4, 1, wall.lightened(0.045))
		if top > 4:
			p.line(x + 4, y - top - 6, x + 4, y - top, wall)
			p.box(x + 3, y - top - 5, 5, 1, wall)
		for wy in range(y + 5, ridge + 19, 7):
			for wx in range(x + 2, x + w - 3, 5):
				var lit := p.rng.randi_range(0, 7)
				if lit < 3:
					p.box(wx, wy, 2, 2, light.darkened(0.14 * lit))
				elif lit == 3:
					p.box(wx, wy, 2, 2, wall.darkened(0.1))
		x += w + p.rng.randi_range(0, 3)


static func _roof_house(p: PixelPlane, x: int, y: int, w: int, wall: Color, rim: Color) -> void:
	var ink := wall.darkened(0.4)
	p.poly([[x, y + 8], [x + 13, y - 1], [x + w - 10, y - 1], [x + w + 3, y + 6],
		[x + w, y + 13], [x + w, 180], [x, 180]], ink)
	p.box(x + 1, y + 13, w - 4, 180 - y, wall)
	p.poly([[x - 3, y + 8], [x + 13, y], [x + w - 11, y], [x + w + 2, y + 7],
		[x + w - 12, y + 12], [x + 3, y + 12]], rim.darkened(0.28))
	p.path([[x - 2, y + 8], [x + 13, y + 1], [x + w - 12, y + 1],
		[x + w + 1, y + 7], [x + w - 12, y + 12]], rim.darkened(0.13))
	p.poly([[x + w - 18, y + 14], [x + w - 3, y + 9], [x + w - 3, 180],
		[x + w - 18, 180]], wall.darkened(0.26))
	p.box(x + w - 20, y + 16, 2, 180 - y, rim.darkened(0.55))
	for wx in range(x + 8, x + w - 29, 15):
		p.box(wx, y + 25, 10, 25, ink)
		p.box(wx + 1, y + 26, 8, 21, rim.darkened(0.41))
		p.box(wx + 2, y + 27, 6, 9, rim.darkened(0.29))
		p.box(wx + 4, y + 26, 1, 21, ink)
		p.box(wx + 1, y + 34, 8, 1, ink)
		p.box(wx - 1, y + 49, 12, 1, rim.darkened(0.33))
	for i in range(34):
		var bx := p.rng.randi_range(x + 2, x + w - 22)
		var by := p.rng.randi_range(y + 18, 175)
		p.box(bx, by, p.rng.randi_range(2, 8), 1, wall.lightened(0.055))


static func _aerial(p: PixelPlane, x: int, ground: int, h: int, tilt: int) -> void:
	var y := ground - h
	var frame := Color("#212e4a")
	var shine := Color("#647f9b")
	p.box(x - 1, y, 3, h + 5, frame)
	p.box(x - 1, y + 1, 1, h - 1, shine.darkened(0.21))
	p.line(x - 16, y + 8 - 3 * tilt, x + 18, y + 8 + 3 * tilt, frame)
	p.line(x - 15, y + 7 - 3 * tilt, x + 17, y + 7 + 3 * tilt, shine)
	for i in range(-2, 3):
		var tip_y := y + 7 + i * tilt
		p.line(x + i * 6 - 1, tip_y - 4, x + i * 6 + 1, tip_y + 5, frame)
		p.dot(x + i * 6 - 1, tip_y - 4, shine)
	p.path([[x - 6, ground + 1], [x, ground - 10], [x + 6, ground + 1]], frame)
	p.box(x - 6, ground + 2, 13, 2, frame)
	p.dot(x, y - 1, Color("#be8795"))


static func _windsock(p: PixelPlane, x: int, y: int) -> void:
	p.box(x, y - 2, 2, 58, Color("#2d405f"))
	p.box(x, y - 2, 1, 51, Color("#637c95"))
	p.path([[0, -1], [-7, 2], [-8, 8], [0, 13]], Color("#344561"), x, y)
	p.poly([[x - 6, y + 2], [x - 13, y + 2], [x - 21, y + 6], [x - 30, y + 4],
		[x - 30, y + 8], [x - 21, y + 10], [x - 11, y + 9], [x - 5, y + 11]],
		Color("#aa687d"))
	p.path([[-30, 4], [-21, 6], [-13, 2], [-6, 2]], Color("#d79198"), x, y)
	p.path([[-30, 8], [-21, 10], [-12, 9], [-5, 11]], Color("#654d68"), x, y)
	p.path([[-12, 3], [-11, 7], [-11, 9]], Color("#d8adad"), x, y)
	p.path([[-21, 7], [-20, 9]], Color("#c19aa7"), x, y)
	p.oval(x - 6, y + 6, 2, 4, Color("#74526c"))
	p.line(x - 6, y + 3, x - 6, y + 8, Color("#d68e96"))


static func _gulls(p: PixelPlane, x: int, y: int) -> void:
	for offset in [[0, 5], [12, 0], [22, 9]]:
		var dx := int(offset[0])
		var dy := int(offset[1])
		p.path([[dx, dy], [dx + 2, dy - 1], [dx + 4, dy + 1], [dx + 6, dy]],
			Color("#93aeba"), x, y)


static func _roof_service(p: PixelPlane, x: int, y: int) -> void:
	var hull := Color("#526982")
	var seam := Color("#303e59")
	p.box(x - 11, y - 9, 22, 41, seam)
	p.poly([[x - 10, y - 7], [x + 5, y - 7], [x + 10, y - 4], [x + 10, y + 33],
		[x - 10, y + 33]], hull.darkened(0.32))
	p.box(x - 7, y - 5, 13, 22, hull)
	p.box(x - 6, y - 1, 11, 12, seam)
	for dy in [1, 4, 7]:
		p.box(x - 5, y + dy, 9, 1, hull)
	p.box(x - 2, y + 13, 4, 2, hull.lightened(0.17))
	p.dot(x - 1, y + 13, Color("#90b2ad"))
	p.path([[3, 17], [3, 24], [0, 27], [0, 36]], hull, x, y)


static func _tank(p: PixelPlane, x: int, y: int) -> void:
	var ink := Color("#25334d")
	p.path([[-11, 60], [-8, 32], [8, 32], [12, 60], [-10, 42], [10, 42],
		[-11, 60]], ink, x, y)
	p.box(x - 11, y + 35, 2, 24, Color("#485b70"))
	p.box(x + 9, y + 36, 2, 23, Color("#485b70"))
	p.poly([[x - 17, y + 10], [x - 13, y + 5], [x - 5, y + 1], [x + 4, y + 1],
		[x + 13, y + 5], [x + 17, y + 10], [x + 17, y + 30],
		[x + 10, y + 35], [x - 10, y + 35], [x - 17, y + 30]], ink)
	p.oval(x, y + 10, 16, 6, Color("#435b75"))
	p.poly([[x - 16, y + 11], [x - 12, y + 14], [x + 4, y + 16],
		[x + 15, y + 13], [x + 15, y + 29], [x + 8, y + 33],
		[x - 9, y + 33], [x - 16, y + 30]], Color("#4c637a"))
	p.box(x - 5, y + 16, 5, 17, Color("#5d7488"))
	for dy in [15, 24, 31]:
		p.path([[-16, dy - 1], [-9, dy + 1], [6, dy + 1], [15, dy - 1]],
			Color("#2c405b"), x, y)
		p.dot(x - 9, y + dy, Color("#9aaabb"))
	p.path([[-16, 9], [-12, 6], [-5, 4], [6, 4], [13, 7]], Color("#748c9d"), x, y)
	p.line(x + 16, y + 17, x + 16, y + 55, Color("#687f94"))
	p.line(x + 19, y + 17, x + 19, y + 55, Color("#2b3d58"))
	for dy in range(18, 56, 4):
		p.box(x + 16, y + dy, 4, 1, Color("#5a768d"))


static func _roof_sign(p: PixelPlane, x: int, y: int, text: String, light: Color, upright: bool) -> void:
	var w := text.length() * 4 + 19
	var casing := Color("#293754")
	var bezel := Color("#536889")
	var mount := 15 if upright else -9
	p.box(x + 3, mini(y, y + mount), 2, absi(mount) + 10, bezel.darkened(0.12))
	p.box(x + w - 8, mini(y, y + mount), 2, absi(mount) + 10, bezel.darkened(0.12))
	p.box(x + 1, y, w - 2, 13, casing)
	p.box(x, y + 2, w, 9, casing)
	p.box(x + 2, y + 1, w - 4, 1, bezel)
	p.box(x + 2, y + 11, w - 4, 1, bezel.darkened(0.21))
	p.line(x + w - 2, y + 2, x + w - 2, y + 10, bezel.darkened(0.26))
	p.path([[3, 6], [5, 4], [7, 6], [5, 8], [3, 6]], light.darkened(0.23), x, y)
	_letters(p, x + 11, y + 4, text, light)


static func _dish(p: PixelPlane, x: int, y: int) -> void:
	var ink := Color("#253352")
	p.path([[10, 12], [17, 34], [3, 37], [10, 15], [21, 35]], ink, x, y)
	p.line(x + 11, y + 15, x + 18, y + 34, Color("#697e9d"))
	p.box(x, y + 36, 24, 3, ink)
	p.poly([[x - 15, y - 15], [x - 13, y + 1], [x - 8, y + 10], [x + 1, y + 16],
		[x + 14, y + 17], [x + 31, y + 11], [x + 15, y + 7], [x - 1, y - 2]],
		Color("#577397"))
	p.poly([[x - 12, y - 7], [x - 8, y + 6], [x + 2, y + 13], [x + 14, y + 14],
		[x + 27, y + 11], [x + 11, y + 7], [x - 1, y]], Color("#435a7e"))
	p.path([[-15, -15], [-13, 1], [-8, 10], [1, 16], [14, 17], [31, 11]],
		Color("#91a1bb"), x, y)
	p.path([[-15, -15], [-1, -2], [15, 7], [31, 11]], Color("#7c9bb8"), x, y)
	p.path([[-8, 10], [2, 8], [11, 13], [22, 14]], Color("#354968"), x, y)
	p.line(x - 4, y + 6, x + 5, y - 12, Color("#283b5a"))
	p.line(x - 3, y + 6, x + 6, y - 12, Color("#829eb7"))
	p.box(x + 4, y - 14, 6, 3, Color("#7299af"))
	p.dot(x + 9, y - 14, Color("#e2af9e"))


static func _relay_mast(p: PixelPlane, x: int, y: int) -> void:
	var metal := Color("#334e6b")
	var edge := Color("#63899f")
	p.box(x, y, 1, 8, edge)
	p.box(x - 1, y - 1, 3, 2, Color("#df9a94"))
	p.path([[0, 6], [-4, 11], [-6, 39], [-17, 121]], metal, x, y)
	p.path([[0, 6], [4, 11], [6, 39], [17, 121]], metal, x, y)
	p.path([[0, 8], [-3, 12], [-5, 39], [-16, 120]], edge, x, y)
	for i in range(7):
		var dy := 14 + i * 14
		var w := 4 + i * 2
		p.path([[-w, dy], [w, dy], [-w - 2, dy + 14]], metal, x, y)
		p.dot(x - w, y + dy, edge)
	for side in [-1, 1]:
		var sx := x + int(side) * 9
		p.box(sx - 3, y + 14, 7, 15, Color("#223951"))
		p.box(sx - 2, y + 13, 4, 14, Color("#567c95"))
		p.box(sx - 2, y + 15, 2, 10, Color("#7b9fb0"))
		p.line(sx, y + 29, x, y + 33, metal)


static func _roof_lower(p: PixelPlane, room: int) -> void:
	for vent in [[-6, 158, 23], [55 + room * 15, 166, 25], [235 - room * 9, 160, 21],
			[300, 169, 25]]:
		var x := int(vent[0])
		var y := int(vent[1])
		var w := int(vent[2])
		p.box(x + 1, y + 4, w, 13, Color("#262f4c"))
		p.poly([[x - 2, y + 4], [x + 3, y], [x + w - 3, y], [x + w, y + 4],
			[x + w - 1, y + 6], [x, y + 6]], Color("#536582"))
		p.box(x + 3, y + 7, w - 5, 8, Color("#3e506d"))
		for dy in [1, 4, 7]:
			p.box(x + 4, y + 7 + dy, w - 7, 1, Color("#2d3e60"))
		p.dot(x + w - 2, y + 6, Color("#8d91a3"))
	for i in range(52):
		var x := p.rng.randi_range(0, 319)
		var y := p.rng.randi_range(153, 179)
		p.box(x, y, p.rng.randi_range(1, 4), 1, Color("#4b5471"))


static func _garden(p: PixelPlane, room: int) -> void:
	var wash: Array = [
		[Color("#153442"), Color("#2d615c"), Color("#4b7569"), Color("#203b3d")],
		[Color("#173745"), Color("#315a63"), Color("#437470"), Color("#233843")],
		[Color("#162c40"), Color("#2a5057"), Color("#3d6c60"), Color("#213838")],
	][room]
	_wash(p, wash)
	_stars(p, 32, 63, Color("#9fc5ae"))
	match room:
		0:
			_moon(p, 190, 31, 12, false)
			_cloud(p, 160, 43, 68, Color("#376664"), Color("#557e70"))
			_garden_thicket(p, 127, Color("#294f51"), Color("#335b55"))
			_greenhouse(p, [[-19, 58], [18, 38], [60, 23], [109, 13], [161, 10],
				[200, 13], [274, 27], [303, 38], [338, 58]], Color("#284f51"), Color("#83a894"))
			_palm(p, 46, 159, 36, 34)
			_palm(p, 287, 175, 297, 53)
		1:
			_moon(p, 235, 23, 16, true)
			_cloud(p, 47, 21, 95, Color("#284950"), Color("#42636a"))
			_garden_thicket(p, 120, Color("#2d5157"), Color("#385f60"))
			_greenhouse(p, [[-18, 61], [36, 30], [71, 20], [109, 29],
				[154, 55], [191, 70]], Color("#254c51"), Color("#82a291"))
			_greenhouse(p, [[155, 74], [198, 50], [241, 42], [284, 47], [337, 66]],
				Color("#26494e"), Color("#729a92"))
			_rosette(p, 69, 37, 10)
			_hanging(p, 29, 38, 0)
			_hanging(p, 287, 49, 1)
			_garden_sign(p, 151, 44)
		2:
			_moon(p, 165, 35, 15, false)
			_cloud(p, 91, 47, 93, Color("#386054"), Color("#55796b"))
			_garden_thicket(p, 127, Color("#25484a"), Color("#31574e"))
			_window_house(p)
			_greenhouse(p, [[-17, 74], [23, 62], [65, 53], [91, 41], [109, 19], [146, 7],
				[183, 7], [211, 19], [228, 41], [252, 53], [294, 62], [335, 74]],
				Color("#25474b"), Color("#76a092"))
			_vine(p, 68, 51, 36, 1, true)
			_vine(p, 253, 54, 36, -1, true)
			_rosette(p, 165, 9, 6)
	_garden_beds(p, room)
	_quiet_air(p, Color("#223c3b"))


static func _moon(p: PixelPlane, x: int, y: int, r: int, crescent: bool) -> void:
	for dy in range(maxi(-r - 8, -y), mini(r + 9, SIZE.y - y)):
		for dx in range(maxi(-r - 8, -x), mini(r + 9, SIZE.x - x)):
			var d := sqrt(float(dx * dx + dy * dy))
			if d <= r + 8.0:
				var sky := p.image.get_pixel(x + dx, y + dy)
				var glow := 0.21 * (1.0 - smoothstep(float(r) - 2.0, float(r) + 8.0, d))
				p.dot(x + dx, y + dy, sky.lerp(Color("#bbd5a5"), glow))
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx * dx + dy * dy > r * r:
				continue
			if crescent and (dx + 6) * (dx + 6) + (dy + 3) * (dy + 3) < r * r:
				continue
			var color := Color("#d3ddad")
			if dy > r / 3.0 or dx < -r / 2.0:
				color = Color("#a5c19d")
			if dy > r / 1.5:
				color = Color("#89a98e")
			p.dot(x + dx, y + dy, color)
	if not crescent:
		for crater in [[-6, -4, 4, 2], [4, 2, 5, 3], [3, -8, 2, 1], [-7, 5, 2, 2]]:
			var cx := x + int(crater[0])
			var cy := y + int(crater[1])
			p.oval(cx, cy, int(crater[2]), int(crater[3]), Color("#b7cba4"))
			p.box(cx - 1, cy + 1, int(crater[2]), 1, Color("#9ab69a"))


static func _garden_sign(p: PixelPlane, x: int, y: int) -> void:
	var bronze := Color("#758674")
	var frame := Color("#324a49")
	p.path([[x + 3, y], [x + 3, y - 5], [x + 34, y - 5], [x + 34, y]], frame)
	p.box(x, y + 1, 38, 9, frame)
	p.box(x + 2, y, 34, 11, frame)
	p.box(x + 3, y + 1, 32, 1, bronze)
	p.box(x + 3, y + 9, 32, 1, bronze.darkened(0.27))
	_letters(p, x + 5, y + 3, "EXPRESS", Color("#adb395"))


static func _window_house(p: PixelPlane) -> void:
	var tile := Color("#253740")
	var timber := Color("#475052")
	p.poly([[247, 63], [247, 47], [261, 38], [285, 23], [311, 36], [326, 46],
		[326, 159], [247, 159]], timber)
	p.poly([[239, 51], [259, 39], [282, 20], [287, 19], [309, 32], [326, 44],
		[326, 48], [307, 36], [285, 25], [261, 43], [244, 53]], tile)
	p.path([[240, 50], [260, 38], [282, 20], [287, 20], [308, 32], [323, 43]],
		Color("#5e6765"))
	p.path([[253, 57], [265, 50], [286, 32], [308, 45], [321, 50]], Color("#3d494c"))
	p.box(277, 46, 22, 27, tile)
	p.path([[277, 71], [277, 46], [285, 42], [291, 42], [298, 46], [298, 71]],
		Color("#8b8370"))
	p.box(280, 47, 16, 20, Color("#c29b70"))
	p.box(282, 48, 11, 13, Color("#d8b484"))
	p.box(287, 45, 2, 24, Color("#625b54"))
	p.box(279, 56, 17, 1, Color("#625b54"))
	p.box(277, 69, 22, 3, Color("#555552"))
	for i in range(20):
		var x := p.rng.randi_range(250, 316)
		p.box(x, p.rng.randi_range(80, 146), p.rng.randi_range(2, 7), 1, timber.darkened(0.16))


static func _garden_thicket(p: PixelPlane, ridge: int, trunk: Color, leaf: Color) -> void:
	var x := -8
	while x < SIZE.x:
		var y := ridge + p.rng.randi_range(-20, 12)
		var r := p.rng.randi_range(9, 20)
		p.poly([[x - r, 180], [x - r, y + 6], [x - 3, y], [x + 5, y + 3],
			[x + r, y + 9], [x + r, 180]], trunk)
		p.oval(x, y + 2, r, r - 3, trunk)
		for i in range(9):
			var tx := x + p.rng.randi_range(-r + 3, r - 3)
			var ty := y + p.rng.randi_range(-5, 13)
			p.box(tx, ty, p.rng.randi_range(2, 5), 1, leaf)
			p.dot(tx - 1, ty + 1, leaf.darkened(0.095))
		x += r + p.rng.randi_range(9, 16)


static func _greenhouse(p: PixelPlane, roof: Array, frame: Color, rim: Color) -> void:
	for i in range(1, roof.size()):
		var a: Array = roof[i - 1]
		var b: Array = roof[i]
		var ax := int(a[0])
		var ay := int(a[1])
		var bx := int(b[0])
		var by := int(b[1])
		var light := rim.darkened(0.18)
		var tint := 0.18 if i % 2 == 0 else 0.1
		for x in range(maxi(0, ax), mini(SIZE.x, bx)):
			var y0 := roundi(lerpf(ay, by, float(x - ax) / float(bx - ax)))
			for y in range(y0, 174):
				var color := p.image.get_pixel(x, y).lerp(frame, tint)
				p.dot(x, y, color)
		for twill in range(2 + i % 2):
			var lx := ax + 8 + twill * 7
			if lx + 6 >= bx:
				continue
			var ly := maxi(ay, by) + 9 + (i % 3) * 4 + twill * 3
			if p.image.get_pixel(clampi(lx, 0, SIZE.x - 1), ly + 5).g > 0.54:
				continue
			var glass := rim.lerp(frame, 0.63)
			p.line(lx, ly + 10, lx + 6, ly, glass)
			p.line(lx + 1, ly + 11, lx + 4, ly + 6, glass.lerp(frame, 0.3))
		p.line(ax, ay + 2, bx, by + 2, frame.darkened(0.4))
		p.line(ax, ay + 1, bx, by + 1, frame)
		p.line(ax, ay, bx, by, light)
		p.box(bx - 1, by + 3, 3, 161 - by, frame)
		p.box(bx - 1, by + 4, 1, 158 - by, frame.lightened(0.125))
		p.box(bx - 2, by + 3, 5, 3, frame.darkened(0.21))
		p.dot(bx, by + 4, light.darkened(0.32))
		if bx - ax > 28:
			var mx := (ax + bx) >> 1
			p.path([[ax + 2, ay + 18], [mx - 4, maxi(ay, by) + 12], [mx, maxi(ay, by) + 8],
				[mx + 4, maxi(ay, by) + 12], [bx - 2, by + 18]], frame.darkened(0.09))
			p.dot(mx, maxi(ay, by) + 8, rim.darkened(0.34))


static func _rosette(p: PixelPlane, x: int, y: int, r: int) -> void:
	p.oval(x, y, r, r, Color("#294b51"))
	p.oval(x, y, r - 2, r - 2, Color("#547971"))
	p.oval(x, y, r - 3, r - 3, Color("#395c60"))
	var glass := Color("#729a83")
	var petal := Color("#69918c")
	for dir in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		var d: Vector2i = dir * (r - 4)
		var c: Vector2i = dir * 2
		p.line(x + c.x, y + c.y, x + d.x, y + d.y, glass)
		var turn := Vector2i(-dir.y, dir.x)
		p.dot(x + c.x * 2 + turn.x, y + c.y * 2 + turn.y, petal)
		p.dot(x + c.x * 2 - turn.x, y + c.y * 2 - turn.y, petal)
	p.box(x - 1, y - 1, 3, 3, glass)
	p.dot(x, y, Color("#b7b785"))


static func _palm(p: PixelPlane, x: int, base: int, cx: int, crown: int) -> void:
	var bark := Color("#2c4e46")
	var foliage := Color("#285952")
	var light := Color("#4c8372")
	p.poly([[x - 4, base], [cx - 1, crown + 29], [cx - 2, crown],
		[cx + 3, crown], [cx + 4, crown + 29], [x + 3, base]], bark)
	for y in range(crown + 14, base - 4, 8):
		var t := float(y - crown) / float(base - crown)
		var px := roundi(lerpf(cx, x, t * t))
		p.path([[px - 2, y + 2], [px + 1, y + 1], [px + 2, y - 1]], Color("#567563"))
	for frond in [[-38, 17], [-36, 3], [-23, -10], [-9, -17], [10, -12], [33, 1], [39, 20]]:
		var dx := int(frond[0])
		var dy := int(frond[1])
		var last := Vector2i(cx, crown)
		var count := maxi(8, absi(dx))
		for j in range(1, count + 1):
			var t := float(j) / float(count)
			var tip := Vector2i(cx + roundi(t * dx), crown + roundi(dy * t * t - sin(t * PI) * 11.0))
			p.line(last.x, last.y, tip.x, tip.y, light.darkened(0.16))
			if j % 3 == 0:
				var length := roundi(sin(t * PI) * 10.0) + 2
				var bend := signi(dx) * length
				p.line(tip.x, tip.y, tip.x - roundi(bend * 0.38), tip.y + length, foliage)
				p.line(tip.x, tip.y - 1, tip.x + roundi(bend * 0.38), tip.y - (length >> 1), foliage)
				p.dot(tip.x, tip.y + 1, light)
			last = tip
	p.oval(cx, crown + 2, 4, 3, foliage)
	p.box(cx - 2, crown + 1, 3, 2, Color("#65947a"))


static func _hanging(p: PixelPlane, x: int, y: int, side: int) -> void:
	var frame := Color("#425f55")
	p.path([[x - 9, y + 13], [x, y], [x + 9, y + 13]], frame)
	p.path([[x - 5, y + 13], [x, y + 1], [x + 5, y + 13]], frame.darkened(0.12))
	p.oval(x, y + 14, 9, 3, Color("#936f60"))
	p.poly([[x - 9, y + 14], [x + 10, y + 14], [x + 5, y + 21],
		[x - 5, y + 21]], Color("#685558"))
	p.path([[x - 7, y + 15], [x - 4, y + 19], [x + 4, y + 19]], Color("#a7816b"))
	var direction := -1 if side == 0 else 1
	_vine(p, x - direction * 5, y + 13, 30, direction, false)
	_vine(p, x + direction * 2, y + 11, 24, -direction, true)


static func _vine(p: PixelPlane, x: int, y: int, h: int, dir: int, bloom: bool) -> void:
	var stem := Color("#568171")
	var leaf := Color("#68927b")
	var last := Vector2i(x, y)
	for dy in range(1, h):
		var swing := sin(float(dy) * 0.21) * 3.0 + dy * 0.24
		var at := Vector2i(x + dir * roundi(swing), y + dy)
		p.line(last.x, last.y, at.x, at.y, stem.darkened(0.22))
		if dy % 4 == 2:
			var side := 1 if dy % 8 == 2 else -1
			_leaf(p, at.x, at.y, at.x + side * p.rng.randi_range(3, 9), at.y - 3, 2, leaf)
			if bloom and dy % 12 == 2:
				_flower(p, at.x - side * 4, at.y + 1, Color("#ad9f97"), Color("#d9c89e"))
		last = at


static func _leaf(p: PixelPlane, x: int, y: int, tip_x: int, tip_y: int, w: int, c: Color) -> void:
	var mid_x := (x + tip_x) >> 1
	var mid_y := (y + tip_y) >> 1
	var normal := Vector2(float(y - tip_y), float(tip_x - x)).normalized() * w
	var nx := roundi(normal.x)
	var ny := roundi(normal.y)
	p.poly([[x, y], [mid_x + nx, mid_y + ny], [tip_x, tip_y],
		[mid_x - nx, mid_y - ny]], c.darkened(0.37))
	p.line(x, y, mid_x, mid_y, c.darkened(0.1))
	p.line(mid_x, mid_y, tip_x, tip_y, c)


static func _flower(p: PixelPlane, x: int, y: int, petal: Color, pollen: Color) -> void:
	p.stamp(x - 3, y - 3, [".p..p..", "ppp.pp.", ".pdpdp.", "..phppp", ".pdpdp.",
		".pp.pp.", "....p.."],
		{"p": petal, "d": petal.darkened(0.28), "h": pollen})


static func _garden_beds(p: PixelPlane, room: int) -> void:
	var mulch := Color("#253c3c")
	p.poly([[-1, 165], [39, 158], [93, 159], [143, 166], [195, 164], [252, 155],
		[285, 157], [321, 168], [321, 180], [-1, 180]], mulch)
	for i in range(84):
		var x := p.rng.randi_range(0, 319)
		var y := p.rng.randi_range(163, 179)
		p.box(x, y, p.rng.randi_range(1, 5), 1, mulch.lightened(0.055 + (i % 3) * 0.023))
	var beds: Array = [
		[[15, 174, 13, 26, 0], [64, 174, 13, 24, 1], [227, 177, 14, 18, 1],
			[300, 178, 14, 24, 0]],
		[[17, 176, 12, 21, 1], [82, 178, 14, 24, 2], [258, 174, 14, 21, 2],
			[303, 176, 11, 25, 1]],
		[[12, 176, 12, 19, 2], [55, 176, 13, 23, 1], [155, 179, 14, 21, 2],
			[261, 176, 13, 24, 2], [307, 173, 12, 22, 1]],
	][room]
	for bed in beds:
		_planter(p, bed[0], bed[1], bed[2], bed[3], bed[4])


static func _planter(p: PixelPlane, x: int, y: int, rx: int, h: int, species: int) -> void:
	var soil := Color("#243b3d")
	var vessel := Color("#5d7568") if species == 0 else Color("#7d6664")
	p.oval(x, y + 4, rx + 3, 3, Color("#203033"))
	p.poly([[x - rx, y - 7], [x + rx + 1, y - 7], [x + rx - 2, y + 2],
		[x + rx - 5, y + 4], [x - rx + 5, y + 4], [x - rx + 2, y + 2]],
		vessel.darkened(0.22))
	p.path([[x - rx + 1, y - 4], [x - rx + 3, y + 1], [x - rx + 6, y + 2],
		[x + rx - 4, y + 2]], vessel.lightened(0.08))
	p.oval(x, y - 7, rx, 4, vessel.lightened(0.14))
	p.oval(x, y - 8, rx - 2, 2, soil)
	for dx in range(-rx + 6, rx - 3, 4):
		p.dot(x + dx, y - 1, vessel)
	for stem in range(7):
		var y0 := y - 8 + p.rng.randi_range(-1, 1)
		var end_x := x + (stem - 3) * 4
		var end_y := y0 - h + p.rng.randi_range(1, 9) + absi(stem - 3) * 2
		var bend_x := end_x - (stem - 3) * 2
		var bend_y := (y0 + end_y) >> 1
		p.path([[x + stem - 3, y0], [bend_x, bend_y], [end_x, end_y]],
			Color("#436b60"))
		var leaf := Color("#64927c") if stem % 2 else Color("#4d7b6e")
		_leaf(p, bend_x, bend_y, bend_x + p.rng.randi_range(5, 10), bend_y - 5, 2, leaf)
		_leaf(p, bend_x, bend_y, bend_x - p.rng.randi_range(4, 9), bend_y - 4, 2, leaf)
		var tip_x := end_x + signi(stem - 3) * 3
		_leaf(p, bend_x, bend_y, tip_x, end_y, 2, leaf)
		if species > 0 and stem % 2 == 1:
			var petal := Color("#b48a97") if species == 2 else Color("#98ac87")
			_flower(p, tip_x, end_y, petal, Color("#d6c697"))
