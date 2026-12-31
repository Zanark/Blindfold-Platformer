extends RefCounted

const MILO := preload("res://assets/parcel/art/milo.png")
const ACT := preload("res://assets/parcel/art/act.png")
const LIFT := preload("res://assets/parcel/art/offer.png")
const FRIEND := preload("res://assets/parcel/art/friend.png")
const FOREMAN := preload("res://assets/parcel/art/foreman.png")

# The original ink, skin, jacket and socks; blue knit for Kai and two enamel finishes.
const INK := {
	"A": Color("#222222"), "B": Color("#333333"), "J": Color("#4d4d4d"),
	"H": Color("#d9ac8a"), "D": Color("#efc19c"), "L": Color("#fccba3"),
	"C": Color("#7725b3"), "G": Color("#f5ff3c"),
	"K": Color("#ddb644"), "W": Color.WHITE, "P": Color("#fff1cc"),
	"b": Color("#2867d6"), "d": Color("#22458e"), "l": Color("#79cdff"),
	"R": Color("#9f3944"), "E": Color("#dd4d4d"), "M": Color("#ff6e6e"),
	"O": Color("#ff9f39"), "Y": Color("#fbdf6b"), "g": Color("#9f9f9f"),
	"U": Color("#246e76"), "T": Color("#4abcb6"), "m": Color("#a5ffe5"),
}

const STRIDE := [
	[Vector2i(-2, 0), Vector2i(1, -1)],
	[Vector2i(1, 0), Vector2i(-1, -1)],
	[Vector2i(-1, -1), Vector2i(2, 0)],
	[Vector2i(1, -1), Vector2i(-1, 0)],
]

const RUNNER := [
	"......AAAAAAA...", ".AAA.AEEMMMMMA..", "..ARRREEEEOOOEA.", "...AAEEEOOOOOOEA",
	"....AREAAAAAAAAA", "...AORAJBBBBBBBA", "...AYRAJBBBBBBBA", "...AORAJBBBBBBBA",
	"....ARAJBBBBBBBA", ".....AEEOOOOOEA.", "......AAAAAAA...", "....AAAJJJA.....",
	"...AREEOEEERA...", "...AROOYYOORA...", "....AAAEEERA....", ".....AJJBBJA....",
	"....AAAAAAAAA...",
]
const OPERATOR := [
	"....AAA..........", "....A+A..........", ".....A...........", "...AAAAAAAAAAAAA.",
	"..AUTTTTTTTTmmmA.", "..AUAAAAAAAAAAAA.", ".AUAJBBBBBBBBBBA.", ".ATAJBBBBBBBBBBA.",
	".AUAJBBBBBBBBBBA.", ".AAAATTTTTTTTTTA.", "...AAAAAJJAAAAAA.", "....AJgggJA......",
	"..AAATTTTTTTTAA..", ".AUUAUAAAAAAATA..", ".ATTAUA++++AATA..", ".AUUAUAAAAAAATA..",
	"..AAAUUUUUUUUAA..", "....AAAAAAAAA....",
]

var _sheets: Dictionary[Texture2D, Image] = {}
var _frames: Dictionary[String, Texture2D] = {}
var _blue: Image


## Draw uncentered at (-16, -32) with CanvasItem.TEXTURE_FILTER_NEAREST.
func frame(who: String, pose: String, step: int = 0) -> Texture2D:
	var i := posmod(step, 4 if pose in ["walk", "follow", "play", "sleep"] else 2)
	var key := "%s:%s:%d" % [who, pose, i]
	if _frames.has(key):
		return _frames[key]
	var image: Image
	match who:
		"milo": image = _milo(pose, i)
		"kai": image = _kai(pose, i)
		"foreman": image = _foreman(pose, i)
		"runner", "operator": image = _robot(who == "operator", pose, i)
		_:
			push_error("Unknown actor: " + who)
			return null
	if pose == "sleep":
		_stamp(image, 24 + (i >> 1), 8 - i, [
			"AAAAAAA", "APPPPPA", ".AAAPAA", "..APAA.", ".APAA..", "APPPPPA", "AAAAAAA",
		])
	_frames[key] = ImageTexture.create_from_image(image)
	return _frames[key]


func _cell(texture: Texture2D, index: int) -> Image:
	if not _sheets.has(texture):
		var sheet := texture.get_image()
		sheet.convert(Image.FORMAT_RGBA8)
		_sheets[texture] = sheet
	return _sheets[texture].get_region(Rect2i(32 * index, 0, 32, 32))


func _stamp(image: Image, x: int, y: int, rows: Array, accent := Color.WHITE) -> void:
	for r in rows.size():
		var row: String = rows[r]
		for c in row.length():
			var dot := row[c]
			if dot != ".":
				image.set_pixel(x + c, y + r, accent if dot == "+" else INK[dot])


func _face(image: Image, x: int, y: int, pose: String, i: int) -> void:
	image.fill_rect(Rect2i(x, y + 1, 7, 2), INK.D)
	match pose:
		"shock":
			_stamp(image, x, y, ["AA...AA", "WWW.WWW", "WAW.WAW", "...AA..", "...AA.."])
		"sad":
			_stamp(image, x, y, ["..A..A.", ".A....A", ".AA..AA", ".l...l.", "...AA..", "..A..A."])
			image.set_pixel(x + 1, y + 4 + i, INK.l)
		"relief":
			_stamp(image, x, y + 1, [".A...A.", "A.A.A.A", "M.A..AM", "...AA.."])
		"sleep":
			_stamp(image, x, y + 1, ["A.A.A.A", ".A...A.", ".......", "...A..."])
		"play":
			_stamp(image, x, y + 1, ["WW...WW", "WA...WA", ".......", "...AA.."])
		"watch":
			_stamp(image, x, y, [".AA..AA", ".WA..WA", ".WW..WW"])
		_:
			_stamp(image, x, y + 1, [".WA..WA", ".WA..WA"])


func _milo(pose: String, i: int) -> Image:
	match pose:
		"idle": return _cell(MILO, i)
		"walk": return _cell(MILO, 2 + i)
		"jump": return _cell(MILO, 7 + i)
		"fall": return _cell(MILO, 9 + i)
		"hand", "follow", "dance":
			var safe := _milo("off" if pose == "follow" else "relief", i % 2)
			if pose != "follow":
				_stamp(safe, 19, 21, ["......AAA.", ".AAAAALDLA", "ACCCCCCDHA", ".AAAAAAAA."])
			if pose != "hand":
				_feet(safe, "walk", i, 28)
			return safe
	var dy := i % 2
	var image := _cell(MILO, dy)
	if pose in ["play", "watch", "signal"]:
		# ACT ends above the original legs. Replacing, not blending, removes the old arms.
		var upper := 6 if pose == "signal" else 0
		if pose == "play":
			upper = [1, 0, 6, 2][i]
		image.blit_rect(_cell(ACT, upper), Rect2i(0, 0, 32, 26 - dy), Vector2i(0, dy))
	elif pose == "reach":
		_stamp(image, 19, 21 + dy, ["........AA.", ".AAAAAAALDA", "CCCCCCCCDHA", ".AAAAAAAAA."])
	else:
		var lift := _cell(LIFT, 1)
		if pose == "shock":
			dy = 0
			if i == 0:
				_face(lift, 15, 18, pose, i)
				return lift
			image.blit_rect(_cell(ACT, 1), Rect2i(0, 0, 32, 26), Vector2i.ZERO)
		elif pose == "sleep":
			dy = 2 + int(i in [1, 2])
			image.blit_rect(_cell(MILO, 0), Rect2i(0, 0, 32, 29 - dy), Vector2i(0, dy))
			_stamp(image, 12, 29, ["AAGGGAGGGA.", "AKGGGAKGGGA", "AAAAAAAAAAA"])
		# Seat the lifted headset above the red fringe. Keep the uncovered face from offer.lift.
		image.blit_rect(lift, Rect2i(12, 9, 10, 4), Vector2i(12, 9 + dy))
		image.blit_rect(lift, Rect2i(13, 18, 9, 5), Vector2i(13, 18 + dy))
		_face(image, 15, 18 + dy, pose, i)
		if pose in ["relief", "sleep"]:
			_stamp(image, 13, 24 + dy, ["...AALA", "ACCCADA", ".AAAAA."])
	return image


func _blue_knit() -> Image:
	var image := _cell(FRIEND, 3)
	# Keep the cap pin, cheek, cuff and white boots; free the pointing hand for the controls.
	image.fill_rect(Rect2i(22, 21, 5, 4), Color.TRANSPARENT)
	image.fill_rect(Rect2i(20, 23, 2, 2), Color.TRANSPARENT)
	for y in 28:
		for x in range(10, 22):
			var c := image.get_pixel(x, y)
			if c == INK.T:
				image.set_pixel(x, y, INK.b)
			elif c == INK.U:
				image.set_pixel(x, y, INK.d)
	_stamp(image, 14, 14, ["..llllb", ".....bb", ".......", "ddbbbbbbA"])
	return image


func _kai(pose: String, i: int) -> Image:
	if _blue == null:
		_blue = _blue_knit()
	var dance := pose == "dance"
	var free_hands := pose in ["hand", "follow"] or dance
	if free_hands:
		pose = "walk" if pose == "follow" else "relief"
	var image := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var dy := i % 2 - 1
	if pose in ["jump", "shock", "walk"]:
		dy -= 1
	elif pose == "sad":
		dy += 1
	elif pose == "sleep":
		dy = 2 + int(i in [1, 2])
	image.blit_rect(_blue, Rect2i(0, 27, 32, 5), Vector2i(0, 27))
	if dy == -2:
		image.blit_rect(_blue, Rect2i(0, 27, 32, 1), Vector2i(0, 26))
	image.blit_rect(_blue, Rect2i(0, 0, 32, 28), Vector2i(0, dy))
	_feet(image, "walk" if dance else pose, i, 28)
	_face(image, 14, 18 + dy, pose, i)
	if pose == "sleep":
		_stamp(image, 11, 29, ["AWWWA.AWWWA.", "APWWWAAPWWWA", "AAAAAAAAAAAA"])
		_stamp(image, 12, 24 + dy, ["....AAA", "AbbbAWP", ".AAAAAA"])
		return image
	if pose == "signal":
		_stamp(image, 19, 14 + dy, [
			".....AA.", "....AWWA", "....AWPA", "....AbA.", "....AbA.", "....AbA.",
			"....AbA.", "....AbA.", ".AAAAbA.", "AbbbbA..", ".AAAA...",
		])
	elif pose == "reach":
		_stamp(image, 19, 21 + dy, ["........AA.", ".AAAAAAAWWA", "AbbbbbbbWEA", ".AAAAAAAAA."])
	elif pose == "shock":
		_stamp(image, 7, 16 + dy, [
			".AA.", "AWWA", "AEWA", ".AbA", ".AbA", ".AbA", ".AbA", "..Ab", "...A",
		])
	_stamp(image, 13, 24 + dy, ["AA....", "bbbbbb", "Addddd"])
	if free_hands:
		if pose == "walk":
			_stamp(image, 18, 22 + dy, [".AAA.", "AbbbA", ".AbA.", ".AWA.", "..A.."])
		else:
			_stamp(image, 19, 22, [".......AAA", ".AAAAAAWWA", "AbbbbbbWPA", ".AAAAAAAAA"])
		return image
	var extended := pose in ["reach", "signal"]
	var pad_y := 22 if pose == "play" else 23
	if extended or pose == "sad":
		pad_y = 24
	_pad(image, 14 if extended else 18, pad_y + dy, i, pose != "off")
	return image


func _pad(image: Image, x: int, y: int, i: int, active: bool) -> void:
	_stamp(image, x, y, [
		".AAAAAAAAAAA.", "AbdBBBBBBBERA", "AllBBBBBBBEMA",
		"AWPBBBBBBBPWA", "APABBBBBBBAPA", ".AAAAAAAAAAA.",
	])
	if active:
		# A tiny moving course, not a flat glow: the player hops over the scrolling post.
		image.fill_rect(Rect2i(x + 3, y + 1, 7, 3), INK.U)
		image.fill_rect(Rect2i(x + 3, y + 4, 7, 1), INK.m)
		image.set_pixel(x + 9 - 2 * i, y + 3, INK.O)
		image.fill_rect(Rect2i(x + 5, y + (1 if i in [1, 2] else 2), 2, 2), INK.W)
		image.set_pixel(x + 11, y + 2, INK.M if i % 2 == 0 else INK.W)


func _feet(image: Image, pose: String, i: int, top: int) -> void:
	if pose not in ["walk", "jump", "fall"]:
		return
	var shoes := image.get_region(Rect2i(0, top, 32, 32 - top))
	image.fill_rect(Rect2i(0, top, 32, 32 - top), Color.TRANSPARENT)
	for leg in 2:
		var x := 11 + 6 * leg
		var move: Vector2i = STRIDE[i][leg]
		if pose == "jump":
			move = Vector2i(-1 if leg == 0 else 1, -1 - i)
		elif pose == "fall":
			move = Vector2i(-2 if leg == 0 else 2, -int(leg == i))
		image.blend_rect(shoes, Rect2i(x, 0, 5, shoes.get_height()), Vector2i(x, top) + move)


func _foreman(pose: String, i: int) -> Image:
	var cell := 0
	match pose:
		"play": cell = 1
		"signal": cell = 2
		"relief": cell = 3
		"sad": cell = 5
		"reach": cell = 6
		"watch", "shock": cell = 7
	var image := _cell(FOREMAN, cell)
	if cell in [2, 3, 6]:
		# The supplied flag and pointing arm extend left. Turn the gesture, not the gaze.
		image.flip_x()
		image.blit_rect(_cell(FOREMAN, 0), Rect2i(11, 18, 11, 5), Vector2i(10, 18))
	if i % 2:
		var hat := image.get_region(Rect2i(8, 9, 16, 10))
		image.blit_rect(hat, Rect2i(0, 0, 16, 10), Vector2i(8, 10))
	if pose == "signal" and i:
		image.fill_rect(Rect2i(27, 9, 5, 6), Color.TRANSPARENT)
		_stamp(image, 27, 9, ["AAA..", "AMEAA", "AEEEA", "AAEEA", "A.AAA", "A...."])
	elif pose == "shock":
		_stamp(image, 14, 19, ["WWAAAWW", "AYAAAYA"])
	elif pose == "sleep" or pose == "off":
		_stamp(image, 14, 19, ["AAAAAAA", "AggAAgg"])
	elif pose == "play":
		image.fill_rect(Rect2i(19, 24, 1 + i, 1), INK.m)
	_feet(image, pose, i, 29)
	return image


func _robot(operator: bool, pose: String, i: int) -> Image:
	var image := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var dy := -(i % 2)
	var led: Color = INK.m if operator else INK.Y
	if pose in ["off", "sleep"]:
		led = INK.J
	elif pose == "shock":
		led = INK.W
	image.fill_rect(Rect2i(12, 25, 8, 4), INK.A)
	if operator:
		_stamp(image, 7, 10 + dy, OPERATOR, led)
		var tread_y := 27
		if pose == "jump":
			tread_y = 26 - i
		elif pose == "fall":
			tread_y = 26 + i
		_stamp(image, 7, tread_y, [
			".AAAAAAAAAAAAAAA.", "AJJJJJJJJJJJJJJJA", "AJggAJggAJggAJggA",
			"AJJJJJJJJJJJJJJJA", ".AAAAAAAAAAAAAAA.",
		])
		if pose == "walk":
			for x in range(8 + i, 23, 4):
				image.set_pixel(x, 28, INK.g)
			for x in range(11 - i, 23, 4):
				image.set_pixel(x, 30, INK.g)
	else:
		_stamp(image, 7, 11 + dy, RUNNER)
		for x in [11, 17]:
			_stamp(image, x, 28, ["AJA..", "AEEA.", "AYYYA", "AAAAA"])
		_feet(image, pose, i, 28)
	var eyes := [".++..++", ".++..++"]
	match pose:
		"shock": eyes = ["+++.+++", "+++.+++", "+++.+++"]
		"sad": eyes = ["..+.+..", "++...++"]
		"relief": eyes = [".+...+.", "+.+.+.+"]
		"sleep", "off": eyes = [".......", "+++..++"]
		"watch": eyes = ["....+++", ".++.+++"]
	_stamp(image, 15, 16 + dy, eyes, led)
	var arm: Color = INK.T if operator else INK.E
	match pose:
		"play":
			_pad(image, 18, 22 + dy, i, true)
		"signal", "shock", "jump":
			_stamp(image, 19, 14 + dy, [
				".....A.A.", "....A+A+A", "....A+++A", ".....AJA.", ".....AJA.", ".....AJA.",
				".....AJA.", "....A++A.", ".AAA++A..", "A+++AA...", ".AAA.....",
			], arm)
		"reach", "fall":
			_stamp(image, 18, 21 + dy, [
				".........AAA", ".AAAAAAA++A.", "A+++JJJJ+A..", ".AAAAAAA++A.", ".........AAA",
			], arm)
		_:
			_stamp(image, 18, 22 + dy, [".AAA.", "A++A.", ".AJA.", ".A++A", ".AAAA"], arm)
	return image
