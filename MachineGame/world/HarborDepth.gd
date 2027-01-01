extends Node2D

const Path = preload("res://simulation/DeckPath.gd")

# The sky through the near bank live below the stage. Only the edge cutouts
# cross the playing plane. Wind and wake ride their parents, not a second clock.
enum Layer { SKY, HEADLAND, TOWN, DISTRICT, BANK, EDGE, WIND, WAKE, BASCULE }
const SPEED := [
	Vector2(0.018, 0.012), Vector2(0.045, 0.037), Vector2(0.09, 0.072),
	Vector2(0.155, 0.11), Vector2(0.26, 0.22), Vector2(0.49, 0.48),
]
const PAD := 48
const PAPER := Color("#ffedc8")
# Zenith, horizon, distant shore, roofs, riverside, nearest silhouette.
const INKS := {
	"home": ["76abc5", "ffdab1", "dfafa0", "b68991", "816e87", "434365"],
	"works": ["8d87b7", "ffbf98", "d19291", "ad778c", "746383", "3b385d"],
	"sewer": ["22334f", "8cbdba", "628b98", "496c81", "36516c", "1e3047"],
	"plant": ["527b94", "efc9aa", "b3a39f", "848799", "596c82", "313e5b"],
	"return": ["565988", "f2ad94", "c58a94", "936d8e", "64587b", "343355"],
	"market": ["514b7c", "e89a8c", "b97786", "925b79", "6b4a6c", "3c3050"],
	"roof": ["303861", "ac89ad", "8d779e", "70658e", "514f78", "2a2c51"],
	"garden": ["254461", "9fc5ad", "7da5a7", "5b8892", "3c6571", "213e50"],
	"bedroom": ["303861", "ad8aad", "8a7398", "6b5d85", "574b72", "352e52"],
}

var _planes: Array[Node2D] = []
var cache_scenery := false
var _bakes: Array[SubViewport] = []
var _tiles: Array[Sprite2D] = []
var _pen: Node2D
var _extent := Vector2i.ZERO
var _origin := Vector2i.ZERO
var _west := -PAD
var _east := PAD
var _edge := Vector2i.ZERO
var _corners: Array[Rect2i] = []
var _margin := Vector2i.ZERO
var _rise := 0
var _zone := ""
var _number := 0
var _mid := 0
var _shore := 0
var _focus := 0
var _sun := Vector2i.ZERO
var _sky: Color
var _haze: Color
var _far: Color
var _wall: Color
var _near: Color
var _ink: Color


func _init() -> void:
	z_index = -1
	for i: int in Layer.values():
		var canvas := Node2D.new()
		canvas.name = str(Layer.keys()[i]).capitalize()
		canvas.draw.connect(_paint.bind(i))
		match i:
			Layer.WIND: _planes[Layer.SKY].add_child(canvas)
			Layer.WAKE, Layer.BASCULE: _planes[Layer.DISTRICT].add_child(canvas)
			_: add_child(canvas)
		_planes.append(canvas)
	_planes[Layer.EDGE].z_index = 2


func present(room: Dictionary, state: Dictionary, extent: Vector2i, origin: Vector2i,
		camera: Vector2i, reduced: bool) -> void:
	var number := str(room.id).to_int()
	var zone := str(room.zone)
	var last := Path.extent(room)
	# Cache enough coastline for the entire journey, not just the first bay.
	var bleed := ceili(absi(last.x) * SPEED[Layer.BANK].x / 4.0) * 4
	var west := -PAD - (bleed if last.x < 0 else 0)
	var east := extent.x + PAD + (bleed if last.x > 0 else 0)
	if _extent != extent or _origin != origin or _zone != zone or _number != number \
			or _west != west or _east != east:
		_extent = extent
		_origin = origin
		_west = west
		_east = east
		_zone = zone
		_number = number
		_compose()
		if cache_scenery:
			_bake_scenery()
		for canvas in _planes:
			canvas.queue_redraw()

	var view := Vector2.ZERO
	var seconds := 0.0
	if not reduced:
		var foot: Vector2 = state.get("foot", Vector2(160, 128))
		var travel_x := float(state.get("travel_x", 0.0))
		view.x = travel_x + clampf(foot.x - travel_x - 160.0, -160.0, 160.0)
		# Fit the whole tower to the horizon rather than stopping on a later floor.
		var height_scale := clampf((_extent.y - 90.0) / 320.0, 0.3, 1.0)
		view.y = (origin.y - camera.y) * minf(height_scale, 640.0 / maxi(1, absi(last.y)))
		seconds = float(state.get("tick", 0)) / 60.0
	# Retain Godot's draw lists. Ordinary camera travel only moves the canvases.
	for i in Layer.EDGE:
		_planes[i].position = (-view * SPEED[i]).round()
	_planes[Layer.WIND].position.x = roundf(8.0 * sin(seconds * 0.31))
	_planes[Layer.WAKE].position = Vector2(7.0 * sin(seconds * 0.41), sin(seconds * 1.8)).round()
	_frame(room, state, camera, Vector2i((view * SPEED[Layer.EDGE]).round()), reduced)
	# The return is never a viable crossing, even as the leaves rise higher.
	var rise := 0 if _number == 1 else 16
	if not reduced and _number in [2, 17]:
		rise = roundi(16 * smoothstep(0.0, 2.4, seconds))
	if rise != _rise:
		_rise = rise
		_planes[Layer.BASCULE].queue_redraw()


func _bake_scenery() -> void:
	var origin := Vector2i(_west - 64, -320)
	var extent := Vector2i(_east - origin.x + 64, _extent.y - origin.y + 192)
	# Keep unusual ultrawide/reflow cases on the original drawing path.
	if extent.x > 2048 or extent.y > 2048 or extent.x * extent.y > 1_500_000:
		for tile in _tiles:
			tile.hide()
		return
	for layer in Layer.EDGE:
		if layer == _bakes.size():
			var viewport := SubViewport.new()
			viewport.disable_3d = true
			viewport.transparent_bg = true
			var canvas := Node2D.new()
			canvas.draw.connect(_paint.bind(layer, canvas))
			viewport.add_child(canvas)
			_planes[layer].add_child(viewport)
			_bakes.append(viewport)
			var tile := Sprite2D.new()
			tile.centered = false
			tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			var material := CanvasItemMaterial.new()
			material.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
			tile.material = material
			tile.show_behind_parent = true
			tile.texture = viewport.get_texture()
			_planes[layer].add_child(tile)
			_tiles.append(tile)
		var bake := _bakes[layer]
		var painter := bake.get_child(0) as Node2D
		bake.size = extent
		painter.position = Vector2(-origin)
		painter.queue_redraw()
		bake.render_target_update_mode = SubViewport.UPDATE_ONCE
		_tiles[layer].position = Vector2(origin)
		_tiles[layer].show()


func _compose() -> void:
	_mid = _origin.x + 160
	_focus = _mid
	var extra := maxi(0, _extent.y - 200)
	_shore = _origin.y + 128 - 26 - mini(52, roundi(extra * 0.16))
	match _zone:
		"sewer":
			_focus += posmod(_number * 31, 47) - 23
			if _number == 10:
				_shore -= 9
		"plant":
			_focus += (-1 if _number % 2 else 1) * mini(45, _extent.x >> 3)
	var side := 1 if _number % 2 == 1 or _zone == "bedroom" else -1
	_sun = Vector2i(_mid + side * mini(70, roundi(_extent.x * 0.22)),
		_shore - 55 - mini(40, roundi(extra * 0.15)))
	var colors: Array = INKS[_zone]
	_sky = Color(colors[0])
	_haze = Color(colors[1])
	_far = Color(colors[2])
	_wall = Color(colors[3])
	_near = Color(colors[4])
	_ink = Color(colors[5])
	if _number <= 7:
		_sky = _sky.lerp(_ink, (_number - 1) * 0.055)


func _paint(i: int, canvas: Node2D = null) -> void:
	if _extent == Vector2i.ZERO:
		return
	if canvas == null and i < _tiles.size() and _tiles[i].visible:
		return
	_pen = _planes[i] if canvas == null else canvas
	match i:
		Layer.SKY: _light()
		Layer.HEADLAND: _headland()
		Layer.TOWN: _town()
		Layer.DISTRICT: _district()
		Layer.BANK: _bank()
		Layer.EDGE: _foreground()
		Layer.WIND: _wind()
		Layer.WAKE: _wake()
		Layer.BASCULE: _leaves()


func _box(x: int, y: int, w: int, h: int, color: Color) -> void:
	_pen.draw_rect(Rect2(x, y, w, h), color)


func _line(x: int, y: int, end_x: int, end_y: int, color: Color, width := 1) -> void:
	var bias := Vector2(0.5, 0.5) if width % 2 else Vector2.ZERO
	_pen.draw_line(Vector2(x, y) + bias, Vector2(end_x, end_y) + bias, color, width)


func _disc(x: int, y: int, r: int, color: Color) -> void:
	_pen.draw_circle(Vector2(x, y), r, color)


func _glow(x: int, y: int, r: int) -> void:
	_disc(x, y, 2 * r, Color(PAPER, 0.05))
	_disc(x, y, r, Color(PAPER, 0.12))


func _wash(top: int, bottom: int, start: Color, finish: Color) -> void:
	var step := maxi(2, ceili((bottom - top) / 28.0))
	for y in range(top, bottom, step):
		_box(_west, y, _east - _west, step, start.lerp(finish, smoothstep(top, bottom, y)))


func _light() -> void:
	_box(_west, -PAD, _east - _west, _extent.y + PAD * 2, _haze)
	_wash(-12, _shore - 8, _sky, _haze)
	if _zone == "sewer":
		return
	var radius := 15 if _number < 20 else 10
	_glow(_sun.x, _sun.y, radius * 2)
	_disc(_sun.x, _sun.y, radius, PAPER.lerp(_haze, 0.18))


func _wind() -> void:
	if _zone == "sewer":
		return
	for i in range(-2, ceili(_extent.y / 66.0)):
		var x := posmod(113 * i + _number * 31, _extent.x + 60) - 30
		var y := _sun.y - i * 55 + 6
		var light := Color(PAPER, 0.23)
		_box(x - 29, y, 56, 1, light)
		_box(x - 19, y - 2, 34, 2, light)
		_box(x - 12, y - 4, 15, 2, light)
		_box(x + 32, y, 7, 1, light)
	_box(_sun.x - 26, _sun.y + 7, 34, 2, Color(_haze, 0.48))


func _headland() -> void:
	if _zone == "sewer":
		_tunnel(_focus, _shore, 30, _far)
		return
	for x in range(_west, _east, 4):
		var t := (x - _mid + _number * 19) * 0.034
		var y := _shore - 34 + roundi(6 * sin(t) + 3 * sin(2.4 * t))
		_box(x, y, 4, _extent.y + PAD, _far)
		if posmod(x, 36) == 0:
			_box(x, y - 7, 7, 11, _far)
			_box(x + 4, y - 11, 2, 4, _far)
	# A harbour beacon stays visible from the roofs across the canal.
	var bx := _mid - signi(_sun.x - _mid) * mini(84, int(_extent.x * 0.29))
	_box(bx - 3, _shore - 55, 6, 30, _far)
	_box(bx - 5, _shore - 56, 10, 2, _far)
	_box(bx - 3, _shore - 61, 6, 5, _far)
	_box(bx - 1, _shore - 63, 2, 2, _far)
	_box(bx - 2, _shore - 60, 4, 3, _haze)


func _town() -> void:
	if _zone == "sewer":
		_tunnel(_focus, _shore, 55, _wall)
		return
	var cottages := _zone in ["home", "return", "market", "bedroom"]
	for x in range(_west, _east, 23):
		var n := posmod(x * 13 + _number * 7, 43)
		var rise := 10 + n % 17
		if _zone == "roof":
			rise += n % 26
		var y := _shore - rise
		var wall := _wall.lerp(_far, 0.20 * (n % 3))
		_box(x, y, 23, _extent.y + 64, wall)
		_box(x + 3, y - 4, 4, 4, wall)
		if cottages:
			for j in 7:
				_box(x + j, y - j, 23 - j * 2, 1, wall)
			_box(x + 16, y - 9, 3, 8, wall)
		elif n % 2 == 0:
			_box(x + 2, y - 4, 16, 4, wall)
			_box(x + 13, y - 12, 1, 9, wall)
		for row in range(y + 4, _shore + 18, 8):
			if posmod(n + row, 5) < 3:
				_box(x + 5, row, 3, 4, _far)
				_box(x + 11, row, 3, 4, _far)
	if _zone in ["home", "return"] or _number in [22, 26, 29]:
		var x := _mid - mini(90, roundi(_extent.x * 0.36))
		_gable(x, _shore - 44, 15)
		_box(x - 4, _shore - 39, 8, 8, _haze)
		_box(x - 1, _shore - 39, 2, 8, _wall)
		_box(x - 4, _shore - 16, 8, 16, _near)


func _gable(x: int, y: int, half: int) -> void:
	_box(x - half, y, half * 2, _shore - y, _wall)
	_box(x + half - 9, y - 16, 5, 16, _near)
	for j in range(0, half, 2):
		_box(x - half + j, y - 1 - (j >> 1), (half - j) * 2, 1, _near)
	_box(x - half - 2, y, 2 * half + 4, 2, _near)


func _district() -> void:
	match _zone:
		"home", "return":
			_canal()
			_bridge()
		"works":
			_canal()
			var reach := mini(96, roundi(_extent.x * 0.32))
			_gantry(_mid - reach + 6 * (_number - 4), _shore, 1, 48)
			_gantry(_mid + reach - 8 * (_number - 4), _shore, -1, 35)
		"sewer":
			_tunnel(_focus, _shore, 87, _near)
			_canal()
		"plant":
			_canal()
			_pump(_focus, _shore)
		"market": _market()
		"roof": _roofs()
		"garden": _glasshouse()
		"bedroom":
			_canal()
			_bedroom()
	if _zone in ["market", "roof", "garden"]:
		_wash(_shore + 19, _extent.y + 80, _near, _ink)
		for x in range(_west, _east, 37):
			for y in range(_shore + 32, _extent.y + 80, 22):
				if posmod(x * y, 7) < 3:
					_box(x, y, 5, 7, Color(_wall, 0.38))
					_box(x + 7, y, 4, 7, Color(_wall, 0.38))


func _canal() -> void:
	_wash(_shore, _extent.y + 80, _near.lerp(_far, 0.48), _ink)
	for x in range(_west, _east, 21):
		_box(x, _shore, 13, 5 + posmod(x, 13), Color(_near, 0.32))
	for y in range(_shore + 3, _extent.y + 80, 6):
		var x := posmod(y * 31, _extent.x + 64) - 32
		_box(x, y, 4 + y % 19, 1, Color(_wall, 0.57))
		if y < _shore + 60:
			_box(_sun.x - 11 + y % 14, y, 7 + y % 17, 1, Color(_haze, 0.55))


func _bridge() -> void:
	for side: int in [-1, 1]:
		var x := _mid + side * 54
		var y := _shore - 14
		var left := x if side > 0 else _west
		_box(left, y, _east - x if side > 0 else x - _west, 4, _near)
		_box(x - 5, y - 1, 10, 16, _near)
		for d in range(13, _east - x if side > 0 else x - _west, 26):
			_box(x + d * side, y, 4, 14, _near)
		_box(x - 3, y - 4, 6, 6, _near)
		_box(x + 6 * side, y - 14, 2, 14, _near)
		_box(x + 6 * side - 1, y - 15, 4, 4, _near)
		_box(x + 6 * side, y - 14, 2, 2, _haze)
		if _zone == "return":
			var stop := x + side * 17
			_box(stop - 1, y - 7, 3, 7, _near)
			_box(stop - 7, y - 8, 15, 3, _near)
			for j in [-6, -1, 4]:
				_line(stop + j, y - 5, stop + j + 2, y - 8, _haze)


func _leaves() -> void:
	if _zone not in ["home", "return"]:
		return
	var angle := deg_to_rad(43.0 + _rise * 1.5)
	for side: int in [-1, 1]:
		var x := _mid + side * 54
		var y := _shore - 14
		var tip := x - side * roundi(41 * cos(angle))
		var top := y - roundi(41 * sin(angle))
		_line(x, y, tip, top, _near, 4)
		_line(x - 7 * side, y, tip, top, _near, 2)
		_line(x, y - 2, tip, top - 2, _wall)


func _wake() -> void:
	if _zone in ["home", "return"]:
		var x := _mid - 18 + ((_number - 18) * 11 if _zone == "return" else 0)
		var y := _shore + 3
		_box(x - 10, y + 1, 48, 1, _far)
		_box(x - 4, y + 3, 22, 1, _wall)
		_box(x + 2, y - 2, 31, 3, _near)
		_box(x, y - 5, 36, 3, _near)
		_box(x + 4, y - 11, 24, 6, _near)
		_box(x + 2, y - 12, 28, 1, _near)
		_box(x + 7, y - 17, 4, 5, _near)
		_box(x + 19, y - 15, 6, 3, _near)
		_box(x + 22, y - 20, 1, 5, _near)
		for j in 5:
			_box(x + 6 + j * 4, y - 10, 2, 3, _haze)
		_box(x + 1, y - 5, 34, 1, _far)
	elif _zone in ["works", "plant", "sewer"]:
		for j in 8:
			_box(_mid - 95 + (j * 77) % 190, _shore + 5 + (j * 11) % 35,
				11 + j, 1, Color(_haze, 0.47))
		if _zone == "plant":
			for j in 3:
				_disc(_focus + 41 + j * 6, _shore - 73 - j * 4, 4 + j, Color(PAPER, 0.20))


func _gantry(x: int, y: int, side: int, height: int) -> void:
	var crown := y - height
	for d in [-1, 1]:
		_line(x + d * 6, crown, x + d * 16, y, _near, 4)
		_line(x + d * 6, crown, x, crown - 16, _near, 2)
	_line(x - 12, y - 14, x + 12, y - 14, _near, 3)
	_line(x - 14 * side, crown, x + 40 * side, crown - 10, _near, 3)
	_line(x, crown - 16, x + 38 * side, crown - 10, _near)
	_box(x - 7, crown - 4, 14, 8, _near)
	_box(x + 2 * side - 2, crown - 3, 5, 3, _wall)
	_box(x - 15 * side - 4, crown, 8, 6, _near)
	_box(x - 22, y - 3, 45, 3, _near)


func _tunnel(x: int, y: int, r: int, stone: Color) -> void:
	var spring := y - int(r * 0.20)
	var top := spring - r
	_box(_west, -80, _east - _west, top + 80, stone)
	for j in range(0, r, 2):
		var cut := roundi(sqrt(r * r - (r - j) * (r - j)))
		_box(_west, top + j, x - _west - cut, 2, stone)
		_box(x + cut, top + j, _east - x - cut, 2, stone)
	_box(_west, spring, x - r - _west, _extent.y - spring + 80, stone)
	_box(x + r, spring, _east - x - r, _extent.y - spring + 80, stone)
	if r == 87:
		for row in range(-68, spring, 13):
			var d := posmod(row * _number, 19)
			_box(x - 117 + d, row, 9, 3, Color(_wall, 0.35))
			_box(x + 103 - d, row, 7, 3, Color(_wall, 0.35))
		for j in 5:
			_box(x - 14 + j * 6, top - 78, 2, 78, Color(_ink, 0.53))
	for side: int in [-1, 1]:
		var lamp := x + (r + 6) * side
		_glow(lamp, spring - 5, 8)
		_box(lamp - 1, spring - 7, 3, 5, _haze)
	_pen.draw_arc(Vector2(x, spring), r + 3, PI, TAU, 36, Color(_ink, 0.28), 3)


func _pump(x: int, y: int) -> void:
	_box(x - 47, y - 33, 94, 33, _near)
	for left in [x - 47, x - 16, x + 15]:
		for i in 10:
			_box(left + 3 * i, y - 34 - i, 31 - 3 * i, 1, _near)
		_box(left + 5, y - 29, 22, 7, _wall)
		for j in 3:
			_box(left + 10 + j * 6, y - 29, 1, 7, _near)
	for i in 2:
		var stack := x + 38 + i * 12
		_box(stack, y - 66 + i * 8, 7, 66 - i * 8, _near)
		_box(stack - 1, y - 68 + i * 8, 9, 3, _near)
	for d in [-28, -4]:
		_disc(x + d, y - 11, 9, _wall)
		_disc(x + d, y - 11, 6, _near)
		_box(x + d - 3, y - 11, 6, 14, _wall)
		_box(x + d - 4, y - 2, 8, 2, _near)


func _market() -> void:
	for x in range(_west, _east, 73):
		var y := _shore - 18 - posmod(x, 13)
		_box(x, y, 73, _extent.y + 80, _near)
		_box(x + 6, y + 9, 60, 12, _wall)
		for j in 3:
			_box(x + 12 + j * 18, y + 13, 7, 8, _near)
			_box(x + 13 + j * 18, y + 11, 5, 2, _near)
		for j in 9:
			var cloth := _far if j % 2 else _wall
			_box(x + 8 * j, y - 3, 8, 6, cloth)
			_box(x + 8 * j + 1, y + 3, 6, 2, cloth)
	var top := _shore - 63
	for x in range(_west, _east, 19):
		var y := top + roundi(9 * cos((x - _mid) * 0.034 + _number))
		var next := top + roundi(9 * cos((x + 19 - _mid) * 0.034 + _number))
		_line(x, y, x + 19, next, _wall)
		_glow(x, y + 6, 7)
		_box(x - 1, y, 3, 11, _wall)
		_box(x - 3, y + 3, 7, 6, _haze)
		_box(x - 1, y + 3, 2, 6, PAPER.lerp(_haze, 0.48))


func _roofs() -> void:
	for x in range(_west, _east, 54):
		var y := _shore + 7 - posmod(x * 3 + _number * 13, 29)
		_box(x, y, 54, _extent.y + 80, _near)
		_box(x + 6, y - 14, 8, 14, _near)
		_box(x + 5, y - 14, 10, 2, _wall)
		_box(x + 31, y - 23, 1, 24, _near)
		_line(x + 25, y - 20, x + 38, y - 17, _near)
		_line(x + 27, y - 16, x + 36, y - 14, _near)
		for j in 3:
			_box(x + 6 + j * 6, y + 8, 3, 4, _wall)
	var tank := _mid + (-57 if _number % 2 else 53)
	_box(tank - 10, _shore - 42, 20, 19, _near)
	_box(tank - 12, _shore - 42, 24, 2, _near)
	_box(tank - 7, _shore - 45, 14, 3, _near)
	for d in [-7, 6]:
		_box(tank + d, _shore - 25, 2, 37, _near)


func _glasshouse() -> void:
	var spring := _shore - 13
	for r in [56, 104, 152]:
		_pen.draw_arc(Vector2(_mid, spring), r, PI, TAU, 48, Color(_near, 0.77), 3)
	for j in range(1, 10):
		var ray := Vector2.from_angle(PI + j * PI * 0.1) * (_extent.x + _extent.y)
		_line(_mid, spring, _mid + roundi(ray.x), spring + roundi(ray.y), Color(_near, 0.64))
	_box(_west, spring, _east - _west, _extent.y + 80, _near)
	for x in range(_west, _east, 23):
		_bough(x, spring + 4, 13 + posmod(x * 13 + _number, 23), _near)


func _bough(x: int, y: int, height: int, tint: Color) -> void:
	var bend := posmod(x, 8) - 4
	_line(x, y, x + bend, y - height, tint, 2)
	for j in 5:
		var side := -1 if j % 2 else 1
		var at := y - int((j + 1) * height / 6.0)
		var root_x := x + roundi((j + 1) * bend / 6.0)
		_line(root_x, at, root_x + 6 * side, at - 5, tint, 4)
		_box(root_x + 6 * side - 3, at - 7, 6, 4, tint)
		_box(root_x + 8 * side - 2, at - 8, 4, 2, tint)


func _bedroom() -> void:
	# Across the water, the little lit gable now resolves into the back
	# balcony and a bedside lamp. The real exit belongs to the stage.
	var x := _mid - 29
	var y := _shore - 52
	var warm := Color("#ebb185")
	_gable(x, y, 36)
	_box(x - 25, y + 5, 50, 28, _near)
	_box(x - 23, y + 7, 46, 25, warm.lerp(_wall, 0.24))
	_glow(x + 11, y + 17, 12)
	_box(x + 10, y + 16, 2, 11, _wall)
	for i in 3:
		_box(x + 8 - i, y + 12 + i * 2, 6 + i * 2, 2, PAPER)
	_box(x - 20, y + 18, 2, 10, _wall)
	_box(x - 18, y + 22, 21, 7, _wall)
	_box(x - 17, y + 20, 7, 2, PAPER)
	_box(x - 24, y + 6, 4, 23, _far)
	_box(x + 20, y + 6, 4, 23, _far)
	for j in range(-30, 31, 6):
		_box(x + j, y + 24, 1, 11, _near)
	_box(x - 31, y + 24, 63, 2, _near)
	_box(x - 33, y + 34, 66, 3, _near)
	for side: int in [-1, 1]:
		_line(x + 29 * side, y + 37, x + 20 * side, y + 46, _near, 3)
	for j in 6:
		_box(x - 10 + (j * 7) % 12, _shore + 4 + j * 4, 18 - j * 2, 1, Color(warm, 0.54))


func _bank() -> void:
	var green := _zone in ["home", "garden", "market"]
	for side: int in [-1, 1]:
		var start := 8 if side < 0 else _extent.x - 8
		for x in range(start, _west if side < 0 else _east, 96 * side):
			var y := _shore + 43 + side * 9
			var left := x - (PAD + 8 if side < 0 else 17)
			_box(left, y, PAD + 25, _extent.y + 150, _ink)
			if green:
				for j in 4:
					_bough(x + side * (j * 8 - 16), y + 2, 24 + j * 7, _ink)
			elif _zone in ["sewer", "plant", "works"]:
				_box(x - 6, -150, 12, _extent.y + 300, _ink)
				_box(x - 4, -150, 2, _extent.y + 300, _near)
				for at in range(-150, _extent.y + 150, 58):
					_box(x - 9, at, 18, 7, _ink)
					_box(x - 9, at, 18, 1, _wall)
			else:
				_box(x - 8, y - 28, 16, 28, _ink)
				_box(x - 10, y - 29, 20, 4, _ink)
			_box(left, y, PAD + 25, 2, _near)


func _frame(room: Dictionary, state: Dictionary, camera: Vector2i, edge: Vector2i, reduced: bool) -> void:
	var windows: Array[Rect2i] = []
	var reach := mini(96, roundi(_extent.x * 0.20))
	var space := Vector2i(reach, reach)
	var margin := Vector2i.ONE * clampi(_origin.x - 38, 0, 44)
	var low := _origin.y + 154
	# Reduced motion parks the foreground immediately *behind* the stage:
	# its silhouette stays fixed even while a lift passes through the corner.
	_planes[Layer.EDGE].z_index = 0 if reduced else 2
	if not reduced:
		var floors: Array = room.get("floors", [])
		var travel := Vector2(state.get("travel_x", 0.0), state.get("travel_y", 0.0))
		var anchor := camera + Vector2i(travel.round())
		low = anchor.y + 154
		var last := Path.extent(room)
		margin.x = clampi(camera.x + mini(0, last.x) - 38, 0, 44)
		margin.y = clampi(_extent.x - camera.x - maxi(0, last.x) - 320 - 38, 0, 44)
		var foot := anchor + Vector2i((state.get("foot", Vector2.ZERO) - travel).round())
		margin = _reserve(margin, foot.x - 18, foot.x + 18)
		if foot.y >= low - 4:
			space = _reserve(space, foot.x - 18, foot.x + 18)
		var departed: Array = state.get("departed", [])
		for i in floors.size():
			var landing: Dictionary = floors[i]
			var at := camera + Path.offset(room, i)
			for key in ["gap", "leap", "tray"]:
				if landing.has(key):
					var span: Vector2 = landing[key]
					space = _reserve(space, at.x + floori(span.x) - 5, at.x + ceili(span.y) + 5)
			for cut: Vector2 in landing.get("cuts", []):
				space = _reserve(space, at.x + floori(cut.x) - 5, at.x + ceili(cut.y) + 5)
			if room.pitch != 0 and i < floors.size() - 1:
				var next := camera + Path.offset(room, i + 1)
				var a := at.x + int(landing.exit)
				var b := next.x + roundi(floors[i + 1].start.x)
				if maxi(at.y, next.y) + 136 >= low:
					space = _reserve(space, mini(a, b) - 18, maxi(a, b) + 18)
			var live: Dictionary = state if i == state.get("floor_index", 0) else \
				(departed[i] if i < departed.size() else {})
			if live.has("center") and live.get("block") != "lost":
				var beam := at + Vector2i(live.center.round())
				var radius := (int(landing.crane.width) >> 1) + 3
				if beam.y >= low - 8:
					space = _reserve(space, beam.x - radius, beam.x + radius)
				if margin != Vector2i.ZERO:
					margin = _reserve(margin, beam.x - radius, beam.x + radius)
					var impact: Vector2 = live.get("impact", Vector2.INF)
					if impact.is_finite():
						var x := at.x + roundi(impact.x)
						margin = _reserve(margin, x - radius, x + radius)
		# Visit every landing from the top down, including off-focus rigs.
		# Only use the air between a deck's braces and the next mast head.
		for j in floors.size():
			var index := j if room.pitch >= 0 else floors.size() - j - 1
			var y := camera.y + Path.offset(room, index).y
			_window(windows, space, low, mini(y - 54, _extent.y))
			low = maxi(low, y + 154)
	_window(windows, space, low, _extent.y)
	if edge != _edge or windows != _corners or margin != _margin:
		_edge = edge
		_corners = windows
		_margin = margin
		_planes[Layer.EDGE].queue_redraw()


func _reserve(space: Vector2i, left: int, right: int) -> Vector2i:
	# Distance to a screen-space interval from either edge, even just offscreen.
	# A passing opening trims the silhouette before entering, then lets it grow back.
	var west := maxi(0, maxi(left, -right))
	var east := maxi(0, maxi(_extent.x - right, left - _extent.x))
	return space.min(Vector2i(west, east))


func _window(windows: Array[Rect2i], space: Vector2i, low: int, high: int) -> void:
	var h := mini(72, high - low)
	if h < 3:
		return
	if space.x > 0:
		windows.append(Rect2i(0, high - h, space.x, h))
	if space.y > 0:
		windows.append(Rect2i(_extent.x - space.y, high - h, space.y, h))


func _foreground() -> void:
	var dark := _ink.darkened(0.40)
	for clip in _corners:
		var side := 1 if clip.position.x == 0 else -1
		var leaves := _zone in ["market", "garden", "bedroom"] or (_zone == "home" and side > 0)
		var phase := posmod(28 - side * (12 + _edge.x), 68)
		var h := clip.size.y
		for x in range(0, clip.size.x, 4):
			var angle := (x - phase) * TAU / 68.0
			var crest := maxi(1, roundi((0.42 + 0.13 * cos(angle)) * h * (1.0 - float(x) / clip.size.x)))
			_cut(clip, x, crest, 4, crest, dark)
		for x in range(phase - 68, clip.size.x, 68):
			var taper := minf(1.0, (clip.size.x - x) / 18.0)
			var rise := clampi(roundi(taper * h * (0.70 + 0.24 * sin(_edge.y * 0.034 + side))), 2, h - 1)
			var step := ceili(rise / 7.0) + 1
			if leaves:
				for j in 7:
					var y := roundi(rise * (j + 1) / 7.0)
					var width := 10 - absi(3 - j) * 2
					_cut(clip, x + j - 1, y, width, step, dark)
					_cut(clip, x + j * 3, roundi(y * 0.58), width + 1, step, dark)
					_cut(clip, x - j * 3, roundi(y * 0.72), width, step, dark)
					_cut(clip, x - j * 3, roundi(y * 0.72), 3, 1, _ink)
			else:
				for j in 6:
					_cut(clip, x + 21 - j * 3, roundi(rise * (j + 1) / 7.0), 7, step, dark)
				_cut(clip, x - 7, rise, 15, rise, dark)
				_cut(clip, x - 5, rise, 3, rise, _ink)
				_cut(clip, x - 10, rise, 21, 6, dark)
				_cut(clip, x - 10, rise, 21, 1, _near)
				_cut(clip, x - 6, rise - 2, 3, 2, _ink)
	for side: int in [-1, 1]:
		var margin := _margin.x if side < 0 else _margin.y
		if margin > 8:
			var x := 0 if side < 0 else _extent.x - margin
			var post := Rect2i(x, _extent.y >> 2, margin, _extent.y - (_extent.y >> 2))
			var reach := posmod(34 + side * _edge.x, 96) - 24
			_cut(post, reach, post.size.y, 18, post.size.y, dark)
			for y in range(posmod(_edge.y, 128), post.size.y, 128):
				_cut(post, reach - 4, y, 26, 12, _ink)
				_cut(post, reach - 4, y, 26, 2, _near)


func _cut(clip: Rect2i, u: int, v: int, w: int, h: int, tint: Color) -> void:
	var x := u if clip.position.x == 0 else _extent.x - u - w
	var visible_piece := Rect2i(x, clip.end.y - v, w, h).intersection(clip)
	if visible_piece.has_area():
		_pen.draw_rect(visible_piece, tint)
